# Device-Bound HttpOnly Cookie Refresh Token Architecture Plan

## 1. Overview
A production-grade, **device-bound, rotating Refresh Token** system shared by:
- **Admin Web** (`admin_puruva` via `HttpOnly` cookie + `credentials: 'include'`)
- **Kids Mobile App** (`flutter_puruva_kids` via `deviceId` + `Set-Cookie` / secure storage)
- **Backend API** (`api_puruva` / `AuthEndpoints.cs`)

---

## 2. Database Schema (`user_refresh_tokens`)
```sql
CREATE TABLE IF NOT EXISTS public.user_refresh_tokens (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL,
    role            TEXT NOT NULL,               -- 'user' | 'admin'
    token_hash      TEXT NOT NULL UNIQUE,        -- SHA-256(raw_refresh_token)
    device_id       TEXT NOT NULL,               -- Bound device identifier
    platform        TEXT NOT NULL DEFAULT 'web', -- 'android' | 'ios' | 'web'
    os_version      TEXT,                        -- e.g. 'Android 14', 'Windows 11'
    browser_name    TEXT,                        -- e.g. 'Chrome 131', 'Safari', or NULL for native app
    app_version     TEXT,                        -- e.g. '1.4.2+42'
    device_model    TEXT,                        -- e.g. 'Samsung SM-A546E', 'Desktop'
    ip_address      TEXT,                        -- Login IP (for audit & anomaly detection)
    user_agent      TEXT,
    last_seen_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    refresh_count   INT NOT NULL DEFAULT 0,      -- Total times this session rotated/refreshed
    last_refreshed_at TIMESTAMPTZ,               -- Timestamp of last refresh-token rotation
    expires_at      TIMESTAMPTZ NOT NULL,        -- e.g. NOW() + INTERVAL '30 days'
    revoked_at      TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_refresh_tokens_user_device
    ON public.user_refresh_tokens (user_id, device_id)
    WHERE revoked_at IS NULL;
```

---

## 3. Cookie & Security Configuration
- **Cookie Name:** `puruva_refresh`
- **Flags:**
  - `HttpOnly = true` (prevents XSS / JS `document.cookie` access)
  - `Secure = true` in Production (`false` on `http://localhost` dev)
  - `SameSite = SameSiteMode.Strict` (or `Lax` if cross-subdomain)
  - `Path = "/api/auth"` (cookie is ONLY sent to `/api/auth/*` endpoints)
  - `Expires = DateTimeOffset.UtcNow.AddDays(30)`

---

## 4. API Endpoints (`api_puruva/Endpoints/AuthEndpoints.cs`)

### A. Login (`POST /api/auth/verify-otp` & `POST /api/auth/admin-login`)
1. Client sends `deviceId` in request body (or `X-Device-Id` header).
2. Server validates OTP / admin credentials.
3. Server generates:
   - **Short-lived Access Token (JWT):** `15–60 min`
   - **Cryptographic Refresh Token:** `Convert.ToBase64String(RandomNumberGenerator.GetBytes(64))`
4. Server stores `SHA-256(refreshToken)`, `deviceId`, `ipAddress`, `userAgent`, `expiresAt` in `user_refresh_tokens`.
5. Server sets `Set-Cookie: puruva_refresh=<raw_token>; HttpOnly; ...` and returns `{ accessToken, expiresIn, user }`.

### B. Refresh (`POST /api/auth/refresh-token`)
1. Client sends `POST /api/auth/refresh-token` with `credentials: 'include'` and `X-Device-Id: <deviceId>`.
2. Server reads `puruva_refresh` cookie, computes `SHA-256`, and fetches the active row (`revoked_at IS NULL AND expires_at > NOW()`).
3. **Device Binding Check (Dynamic IP Safe):**
   - `ip_address` is **audit-only** (`last_ip_address` is updated on every refresh so Wi-Fi ↔ 4G/5G roaming never breaks login).
   - If `row.device_id != request.deviceId`:
     - **Suspected theft!** Immediately revoke the token (`revoked_at = NOW()`), clear the cookie, log security alert with IP, and return **`401 Unauthorized`**.
4. **Token Rotation:**
   - Revoke old row (`revoked_at = NOW()`).
   - Issue new `accessToken` + new `puruva_refresh` cookie (inserted as new row with same `deviceId` and current `ipAddress`).

### C. Logout (`POST /api/auth/logout`)
1. Reads `puruva_refresh` cookie, sets `revoked_at = NOW()` for that token (and `deviceId`), and deletes the cookie.

---

## 5. Client Integration

### Admin Web (`admin_puruva`)
- All `/api/auth/*` calls use `credentials: 'include'` and `X-Device-Id` (persisted UUID in `localStorage`).
- Global `fetch` wrapper: on `401 Unauthorized`, calls `POST /api/auth/refresh-token` once (deduplicated with an in-flight promise), updates `accessToken`, and retries the original request. If refresh returns `401`, redirects to Login.

### Mobile App (`flutter_puruva_kids` → `ApiClient`)
- Generates & persists a stable `deviceId` in `FlutterSecureStorage`.
- Sends `X-Device-Id` on login and refresh; stores `puruva_refresh` cookie from `Set-Cookie` in `FlutterSecureStorage` and attaches `Cookie: puruva_refresh=...` on `/api/auth/refresh-token`.
- On `401`, `ApiClient` silently refreshes and retries the failed request.

---

## 6. Admin Login Sessions Report & Token Control
A dedicated **Login Sessions & Token Control** panel in `admin_puruva`:
- **Active Sessions Table:** Lists `user_id`, `role`, `platform` (`android` / `ios` / `web`), `os_version` (e.g. `Android 14`), `browser_name`, `app_version`, `device_model`, `device_id`, `last_ip_address`, `last_seen_at`, `refresh_count`, `last_refreshed_at`, `refresh_expires_at`, and `access_ttl_minutes`.
- **Force Logout (`POST /api/admin/sessions/{id}/revoke`):** Admin can revoke any user's/device's refresh token immediately.
- **Extend Token Expiry (`POST /api/admin/sessions/{id}/extend`):** Admin can extend both `refresh_token` expiry (`+N days`) and `access_token` TTL (`access_ttl_minutes`) for any active session.
