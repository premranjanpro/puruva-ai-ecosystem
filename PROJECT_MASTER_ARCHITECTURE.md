# Puruva Platform — Complete Master Process & Architecture Blueprint

> **Purpose of this document:** Single source of truth for completing **both** `flutter_calling_app` (Young/Adult Calling + Lovable AI) and `flutter_puruva_kids` (Advanced 3D Kids Companion with Real Godot + Unified Puruva AI), including the **API/Admin separation decision**, **Real AI stack (MCP + Agent + Workflow + Embeddings)**, **Godot 3D real implementation**, **GitHub/Open-Source reuse**, and **Study Material & Training**.

---

## 1. Current Workspace Audit (Verified Codebase Reality)

Before building new features, here is the exact verified state of the repository:

### A. Confirmed Bugs & Gaps Found in Current Code
1. **Bug 1 — `flutter_puruva_kids` calls the wrong default persona:**
   - File: `flutter_puruva_kids/lib/screens/ai_talk_screen.dart` (lines 26–27)
   - Currently hardcoded to `'id': 'persona_role_companion'` instead of `'persona_role_kids_learning'`.
2. **Bug 2 — Kids Tool Registry Mismatch (`ai-agent/toolchain/registry.py`):**
   - Lines 87–98: When `persona_id` contains `"kids"` or `"learning"`, `ToolRegistry.create_context()` builds `CompositeContext_*` with `InteractivePlacesToolsMixin`, `InteractiveAlphabetToolsMixin`, `EducationalStoryToolsMixin`, and `KidsGamesToolsMixin`, **but omits `KidsLearningToolsMixin`, `KidsGameToolsMixin`, and `InteractiveQuizGameToolsMixin`**.
3. **Bug 3 — Duplicate Kids Personas (`ai-agent/personas/`):**
   - `KidsLearningPersona` (`persona_role_kids_learning.py`) and `KidsGamePersona` (`persona_role_kids_game.py`) are still separate personas. A child should talk to **one unified Puruva** that switches modes seamlessly (Talk, Teacher, Game, Explorer, Creative, Achievement).
4. **Bug 4 — Adult/Non-Kids Games in `flutter_puruva_kids`:**
   - `flutter_puruva_kids/lib/games/game_registry.dart` still registers `NeonDuelGame`, `SpeedTapGame`, `MemoryMatchGame`, `TriviaRushGame` (and lacks age-gated educational games like Phonics/ABC, Hindi Varnamala, Math Quest, Animal Finder).
5. **Bug 5 — `/api/ai/text-chat` is NOT Real AI (`api_puruva/Endpoints/AiCallEndpoints.cs`):**
   - Lines 2344–2365 use hardcoded `if/else` string matching (`"namaste"`, `"gana"`, `"refer"`). There is **no real LLM, no RAG/embedding retrieval, no MCP tool calling, and no workflow orchestration** in text chat yet.
6. **Bug 6 — Godot Android Stub Conflict (`flutter_puruva_kids/android/`):**
   - `godot-lib.aar` (90.6 MB) is present in `flutter_puruva_kids/android/app/libs/godot-lib.aar`, and `GodotAdventureActivity.kt`, `GodotBridgePlugin.kt`, `GodotHostPlugin.kt` are implemented.
   - **However**, `flutter_puruva_kids/android/app/src/main/kotlin/org/godotengine/godot/Godot.kt` (and `GodotPlugin.kt`) are **stub files** that collide with the real classes inside `godot-lib.aar` and must be removed/verified during Gradle build, and `GodotBridgePlugin.getWorldState()` currently returns a stub `{"status":"running"}`.
7. **Bug 7 — Zero-Dependency Hash Embeddings (`ai-agent/rag/embeddings.py`):**
   - `FastSemanticEmbedder` uses `hash(word) % 128` (bag-of-hashes), not true semantic vector embeddings (`pgvector` / `sentence-transformers` / API embeddings). Good as an offline fallback, but insufficient for smart long-term memory and adaptive curriculum retrieval.
8. **Bug 8 — No MCP Server/Client Layer:**
   - `ai-agent` has `LiveKit` function tools (`@llm.ai_callable`), but no **Model Context Protocol (MCP)** server exposing tools uniformly to both voice calls (`ai-agent`) and text chat (`flutter_calling_app` / `flutter_puruva_kids`).

---

## 2. Architectural Decision: Shared vs. Separate API & Admin

### Question: Should `flutter_calling_app` and `flutter_puruva_kids` share one API & Admin, or be separated?

**Recommended Decision: KEEP ONE SHARED API (`api_puruva`) + ONE LIVEKIT SERVER FOR NOW, WITH STRICT `app_type` ISOLATION — AND SEPARATE ADMIN VIEWS (OR ROLE-SCOPED ADMIN TABS) BEFORE PRODUCTION.**

