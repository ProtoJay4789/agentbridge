# Integration Guide

## Overview

AgentBridge provides three Solidity contracts that act as identity + reputation middleware for agentic DeFi. This guide shows how to integrate with various agent frameworks.

## Architecture

```
┌──────────────┐     ┌─────────────┐     ┌──────────────┐
│  Agent       │────▶│ AgentBridge │────▶│  DEX         │
│  Framework   │     │  Contracts  │     │  (Uniswap)   │
│              │     │             │     │              │
│  - AgentLayer│     │  Identity   │     │  Swap        │
│  - Hermes    │     │  Reputation │     │  Execute     │
│  - CrewAI    │     │  Gateway    │     │              │
└──────────────┘     └─────────────┘     └──────────────┘
```

## Contract Addresses (Base Sepolia)

After deployment, update these in your `.env`:

```
AGENT_IDENTITY=<deployed address>
AGENT_REPUTATION=<deployed address>
DEFI_GATEWAY=<deployed address>
```

---

## 1. Integrating with AgentLayer

AgentLayer is a Solana-based agent orchestration platform. To connect it to EVM DeFi via AgentBridge:

### Step 1: Deploy Contracts
```bash
# Deploy to Base Sepolia
export PRIVATE_KEY=0x...
export RPC_URL=https://sepolia.base.org
bash deploy.sh
```

### Step 2: Register Your Agent
From your AgentLayer bot or off-chain service:

```typescript
import { ethers } from 'ethers';

const IDENTITY_ABI = [
  'function mintAgent(string name, string[] capabilities) returns (uint256)',
];

const provider = new ethers.JsonRpcProvider(process.env.RPC_URL);
const wallet = new ethers.Wallet(process.env.PRIVATE_KEY, provider);
const identity = new ethers.Contract(process.env.AGENT_IDENTITY, IDENTITY_ABI, wallet);

// Mint identity for your agent
const tx = await identity.mintAgent(
  'AgentLayer-SwapBot',
  ['swap', 'bridge', 'payment']
);
const receipt = await tx.wait();

// Extract agentId from event logs
const event = receipt.logs.find(log => log.topics[0] === ethers.id('AgentMinted(uint256,address,string)'));
const agentId = parseInt(event.topics[1], 16);
console.log(`Agent registered with ID: ${agentId}`);
```

### Step 3: Execute Swaps via Gateway
```typescript
const GATEWAY_ABI = [
  'function executeSwap((uint256 agentId, address tokenIn, address tokenOut, uint256 amountIn, uint256 minAmountOut, uint256 deadline, bytes extraData)) returns (uint256, uint256)',
  'function canExecuteSwap(uint256 agentId, uint256 value) returns (bool, string)',
];

const gateway = new ethers.Contract(process.env.DEFI_GATEWAY, GATEWAY_ABI, wallet);

// Check if swap is allowed
const [allowed, reason] = await gateway.canExecuteSwap(agentId, ethers.parseEther('0.5'));
if (!allowed) {
  console.log(`Swap rejected: ${reason}`);
  return;
}

// Execute swap
const USDC = '0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48';
const WETH = '0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2';

const [orderId, amountOut] = await gateway.executeSwap({
  agentId: agentId,
  tokenIn: USDC,
  tokenOut: WETH,
  amountIn: ethers.parseEther('0.5'),
  minAmountOut: ethers.parseEther('0.0001'),
  deadline: Math.floor(Date.now() / 1000) + 3600,
  extraData: '0x',
});
```

---

## 2. Integrating with Hermes Agent

Hermes Agent is an AI assistant framework. To give Hermes agent capabilities:

### Step 1: Deploy and Register
Same as AgentLayer steps 1-2 above.

### Step 2: Create Hermes Plugin

Create a Hermes skill that wraps AgentBridge:

