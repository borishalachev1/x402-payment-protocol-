# x402 Permit2 Proxy

[![Solidity](https://img.shields.io/badge/Solidity-0.8.28-blue)](https://soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Built%20with-Foundry-orange)](https://getfoundry.sh/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

A smart contract implementation enabling gasless ERC-20 payments through the x402 protocol using Uniswap's Permit2.

## What is this?

This contract lets users pay for services with ERC-20 tokens without needing ETH for gas fees. A facilitator submits the transaction on their behalf, but the payment destination is cryptographically locked to prevent tampering.

It uses Permit2's witness pattern - think of it as a sealed envelope that contains both the payment approval and the recipient's address. If anyone tries to redirect the payment, the seal breaks and the transaction fails.

## How it works

1. User signs a Permit2 message off-chain (no gas cost)
2. Facilitator submits the signed message to the blockchain (they pay gas)
3. Contract verifies the witness data matches the intended recipient
4. Permit2 executes the token transfer

The key innovation: even if the facilitator is malicious, they can't change where the money goes.

## Quick start

```bash
git clone https://github.com/borishalachev1/x402-payment-protocol-.git
cd x402-payment-protocol-
forge install
forge build
forge test -vvv
```

## Testing

```bash
# Run all tests with verbose output
forge test -vvv

# Check coverage
forge coverage
```

## Deployment

The contract uses CREATE2 for deterministic deployment across chains. See [QUICK_START.md](QUICK_START.md) for deployment instructions.

Supported networks:
- Ethereum Mainnet/Sepolia
- Base Mainnet/Sepolia
- Polygon, Arbitrum, Optimism

## Documentation

- [QUICK_START.md](QUICK_START.md) - Setup and deployment
- [ARCHITECTURE.md](ARCHITECTURE.md) - Technical design details

## Security notes

This is a portfolio/demonstration project. Before production use:
- Get a professional security audit
- Test thoroughly on testnets
- Review all assumptions about Permit2 integration

## Tech stack

- Solidity 0.8.28
- Foundry for development and testing
- Permit2 for signature-based approvals
- EIP-712 for typed data hashing

## Author

Boris Halachev  
[@borishalachev1](https://github.com/borishalachev1)

## License

MIT
