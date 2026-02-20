# 🚀 X402 Permit2 Proxy - Deployment & Usage Guide

## 📋 Table of Contents
1. [What is x402Permit2Proxy?](#what-is-x402permit2proxy)
2. [How It Works](#how-it-works)
3. [Prerequisites](#prerequisites)
4. [Deployment Steps](#deployment-steps)
5. [Usage Examples](#usage-examples)
6. [Security Checklist](#security-checklist)
7. [Troubleshooting](#troubleshooting)

---

## 🎯 What is x402Permit2Proxy?

The `x402Permit2Proxy` is a **production-grade smart contract** that enables **gasless ERC-20 token payments** using Uniswap's Permit2 protocol. It's designed for the x402 payment standard - an open protocol for internet-native payments.

### Key Features:
- ✅ **Gasless Payments**: Users sign transactions, facilitators pay gas
- ✅ **Destination Integrity**: Payments guaranteed to go to intended recipient
- ✅ **Multi-Chain**: Deploy to same address across all EVM chains (CREATE2)
- ✅ **Two Settlement Methods**: Standard Permit2 + EIP-2612 extension
- ✅ **Auditable**: Clear events, custom errors, comprehensive testing

---

## ⚙️ How It Works

### The x402 Payment Flow

```
┌─────────┐         ┌──────────────┐         ┌─────────────┐         ┌────────────┐
│  Client │────1───>│ Resource     │────2───>│ Facilitator │────3───>│ Blockchain │
│  (User) │         │ Server (API) │         │  (Relayer)  │         │  (Permit2) │
└─────────┘         └──────────────┘         └─────────────┘         └────────────┘
                           │                        │
                           └────────4───────────────┘
                              (Returns resource)
```

### Step-by-Step:

1. **Client Requests Resource**: User wants to access a paid API endpoint
2. **Server Requires Payment**: Returns `402 Payment Required` with payment details
3. **Client Signs Permit**: User signs a Permit2 signature (no gas!)
4. **Facilitator Settles**: Facilitator calls `settle()` on x402Permit2Proxy (pays gas)
5. **Payment Executes**: Permit2 transfers tokens from user → recipient
6. **Server Delivers**: Resource server provides the requested resource

### Two Settlement Methods:

#### Method 1: Standard Settlement
```solidity
settle(permit, amount, owner, witness, signature)
```
- User must have pre-approved Permit2 to spend their tokens
- One signature needed

#### Method 2: EIP-2612 Gas Sponsoring
```solidity
settleWith2612(permit2612, amount, permit, owner, witness, signature)
```
- User signs BOTH EIP-2612 permit AND Permit2 signature
- Fully gasless - no prior approval needed
- Two signatures needed (can be batched)

---

## 📦 Prerequisites

### 1. Install Foundry
```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### 2. Clone & Setup
```bash
# Navigate to your project
cd your-project

# Install dependencies
forge install

# This will install:
# - Permit2 (Uniswap)
# - forge-std (testing)
```

### 3. Setup Environment Variables
```bash
# Copy example
cp .env.example .env

# Edit .env with your values
nano .env
```

Required variables:
```bash
# RPC URLs
BASE_SEPOLIA_RPC_URL=https://sepolia.base.org
BASE_RPC_URL=https://mainnet.base.org

# API Keys (for verification)
BASESCAN_API_KEY=your_basescan_api_key

# NEVER put real private keys in .env!
# Use encrypted keystore (see below)
```

### 4. Setup Secure Keystore (CRITICAL!)
```bash
# Create encrypted wallet
cast wallet import deployer --interactive
# Enter your private key when prompted
# Set a password

# Verify it worked
cast wallet list
```

---

## 🚀 Deployment Steps

### Step 1: Run Tests (ALWAYS!)
```bash
# Run full test suite
forge test -vvv

# Run with gas reporting
forge test --gas-report

# Run specific test
forge test --match-test testSettle -vvv
```

Expected output:
```
[✓] testSettle (gas: ~150000)
[✓] testSettleWith2612 (gas: ~200000)
[✓] testRevertPaymentTooEarly
[✓] testRevertAmountExceedsPermitted
```

### Step 2: Deploy to Testnet (Base Sepolia)
```bash
# Using encrypted keystore (RECOMMENDED)
forge script script/Deploy.s.sol:DeployX402Permit2Proxy \
  --rpc-url base_sepolia \
  --account deployer \
  --sender 0xYourAddress \
  --broadcast \
  --verify

# Or with environment variable (NOT RECOMMENDED for production)
forge script script/Deploy.s.sol:DeployX402Permit2Proxy \
  --rpc-url base_sepolia \
  --broadcast \
  --verify
```

### Step 3: Verify Deployment
The script will output:
```
=== x402Permit2Proxy Deployment ===
Chain ID: 84532
Permit2 Address: 0x000000000022D473030F116dDEE9F6B43aC78BA3
Deployer: 0xYourAddress

=== Deployment Successful ===
x402Permit2Proxy deployed at: 0x1234...5678
```

**Save this address!** You'll need it for integration.

### Step 4: Verify on Block Explorer
```bash
# The script outputs the verification command
forge verify-contract 0x1234...5678 x402Permit2Proxy \
  --chain-id 84532 \
  --constructor-args $(cast abi-encode "constructor(address)" 0x000000000022D473030F116dDEE9F6B43aC78BA3)
```

### Step 5: Deploy to Mainnet (After Audit!)

⚠️ **CRITICAL**: Get a professional security audit first!

```bash
# Deploy to Base Mainnet
forge script script/Deploy.s.sol:DeployX402Permit2Proxy \
  --rpc-url base \
  --account deployer \
  --sender 0xYourAddress \
  --broadcast \
  --verify \
  --slow  # Use slow mode to avoid nonce issues
```

### Supported Chains:
The deployment script supports:
- ✅ Ethereum Mainnet (Chain ID: 1)
- ✅ Base Mainnet (Chain ID: 8453)
- ✅ Base Sepolia (Chain ID: 84532)
- ✅ Optimism (Chain ID: 10)
- ✅ Arbitrum One (Chain ID: 42161)
- ✅ Polygon (Chain ID: 137)

All will deploy to the **same address** (CREATE2)!

---

## 💻 Usage Examples

### Example 1: Client Creates Payment

```javascript
// 1. Client receives 402 from server
const paymentRequired = {
  recipient: "0xRecipientAddress",
  amount: "1000000", // 1 USDC (6 decimals)
  token: "0xUSDC_Address",
  deadline: Math.floor(Date.now() / 1000) + 3600, // 1 hour
  validAfter: Math.floor(Date.now() / 1000), // Now
};

// 2. Client signs Permit2 signature
const permit = {
  permitted: {
    token: paymentRequired.token,
    amount: paymentRequired.amount,
  },
  spender: "0xProxyAddress", // x402Permit2Proxy
  nonce: await getPermit2Nonce(),
  deadline: paymentRequired.deadline,
};

const witness = {
  to: paymentRequired.recipient,
  validAfter: paymentRequired.validAfter,
  extra: "0x", // Optional metadata
};

const signature = await wallet.signTypedData(/* EIP-712 data */);

// 3. Send to server
fetch("/api/resource", {
  headers: {
    "PAYMENT-SIGNATURE": btoa(JSON.stringify({
      permit,
      witness,
      signature,
      amount: paymentRequired.amount,
    })),
  },
});
```

### Example 2: Facilitator Settles Payment

```javascript
// Facilitator receives payment payload from server
const { permit, witness, signature, amount, owner } = paymentPayload;

// Call the proxy contract
const tx = await x402Permit2Proxy.settle(
  permit,
  amount,
  owner,
  witness,
  signature
);

await tx.wait();
console.log("Payment settled! Tx:", tx.hash);
```

### Example 3: Using EIP-2612 (Fully Gasless)

```javascript
// Client signs TWO signatures:

// 1. EIP-2612 Permit (approve Permit2)
const permit2612 = {
  value: amount,
  deadline: deadline,
  v, r, s, // From signature
};

// 2. Permit2 Signature (same as before)

// Facilitator calls:
const tx = await x402Permit2Proxy.settleWith2612(
  permit2612,
  amount,
  permit,
  owner,
  witness,
  signature
);
```

---

## 🔒 Security Checklist

### Before Deploying to Mainnet:

- [ ] ✅ Professional security audit completed
- [ ] ✅ All tests passing (100% coverage)
- [ ] ✅ Deployed and tested on testnet
- [ ] ✅ Using encrypted keystore (NOT plaintext keys)
- [ ] ✅ Verified Permit2 address for target chain
- [ ] ✅ Contract verified on block explorer
- [ ] ✅ Multisig setup for any admin functions (if applicable)
- [ ] ✅ Emergency pause mechanism tested (if applicable)
- [ ] ✅ Monitoring and alerting configured

### Best Practices:

1. **Never use `.env` for mainnet private keys**
   - Use `cast wallet import` instead
   - Use hardware wallets for high-value deployments

2. **Verify Permit2 Address**
   - Double-check the Permit2 address matches official deployments
   - See: https://docs.uniswap.org/contracts/permit2/reference/deployments

3. **Test Edge Cases**
   - Expired deadlines
   - Invalid signatures
   - Insufficient balances
   - Replay attacks

4. **Monitor Events**
   - Listen for `x402PermitTransfer` events
   - Alert on unusual patterns

---

## 🔧 Troubleshooting

### Issue 1: "Unsupported chain" Error
```bash
Error: Unsupported chain - please add Permit2 address for this chain
```

**Solution**: Add the Permit2 address for your chain in `Deploy.s.sol`:
```solidity
function _getPermit2AddressForChain(uint256 chainId) internal pure returns (address) {
    if (chainId == YOUR_CHAIN_ID) return PERMIT2_YOUR_CHAIN;
    // ...
}
```

### Issue 2: Verification Fails
```bash
Error: Failed to verify contract
```

**Solution**: Manually verify with constructor args:
```bash
forge verify-contract <address> x402Permit2Proxy \
  --chain-id <id> \
  --constructor-args $(cast abi-encode "constructor(address)" <permit2_address>)
```

### Issue 3: "Payment Too Early" Error
```bash
Error: x402Permit2Proxy__PaymentTooEarly(1234, 5678)
```

**Solution**: The `validAfter` timestamp hasn't been reached yet. Wait or adjust the timestamp.

### Issue 4: "Amount Exceeds Permitted" Error
```bash
Error: x402Permit2Proxy__AmountExceedsPermitted(1000, 500)
```

**Solution**: The requested amount (1000) exceeds the permitted amount (500). Adjust the payment amount.

### Issue 5: Gas Estimation Fails
```bash
Error: cannot estimate gas
```

**Solution**: 
- Check user has sufficient token balance
- Check Permit2 is approved (for standard settle)
- Check signature is valid
- Check deadline hasn't expired

---

## 📚 Additional Resources

### Documentation
- [X402 Specification](./specs/x402-specification-v2.md)
- [Exact EVM Scheme](./specs/schemes/exact/scheme_exact_evm.md)
- [Permit2 Docs](https://docs.uniswap.org/contracts/permit2/overview)

### Examples
- TypeScript Client: `./x402/examples/typescript/clients/`
- Python Client: `./x402/examples/python/clients/`
- Go Client: `./x402/examples/go/clients/`

### Testing
```bash
# Run tests with coverage
forge coverage

# Run tests with traces
forge test -vvvv

# Run specific test file
forge test --match-path test/x402Permit2Proxy.t.sol
```

---

## 🎉 Success!

You've now deployed the x402Permit2Proxy! Next steps:

1. **Integrate with your API/Resource Server**
   - See examples in `./x402/examples/`
   - Choose your framework (Express, FastAPI, Flask, etc.)

2. **Setup a Facilitator**
   - Use Coinbase's facilitator or run your own
   - See `./x402/examples/*/facilitator/`

3. **Build Client Integration**
   - Add payment headers to requests
   - Handle 402 responses
   - Sign Permit2 signatures

4. **Monitor & Iterate**
   - Watch for payment events
   - Optimize gas costs
   - Improve UX

---

## 📞 Support

- **Issues**: [GitHub Issues](https://github.com/coinbase/x402/issues)
- **Docs**: [x402.org](https://x402.org)
- **Security**: See [SECURITY.md](./x402/SECURITY.md)

---

**Built with ❤️ for the x402 payment protocol**