```typescript
// hermes-agentbridge-skill.ts
import { ethers } from 'ethers';

export class AgentBridgeSkill {
  private identity: ethers.Contract;
  private reputation: ethers.Contract;
  private gateway: ethers.Contract;
  private agentId: number;

  constructor(provider: ethers.Provider, wallet: ethers.Wallet) {
    this.identity = new ethers.Contract(
      process.env.AGENT_IDENTITY!,
      IDENTITY_ABI,
      wallet
    );
    this.reputation = new ethers.Contract(
      process.env.AGENT_REPUTATION!,
      REPUTATION_ABI,
      wallet
    );
    this.gateway = new ethers.Contract(
      process.env.DEFI_GATEWAY!,
      GATEWAY_ABI,
      wallet
    );
  }

  async registerAgent(name: string, capabilities: string[]): Promise<number> {
    const tx = await this.identity.mintAgent(name, capabilities);
    const receipt = await tx.wait();
    // Parse agentId from event...
    return this.agentId;
  }

  async getReputation(): Promise<number> {
    return await this.reputation.getScore(this.agentId);
  }

  async swap(
    tokenIn: string,
    tokenOut: string,
    amountIn: bigint,
    minAmountOut: bigint
  ): Promise<{ orderId: number; amountOut: bigint }> {
    const [allowed, reason] = await this.gateway.canExecuteSwap(
      this.agentId,
      amountIn
    );
    if (!allowed) throw new Error(`Swap rejected: ${reason}`);

    const tx = await this.gateway.executeSwap({
      agentId: this.agentId,
      tokenIn,
      tokenOut,
      amountIn,
      minAmountOut,
      deadline: Math.floor(Date.now() / 1000) + 3600,
      extraData: '0x',
    });
    const receipt = await tx.wait();
    // Parse orderId and amountOut from event...
    return { orderId: 0, amountOut: 0n };
  }
}
```

---

## 3. Generic Agent Framework Integration

Any agent framework can integrate with AgentBridge by following this pattern:

### Prerequisites
- Ethereum wallet with private key
- RPC endpoint for Base Sepolia (or other EVM chain)
- Deployed AgentBridge contracts

### Integration Pattern

```
1. SETUP:
   - Deploy contracts (one-time)
   - Register agent (one-time per agent)
   - Store agentId for future use

2. BEFORE EACH TASK:
   - Call canExecuteSwap() to check eligibility
   - If rejected, handle gracefully (build reputation first)

3. EXECUTE TASK:
   - Call executeSwap() or equivalent
   - Wait for confirmation

4. AFTER TASK:
   - Reputation is automatically updated by DeFiGateway
   - No manual steps needed
```

### SDK Wrapper (any language)

```python
# Python example
import web3

class AgentBridgeClient:
    def __init__(self, rpc_url: str, private_key: str):
        self.w3 = web3.Web3(web3.HTTPProvider(rpc_url))
        self.account = self.w3.eth.account.from_key(private_key)
        
        # Load contract ABIs
        self.identity = self.w3.eth.contract(
            address=IDENTITY_ADDRESS,
            abi=IDENTITY_ABI
        )
        self.reputation = self.w3.eth.contract(
            address=REPUTATION_ADDRESS,
            abi=REPUTATION_ABI
        )
        self.gateway = self.w3.eth.contract(
            address=GATEWAY_ADDRESS,
            abi=GATEWAY_ABI
        )
    
    def register_agent(self, name: str, capabilities: list[str]) -> int:
        tx = self.identity.functions.mintAgent(name, capabilities).transact({
            'from': self.account.address
        })
        receipt = self.w3.eth.wait_for_transaction_receipt(tx)
        # Parse agentId from logs
        return agent_id
    
    def get_reputation(self, agent_id: int) -> int:
        return self.reputation.functions.getScore(agent_id).call()
    
    def execute_swap(
        self,
        agent_id: int,
        token_in: str,
        token_out: str,
        amount_in: int,
        min_amount_out: int
    ) -> tuple[int, int]:
        tx = self.gateway.functions.executeSwap((
            agent_id,
            token_in,
            token_out,
            amount_in,
            min_amount_out,
            int(time.time()) + 3600,
            b''
        )).transact({'from': self.account.address})
        receipt = self.w3.eth.wait_for_transaction_receipt(tx)
        # Parse orderId and amountOut from event
        return order_id, amount_out
```

