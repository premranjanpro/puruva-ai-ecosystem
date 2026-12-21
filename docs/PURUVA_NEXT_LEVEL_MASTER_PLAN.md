# Puruva AI — Next-Level Product & Engineering Master Plan

> **Objective:** Elevate Puruva AI from fragmented voice/chat flows into a single, deeply connected, kid-delighting **Bilingual AI Teacher + Game Master + Dynamic Interactive UI Platform** where **Voice and Chat stay 100% in sync**, **every study material renders in its richest interactive format**, and **LangGraph + MCP + 768-d RAG + Grounding/Hallucination Guard + Caching + Evaluation** work as one unified brain.

---

## 1. Full Codebase Audit — Verified Root Causes & Gaps

### A. User-Reported UI & UX Issues (From Live Screenshots)
| # | Issue Observed | Verified Root Cause (Exact File & Line) | Fix |
|---|---|---|---|
| 1 | **Duplicate AI message in Kids Chat** (*"Wah, great choice!..."* shown twice) | `KidsChatAndMysteryEndpoints.cs:990-1002` broadcasts `KidsTimelineMessage` over SignalR **before** HTTP response returns; `kids_chat_room_screen.dart:788-802` unconditionally calls `_speakAndAppend(reply, persist: false)` without checking if `_loadedIds.contains(aiMessageId)`. Same bug for `studyCard`. Also `KidsSessionsEndpoints.cs:649` re-broadcasts voice turns on telemetry patch. | Deduplicate/upsert strictly by canonical message `id` (`aiMessageId` / `studyCardMessageId`) before appending in `_handleUserText()`, `_onLiveTimelineEvent()`, and `_loadNextItem()`. Add `type` alias in `KidsTimelineRealtime.cs`. |
| 2 | **AI replies in English even when Profile is `Hinglish`** | 3 stacked bugs: (a) `kids_chat_room_screen.dart:775-784` never imports `KidsProfileService` and never sends `language`; (b) `KidsChatAndMysteryEndpoints.cs:805` never falls back to DB `app_user.language`; (c) `companion_workflow.py:187` overwrites explicit user `language` with `_detect_child_language()`, so typing `"yes"` or `"lion"` flips the turn to English! Also `call_events.py:93` (`tools_ctx.language`) conflicts with `toolchain/registry.py:153` (`tools_ctx.current_language`). | Pass explicit `language` from `KidsProfileService` (loaded before connect) + DB fallback in `api_puruva`; normalize `hindi->hi`, `english->en`, `hinglish->hinglish`; **never let short words like `"yes"` override explicit child profile language**; unify `tools_ctx.current_language` + TTS/STT voice switching. |
| 3 | **Boring text-only choices** (*"Kahani sunein ya game khelein?"* with no clickable UI) | `DynamicInteractiveBottomSheet` (`lib/widgets/dynamic_interactive_bottom_sheet.dart`) already has 35+ components, **but** `KidsChatRoomScreen` does not mount it (`bottom_sheet` & `quiz_question` render as static non-clickable cards at `lines 1344-1411`, and quick chips are 5 hardcoded buttons). | Introduce universal **`dynamic_choice` interactive sheet + clickable action chips** emitted by LangGraph/MCP on BOTH Voice (LiveKit DataChannel) and Chat (`mcp_action` / `interactive_sheet`), allowing tap OR voice OR typing to answer the exact same turn. |
| 4 | **Live speech caption wraps to 2 lines** | `dashboard_panels_and_controls.dart:326-340` (`_buildCompactRelativeTranscript`) sets `maxLines: 2`. | Enforce `maxLines: 1`, `overflow: TextOverflow.ellipsis` with smooth sliding/marquee or latest-phrase window, showing AI speech when AI speaks and user speech when kid speaks. |
| 5 | **Footer karaoke overlay overlapped dashboard cards** | Already removed from `kids_interactive_dashboard_screen.dart`. | Keep clean single-line caption exclusively inside `_buildCompactRelativeTranscript` under the buddy avatar. |

