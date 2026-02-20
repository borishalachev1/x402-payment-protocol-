# X402 Payment Protocol - Practical Examples

Complete examples for implementing X402 payments in your applications.

---

## 🎯 Example 1: Simple Paid API Endpoint

### Server Side (Express.js + TypeScript)

```typescript
import express from 'express';
import { paymentMiddleware } from '@x402/express';

const app = express();

// Configure payment requirements
app.use(paymentMiddleware({
  "GET /weather/:city": {
    accepts: [
      {
        scheme: "exact",
        network: "eip155:8453", // Base mainnet
        amount: "100000", // 0.1 USDC (6 decimals)
        asset: "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913", // USDC on Base
        payTo: "0xYourWalletAddress",
        maxTimeoutSeconds: 60,
        extra: {
          assetTransferMethod: "permit2",
          name: "USDC",
          version: "1"
        }
      }
    ],
    description: "Real-time weather data for any city"
  }
}));

// Your actual endpoint
app.get('/weather/:city', async (req, res) => {
  // Payment is already verified by middleware
  const weatherData = await fetchWeatherData(req.params.city);
  res.json(weatherData);
});

app.listen(3000, () => {
  console.log('Paid API running on port 3000');
});
```

### Client Side (TypeScript)

```typescript
import { createX402Client } from '@x402/fetch';
import { ethers } from 'ethers';

async function getWeatherData(city: string) {
  // Setup wallet (user's wallet)
  const provider = new ethers.BrowserProvider(window.ethereum);
  const signer = await provider.getSigner();

  // Create X402 client
  const client = createX402Client({
    signer: signer,
    facilitatorUrl: "https://facilitator.base.org" // Public facilitator
  });

  // Make paid request - payment happens automatically
  const response = await client.fetch(`https://api.example.com/weather/${city}`);
  const data = await response.json();
  
  console.log('Weather data:', data);
  console.log('Payment receipt:', response.headers.get('PAYMENT-RESPONSE'));
  
  return data;
}

// Usage
getWeatherData('San Francisco');
```

---

## 🤖 Example 2: Pay-Per-Token LLM API

### Server Side with Variable Pricing

```typescript
import { paymentMiddleware } from '@x402/express';

app.use(paymentMiddleware({
  "POST /ai/generate": {
    accepts: [
      {
        scheme: "exact",
        network: "eip155:8453",
        amount: "1000000", // 1 USDC base fee
        asset: "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913",
        payTo: "0xYourWalletAddress",
        maxTimeoutSeconds: 120,
        extra: {
          assetTransferMethod: "permit2",
          pricePerToken: "100", // 0.0001 USDC per token
          maxTokens: 10000
        }
      }
    ],
    description: "AI text generation - pay per token"
  }
}));

app.post('/ai/generate', async (req, res) => {
  const { prompt, maxTokens } = req.body;
  
  // Generate AI response
  const result = await generateAIResponse(prompt, maxTokens);
  
  // Calculate actual cost
  const actualCost = 1000000 + (result.tokensUsed * 100);
  
  res.json({
    response: result.text,
    tokensUsed: result.tokensUsed,
    costInUSDC: actualCost / 1000000,
    receipt: res.getHeader('PAYMENT-RESPONSE')
  });
});
```

---

## 🎮 Example 3: Gaming Microtransactions

### In-Game Item Purchase

```typescript
import { ethers } from 'ethers';

// Smart contract interaction for game items
class GameItemPurchase {
  private x402Proxy: ethers.Contract;
  private signer: ethers.Signer;
  
  constructor(signer: ethers.Signer) {
    this.signer = signer;
    this.x402Proxy = new ethers.Contract(
      X402_PERMIT2_PROXY_ADDRESS,
      X402_PERMIT2_PROXY_ABI,
      signer
    );
  }
  
  async buyItem(itemId: string, price: bigint, gameServer: string) {
    // 1. Get payment requirements from game server
    const response = await fetch(`${gameServer}/items/${itemId}`);
    if (response.status === 402) {
      const paymentRequired = await response.json();
      
      // 2. Sign Permit2 authorization
      const permit = await this.signPermit2(price, paymentRequired.payTo);
      
      // 3. Make purchase with payment signature
      const purchaseResponse = await fetch(`${gameServer}/items/${itemId}/buy`, {
        method: 'POST',
        headers: {
          'PAYMENT-SIGNATURE': this.encodePayment(permit)
        }
      });
      
      if (purchaseResponse.ok) {
        const item = await purchaseResponse.json();
        console.log('Item purchased!', item);
        return item;
      }
    }
  }
  