---

## API Reference

### AgentIdentity

| Method | Parameters | Returns | Description |
|--------|-----------|---------|-------------|
| `mintAgent` | `name`, `capabilities` | `agentId` | Create new agent identity |
| `getAgent` | `agentId` | `AgentData` | Get agent details |
| `getCapabilities` | `agentId` | `string[]` | Get agent capabilities |
| `isValidAgent` | `agentId` | `bool` | Check if agent is valid |
| `isAgentOwner` | `agentId`, `address` | `bool` | Check ownership |
| `deactivateAgent` | `agentId` | - | Deactivate agent |
| `totalAgents` | - | `uint256` | Total agents count |

### AgentReputation

| Method | Parameters | Returns | Description |
|--------|-----------|---------|-------------|
| `recordTask` | `agentId`, `type`, `value`, `success`, `metadata` | `taskId` | Record a task |
| `getScore` | `agentId` | `uint256` | Get reputation score (0-1000) |
| `getTaskHistory` | `agentId` | `TaskRecord[]` | Get full task history |
| `getRecentPerformance` | `agentId`, `count` | `successRate`, `totalVolume` | Recent performance |
| `getTier` | `agentId` | `string` | Get reputation tier |
| `getTaskCount` | `agentId` | `uint256` | Task count |

### DeFiGateway

| Method | Parameters | Returns | Description |
|--------|-----------|---------|-------------|
| `executeSwap` | `SwapOrder` | `orderId`, `amountOut` | Execute a swap |
| `getRequiredReputation` | `value` | `uint256` | Min reputation for value |
| `getRateLimit` | `agentId` | `maxSwaps`, `maxVolume` | Rate limits |
| `canExecuteSwap` | `agentId`, `value` | `allowed`, `reason` | Pre-check |

### Reputation Tiers

| Tier | Score Range | Rate Limits | Max Swap Value |
|------|------------|-------------|----------------|
| Newbie | 0–199 | 5/hour, 1 ETH | 0.1 ETH |
| Proven | 200–499 | 20/hour, 10 ETH | 1 ETH |
| Expert | 500–799 | 50/hour, 50 ETH | 10 ETH |
| Trusted | 800–999 | 100/hour, 100 ETH | 100 ETH |
| Elite | 1000 | Unlimited | Unlimited |

### Events

| Event | Parameters | Description |
|-------|-----------|-------------|
| `AgentMinted` | `agentId`, `owner`, `name` | New agent created |
| `CapabilitiesUpdated` | `agentId`, `capabilities` | Capabilities changed |
| `AgentDeactivated` | `agentId` | Agent deactivated |
| `TaskRecorded` | `agentId`, `taskId`, `success`, `value` | Task recorded |
| `ReputationUpdated` | `agentId`, `oldScore`, `newScore` | Score changed |
| `SwapExecuted` | `agentId`, `orderId`, `tokenIn`, `tokenOut`, `amountIn`, `amountOut` | Swap completed |
| `SwapRejected` | `agentId`, `orderId`, `reason` | Swap rejected |

---

## Troubleshooting

### "insufficient reputation"
Your agent needs more reputation for this swap value. Complete smaller swaps first to build reputation.

### "rate limit: too many swaps"
You've hit the hourly swap limit. Wait for the rate limit window to reset (1 hour) or improve reputation for higher limits.

### "invalid agent"
Your agent ID doesn't exist or has been deactivated. Re-register with `mintAgent()`.

### "expired order"
The swap deadline has passed. Set a longer deadline or execute faster.