### B. Deep Backend / AI-Agent Architectural Gaps Found
1. **4 Disjoint Intent Routers & Trap Bug:**
   - `text_chat_server.py:144-166` traps users inside `StudyGraph` for 1 hour (Redis TTL 3600s) with no exit/switch to MCP/Godot/companion tools.
   - `StudyGraph` in `agent.py:581` is unreachable dead code behind `SkillRouter` (`skills/registry.py:204`).
   - `events/speech_events.py:187-358` has 35 hardcoded `if/elif` branches separate from `workflows/companion_workflow.py` and `orchestrator/study_graph.py`.
2. **Broken 768-d Embedding & L2 Cache (`text_chat_server.py:213`):**
   - `/embed` still hardcodes `intfloat/multilingual-e5-small` (384-d), while `rag/vector_service.py:34` expects `768-d` — causing `ai_answer_cache` L2 pgvector search, `ai_conversation_memory`, and `search_kids_knowledge_vector` to silently return `None`.
3. **Broken `StudyGraph` RAG Adapter (`orchestrator/study_adapters.py:102-109`):**
   - Calls non-existent async `from rag.retriever import retrieve_with_rerank` (real method is synchronous `RagRetriever.get_instance().retrieve_with_rerank(...)`).
4. **Env Var Typo Breaking `kids_user_study_cache` & Observability:**
   - `events/call_events.py:132`, `educational_story_tools.py:162`, and `core/observability.py:24` read `PRUVA_API_URL` instead of `HELLO_API_URL`.
5. **Broken RAG Evaluator (`rag/evaluator.py:25-33`):**
   - Reads `item.get('title')` and `item.get('text')` from `rr['reranked']` which actually contains `text_preview` — always scoring `hit_at_3 = 0.0, mrr = 0.0`.
6. **Missing Hallucination/Grounding Verifier & Voice Safety Guard:**
   - `safety/kids_guard.py` runs only on text chat, **not** on LiveKit voice turns.
   - No post-LLM grounding/hallucination check exists against RAG context.
   - `learning/answer_evaluator.py` (whole-word/synonym matcher) is unused in production; production uses loose substring matching.

---

## 2. Product Design: Universal AI Dynamic Bottom Sheet (`interactive_sheet` v2)

Whenever Puruva AI presents a **choice**, **question**, **game**, **story**, **drawing**, or **study card**, the backend emits a single canonical **`interactive_sheet`** JSON payload over **BOTH**:
- **Voice Channel:** LiveKit DataChannel (`type: "interactive_sheet"`, `action: "open" | "update" | "close"`)
- **Text Chat Channel:** `POST /api/kids/chat/ai-reply` (`interactiveSheet`) + `ai_call_message` (`msg_type: "interactive_sheet"`, `payload_json`) + SignalR `KidsTimelineMessage`

### Canonical `interactive_sheet` Contract
```json
{
  "type": "interactive_sheet",
  "action": "open",
  "turn_id": "turn_8f3a2c",
  "sheet_id": "sheet_choice_01",
  "component": "dynamic_choice",
  "title": "Aaj kya masti karein, Aarav?",
  "subtitle": "Tap karo ya bol kar batao!",
  "language": "hinglish",
  "input_mode": "any",
  "micro_persona": "friendly_teacher",
  "options": [
    { "id": "opt_story", "label": "Kahani Sunein", "emoji": "📖", "intent": "story", "color": "#7c3aed" },
    { "id": "opt_game", "label": "Game Khelein", "emoji": "🎮", "intent": "game", "color": "#059669" },
    { "id": "opt_quiz", "label": "Fun Quiz", "emoji": "🧠", "intent": "quiz", "color": "#2563eb" }
  ],
  "media": { "image_url": null, "video_url": null, "audio_url": null },
  "meta": { "topic": "general", "step_index": 0, "group_size": 5, "reward_stars": 2 }
}
```

