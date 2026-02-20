# 🏗️ x402 Permit2 Proxy - Technical Architecture

## 🎯 High-Level Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│                         x402 PAYMENT ECOSYSTEM                        │
└──────────────────────────────────────────────────────────────────────┘

┌─────────────┐         ┌──────────────┐         ┌─────────────────┐
│    CLIENT   │         │ FACILITATOR  │         │  SMART CONTRACTS│
│  (Payer)    │         │ (Relayer)    │         │  (On-Chain)     │
└─────────────┘         └──────────────┘         └─────────────────┘
      │                        │                          │
      │  1. Sign Permit        │                          │
      │  (Off-chain)           │                          │
      │───────────────────────>│                          │
      │                        │                          │
      │                        │  2. Call settle()        │
      │                        │  (Pays gas)              │
      │                        │─────────────────────────>│
      │                        │                          │
      │                        │                          │  3. Verify
      │                        │                          │  Signature
      │                        │                          │
      │                        │                          │  4. Transfer
      │                        │                          │  Tokens
      │                        │                          │
      │                        │  5. Tx Receipt           │
      │                        │<─────────────────────────│
      │                        │                          │
      │  6. Payment Proof      │                          │
      │<───────────────────────│                          │
      │                        │                          │
```

---

## 🔐 Smart Contract Stack

```
┌────────────────────────────────────────────────────────────┐
│                    x402Permit2Proxy                         │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  settle() / settleWith2612()                         │  │
│  │  - Validates witness hash                            │  │
│  │  - Enforces time-locks                               │  │
│  │  - Calls Permit2                                     │  │
│  └──────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────┘
                           │
                           │ calls
                           ▼
┌────────────────────────────────────────────────────────────┐
│              Uniswap Permit2 (Canonical)                    │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  permitWitnessTransferFrom()                         │  │
│  │  - Verifies EIP-712 signature                        │  │
│  │  - Checks nonce (replay protection)                  │  │
│  │  - Validates witness hash                            │  │
│  │  - Executes transferFrom()                           │  │
│  └──────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────┘
                           │
                           │ calls
                           ▼
┌────────────────────────────────────────────────────────────┐
│                   ERC-20 Token Contract                     │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  transferFrom(owner, recipient, amount)              │  │
│  │  - Transfers tokens                                  │  │
│  │  - Updates balances                                  │  │
│  └──────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────┘
```

---

## 🔄 Payment Flow (Standard Settlement)

```
STEP 1: USER SIGNS PERMIT (OFF-CHAIN)
┌─────────────────────────────────────────────────────────┐
│ User creates EIP-712 signature:                         │
│                                                          │
│ PermitTransferFrom {                                    │
│   permitted: { token, amount }                          │
│   nonce: 123                                            │
│   deadline: 1234567890                                  │
│ }                                                        │
│                                                          │
│ Witness {                                               │
│   to: 0xRecipient...  ← LOCKED DESTINATION             │
│   validAfter: timestamp                                 │
│   extra: metadata                                       │
│ }                                                        │
│                                                          │
│ signature = sign(permitHash + witnessHash, privateKey)  │
└─────────────────────────────────────────────────────────┘

STEP 2: FACILITATOR SUBMITS TRANSACTION (ON-CHAIN)
┌─────────────────────────────────────────────────────────┐
│ x402Permit2Proxy.settle(                                │
│   permit,      // PermitTransferFrom struct             │
│   amount,      // 1000000 (1 USDC)                      │
│   owner,       // 0xUser...                             │
│   witness,     // Witness struct                        │
│   signature    // User's signature                      │
│ )                                                        │
│                                                          │
│ msg.sender = 0xFacilitator... ← Pays gas               │
└─────────────────────────────────────────────────────────┘

