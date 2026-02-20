# 🚀 COMPLETE x402 TUTORIAL - Accept & Make Payments + Deploy Contract

## 📋 Table of Contents
1. [Part 1: Accept Payments (Server)](#part-1-accept-payments-server)
2. [Part 2: Make Payments (Client)](#part-2-make-payments-client)
3. [Part 3: Deploy Smart Contract](#part-3-deploy-smart-contract)

---

# Part 1: Accept Payments (Server) 💰

## 🎯 What We're Building
A simple API server that charges **$0.001 per request** and accepts crypto payments.

## 📦 Step 1: Setup Your Project

```bash
# Create a new directory
mkdir my-x402-server
cd my-x402-server

# Initialize npm project
npm init -y

# Install dependencies
npm install express @x402/express @x402/core @x402/evm @x402/svm dotenv
npm install -D typescript @types/express @types/node tsx
```

## 📝 Step 2: Create Your Server Code

Create `server.ts`:

```typescript
import { config } from "dotenv";
import express from "express";
import { paymentMiddleware, x402ResourceServer } from "@x402/express";
import { ExactEvmScheme } from "@x402/evm/exact/server";
import { HTTPFacilitatorClient } from "@x402/core/server";

config(); // Load .env file

// Your wallet address where you'll receive payments
const myWalletAddress = process.env.MY_WALLET_ADDRESS as `0x${string}`;
const facilitatorUrl = process.env.FACILITATOR_URL || "https://facilitator.x402.org";

if (!myWalletAddress) {
  console.error("❌ MY_WALLET_ADDRESS is required in .env file!");
  process.exit(1);
}

const app = express();
const facilitatorClient = new HTTPFacilitatorClient({ url: facilitatorUrl });

// Setup payment middleware
app.use(
  paymentMiddleware(
    {
      "GET /weather": {
        accepts: [
          {
            scheme: "exact",           // Pay exact amount
            price: "$0.001",           // 1/10th of a cent per request
            network: "eip155:84532",   // Base Sepolia testnet
            payTo: myWalletAddress,    // YOUR wallet
          },
        ],
        description: "Get weather data",
        mimeType: "application/json",
      },
    },
    new x402ResourceServer(facilitatorClient)
      .register("eip155:84532", new ExactEvmScheme())
  )
);

// Your actual API endpoint (protected by payment)
app.get("/weather", (req, res) => {
  res.json({
    location: "San Francisco",
    weather: "sunny",
    temperature: 72,
    timestamp: new Date().toISOString()
  });
});

// Start server
const PORT = 4021;
app.listen(PORT, () => {
  console.log(`✅ Server running at http://localhost:${PORT}`);
  console.log(`💰 Accepting payments to: ${myWalletAddress}`);
  console.log(`🌐 Using facilitator: ${facilitatorUrl}`);
});
```

## 🔐 Step 3: Create .env File

Create `.env`:

```bash
# Your wallet address (where you receive payments)
MY_WALLET_ADDRESS=0xYourWalletAddressHere

# Facilitator URL (handles payment verification)
FACILITATOR_URL=https://facilitator.x402.org
```

## ▶️ Step 4: Run Your Server

```bash
# Run with tsx (TypeScript executor)
npx tsx server.ts
```

You should see:
```
✅ Server running at http://localhost:4021
💰 Accepting payments to: 0xYour...Address
🌐 Using facilitator: https://facilitator.x402.org
```

## 🎉 Congratulations!
Your server is now accepting crypto payments! Anyone who calls `/weather` will need to pay $0.001 in crypto.

---

# Part 2: Make Payments (Client) 💳

## 🎯 What We're Building
A client that automatically pays for API requests with crypto.

## 📦 Step 1: Setup Client Project

```bash
# Create new directory
mkdir my-x402-client
cd my-x402-client

# Initialize npm
npm init -y

# Install dependencies
npm install axios @x402/axios @x402/core @x402/evm viem @scure/base dotenv
npm install -D typescript @types/node tsx
```

## 📝 Step 2: Create Client Code

Create `client.ts`:

```typescript
import { config } from "dotenv";
import axios from "axios";
import { x402Client, wrapAxiosWithPayment, x402HTTPClient } from "@x402/axios";
import { registerExactEvmScheme } from "@x402/evm/exact/client";
import { privateKeyToAccount } from "viem/accounts";

config();

const myPrivateKey = process.env.MY_PRIVATE_KEY as `0x${string}`;
const serverUrl = process.env.SERVER_URL || "http://localhost:4021";

if (!myPrivateKey) {
  console.error("❌ MY_PRIVATE_KEY is required!");
  process.exit(1);
}

async function main() {
  console.log("🚀 Starting x402 payment client...\n");

  // 1. Create signer from your private key
  const signer = privateKeyToAccount(myPrivateKey);
  console.log(`💳 Paying from wallet: ${signer.address}\n`);

  // 2. Create x402 client and register payment methods
  const client = new x402Client();
  registerExactEvmScheme(client, { signer });

  // 3. Wrap axios with payment capability
  const api = wrapAxiosWithPayment(axios.create(), client);

  // 4. Make request (payment happens automatically!)
  console.log(`📡 Making request to: ${serverUrl}/weather`);
  console.log("⏳ Processing payment...\n");

  try {
    const response = await api.get(`${serverUrl}/weather`);
    
    console.log("✅ Payment successful!");
    console.log("📦 Response data:", response.data);

    // Get payment details
    const paymentResponse = new x402HTTPClient(client).getPaymentSettleResponse(
      name => response.headers[name.toLowerCase()]
    );
    
    if (paymentResponse) {
      console.log("\n💰 Payment Details:");
      console.log("   Transaction:", paymentResponse.txHash);
      console.log("   Network:", paymentResponse.network);
    }

  } catch (error: any) {
    console.error("❌ Error:", error.response?.data || error.message);
  }
}

main();
```

## 🔐 Step 3: Create .env File

Create `.env`:

```bash
# Your private key (for signing payments)
MY_PRIVATE_KEY=0xYourPrivateKeyHere

# Server URL
SERVER_URL=http://localhost:4021
```

## ▶️ Step 4: Run Your Client

```bash
npx tsx client.ts
```

You should see:
```
🚀 Starting x402 payment client...
💳 Paying from wallet: 0xYour...Address
📡 Making request to: http://localhost:4021/weather
⏳ Processing payment...
✅ Payment successful!
📦 Response data: { location: 'San Francisco', weather: 'sunny', ... }
💰 Payment Details:
   Transaction: 0x123...
   Network: eip155:84532
```

## 🎉 Congratulations!
You just made an automatic crypto payment! The client paid $0.001 and got the weather data.

---

# Part 3: Deploy Smart Contract 🚀

## 🎯 What We're Deploying
The `x402Permit2Proxy` contract that enables **gasless payments** using Permit2.

## 📦 Step 1: Install Foundry

```bash
# On macOS/Linux
curl -L https://foundry.paradigm.xyz | bash
foundryup

# On Windows (use WSL or Git Bash)
curl -L https://foundry.paradigm.xyz | bash
foundryup

# Verify installation
forge --version
```

## 🔧 Step 2: Install Dependencies

```bash
# Navigate to the contract directory (where foundry.toml is)
cd /path/to/workspace

# Install dependencies
forge install
```

## 🧪 Step 3: Test the Contract

```bash
# Run all tests
forge test -vvv

# You should see all tests passing ✅
```

## 🔑 Step 4: Create a Wallet (SECURE METHOD)

**⚠️ NEVER put private keys in .env files for production!**

```bash
# Create a new wallet and save it securely
cast wallet new

# You'll see:
# Address:     0x1234...5678
# Private key: 0xabcd...ef01
```

**✏️ Write down BOTH the address and private key on paper!**

Now import it to Foundry's encrypted keystore:

```bash
cast wallet import deployer --interactive

# It will ask for:
# - Your private key (paste the one from above)
# - A password (choose a STRONG password)
```

## 💰 Step 5: Get Testnet Funds

1. **Copy your wallet address** (from Step 4)
2. **Visit Base Sepolia Faucet:**
   - https://www.coinbase.com/faucets/base-ethereum-sepolia-faucet
   - OR: https://faucet.quicknode.com/base/sepolia
3. **Paste your address** and request funds
4. **Wait 1-2 minutes**

**Check your balance:**
```bash
cast balance 0xYourAddressHere --rpc-url https://sepolia.base.org
```

You should see something like: `500000000000000000` (0.5 ETH)

## 🔐 Step 6: Create .env File

Create `.env` in the root directory:

```bash
# RPC URLs
BASE_SEPOLIA_RPC_URL=https://sepolia.base.org

# API Keys for contract verification (get free key from basescan.org)
BASESCAN_API_KEY=YourApiKeyHere

# Only for testing with Foundry's built-in test wallet
# DO NOT USE THIS KEY IN PRODUCTION - IT'S PUBLIC!
PRIVATE_KEY=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80
```

## 🚀 Step 7: Deploy to Testnet

```bash
# Deploy to Base Sepolia
forge script script/Deploy.s.sol:DeployX402Permit2Proxy \
  --rpc-url base_sepolia \
  --account deployer \
  --sender 0xYourAddressFromStep4 \
  --broadcast \
  --verify

# It will ask for your password (from Step 4)
```

**What happens:**
1. Foundry compiles the contract
2. Asks for your keystore password
3. Deploys to Base Sepolia testnet
4. Verifies on BaseScan automatically

## ✅ Step 8: Verify Deployment

You'll see output like:
```
=== x402Permit2Proxy Deployment ===
Chain ID: 84532
Permit2 Address: 0x000000000022D473030F116dDEE9F6B43aC78BA3
Deployer: 0xYour...Address

=== Deployment Successful ===
x402Permit2Proxy deployed at: 0x7890...abcd
```

**Visit BaseScan to see your contract:**
```
https://sepolia.basescan.org/address/0xYourContractAddress
```

## 🎉 Congratulations!
Your smart contract is now deployed and verified on Base Sepolia testnet!

---

# 🎯 Quick Reference

## What Each Part Does

| Part | What It Does | Result |
|------|-------------|--------|
| **Part 1: Server** | Accepts payments for API access | You earn crypto when people use your API |
| **Part 2: Client** | Pays automatically for API access | You spend crypto to use paid APIs |
| **Part 3: Deploy** | Puts smart contract on blockchain | Enables gasless payments via Permit2 |

## Cost Breakdown

| Item | Testnet Cost | Mainnet Cost |
|------|--------------|--------------|
| Server hosting | Free (localhost) | $5-20/month |
| Client usage | FREE (testnet tokens) | ~$0.001 per request |
| Contract deployment | FREE (testnet ETH) | ~$50-200 (one-time) |
| Contract usage | FREE | ~$0.50-2 per txn |

## Useful Commands

```bash
# Check wallet balance
cast balance 0xYourAddress --rpc-url https://sepolia.base.org

# Send testnet ETH to another address
cast send 0xRecipient --value 0.1ether --rpc-url base_sepolia --account deployer

# Check contract code
cast code 0xContractAddress --rpc-url base_sepolia

# Call contract function
cast call 0xContractAddress "PERMIT2()(address)" --rpc-url base_sepolia
```

## Troubleshooting

### "Insufficient funds for gas"
→ Get more testnet ETH from faucet

### "Failed to verify contract"
→ Add BASESCAN_API_KEY to .env (get from basescan.org)

### "Port 4021 already in use"
→ Change PORT in server.ts

### "Payment failed"
→ Make sure server is running and client has testnet funds

---

# 🚀 Next Steps

Now that you have everything working:

1. **✅ Modify the server** - Add your own API endpoints
2. **✅ Change the price** - Try different amounts
3. **✅ Add more networks** - Support Ethereum, Polygon, etc.
4. **✅ Deploy to mainnet** - Use real crypto (be careful!)
5. **✅ Build a UI** - Create a web interface

## Need Help?

- 📖 Full docs: https://docs.x402.org
- 💬 Discord: https://discord.gg/x402
- 🐛 Issues: https://github.com/coinbase/x402/issues

---

**You now know how to:**
- ✅ Accept crypto payments in your API
- ✅ Make automatic crypto payments
- ✅ Deploy smart contracts to testnet

**Go build something cool! 🚀**
