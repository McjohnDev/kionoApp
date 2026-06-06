-- Phone-first auth schema (UNIFIED_SPECIFICATION §6.1)
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
-- Run after 0001 or on fresh DB: psql $DATABASE_URL -f migrations/0002_phone_auth_unified.sql

-- Drop legacy email-centric tables if present (dev reset)
DROP TABLE IF EXISTS auth_events CASCADE;
DROP TABLE IF EXISTS profiles CASCADE;
DROP TABLE IF EXISTS sessions CASCADE;
DROP TABLE IF EXISTS otp_challenges CASCADE;
DROP TABLE IF EXISTS users CASCADE;

CREATE TABLE users (
  id UUID PRIMARY KEY,
  phone_e164 VARCHAR(20) NOT NULL UNIQUE,
  username VARCHAR(30),
  display_name VARCHAR(50),
  profile_picture_url TEXT,
  bio TEXT,
  phone_verified BOOLEAN NOT NULL DEFAULT FALSE,
  age_attested_at TIMESTAMPTZ,
  community_guidelines_accepted_at TIMESTAMPTZ,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_active_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX idx_users_username ON users (username) WHERE username IS NOT NULL;
CREATE INDEX idx_users_phone ON users (phone_e164);

CREATE TABLE otp_challenges (
  id UUID PRIMARY KEY,
  phone_e164 VARCHAR(20) NOT NULL,
  otp_hash TEXT NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  resend_available_at TIMESTAMPTZ NOT NULL,
  attempts_used INT NOT NULL DEFAULT 0,
  max_attempts INT NOT NULL DEFAULT 5,
  is_consumed BOOLEAN NOT NULL DEFAULT FALSE,
  locked_until TIMESTAMPTZ,
  age_attested BOOLEAN NOT NULL DEFAULT FALSE,
  guidelines_accepted BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_otp_phone_active ON otp_challenges (phone_e164) WHERE is_consumed = FALSE;

CREATE TABLE sessions (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  refresh_token_hash TEXT NOT NULL,
  token_family_id UUID NOT NULL,
  is_revoked BOOLEAN NOT NULL DEFAULT FALSE,
  revoked_at TIMESTAMPTZ,
  device_name VARCHAR(120) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX idx_sessions_user_id ON sessions(user_id);
CREATE INDEX idx_sessions_family ON sessions(token_family_id);

CREATE TABLE profiles (
  user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  language VARCHAR(16) NOT NULL DEFAULT 'en',
  denomination VARCHAR(32) NOT NULL DEFAULT 'non_denom',
  interests JSONB NOT NULL DEFAULT '[]'::jsonb,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE auth_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  phone_e164 VARCHAR(20),
  event_type VARCHAR(64) NOT NULL,
  ip_address VARCHAR(64),
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_auth_events_type_created ON auth_events(event_type, created_at DESC);
