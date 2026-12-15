# Puruva / WorkSpaceCallingAgent — Analysis & Improvement Guide

Date: 2026-12-14. Based on a static scan of the repo (file sizes, grep patterns, docker-compose, Program.cs, KidsSocialEndpoints.cs). Runtime behaviour, DB contents and Flutter/Godot code were NOT reviewed in depth.

## 1. Architecture (as found)

| Part | Tech | Role |
|---|---|---|
| `api_puruva` | .NET 9 minimal API, Dapper/Npgsql, SignalR, JWT | Main backend (~256 routes) |
| `admin_puruva` | React + Vite, nginx | Admin panel |
| `ai-agent` | Python (LiveKit agent + `text_chat_server.py`), Groq | Voice/text AI brain |
| `flutter_calling_app`, `flutter_puruva_kids` | Flutter (+ Godot .pck) | Mobile apps |
| Postgres(pgvector), Redis, LiveKit | docker-compose | Infra |

The split into API / admin / AI brain / infra is sensible. The problems are inside each part, not in the high-level split.

## 2. What is good
- Clear service split, Docker Compose with healthchecks.
- Postgres + pgvector + Redis are reasonable choices.
- `ai-agent` has a real `tests/` folder (several test files).
- Admin group in `AdminEndpoints.cs` correctly uses `MapGroup("").RequireAuthorization("AdminOnly")`.

## 3. Problems, by priority

### P0 — Security (fix first)
1. **Unauthenticated admin routes.** `KidsSocialEndpoints.cs` has 51 routes, 30 under `/api/admin/...`, and **0** `RequireAuthorization`. Program.cs has no fallback policy. So anyone who can reach port 5063 can list kids' conversations and delete data. **This includes the delete endpoints added in this session** (`DELETE /api/admin/kids/sessions/{key}`, `DELETE /api/admin/kids/messages/{id}`, `DELETE /api/kids/sessions/{key}`). Overall only 57 `RequireAuthorization` for ~256 routes.
   - Fix: put all `/api/admin/*` routes in the `AdminOnly` group; make the admin UI send the JWT (`Authorization: Bearer`) on every `fetch`; add a fallback policy (`RequireAuthenticatedUser`) and explicitly `AllowAnonymous` only the public ones (login/OTP, public kids app routes). For kid-app routes, check that the session/user belongs to the caller (today a session key alone is enough).
