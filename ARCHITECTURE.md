# Architecture

Technical design details for the x402 Permit2 Proxy contract.

## The problem

Standard ERC-20 payments require the payer to have ETH for gas fees. This creates friction - users need two tokens (the payment token + ETH) just to make a payment.

The x402 protocol solves this with a facilitator model: users sign payment approvals off-chain, and a facilitator submits them on-chain. But this creates a new problem: how do you prevent the facilitator from redirecting the payment to a different address?

## The solution

This contract uses Permit2's witness pattern to cryptographically lock the payment destination.

Here's how it works:

1. User creates a Permit2 signature that includes:
   - Standard Permit2 fields (token, amount, deadline, etc.)
   - **Witness data** containing the intended recipient address

2. Facilitator submits the transaction on-chain

3. Our proxy contract:
   - Hashes the witness data
   - Verifies it matches the signature
   - Only then allows Permit2 to transfer tokens

If the facilitator tries to change the recipient address in step 2, the witness hash won't match and the transaction reverts.

## Implementation details

### Witness structure

```solidity
struct X402Witness {
    address to;  // Payment recipient
}
```

The witness typehash is:
```
X402Witness(address to)
```

### Payment flow

```
User signs:
  PermitWitnessTransferFrom {
    permitted: { token, amount }
    spender: proxy_address
    nonce: user_nonce
    deadline: expiry_time
    witness: X402Witness(recipient_address)
  }

Facilitator calls:
  proxy.executeX402Payment(permit_data, signature, recipient)

Proxy validates:
  1. Hash witness: keccak256(abi.encode(WITNESS_TYPEHASH, recipient))
  2. Call Permit2.permitWitnessTransferFrom(permit, signature, witness_hash)
  3. Permit2 validates signature includes this witness_hash
  4. Transfer executes to recipient

If facilitator tries to substitute a different recipient, step 3 fails.
```

### Security properties

**Witness integrity**: The recipient address is committed to in the user's signature. Changing it invalidates the signature.

**No replay attacks**: Permit2 uses nonces, preventing signature reuse.

**Deadline enforcement**: Signatures expire after a user-specified deadline.

**EIP-712 typed data**: Signatures use structured, human-readable data that wallets can display properly.

## CREATE2 deployment

The contract is deployed using CREATE2 with a deterministic salt, giving it the same address on every EVM chain.

Benefits:
- Users can sign messages for the same contract address on any chain
- Facilitators can use the same integration code everywhere
- No need to maintain separate deployments per chain

The deployment script uses:
```solidity
bytes32 salt = keccak256("x402-permit2-proxy-v1");
address predicted = create2(bytecode, salt);
```

## Gas considerations

Typical gas costs:
- Signature verification: ~5,000 gas
- Permit2 transfer: ~50,000 gas (first time) or ~15,000 (subsequent)
- Total: ~20,000 - 55,000 gas per payment

The facilitator pays all gas costs. Users only pay for signing (free).

## Integration

### For users

Sign a Permit2 message with witness data:

```typescript
const witness = { to: recipientAddress };
const signature = await signPermitWitness(permit, witness);
// Send signature to facilitator
```

### For facilitators

Submit the signed permit on-chain:

```typescript
await proxy.executeX402Payment(
  permit,
  signature,
  recipientAddress
);
```

### For recipients

Just receive tokens - no integration needed. The contract transfers directly to your address.

## Comparison with alternatives

### vs. Standard Permit2

Standard Permit2 doesn't include recipient in the signature, so a malicious facilitator could redirect payments.

Our witness extension adds this protection with minimal overhead (~200 gas for witness hashing).

### vs. Meta-transactions

Meta-transaction standards like EIP-2771 require recipient contracts to support the standard.

This approach works with any address - contracts, EOAs, or even addresses that don't exist yet.

### vs. Payment channels

Payment channels require locking funds upfront and managing channel state.

This contract enables instant, one-off payments with no setup required.

## Known limitations

- Requires Permit2 to be deployed on the chain
- Only works with ERC-20 tokens that support Permit2
- Facilitator must be trusted to actually submit transactions (though they can't redirect them)
- No refund mechanism if facilitator refuses to submit

## Testing

The test suite covers:
- Happy path payment flow
- Invalid witness rejection
- Wrong recipient rejection  
- Signature validation
- Gas usage benchmarks

Run tests with `forge test -vvv`.

## Future improvements

Potential extensions:
- Batch payments (multiple recipients in one transaction)
- Partial fills (pay less than the full permitted amount)
- Conditional payments (only execute if certain conditions are met)
- Facilitator fee mechanism

These would require modifications to the witness structure and additional validation logic.
