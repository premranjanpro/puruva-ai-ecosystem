# Puruva Kids — Full Architecture & End-to-End Connectivity Audit Report

**Audit Date:** 2026-12-21  
**Status:** Phases 1, 2, 3, and 4 fixes implemented & verified (`dotnet test`, `pytest`, `flutter build web`, Docker rebuilds).  
**Scope:** `flutter_puruva_kids`, `admin_puruva`, `api_puruva`, `ai-agent` (`agent.py`, `text_chat_server.py`, `orchestrator/`, `workflows/`, `rag/`, `context_engine/`, `toolchain/`, `mcp_server/`), `puruva_postgres`, and `puruva_redis`.

---

## 1. Executive Summary & Live Runtime Snapshot

The project has strong building blocks (`ai_call_message` unified timeline, SignalR `CallHub`, LiveKit data channel, typed study tables, `StudyGraph`, `companion_workflow`, 24 MCP tools, 93 Voice tools), **but several critical components are disconnected, silently falling back, or bypassing each other**.

### Live Container & DB/Redis Evidence (Observed 2026-12-21)

| Check | Live Result | What It Means |
|---|---|---|
| `kids_study_item` | **2,040 active rows** across 19 types (`reading_word`: 587, `daily_quote`: 365, `quiz`: 314, `counting`: 120, `rhyme`: 100, `drawing_sketch`: 100, `place`: 76, `curiosity`: 61, `story`: 57, `puzzle`: 56, `varnamala`: 52, `media`: 46, `alphabet`: 26, `habit`: 24, `calendar`: 21, `maths_table`: 20, `instrument`: 5, `clock_lesson`: 5, `video`: 5) | Rich content inventory exists in Postgres |
| `kids_knowledge_vectors` | **0 rows** in Postgres | Vectors are NOT persisted in Postgres; `puruva_ai_brain` re-embeds **1,682 chunks into memory** on startup (358 items are not indexed) |
| `ai_persona_rag_doc` | **3 rows** | Persona docs present |
| `ai_answer_cache` | **0 rows** | L2 semantic pgvector cache is completely empty |
| `kids_user_study_cache` | **0 rows** | Unused/empty |
| `puruva_redis` (`DBSIZE`) | **0 keys** | No auth sessions, no last-seen keys, no answer cache entries, no rate-limit keys live in Redis |
| `ai_voice_settings` table | Only has `turn_detector_enabled`, `tts_speed`, `min_endpointing_delay`, `vad_threshold`, `min_interruption_duration`, `allow_interruptions`, `updated_at`, `response_length`, `min_speech_duration` | **`llm_cache_enabled` and `rag_min_score` columns do NOT exist in DB** |
| Live `ai-brain` env | `HELLO_API_URL=http://api:8080`, `REDIS_URL=redis://redis:6379/0`, `EMBEDDING_MODEL=intfloat/multilingual-e5-base`, `AI_TEXT_CHAT_PORT=8090`, `CTX_ANSWER_CACHE=on`, `GROQ_MODEL=qwen/qwen3.8-27b` | `ai-brain` listens on port **8090** (not 8765); `CTX_ANSWER_CACHE=on` is set in Docker env |
| Live Out-of-RAG test (`"Why is the sky blue?"`) | **HTTP 200** — warm Hinglish answer + `dynamic_choice` `interactiveSheet` + `quickChips` | **Works**, but had duplicate phrasing (`"agar aap chahein, toh main aapko agar aap chahein, toh hum..."`) and truncated reply text as sheet subtitle |

---

## 2. End-to-End Architecture Truth Table (Voice vs Text)

