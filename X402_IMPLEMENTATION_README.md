# X402 Permit2 Proxy - Production Implementation

A production-grade Solidity implementation of the X402 Payment Protocol's Permit2 Proxy contract, following Cyfrin security standards.

## 📋 Overview

This implementation provides a **trustless, gasless payment system** for ERC-20 tokens using the X402 protocol and Uniswap's Permit2.

### Key Features

✅ **Gasless payments** - Users sign, facilitators pay gas
✅ **Trust-minimized** - Users control destination and amount via cryptographic signatures
✅ **Universal ERC-20 support** - Works with any ERC-20 token
✅ **Witness pattern** - Enforces payment destination integrity
✅ **CREATE2 deployment** - Same address across all EVM chains
✅ **Production-ready** - Follows Cyfrin solskill security standards

## 🏗️ Architecture

```
User (Signs Authorization)
    ↓
Resource Server (Verifies)
    ↓
Facilitator (Pays Gas)
    ↓
x402Permit2Proxy (Enforces Rules)
    ↓
Permit2 Contract
    ↓
ERC-20 Token Transfer
```

## 🔒 Security Features

### Trust Minimization
- ✅ Facilitator **cannot** change payment destination
- ✅ Facilitator **cannot** modify payment amount
- ✅ Facilitator **cannot** steal or redirect funds
- ✅ Time-bound signatures prevent replay attacks
- ✅ Nonce-based authorization prevents double-spending

### Code Quality (Cyfrin Standards)
- ✅ Custom errors with contract name prefix
- ✅ Named imports only
- ✅ Strict pragma for production contracts
- ✅ Immutable variables for gas optimization
- ✅ Events with indexed parameters
- ✅ NatSpec documentation
- ✅ Function ordering by visibility
- ✅ Security contact in contract

## 📦 Installation

### Prerequisites

```bash
# Install Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup

# Install dependencies
forge install
```

### Project Structure

```
.
├── x402Permit2Proxy.sol          # Main contract
├── x402Permit2Proxy.t.sol        # Test suite
├── Deploy.s.sol                  # Deployment script
├── foundry.toml                  # Foundry configuration
├── X402_GUIDE.md                 # Protocol guide
└── X402_IMPLEMENTATION_README.md # This file
```

## 🧪 Testing

This implementation uses **fuzz testing** and the **branching tree technique** as per Cyfrin standards.

### Run Tests

```bash
# Run all tests
forge test

# Run with verbosity
forge test -vvv

# Run specific test
forge test --match-test test_RevertWhen_ValidAfterIsInFuture

# Run with gas reporting
forge test --gas-report

# Run with coverage
forge coverage
```

### Test Coverage

```
settle()
├── when validAfter is in the future
│   └── it should revert with PaymentTooEarly ✅
└── when validAfter is not in the future
    ├── when amount exceeds permitted amount
    │   └── it should revert with AmountExceedsPermitted ✅
    └── when amount is within permitted amount
        ├── when signature is invalid
        │   └── it should revert (handled by Permit2) ✅
        └── when signature is valid
            └── it should transfer tokens and emit event ✅
```

## 🚀 Deployment

### ⚠️ SECURITY CHECKLIST BEFORE MAINNET DEPLOYMENT

- [ ] **Get a professional security audit** - DO NOT SKIP THIS!
- [ ] **Test thoroughly on testnet**
- [ ] **Use Foundry's encrypted keystore** (never plaintext keys)
- [ ] **Verify contract on block explorer**
- [ ] **Review all constructor parameters**
- [ ] **Understand gas costs and implications**

### Setup Private Key (SECURE METHOD)

```bash
# RECOMMENDED: Use Foundry's encrypted keystore
cast wallet import deployer --interactive
# Enter your private key when prompted (hidden input)
# Enter a password to encrypt the keystore

# Then deploy using the account
forge script script/Deploy.s.sol:DeployX402Permit2Proxy \
    --rpc-url $BASE_SEPOLIA_RPC_URL \
    --account deployer \
    --broadcast \
    --verify
```

### Deploy to Base Sepolia (Testnet)

```bash
# Set environment variables
cp .env.example .env
# Edit .env with your values

# Load environment
source .env

# Deploy
forge script script/Deploy.s.sol:DeployX402Permit2Proxy \
    --rpc-url $BASE_SEPOLIA_RPC_URL \
    --account deployer \
    --broadcast \
    --verify
```

### Deploy to Base Mainnet

```bash
# ⚠️ ONLY AFTER AUDIT AND THOROUGH TESTING

forge script script/Deploy.s.sol:DeployX402Permit2Proxy \
    --rpc-url $BASE_RPC_URL \
    --account deployer \
    --broadcast \
    --verify \
    --slow
```

## 📖 Usage Examples

### For Users (Client Side)

