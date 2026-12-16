# 🌟 Puruva AI Ecosystem — Interactive 3D Learning & Voice Companion for Kids

Puruva AI ek full-stack, AI-powered voice companion, adaptive learning platform, aur Godot 4.3 3D adventure ecosystem hai (ages 3–12) — Hindi, Hinglish aur English voice interaction ke saath.

> 📐 **Interactive Architecture Portal:** Open [architecture/index.html](architecture/index.html) in your browser for the complete end-to-end flow, real-time voice pipeline timings, honest gap analysis, upgrade roadmap, and full screen-by-screen showcase.

---

## 🏗️ System Architecture Flow

```text
Child (Flutter App: Voice / Tap)
   │
   ├──► api_puruva (.NET 9 + PostgreSQL + IMemoryCache + SignalR)
   │       • /api/ai/calls/start → LiveKit Token & Session
   │       • /api/kids/content/sync → 242 Admin-Managed Resources (Versioned Delta-Sync)
   │       • /api/kids/answers/record → Silent Answer History & Adaptive Tracking
   │
   ├──► LiveKit WebRTC SFU (Audio + DataChannel JSON)
   │       │
   │       └──► ai-agent (Python 3.12 LiveKit VoicePipelineAgent)
   │               1. Silero VAD (0.28 thresh, 0.10s min speech, 0.50s silence, 0.22s barge-in)
   │               2. ResilientGroqSTT (whisper-large-v3-turbo + KidsPhoneticNormalizer)
   │               3. Fast-Path Intent + AdaptiveLearningOrchestrator (5-Q Pattern Rotation, Easy→Medium→Hard)
   │               4. FastMCP (puruva_mcp.py) + KidsContentClient (Syncs 242 Admin Items + Redis)
   │               5. ResilientGroqLLM (qwen/qwen3.8-27b → gpt-oss-20b/120b failover)
   │               6. TtsFactory (Edge-TTS hi-IN-SwaraNeural / Sarvam AI / Kokoro-82M)
   │
   └──► Godot 4.3 3D Adventure Engine (GodotAdventureActivity + main.pck)
           • 12 Verified 3D Worlds (Jungle, Zoo, Space, Science, Museum, India, Park, School, City, etc.)
           • Bidirectional JNI Bridge (GodotHostPlugin ↔ GodotBridgePlugin ↔ AIBridge.gd)
```

---

## 🎙️ Voice Pipeline Summary (Exact Stack & Timings)

| Stage | Technology | Exact Production Config |
|---|---|---|
| **Audio Transport** | LiveKit WebRTC (`livekit_client`) | Hardware AEC, Noise Suppression, Auto Gain Control |
| **Voice Detection (VAD)** | Silero VAD (ONNX, `OMP_NUM_THREADS=1`) | `threshold=0.28`, `min_speech=0.10s`, `prefix_pad=0.30s`, `min_silence=0.50s` |
| **Turn-Taking & Barge-In** | `VoicePipelineAgent` + `WatchImageEngagement` | `endpointing=0.45s–0.95s`, `barge_in=0.22s`, `allow_interruptions=True`, gentle `18s` silence wait |
| **Awaz → Text (STT)** | Groq `whisper-large-v3-turbo` + `KidsPhoneticNormalizer` | 120+ Indian kids Hindi/Hinglish/English lisp rules + hallucination filter |
| **AI Brain & Orchestrator** | Groq `qwen/qwen3.8-27b` + `AdaptiveLearningOrchestrator` + `FastMCP` | ~1,100 input tokens/turn, 5-Q pattern rotation (`find_image`, `letter_word`, `quick_math`, `varnamala`, `slide_puzzle`), `Easy ↔ Medium ↔ Hard` |
| **Text → Awaz (TTS)** | `EdgeTTS` (`hi-IN-SwaraNeural`), optional `SarvamTTS` & `KokoroTTS` | `preemptive_synthesis=True`, `pitch=+20Hz`, `rate=+18%` |

---

## 📚 Admin-Managed Learning Catalog (242 Verified Resources)

Managed from **Admin Workspace** (`http://localhost:3000/#/puruva_kids`) and synced live to both Flutter App & Puruva AI:

- **54 Quizzes** — 25 visual 4-distinct-image quizzes + 29 Math, Science, Hindi & GK quizzes.
- **53 Puzzles** — 20 × 4-Slide Sequence Order Puzzles, 20 × 2×2/3×2 Photo Slice Jigsaws, 10 Visual Riddles.
- **52 Cinematic Stories** — Every story has **10 distinct animated screens** (`zoom_in`, `zoom_out`, `slide_left`, `slide_right`, `fixed`, `gif`) with speech-synced auto-advance and **Screen 10: Moral of the Story 🌟**.
- **26 ABCD + 24 Hindi Varnamala + 30 Counting (1–100)** — Screen-wise cards with **Series → Random** progression by age + per-content `ai_persona_hint`.