| Component | Voice LiveKit (`agent.py`) | Voice Side-Channel (`POST /api/intent`) | Text — `StudyGraph` (`text_chat_server.py:177`) | Text — `companion_workflow` (`text_chat_server.py:210`) |
|---|---|---|---|---|
| **LangGraph `StudyGraph`** | **NO** (bypassed in `_before_llm_cb`) | **YES** (`agent.py:609-670`) | **YES** (`text_chat_server.py:178-208`) | **NO** (uses linear `companion_workflow.py`) |
| **Pre-LLM Safety (`check_kids_input`)** | **YES** (`agent.py:1238-1254`) | **NO** (`StudyGraph` only checks 5 words) | **YES** (`text_chat_server.py:157`) | **YES** (`text_chat_server.py:157`) + `safety_guard` node |
| **Hallucination / Grounding (`verify_grounding`)** | **LATE / NO CONTEXT** (`speech_events.py:554-558` runs *after* TTS already spoke, with no `rag_context`) | **YES** (`study_graph.py:491-514`) | **YES** (`study_graph.py:491-514`) | **BROKEN** (`text_chat_server.py:224` passes `rag_context=""` because `run_companion_workflow` omits it) |
| **Language Enforcement (`enforce_language_reply`)** | **NO** | **YES** (inside `StudyGraph`) | **YES** (`study_graph.py:496`) | **YES** (`text_chat_server.py:227-230`) |
| **Answer Cache (`lookup` / `store`)** | **NO** | **PARTIAL** (lookup only, `query_embedding=None`, **never stores**) | **PARTIAL** (lookup only, `query_embedding=None`, **never stores**) | **YES** (lookup + store; code default flag is `"shadow"`, overridden to `"on"` in Docker env) |
| **Rate Limiter (`RedisRateLimiter`)** | **NO** | **PARTIAL** (`_teacher_persona_llm_node` only) | **PARTIAL** (`_teacher_persona_llm_node` only) | **NO** |
| **Admin `llmCacheEnabled` Sync** | **NO** | **YES** (15s TTL, reads defaults because DB lacks column) | **YES** (15s TTL, reads defaults because DB lacks column) | **YES** (15s TTL, reads defaults because DB lacks column) |
| **Admin `ragMinScore` Sync** | **NO** (hardcoded `0.15` at `agent.py:1272`) | **YES** (reads default `0.25` because DB lacks column) | **YES** (reads default `0.25` because DB lacks column) | **YES** (reads default `0.15` because DB lacks column) |
| **Post-Session Evaluation (`SessionEvaluator`)** | **YES** (`agent.py:352-360` in `save_user_memory`) | N/A | **NO** | **NO** |

---

## 3. Out-of-RAG / General Knowledge LLM Behavior

User requirement: *"if kids ask some things not found from study materials and rag than also my llm need to serve that also"*.

| Path | What Actually Happens Today | Real Issue Found |
|---|---|---|
| **Voice LiveKit (`agent.py:1272-1290`)** | 0 RAG hits → skips `VECTOR KNOWLEDGE` block → Groq LLM answers warmly via `PersonaCompiler` prompt. | Works well, but no `enforce_language_reply` and no pre-TTS grounding check. |
| **Text `companion_workflow` (`text_chat_server.py:210`)** | Verified live on `"Why is the sky blue?"`: LLM answered warmly in Hinglish and attached `dynamic_choice` sheet + `quickChips`. | **Degradation risk (`grounding_guard.py:158-211`)**: on `hinglish` profiles, if the LLM replies in clean English without `_HINGLISH_MARKERS`, `enforce_language_reply()` calls a **second LLM** (`llama-3.1-8b-instant`, 5s timeout). If that fails/times out, it **overwrites the entire good answer** with `"Waah! Chalo masti se seekhte hain — kahani sunein ya quiz khelein?"`. |
| **Text `StudyGraph` (`text_chat_server.py:177`)** | If **no** study session is active → `general_qa` answers via `llama-3.1-8b-instant`. | **CRITICAL 1-HOUR TRAP (`study_adapters.py:32`, `ttl_seconds=3600`)**: If the child previously mentioned `"alphabet"`, `"varnamala"`, `"maths"`, or `"table"`, `has_active_study` stays `True` for 1 hour. Any general-knowledge question without an explicit exit word (`"stop"`, `"exit"`, `"band karo"`) gets swallowed by `_study_step_node` and graded as a **wrong answer**! |
| **API fallback (`KidsChatAndMysteryEndpoints.cs:964-970`)** | If `ai-brain` fails, times out, or returns non-2xx, API returns **HTTP 200 OK** with static `"Wah! \"{msg}\" ke baare mein aur seekhte hain!"`. | Masks real outages as if the AI answered. |
| **Flutter local hijack (`kids_chat_room_screen.dart:836-858`)** | Substring match (`help`, `support`, `report`, `detail`, `profile`, `mystery`, etc.) intercepts questions like *"help me with math"* locally. | Never even reaches `ai-brain` / LLM; returns hardcoded `+91-9999999999` / `support@puruva.ai`. |

---

## 4. Deep Component-by-Component Findings

