-- ============================================================================
-- Pruva Voice Phase 3: Webhook Subscriptions, Delivery Logs & Audio Metadata
-- ============================================================================

-- 1. Webhook Subscriptions Table
CREATE TABLE IF NOT EXISTS webhook_subscription (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenant(id) ON DELETE CASCADE,
    target_url TEXT NOT NULL,
    secret_hash TEXT NOT NULL, -- Stored encrypted or HMAC key
    description VARCHAR(255),
    subscribed_events JSONB NOT NULL DEFAULT '["call.completed", "lead.qualified", "appointment.scheduled"]'::jsonb,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_webhook_sub_tenant ON webhook_subscription(tenant_id);

-- 2. Webhook Delivery Audit Log Table
CREATE TABLE IF NOT EXISTS webhook_delivery_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    subscription_id UUID NOT NULL REFERENCES webhook_subscription(id) ON DELETE CASCADE,
    tenant_id UUID NOT NULL REFERENCES tenant(id) ON DELETE CASCADE,
    event_type VARCHAR(64) NOT NULL,
    payload JSONB NOT NULL,
    target_url TEXT NOT NULL,
    response_status INT,
    response_body TEXT,
    attempt_count INT NOT NULL DEFAULT 1,
    duration_ms INT,
    delivered_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_webhook_log_tenant ON webhook_delivery_log(tenant_id, delivered_at DESC);
CREATE INDEX IF NOT EXISTS idx_webhook_log_sub ON webhook_delivery_log(subscription_id);

-- 3. Enhance Call Session with Recording Metadata and CRM Disposition
ALTER TABLE call_session 
ADD COLUMN IF NOT EXISTS recording_metadata JSONB,
ADD COLUMN IF NOT EXISTS crm_disposition JSONB;

-- 4. Seed default webhook subscription for the default tenant
INSERT INTO webhook_subscription (
    id, tenant_id, target_url, secret_hash, description, subscribed_events, is_active
) VALUES (
    'a1000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    'https://api.crm-example.com/webhooks/pruva',
    'whsec_prod_99f2b84a1e78c340d9b891823746a',
    'Enterprise HubSpot & CRM Sync Webhook',
    '["call.completed", "lead.qualified", "appointment.scheduled", "call.failed"]'::jsonb,
    TRUE
) ON CONFLICT (id) DO NOTHING;