---

## 📱 App & Admin Screenshots

### 1. Puruva Kids Mobile App Dashboard
![Puruva Kids App Dashboard](architecture/screenshots/01_kids_app_dashboard.jpg)

### 2. Admin Master App Control & Live Admin Calling
![Admin Master App Control](architecture/screenshots/02_admin_app_control_live_call.jpg)

### 3. Godot 4.3 3D Worlds Registry
![Godot 3D Worlds Registry](architecture/screenshots/03_admin_godot_worlds_registry.jpg)

### 4. AI Adventure Creator Studio
![AI Adventure Creator Studio](architecture/screenshots/04_admin_ai_adventure_creator.png)

### 5. Admin Resource & Storyboard Modal
![Admin Story Modal](architecture/screenshots/05_admin_story_modal_view.jpg)

---

## 🚀 Quick Start

### 1. Start Backend Stack (Docker Compose)
```powershell
docker compose up -d --build
```
- **API:** `http://localhost:5063`
- **Admin Panel:** `http://localhost:3000/#/puruva_kids`
- **LiveKit SFU:** `ws://localhost:7880`
- **PostgreSQL:** `localhost:5432` (`pruva_voice`) | **Redis:** `localhost:6379`

### 2. Seed All 242 Verified Resources & 10-Screen Stories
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

## 🔮 Recommended Next Production Upgrades
1. **Streaming STT:** Deepgram Nova-3 or Sarvam Saarika v2 for sub-300ms streaming Hindi/Hinglish recognition.
2. **Semantic Turn Detection:** LiveKit Turn Detector plugin to avoid cutting off thinking kids.
3. **Expressive Indian TTS:** Sarvam AI Bulbul v2 or ElevenLabs Flash v2.5 / Cartesia Sonic-2.
4. **LLM Scale:** Groq Dev Tier or Gemini 2.5 Flash Live API (native audio-to-audio).
5. **Media CDN & Offline Cache:** Cloudflare R2 upload from Admin + Flutter `cached_network_image`.
6. **Production HTTPS/WSS:** Reverse proxy (Caddy/Nginx) with SSL + TURN server for cellular networks.

---

## Vector Search (RAG) & Full AI Trace Telemetry

- **PostgreSQL `pgvector` (`api_puruva/Endpoints/KidsRagEndpoints.cs`)**:
  - `POST /api/kids/rag/index` — Upsert 768-d embedding vectors into `kids_knowledge_vectors` (HNSW cosine index)
  - `POST /api/kids/rag/search` — Semantic cosine-similarity search across study materials, stories, quizzes, and worlds
  - `POST /api/kids/rag/reindex-all` — Bulk-index all active `kids_study_material` rows
  - `GET /api/kids/rag/stats` — Live indexed vector counts
- **AI Agent (`ai-agent/rag/vector_service.py`, `ai-agent/mcp_server/puruva_mcp.py`)**:
  - `search_kids_knowledge_vector` MCP tool for semantic RAG lookup
  - `log_turn_telemetry` MCP tool persisting `input_tokens`, `output_tokens`, `temperature`, `accuracy`, `tool_name`, `tool_args`, `tool_result`, `tool_reason`, `agent_task`, `rag_used`, `embedding_info`, `request_payload`, `response_payload`
- **Admin UI (`admin_puruva/src/components/PuruvaKidsAdmin.jsx`) & Inspector (`chatsample/index.html`)**:
  - `#/puruva_kids/progress`: Turn filters (`All`, `Tool Used`, `RAG Used`), keyword search, **Details** telemetry modal, and **📋 Copy Trace JSON**
  - Header **🧠 RAG Vectors** badge with one-click **↻ Re-index**


---

## 📊 Study Cache, Observability & Evaluation

- **Study Cache (`kids_user_study_cache`):** Dual-path caching for both manual Flutter taps (`study_item_opened`) and AI tool calls (`show_learning_card`), tracking `times_opened` and `last_used_at` with Admin reporting, filtering (`7d`, `week`, `month`, `all`), inline editing, and deletion (`#/puruva_kids/study_cache`).
- **Centralized Observability (`system_error_logs`):** Non-blocking `SystemLogHandler` in `ai-agent/core/observability.py` + `/api/admin/system-logs` endpoints for centralized `WARNING`/`ERROR`/`CRITICAL` tracking across services.
- **Session Evaluation (`ai_session_evaluations`):** Per-session accuracy, STT score, tool-sync score, P95 latency, and mismatch tracking persisted via `/api/admin/evaluations`.
