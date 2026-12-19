# LangGraph Unified Study & Conversation Architecture Plan

## 1. Goal
Build a **decoupled, scalable, and channel-agnostic** `LangGraph` (`StateGraph`) orchestration layer for Puruva AI that powers:
- **Voice AI** (`ai-agent/agent.py` via LiveKit)
- **Text AI** (`ai-agent/text_chat_server.py` via FastAPI `/api/ai/text-chat`)
- **768-d Multilingual RAG** (`intfloat/multilingual-e5-base` via `rag/vector_service.py`)
- **LLM** (Groq / configured provider)
- **Adaptive Continuous Study Groups (2–10 items)** (Alphabets, Varnamala/Swar/Vyanjan, Maths, Tables, General) — dynamically adjusted to the child's pace, accuracy, and engagement

---

## 2. What Gets Bypassed / Replaced
1. **Duplicate Voice vs. Text Logic:** Separate `if/else` routing and prompt-building in `agent.py` and `text_chat_server.py` are bypassed; both channels call the exact same `StudyGraph.ainvoke(...)`.
2. **Hardcoded Subject `if/else` Chains:** Subject-specific logic is replaced by a data-driven `StudyPackRegistry` (JSON/DB-backed).
3. **Brittle Linear Turn Handling:** Ad-hoc retry counters and manual state flags are replaced by explicit graph nodes and conditional edges (`Sahi Jawab` / `Galat Jawab` / `5-Item Group Complete`).

---

## 3. Decoupled Architecture (Zero Tight Coupling)

```text
[Voice: agent.py] ──┐
                    ├──► [ChannelAdapter] ──► [LangGraph: StudyGraph]
[Text: text_chat] ──┘                              │
                         ┌─────────────────────────┼─────────────────────────┐
                         ▼                         ▼                         ▼
                [StudyPackRegistry]          [RagAdapter]              [LlmAdapter]
             (Alphabets, Vyanjan,       (768-d E5-Base Vector       (Groq / Provider
              Maths, Tables, GK)         Search + Memory)            Pool)
```

### Key Decoupled Interfaces
1. **`StudyPackRegistry` (`orchestrator/study_packs.py`)**
   - Loads topic packs (`alphabets`, `vyanjan`, `swar`, `maths`, `table_2`..`table_10`, etc.) from JSON/DB.
   - Splits items into **adaptive groups** (`min_group_size = 2`, `default_group_size = 5`, `max_group_size = 10`) based on child performance and engagement.
   - Adding a new subject requires **zero graph code changes**.
2. **`RagAdapter` (`rag/vector_service.py`)**
   - Fetches 768-d `intfloat/multilingual-e5-base` context for curriculum/general Q&A.
   - Graph depends only on an async `retrieve(query, topic)` interface.
3. **`LlmAdapter`**
   - Wraps Groq/LLM calls behind a single `generate(messages, max_tokens, channel)` interface.
4. **`StateStore` (Redis / In-Memory)**
   - Persists `StudyAgentState` per `session_id` so voice interrupts or text-to-voice switches preserve exact progress.
5. **`ChannelAdapter`**
   - `voice`: formats concise, TTS-friendly responses + emotion/UI events.
   - `text`: formats rich markdown/cards + karaoke/UI actions.

---

## 4. LangGraph `StateGraph` Flow

### State (`StudyAgentState`)
- `session_id`, `user_id`, `channel` (`"voice"` | `"text"`), `user_message`
- `active_topic`, `current_group_index`, `item_index_in_group`, `target_group_size` (adaptive: `2..10`), `retry_count` (`0..2`)
- `consecutive_correct`, `consecutive_wrong`, `engagement_score` (used to decide whether to keep the child on the same topic or offer a topic switch)
- `awaiting_topic_choice` (`bool`), `rag_context`, `evaluation_result`, `response_text`, `ui_action`