#### Why Shared API + LiveKit Now is Best:
1. **Single LiveKit Cluster & Signaling:** Both apps depend on LiveKit WebRTC (`7880`), SignalR (`CallHub`), PostgreSQL (`pruva_voice`), and the Python `ai-agent` worker. Splitting `api_puruva` now doubles deployment, SSL, token signing, and DB sync overhead with zero gain.
2. **Clean Multi-App Separation inside `api_puruva`:**
   - Add `app_type` (`'calling_adult'` vs `'puruva_kids'`) to:
     - Auth/User registration & JWT claims (`app_type`)
     - `ai_persona_config` (`target_app`: `'kids' | 'calling' | 'both'`)
     - `call_session`, `ai_call_message`, and `kids_learning_progress`
   - **Hard Safety Boundary:** Kids tokens (`app_type = 'puruva_kids'`) MUST be blocked at middleware/endpoint level from accessing adult/romantic personas, host calling, wallet/UPI recharge, or adult chat rooms.

#### Why Admin Needs Separation (or Strict Mode Isolation):
- **Immediate (Phase 1):** Keep `admin_puruva` as one React app, but split navigation into **two isolated workspaces**:
  1. **Calling & Companion Admin** (Hosts, Wallet/UPI, Referrals, Adult Personas, Call Campaigns)
  2. **Puruva Kids Admin** (Child Profiles, Curriculum/Study Material, Godot Worlds/`.pck` versions, Kids Safety Guardrails, Learning Reports)
- **At Public Scale (Phase 6+):** Deploy `admin_kids` as a separate build/domain if different operations teams manage Kids vs. Adult Calling.

---

## 3. Target Architecture: Real AI Stack (MCP + Agent + Workflow + Embedding)

Both apps require **real AI** — not hardcoded replies or disconnected personas.

```mermaid
flowchart TB
    subgraph Apps["Mobile Clients (Flutter)"]
        FCA["flutter_calling_app<br/>(Young/Adult: Calls, Games, Lovable AI Chat)"]
        FPK["flutter_puruva_kids<br/>(Kids: Unified Puruva + Godot 3D World)"]
    end

    subgraph Realtime["Real-Time Transport"]
        LK["LiveKit Server (WebRTC Audio + DataChannel)"]
        SR["ASP.NET Core 9 API + SignalR (api_puruva)"]
    end

    subgraph AIBrain["Python AI Brain (ai-agent)"]
        WF["Workflow Engine (LangGraph / State Machine)<br/>Modes: Talk | Teacher | Game | Explorer | Companion"]
        AG["Agent Runtime (LiveKit Voice + FastAPI Text/SSE)"]
        MCP["MCP Server (FastMCP)<br/>Tools: Memory, Curriculum, Godot World, Games, Music, Quiz"]
        EMB["Embedding & RAG Layer<br/>(pgvector + BGE/MiniLM or OpenAI/Groq Embeddings)"]
    end

    subgraph Data["Persistence (PostgreSQL 16 + pgvector)"]
        DB[("Users, Child Profiles, Learning Progress,<br/>Vector Memory, Study Material, Call Logs")]
    end

    FCA <-->|"Voice WebRTC"| LK
    FCA <-->|"Text Chat + Games + Auth"| SR
    FPK <-->|"Voice WebRTC + Godot Events (DataChannel)"| LK
    FPK <-->|"Auth, Progress, Curriculum"| SR
    FPK <-->|"MethodChannel / EventChannel"| GODOT["Godot 4.3 Engine (Android AAR)"]

    LK <--> AG
    SR <-->|"HTTP/SSE Bridge to AI Text Endpoint"| AG
    AG --> WF
    WF --> MCP
    WF --> EMB
    MCP --> DB
    EMB --> DB
```

### How the 4 AI Pillars Work Together:

#### 1. MCP (Model Context Protocol) — Standardized Tool Layer
Instead of duplicating tools between Voice Calls and Text Chat, expose core capabilities via a **Python `mcp` (FastMCP) server** inside `ai-agent/mcp_server/`:
- **Kids Tools:** `enter_godot_world`, `trigger_godot_animation`, `start_quiz`, `evaluate_answer`, `award_stars`, `fetch_study_card`, `get_child_progress`, `save_learning_milestone`.
- **Companion / Love Calling Tools (`flutter_calling_app`):** `get_relationship_memory`, `save_user_preference`, `suggest_couple_or_fun_game`, `play_mood_song`, `send_flirty_or_caring_prompt`, `get_daily_icebreaker`.
- **Shared Tools:** `search_knowledge_rag`, `get_long_term_memory`, `update_long_term_memory`.

