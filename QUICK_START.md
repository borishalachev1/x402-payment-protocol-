# Quick Start Guide

Get this contract deployed to Base Sepolia testnet.

## Prerequisites

You'll need:
- [Foundry](https://getfoundry.sh/) installed
- Git
- A wallet (MetaMask works)
- Testnet ETH from [Base Sepolia Faucet](https://www.coinbase.com/faucets/base-ethereum-goerli-faucet)
- [BaseScan API key](https://basescan.org/myapikey) for verification

## Setup

```bash
git clone https://github.com/borishalachev1/x402-payment-protocol-.git
cd x402-payment-protocol-
forge install
```

## Configuration

Create a `.env` file:

```bash
cp .env.example .env
```

Edit `.env` with your values:

```env
PRIVATE_KEY=0x...  # Your wallet private key (keep this secret!)
BASESCAN_API_KEY=...  # For contract verification
BASE_SEPOLIA_RPC_URL=https://sepolia.base.org
```

## Testing

```bash
forge test -vvv
```

All tests should pass. If you want to check coverage:

```bash
forge coverage
```

## Deployment

Run this to deploy to Base Sepolia testnet:

```bash
forge script script/Deploy.s.sol:Deploy \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --broadcast \
  --verify \
  -vvvv
```

This will:
1. Deploy using CREATE2 (same address on all chains)
2. Verify the contract on BaseScan
3. Save deployment info to `broadcast/`

You'll see output like:

```
Contract Address: 0x1111...
✅ Contract verification successful
```

## Verification

Go to [BaseScan Sepolia](https://sepolia.basescan.org/) and search for your contract address.

You should see verified source code with Read/Write tabs available.

## Using the contract

You can interact with it through:
- BaseScan's web interface (Read/Write tabs)
- Command line with cast:
  ```bash
  cast call <CONTRACT_ADDRESS> "PERMIT2()" --rpc-url $BASE_SEPOLIA_RPC_URL
  ```
- Integration via ethers.js or viem

## Next steps

### Deploy to other networks

The same deployment script works on:
- Ethereum mainnet/Sepolia
- Base mainnet
- Polygon, Arbitrum, Optimism

Just change the RPC URL and network in your `.env`.

### Integration

Check the x402 protocol documentation for examples of integrating this contract into applications.

The contract accepts Permit2 signatures with witness data to enable gasless payments while preventing payment redirection attacks.
