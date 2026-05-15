-- migrations/001_initial_schema.sql

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ================================================
-- USERS TABLE
-- ================================================
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  telegram_id BIGINT UNIQUE NOT NULL,
  telegram_username TEXT,
  telegram_first_name TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  last_active_at TIMESTAMPTZ DEFAULT NOW(),
  is_active BOOLEAN DEFAULT true,
  referral_code TEXT UNIQUE DEFAULT encode(gen_random_bytes(6), 'hex'),
  referred_by UUID REFERENCES users(id)
);

CREATE INDEX idx_users_telegram_id ON users(telegram_id);

-- ================================================
-- USER PROFILES
-- ================================================
CREATE TABLE user_profiles (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  risk_profile TEXT NOT NULL DEFAULT 'moderate' 
    CHECK (risk_profile IN ('conservative', 'moderate', 'aggressive')),
  connected_wallets JSONB DEFAULT '[]'::jsonb,
  -- Array of {address, chainId, walletConnectTopic}
  primary_wallet_address TEXT,
  onboarding_completed BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE UNIQUE INDEX idx_user_profiles_user_id ON user_profiles(user_id);

-- ================================================
-- USER PREFERENCES
-- ================================================
CREATE TABLE user_preferences (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  preferred_chains TEXT[] DEFAULT ARRAY['ethereum', 'base'],
  preferred_protocols TEXT[] DEFAULT '{}',
  blocked_protocols TEXT[] DEFAULT '{}',
  portfolio_goals TEXT[] DEFAULT '{}',
  max_tx_value_usd DECIMAL(20, 2) DEFAULT 50000,
  max_gas_usd DECIMAL(10, 2) DEFAULT 100,
  slippage_tolerance DECIMAL(5, 4) DEFAULT 0.005, -- 0.5%
  auto_rebalance BOOLEAN DEFAULT false,
  notification_settings JSONB DEFAULT '{
    "execution_complete": true,
    "execution_failed": true,
    "daily_summary": false,
    "yield_alerts": false
  }'::jsonb,
  language TEXT DEFAULT 'en',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE UNIQUE INDEX idx_user_preferences_user_id ON user_preferences(user_id);

-- ================================================
-- CONVERSATIONS
-- ================================================
CREATE TABLE conversations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  telegram_chat_id BIGINT NOT NULL,
  status TEXT NOT NULL DEFAULT 'active' 
    CHECK (status IN ('active', 'completed', 'abandoned')),
  message_count INTEGER DEFAULT 0,
  last_intent TEXT,
  -- Compressed message history (last N messages)
  messages JSONB DEFAULT '[]'::jsonb,
  metadata JSONB DEFAULT '{}'::jsonb,
  started_at TIMESTAMPTZ DEFAULT NOW(),
  ended_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_conversations_user_id ON conversations(user_id);
CREATE INDEX idx_conversations_telegram_chat_id ON conversations(telegram_chat_id);

-- ================================================
-- EXECUTION PLANS
-- ================================================
CREATE TABLE execution_plans (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  conversation_id UUID REFERENCES conversations(id),
  
  -- Plan metadata
  strategy_name TEXT NOT NULL,
  strategy_type TEXT NOT NULL 
    CHECK (strategy_type IN ('yield', 'swap', 'bridge', 'rebalance', 'custom')),
  description TEXT,
  
  -- Steps
  steps JSONB NOT NULL DEFAULT '[]'::jsonb,
  -- Array of {type, protocol, chain, transaction, expectedOutput, gasEstimate}
  
  -- Financial details
  total_gas_estimate_usd DECIMAL(10, 2),
  expected_return TEXT,
  risk_level TEXT CHECK (risk_level IN ('low', 'medium', 'high')),
  risk_score INTEGER DEFAULT 0,
  risk_summary TEXT,
  
  -- Simulation results
  simulation_results JSONB,
  simulation_passed BOOLEAN DEFAULT false,
  simulated_at TIMESTAMPTZ,
  
  -- Approval flow
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved', 'rejected', 'executing', 'completed', 'failed', 'expired')),
  approved_at TIMESTAMPTZ,
  rejected_at TIMESTAMPTZ,
  rejection_reason TEXT,
  
  -- Execution results
  execution_started_at TIMESTAMPTZ,
  execution_completed_at TIMESTAMPTZ,
  execution_error TEXT,
  
  -- Expiry
  expires_at TIMESTAMPTZ DEFAULT NOW() + INTERVAL '30 minutes',
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_execution_plans_user_id ON execution_plans(user_id);
CREATE INDEX idx_execution_plans_status ON execution_plans(status);
CREATE INDEX idx_execution_plans_expires_at ON execution_plans(expires_at);

-- ================================================
-- TRANSACTIONS
-- ================================================
CREATE TABLE transactions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  plan_id UUID NOT NULL REFERENCES execution_plans(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  
  -- Transaction details
  step_index INTEGER NOT NULL,
  chain TEXT NOT NULL,
  chain_id INTEGER NOT NULL,
  
  -- Raw transaction
  to_address TEXT NOT NULL,
  from_address TEXT NOT NULL,
  data TEXT,
  value TEXT, -- BigInt as string
  gas_limit TEXT,
  max_fee_per_gas TEXT,
  max_priority_fee_per_gas TEXT,
  
  -- Execution
  tx_hash TEXT,
  status TEXT DEFAULT 'pending'
    CHECK (status IN ('pending', 'signed', 'submitted', 'confirmed', 'failed', 'dropped')),
  
  -- On-chain results
  block_number BIGINT,
  gas_used TEXT,
  effective_gas_price TEXT,
  actual_gas_cost_usd DECIMAL(10, 4),
  
  -- Error handling
  error TEXT,
  revert_reason TEXT,
  retry_count INTEGER DEFAULT 0,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  submitted_at TIMESTAMPTZ,
  confirmed_at TIMESTAMPTZ
);

CREATE INDEX idx_transactions_plan_id ON transactions(plan_id);
CREATE INDEX idx_transactions_user_id ON transactions(user_id);
CREATE INDEX idx_transactions_tx_hash ON transactions(tx_hash);
CREATE INDEX idx_transactions_status ON transactions(status);

-- ================================================
-- EXECUTION HISTORY (Summary)
-- ================================================
CREATE TABLE execution_history (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  plan_id UUID REFERENCES execution_plans(id),
  
  strategy_type TEXT NOT NULL,
  chain TEXT,
  protocol TEXT,
  
  -- Financial summary
  total_gas_usd DECIMAL(10, 4),
  tokens_in JSONB DEFAULT '[]'::jsonb,  -- [{symbol, amount, usd}]
  tokens_out JSONB DEFAULT '[]'::jsonb,
  
  status TEXT NOT NULL,
  executed_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- For ML feedback loop (future)
  user_rating INTEGER CHECK (user_rating BETWEEN 1 AND 5),
  user_feedback TEXT
);

CREATE INDEX idx_execution_history_user_id ON execution_history(user_id);
CREATE INDEX idx_execution_history_executed_at ON execution_history(executed_at);

-- ================================================
-- SESSIONS (WalletConnect & Bot Sessions)
-- ================================================
CREATE TABLE bot_sessions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  telegram_id BIGINT NOT NULL,
  
  -- Session state (JSON blob mirrors in-memory session)
  session_data JSONB NOT NULL DEFAULT '{}'::jsonb,
  
  -- WalletConnect
  wallet_connect_topic TEXT,
  wallet_connect_expiry TIMESTAMPTZ,
  
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  expires_at TIMESTAMPTZ DEFAULT NOW() + INTERVAL '30 days'
);

CREATE UNIQUE INDEX idx_bot_sessions_telegram_id ON bot_sessions(telegram_id);

-- ================================================
-- PROTOCOL CACHE (refreshed by protocol-data service)
-- ================================================
CREATE TABLE protocol_cache (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  protocol TEXT NOT NULL,
  chain TEXT NOT NULL,
  asset TEXT NOT NULL,
  
  apy DECIMAL(10, 4),
  apy_7d DECIMAL(10, 4),
  tvl_usd DECIMAL(20, 2),
  risk_score INTEGER,
  
  raw_data JSONB,
  fetched_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(protocol, chain, asset)
);

CREATE INDEX idx_protocol_cache_asset ON protocol_cache(asset);
CREATE INDEX idx_protocol_cache_chain ON protocol_cache(chain);

-- ================================================
-- AUDIT LOG
-- ================================================
CREATE TABLE audit_log (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES users(id),
  event_type TEXT NOT NULL,
  event_data JSONB DEFAULT '{}'::jsonb,
  ip_address TEXT,
  user_agent TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_audit_log_user_id ON audit_log(user_id);
CREATE INDEX idx_audit_log_event_type ON audit_log(event_type);
CREATE INDEX idx_audit_log_created_at ON audit_log(created_at);

-- ================================================
-- ROW LEVEL SECURITY
-- ================================================
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE execution_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE execution_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE bot_sessions ENABLE ROW LEVEL SECURITY;

-- Service role bypasses RLS (used by backend)
-- Frontend (future) would use user-scoped JWT policies

-- ================================================
-- UPDATED_AT TRIGGER
-- ================================================
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_users_updated_at
  BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

CREATE TRIGGER trigger_user_profiles_updated_at
  BEFORE UPDATE ON user_profiles
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

CREATE TRIGGER trigger_user_preferences_updated_at
  BEFORE UPDATE ON user_preferences
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();

CREATE TRIGGER trigger_execution_plans_updated_at
  BEFORE UPDATE ON execution_plans
  FOR EACH ROW EXECUTE FUNCTION update_updated_at();