#### 2. Agent — Two Clear Flagship Personalities
1. **Unified Puruva Kids Agent (`persona_role_kids_learning`)** — Single character for `flutter_puruva_kids`:
   - Absorbs `KidsGamePersona` + `KidsLearningToolsMixin` + `KidsGameToolsMixin` + `InteractiveQuizGameToolsMixin` + `InteractiveAlphabetToolsMixin` + `EducationalStoryToolsMixin` + `InteractivePlacesToolsMixin`.
   - Child never switches agents; Puruva switches **modes** naturally.
2. **Lovable Companion AI (`persona_role_companion` / `persona_role_romantic_chat`)** — For `flutter_calling_app`:
   - Works identically over **LiveKit Voice** AND **`/api/ai/text-chat`** (replacing the hardcoded `if/else` in `AiCallEndpoints.cs` with a real call to the Python AI Agent HTTP/SSE service).
   - Remembers user mood, past conversations, favorite games (`LoveChemistry`, `SecretCrush`, `RomanticQuiz`, `HeartbeatSync`), and proactively invites users to voice calls or in-app games.

#### 3. Workflow — Stateful Multi-Step Orchestration
Use a deterministic **State Graph / Workflow** (`ai-agent/workflows/`) so AI doesn't wander or break rules:
- **Kids Learning Loop:**
  `Listen/Event` → `Child Safety Filter` → `Intent & Mode Router (Talk / Teach / Game / Zoo-School Explorer)` → `RAG Study Material Lookup` → `MCP Tool Execution (e.g. Godot command + Quiz)` → `Adaptive Difficulty Update` → `Persist Progress to PostgreSQL`.
- **Young/Adult Companion Loop:**
  `Message/Voice` → `Safety & Moderation Guard` → `Mood & Intent Detection` → `Vector Memory Retrieval` → `MCP Action (Game invite / Song / Memory save)` → `Empathetic Response` → `Async Memory Summarizer`.

#### 4. Embeddings & Vector RAG (`pgvector`)
Upgrade `ai-agent/rag/embeddings.py` from `hash(word) % 128` to real semantic embeddings:
- **Storage:** Enable `pgvector` extension on PostgreSQL 16 (`vector(384)` for `BAAI/bge-small-en-v1.5` or `all-MiniLM-L6-v2` / `paraphrase-multilingual-MiniLM-L12-v2` for Hindi+English+Hinglish).
- **Two Vector Collections:**
  1. `memory_embeddings` — Semantic long-term memories per `user_id` + `persona_id` (what the child likes, what topic they struggled with, or what the young user shared).
  2. `curriculum_embeddings` — Indexed study material (Nursery to Class 5: Phonics, Hindi Varnamala, Math, Science, Animals, Good Habits, Stories, Riddles) so Puruva retrieves exact age-appropriate facts in <30ms.

---

## 4. Real Godot 3D Implementation (`flutter_puruva_kids`)

Godot is **already partially present** in `godot/` and `flutter_puruva_kids/android/`, NOT missing — it just needs to be made **100% real and clean**:

1. **Remove Stub Collision:** Delete or exclude `flutter_puruva_kids/android/app/src/main/kotlin/org/godotengine/godot/Godot.kt` and `GodotPlugin.kt` if `android/app/libs/godot-lib.aar` is linked, so Kotlin compiles against the real `org.godotengine.godot.*` classes inside `godot-lib.aar`.
2. **Real `getWorldState()` in `GodotBridgePlugin.kt`:** Replace the stub `{"status":"running"}` with real state queried from `GameState.gd` via Godot signal/callable.
3. **Wire LiveKit DataChannel ↔ `GodotBridgeService`:**
   - Currently `GodotAdventureActivity` launches Godot, and `AIBridge.gd` emits events to `EventChannel('puruva/godot_events')`.
   - Connect `GodotBridgeService.instance.godotEvents` directly to the active LiveKit room (`room.localParticipant.publishData(...)`) so when a child taps the Lion in 3D Zoo, the Python Puruva AI receives `{"event": "animal_selected", "animal": "lion"}` immediately and speaks!
   - Conversely, when Python Puruva AI calls `enter_world(world="zoo", destination="lion_area")`, LiveKit DataChannel → `GodotBridgeService.sendAction(...)` → `GodotBridgePlugin` → `AIBridge.gd` → `WorldManager.gd` executes it in 3D.
4. **Vertical Slice First:** Complete **World 1 (`ZooAdventure.tscn`)** and **World 2 (Puruva School)** end-to-end before expanding Jungle/Space/Museum.

---

## 5. GitHub / Open-Source Reuse vs. Custom Build

You asked: *"agar koi github se pull karna h to btana bna bnaya agent use kar lenge"*

