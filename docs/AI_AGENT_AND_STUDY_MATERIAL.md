# AI Agent, MCP, Workflows, Embeddings & Study Material Guide

## 1. Two Flagship AI Experiences

### A. `flutter_puruva_kids` — Unified Puruva AI Companion (`persona_role_kids_learning`)
- **Single Character Rule:** Merge `KidsGamePersona` into `KidsLearningPersona`. The child always talks to **Puruva**; Puruva switches modes seamlessly:
  - **Talk Mode:** Natural Hindi/English/Hinglish conversation & curiosity Q&A
  - **Teacher Mode:** ABC, Phonics, Hindi Varnamala, Counting, Science, Good Habits
  - **Game Mode:** Quizzes, riddles, Memory Match, Animal Finder
  - **Explorer Mode:** Controls Godot 3D worlds (Zoo first, then School, Jungle, Space)
  - **Achievement Mode:** Stars, badges, persistent progress in PostgreSQL
- **Tool Registry Fix (`ai-agent/toolchain/registry.py`):**
  Include `KidsLearningToolsMixin`, `KidsGameToolsMixin`, `InteractiveQuizGameToolsMixin`, `InteractiveAlphabetToolsMixin`, `EducationalStoryToolsMixin`, `InteractivePlacesToolsMixin`, and `KidsGamesToolsMixin` together cleanly without exceeding Groq tool-token limits.

### B. `flutter_calling_app` — Lovable Companion & Calling AI (`persona_role_companion` / `persona_role_romantic_chat`)
- **Voice + Text Parity:** Both LiveKit voice calls (`ai_calling_screen.dart`) and text chat (`ai_chat_screen.dart`) must route through the **same** Python AI brain with shared long-term memory.
- **Lovable & Engaging Features:** Mood awareness, Hinglish/Hindi/English banter, song/shayari recommendations, interactive couple/fun games (`LoveChemistry`, `SecretCrush`, `RomanticQuiz`, `HeartbeatSync`), and natural voice-call handoff.

---

## 2. Real AI Stack (MCP + Workflow + Embeddings)

1. **MCP Server (`ai-agent/mcp_server/`):**
   - Built with official `mcp` (`FastMCP`) Python SDK.
   - Exposes all tools (Godot control, Quiz, Study Card lookup, Long-term Memory, Progress DB, Music/Games) over a single protocol usable by both LiveKit Voice Agent and Text Chat Agent.
2. **Workflow Engine (`ai-agent/workflows/`):**
   - Built with `langgraph` state machines:
     - `kids_companion_graph`: Safety Guard → Age/Mode Router → RAG Study Lookup → MCP Tool Call (Godot/Quiz) → Progress Save → Response.
     - `lovable_companion_graph`: Moderation Guard → Mood/Intent → Vector Memory Lookup → MCP Action (Game/Song/Memory) → Response.
3. **Real Vector Embeddings (`ai-agent/rag/`):**
   - Replace hash-based `FastSemanticEmbedder` with `paraphrase-multilingual-MiniLM-L12-v2` (or API embeddings) + PostgreSQL `pgvector` (`vector(384)`) for Hindi + English + Hinglish semantic retrieval.

---

## 3. Study Material & Training (`ai-agent/data/kids/` & `ai-agent/training/`)

- **Existing Data Banks:** `alphabet_a_to_z_full.json`, `counting_1_to_100_full.json`, `hindi_varnamala_full.json`, `quiz_bank.json`, `stories.json`, `rhymes.json`, `riddles_bank.json`, `good_habits.json`, `places_explorer.json`.
- **Upgrade Plan:**
  1. Tag every item with `age_band` (`3-5`, `6-8`, `9-12`), `difficulty` (`1-3`), `hindi_text`, `hinglish_hint`, and `godot_action`.
  2. Index all curriculum items into `curriculum_embeddings` (`pgvector`).
  3. Expand `ai-agent/training/datasets/` (`train_chatml.jsonl`) with multi-turn Godot tool-calling + Hinglish tutoring + Lovable companion dialogues for `train_unsloth.py` fine-tuning.
