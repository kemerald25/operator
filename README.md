# Operator ⚙️

> **"Talk. Approve. Execute."**  
> *Autonomous On-Chain AI Execution Agent | Built on the Aomi Ecosystem*

## Overview

Operator is an autonomous on-chain AI execution agent that operates as a conversational blockchain orchestration engine. Users interact entirely through Telegram using natural language. The AI interprets financial intent, constructs multi-step on-chain execution plans, simulates all transactions, requests explicit user approval, and executes operations non-custodially.

The core experience: describe a financial goal in plain language → receive an intelligent, reasoned execution plan → review a simulation → approve → watch it execute.

### Core Product Principles

1. **Non-Custodial First**: Private keys never leave the user's device. Operator proposes; users sign.
2. **Simulation Before Execution**: Every transaction is simulated and explained before approval.
3. **Transparent Reasoning**: The AI explains its logic at every step. No black boxes.
4. **Explicit Approval Gates**: Multi-step workflows pause at each approval checkpoint.
5. **Safety Over Speed**: Operator will refuse suspicious, high-risk, or simulated-failed transactions.

## Architecture

Operator is composed of a microservices architecture built inside a Turborepo/npm workspace monorepo.

### Services

- **`telegram-bot`**: Entry point for all user interactions. Manages conversation sessions and routes messages to the AI orchestrator.
- **`ai-orchestrator`**: The brain of the system. Powered by Cloudflare AI (`llama-3.1-8b-instruct`), it manages intent resolution, tool dispatch, and strategy construction.
- **`blockchain-service`**: Manages on-chain interactions, including transaction building and WalletConnect non-custodial signing relays.
- **`protocol-data`**: Aggregates DeFi protocol data (DeFiLlama, price feeds, APYs) and serves it to the AI.
- **`execution-engine`**: Handles the final stage of approved execution, managing queued transactions and monitoring on-chain statuses.

### Tech Stack

- **Runtime**: Node.js v20+
- **Monorepo**: npm workspaces + Turborepo
- **AI**: Cloudflare Workers AI (`@cf/meta/llama-3.1-8b-instruct`)
- **Database**: Supabase (PostgreSQL)
- **Caching & Queues**: Redis & BullMQ
- **Blockchain**: viem, WalletConnect v2, Tenderly (Simulations)

## Monorepo Structure

```
operator/
├── apps/
│   ├── telegram-bot/
│   ├── ai-orchestrator/
│   ├── blockchain-service/
│   ├── protocol-data/
│   └── execution-engine/
├── packages/
│   ├── shared-types/
│   ├── aomi-runtime/
│   ├── blockchain-tools/
│   ├── simulation/
│   ├── memory/
│   ├── queue/
│   ├── logger/
│   ├── errors/
│   └── config/
├── infra/
├── scripts/
└── supabase/
```

## Local Development

### Prerequisites

- Node.js >= 20.0.0
- npm >= 9.0.0
- Docker (for Redis)
- Supabase CLI

### Setup

1. Install dependencies:
   ```bash
   npm install
   ```

2. Configure environment variables:
   ```bash
   cp .env.local.example .env.local
   # Fill in the required API keys (Cloudflare AI, Telegram, RPCs, etc.)
   ```

3. Start local infrastructure (Redis & Supabase):
   ```bash
   # Start a local redis instance
   docker run -d -p 6379:6379 redis:7-alpine
   
   # Start Supabase locally (if using local instance)
   npx supabase start
   ```

4. Run all services in development mode:
   ```bash
   npm run dev
   ```

## License

Proprietary - Internal Engineering Use Only