### Dual-Input Seamless Sync (Tap OR Speak OR Type)
1. **Kid Taps `"📖 Kahani Sunein"`** on the bottom sheet → Flutter sends `{ turn_id, sheet_id, input_modality: "click", selected_option_id: "opt_story", text: "Kahani Sunein" }` over LiveKit DataChannel (Voice) or `/api/kids/chat/ai-reply` (Chat).
2. **Kid Speaks `"Kahani sunao"`** instead of tapping → STT transcribes it → LangGraph resolves it against active `sheet.options` (`opt_story`) using `learning/answer_evaluator.py`, highlights `"📖 Kahani Sunein"` on screen (`action: "update"`), and seamlessly transitions the sheet to `component: "story_scene"`!
3. **Input Modality Enforcement (`input_mode`):**
   - `"any"` (default): Tap, Speak, or Type all accepted.
   - `"speak_only"`: Pronunciation / Phonics / Swar-Vyanjan speaking practice — sheet shows a glowing Mic badge; tapping gently nudges *"Is baar bol kar dikhao champ!"*.
   - `"click_only"`: Jigsaw / Swap / Drawing / Mystery Box scratch — requires touch interaction.
   - `"type_only"`: Spelling practice for ages 8–12 in chat.
   - LangGraph dynamically chooses `input_mode` based on `age_group` (ages 3–6 never get `type_only`) and `activity_type`!

---

## 3. Complete Matrix of All 17 Study Domains + Standalone Modes

Every single domain from PostgreSQL (`kids_study_item` + 17 detail tables + standalone tables) mapped end-to-end:

| # | Domain (`item_type`) | DB Detail Table | Flutter Component (`DynamicInteractiveBottomSheet` + Chat) | Default `input_mode` | Evaluation & Continuation Rule |
|---|---|---|---|---|---|
| 1 | `quiz` | `kids_quiz_detail` | `visual_image_quiz` (4-opt / 2-opt cards with images) | `any` (tap/speak) | `AnswerEvaluator` checks `correct_index` & `accepted_answers_json`; wrong → hint (1–3 adaptive retries); right → `+stars` + next item. |
| 2 | `puzzle` | `kids_puzzle_detail` | `jigsaw_puzzle` / `slide_order_puzzle` / `clock_puzzle` | `click_only` (voice hints) | Step-completion event (`puzzle_solved`); AI cheers on smart moves (`shi_chal`), encourages on struggle. |
| 3 | `story` | `kids_story_detail` + `kids_story_scene` | `story_scene` (10-scene karaoke + Seekh/Moral card) | `any` (`Next` / `"aage"` / auto-narrate) | Scene-by-scene narration (`scene_order`); ends with Moral Q&A + `dynamic_choice` (*"Aur kahani ya quiz?"*). |
| 4 | `drawing_sketch` | `kids_drawing_detail` + `kids_drawing_region` | `painting_canvas` / `drawing_studio` (SVG tap-fill + freehand) | `click_only` (voice coaching) | Region-by-region color guidance (`ai_prompt`); submit saves snapshot + `+stars` + warm teacher praise. |
| 5 | `alphabet` | `kids_alphabet_detail` | `english_phonics` / `letter_tracing` + 4-opt quiz | `speak_only` (phonics) / `any` | Adaptive group (`2–10` letters, e.g. A–E), phonics pronunciation check + trace option, then `dynamic_choice`. |
| 6 | `varnamala` | `kids_varnamala_detail` (`Swar`/`Vyanjan`) | `hindi_varnamala` / `letter_tracing` + 4-opt quiz | `speak_only` / `any` | Adaptive group (`क–ङ`, `च–ञ`, `अ–उ`), Hindi pronunciation tip + word association, then `dynamic_choice`. |
| 7 | `counting` | `kids_counting_detail` | `learning_card_interactive` + visual emoji counter | `any` | Visual object counting (`emoji_visual`), adaptive difficulty (`1–10` → `11–50`). |
| 8 | `maths_table` | `kids_maths_table_detail` | `maths_table` (chant mode + random multiplier quiz) | `any` | Chant 5 steps together → quick quiz → adaptive group size (`2–10`). |
| 9 | `calendar` | `kids_calendar_detail` (`weekday`/`month`) | `weekdays_card` / `months_card` | `any` | Order/sequence recall (*"Monday ke baad kya aata hai?"*). |
| 10 | `clock_lesson` | `kids_clock_detail` | `clock_learning` / `clock_puzzle` | `any` / `click_only` | Interactive clock hands + `speech_script` explanation. |
| 11 | `habit` | `kids_habit_detail` | `good_bad_habit` (Good vs Bad interactive choice) | `any` (tap Good/Bad or say Yes/No) | `yes_no` / good-bad evaluation + `moral_tip` reinforcement. |
| 12 | `curiosity` | `kids_curiosity_detail` (`riddle`/`roleplay`/`curiosity`) | `riddle_reveal` / `info_document` / `dynamic_choice` | `any` | Hint-before-reveal for riddles; playful Q&A for curiosity & roleplay (`school_chat`/`park_chat`). |
| 13 | `rhyme` | `kids_rhyme_detail` | `media_card` / `quote_or_rhyme` (karaoke lyrics + audio) | `any` | Sing-along lines (`lyrics_lines_json`) + clap/repeat prompt. |
| 14 | `place` | `kids_place_detail` | `places_gallery` / `places_tour` | `any` | Virtual photo tour + fun fact + quick 2-opt check. |
| 15 | `reading_word` | `kids_reading_detail` | `hindi_reading` / `english_phonics` (syllable breakdown) | `speak_only` / `any` | Syllable-by-syllable reading with `pronunciation_scorer.py`. |
| 16 | `daily_quote` | `kids_quote_detail` | `quote_or_rhyme` | `any` | Morning/daily takeaway + warm reflection question. |
| 17 | `media` | `kids_media_detail` (`video`/`instrument`/`flashcard`) | `video_player` / `musical_instrument` / `flashcard` | `click_only` / `any` | Watch/play completion event → `+stars` + teacher follow-up. |
| 18 | `mystery_box` | `kids_mystery_boxes` | `ScratchMysteryBox` / `MysteryBoxSheet` | `click_only` | Scratch reveal → optional mini-quest (`quest_question`) → `+reward_stars` + badge. |
| 19 | `games` & `3d_world` | `kids_adventure_world` + built-in games | `tic_tac_toe` / `memory_match` / `photo_memory_game` / Godot 3D JNI | `click_only` + voice reactions | Game Master reactions: `shi_chal` (excited praise + stars), `interesting` (playful suspense), `easy_loss` (warm, non-irritating encouragement). |

