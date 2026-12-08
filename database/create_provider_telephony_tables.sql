-- ============================================================================
-- MULTI-TENANT TELEPHONY PROVIDER & CAMPAIGN ORCHESTRATION SCHEMA MIGRATION
-- Supports: LiveKit, Twilio, Exotel, SIP and Provider-Agnostic AI Voice Tasks
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- 1. Tenant / Organization Isolation Table
CREATE TABLE IF NOT EXISTS tenant (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(150) NOT NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'active',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed Default Primary Tenant
INSERT INTO tenant (id, name, status)
VALUES ('00000000-0000-0000-0000-000000000001', 'Default Organization', 'active')
ON CONFLICT (id) DO NOTHING;

-- 2. User to Tenant Mapping
CREATE TABLE IF NOT EXISTS tenant_user_mapping (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenant(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES app_user(id) ON DELETE CASCADE,
    role VARCHAR(50) NOT NULL DEFAULT 'admin',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_tenant_user UNIQUE(tenant_id, user_id)
);

-- Map any existing app_users to default tenant
INSERT INTO tenant_user_mapping (tenant_id, user_id, role)
SELECT '00000000-0000-0000-0000-000000000001', id, 'admin'
FROM app_user
ON CONFLICT (tenant_id, user_id) DO NOTHING;

-- 3. Telephony Provider Credentials (Encrypted at Rest, Isolated per Tenant/User)
CREATE TABLE IF NOT EXISTS telephony_provider_credential (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenant(id) ON DELETE CASCADE,
    user_id UUID NULL REFERENCES app_user(id) ON DELETE SET NULL,
    provider_type VARCHAR(50) NOT NULL, -- 'livekit', 'twilio', 'exotel', 'sip'
    name VARCHAR(150) NOT NULL,
    encrypted_credentials TEXT NOT NULL, -- AES-256 encrypted configuration payload
    masked_config JSONB NOT NULL DEFAULT '{}'::jsonb, -- Safe redacted config for frontend display
    status VARCHAR(50) NOT NULL DEFAULT 'not_connected', -- 'connected', 'not_connected', 'error', 'testing'
    capabilities JSONB NOT NULL DEFAULT '{"outbound_call": true, "inbound_call": true, "audio_streaming": true, "recording": true, "transfer": false, "sms": false}'::jsonb,
    priority INT NOT NULL DEFAULT 1,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    last_tested_at TIMESTAMPTZ NULL,
    last_error_message TEXT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_telephony_cred_tenant ON telephony_provider_credential(tenant_id, provider_type, is_active);

-- 4. Verified Caller Numbers for Telephony Providers
CREATE TABLE IF NOT EXISTS telephony_caller_number (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    credential_id UUID NOT NULL REFERENCES telephony_provider_credential(id) ON DELETE CASCADE,
    tenant_id UUID NOT NULL REFERENCES tenant(id) ON DELETE CASCADE,
    phone_number VARCHAR(50) NOT NULL,
    friendly_name VARCHAR(150) NOT NULL DEFAULT '',
    provider_number_id VARCHAR(100) NULL,
    capabilities JSONB NOT NULL DEFAULT '{"voice": true, "sms": false}'::jsonb,
    is_verified BOOLEAN NOT NULL DEFAULT TRUE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_caller_number_cred UNIQUE(credential_id, phone_number)
);

CREATE INDEX IF NOT EXISTS idx_caller_number_tenant ON telephony_caller_number(tenant_id, is_active);

-- 5. Task / Campaign Orchestration Table (Locked Provider & Number at Creation)
CREATE TABLE IF NOT EXISTS task_campaign (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenant(id) ON DELETE CASCADE,
    user_id UUID NULL REFERENCES app_user(id) ON DELETE SET NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT DEFAULT '',
    purpose VARCHAR(50) NOT NULL DEFAULT 'sales', -- 'sales', 'lead_generation', 'interview', 'recruitment', 'support', 'follow_up', 'appointment', 'survey', 'reminder', 'general'
    agent_id VARCHAR(100) NOT NULL,
    telephony_provider_id UUID NOT NULL REFERENCES telephony_provider_credential(id),
    provider_type VARCHAR(50) NOT NULL, -- 'livekit', 'twilio', 'exotel', 'sip'
    caller_number_id UUID NULL REFERENCES telephony_caller_number(id) ON DELETE SET NULL,
    caller_number VARCHAR(50) NOT NULL DEFAULT '',
    schedule_config JSONB NOT NULL DEFAULT '{"calling_hours_start": "09:00", "calling_hours_end": "19:00", "timezone": "Asia/Kolkata", "max_concurrent_calls": 2}'::jsonb,
    call_rules JSONB NOT NULL DEFAULT '{"max_attempts": 3, "retry_delay_minutes": 30, "answer_timeout_seconds": 45, "recording_enabled": true, "voicemail_action": "hangup"}'::jsonb,
    ai_behavior_config JSONB NOT NULL DEFAULT '{"language": "hinglish", "personality": "friendly", "objective": "", "questions": [], "qualification_criteria": {}, "closing_behavior": "polite"}'::jsonb,
    status VARCHAR(50) NOT NULL DEFAULT 'draft', -- 'draft', 'scheduled', 'running', 'paused', 'completed', 'cancelled'
    total_targets INT NOT NULL DEFAULT 0,
    completed_targets INT NOT NULL DEFAULT 0,
    successful_targets INT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_task_campaign_tenant ON task_campaign(tenant_id, status);

-- 6. Task Target Contacts Queue & Outcomes
CREATE TABLE IF NOT EXISTS task_target_contact (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    task_id UUID NOT NULL REFERENCES task_campaign(id) ON DELETE CASCADE,
    tenant_id UUID NOT NULL REFERENCES tenant(id) ON DELETE CASCADE,
    phone_number VARCHAR(50) NOT NULL,
    contact_name VARCHAR(150) NOT NULL DEFAULT '',
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    status VARCHAR(50) NOT NULL DEFAULT 'pending', -- 'pending', 'calling', 'completed', 'failed', 'busy', 'no_answer', 'retry_scheduled'
    attempts_count INT NOT NULL DEFAULT 0,
    last_call_session_id UUID NULL,
    last_attempt_at TIMESTAMPTZ NULL,
    next_retry_at TIMESTAMPTZ NULL,
    outcome VARCHAR(50) NULL, -- 'interested', 'not_interested', 'callback', 'qualified', 'not_qualified', 'interview_completed', 'interview_failed', 'no_answer', 'busy', 'failed'
    match_score INT DEFAULT 0,
    call_summary TEXT DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_task_target_task ON task_target_contact(task_id, status, next_retry_at);

-- 7. Upgrade call_session table with Multi-Tenant & Provider Tracking Columns
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS tenant_id UUID DEFAULT '00000000-0000-0000-0000-000000000001';
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS task_id UUID NULL;
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS telephony_provider_id UUID NULL;
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS provider_type VARCHAR(50) DEFAULT 'livekit';
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS caller_number VARCHAR(50) DEFAULT '';
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS destination_number VARCHAR(50) DEFAULT '';
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS provider_call_sid VARCHAR(150) DEFAULT '';
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS recording_storage_path TEXT DEFAULT '';
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS structured_outcome JSONB DEFAULT '{}'::jsonb;
ALTER TABLE call_session ADD COLUMN IF NOT EXISTS sentiment_signals JSONB DEFAULT '{}'::jsonb;

CREATE INDEX IF NOT EXISTS idx_call_session_tenant ON call_session(tenant_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_call_session_task ON call_session(task_id);

GRANT ALL PRIVILEGES ON TABLE tenant TO pruva;
GRANT ALL PRIVILEGES ON TABLE tenant_user_mapping TO pruva;
GRANT ALL PRIVILEGES ON TABLE telephony_provider_credential TO pruva;
GRANT ALL PRIVILEGES ON TABLE telephony_caller_number TO pruva;
GRANT ALL PRIVILEGES ON TABLE task_campaign TO pruva;
GRANT ALL PRIVILEGES ON TABLE task_target_contact TO pruva;