### Nodes & Conditional Edges
1. **`safety_and_intent_node`**: Checks kids safety and detects intent (`study_turn`, `topic_switch`, `continue_next_group`, `general_qa`).
2. **`topic_selector_node`**: Handles switching to Alphabets, Varnamala/Vyanjan, Maths, Tables, or continuing the next 5-item group.
3. **`rag_and_memory_node`**: Queries 768-d RAG when needed for curriculum explanations or general questions.
4. **`study_evaluator_node`**:
   - **Sahi Jawab:** Praise + Star (`ui_action: celebrate`) + `item_index_in_group += 1`, `consecutive_correct += 1`, `consecutive_wrong = 0`.
     - **Smart Pacing:** If the child is doing great and engaged, `target_group_size` can dynamically scale up (e.g., 5 → 8 or 10).
     - If `item_index_in_group < target_group_size`: advance to next item in the same group.
     - If `item_index_in_group >= target_group_size`: set `awaiting_topic_choice = True` and ask: *"Shabash! Aage aur padhein ya koi aur topic (Alphabets, Varnamala, Maths, Table)?"*
   - **Galat Jawab:** `retry_count += 1`, `consecutive_wrong += 1`, `consecutive_correct = 0`.
     - If `retry_count < 2`: give a gentle hint and retry the same item.
     - If `retry_count >= 2`: kindly show the answer, reset `retry_count = 0`, and move to the next item.
     - **Smart Fatigue/Struggle Check:** If `consecutive_wrong >= 2` or the child seems bored/hesitant, shrink `target_group_size` (e.g., wrap up at 2–3 items) and gently offer to switch to an easier/fun topic.
5. **`llm_response_node`**: Generates the final response using `LlmAdapter`, tailored for `voice` or `text`.

---

## 5. Phased Implementation
- **Phase 1:** `StudyPackRegistry` + `StudyAgentState` + `StudyGraph` (`orchestrator/study_graph.py`) + unit tests.
- **Phase 2:** Wire `text_chat_server.py` (`/api/ai/text-chat`) to `StudyGraph`.
- **Phase 3:** Wire `agent.py` (LiveKit voice turns) to `StudyGraph` + `ChannelAdapter` (`voice`).

---

## 6. Next-Level Plan: Universal Multi-Activity, Dynamic LLM & Roleplay Chat

To support **all** study material types, **out-of-curriculum dynamic Q&A**, and **everyday kids chat** (`school_chat`, `park_chat`, `simple_chat`) without tight coupling:

### A. Pluggable `ActivityHandler` Strategy (11 Material Types)
Each `StudyItem` carries an `activity_type` and `media_payload`:
- **Interactive Evaluation:** `quiz`, `puzzle`, `swap` (match/reorder), `yes_no`, `good_bad_habit`, `simple_question` → evaluated by `ActivityHandler.evaluate(user_input, item)` with tailored hints & `ui_action` (`celebrate`, `hint`, `swap_board`).
- **Creative & Media:** `story`, `video`, `drawing`, `music`, `rhymes` → `ActivityHandler.present(item)` emits structured `ui_action` (`play_video`, `open_drawing_canvas`, `play_rhyme`, `story_card`) while keeping voice narration in sync.

### B. 3-Mode Smart Intent Router
```text
[safety_and_intent_node]
   ├── Mode 1: study_pack       ──► StudyPackRegistry + ActivityHandler (2–10 adaptive items)
   ├── Mode 2: dynamic_rag_llm  ──► 768-d RAG + Groq LLM (out-of-study-material questions,
   │                                presented as a kid-friendly card + short voice answer)
   └── Mode 3: casual_roleplay  ──► Persona-driven chat (school_chat, park_chat, simple_chat)
                                    with natural, warm follow-ups
```

### C. Seamless Switching
- A child in `park_chat` can say *"Chalo ab puzzle khelte hain"* → switches cleanly to `study_pack` (`puzzle`).
- A child in `quiz` can ask *"Dinosaur kaise hote the?"* → `dynamic_rag_llm` answers it, then offers to resume the quiz or keep chatting.

---