---

## 4. Unified Next-Gen LangGraph v3 Architecture (`PuruvaUnifiedGraph`)

Instead of 4 fragmented routers (`StudyGraph` + `companion_workflow` + `SkillRouter` + `speech_events.py`), **ONE unified LangGraph `StateGraph`** serves BOTH **Voice (`agent.py`)** and **Text (`text_chat_server.py`)**:

```text
[START: channel="voice"|"text", turn_id, user_id, text, input_modality, selected_option_id]
   │
   ▼
1. safety_profile_modality_node
   ├─ Runs safety/kids_guard.py on BOTH Voice & Text (PII + safety + prompt-injection)
   ├─ Resolves canonical language from Profile/DB (hinglish | hi | en) — NEVER overridden by "yes"
   ├─ Checks active sheet input_mode (speak_only / click_only / type_only / any)
   ├─ (unsafe) ──────────────► safe_redirect_node ──► [END]
   ├─ (wrong_modality) ──────► modality_nudge_node ─► [END]
   └─ (valid)
         │
         ▼
2. rate_limit_and_cache_node
   ├─ RedisRateLimiter (per-user 20/min, configurable) → (exceeded) ► rate_limit_nudge_node (varied interactive break) ► [END]
   ├─ Fetches live Admin VoiceSettings (llmCacheEnabled, ragMinScore — 15s TTL)
   ├─ Checks L1 Redis + L2 768-d ai_answer_cache + kids_user_study_cache (if llmCacheEnabled=true)
   ├─ (cache_hit) ───────────► channel_sync_emit_node ► [END]  (0 LLM tokens, <50ms)
   └─ (cache_miss)
         │
         ▼
3. intent_router_and_rag_node
   ├─ Resolves active sheet option click OR spoken match (via learning/answer_evaluator.py)
   ├─ Detects clean EXIT / SWITCH intent (fixes the 1-hour StudyGraph trap!)
   ├─ Checks DB kids_keyword_route + 768-d intfloat/multilingual-e5-base pgvector + HybridReranker (using live ragMinScore)
   ├─ Loads child memory summary (ai_conversation_memory, 768-d)
   └─ Conditional Edge routes to ONE dedicated node:
         ├── "study_pack"      ► study_teacher_node   (DB-backed KidsContentClient + adaptive group 2..10 + hints 1..3)
         ├── "game"            ► game_master_node     (shi_chal / interesting / easy_loss + Godot 3D / TicTacToe / Memory)
         ├── "story"           ► story_narrator_node  (10-scene karaoke + moral + choice sheet)
         ├── "drawing"         ► drawing_coach_node   (SVG regions + canvas tool + praise)
         ├── "mystery_box"     ► mystery_box_node     (scratch + quest + star reward)
         ├── "dynamic_choice"  ► dynamic_choice_node  (emits clickable 2–4 option bottom sheet!)
         └── "chat_or_qa"      ► teacher_qa_node      (school_chat / park_chat / simple_chat / out-of-syllabus RAG Q&A)
               │
               ▼
4. mcp_tool_executor_node
   ├─ Executes canonical MCP tools (mcp_server/puruva_mcp.py) & builds structured `interactive_sheet` + `award_stars` + `godot_action`
         │
         ▼
5. teacher_llm_and_grounding_node
   ├─ Calls Groq LLM (with fallback pool) ONLY when dynamic teacher phrasing or Q&A is needed
   ├─ Runs **Hallucination & Grounding Verifier**:
   │     • If curriculum/factual Q&A used RAG chunks, verifies answer stays grounded (no invented facts/URLs/unsafe claims)
   │     • Runs `sanitize_kids_output()` + Language Consistency Check (Hinglish/Hindi/English matches profile!)
   │     • If AI asks a multi-option question (e.g. "Game khelein ya kahani sunein?"), automatically attaches `dynamic_choice` sheet options!
         │
         ▼
6. telemetry_eval_and_persist_node
   ├─ Saves updated session state to Redis (`puruva:study:{uid}`)
   ├─ Writes canonical `ai_call_message` with `turn_id` + RAG/LLM/Cache telemetry
   ├─ Stores eligible Q&A in 768-d `ai_answer_cache` (tagged with `content_version` & `language`)
   └─ Emits unified output (`reply_text`, `interactive_sheet`, `mcp_action`, `ui_action`, `telemetry`)
         │
         ▼
       [END]
```