**Honest Assessment:**
- Do **NOT** replace `ai-agent/` with a generic GitHub repo. Your `ai-agent/` already has LiveKit Agents, Groq STT/LLM, Edge-TTS/Sarvam/Kokoro, 12+ personas, skills, and Godot event hooks tailored to `api_puruva`.
- **What you SHOULD pull/install via `pip` / GitHub packages (instead of coding from scratch):**
  1. **`mcp` (Official Anthropic Model Context Protocol Python SDK)** — `pip install mcp` for building `ai-agent/mcp_server/`.
  2. **`langgraph` (LangChain's stateful agent workflow engine)** — `pip install langgraph` for deterministic multi-step kids/companion workflows.
  3. **`sentence-transformers` (`paraphrase-multilingual-MiniLM-L12-v2`)** + **`pgvector`** — Real multilingual (Hindi + English + Hinglish) embeddings stored in PostgreSQL.
  4. **Optional Open-Source Datasets (HuggingFace) for Study Material & Training:**
     - `OpenAssistant/oasst1` / Indic Hinglish conversational subsets (for natural Hinglish companion chat)
     - `allenai/sciq` or NCERT-aligned kids Q&A datasets (filtered & simplified for ages 4–12)
     - Your existing `ai-agent/training/generate_complete_dataset.py` + `kids_learning_seed.jsonl` (extend with Godot action-calling examples and multi-turn Hinglish tutoring).

---

## 6. Study Material & Training Plan

Your `ai-agent/data/kids/` already has JSON banks (`alphabet_a_to_z_full.json`, `counting_1_to_100_full.json`, `hindi_varnamala_full.json`, `quiz_bank.json`, `stories.json`, `rhymes.json`, `riddles_bank.json`, `good_habits.json`, `places_explorer.json`).
To make it **production-grade study material**:
1. **Standardize Curriculum Schema** by age band (`3-5`, `6-8`, `9-12`) with: `topic_id`, `subject`, `difficulty`, `english_text`, `hindi_text`, `hinglish_explanation`, `godot_world`, `interactive_quiz`, `voice_phonics_hint`.
2. **Index all JSON study material into `curriculum_embeddings` (`pgvector`)** so Puruva retrieves exact lessons instead of hallucinating.
3. **Training (`ai-agent/training/`):**
   - Generate clean tool-calling + Hinglish persona SFT datasets (`train_chatml.jsonl`) covering:
     - Puruva Unified Kids mode switching (Talk → Zoo → Quiz → Reward)
     - Lovable Companion AI (empathy, humor, game invites, safe boundaries)
   - Fine-tune Qwen2.5-7B / Llama-3.1-8B via `train_unsloth.py` (or use Groq `llama-3.3-70b-versatile` + prompt/RAG for immediate zero-GPU production).

---

## 7. Exact Execution Roadmap (Phase 1 → Phase 6)

| Phase | Scope | Key Deliverables |
| :--- | :--- | :--- |
| **Phase 1: Core Fixes & Agent Consolidation** | Fix Bugs 1–4, unify Puruva | Merge `KidsGamePersona` into `KidsLearningPersona`; fix `ToolRegistry`; set `persona_role_kids_learning` in `flutter_puruva_kids`; clean non-kids games from kids app; add `app_type` isolation in `api_puruva`. |
| **Phase 2: Real AI Stack (MCP + Workflow + Embeddings)** | Replace dummy text chat & hash RAG | Add Python AI Text/SSE endpoint so `/api/ai/text-chat` uses real LLM + memory; add `FastMCP` tool server; add `pgvector` + multilingual embeddings; wire LangGraph workflows for Kids & Lovable Companion. |
| **Phase 3: Real Godot 3D Integration** | Make Android Godot build & talk to AI | Remove `Godot.kt` stub conflict; verify `godot-lib.aar` APK build; wire `GodotBridgeService` ↔ LiveKit DataChannel ↔ `AIBridge.gd`; complete `ZooAdventure` vertical slice. |
| **Phase 4: Puruva School & Study Material** | Curriculum & 3D School | Complete `Puruva School` world (ABC, Hindi Varnamala, Math, Shapes/Colors, Drawing); index full age-graded study material into `pgvector`. |
| **Phase 5: Lovable Calling App Upgrade** | Young/Adult AI & Games | Real AI companion in `ai_chat_screen.dart` & `ai_calling_screen.dart`; AI-hosted games (`LoveChemistry`, `SecretCrush`, `TriviaRush`); shared memory across voice + text. |
| **Phase 6: Admin Separation, Training & Scale** | Production hardening | Separate Kids vs. Calling Admin panels; fine-tune custom Hinglish model (`train_unsloth.py`); deploy remaining 3D worlds (Jungle, Space, India, Museum). |