### A. Redis & Caching (CRITICAL DISCONNECT)
1. **Redis is completely dead in `api_puruva`:**
   - `StackExchange.Redis` and `Microsoft.AspNetCore.SignalR.StackExchangeRedis` are installed in `api_puruva/PruvaVoice.Api.csproj:8,15`, **but `IConnectionMultiplexer` is never registered in DI** and `Program.cs:20` calls `AddSignalR()` with no Redis backplane.
   - Consequence: `Program.cs:71` (`OnTokenValidated`) and `AuthEndpoints.cs:224,242,310,390` session revocation (`puruva:sid:{sid}`), logout invalidation, and `puruva:lastseen:{sid}` updates are **100% no-ops**.
   - `SystemHealthEndpoints.cs:168` only does a raw TCP check to `redis:6379`, falsely reporting Redis as connected.
2. **TTS & integration caches** (`KidsChatAndMysteryEndpoints.cs:352`, `AdminSettingsEndpoints.cs:64`, `text_chat_server.py:338`) are **process-local memory only** (`IMemoryCache` / `OrderedDict`).
3. **`StudyGraph` never populates cache:** `study_adapters.py:150` passes `query_embedding=None` (skipping pgvector L2) and never calls `store_cache_async()`.
4. **Default flag hazard:** `context_engine/flags.py:31,40` defaults `CTX_ANSWER_CACHE` to `"shadow"` (only works in Docker because `CTX_ANSWER_CACHE=on` is set in env).

### B. Admin Live Settings Sync (BROKEN END-TO-END)
1. **DB missing columns:** `ai_voice_settings` does not have `llm_cache_enabled` or `rag_min_score`.
2. **SQL ignores them:** `VoiceSettingsEndpoints.cs:30-40` (`GET`) and `72-97` (`PUT`) never SELECT or UPDATE `llm_cache_enabled` or `rag_min_score`.
3. **Admin UI `401` silently swallowed:** `admin_puruva/src/components/VoiceTurnSettingsPanel.jsx:44-48` calls `PUT /api/admin/voice-settings` (`AdminOnly`) **without an `Authorization: Bearer` header** and displays no error banner on failure.
4. **Voice ignores them anyway:** `agent.py:1347` uses `core/observability.py:fetch_voice_settings` once at call start (no `llmCacheEnabled` or `ragMinScore`) and hardcodes `min_score=0.15` at `agent.py:1272`.
5. **Rate limit config** (`LLM_RATE_LIMIT_PER_MIN`, default `20`) is env-only and not editable in Admin UI.

### C. LangGraph & Orchestrator
1. **Hardcoded stubs bypass the LLM in `StudyGraph`:** `game_master` (`study_graph.py:349-372`), `story_narrator` (`:374-381`), `drawing_coach` (`:383-390`), and `mystery_box` (`:392-399`) return static `response_text` strings. Because `_teacher_persona_llm_node` (`:469`) returns early when `response_text` is already set, the LLM is **completely skipped** on every story, game, drawing, and mystery-box turn.
2. **Half-wired `_mcp_tool_executor_node`:** `study_adapters.py:158-171` only maps **4 tools** (`show_study_card`, `show_story_card`, `open_drawing_canvas`, `open_game`). `award_stars` and `open_mystery_box` are **silently dropped**. Worse, `live_tool_fn` returns `None` and **discards the actual tool payload**.
3. **Dead graph edge:** `rate_limit_nudge` is registered as a node (`study_graph.py:104,134`) with no conditional edge routing to it.
4. **`companion_workflow.py` (`lines 686-698`)** is a linear 4-node graph (`safety_guard -> route_mode -> enrich_rag_mcp -> generate_reply -> END`) with no conditional short-circuit edges.
5. **Two disconnected safety checks:** `StudyGraph._safety_and_modality_node` (`study_graph.py:171-174`) only checks 5 words instead of calling `safety/kids_guard.py:check_kids_input()`.

### D. Study Materials & MCP Tools Disconnect
1. **MCP Server (`mcp_server/puruva_mcp.py`):** **24 `@mcp.tool()` definitions exist, but 14 are NEVER called anywhere** (only 10 are actually invoked via `tool_client.call_tool(...)`).
2. **Voice vs Text tool surface split:** Voice LiveKit uses 93 `@llm.ai_callable` `FunctionContext` methods (pruned dynamically to `max_tools=9` by `tool_selector.py`); Text uses 10 MCP tools via `InProcessMcpToolClient`.
3. **Flutter ignores `mcpAction` & `language`:** `kids_chat_room_screen.dart:877-941` never reads `mcpAction` or updates `_activeLanguage` from `/api/kids/chat/ai-reply`. Legacy `ai_chat_screen.dart:116` expects snake_case `mcp_action`, whereas the API returns camelCase `mcpAction`.