---

## 5. Exact Code Structure & File-by-File Changes

### A. `ai-agent/` (Python)
1. **`orchestrator/unified_graph.py`** *(new unified v3 graph replacing dual `study_graph.py` + `companion_workflow.py` paths; keeps thin backward-compatible wrappers)*:
   - `PuruvaGraphState` (`TypedDict`) including `language`, `turn_id`, `active_sheet`, `input_modality`, `required_input_mode`, `rag_chunks`, `grounding_score`, `interactive_sheet`, `mcp_action`.
   - Dedicated nodes: `safety_profile_modality`, `rate_limit_and_cache`, `intent_router_and_rag`, `study_teacher`, `game_master`, `story_narrator`, `drawing_coach`, `mystery_box`, `dynamic_choice`, `teacher_qa`, `mcp_tool_executor`, `teacher_llm_and_grounding`, `telemetry_eval_and_persist`.
   - Explicit `EXIT_KEYWORDS` (`"band karo"`, `"kuch aur"`, `"stop"`, `"home"`, `"menu"`, `"story"`, `"game"`) so users are **never trapped** in a study topic.
2. **`orchestrator/grounding_guard.py`** *(new)*:
   - Lightweight, zero-extra-latency (<10ms) **Hallucination & Language Verifier**:
     - Checks factual overlap against retrieved 768-d RAG chunks (flags low-overlap answers as `grounded: false` / softens uncertain claims).
     - Verifies output language matches requested `hinglish`/`hi`/`en` (prevents pure-English drift on Hinglish profiles).
     - Detects choice questions (`"ya"` / `"or"` + `"?"`) and auto-attaches `dynamic_choice` sheet options if none were attached.
