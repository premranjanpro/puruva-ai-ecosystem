# Puruva AI — Bilingual Voice Companion, 3D Learning & Adaptive Kids Platform

**Puruva AI** is a full-stack, real-time voice companion and interactive 3D learning platform built for kids ages 3–12. It speaks **Hindi, Hinglish, and English** naturally over WebRTC, adapts to each child's pace, and pairs live voice conversations with an interactive **Three.js 3D Jungle Mystery Adventure (Web & Mobile)**, **10-scene karaoke stories**, **daily mystery boxes**, and a **full-trace Admin & Telemetry workspace**.

> **Interactive Architecture & Deep-Dive:** Open [INDEX.html](INDEX.html) or [architecture/index.html](architecture/index.html) in your browser for the complete system diagram, voice pipeline timings, and AI learning guide.

---

## Table of Contents

- [What's New in the Latest Release](#whats-new-in-the-latest-release)
- [App Showcase (Flutter + Three.js 3D Adventure)](#app-showcase-flutter--threejs-3d-adventure)
- [Web Admin & Telemetry Showcase](#web-admin--telemetry-showcase)
- [Tab-by-Tab Feature Guide & Real Examples](#tab-by-tab-feature-guide--real-examples)
- [System Architecture](#system-architecture)
- [Voice Pipeline & Latency Stack](#voice-pipeline--latency-stack)
- [Quick Start (Docker + Flutter)](#quick-start-docker--flutter)
- [RAG Vector Search, Telemetry & Observability](#rag-vector-search-telemetry--observability)
- [LangGraph Orchestrator, Multi-LLM & 768-d RAG](#langgraph-orchestrator-multi-llm--768-d-rag)

---

## What's New in the Latest Release

- **pgvector RAG Knowledge Base (2,010+ Active Study Items):**
  - **Embedding Model & Dimension:** `intfloat/multilingual-e5-base` (**768-dimensional** dense vectors).
  - **Stage 1 — Vector Search:** PostgreSQL `pgvector` HNSW index (`vector_cosine_ops`) using **Cosine Similarity** (`1 - (embedding <=> @Vec::vector)`) to retrieve top `stage1_k=10` candidates.
  - **Stage 2 — Hybrid Reranking:** `retrieve_with_rerank(..., stage1_k=10, final_k=3, min_score=0.15)` in `ai-agent/rag/retriever.py` calls `HybridReranker.rerank(query, candidates, top_k=3)` in `ai-agent/rag/reranker.py` to score and select the top 3 final context items.
  - **Final LLM Context Example:**
    ```text
    - [study | rerank=0.89] Lion is the King of the Jungle. It lives in forests and grasslands.
    - [quiz | rerank=0.84] Question: Who is the King of the Jungle? | Answer: Lion
    - [story | rerank=0.79] The Lion and the Mouse: Once a little mouse helped a mighty lion...
    ```
  - **Citation / Grounding:** Each retrieved chunk is injected into the LLM prompt with its `source_type` (`study`, `quiz`, `story`, etc.) and `rerank` score so the AI answer stays grounded in the database source documents.
  - **RAG Evaluation:** Search and answer quality are measured and tracked through `/api/admin/evaluations` and RAG telemetry (`RAG Used` badge, rerank scores, stage-1/stage-2 hit counts).
- **WhatsApp-Style Kids Chat & Unified History:** Pinned Puruva AI chat + Friends chat (`kids_chat_messages` + Dashboard AI voice transcript merge), 4-option interactive cards, fireworks rewards, friend codes/QR, and non-repeating age-wise Mystery Boxes (`kids_mystery_boxes`).
- **AI Voice & Semantic Turn Detection Controls:** Admin-configurable LiveKit Semantic Turn Detector (`EOUModel`), speaking speed, endpointing delay, VAD sensitivity, noise filter, and age presets (`/api/admin/voice-settings`).
- **Observability, Study Usage Reports & Session Evaluation:** Centralized `system_error_logs`, 50/page paginated `kids_study_usage_logs`, dual-path `kids_user_study_cache`, and automated per-session `Eval: XX%` badges in `#/puruva_kids/progress`.
- **5-Tab Request/Response Telemetry Modal:** Inspect every AI turn in `#/puruva_kids/progress` across **Overview**, **Vector Search (Stage 1)**, **Reranking (Stage 2)**, **Memory & Cache**, and **Raw Payloads**, with one-click **Copy Trace JSON**.
- **Unified Three.js 3D Jungle Mystery Adventure (Web + Mobile):** One complete, colorful 3D world with an animated Kid Explorer, Puruva AI Buddy, Monkey NPC, Mystery Cave, Secret Chest, Baby Elephant rescue, 3rd-person orbit camera, 3D joystick/WASD controls, sound effects, and live LiveKit AI voice reactions on both Web and Mobile.
- **Daily Mystery Box & Star Jar:** Gamified daily surprise puzzles that reward kids with stars (`+5 Stars`) saved to their learning jar.
- **10-Scene Karaoke Stories:** Bilingual stories (e.g., *The Honest Woodcutter*) with live karaoke text highlighting and a dedicated **Seekh / Moral of the Story** card.
- **Parental Controls & Buddy Personas:** Choose between **Robot Buddy**, **Mascot Host**, or **Coyote Pup**, set **Daily Screen-Time Limits**, toggle **Bedtime Safe Mode**, and enforce **Kid-Safe AI Filters**.
- **Study Cache & Session Evaluation:** Dual-path caching (`kids_user_study_cache`) for manual taps and AI tool calls, plus automated per-session accuracy, STT, tool-sync, and P95 latency scoring.

---

## App Showcase (Flutter + Three.js 3D Adventure)

### 1. Live Voice Companion & Quick Prompts
Kids can talk naturally in Hindi, Hinglish, or English, or tap quick-start cards like *3D World*, *Mystery Box*, *10-Scene Story*, and daily learning prompts.

![Puruva Kids Home & Listening](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.07%20(1).jpeg)

### 2. Active Call Controls & Daily Learning Progress
Real-time WebRTC call controls (**Pause**, **Mute**, **Speaker**, **End**) alongside live **Daily Learning Progress** (Stars earned, Minutes spent, Quiz Score percentage).

| Active Call Controls | AI Speaking & Daily Progress |
|---|---|
| ![Active Call Controls](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.05%20(3).jpeg) | ![AI Speaking & Progress](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.05.jpeg) |

### 3. 3D Adventure World — Three.js Jungle Mystery & Learning City (Web & Mobile)
A complete, interactive 3D adventure where kids explore a vibrant jungle (and **Learning City 3D**), solve Study Materials API puzzles, collect stickers & hidden gems, and talk to Puruva AI live over voice and text.

| Jungle Mystery 3D Live Gameplay | Adventure World Map |
|---|---|
| ![Jungle Mystery 3D Live](screenshots/app/jungle_mystery_3d_live.png) | ![Adventure World 3D Games](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.07.jpeg) |

### 4. Daily Mystery Box & Star Rewards
Kids tap to open a surprise learning puzzle and earn stars toward their daily goal.

| Daily Mystery Box | +5 Stars Reward |
|---|---|
| ![Daily Mystery Box](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.06%20(2).jpeg) | ![Mystery Box Reward](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.06%20(1).jpeg) |

### 5. 10-Scene Stories with Live Karaoke Reader
Interactive stories with animated scenes, **Seekh / Moral of the Story**, and synchronized karaoke reading.

![10-Scene Story & Karaoke Reader](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.06.jpeg)

### 6. Parent & Kid Profile, Buddy Selector & Parental Controls
Parents can customize the child's name, age, city, preferred language (**Hinglish / Hindi / English**), AI buddy character, screen-time limits, and Bedtime Safe Mode.

| Kid Profile & Language | Buddy Character & Safety Controls |
|---|---|
| ![Parent & Kid Profile](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.05%20(2).jpeg) | ![Buddy & Parental Controls](screenshots/app/WhatsApp%20Image%202026-12-16%20at%2022.50.05%20(1).jpeg) |

### 7. Interactive Puruva AI Chat & Dynamic Choice Card
Inside chat, kids get story cards with a **Start Story** button, timestamps on messages, quick chips (*Quiz*, *Story*, *Puzzle*, *Mystery*), and a dynamic **What should we do today?** choice card where they can either tap an option or speak using the mic.

![Puruva AI Chat & Dynamic Choice Card](screenshots/puruva_chat_dynamic_choice.png)

---

## Web Admin & Telemetry Showcase

### 1. Puruva Kids Admin Workspace (`#/puruva_kids/progress`)
Session-wise conversation inspector showing **Kid Said ↔ AI Replied** turns, turn filters (`All Turns`, `Tool Used`, `RAG Used`), live **RAG Vectors (787)** badge with one-click **Re-index**, **Cache** management, and strict kid-safety guardrails (*Adult Personas, Wallet & Host Calling Blocked*).

![Puruva Kids Admin Workspace](screenshots/web/admin_kids_progress.jpg)

### 2. Request / Response Telemetry Details Modal
Click **Details** on any turn to inspect token usage, cost (`$0.00000` for local greetings), temperature, accuracy, `agent_task`, vector search results, reranking, memory hits, and raw JSON payloads.

![Request Response Telemetry Details](screenshots/web/admin_telemetry_modal.jpg)

### 3. Additional Admin & Studio Views

| 3D Adventure Registry | AI Adventure Creator Studio | Storyboard & Resource Modal |
|---|---|---|
| ![3D Adventure Registry](architecture/screenshots/03_admin_godot_worlds_registry.jpg) | ![AI Adventure Creator Studio](architecture/screenshots/04_admin_ai_adventure_creator.png) | ![Admin Story Modal](architecture/screenshots/05_admin_story_modal_view.jpg) |

---

## Tab-by-Tab Feature Guide & Real Examples

Every tab in the Puruva Kids Admin & App ecosystem serves a specific workflow. Here are concrete examples of how each works:

1. **Progress & Conversations (`#/puruva_kids/progress`)**
   - *Example:* Filter by `RAG Used` to see which turns triggered `search_kids_knowledge_vector`, or click **Details** on a `local_greeting` turn to verify `0` LLM tokens and `$0.00000` cost.
2. **Study Cache (`#/puruva_kids/study_cache`)**
   - *Example:* Track how many times a child opened *"A for Apple"* via manual tap (`study_item_opened`) vs. AI recommendation (`show_learning_card`), filter by `7d` / `month` / `all`, or flush stale cache entries.
3. **Content & 10-Scene Stories (`#/puruva_kids`)**
   - *Example:* Manage **242+ verified resources** (54 Quizzes, 53 Puzzles, 52 Cinematic Stories, 26 ABCD, 24 Hindi Varnamala, 30 Counting cards) with per-item `ai_persona_hint` and `Series → Random` progression.
4. **3D Adventure Registry**
   - *Example:* Manage and launch the 3D *Jungle Mystery* adventure (Age 5–10, Easy, 15m) and sync metadata to the Flutter Web & Mobile app.
5. **AI Adventure Creator Studio**
   - *Example:* Author new multi-scene interactive adventures with custom prompts, age tags, and difficulty levels without touching mobile code.

---

## System Architecture

### LangGraph Orchestrator, Multi-LLM & 768-d RAG

Both Voice (`ai-agent/agent.py`) and Text (`ai-agent/text_chat_server.py`) share the same decoupled **LangGraph `StateGraph`** (`ai-agent/orchestrator/study_graph.py`):

1. **`safety_and_intent` Node:** Runs kids safety checks and routes the turn into one of 3 modes:
   - **`study_pack`**: Data-driven `StudyPackRegistry` (`orchestrator/study_packs.py`) + `ActivityHandlerRegistry` (`orchestrator/activity_handlers.py`) for 11 activity types (`quiz`, `puzzle`, `swap`, `yes_no`, `good_bad_habit`, `simple_question`, `story`, `video`, `drawing`, `music`, `rhymes`) with adaptive `2–10` item groups.
   - **`casual_roleplay`**: `school_chat`, `park_chat`, `simple_chat` for natural everyday kids conversation.
   - **`dynamic_rag_llm`**: For out-of-study-material questions, uses **768-d `intfloat/multilingual-e5-base` RAG** + **Multi-LLM Provider Pool** (Groq / configured providers).
2. **`rag_and_memory` Node:** Fetches 768-d cosine similarity and hybrid-reranked context from `rag/vector_service.py`.
3. **`study_evaluator` Node:** Gives praise + stars on right answers, gentle hints + retry on wrong answers, and smart kid-pacing (adjusts group size `2..10` based on accuracy).
4. **`llm_response` Node:** Generates a channel-aware (`voice` vs `text`) response.

### API Documentation (Swagger & OpenAPI)
- **Swagger UI:** `http://localhost:5063/swagger` (`http://localhost:5063/swagger/index.html`)
- **OpenAPI JSON:** `http://localhost:5063/swagger/v1/swagger.json`
- *(Enabled when `ENABLE_SWAGGER` is not `false` in `api_puruva/Program.cs`.)*

### Login, Refresh Token & Session Control
- **Login (`POST /api/auth/verify-otp` / `POST /api/auth/admin-login`):**
  - Sends a short-lived JWT access token (`token`) and sets an `HttpOnly` refresh cookie (`puruva_refresh`).
  - Saves device info (`device_id`, `platform`, `os_version`, `browser_name`, `app_version`, `device_model`, `ip_address`) in PostgreSQL (`user_refresh_tokens`) and marks the session active in Redis (`puruva:sid:{sid}`).
- **Every API Request:**
  - Checks `puruva:sid:{sid}` in Redis (`<1ms`) so multiple load-balanced API servers share the same session state.
- **Refresh (`POST /api/auth/refresh-token`):**
  - Verifies the `puruva_refresh` cookie and `X-Device-Id` match. If the device ID does not match, the session is revoked right away.
  - Rotates the cookie, increments `refresh_count`, and updates `last_refreshed_at`.
- **Force Logout & Expiry Control:**
  - `POST /api/auth/logout` or `POST /api/admin/sessions/{id}/revoke` deletes `puruva:sid:{id}` from Redis immediately, so the user's very next API call gets `401`.
  - Admin can view all sessions (`50/page` with filters) via `GET /api/admin/sessions` and extend expiry via `POST /api/admin/sessions/{id}/extend`.

```text
Child (Flutter App: Voice / Tap)
   │
   ├──► api_puruva (.NET 9 + PostgreSQL + pgvector + IMemoryCache + SignalR)
   │       • /api/ai/calls/start        → LiveKit Token & Session
   │       • /api/kids/content/sync     → 242+ Admin-Managed Resources (Delta-Sync)
   │       • /api/kids/answers/record   → Adaptive Tracking & Star Rewards
   │       • /api/kids/rag/*            → 768-d HNSW Vector Search & Re-indexing
   │
   ├──► LiveKit WebRTC SFU (Audio + DataChannel JSON)
   │       │
   │       └──► ai-agent (Python 3.12 LiveKit VoicePipelineAgent)
   │               1. Silero VAD (0.28 thresh, 0.10s min speech, 0.50s silence, 0.22s barge-in)
   │               2. ResilientGroqSTT (whisper-large-v3-turbo + KidsPhoneticNormalizer)
   │               3. Fast-Path Intent + AdaptiveLearningOrchestrator (Easy ↔ Medium ↔ Hard)
   │               4. FastMCP (puruva_mcp.py) + KidsContentClient + pgvector RAG
   │               5. ResilientGroqLLM (qwen/qwen3.8-27b → gpt-oss-20b/120b failover)
   │               6. TtsFactory (Edge-TTS hi-IN-SwaraNeural / Sarvam AI / Kokoro-82M)
   │
   └──► Three.js 3D Jungle Mystery Engine (Web HtmlElementView + Mobile WebViewWidget)
           • 1 Complete 3D World (Jungle Mystery: Footprints, Monkey NPC, Mystery Chest, Baby Elephant Rescue)
           • Bidirectional Bridge (Puruva3DBridge / postMessage ↔ GodotBridgeService ↔ LiveKit DataChannel)
```

---

## Voice Pipeline & Latency Stack

| Stage | Technology | Production Configuration |
|---|---|---|
| **Audio Transport** | LiveKit WebRTC (`livekit_client`) | Hardware AEC, Noise Suppression, Auto Gain Control |
| **Voice Detection (VAD)** | Silero VAD (ONNX, `OMP_NUM_THREADS=1`) | `threshold=0.28`, `min_speech=0.10s`, `prefix_pad=0.30s`, `min_silence=0.50s` |
| **Turn-Taking & Barge-In** | `VoicePipelineAgent` + `WatchImageEngagement` | `endpointing=0.45s–0.95s`, `barge_in=0.22s`, `allow_interruptions=True` |
| **Speech → Text (STT)** | Groq `whisper-large-v3-turbo` + `KidsPhoneticNormalizer` | 120+ Indian kids Hindi/Hinglish/English lisp rules + hallucination filter |
| **AI Brain & Orchestrator** | Groq `qwen/qwen3.8-27b` + `AdaptiveLearningOrchestrator` + `FastMCP` | ~1,100 input tokens/turn, 5-Q pattern rotation, `Easy ↔ Medium ↔ Hard` |
| **Text → Speech (TTS)** | `EdgeTTS` (`hi-IN-SwaraNeural`), optional `SarvamTTS` & `KokoroTTS` | `preemptive_synthesis=True`, `pitch=+20Hz`, `rate=+18%` |

---

## Quick Start (Docker + Flutter)

![Docker Services Running](screenshots/docker_services.png)

### What Each Service / Project Does

| Container / Folder | Port | What it does in simple words |
|---|---|---|
| **`puruva_api`** (`api_puruva/`) | `5063:8080` | Main .NET 9 backend API. Handles login, refresh tokens, kids study cards, quizzes, stories, stars/rewards, SignalR real-time chat, and TTS audio proxy. |
| **`puruva_admin`** (`admin_puruva/`) | `3000:80` | React Admin Panel (`http://localhost:3000/#/puruva_kids`). Used to manage study materials, preview mobile cards, check AI call telemetry logs, and view login/session reports. |
| **`puruva_livekit`** (`livekit-server/`) | `7880` | LiveKit WebRTC server for real-time audio/video calls between the kid app and AI voice agent (and friend-to-friend calls). |
| **`puruva_postgres`** (`pgvector/pg16`) | `5432:5432` | Main PostgreSQL database (`pruva_voice`) with `pgvector`. Stores users, study items, chat history, star rewards, and 768-d RAG embeddings. |
| **`puruva_redis`** (`redis:7-alpine`) | `6379:6379` | Fast in-memory cache for active auth sessions, refresh-token revocation, last-seen status, and semantic LLM response caching. |
| **`puruva_ai_brain`** (`ai-agent/` HTTP server) | `8090:8090` | Python AI Brain (`text_chat_server.py`). Runs LangGraph + RAG + MCP tools + Groq/Gemini LLM to generate Hinglish/Hindi/English chat replies. |
| **`puruva_ai_voice_agent`** (`ai-agent/` worker) | LiveKit worker | Python real-time voice agent (`agent.py`). Joins LiveKit calls, listens via Deepgram STT, runs tools/study cards, and speaks back with EdgeTTS. |
| **`flutter_puruva_kids/`** | Web (`8085`) / APK | Main Kids App (Flutter). Has the Voice Dashboard, Puruva AI Chat, 16-Game Arcade, Mystery Box, Phonics Auto-Mic, and 3D Worlds. |

---

### Deep AI Pipeline — Redis, Cache, 768-d RAG, Reranking, LangGraph, LLM, Anti-Hallucination & Study Tools

![Puruva AI Deep Architecture — Redis, Cache, 768-d RAG, Reranking, LangGraph, LLM, Anti-Hallucination & Study Tools](screenshots/kids_voice_chat_flow.svg)

```mermaid
flowchart TD
    IN["1. Kid Input (Voice Mic via LiveKit+Deepgram STT OR Chat Text/Tap via .NET API)"] --> AUTH["2. JWT + Redis Session Check (Instant Logout Revocation & Last-Seen)"]
    AUTH --> SAFE["3. Safety Guard & Language Lock (Hinglish / Hindi / English)"]
    SAFE --> CACHE{"4. Redis + Semantic Answer Cache (768-d similarity lookup)"}
    CACHE -->|"Cache Hit (0 LLM tokens)"| OUT_TTS["10. EdgeTTS Neural Voice + UI Card + Telemetry"]
    CACHE -->|"Cache Miss"| MEM["5. Memory Loader (Short-Term Redis + Long-Term Vector Memory + Last 6 Turns)"]
    MEM --> RAG["6. 768-d RAG Vector Search (PostgreSQL pgvector HNSW cosine index)"]
    RAG --> RERANK["7. Hybrid Reranking (Vector Score + Keyword Overlap + Age/Category Lift)"]
    RERANK --> ORCH["8. LangGraph Orchestrator (companion_workflow.py + study_graph.py)"]
    ORCH --> TOOLS{"9. Study Tool Selector (MCP Tools, excluding seen IDs)"}
    TOOLS -->|"Quiz / Puzzle / Story"| HYD["KidsStudyHydrator + Card-Voice Sync"]
    TOOLS -->|"Alphabet / Phonics / Math"| HYD
    TOOLS -->|"Play Games"| ARCADE["Kids Game Arcade (16 Games)"]
    TOOLS -->|"3D World"| THREE["Three.js 3D Jungle Mystery Command"]
    ORCH --> LLM["Multi-LLM Engine (Groq Llama-3.3-70B -> gpt-oss-120b/20b fallback)"]
    LLM --> GUARD["Anti-Hallucination & Evaluation (grounding_guard.py + evaluator.py)"]
    GUARD -->|"Strips URLs/code, checks RAG overlap & language consistency"| SYNC["Sync replyText = card.voiceText & Store Semantic Cache"]
    HYD --> SYNC
    SYNC --> OUT_TTS
    OUT_TTS --> DB["Save Chat, Stars ⭐ & Telemetry to PostgreSQL (Viewable in Admin)"]
```

#### Step-by-Step Pipeline Breakdown
1. **Input & Auth (`flutter_puruva_kids` -> `puruva_livekit` / `puruva_api`):** Voice speech goes through LiveKit + Deepgram STT; text/taps go to `.NET 9` API (`KidsChatAndMysteryEndpoints.cs`). Every API call checks JWT + `puruva_redis` for active session/logout revocation and updates `last_seen`.
2. **Safety Guard & Language Lock (`grounding_guard.py`):** Blocks unsafe topics and locks the kid's profile language (`hinglish`, `hindi`, or `english`).
3. **Redis & Semantic Answer Cache (`puruva_redis`):** Checks if a similar 768-d question was already answered recently. On a cache hit, returns immediately with **0 LLM tokens**.
4. **Memory + 768-d RAG + Hybrid Reranking:** On cache miss, loads short-term Redis state + long-term vector memory, runs `pgvector` HNSW cosine search on `kids_knowledge_vectors`, and applies **Hybrid Reranking** (lifting results that match the kid's age, category, and keywords).
5. **LangGraph Orchestrator & Study Tool Selector:** `companion_workflow.py` and `study_graph.py` decide the mode (`teacher`, `game`, `story`, `explorer`, `mystery`, `drawing`) and call the right MCP tool (`get_kids_quiz`, `get_kids_puzzle`, `get_kids_story`, `get_kids_learning_card`, `open_game`, `open_mystery_box`), automatically skipping already-seen card IDs.
6. **Multi-LLM + Anti-Hallucination + Evaluation:** Groq `llama-3.3-70b-versatile` (with `openai/gpt-oss-120b` / `20b` fallback) generates a kid-friendly answer grounded in RAG + tool JSON (and still answers general questions cleanly if RAG has no hit). Then `grounding_guard.py` strips any URLs/code/raw JSON, scores RAG overlap, and enforces target-language consistency (`enforce_language_reply`), while `evaluator.py` scores kid answer accuracy.
7. **Card-Voice Sync & Final Output:** `KidsChatAndMysteryEndpoints.cs` hydrates the exact database card (SVG flashcard / Quiz / Story) and locks `replyText` to `card.voiceText` so voice and screen never disagree. `EdgeTTS` speaks the reply, stars `⭐` update in PostgreSQL, and full telemetry is logged for `puruva_admin`.

### 1. Start Backend Stack
```powershell
docker compose up -d --build
```
- **API:** `http://localhost:5063`
- **Admin Panel:** `http://localhost:3000/#/puruva_kids`
- **LiveKit SFU:** `ws://localhost:7880`
- **PostgreSQL:** `localhost:5432` (`pruva_voice`) | **Redis:** `localhost:6379`

### 2. Seed Resources & 10-Screen Stories
```powershell
python api_puruva/Scripts/seed_150_kids_resources.py
python api_puruva/Scripts/seed_screenwise_learning.py
python api_puruva/Scripts/seed_10screen_stories.py
```

### 3. Run Flutter Tests & Build Android APK
```powershell
cd flutter_puruva_kids
flutter test test/kids_roadmap_contracts_test.dart
flutter build apk --debug
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

---

## RAG Vector Search, Telemetry & Observability

- **PostgreSQL `pgvector` (`api_puruva/Endpoints/KidsRagEndpoints.cs`)**:
  - `POST /api/kids/rag/index` — Upsert 768-d embedding vectors into `kids_knowledge_vectors` (HNSW cosine index)
  - `POST /api/kids/rag/search` — Semantic cosine-similarity search across study materials, stories, quizzes, and worlds
  - `POST /api/kids/rag/reindex-all` — Bulk-index all active `kids_study_material` rows
  - `GET /api/kids/rag/stats` — Live indexed vector counts
- **AI Agent (`ai-agent/rag/vector_service.py`, `ai-agent/mcp_server/puruva_mcp.py`)**:
  - `search_kids_knowledge_vector` MCP tool for semantic RAG lookup
  - `log_turn_telemetry` MCP tool persisting token counts, temperature, accuracy, tool calls, RAG usage, and raw payloads
- **Observability & Evaluation**:
  - `system_error_logs` via `ai-agent/core/observability.py` + `/api/admin/system-logs`
  - `ai_session_evaluations` via `/api/admin/evaluations` (accuracy, STT score, tool-sync score, P95 latency)

---

## How Voice + Chat Sync & Dynamic Bottom Sheets Work

Both Voice Call (LiveKit) and Text Chat (`KidsChatRoomScreen`) now share the same LangGraph flow, language lock, safety guard, and interactive bottom sheet format.

### 1. Unified LangGraph Flow (`ai-agent/orchestrator/study_graph.py`)
When a child speaks or types, the message goes through these simple steps:
1. **Safety & Input Check** (`safety_and_modality`): Blocks unsafe words before any LLM call and checks whether the current step expects voice, tap, or text (`speak_only`, `click_only`, `type_only`, or `any`).
2. **Answer Cache** (`cache_lookup`): Checks cached answers first (controlled live by the Admin `llmCacheEnabled` toggle).
3. **Intent & 768-d RAG** (`intent_and_rag`): Uses `intfloat/multilingual-e5-base` embeddings + `HybridReranker` (using Admin `ragMinScore`) and routes to the right node:
   - Study packs (alphabets, varnamala, maths, tables, puzzles, quizzes, habits, clock, calendar, etc.)
   - Games (`game_master` with replies for good moves, interesting moments, and gentle encouragement on loss)
   - Stories (`story_narrator`), Drawing (`drawing_coach`), Mystery Box (`mystery_box`), or casual talk (`school_chat` / `park_chat`).
   - Saying `"stop"`, `"exit"`, `"change topic"`, or `"something else"` cleanly exits the active study topic and clears Redis state so the child is never stuck.
4. **MCP Tools & Teacher LLM** (`mcp_tool_executor` -> `teacher_persona_llm`): Runs the matching MCP tool and builds a warm teacher reply in the child's saved language (`Hinglish`, `Hindi`, or `English`). Short replies like `"yes"` or `"ok"` never switch a Hinglish profile into pure English.
5. **Grounding & Dynamic Choice Guard** (`grounding_guard`): Cleans unsafe links/code, checks RAG overlap, and whenever Puruva asks a choice question (like *"Should we listen to a story or play a quiz?"*), automatically attaches a `dynamic_choice` bottom sheet payload.

### 2. Universal AI Dynamic Bottom Sheet (`interactive_sheet`)
- **In Voice Calls:** Sent over LiveKit DataChannel and opened inside `DynamicInteractiveBottomSheet` (`dynamic_choice` emoji cards + 35+ study/game/story/drawing views). The child can tap a card or speak the answer.
- **In Text Chat:** Returned from `POST /api/kids/chat/ai-reply`, saved to `ai_call_message` (`msg_type = 'interactive_sheet'`), and shown as clickable option cards directly inside chat (plus an **Open Sheet** button and dynamic quick chips).
- **No Duplicate Messages:** Chat checks `aiMessageId`, `studyCardMessageId`, and `interactiveSheetMessageId` against already-loaded SignalR IDs before adding any bubble.

### 3. Running All Tests
```powershell
# Python AI-Agent unit & LangGraph tests
cd ai-agent
.\venv\Scripts\python.exe -m pytest tests/ -v

# .NET 9 API tests
cd ..
dotnet test api_puruva.Tests\PruvaVoice.Api.Tests.csproj --configuration Release

# Flutter static analysis & web build
cd flutter_puruva_kids
flutter analyze
flutter build web --no-tree-shake-icons
```
