# 🚀 x402 Permit2 Proxy - Gasless ERC-20 Payment Infrastructure

> **Production-grade smart contract enabling gasless, secure ERC-20 payments for the x402 payment protocol**

[![Solidity](https://img.shields.io/badge/Solidity-0.8.28-blue)](https://soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Built%20with-Foundry-orange)](https://getfoundry.sh/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## 📋 Table of Contents

- [Overview](#overview)
- [Key Features](#key-features)
- [Technical Architecture](#technical-architecture)
- [Smart Contract Details](#smart-contract-details)
- [Deployment](#deployment)
- [Security Considerations](#security-considerations)
- [Testing](#testing)
- [Live Deployments](#live-deployments)

---

## 🎯 Overview

This repository implements a **Permit2-based proxy contract** for the [x402 payment protocol](https://x402.org), enabling **gasless ERC-20 token transfers** with **destination integrity guarantees**.

### The Problem It Solves

Traditional ERC-20 payments require:

1. Gas fees from the sender
2. Two transactions (approve + transferFrom)
3. Trust that the intermediary won't redirect funds

### Our Solution

- ✅ **Zero gas fees** for the payer (facilitator pays)
- ✅ **Single signature** for payment
- ✅ **Cryptographic destination locking** via EIP-712 witness pattern
- ✅ **Multi-chain deployment** with deterministic addresses (CREATE2)

---

## ⚡ Key Features

### 1. **Gasless Payments**

Users sign permits off-chain; facilitators submit transactions on-chain.

### 2. **Destination Integrity**

The `Witness` struct locks the payment destination cryptographically:

```solidity
struct Witness {
    address to;        // Locked destination - cannot be changed
    uint256 validAfter; // Time-lock for scheduled payments
    bytes extra;       // Extensible metadata
}
```

### 3. **Dual Settlement Modes**

| Mode               | Use Case            | Signatures          | Gas Payer   |
| ------------------ | ------------------- | ------------------- | ----------- |
| **Standard** | Pre-approved tokens | 1 (Permit2)         | Facilitator |
| **EIP-2612** | First-time payments | 2 (ERC20 + Permit2) | Facilitator |

### 4. **CREATE2 Deployment**

Same contract address across all EVM chains for seamless multi-chain integration.

---

## 🏗️ Technical Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     x402 Payment Flow                        │
└─────────────────────────────────────────────────────────────┘

1. User signs payment permit (off-chain)
           ↓
2. Facilitator calls settle() with signature
           ↓
3. x402Permit2Proxy verifies witness hash
           ↓
4. Permit2 executes token transfer
           ↓
5. Tokens go ONLY to witness.to address
```

### Key Components

```solidity
contract x402Permit2Proxy {
    // Immutable reference to canonical Permit2
    ISignatureTransfer public immutable PERMIT2;
  
    // Standard settlement
    function settle(
        ISignatureTransfer.PermitTransferFrom calldata permit,
        uint256 amount,
        address owner,
        Witness calldata witness,
        bytes calldata signature
    ) external;
  
    // EIP-2612 enhanced settlement (fully gasless)
    function settleWith2612(
        EIP2612Permit calldata permit2612,
        uint256 amount,
        ISignatureTransfer.PermitTransferFrom calldata permit,
        address owner,
        Witness calldata witness,
        bytes calldata signature
    ) external;
}
```

---

## 🔐 Smart Contract Details

### Witness Pattern (EIP-712)

The contract uses EIP-712 structured data signing to bind the payment destination:

```solidity
bytes32 witnessHash = keccak256(
    abi.encode(
        WITNESS_TYPEHASH, 
        keccak256(witness.extra), 
        witness.to,           // ← Destination locked here
        witness.validAfter
    )
);
```

**Security Guarantee:** Even if a malicious facilitator modifies the transaction, Permit2 will reject any signature where `witness.to` doesn't match the original signed value.

### Gas Optimizations

- `immutable` variables (PERMIT2)
- `calldata` instead of `memory` for parameters
- Early revert with custom errors
- Single SSTORE for event emission

### Custom Errors

```solidity
error x402Permit2Proxy__PaymentTooEarly(uint256 currentTime, uint256 validAfter);
error x402Permit2Proxy__AmountExceedsPermitted(uint256 requested, uint256 permitted);
```

Saves ~50% gas vs `require()` with string messages.

---

## 🚀 Deployment

### Prerequisites

```bash
# Install Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup

# Install dependencies
forge install
```

### Environment Setup

```bash
# Copy example environment
cp .env.example .env

# Create secure keystore (NEVER use plaintext keys!)
cast wallet import deployer --interactive
```

### Deploy to Testnet (Base Sepolia)

```bash
# Run tests first
forge test -vvv

# Deploy with verification
forge script script/Deploy.s.sol:DeployX402Permit2Proxy \
  --rpc-url base_sepolia \
  --account deployer \
  --broadcast \
  --verify
```

### Supported Networks

The deployment script supports:

- Ethereum Mainnet (Chain ID: 1)
- Base (Chain ID: 8453)
- Base Sepolia (Chain ID: 84532)
- Optimism (Chain ID: 10)
- Arbitrum One (Chain ID: 42161)
- Polygon (Chain ID: 137)

All using the canonical Permit2 address: `0x000000000022D473030F116dDEE9F6B43aC78BA3`

---

## 🛡️ Security Considerations

### Auditing Status

⚠️ **This contract is NOT audited.** Do not deploy to mainnet without a professional security audit.

### Security Features Implemented

✅ **Checks-Effects-Interactions** pattern
✅ **Reentrancy-safe** (external calls at the end)
✅ **Custom errors** for gas efficiency
✅ **Input validation** (time-locks, amount checks)
✅ **Immutable dependencies** (Permit2 address)
✅ **No admin functions** (fully trustless)

### Attack Vectors Considered

| Attack                             | Mitigation                              |
| ---------------------------------- | --------------------------------------- |
| **Destination manipulation** | Witness hash binds `to` address       |
| **Replay attacks**           | Permit2 handles nonces                  |
| **Front-running**            | EIP-712 signatures prevent modification |
| **Reentrancy**               | No state changes after external calls   |

---

## 🧪 Testing

### Run Tests

```bash
# All tests with verbose output
forge test -vvv

# Gas report
forge test --gas-report

# Coverage
forge coverage
```

### Test Coverage

- ✅ Standard settlement flow
- ✅ EIP-2612 settlement flow
- ✅ Time-lock enforcement
- ✅ Amount validation
- ✅ Event emission
- ✅ Witness hash integrity
- ✅ Revert conditions

### Example Test Output

```
[PASS] testSettle_Success() (gas: 143821)
[PASS] testSettle_RevertsWhenPaymentTooEarly() (gas: 42108)
[PASS] testSettle_RevertsWhenAmountExceedsPermitted() (gas: 43291)
[PASS] testSettleWith2612_Success() (gas: 198445)
```

---

## 🌐 Live Deployments

### Testnet

| Network      | Address   | Explorer                                                    |
| ------------ | --------- | ----------------------------------------------------------- |
| Base Sepolia | `0x...` | [View on BaseScan](https://sepolia.basescan.org/address/0x...) |

*Deploy to testnet first before updating this table*

### Mainnet

⚠️ **Not deployed** - Awaiting professional security audit

---

## 📚 Additional Resources

- [x402 Protocol Specification](./x402_exact_evm.md)
- [Implementation Guide](./X402_IMPLEMENTATION_README.md)
- [Deployment Guide](./DEPLOYMENT_GUIDE.md)
- [Permit2 Documentation](https://docs.uniswap.org/contracts/permit2/overview)
- [EIP-712 Specification](https://eips.ethereum.org/EIPS/eip-712)

## 📄 License

MIT License - see [LICENSE](LICENSE) file

---

## 👤 Author

**Boris Halachev** ([@borishalachev1](https://github.com/borishalachev1))

Built as a technical demonstration of advanced Solidity patterns:

- Permit2 integration
- EIP-712 witness signatures
- Gasless transaction infrastructure
- Multi-chain deterministic deployment

**Portfolio Project** | Demonstrating production-grade smart contract development

---

## 🔗 Links

- [x402 Protocol](https://x402.org)
- [Permit2 by Uniswap](https://github.com/Uniswap/permit2)
- [Foundry](https://getfoundry.sh/)

---

**⭐ If this helped you understand Permit2 or x402, please star the repo!**