STEP 3: WITNESS VALIDATION
┌─────────────────────────────────────────────────────────┐
│ // Check time-lock                                      │
│ if (block.timestamp < witness.validAfter) {             │
│   revert PaymentTooEarly();                             │
│ }                                                        │
│                                                          │
│ // Check amount                                         │
│ if (amount > permit.permitted.amount) {                 │
│   revert AmountExceedsPermitted();                      │
│ }                                                        │
│                                                          │
│ // Reconstruct witness hash                             │
│ witnessHash = keccak256(                                │
│   WITNESS_TYPEHASH,                                     │
│   keccak256(witness.extra),                             │
│   witness.to,      ← MUST match signed value           │
│   witness.validAfter                                    │
│ )                                                        │
└─────────────────────────────────────────────────────────┘

STEP 4: PERMIT2 EXECUTION
┌─────────────────────────────────────────────────────────┐
│ PERMIT2.permitWitnessTransferFrom(                      │
│   permit,                                               │
│   transferDetails { to: witness.to, amount },           │
│   owner,                                                │
│   witnessHash,  ← Verify signature matches              │
│   WITNESS_TYPE_STRING,                                  │
│   signature                                             │
│ )                                                        │
│                                                          │
│ Permit2 verifies:                                       │
│ ✓ Signature is valid                                   │
│ ✓ Nonce not used                                       │
│ ✓ Deadline not expired                                 │
│ ✓ Witness hash matches                                 │
│                                                          │
│ Then calls:                                             │
│ TOKEN.transferFrom(owner, witness.to, amount)           │
└─────────────────────────────────────────────────────────┘

STEP 5: TOKEN TRANSFER
┌─────────────────────────────────────────────────────────┐
│ ERC20 Token balances update:                            │
│                                                          │
│ owner balance:      1000 USDC → 999 USDC              │
│ recipient balance:     0 USDC →   1 USDC              │
│                                                          │
│ Event: Transfer(owner, recipient, 1 USDC)               │
│ Event: x402PermitTransfer(...)                          │
└─────────────────────────────────────────────────────────┘
```

---

## 🚀 EIP-2612 Enhanced Flow

```
DIFFERENCE: Adds ERC-20 permit BEFORE Permit2

┌─────────────────────────────────────────────────────────┐
│ STEP 0: User signs EIP-2612 Permit (for token approval)│
│                                                          │
│ EIP2612Permit {                                         │
│   owner: user,                                          │
│   spender: PERMIT2,  ← Approve Permit2                 │
│   value: 1000 USDC,                                     │
│   deadline: timestamp,                                  │
│   v, r, s: signature                                    │
│ }                                                        │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│ STEP 1: Facilitator calls settleWith2612()              │
│                                                          │
│ // First, set approval                                  │
│ TOKEN.permit(                                           │
│   owner,                                                │
│   PERMIT2,       ← Give Permit2 allowance              │
│   value,                                                │
│   deadline,                                             │
│   v, r, s                                               │
│ )                                                        │
│                                                          │
│ // Then, execute settlement (same as standard)          │
│ _settleInternal(permit, amount, owner, witness, sig)    │
└─────────────────────────────────────────────────────────┘

BENEFIT: User never sent a transaction before!
         No prior approval needed.
         100% gasless for user.
```

---

## 🛡️ Security Properties

### 1. **Destination Integrity**

```
❌ ATTACK: Facilitator tries to redirect funds

┌─────────────────────────────────────────────────────────┐
│ User signs:    witness.to = 0xAlice                     │
│ Facilitator changes: transferDetails.to = 0xEve         │
│                                                          │
│ Permit2 reconstructs witness hash with NEW to address:  │
│ witnessHash = keccak256(..., 0xEve, ...)                │
│                                                          │
│ Signature verification FAILS ❌                         │
│ → ecrecover(signature, hash) != owner                   │
│ → Transaction reverts                                   │
└─────────────────────────────────────────────────────────┘

✅ PROTECTION: Cryptographic binding via EIP-712
```

### 2. **Replay Protection**

```
Permit2 tracks nonces per user:

mapping(address => uint256) nonces;

First use:   nonce = 0 ✓
Second use:  nonce = 0 ✗ (already used)