  private async signPermit2(amount: bigint, recipient: string) {
    const deadline = Math.floor(Date.now() / 1000) + 3600;
    const nonce = ethers.randomBytes(32);
    
    const permit2Authorization = {
      permitted: {
        token: USDC_ADDRESS,
        amount: amount.toString()
      },
      spender: X402_PERMIT2_PROXY_ADDRESS,
      nonce: ethers.hexlify(nonce),
      deadline,
      witness: {
        to: recipient,
        validAfter: Math.floor(Date.now() / 1000) - 60,
        extra: "0x"
      }
    };
    
    const signature = await this.signer.signTypedData(
      PERMIT2_DOMAIN,
      PERMIT2_TYPES,
      permit2Authorization
    );
    
    return { permit2Authorization, signature };
  }
}
```

---

## 📊 Example 4: Data Analytics API

### Tiered Pricing Model

```typescript
import { paymentMiddleware } from '@x402/express';

// Define pricing tiers
const pricingTiers = {
  basic: {
    amount: "500000", // 0.5 USDC
    description: "Basic analytics - last 7 days"
  },
  pro: {
    amount: "2000000", // 2 USDC
    description: "Pro analytics - last 30 days, advanced metrics"
  },
  enterprise: {
    amount: "10000000", // 10 USDC
    description: "Enterprise analytics - full history, custom reports"
  }
};

app.use(paymentMiddleware({
  "GET /analytics/basic": {
    accepts: [{
      scheme: "exact",
      network: "eip155:8453",
      amount: pricingTiers.basic.amount,
      asset: USDC_ADDRESS,
      payTo: COMPANY_WALLET,
      maxTimeoutSeconds: 60
    }],
    description: pricingTiers.basic.description
  },
  "GET /analytics/pro": {
    accepts: [{
      scheme: "exact",
      network: "eip155:8453",
      amount: pricingTiers.pro.amount,
      asset: USDC_ADDRESS,
      payTo: COMPANY_WALLET,
      maxTimeoutSeconds: 60
    }],
    description: pricingTiers.pro.description
  },
  "GET /analytics/enterprise": {
    accepts: [{
      scheme: "exact",
      network: "eip155:8453",
      amount: pricingTiers.enterprise.amount,
      asset: USDC_ADDRESS,
      payTo: COMPANY_WALLET,
      maxTimeoutSeconds: 120
    }],
    description: pricingTiers.enterprise.description
  }
}));
```

---

## 🔐 Example 5: Secure Deployment Script

### Production Deployment with Best Practices

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Script, console2} from "forge-std/Script.sol";
import {x402Permit2Proxy} from "../x402Permit2Proxy.sol";

contract SecureDeployment is Script {
    function run() external {
        // SECURITY: Never use environment variable private keys in production!
        // This is for demonstration only
        
        // CORRECT WAY: Use Foundry's encrypted keystore
        // Command: cast wallet import production-deployer --interactive
        // Deploy: forge script --account production-deployer
        
        uint256 chainId = block.chainid;
        
        // Pre-deployment checks
        require(
            chainId == 8453 || chainId == 84532,
            "Deploy: Unsupported chain"
        );
        
        address permit2 = 0x000000000022D473030F116dDEE9F6B43aC78BA3;
        
        console2.log("=== Pre-Deployment Checks ===");
        console2.log("Chain ID:", chainId);
        console2.log("Permit2:", permit2);
        console2.log("Deployer:", msg.sender);
        console2.log("Balance:", msg.sender.balance);
        
        // Verify Permit2 exists
        uint256 codeSize;
        assembly {
            codeSize := extcodesize(permit2)
        }
        require(codeSize > 0, "Permit2 not deployed on this chain");
        
        vm.startBroadcast();
        
        // Deploy with CREATE2 for deterministic address
        bytes32 salt = keccak256("x402Permit2Proxy.v1.production");
        x402Permit2Proxy proxy = new x402Permit2Proxy{salt: salt}(permit2);
        
        vm.stopBroadcast();
        
        console2.log("=== Deployment Successful ===");
        console2.log("Proxy Address:", address(proxy));
        console2.log("PERMIT2 Address:", address(proxy.PERMIT2()));
        
        // Verify deployment
        require(address(proxy.PERMIT2()) == permit2, "PERMIT2 mismatch");
        
        console2.log("=== Next Steps ===");
        console2.log("1. Verify contract on block explorer");
        console2.log("2. Test with small transactions");
        console2.log("3. Monitor for 24-48 hours");
        console2.log("4. Gradually increase usage");
    }
}
```

### Deployment Command

```bash
# Step 1: Import your production key (one-time setup)
cast wallet import production-deployer --interactive
# Enter your private key and encryption password

# Step 2: Deploy to testnet first
forge script script/Deploy.s.sol:SecureDeployment \
    --rpc-url $BASE_SEPOLIA_RPC_URL \
    --account production-deployer \
    --broadcast \
    --verify \
    --slow

# Step 3: After thorough testing, deploy to mainnet
forge script script/Deploy.s.sol:SecureDeployment \
    --rpc-url $BASE_RPC_URL \
    --account production-deployer \
    --broadcast \
    --verify \
    --slow \
    --legacy # Use if needed for gas optimization
```