2. **Default secrets in `docker-compose.yml`**: `change_this_password`, `change_this_very_long_secret_32_chars_minimum`, `devkey/devsecret...`, `Otp__Provider: Mock`. If deployed as-is, JWTs can be forged and OTP is fake. Fail startup if these defaults are used in Production.
3. **CORS `AllowAnyOrigin/Header/Method`** — restrict to the admin and app origins.
4. **Ports exposed to host**: Postgres 5432, Redis 6379 published. Remove those `ports:` in production (internal network only). Swagger is enabled unconditionally — restrict to Development.
5. `.env` is git-ignored (good) — verify it was never committed in history (`git log --all -- .env`) and rotate keys if it was. Add `.env.example` entries for every key.
6. Kids data (children's chats, phone numbers) → privacy/compliance (DPDP Act in India, COPPA/GDPR-K if applicable): add consent, retention policy, audit log for deletes. Note deletes are currently hard deletes with no audit trail.
7. JWT: `ValidateIssuer/Audience = false`; set issuer/audience and shorter lifetimes + refresh.

### P1 — Backend code quality
1. **God files**: `AiCallEndpoints.cs` 2379 lines, `KidsSocialEndpoints.cs` 2081 lines (51 routes, inline SQL, DTOs, seeding all together). Split per feature: `Kids/Sessions`, `Kids/Resources`, `Kids/Adventures`, `Kids/Users`, … each with endpoints + a service + a repository.
2. **Schema created at runtime**: 57 `CREATE TABLE IF NOT EXISTS` / `ALTER TABLE ... IF NOT EXISTS` inside C# (Program.cs, endpoints, even inside telemetry requests). Use real migrations (DbUp, FluentMigrator or EF Core migrations) with a `schema_version` table; keep `database/*.sql` as the single source. Never run `ALTER TABLE` on a request path.
3. **Two overlapping conversation models**: `ai_call_message`/`call_session` (what the admin Progress page reads) vs `kids_conversation_session`/`kids_conversation_message` (what the old delete code and telemetry update use). Telemetry writes to `kids_conversation_message`, but the UI reads `ai_call_message`, so tool/RAG/token details may not appear. Pick one model.
4. **Duplicate code**: the same `DELETE /api/kids/sessions/{key}` was copy-pasted 7 times (the 8th route registration would have thrown at startup in some versions). Look for other duplicated routes: `dotnet build` doesn't catch them; add a test that enumerates endpoints and fails on duplicates.
5. **Swallowed errors**: 19 empty/bare `catch` blocks → failures vanish. Log with `ILogger` and return proper status codes. No global exception handler / ProblemDetails.
6. **No pagination** on admin lists (`LIMIT 60/40/80` hard-coded, date filter done client-side). Add `page/limit/from/to` server-side and indexes (`ai_call_message(call_session_id)`, `(user_id, persona_id, created_at)`).
7. `DbConnection` is registered scoped but never explicitly opened/disposed or wrapped in transactions. Multi-table deletes (e.g. messages + session) should run in one transaction.
8. 19 nullable-dereference warnings and the `SignalR.StackExchangeRedis 9.0.0` vulnerability (NU1903) → upgrade the package.
9. Use DTOs + validation (FluentValidation or data annotations) instead of `dynamic` query results.

### P1 — Frontend (admin_puruva)
1. **`App.jsx` is 7089 lines** with ~126 `fetch` calls and a very large number of `useState`. Split into pages/features (you already started with `pages/` and `components/`), and move state into feature hooks.
2. Create one `api.js` client (base URL, auth header, error handling, 401 → logout) instead of raw `fetch` everywhere; 85 hard-coded `localhost:<port>` references must become env config (`import.meta.env.VITE_*`).
3. Use React Router instead of hash parsing; React Query/SWR for caching, loading and error states; add confirm dialogs before destructive actions (delete currently has none).
4. Inline `style={{...}}` everywhere → CSS modules/Tailwind + design tokens. Bundle is 1.3 MB single chunk → route-level `React.lazy`.
5. No tests, no ESLint config visible → add Vitest + React Testing Library + ESLint.

### P2 — AI agent (Python)
1. `agent.py` is 1207 lines; split into config, tools, STT/TTS, workflow, memory.
2. Default model `qwen/qwen3.8-27b` via env — pin and verify it exists; add provider fallback and timeouts/retries (you already have an `ai_provider_pool` table — use it consistently).
3. Child-safety: add output moderation / content filter and a prompt-injection test set for the kids persona; log every tool call (you partly do).
4. Tests exist but need to run in CI; add a test for each tool and for RAG retrieval quality.

### P2 — DevOps / repo hygiene
1. **No CI** found (no `.github/workflows`). Add: build + test for .NET, `npm run build/lint/test`, `pytest`, `docker compose config`, dependency/secret scanning.
2. Binary assets in git (`.pck`, `.riv`, multiple 1.6 MB PNG copies) → Git LFS or build artifacts; remove duplicate images.
3. Dockerfiles: run as non-root, pin base image versions (`livekit-server:latest` → pinned tag), add healthchecks for api/admin/ai services, move to `docker-compose.override.yml` for dev vs prod.
4. Observability: structured logging (Serilog), `/health` endpoints, metrics (OpenTelemetry), error tracking (Sentry).
5. Backups for the Postgres volume.

### P3 — Docs
`README`, `docs/*`, `PROJECT_MASTER_ARCHITECTURE.md` exist — keep one up-to-date architecture doc and an API reference (Swagger is on; tag the endpoints).

## 4. Suggested target architecture

```
api_puruva/
  Features/
    Kids/{Sessions,Messages,Resources,Adventures,Users}/ (Endpoints, Service, Repository, Dtos)
    Calls/  Billing/  Personas/ ...
  Infrastructure/ (Db, Redis, LiveKit, Fcm, Migrations)
  Security/ (JWT, policies, ownership checks)
admin_puruva/src/
  api/client.js   features/<feature>/{pages,components,hooks}   routes.jsx
ai-agent/
  app/{config,tools,voice,workflow,memory,safety}   tests/
database/migrations/0001_*.sql ...   (applied by DbUp)
```

## 5. Roadmap

| Phase | Work | Effort |
|---|---|---|
| 1 (this week) | Auth on all admin routes + JWT in admin UI, secrets/ports/CORS/Swagger hardening, confirm dialog on delete | 2–4 days |
| 2 | Migrations tool, unify conversation tables, error logging + exception handler, transactions, indexes/pagination | 1–2 weeks |
| 3 | Split `AiCallEndpoints`, `KidsSocialEndpoints`, `App.jsx`; API client; env-based URLs | 2–3 weeks |
| 4 | CI/CD, tests (endpoint smoke tests, duplicate-route test, frontend tests), observability | 1–2 weeks |
| 5 | Privacy/compliance for kids' data, audit log, retention jobs | 1–2 weeks |

## 6. Quick wins (≤1 day each)
- Add `.RequireAuthorization("AdminOnly")` to a `/api/admin` group in `KidsSocialEndpoints.cs` and send the token from the admin UI.
- Make Swagger dev-only; restrict CORS.
- Remove published 5432/6379 ports.
- Add a startup check that refuses default secrets in Production.
- Log inside every empty `catch`.
- Add a duplicate-route test.

---

# Part 2 — Flutter Puruva Kids, RAG, Agent, MCP (added 2026-12-14)

Scope of this part: I read `rag/*.py`, `mcp_server/puruva_mcp.py`, `mcp_server/tool_client.py`, `orchestrator/llm_orchestrator.py` (skimmed via grep), `api_puruva/Endpoints/KidsRagEndpoints.cs`, `flutter_puruva_kids/pubspec.yaml`, `lib/services/api_client.dart` and ran pattern counts over `lib/`. I did **not** run the app, the tests, or the RAG queries, and I did not read `agent.py` (1207 lines) or the 3370-line `kids_games_tools.py` line by line. Items marked *(verify)* are things I could not confirm from code alone.

## 7. Flutter — `flutter_puruva_kids`

Facts found: 83 Dart files, 12 screens >600 lines, only 2 test files (`widget_test.dart`, `kids_roadmap_contracts_test.dart`), 11.9 MB of assets.

### P0 — Security / child safety
1. **Auth token in plain `SharedPreferences`** (`api_client.dart`: `prefs.setString('auth_token', ...)`). Use `flutter_secure_storage` (Keychain/Keystore). Not currently a dependency.
2. **Default API URL is a hard-coded LAN IP over cleartext HTTP**: `http://192.168.29.221:5063` (`api_client.dart` line 9). Release builds must use an HTTPS URL via `--dart-define=API_BASE_URL=...` and no runtime URL override in production builds. The "set base URL" feature lets anyone redirect the app to another server — keep it debug-only.
3. **Release build is signed with the debug key** (`signingConfig = signingConfigs.getByName("debug")` in `android/app/build.gradle`), and I found no `minifyEnabled`/obfuscation setting. Add a real keystore (outside git), R8 shrink + `--obfuscate --split-debug-info`. Play Store will reject a debug-signed build anyway.
4. **Token/FCM logging**: `fcm_service.dart` lines 25, 50, 58 `print` token-related values; 103 `print(` calls in total. Remove from release (use `debugPrint` guarded by `kDebugMode`, or a logger). Also set `avoid_print: true` (currently `false` in `analysis_options.yaml`).
5. **Kids-app compliance** *(verify)*: Google Play Families Policy / COPPA / DPDP require a parental gate before external links, purchases, and chat/voice features, a privacy policy link, no behavioural ads/analytics SDKs without consent, and data-deletion path. I did not find a parental gate in the scan — check for it. Mic permission is requested (voice calls) — show a clear parent-facing explanation.
6. `calling_screen.dart` falls back to `ws://localhost:7880` and `kids_interactive_dashboard_screen.dart` rewrites `localhost` to a host IP — dev hacks in production code. Make the server always return the public `wss://` URL and delete the rewriting.

### P1 — Architecture & code quality
1. **God files**: `widgets/dynamic_interactive_bottom_sheet.dart` **6325 lines**, `screens/kids_interactive_dashboard_screen.dart` **4369 lines**, `home_screen.dart` 1666. Split per feature (widgets per game/quiz/story type, a `SheetRouter` that maps the `interactive_ui` payload type → widget).
2. **State management is ad-hoc**: 342 `setState` calls, no Provider/Riverpod/Bloc (my regex hit only a handful of `ChangeNotifier/ValueNotifier/StreamController` in 5 files). Adopt Riverpod (or Bloc) for: auth/session, call state, kid profile, adventure packages. Screens then become thin.
3. **Swallowed errors**: 91 `catch (_)` blocks. Log them (and report to Crashlytics/Sentry) and show a child-friendly retry state. Distinguish network errors from parse errors.
4. **Networking**: `ApiClient` has a single 12 s timeout, no retry/backoff, no 401 handler (token expiry → forced logout/refresh), and static mutable state (`ApiClient.token`, `baseUrl`). Introduce an `ApiClient` instance with an interceptor-like wrapper (or `dio`), typed DTOs (`json_serializable`/`freezed`) instead of `Map<String,dynamic>`.
5. **Async safety**: 297 `await`s vs 176 `mounted` references — spot-check that every `setState`/`Navigator` after an `await` is guarded by `if (!mounted) return;`. 134 `dispose()` calls is good; check LiveKit room, SignalR connection, audio players and `StreamSubscription`s are all disposed (call screens are the usual leaks).
6. **Package name mismatch**: pubspec `name: pruva_voice` with description "Puruva AI Kids" and applicationId `hello24.kids`; rename the Dart package to `puruva_kids`. Spelling "pruva/puruva/hello24" is mixed across the repo — pick one brand string.
7. **Lints**: `deprecated_member_use: ignore` hides upgrade work; `avoid_print: false`. Turn both back on and fix; add `very_good_analysis` or at least `flutter_lints` + a few strict rules in CI.
8. **Dependencies**: both `flutter_tts` and server-side TTS exist; `signalr_netcore` + LiveKit data channels both carry realtime events — document which channel owns what to avoid duplicate/out-of-order events. Run `flutter pub outdated`; `rive ^0.13`, `google_fonts` (runtime font download → bundle fonts for offline/kids on poor networks).
9. **Offline & performance**: adventure packages are cached (good — SHA-256 integrity check exists). Add: image caching (`cached_network_image`), `const` constructors, `ListView.builder` for long lists, and profile the 6000-line sheet for rebuild cost (`RepaintBoundary`, split widgets).
10. **Accessibility/UX for kids**: large tap targets, TTS fallback if network fails, volume/screen-time limits, "parent zone". Localization folder exists — verify Hindi/English strings are not hard-coded in the huge widget files.

### P1 — Testing
Only 2 test files. Add: unit tests for `ApiClient` (timeouts, 401), JSON parsing of every `interactive_ui` payload (golden JSON fixtures shared with `ai-agent` tests — this is the contract that breaks most often), widget tests for quiz/puzzle/story sheets, and 1–2 `integration_test` flows (login → call → quiz). Run in CI with `flutter test --coverage`.

## 8. RAG

### What exists (three separate retrieval paths)
| Path | Where | Embedding | Store |
|---|---|---|---|
| A. In-process RAG | `rag/retriever.py` + `vector_store.py` + `embeddings.py` | 128-dim CRC32 hashed words/bigrams/trigrams (optional `sentence-transformers` if `USE_DENSE_EMBEDDINGS=true`) | Python list, linear scan, loaded from `ai-agent/data` at startup. Used by MCP `search_knowledge` |
| B. pgvector RAG | `rag/vector_service.py` ↔ `KidsRagEndpoints.cs` | 768-dim: Gemini `text-embedding-004` **if** `GEMINI_API_KEY` exists, else SHA-256 token hash | Postgres `kids_knowledge_vectors` (`vector(768)` + HNSW cosine) |
| C. Legacy tables | `database/create_phase2_vector_memory.sql` | — | `memory_embeddings`, `curriculum_embeddings` with `embedding_json JSONB` (no vector type/index) |

### Verification findings (problems)
1. **Mixed, incompatible vectors in one table (critical for correctness).** Table B can contain (a) real Gemini embeddings, (b) Python SHA-256 fallback vectors, (c) C# `BuildDeterministicVectorString` vectors from `/api/kids/rag/reindex-all`. (b) and (c) use *different tokenization* (`str.split()` vs splitting on space/comma only) so the same text gives different vectors, and neither is comparable with (a). If the Gemini key is missing at index time but present at query time (or the reverse), cosine similarity is meaningless. The admin "Re-index" button (RAG Vectors: 0 in the first screenshot) uses path (c).
2. **Fallback "embeddings" are not semantic.** They are signed hashed bag-of-words: they only match on identical tokens, not meaning ("shers" vs "lion"). With `min_score = 0.45` most real kid questions will return nothing, which is exactly why "RAG Vectors: 0 / no results" can look like RAG isn't working. For Hindi/Hinglish this is worse (no stemming, spelling variants).
3. **`text-embedding-004` is a legacy Gemini embedding model** *(verify against current Google docs; newer `gemini-embedding-001` exists and may require different dims/`outputDimensionality`)*. The code checks `len(values) == 768` and silently falls back otherwise — a model change would silently degrade to hash vectors. Log a clear error and fail indexing instead of falling back.
4. **API key is sent in the URL query string** (`...embedContent?key=...`) → ends up in logs/proxies. Send it as the `x-goog-api-key` header.
5. **Three different `min_score` defaults** (0.05 in store, 0.08 in retriever, 0.45 in vector service/C#) and no evaluation to justify any of them.
6. **Path A is O(N) pure-Python** cosine over every chunk per query, and with only 128 hash buckets collisions are frequent. Fine for a few hundred chunks, not for thousands. It also lives only in each process's memory (voice agent and text server each load their own copy).
7. **Endpoints unauthenticated**: `/api/kids/rag/index`, `/search`, `/stats`, and **`/reindex-all`** (loops row-by-row, one INSERT per item) have no `RequireAuthorization`. Anyone can write vectors (RAG poisoning → kids receive attacker-controlled "knowledge") or trigger heavy reindex jobs.
8. `EnsureVectorSchemaAsync` runs `CREATE EXTENSION` + `CREATE TABLE` + `CREATE INDEX` on **every request**. Move to migrations.
9. `/rag/stats` swallows exceptions and returns `total = 0` — that makes a broken DB look like an empty index. Return a 500/`status: error`.
10. `reindex-all` only covers `kids_study_material`; resources (`kids_learning_resource`), stories, quizzes, adventures and curriculum are not re-indexed. No incremental indexing when admin edits content (needs a hook on create/update/delete, plus deletion of stale vectors — deleted material currently stays searchable).
11. No chunking (whole `title + content` as one vector), no metadata filters (age group, language, subject), no hybrid search (keyword + vector), no reranker, no citation of source IDs in the prompt, no dedupe.
12. No evaluation: there is a `test_curriculum_retrieval.py` but no dataset with expected hits, recall@k, or latency numbers.

### Improvements (in order)
1. **Decide one canonical store: pgvector (path B).** Retire path A (or make it a thin client of B) and delete the unused JSONB tables or migrate them.
2. **One embedding provider, versioned.** Add `embedding_model` and `embedding_dim` columns; embed in **one place** (the Python service, or a single C# service) — remove the C# SHA-256 generator. If the real embedder is unavailable, **skip/queue** indexing instead of storing fake vectors. Recommended: a multilingual model (Gemini embedding, or `multilingual-e5` / `paraphrase-multilingual-MiniLM` via `sentence-transformers` already supported behind `USE_DENSE_EMBEDDINGS`) so Hindi/Hinglish queries work.
3. **Hybrid retrieval**: Postgres `tsvector` full-text (or `pg_trgm` for spelling variants) + vector, merged with Reciprocal Rank Fusion; filter by `age_group`, `language`, `subject`, `is_active`.
4. **Re-index pipeline**: background job + triggers on admin CRUD; `content_hash` column to skip unchanged rows; batch upserts; delete vectors when source deleted; "re-index status" in admin UI.
5. **Chunking & prompt injection of context**: chunk long stories (~200–400 tokens, overlap), return `source_type/source_id/title` with every match, instruct the LLM to answer only from context for factual kids content and to say "I don't know" otherwise; cap total injected context.
6. **Safety**: authenticate indexing/search; treat retrieved text as untrusted (strip instructions); allow-list `source_type`.
7. **Evaluation**: create 50–100 Hindi/English/Hinglish kid questions with expected `source_id`s; track recall@3, MRR and p95 latency in CI; tune `min_score` from data, not guesses. Log `rag_used`, top score and chosen source per turn (the admin Details panel already has fields for this — make sure telemetry actually writes them).
8. **Performance**: tune HNSW (`m`, `ef_construction`, `SET hnsw.ef_search`), cache query embeddings for frequent questions in Redis.

## 9. Agent (LiveKit voice agent + text server + orchestrator)

Observed in `orchestrator/llm_orchestrator.py` and `docker-compose.yml`:
- Primary model default `qwen/qwen3.8-27b`, fallback `openai/gpt-oss-120b` (Groq). `ResilientGroqLLM` retries with backup models, then a text-only fallback — **good resilience pattern**.
- `max_tokens` forced to 250 (650 for reasoning models) — good for latency.
- Conversation history truncated to the **last 4 turns** (`user_or_ai[-4:]`, `conversation[-4:]`), with a comment that safety/tool rules must not be cut — good intent.
- Greeting generation has a 1.2 s timeout with a default fallback greeting.

### Findings / what to improve
1. **Model IDs must be verified**: confirm `qwen/qwen3.8-27b` and `openai/gpt-oss-120b` are valid, currently-served Groq model IDs (`curl https://api.groq.com/openai/v1/models`). A wrong ID makes the primary path fail on every turn and silently push all traffic to the fallback. Add a startup check that logs the resolved model list and fails fast. Keep model names in the `ai_provider_pool` table / config, not hard-coded in 3 places (compose default, `LLMOrchestrator`, class default).
2. **Four-turn memory is short** for a tutoring flow (quiz → answer → follow-up). You do have long-term memory (`kids_memory_service`, `family_memory_manager`, `ai_user_memory`); add a rolling **summary** of older turns instead of dropping them, and always pin the current activity state (current quiz/puzzle id, question, expected answer) in the system context so the child's "answer" is evaluated against the right question.
3. **No explicit child-safety layer found** in the files I searched (no moderation, blocked-topics list, or output filter hits in `llm_orchestrator.py`/`text_chat_server.py`). Add: input moderation (PII like phone/address, self-harm, adult content), output filter before TTS, prompt-injection tests ("ignore previous instructions"), refusal style for kids, and a parent-visible log. Persona prompts live in `personas/*`; add a shared non-overridable safety preamble.
4. **Big files**: `agent.py` 1207 lines, `kids_games_tools.py` **3370 lines**, `llm_orchestrator.py` 600, `events/call_events.py` 609. Split `kids_games_tools.py` per game with a registry (the `toolchain/registry.py` already exists — use it).
5. **Many tools = LLM confusion & latency.** `toolchain` has 30+ tool modules. Use the `intent_classifier` / `smart_game_router` to expose only the 5–8 relevant tools per turn (you already partly do). Measure tool-call accuracy with a test set; log wrong-tool calls.
6. **Observability**: `latency_tracker.py` exists — export STT/LLM/TTS timings per turn to the same telemetry the admin Details panel reads (`input_tokens`, `output_tokens`, `tool_name`, `rag_used`). Today telemetry is written to `kids_conversation_message` while the Progress page reads `ai_call_message` (see Part 1 §3 P1.3), so those fields may display as defaults. Unify.
7. **Compose**: `ai-brain` and `ai-voice-agent` build from the same image but run different commands and **both set `GROQ_API_KEY` but not `GEMINI_API_KEY`/`SARVAM_API_KEY`** → the RAG embedder will silently use the hash fallback in Docker (matches "RAG vectors: 0" symptoms). Pass all needed keys explicitly, and add healthchecks. `HELLO_API_URL` vs `PURUVA_API_BASE_URL` — two env names for the same backend URL (`vector_service.py` uses `PURUVA_API_BASE_URL` default `localhost:5063`, which is **wrong inside Docker**; there it should be `http://api:8080`). This alone can make every RAG call fail with a swallowed warning. Use one variable.
8. **Secrets/PII in logs**: logger records full conversation turns; mask phone numbers, tokens and child names in logs.
9. **Cost/latency controls**: per-user rate limit and daily token budget (Redis), circuit breaker on the provider, cache of frequent answers, streaming TTS sentence-by-sentence (you have `sentence_stream.py` — good).
10. **Tests**: `ai-agent/tests/` has 14+ test files — keep them, but add: golden-conversation regression tests (fixed LLM stub), tool-schema contract tests shared with Flutter, and a CI job running `pytest -q` in the Docker image. Remove `venv/` from the repo folder or ensure it is ignored (it is, via `.gitignore`, but it slows IDE search and my scans).

## 10. MCP server & tool client

Observed:
- `mcp_server/puruva_mcp.py`: FastMCP server `puruva-ai-tools` with tools `search_knowledge`, `emit_godot_world_command`, `suggest_companion_activity`, `get_user_memory`, `get_kids_quiz`, `get_kids_puzzle`, `get_kids_story`, `get_kids_learning_card`, … (378 lines).
- `mcp_server/tool_client.py`: `ToolExecutor` abstraction with three implementations — stdio MCP client, in-process client, and `ResilientMcpToolClient` that tries stdio then falls back to in-process. **Default transport is `inprocess`** (`PURUVA_MCP_TRANSPORT`).
- Godot payloads are validated with an allow-list of worlds/actions (`validate_godot_payload`) — good.

### Verification findings
1. **"MCP" is effectively just a Python function registry today.** With the default in-process transport there is no process isolation, no network boundary and no independent versioning; MCP adds overhead without its main benefit. That's fine if intentional — then say so in docs and keep MCP only where you need external clients (e.g. Claude/other agents) to reuse the tools.
2. **Stdio mode is expensive**: `_with_session` spawns a **new Python subprocess, imports the whole server (RAG index load included) and runs `initialize()` for every single tool call**. With a 4–5 s timeout in a live voice call this will time out/fallback often. If you want stdio/HTTP MCP: keep one long-lived session (connect once, reuse, reconnect on failure) or use streamable-HTTP transport as a separate service.
3. **Silent fallback hides failures**: stdio errors log a warning then run the in-process tool — you won't notice the "real MCP" path is broken. Emit a metric/counter and surface it in the admin.
4. **Authorization gap — LLM-supplied `user_id`**: `get_user_memory(user_id, persona_id)` and similar tools take the user id **as a tool argument chosen by the model**. A prompt-injected or confused model can request another child's memory. Bind identity server-side: inject `user_id`/`call_id`/`persona` from the authenticated session context into the tool call and **remove them from the tool schema** the LLM sees; the tool should refuse mismatches.
5. **`emit_godot_world_command` validation is only on the client side** (`validate_godot_payload` in `tool_client`). Anyone calling the MCP server directly gets unvalidated payloads. Validate inside the server tool too (single shared validator).
6. **Tool output parsing**: `json.loads(raw) if raw.startswith("{")` — list-shaped JSON or plain text is wrapped as `{"raw": ...}`; tools return JSON **strings** instead of structured content. Prefer returning typed structured results (MCP structured output / Pydantic models) and declare an `outputSchema`.
7. **Blocking work inside sync tools**: `search_knowledge` and `suggest_companion_activity` are synchronous and run CPU-bound cosine scans inside the event loop → can stall voice audio. Make them `async` and use `asyncio.to_thread`, or move retrieval to pgvector (see RAG §8).
8. **Tool timeouts & retries**: 2 s for memory, 4–5 s for calls; no retry/backoff or circuit breaker, no per-tool timeout table. Voice turns should have a hard budget (e.g. 1.5 s for lookup tools) with a spoken filler ("Ek second…") for slower ones.
9. **No auth/rate-limit on the MCP server** and tools call the backend over HTTP with no service token (`aiohttp` GET to `/api/ai/memory` with no `Authorization`). Once the backend endpoints get `RequireAuthorization` (Part 1 P0), tools need a service-to-service JWT/API key.
10. **Two tool systems coexist**: MCP tools (`puruva_mcp.py`) and the LiveKit `toolchain/*` function tools. Overlap (quiz/puzzle/story fetch) means two places to fix bugs. Pick the `toolchain` registry as the single definition and generate the MCP server from it (or the reverse).
11. **Testing**: add tests that (a) `list_tools()` equals the expected set, (b) each tool's JSON schema matches Flutter's expectations, (c) stdio client reuses one process (when implemented), (d) injection attempt with another user's id is rejected.

## 11. Updated priority roadmap (all parts)

| Phase | Work | Where |
|---|---|---|
| 1 | Auth on `/api/admin/*`, `/api/kids/rag/*`, admin UI sends JWT; fix secrets/CORS/ports/Swagger | api, admin |
| 1 | Flutter: secure token storage, HTTPS default URL, release signing + obfuscation, remove token prints | flutter_puruva_kids |
| 1 | Fix Docker env: `PURUVA_API_BASE_URL`/`HELLO_API_URL` unify, pass `GEMINI_API_KEY`, verify Groq model IDs | compose, ai-agent |
| 2 | RAG: single embedder + `embedding_model` column, re-index with real embeddings, hybrid search, delete stale vectors, auth | ai-agent, api |
| 2 | MCP/agent: bind identity server-side, validate in server, keep one MCP session (or drop stdio), async tools | ai-agent |
| 2 | Unify conversation/telemetry tables (admin Details) | api |
| 3 | Safety layer (moderation + injection tests), rolling summary memory, tool-set narrowing | ai-agent |
| 3 | Flutter: split the two 4–6 k-line files, adopt Riverpod, typed API layer, error reporting | flutter_puruva_kids |
| 4 | CI: dotnet build/test, `npm run build`, `flutter analyze/test`, `pytest`, RAG eval gate, contract tests for `interactive_ui` JSON | repo |
| 5 | Compliance for kids' data (parental gate, consent, retention, audit log) | all |

## 12. Quick wins from Part 2 (≤1 day each)
- Set `PURUVA_API_BASE_URL=http://api:8080` (or reuse `HELLO_API_URL`) and pass `GEMINI_API_KEY` in `docker-compose.yml` for `ai-brain`/`ai-voice-agent`; then re-run **Re-index** and check `RAG Vectors` count and `SELECT source_type, count(*) FROM kids_knowledge_vectors GROUP BY 1`.
- Run `curl https://api.groq.com/openai/v1/models -H "Authorization: Bearer $GROQ_API_KEY"` and confirm both model IDs.
- Move Gemini key to a header in `vector_service.py`.
- Add `RequireAuthorization("AdminOnly")` to `reindex-all` and `index`; service token for the agent.
- Flutter: `flutter pub add flutter_secure_storage`, switch token read/write in `api_client.dart`; set `avoid_print: true` and fix the 103 prints.
- Remove `localhost` fallbacks in `calling_screen.dart` and the host-rewrite in `kids_interactive_dashboard_screen.dart`.
- Make `get_user_memory` ignore the LLM-provided `user_id` and use the session's id.

---

# Part 3 — Dynamic Context + Tool Selection, Tool Discovery Cache, Conversation Memory (vector), Semantic Answer Cache (added 2026-12-14)

Scope: I read `toolchain/registry.py`, `agent/context_manager.py`, `agent/intent_classifier.py`, `skills/registry.py`, `orchestrator/llm_orchestrator.py`, `orchestrator/kids_memory_service.py`, `workflows/companion_workflow.py`, the relevant parts of `agent.py`, and grepped the C#/SQL side. I did not run the agent or measure token/latency numbers; the "bugs" below are from reading code (each has a file:line so you can confirm).

## 13. Current state — what exists vs what does not

| Capability | Status | What actually exists |
|---|---|---|
| Dynamic context (per-turn assembled prompt) | **Partial** | `PersonaCompiler.build_dynamic_context` (profile + memory summary, clamped to 800 chars) and Redis short-term state (`kids:st:{user}`, 30 min). `PuruvaContext.build_llm_context()` (compact skill/world/puzzle/inventory string) **is written but never called**. |
| Dynamic tool selection | **Mostly static** | `ToolRegistry.create_context` picks one of 3 fixed bundles by persona (kids = 13 mixins, ~81 tools in `toolchain/`). Per turn, `_enforce_strict_token_budget` keeps only a hard-coded 8-tool `VOICE_CORE_TOOLS` set. `SKILL_TOOL_MAP` / `get_tools_for_skill()` (15 skills) exist but **nothing calls them**. Text chat (LangGraph) doesn't let the LLM call tools at all — modes are keyword-routed and MCP is invoked deterministically. |
| Tool Discovery Cache | **Missing** | `ToolRegistry.create_context` builds a new class with `type()` on every call; `/health` calls `list_tools()` every time; stdio MCP discovery spawns a process per call. (Existing caches are only for *content*: `kids_content_client` Redis+memory, `PersonaCompiler._COMPILED_CACHE`, provider-pool 60 s cache.) |
| Conversation Memory (vector search) | **Missing** | Memory today = last-call text summary (`ai_user_memory`), key-value facts (`kids_memory_fact`), Redis short-term topics, recent answers. The `memory_embeddings` table in `database/create_phase2_vector_memory.sql` is **not referenced by any Python or C# code**. pgvector is used only for curriculum knowledge (`kids_knowledge_vectors`), not for per-child conversation recall. |
| Semantic Answer Cache | **Missing** | No LLM-answer cache of any kind (exact or semantic). Every turn that reaches the LLM pays full tokens + latency. |

### Bugs found while reading (fix these first — they would undermine the new layers)
1. **Tools are pruned permanently, not per turn.** `llm_orchestrator.py:189-197` does `fnc_ctx._fncs = filtered` — it mutates the shared context, so after the first LLM call the session can only ever use the 8 core tools; `ask_kids_riddle`, `answer_kids_curiosity`, `teach_maths_tables`, etc. disappear. Selection must be non-destructive (build a per-request list).
2. **Intent classifier is called wrongly.** `agent.py:546` calls `classifier.classify(text)` but the method requires `(text, context)` → `TypeError` → swallowed by `except Exception` → falls back to `puruva_ctx.active_skill or "education"`. The keyword router effectively never runs on this path.
3. **"LLM fallback" is only in the docstring** of `intent_classifier.py` — no LLM/embedding fallback is implemented.
4. **Short-term memory key mismatch.** `KidsMemoryService` stores `world`, but `route_mode_and_intent` reads `short_mem.get("last_world")` (`companion_workflow.py:140`) → always `None`, so "wapas zoo chalo" can't resolve.
5. **History size inconsistent.** Voice path keeps 4 turns (`llm_orchestrator.py:178`, comment says 8); text path keeps 8 (`companion_workflow.py:267`).
6. `build_llm_context()` (PuruvaContext) and `SKILL_TOOL_MAP` are dead code — good raw material, just not wired.

## 14. Target architecture — "Context Engine" (one pipeline for voice + text)

```
child msg
  │
  ├─0 kids_guard (exists)
  ├─1 normalize + language detect + ONE embedding of the message (shared by 2,4,5)
  ├─2 Semantic Answer Cache lookup ──hit──▶ sanitize ▶ reply (skip LLM, log cache_hit)
  │        miss
  ├─3 Skill/intent routing: keyword (exists) → embedding match to skill descriptions → LLM fallback
  ├─4 Dynamic Tool Selection: core + skill allow-list + semantic top-k + sticky(active activity)   [per-request, non-destructive]
  ├─5 Context assembly under a token budget:
  │      persona (never truncated) | child profile | session state (PuruvaContext.build_llm_context)
  │      | memory recall (vector, top-3) | RAG (top-2) | last N turns (+ rolling summary)
  ├─6 LLM (tools = step 4)
  ├─7 sanitize_kids_output
  └─8 async post-turn: write memory candidates, write answer-cache entry (if eligible), telemetry
```

New package `ai-agent/context_engine/`: `turn_embedder.py`, `tool_catalog.py`, `tool_selector.py`, `memory_store.py`, `answer_cache.py`, `context_builder.py`, `flags.py`. Backend endpoints (C#, service-token protected like `/api/kids/rag/*`) own the pgvector tables, so Python keeps talking to the API (no direct DB from the agent).

**Embedding:** reuse `rag.vector_service.embed_text` (DB-managed provider/key, 768-d). Embed the message **once per turn** and pass the vector to cache, memory and tool selector. All three run in `asyncio.gather` with a 300–400 ms budget and **fail open** (no vector → skip cache/memory, use static tools). Fake hash vectors stay disabled.

## 15. Component designs

### 15.1 Tool Discovery Cache + Dynamic Tool Selection
- **Catalog:** build once at startup from the registry: `{name, description, params_schema_hash, mixin, skills[], personas[], always_on, sticky_group, cost}`; `catalog_hash = sha256(sorted(...))`.
- **Cache layers:** (a) in-process dict `persona_id → composite class` (stop calling `type()` per call; instances are still per call); (b) Redis `tools:catalog:{hash}` (JSON + per-tool embedding, TTL 24 h, key changes automatically when code/descriptions change); (c) MCP `list_tools()` result cached 60 s with single-flight; `/health` reads the cache.
- **Selection per turn (`tool_selector.select(ctx, msg_vec, skill, state) -> list[str]`):**
  1. `always_on` (disconnect_call, award_stars_and_celebrate, set_character_emotion) — ≤3
  2. `SKILL_TOOL_MAP[skill]` (wire the dead map) — ≤6
  3. **sticky** tools while an activity is active (e.g. quiz running → `evaluate_visual_quiz_answer` must stay available) — from `PuruvaContext.current_puzzle/active_skill`
  4. semantic top-k (cosine of `msg_vec` vs tool embeddings, k=3, min score 0.35) — catches requests the keyword router missed
  5. cap at 8–10 tools; deterministic order; log `tools_offered`.
- Replace `_enforce_strict_token_budget`'s destructive prune with: `llm.chat(..., fnc_ctx=ctx.subset(selected))` (build a lightweight subset view; never mutate the shared `_fncs`).
- Text-chat path: let the same selector choose which MCP tools the workflow may call; keep deterministic fast paths (world enter, mystery box) as-is.
- **Fix bugs 2–4 above** (call `classify(text, ctx_dict)`, implement the embedding fallback using skill descriptions, align `world`/`last_world`).

### 15.2 Conversation Memory (vector search)
**Table `ai_conversation_memory`** (API-owned, migration file + startup check like the RAG table):
```
id uuid pk, user_id uuid not null, persona_id text, session_key text, source_message_id uuid,
kind text check in ('fact','preference','episode','summary'),
text text not null, embedding vector(768) not null, embedding_model text,
importance real default 0.5, confidence real default 0.7,
created_at, last_accessed_at, access_count int, expires_at timestamptz,
UNIQUE (user_id, md5(text))
INDEX hnsw (embedding vector_cosine_ops); INDEX (user_id, kind, created_at desc)
```
- **Write path (async, after the reply):** every N=6 turns and at session end, a small LLM call extracts 0–3 atomic memories **only from the child's own statements** ("Meri mummy ka naam Riya hai", "mujhe sher pasand hai") + one rolling session summary. Dedupe: if cosine ≥ 0.92 to an existing memory of that user → update `last_accessed/importance` instead of inserting. Never store PII the guard redacted (phones/emails), nor anything flagged unsafe.
- **Read path:** `WHERE user_id = :uid` (mandatory), cosine top-3, `score ≥ 0.55`, rank = `0.6*sim + 0.2*recency_decay + 0.2*importance`; inject as a `=== MEMORY ===` block ≤ 400 chars (still inside the existing 800-char dynamic-context cap). Keep `kids_memory_fact` as the structured source of truth for names/favourites; vector memory handles fuzzy recall ("us din jo kahani sunayi thi").
- **Governance (kids data):** TTL 90 days default (`expires_at`), nightly purge job; admin UI to list/delete a child's memories; **deleting a session or "forget this child" must cascade** to memories with that `session_key`/`user_id` (hook into `DeleteKidsSessionAsync`); audit log of deletes; parental consent flag gates writing.
- **Isolation test (must exist):** user A's memory is never returned for user B, including when the LLM supplies another `user_id` (bound identity already enforced in MCP).

### 15.3 Semantic Answer Cache
**Table `ai_answer_cache`:**
```
id uuid pk, scope_hash text (persona_id|language|age_band|safety_level),
question_norm text, question_hash text, question_embedding vector(768),
answer_text text, source_ids text[], content_version text, model text,
hits int default 0, last_hit_at, created_at, expires_at, quality text default 'auto',  -- auto|approved|blocked
INDEX hnsw (question_embedding vector_cosine_ops), UNIQUE (scope_hash, question_hash)
```
- **Lookup:** (1) Redis exact `ansc:{scope_hash}:{question_hash}` (sub-ms); (2) pgvector top-1 within the same `scope_hash` and **current `content_version`**, accept if cosine ≥ **0.92** (start conservative; tune on the eval set; for Hinglish spelling variants real multilingual embeddings are required — another reason fake vectors must stay off), `quality != 'blocked'`, not expired.
- **Eligible to cache (all must hold):** puruva_kids safe input; mode ∈ {`teacher`, factual `talk`}; no tool call, no MCP action, no game/puzzle state; **no personal memory/child name used** (answer generated from a memory-free prompt or contains no personal tokens); RAG-grounded (≥1 source id) or curriculum fact; passes `sanitize_kids_output`; length 20–600 chars; not time-sensitive (weather/news/date).
- **Never cache:** refusals/blocked inputs, answers containing child name/PII, anything depending on `PuruvaContext` (current world/puzzle), model errors/fallback text.
- **Invalidation:** `content_version` mismatch (reuse `ComputeKidsContentVersionAsync`) → entry ignored; TTL 7 days; admin buttons "flush all", "block this answer" (sets `quality='blocked'`); a thumbs-down from parent/admin blocks and deletes similar entries.
- **Serve:** return cached text through the same output sanitizer, then through TTS; log `cache_hit=true, cache_score, cache_id`.
- **Shadow mode first:** log "would have hit" without serving for a week; review 100 sampled hits manually before enabling.

### 15.4 Dynamic Context assembly (`context_builder.py`)
Token budget (chars as proxy, tune with real tokenizer): persona static (never truncated) → profile ≤ 200 → session state (`build_llm_context`) ≤ 250 → memory ≤ 400 → RAG ≤ 600 → history last 6 turns + rolling summary ≤ 500 → tools schema (8–10 tools). Priority when over budget: persona > session state > history > memory > RAG. Single implementation used by both voice (`agent.py`) and text (`companion_workflow.generate_reply`) so behaviour stops diverging.

## 16. Step-by-step implementation plan

| Step | Work | Files | Done when |
|---|---|---|---|
| 0 | Fix bugs 1–5 (non-destructive tool subset, classify call, `last_world`, history size, wire `build_llm_context`) + unit tests | `llm_orchestrator.py`, `agent.py`, `companion_workflow.py`, `kids_memory_service.py` | tests prove tools aren't lost after turn 1; "wapas zoo" resolves |
| 1 | `flags.py` (env + `app_setting`): `CTX_TOOL_SELECT`, `CTX_MEMORY`, `CTX_ANSWER_CACHE` = off/shadow/on; telemetry fields `cache_hit`, `tools_offered`, `tools_called`, `memory_hits`, `ctx_tokens` added to `ai_call_message` + Details modal | `context_engine/flags.py`, `Program.cs`, `PuruvaKidsAdmin.jsx` | flags toggle without redeploy; Details shows new fields |
| 2 | Tool catalog + discovery cache + `tool_selector` + subset context; per-skill allow-lists reviewed; eval set of ~100 Hinglish utterances → expected tools | `context_engine/tool_catalog.py`, `tool_selector.py`, `toolchain/registry.py` | tool-selection accuracy ≥ 90 % on eval set; tokens/turn ↓ ≥ 25 %; no regression in tool-call success |
| 3 | `turn_embedder` (one embedding per turn, shared, 400 ms budget, fail-open) | `context_engine/turn_embedder.py`, `rag/vector_service.py` | p95 added latency ≤ 150 ms; outage ⇒ graceful fallback |
| 4 | Conversation memory: table + C# endpoints (`/api/ai/memory/search`, `/upsert`, admin list/delete, purge job) + writer (extractor LLM call, dedupe) + reader | `api_puruva/Endpoints/Memory/*`, `context_engine/memory_store.py` | recall@3 ≥ 80 % on 50 scripted "remember X → ask later" cases; isolation test green; delete cascade works |
| 5 | Semantic answer cache: table + endpoints + Redis exact layer + eligibility rules + shadow mode | `api_puruva/Endpoints/Cache/*`, `context_engine/answer_cache.py` | shadow-mode precision ≥ 98 % on 200 reviewed hits; zero cached answers containing names/PII |
| 6 | `context_builder` unifying voice + text prompts under the token budget | `context_engine/context_builder.py`, `agent.py`, `companion_workflow.py` | same inputs ⇒ same context in both paths; budget never exceeded |
| 7 | Admin UI "Cache & Memory": hit rate, entries, flush/block, per-child memories (view/delete), tool-selection stats | `admin_puruva` + endpoints | admin can purge a child's memory and flush cache; actions audited |
| 8 | Rollout: shadow → 10 % kids → 100 %; dashboards for hit rate, tokens/turn, p50/p95 latency, Groq 429/413 count | compose/env, admin | targets below met 7 days in a row |

**Targets (set baseline first in Step 1):** LLM tokens/turn ↓ 30–40 %; Groq 413/429 errors ↓ to ~0; cache hit rate 15–30 % on curriculum Q&A (not on games); p50 latency for cache hits < 300 ms vs LLM path; tool-selection accuracy ≥ 90 %; memory recall@3 ≥ 80 %; **0** cross-user leaks (CI test).

## 17. Risks & decisions to make
- **Wrong/unsafe cached answer repeated to many kids** → conservative threshold, RAG-grounded only, shadow mode, admin block, `content_version`, TTL.
- **Privacy** (children's memories) → consent gate, TTL, cascade deletes, audit trail, no PII in memory text, admin visibility.
- **Embedding provider outage/cost** → one embedding per turn, fail-open, Redis cache of recent query embeddings (5 min).
- **Latency on voice** → all lookups in parallel with hard timeouts; never block TTS on memory/cache writes.
- **Hinglish similarity quality** → requires a real multilingual embedding model (the DB-configured Gemini key, or local `multilingual-e5`); evaluate before trusting thresholds.
- **Decision for you:** keep the Python agent talking to the API for pgvector (recommended, consistent with RAG) vs. giving it a direct DB connection (lower latency, but spreads DB access/secrets). Also decide the memory retention period (default 90 days) and whether parent consent is required before storing memories.