3. **`orchestrator/study_adapters.py`**:
   - Fix `live_rag_fn()` to call `RagRetriever.get_instance().retrieve_with_rerank(...)` properly (sync via `asyncio.to_thread`) + pgvector `vector_service` fallback.
   - Wire `live_cache_fn` to `context_engine/answer_cache.py` (L1 Redis + L2 768-d pgvector) respecting Admin `llmCacheEnabled` and `content_version`.
   - Wire `live_tool_fn` to `mcp_server/tool_client.py` (`ResilientMcpToolClient`).
   - Replace hardcoded `study_packs.py` lookup with DB-backed `KidsContentClient` (with `study_packs.py` as offline fallback only) and use `learning/answer_evaluator.py` for whole-word/synonym grading.
4. **Bug fixes in existing `ai-agent/` files:**
   - `text_chat_server.py:213`: Change `/embed` model from `intfloat/multilingual-e5-small` to `os.getenv("EMBEDDING_MODEL", "intfloat/multilingual-e5-base")` (**768-d**).
   - `text_chat_server.py:325`: Use `RagRetriever.get_instance()` in `/rag/evaluate`.
   - `rag/evaluator.py:25-33`: Fix key lookup (`text_preview` / `text` / `title` from `results` & `reranked`) so `hit_at_3` and `mrr` calculate real scores.
   - `rag/vector_store.py:113` & `rag/reranker.py:67`: Lift `item_id` and `title` to top-level result dicts.
   - `events/call_events.py:93,132`, `educational_story_tools.py:162,214`, `core/observability.py:24`: Fix `PRUVA_API_URL` → `HELLO_API_URL`, unify `tools_ctx.current_language = tools_ctx.language = new_lang`, and update `EdgeTTS` voice on mid-call language change.
   - `workflows/companion_workflow.py:187`: Never override explicit non-empty `language` with `_detect_child_language()`.
   - `agent.py`: Run `safety/kids_guard.py` on voice transcripts, pass `language` to `build_dynamic_kids_greeting()` and `run_companion_workflow()`, and commit real `rag_used` telemetry.
   - `orchestrator/session_evaluator.py:106`: Fix `"payload"` → `"structuredJson"`.

### B. `api_puruva/` (.NET 9)
1. **`Endpoints/Kids/KidsChatAndMysteryEndpoints.cs`**:
   - On `POST /api/kids/chat/ai-reply`: if `req.Language` is blank, read `COALESCE(p.preferred_language, u.language, 'hinglish')` from PostgreSQL before calling `ai-brain`.
   - Return `interactiveSheet` in the HTTP response AND persist `msg_type = 'interactive_sheet'` if emitted.
   - Normalize `"hindi"->"hi"` and `"english"->"en"` in `KidsStudyHydrator.GetDynamicGreetingAsync`.
2. **`Endpoints/Kids/KidsTimelineRealtime.cs`**:
   - Include `type` alongside `msg_type`/`msgType` and `turn_id` so SignalR and `/history` payloads have identical shapes.
3. **`Endpoints/AiCalls/AiMemoryAndReportsEndpoints.cs`**:
   - Return `language` / `preferred_language` in `GET /api/ai/memory` so `ai-voice-agent` always has the child's DB language on connect.

### C. `flutter_puruva_kids/` (Flutter)
1. **`lib/features/chat/kids_chat_room_screen.dart`**:
   - **Fix duplicate messages:** In `_handleUserText()` (`L788-802`), check `if (!_loadedIds.contains(aiId))` before appending `reply` and `studyCard`, and store `'id': aiId` on every bubble. Fix `_loadNextItem()`, `_onQuizOptionTap()`, `_submitChatDrawing()`, and `_mapHistoryRow()` to preserve `'id'`.
   - **Fix language:** Import `KidsProfileService` and send `language: KidsProfileService.instance.language` on `/api/kids/chat/ai-reply`, `/greeting`, `/next-item`, and `/tts`.
   - **Add Interactive Bottom Sheet & Dynamic Quick Choices:** Render clickable option buttons for `interactive_sheet` / `dynamic_choice` / `bottom_sheet` / `quiz_question` messages right in chat (and allow opening `DynamicInteractiveBottomSheet.show(...)`), replacing static read-only cards and supporting server-driven quick chips!
