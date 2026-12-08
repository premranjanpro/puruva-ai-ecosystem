# API & Admin Architecture Guide (`api_puruva` + `admin_puruva`)

## 1. Shared vs. Separate Strategy

Both `flutter_calling_app` and `flutter_puruva_kids` share **LiveKit WebRTC (`7880`)**, **PostgreSQL 16 (`pruva_voice`)**, **Redis (`6379`)**, and **`api_puruva` (.NET 9, port `5063`)**.

### Why Share `api_puruva` Now:
- Single LiveKit token minting service (`LiveKitTokenService.cs`)
- Single SignalR hub (`CallHub.cs`) and FCM notification pipeline (`FcmService.cs`)
- Single PostgreSQL instance and AI call/memory persistence

### Mandatory Isolation Rules (`app_type`):
1. **JWT Claim `app_type`:** `'calling_adult'` vs `'puruva_kids'`
2. **Persona Filtering (`/api/ai/options`):**
   - `puruva_kids` only receives `persona_role_kids_learning` (Unified Puruva).
   - `calling_adult` receives `persona_role_companion`, `persona_role_romantic_chat`, `persona_role_english_tutor`, etc.
3. **Endpoint Guards:**
   - Kids users cannot call `/api/wallet/*`, `/api/upi/*`, `/api/hosts/*`, or adult `/api/calls/*`.
4. **Admin Separation (`admin_puruva`):**
   - Split Admin UI into two top-level modes:
     - **Calling & Companion Admin** (Hosts, Wallet/UPI, Referrals, Adult Personas, Campaigns)
     - **Puruva Kids Admin** (Child Profiles, Study Curriculum, Learning Progress, Godot `.pck` Versions, Safety Logs)

---

## 2. Core Endpoints (`api_puruva/Endpoints/`)

| Group | Key Endpoints | Notes |
| :--- | :--- | :--- |
| **Auth** | `/api/auth/send-otp`, `/api/auth/verify-otp` | OTP + JWT issuance |
| **AI Calls** | `POST /api/ai/calls/start`, `POST /api/ai/calls/{id}/end`, `GET /api/ai/options` | Mints LiveKit token with `persona_id`, `user_id`, `call_id` metadata |
| **AI Text Chat** | `POST /api/ai/text-chat` | **Upgrade required:** Forward to Python `ai-agent` HTTP/SSE brain instead of hardcoded `if/else` |
| **Memory & Learning** | `GET /api/ai/memory`, `POST /api/ai/memory/append-turn`, `POST /api/ai/calls/{id}/learning-report` | Persists dialogue turns, summaries, and child learning progress |
| **Godot Events** | `POST /api/ai/godot-event` | Logs 3D world telemetry & achievements |
| **Host Calling** | `/api/calls/*`, `/api/hosts/*`, `/hubs/call` | SignalR + LiveKit user-to-host calling (`flutter_calling_app` only) |
| **Wallet & UPI** | `/api/wallet/*`, `/api/upi/*`, `/api/referral/*` | Coins, UPI recharge, host withdrawals (`flutter_calling_app` only) |

---

## 3. Database Tables (`database/`)

- `app_user` — Users, roles, language, age/DOB
- `call_session` — Call logs, durations, status
- `ai_persona_config` — Dynamic persona prompts, voices, visibility
- `ai_user_memory` — Long-term user memory
- `ai_call_message` — Turn-by-turn transcript (`user` / `assistant`)
- `kids_learning_progress` *(to be added/standardized)* — Child age group, stars, level, topic mastery, next recommended activity
- `memory_embeddings` & `curriculum_embeddings` *(pgvector)* — Vector search for RAG and long-term memory
