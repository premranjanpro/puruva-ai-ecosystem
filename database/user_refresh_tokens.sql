CREATE TABLE IF NOT EXISTS public.user_refresh_tokens (
    id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id            UUID NOT NULL,
    role               TEXT NOT NULL,
    token_hash         TEXT NOT NULL UNIQUE,
    device_id          TEXT NOT NULL,
    platform           TEXT NOT NULL DEFAULT 'web',
    os_version         TEXT,
    browser_name       TEXT,
    app_version        TEXT,
    device_model       TEXT,
    ip_address         TEXT,
    user_agent         TEXT,
    last_seen_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    refresh_count      INT NOT NULL DEFAULT 0,
    last_refreshed_at  TIMESTAMPTZ,
    access_ttl_minutes INT NOT NULL DEFAULT 60,
    expires_at         TIMESTAMPTZ NOT NULL,
    revoked_at         TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_refresh_tokens_user_device
    ON public.user_refresh_tokens (user_id, device_id)
    WHERE revoked_at IS NULL;