### E. Broken Study Card Renderers in Flutter (`kids_chat_room_screen.dart:1784-2175`)
1. **`puzzle_sequence` has NO renderer** — falls through to the default `🎙️ Bolo "$kw"` mic-unlock flashcard!
2. **`puzzle_jigsaw`** silently falls through if `imageUrl` is empty (`line 1894`).
3. **`yes_no_card` (`habit`, `place`) is broken** — hydrator returns `yesLabel`, `noLabel`, `correctIsYes` (no `answer`); Flutter ignores them, hardcodes `YES`/`NO`, and compares against `answer = ""`.
4. **`riddle_reveal` (`curiosity`, non-jigsaw `puzzle`) is silent on reveal** — hydrator returns `answerText`, Flutter speaks `explanation` (which is missing).
5. **`image_quiz_4opt` (`quiz`, `alphabet`, `varnamala`, `counting`, `maths_table`)** — ignores `opt['imageUrl']`, and **highlights WRONG answers GREEN** (`line 2116` checks `answered && isChosen` instead of correctness!).
6. **`calendar`, `clock_lesson`, `reading_word`** collapse to generic `study_flashcard` in chat bubbles.
7. **`drawing_card`** toggles between tap-to-fill and freehand canvas using `idx % 2 == 0` (message list parity!).

### F. LiveKit Data Channel & Voice↔Text Sync
1. **Event handling mismatch** between `kids_interactive_dashboard_screen.dart:519-641` and `ai_calling_screen.dart:221-360`:
   - `study_card` and `mcp_action` are missing in **both** screens.
   - `ai_calling_screen.dart` misses `user_transcription`, `ai_pause_state`, `open_friend_call`, `quiz_result`, `godot_event_port`.
   - `kids_interactive_dashboard_screen.dart` misses `open_mystery_box`, `godot_command`, `enter_world`, `puruva_action`, `highlight_object`, `call_ended`.
2. **Silent drop in `POST /api/ai/memory/append-turn`** (`AiMemoryAndReportsEndpoints.cs:121-195`): No auth, only parses `Guid.TryParse`, and returns `200 { success: true }` even when `userGuid == Guid.Empty` (nothing saved or broadcast).

### G. RAG, Embeddings, Evaluation & Hallucination
1. **`kids_knowledge_vectors` is empty (`0` rows)** — `1,682` chunks live only in `ai-brain` RAM, re-embedded on every restart (`~358` study items unindexed).
2. **`USE_DENSE_EMBEDDINGS` defaults to `"false"`** (`rag/embeddings.py:34`) — if unset in env, silently falls back to CRC32 hash vectors instead of `intfloat/multilingual-e5-base` 768-d neural embeddings.
3. **Blank reranker titles:** `rag/knowledge_indexer.py:100` omits `title` from metadata; `rag/reranker.py:57` reads `meta.get("title")` → always `""`.
4. **`rag/evaluator.py` never runs automatically** (only manual `POST /rag/evaluate` and 2 tests); line 59 reports `len(GOLDEN_EVAL_SET)` instead of `len(cases)`.
5. **`verify_grounding()` blind spots:**
   - Voice calls it *after* TTS already spoke, with no `rag_context`.
   - Text `companion_workflow` path passes `rag_context=""` because `run_companion_workflow()` omits it.
   - Token-overlap check only (`score >= 0.05` in non-strict mode) — no semantic entailment check.
6. **`SessionEvaluator`** runs at end of Voice calls only; never runs for Text Chat.

### H. Rate Limiting, Timeouts & Error Handling
1. **Rate limiter (`RedisRateLimiter`)** only guards `StudyGraph._teacher_persona_llm_node`. Neither LiveKit Voice nor `companion_workflow` Text Chat nor `/tts`, `/rag/search`, `/embed` are rate-limited.
2. **Timeout mismatch:** Flutter times out at **20s** (`kids_chat_room_screen.dart:876`), while `api_puruva` waits **45s** for `ai-brain` (`KidsChatAndMysteryEndpoints.cs:804`) — causing phantom late SignalR messages after Flutter already showed fallback text.
3. **Inconsistent `ai-brain` URL env vars:** `/tts` defaults to `http://ai-brain:8090`, `/ai-reply` defaults to `http://localhost:8090`.
4. **Silent `catch {}` blocks everywhere:** `KidsChatAndMysteryEndpoints.cs:956`, `kids_chat_room_screen.dart:943`, `kids_interactive_dashboard_screen.dart:641`, `core/observability.py:116`, `VoiceTurnSettingsPanel.jsx:50-56`.