```typescript
import { ethers } from 'ethers';

// User signs Permit2 authorization
async function signPayment(wallet, tokenAddress, amount, recipient) {
  const permit2Authorization = {
    permitted: {
      token: tokenAddress,
      amount: amount
    },
    spender: X402_PERMIT2_PROXY_ADDRESS,
    nonce: generateNonce(),
    deadline: Math.floor(Date.now() / 1000) + 3600,
    witness: {
      to: recipient,
      validAfter: Math.floor(Date.now() / 1000) - 60,
      extra: "0x"
    }
  };

  const signature = await wallet._signTypedData(
    domain,
    types,
    permit2Authorization
  );

  return { permit2Authorization, signature };
}
```

### For Resource Servers

```typescript
import { paymentMiddleware } from '@x402/express';

app.use(paymentMiddleware({
  "GET /premium-data": {
    accepts: [{
      scheme: "exact",
      network: "eip155:8453", // Base
      amount: "1000000", // 1 USDC
      asset: "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913", // USDC on Base
      payTo: "0xYourAddress",
      maxTimeoutSeconds: 60,
      extra: {
        assetTransferMethod: "permit2"
      }
    }],
    description: "Premium market data"
  }
}));

app.get('/premium-data', (req, res) => {
  // Payment verified by middleware
  res.json({ data: "premium data here" });
});
```

### For Facilitators

```typescript
import { ethers } from 'ethers';

async function settlePemit2Payment(paymentPayload) {
  const { permit2Authorization, signature } = paymentPayload.payload;
  const { amount } = paymentPayload.accepted;

  // Call x402Permit2Proxy.settle()
  const tx = await proxy.settle(
    {
      permitted: permit2Authorization.permitted,
      nonce: permit2Authorization.nonce,
      deadline: permit2Authorization.deadline
    },
    amount,
    permit2Authorization.from,
    permit2Authorization.witness,
    signature
  );

  await tx.wait();
  return tx.hash;
}
```

## 🔧 Contract Interface

### Main Functions

```solidity
/// @notice Settle a payment using Permit2
function settle(
    ISignatureTransfer.PermitTransferFrom calldata permit,
    uint256 amount,
    address owner,
    Witness calldata witness,
    bytes calldata signature
) external

/// @notice Settle with EIP-2612 permit (gasless approval)
function settleWith2612(
    EIP2612Permit calldata permit2612,
    uint256 amount,
    ISignatureTransfer.PermitTransferFrom calldata permit,
    address owner,
    Witness calldata witness,
    bytes calldata signature
) external
```

### Events

```solidity
event x402PermitTransfer(
    address indexed from,
    address indexed to,
    uint256 amount,
    address indexed asset
);
```

### Custom Errors

```solidity
error x402Permit2Proxy__PaymentTooEarly(uint256 currentTime, uint256 validAfter);
error x402Permit2Proxy__AmountExceedsPermitted(uint256 requested, uint256 permitted);
```

## 🌐 Supported Networks

| Network | Chain ID | Permit2 Address |
|---------|----------|-----------------|
| Ethereum Mainnet | 1 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| Base | 8453 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| Base Sepolia | 84532 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| Optimism | 10 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| Arbitrum | 42161 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| Polygon | 137 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |

## 🔍 Verification

After deployment, verify your contract:

```bash
forge verify-contract \
    <DEPLOYED_ADDRESS> \
    x402Permit2Proxy \
    --chain-id <CHAIN_ID> \
    --constructor-args $(cast abi-encode "constructor(address)" <PERMIT2_ADDRESS>) \
    --etherscan-api-key $ETHERSCAN_API_KEY
```

## 📚 Resources

- [X402 Protocol](https://github.com/coinbase/x402)
- [X402 Website](https://x402.org)
- [Permit2 Docs](https://docs.uniswap.org/contracts/permit2/overview)
- [Cyfrin Security](https://www.cyfrin.io/)
- [Foundry Book](https://book.getfoundry.sh/)

## 🛡️ Security

### Audit Status
⚠️ **This contract has NOT been audited yet.**

**Before mainnet deployment:**
1. Get a professional security audit from firms like:
   - [Cyfrin](https://www.cyfrin.io/)
   - [Trail of Bits](https://www.trailofbits.com/)
   - [OpenZeppelin](https://www.openzeppelin.com/security-audits)
   - [Consensys Diligence](https://consensys.net/diligence/)

2. Consider a bug bounty program

### Report Security Issues
**Security Contact:** security@example.com (Update this in the contract!)

Please report security vulnerabilities responsibly.

## 📄 License

MIT License - See contract for details

## 👥 Authors

- Implementation by Cyfrin/X402 Standards
- Protocol by Coinbase

## 🙏 Acknowledgments

- Coinbase for the X402 protocol
- Uniswap for Permit2
- Cyfrin for security standards (solskill)
- Patrick Collins and the Cyfrin team

---

**⚠️ CRITICAL REMINDER:**

This is a smart contract handling financial transactions. **NEVER deploy to mainnet without:**
1. ✅ Professional security audit
2. ✅ Thorough testing on testnet
3. ✅ Using encrypted private key storage
4. ✅ Understanding all implications

**When in doubt, get an audit. Always.**