2. **`lib/screens/kids_dashboard/dashboard_panels_and_controls.dart`**:
   - Change `_buildCompactRelativeTranscript` (`L326-340`) to **`maxLines: 1, overflow: TextOverflow.ellipsis`** with smooth animated transition between AI speech and User speech.
3. **`lib/screens/kids_interactive_dashboard_screen.dart`**:
   - Await `KidsProfileService.instance.load()` **before** `_connectToLiveKit()` so cold-start voice calls always send the child's saved language.
   - Add `dynamic_choice` component handler in `DynamicInteractiveBottomSheet` (`lib/widgets/dynamic_interactive_bottom_sheet.dart`) so Voice & Chat render the exact same interactive choice cards!

---

## 6. Testing & Verification Plan (Zero Unverified Code)

1. **Python Unit & Integration Tests (`ai-agent/tests/`):**
   - `test_unified_graph.py`:
     - All 17 study domains + `game_master` (`shi_chal` / `interesting` / `easy_loss`) + `story` + `drawing` + `mystery_box` + `dynamic_choice`.
     - Input modality enforcement (`speak_only`, `click_only`, `type_only`, `any`) + dual-input resolution (click vs voice matching same option).
     - Topic exit/switch (verifying user is **never trapped** in a study topic).
     - Explicit language enforcement (`hinglish` stays Hinglish even when user sends `"yes"`).
     - Hallucination/grounding guard & voice `kids_guard` tests.
     - Redis caching ON vs OFF (respecting Admin `llmCacheEnabled`) + per-user rate limit (`rate_limit_nudge`).
   - `test_rag_evaluator_and_768d.py`:
     - Verify `/embed` returns **768-d** vector, `HybridReranker` lifts `item_id` & `title`, and `rag/evaluator.py` computes non-zero `hit_at_3` & `mrr`.
2. **Backend API Tests (`api_puruva.Tests/`):**
   - Verify DB language fallback on `/api/kids/chat/ai-reply` & `/api/ai/memory`, language code normalization (`hindi->hi`), and consistent `KidsTimelineMessage` payload shape.
3. **Flutter Tests & Static Analysis (`flutter_puruva_kids/`):**
   - Unit/widget tests for chat message deduplication (`_onLiveTimelineEvent` + HTTP response race), single-line caption (`maxLines == 1`), and `dynamic_choice` bottom sheet tap callback.
   - `flutter analyze` (0 errors) + `flutter build web --no-tree-shake-icons`.
4. **Live E2E Verification (Browser + API):**
   - Verify in Chrome: zero duplicate messages, Hinglish replies on Hinglish profile, clickable `"Kahani Sunein / Game Khelein"` dynamic sheet working via both tap and text/voice, and 1-line live caption.

---

## 7. README & Documentation Update Plan
Update `README.md` (in simple, natural English) with:
- Unified LangGraph v3 flow diagram (Voice + Chat sharing one graph, MCP, 768-d RAG, Grounding Guard, Caching, Rate Limit).
- Universal `interactive_sheet` v2 contract (tap + voice + type sync).
- Complete 17-domain study material matrix.
- Updated test commands (`pytest`, `dotnet test`, `flutter test`).

---

## 8. Phased Execution Roadmap
- **Phase 1 (Critical Bug Fixes & Foundation):** Fix 768-d `/embed`, `HELLO_API_URL`, `rag/evaluator.py`, language propagation across API/AI-Agent/Flutter, duplicate chat messages, and 1-line dashboard caption.
- **Phase 2 (Universal `dynamic_choice` Sheet + Voice/Chat Sync):** Add `dynamic_choice` component to `DynamicInteractiveBottomSheet` and enable interactive sheets/clickable choices inside `KidsChatRoomScreen`.
- **Phase 3 (Unified LangGraph v3 + Hallucination/Grounding Guard + DB-backed Study Packs + MCP Bridge):** Unify `StudyGraph` + `companion_workflow` with `grounding_guard.py`, `learning/answer_evaluator.py`, voice `kids_guard`, and clean topic exit/switching.
- **Phase 4 (Full Test Suite + README + Live Browser/Docker E2E Verification):** Add all unit/integration tests, run `pytest` + `dotnet test` + `flutter analyze/test`, update `README.md`, rebuild containers, and verify live in Chrome.