Each signature can only be used ONCE.
```

### 3. **Time-Lock Enforcement**

```solidity
if (block.timestamp < witness.validAfter) {
    revert PaymentTooEarly();
}
```

Use case: Schedule payment for future date.

### 4. **Amount Validation**

```solidity
if (amount > permit.permitted.amount) {
    revert AmountExceedsPermitted();
}
```

Facilitator can't inflate the payment amount.

---

## 📊 Gas Comparison

| Method | Gas Cost | User Cost | Facilitator Cost |
|--------|----------|-----------|------------------|
| **Traditional** (approve + transferFrom) | ~65,000 | ~65,000 | 0 |
| **Permit2 Standard** | ~143,000 | 0 | ~143,000 |
| **Permit2 + EIP-2612** | ~198,000 | 0 | ~198,000 |

**Key Insight:** User pays ZERO gas, but total gas is higher (facilitator optimization).

---

## 🌐 Multi-Chain Deployment (CREATE2)

```solidity
// Deploy script uses CREATE2
bytes32 salt = keccak256("x402Permit2Proxy.v1");

new x402Permit2Proxy{salt: salt}(permit2Address);

// Same address on ALL chains:
// 0x... (deterministic based on bytecode + salt)
```

**Benefits:**
- Same contract address on Ethereum, Base, Optimism, Arbitrum, Polygon
- Easier integration for multi-chain apps
- Predictable deployment addresses

---

## 🔗 Contract Interfaces

### ISignatureTransfer (Permit2)

```solidity
interface ISignatureTransfer {
    struct PermitTransferFrom {
        TokenPermissions permitted;
        uint256 nonce;
        uint256 deadline;
    }
    
    struct TokenPermissions {
        address token;
        uint256 amount;
    }
    
    struct SignatureTransferDetails {
        address to;
        uint256 requestedAmount;
    }
    
    function permitWitnessTransferFrom(
        PermitTransferFrom memory permit,
        SignatureTransferDetails calldata transferDetails,
        address owner,
        bytes32 witness,
        string calldata witnessTypeString,
        bytes calldata signature
    ) external;
}
```

### IERC20Permit (EIP-2612)

```solidity
interface IERC20Permit {
    function permit(
        address owner,
        address spender,
        uint256 value,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external;
}
```

---

## 📝 Event Tracking

```solidity
event x402PermitTransfer(
    address indexed from,
    address indexed to,
    uint256 amount,
    address indexed asset
);
```

**Use Cases:**
- Off-chain indexing
- Payment analytics
- User transaction history
- Facilitator accounting

---

## 🎯 Design Decisions

### Why Permit2?
- ✅ Canonical Uniswap deployment (trusted)
- ✅ Nonce management built-in
- ✅ Witness pattern support
- ✅ Multi-chain availability

### Why Witness Pattern?
- ✅ Destination locked cryptographically
- ✅ Extensible metadata (extra field)
- ✅ Time-lock support (validAfter)
- ✅ EIP-712 structured signing

### Why CREATE2?
- ✅ Deterministic addresses
- ✅ Multi-chain consistency
- ✅ Easier SDK integration

### Why Custom Errors?
- ✅ 50% gas savings vs require()
- ✅ Better debugging (indexed parameters)
- ✅ Modern Solidity best practice

---

## 🔮 Future Extensions

### Potential Enhancements

1. **Batch Payments**
   ```solidity
   function settleBatch(
       PermitTransferFrom[] calldata permits,
       Witness[] calldata witnesses,
       bytes[] calldata signatures
   ) external;
   ```

2. **Partial Withdrawals**
   ```solidity
   // Allow multiple payments from single permit
   mapping(bytes32 => uint256) public usedAmounts;
   ```

3. **Refund Mechanism**
   ```solidity
   function refund(
       bytes32 permitHash,
       uint256 refundAmount
   ) external;
   ```

---

## 📚 References

- [EIP-712: Typed Structured Data](https://eips.ethereum.org/EIPS/eip-712)
- [EIP-2612: Permit Extension for ERC-20](https://eips.ethereum.org/EIPS/eip-2612)
- [Permit2 Documentation](https://docs.uniswap.org/contracts/permit2/overview)
- [x402 Protocol Spec](https://x402.org)

---

**This architecture enables trustless, gasless payments with cryptographic security guarantees.** 🚀
