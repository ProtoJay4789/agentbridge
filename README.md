# AgentBridge — Identity Middleware for Agentic DeFi

> **ERC-8004 agent identity + reputation layer connecting agent orchestration platforms to DeFi execution.**

## Architecture

```
┌──────────┐     ┌──────────────┐     ┌─────────────────┐     ┌──────────┐
│          │     │              │     │                 │     │          │
│   User   │────▶│  AgentLayer  │────▶│   AgentBridge   │────▶│ Uniswap  │
│          │     │  (Orchestrate)│     │  (Identity +    │     │ (Execute)│
│          │     │              │     │   Reputation)   │     │          │
└──────────┘     └──────────────┘     └─────────────────┘     └──────────┘

         ┌─────────────────────────────────────────────┐
         │              AgentBridge Stack               │
         ├─────────────────────────────────────────────┤
         │  AgentIdentity   — ERC-8004 NFT per agent   │
         │  AgentReputation — On-chain task tracking   │
         │  DeFiGateway     — Swap execution gateway   │
         └─────────────────────────────────────────────┘
```

## What It Does

AgentBridge is the **missing identity and reputation middleware** for agentic DeFi. It lets any agent framework (AgentLayer, Hermes, CrewAI, etc.):

1. **Register agents** with on-chain ERC-8004 identity NFTs
2. **Track reputation** based on task success rate, volume, and consistency
3. **Gate DeFi execution** — only verified agents with sufficient reputation can execute swaps
4. **Enforce rate limits** based on reputation tiers

## Contracts

| Contract | Purpose |
|----------|---------|
| `AgentIdentity` | ERC-8004 identity NFT — name, owner, capabilities, creation time |
| `AgentReputation` | On-chain reputation — 0–1000 score, time-weighted, task history |
| `DeFiGateway` | Swap execution gateway — reputation checks, rate limits, Uniswap integration |

## Quick Start

```bash
# Clone and install
git clone <repo>
cd agentlayer-integration
forge install

# Run tests
forge test

# Deploy to Base Sepolia
export PRIVATE_KEY=0x...
export RPC_URL=https://sepolia.base.org
bash deploy.sh
```

## Integration Guide

See [docs/INTEGRATION.md](docs/INTEGRATION.md) for:
- Integrating with AgentLayer
- Integrating with Hermes Agent
- Generic agent framework integration
- Full API reference

## License

MIT
