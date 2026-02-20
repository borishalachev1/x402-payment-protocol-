# X402 Payment Protocol Guide

## What is X402?

**X402** is an open-source HTTP-native payment protocol built by Coinbase that enables **internet-native payments** for any online resource. It revives the HTTP 402 "Payment Required" status code for blockchain payments.

## Core Concept

Instead of traditional payment gateways, X402 allows:
- 🌐 **Direct HTTP-based payments** - No redirects to payment processors
- ⛓️ **Blockchain-native** - Supports crypto (EVM, Solana) and fiat
- 🔐 **Trustless** - Users control funds via cryptographic signatures
- ⚡ **Gasless for users** - Facilitators pay gas fees
- 🎯 **Simple integration** - 1 line for servers, 1 function for clients

---

## Key Players

1. **Client** - User wanting to pay for a resource
2. **Resource Server** - API/service providing paid content
3. **Facilitator** - Server that verifies and executes payments (handles gas)

---

## How X402 Works

### The Payment Flow

```
1. Client → Resource Server: GET /premium-data
2. Resource Server → Client: 402 Payment Required (with payment options)
3. Client → Resource Server: Request with PAYMENT-SIGNATURE header
4. Resource Server → Facilitator: Verify payment signature
5. Facilitator → Resource Server: Verification response
6. Resource Server → Client: 200 OK (if verified) or execute work
7. Resource Server → Facilitator: Settle payment (execute on blockchain)
8. Facilitator → Blockchain: Submit transaction
9. Blockchain → Facilitator: Confirmation
10. Facilitator → Resource Server: Settlement response
11. Resource Server → Client: PAYMENT-RESPONSE header with receipt
```

### Key Headers

- **`PAYMENT-REQUIRED`** - Server tells client payment options (base64 JSON)
- **`PAYMENT-SIGNATURE`** - Client provides signed payment authorization
- **`PAYMENT-RESPONSE`** - Server returns settlement receipt

---

## Payment Schemes

### 1. `exact` Scheme (EVM)

Transfer an exact amount. Two methods:

#### Option A: EIP-3009 (Recommended for USDC)
- For tokens with native `transferWithAuthorization`
- Truly gasless - no approval needed
- Direct signature authorization

#### Option B: Permit2 (Universal Fallback)
- Works with ANY ERC-20 token
- Uses Uniswap's Permit2 contract + x402Permit2Proxy
- One-time approval required

---

## Security Features

### Trust Minimization
- **User controls destination** - Facilitator cannot redirect funds
- **User controls amount** - Cannot be modified
- **Time-bound signatures** - `validAfter` and `validBefore`
- **Nonce-based** - Prevents replay attacks

### Witness Pattern (Permit2)
The `x402Permit2Proxy` contract enforces that:
- Funds can ONLY go to the address in the `witness.to` field
- Facilitators serve only as transaction broadcasters
- No ability to steal or redirect payments

---

## Implementation Architecture

### For Resource Servers

```typescript
import { paymentMiddleware } from '@x402/express';

app.use(
  paymentMiddleware({
    "GET /weather": {
      accepts: [
        {
          scheme: "exact",
          network: "eip155:84532", // Base Sepolia
          amount: "1000000", // 1 USDC (6 decimals)
          asset: "0x036CbD53842c5426634e7929541eC2318f3dCF7e",
          payTo: "0xYourAddress",
          maxTimeoutSeconds: 60
        }
      ],
      description: "Premium weather data"
    }
  })
);
```

### For Clients

```typescript
import { createX402Client } from '@x402/fetch';

const client = createX402Client({
  wallet: yourWallet,
  facilitator: "https://facilitator.example.com"
});

const data = await client.fetch("https://api.example.com/weather");
// Payment happens automatically if needed
```

---

## EVM Implementation Deep Dive

### EIP-3009 Flow (USDC)

1. **Client signs** `transferWithAuthorization`:
   ```solidity
   function transferWithAuthorization(
       address from,
       address to,
       uint256 value,
       uint256 validAfter,
       uint256 validBefore,
       bytes32 nonce,
       bytes signature
   )
   ```

2. **Facilitator verifies** signature is valid

3. **Facilitator executes** by calling the function (paying gas)

### Permit2 Flow (Any ERC-20)

1. **One-time setup**: User approves Permit2 contract
   - Option A: Direct approval (user pays gas)
   - Option B: Sponsored approval (facilitator pays)
   - Option C: EIP-2612 permit (gasless signature)

2. **Client signs** Permit2 authorization with Witness:
   ```solidity
   permitWitnessTransferFrom(
       PermitTransferFrom permit,
       SignatureTransferDetails transferDetails,
       address owner,
       bytes32 witnessHash,
       string witnessTypeString,
       bytes signature
   )
   ```

3. **Witness enforces destination**:
   ```solidity
   struct Witness {
       address to;         // CANNOT be changed by facilitator
       uint256 validAfter;
       bytes extra;
   }
   ```

4. **Facilitator calls** `x402Permit2Proxy.settle()` (pays gas)

---

## Supported Networks

- **EVM Chains**: Ethereum, Base, Optimism, Arbitrum, Polygon, etc.
- **Solana**: Via SVM implementation
- **Extensible**: Add any blockchain via scheme implementations

---

## Key Contracts

### Canonical Permit2
- Deployed by Uniswap on all major chains
- Address: See [Uniswap docs](https://docs.uniswap.org/contracts/v4/deployments)

### x402Permit2Proxy
- Reference implementation provided in spec
- Deployed via CREATE2 to same address on all chains
- Enforces witness integrity

---

## Benefits

### For Users
✅ No gas fees (facilitator pays)
✅ Funds never leave their control
✅ Works with existing wallets
✅ No account creation

### For Developers
✅ Minimal integration (1-2 lines of code)
✅ No payment processor dependencies
✅ Support multiple tokens/networks
✅ Self-hosted or use facilitator services

### For the Ecosystem
✅ Open standard (not vendor lock-in)
✅ Permissionless (anyone can participate)
✅ Composable (works with existing protocols)
✅ Backwards compatible

---

## Use Cases

- 💰 **Paid APIs** - Charge per request
- 🤖 **AI Services** - Pay per token/inference
- 📊 **Data Services** - Pay for premium data
- 🎮 **Gaming** - Micropayments for items
- 📺 **Content** - Pay-per-view articles/videos
- 🔌 **RPC Nodes** - Pay for blockchain access

---

## Installation

### TypeScript/JavaScript
```bash
# Client
npm install @x402/core @x402/evm @x402/fetch

# Server (Express)
npm install @x402/core @x402/evm @x402/express

# Server (Next.js)
npm install @x402/core @x402/evm @x402/next
```

### Python
```bash
pip install x402
```

### Go
```bash
go get github.com/coinbase/x402/go
```

---

## Resources

- 📖 **Main Repo**: https://github.com/coinbase/x402
- 🌐 **Website**: https://x402.org
- 🏗️ **Ecosystem**: https://x402.org/ecosystem
- 📚 **Specs**: See `specs/` folder in repo

---

## Next Steps

1. **Learn by doing** - Check the examples folder
2. **Deploy a simple server** - Try the Express middleware
3. **Build a client** - Integrate x402 fetch
4. **Get a facilitator** - Use public facilitators or run your own
5. **Join the ecosystem** - Add your project to x402.org/ecosystem