---

## 🧪 Example 6: Complete Integration Test

```typescript
import { expect } from 'chai';
import { ethers } from 'hardhat';

describe('X402 Payment Flow Integration', () => {
  let proxy, token, user, facilitator, recipient;
  
  before(async () => {
    [user, facilitator, recipient] = await ethers.getSigners();
    
    // Deploy contracts
    const Token = await ethers.getContractFactory('ERC20Mock');
    token = await Token.deploy('USDC', 'USDC', 6);
    
    const Proxy = await ethers.getContractFactory('x402Permit2Proxy');
    proxy = await Proxy.deploy(PERMIT2_ADDRESS);
    
    // Setup: Give user tokens
    await token.mint(user.address, ethers.parseUnits('1000', 6));
  });
  
  it('should complete full payment flow', async () => {
    const amount = ethers.parseUnits('10', 6); // 10 USDC
    
    // 1. User approves Permit2 (one-time)
    await token.connect(user).approve(PERMIT2_ADDRESS, ethers.MaxUint256);
    
    // 2. User signs Permit2 authorization
    const deadline = Math.floor(Date.now() / 1000) + 3600;
    const permit2Auth = {
      permitted: {
        token: token.address,
        amount: amount.toString()
      },
      spender: proxy.address,
      nonce: ethers.randomBytes(32),
      deadline,
      witness: {
        to: recipient.address,
        validAfter: Math.floor(Date.now() / 1000) - 60,
        extra: '0x'
      }
    };
    
    const signature = await user.signTypedData(
      PERMIT2_DOMAIN,
      PERMIT2_TYPES,
      permit2Auth
    );
    
    // 3. Facilitator executes payment (pays gas)
    const initialBalance = await token.balanceOf(recipient.address);
    
    await proxy.connect(facilitator).settle(
      {
        permitted: permit2Auth.permitted,
        nonce: permit2Auth.nonce,
        deadline: permit2Auth.deadline
      },
      amount,
      user.address,
      permit2Auth.witness,
      signature
    );
    
    // 4. Verify payment completed
    const finalBalance = await token.balanceOf(recipient.address);
    expect(finalBalance - initialBalance).to.equal(amount);
  });
});
```

---

## 🌐 Example 7: Multi-Network Support

```typescript
import { createX402Client } from '@x402/fetch';

// Configure for multiple networks
const networks = {
  base: {
    chainId: 8453,
    rpcUrl: 'https://mainnet.base.org',
    usdc: '0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913',
    proxy: '0xYourProxyAddress'
  },
  optimism: {
    chainId: 10,
    rpcUrl: 'https://mainnet.optimism.io',
    usdc: '0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85',
    proxy: '0xYourProxyAddress'
  },
  arbitrum: {
    chainId: 42161,
    rpcUrl: 'https://arb1.arbitrum.io/rpc',
    usdc: '0xaf88d065e77c8cC2239327C5EDb3A432268e5831',
    proxy: '0xYourProxyAddress'
  }
};

class MultiNetworkPaymentClient {
  async payOnBestNetwork(amount: bigint, recipient: string) {
    // Find network with lowest gas fees
    const gasEstimates = await Promise.all(
      Object.entries(networks).map(async ([name, config]) => {
        const provider = new ethers.JsonRpcProvider(config.rpcUrl);
        const feeData = await provider.getFeeData();
        return { name, gasPrice: feeData.gasPrice };
      })
    );
    
    const cheapest = gasEstimates.reduce((min, current) => 
      current.gasPrice < min.gasPrice ? current : min
    );
    
    console.log(`Using ${cheapest.name} for lowest gas fees`);
    
    // Execute payment on selected network
    return await this.executePayment(
      networks[cheapest.name],
      amount,
      recipient
    );
  }
}
```

---

## 📝 Best Practices Summary

### For Developers

1. **Always test on testnet first**
2. **Use encrypted keystores, never plaintext keys**
3. **Get professional audits before mainnet**
4. **Implement proper error handling**
5. **Monitor gas costs and optimize**
6. **Set reasonable timeout values**
7. **Provide clear payment descriptions**

### For Users

1. **Verify payment amounts before signing**
2. **Check recipient addresses**
3. **Use reputable facilitators**
4. **Keep track of payment receipts**
5. **Understand gas sponsorship model**

### For Facilitators

1. **Run reliable infrastructure**
2. **Monitor settlement times**
3. **Implement proper verification**
4. **Handle edge cases gracefully**
5. **Provide transparent fee structures**

---

## 🔗 Resources

- **X402 SDK**: https://github.com/coinbase/x402
- **Permit2**: https://docs.uniswap.org/contracts/permit2
- **Examples Repo**: https://github.com/coinbase/x402/tree/main/examples
- **Facilitator List**: https://x402.org/facilitators

---

**Need help?** Join the X402 community or consult with security professionals before deploying to production.