## 7. Gap Analysis & Next-Gen Multi-Node Architecture (Teacher + Game Master)

### A. Gaps Found in Current `StudyGraph` (`v1`)
1. **Single Evaluator Bottleneck:** Currently `study_evaluator` handles everything with simple keyword matching; `game`, `story`, `drawing`, `mystery_box`, and `quiz` do not have dedicated nodes or post-completion continuation edges.
2. **No Game Emotion & Pacing States:** Missing distinct teacher reactions for *good move* (`shi_chal`), *exciting/close move* (`game_interesting`), and *easy loss* (`easy_loss` — warm, non-irritating encouragement).
3. **No Input Modality Control (`input_mode`):** Cannot enforce `speak_only` ("bolo hi"), `type_only` ("likho hi"), `click_only` ("click hi karo"), or `any` (`speak | type | click`) per study step.
4. **Missing Explicit Layer Boundaries:** Cache, 768-d Embeddings/RAG, MCP/Tool Calling, and LLM calls need explicit, non-overlapping responsibilities in the graph.

### B. Dedicated Nodes & Conditional Edges (`v2` Graph)
```text
[START]
   │
   ▼
1. safety_and_modality_node
   ├─ (unsafe) ──────────────────────► safe_redirect_node ──► [END]
   ├─ (wrong input_mode, e.g. typed when speak_only)
   │                                 ► modality_nudge_node ─► [END]
   └─ (valid)
         │
         ▼
2. cache_lookup_node  (Redis + ai_answer_cache / kids_user_study_cache)
   ├─ (cache_hit) ───────────────────► channel_format_node ─► [END]  (0 LLM tokens)
   └─ (cache_miss)
         │
         ▼
3. intent_and_rag_node  (768-d multilingual-e5-base + pgvector HNSW + Hybrid Rerank)
   ├─ "game"        ──► game_master_node   (shi_chal / interesting / easy_loss)
   ├─ "story"       ──► story_narrator_node (scene-by-scene + karaoke + moral)
   ├─ "drawing"     ──► drawing_coach_node  (canvas tool + step-by-step praise)
   ├─ "mystery_box" ──► mystery_box_node    (suspense + reveal + star reward tool)
   ├─ "study_pack"  ──► study_step_node     (quiz/puzzle/swap/yes_no/habit/rhymes/video)
   └─ "chat_or_qa"  ──► teacher_llm_node    (school_chat / park_chat / dynamic Q&A)
         │
         ▼
4. mcp_tool_executor_node  (executes UI/App tools: show_card, award_stars, open_canvas, play_video)
         │
         ▼
5. teacher_persona_llm_node  (Groq LLM: warm, non-irritating kids teacher tone + next-step prompt)
         │
         ▼
6. continuation_edge  (loops back to next step / adaptive group 2..10 / topic switch)
   └─► [END]
```

### C. Exact Role of Each Layer
| Layer | Where It Runs | Responsibility |
|---|---|---|
| **Caching** | `cache_lookup_node` | Instant hit from `kids_user_study_cache` / `ai_answer_cache` (0 LLM tokens). |
| **Embeddings & RAG** | `intent_and_rag_node` | `intfloat/multilingual-e5-base` (768-d) cosine search + `HybridReranker` for curriculum & out-of-syllabus Q&A. |
| **Orchestrator** | `LangGraph StateGraph` | Routes between dedicated material nodes (`game`, `story`, `drawing`, `mystery_box`, `study_pack`, `chat`), enforces `input_mode` (`speak_only`, `type_only`, `click_only`, `any`), and manages adaptive `2–10` step loops. |
| **MCP & Tool Calling** | `mcp_tool_executor_node` | Fires structured app actions (`open_game`, `open_drawing_canvas`, `show_study_card`, `award_stars`, `play_video`) and syncs current step state. |
| **LLM (Groq)** | `teacher_persona_llm_node` | Generates warm, non-irritating kids-teacher responses for game moves, stories, and dynamic Q&A. |