---

## 5. Prioritized Fix Roadmap

### P0 — Fix Immediately (Broken Guarantees / Security / Data Loss)
1. **Register Redis in `api_puruva/Program.cs`** (`IConnectionMultiplexer` singleton + SignalR `.AddStackExchangeRedis(...)`) to restore JWT session revocation, logout invalidation, `lastseen`, and multi-instance SignalR.
2. **Fix Admin `voice-settings` end-to-end:** Add `llm_cache_enabled` and `rag_min_score` columns to `ai_voice_settings`, include them in `GET`/`PUT` SQL in `VoiceSettingsEndpoints.cs`, and add `Authorization: Bearer` header + error banner in `VoiceTurnSettingsPanel.jsx`.
3. **Fix `verify_grounding()` blindness:** Return `rag_context` from `run_companion_workflow()` (`companion_workflow.py:721-732`) and pass retrieved RAG context in Voice (`agent.py` → `speech_events.py`).
4. **Fix `StudyGraph` stubs, tool bridge & 1-hour trap:**
   - Return real MCP payloads from `live_tool_fn`, map `award_stars` and `open_mystery_box`, and feed fetched data to the LLM instead of returning hardcoded static text.
   - Allow out-of-RAG general-knowledge questions to break out of an active `StudyGraph` session instead of being graded as wrong answers.
5. **Apply `RedisRateLimiter` at `/chat` entrypoint + Voice + `companion_workflow`** (not only `StudyGraph._teacher_persona_llm_node`).
6. **Stop silent `200 OK` masking & align timeouts:** Log all `ai-brain` failures in `KidsChatAndMysteryEndpoints.cs`, align timeouts (API 25s, Flutter 30s), unify env var fallback (`http://ai-brain:8090`), and fix `POST /api/ai/memory/append-turn` to resolve non-GUID users + require service auth.

### P1 — High Impact (UX, Correctness & AI Quality)
7. **Fix Flutter study card renderers (`kids_chat_room_screen.dart`):**
   - Add `puzzle_sequence` widget.
   - Fix `yes_no_card` to use `yesLabel`/`noLabel`/`correctIsYes`.
   - Fix `image_quiz_4opt` to highlight only **correct** answers green (not wrong chosen answers!) and render `opt['imageUrl']`.
   - Speak `answerText` on `riddle_reveal`.
   - Replace `idx % 2 == 0` drawing mode toggle with an explicit field/toggle.
8. **Unify LiveKit data channel handler** across `kids_interactive_dashboard_screen.dart` and `ai_calling_screen.dart` (add `study_card`, `mcp_action`, `open_mystery_box`, `call_ended`, Godot commands, and log parse errors).
9. **Wire `mcpAction` & `language` in `kids_chat_room_screen.dart`** (and standardize camelCase vs snake_case).
10. **Protect good general-knowledge replies in `enforce_language_reply()`:** On rewrite timeout/failure, return the original sanitized reply instead of overwriting it with `"kahani sunein ya quiz khelein?"`.
11. **Persist RAG vectors to `kids_knowledge_vectors`** (avoid slow RAM-only re-embedding on restart), confirm `USE_DENSE_EMBEDDINGS=true`, include `title` in indexer metadata, and index the remaining 358 study items.
12. **Unify Voice `fetch_voice_settings` & `ragMinScore`** (`agent.py:1272,1347`), wire `check_kids_input()` inside `StudyGraph._safety_and_modality_node`, and store `StudyGraph` cache entries with embeddings.

### P2 — Cleanup & Observability
13. Prune or wire the **14 unused MCP tools** in `mcp_server/puruva_mcp.py`.
14. Replace dead `rate_limit_nudge` edge in `StudyGraph._build_graph()` with a real conditional edge.
15. Add dedicated in-chat bubble widgets for `calendar`, `clock_lesson`, and `reading_word`.
16. Replace substring shortcut hijack (`help`, `report`, `detail`) in `kids_chat_room_screen.dart` with exact command/chip matching.
17. Run `SessionEvaluator` on Text Chat sessions, fix `rag/evaluator.py:59` (`len(cases)`), expose `llmRateLimitPerMin` in Admin UI, and pass `turn_id` correlation IDs across Flutter → API → `ai-brain` → SignalR.
