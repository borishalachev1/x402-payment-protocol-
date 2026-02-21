# 🚀 x402 Payment Protocol - Permit2 Proxy Implementation

[![Solidity](https://img.shields.io/badge/Solidity-0.8.28-blue)](https://soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Built%20with-Foundry-orange)](https://getfoundry.sh/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

A production-grade implementation of the **x402 Payment Protocol** using Uniswap's Permit2 for gasless ERC-20 token payments. This project demonstrates advanced Solidity patterns including witness signatures, EIP-712, and secure payment infrastructure.

---

## 🌟 Features

- ✅ **Gasless Payments** - Users sign off-chain, facilitator pays gas
- ✅ **Destination Integrity** - Cryptographic proof prevents payment hijacking
- ✅ **Multi-Chain Ready** - Deterministic deployment via CREATE2
- ✅ **Production Security** - Comprehensive test coverage and security patterns
- ✅ **Permit2 Integration** - Leverages battle-tested Uniswap infrastructure

---

## 📋 What is x402?

x402 is a payment protocol that enables **HTTP 402 Payment Required** functionality for blockchain transactions. It allows:

- **Buyers** to pay for services using ERC-20 tokens without managing gas
- **Sellers** to receive guaranteed payments with cryptographic proof
- **Facilitators** to coordinate transactions while maintaining security

---

## 🏗️ Architecture

This implementation uses **Permit2 as a witness pattern** to enforce payment destination integrity:

```
User → Signs Permit2 + Witness → Facilitator → Executes → Proxy → Validates Witness → Permit2 → Transfer
```

**Key Security Feature:** The witness pattern ensures that even if a malicious facilitator tries to change the payment destination, the signature validation will fail because the witness data won't match.

---

## 🛠️ Tech Stack

- **Solidity 0.8.28** - Smart contract language
- **Foundry** - Development framework
- **Permit2** - Signature-based token approval
- **EIP-712** - Typed structured data hashing

---

## 🚀 Quick Start

### Prerequisites

- [Foundry](https://getfoundry.sh/) installed
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/borishalachev1/x402-payment-protocol-.git
cd x402-payment-protocol-

# Install dependencies
forge install

# Build contracts
forge build

# Run tests
forge test -vvv
```

---

## 📊 Test Coverage

Run comprehensive tests with:

```bash
forge test -vvv
forge coverage
```

Tests include:
- Basic payment flows
- Edge cases and error conditions
- Security validations
- Gas optimization checks

---

## 📖 Documentation

- **[Quick Start Guide](QUICK_START.md)** - Get started in 5 minutes
- **[Architecture Overview](ARCHITECTURE.md)** - Deep dive into design
- **[Deployment Guide](DEPLOYMENT_GUIDE.md)** - Production deployment steps
- **[Portfolio README](PORTFOLIO_README.md)** - Detailed technical breakdown

---

## 🔐 Security

This is a portfolio/educational project. For production use:

1. Complete professional security audit
2. Update `security@example.com` to real contact
3. Review all TODOs and implement production features
4. Test extensively on testnets

**Found a security issue?** Please contact: security@example.com

---

## 📜 License

This project is licensed under the MIT License - see the LICENSE file for details.

---

## 👤 Author

**Boris Halachev**  
GitHub: [@borishalachev1](https://github.com/borishalachev1)  
Email: aepbobi023@gmail.com

---

## 🔗 Links

- [x402 Protocol](https://x402.org)
- [Permit2 Documentation](https://github.com/Uniswap/permit2)
- [Foundry Book](https://book.getfoundry.sh/)

---

## ⭐ Show Your Support

If you found this project helpful or interesting, please give it a star! ⭐

---

## 🤝 Contributing

This is primarily a portfolio project, but suggestions and feedback are welcome! Feel free to open an issue or submit a pull request.

---

**Built with ❤️ by Boris Halachev**
# x402-payment-protocol-
# x402-payment-protocol-
# x402-payment-protocol-
# x402-payment-protocol-
