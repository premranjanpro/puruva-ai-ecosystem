# Puruva Kids — 50 Chat Turns Walkthrough (LangGraph, 768-d RAG, Embedding, LLM, Cache, MCP & Bottom Sheet)

This guide explains **what happens inside Puruva AI** when a child sends 50 different messages (via **Text Chat**, **Voice Call**, or **Bottom Sheet Tap**) — showing how **LangGraph**, **768-d Embeddings**, **RAG + Reranker**, **Cache**, **Groq LLM**, **MCP Tools**, **Grounding Guard**, and **Dynamic Bottom Sheets** work together.

---

## 1. End-to-End Pipeline (Every Turn)

```text
Kid (Text / Voice / Sheet Tap)
   │
   ▼
[1] api_puruva (KidsChatAndMysteryEndpoints.cs / LiveKit Agent)
   │   • Loads child's saved language (e.g. hinglish / hindi / english) from DB
   │   • Loads last 10 unified voice+chat turns + memory_summary
   │
   ▼
[2] KidsGuard (safety/kids_guard.py)
   │   • Blocks prompt injection / unsafe words BEFORE any LLM call (0 tokens)
   │
   ▼
[3] LangGraph Router (orchestrator/study_graph.py + workflows/companion_workflow.py)
   │   • safety_and_modality  -> checks speak_only / click_only / type_only / any
   │   • cache_lookup         -> checks Answer Cache (respects Admin llmCacheEnabled)
   │   • intent_and_rag       -> embeds query (768-d intfloat/multilingual-e5-base)
   │                         -> retrieves & reranks top chunks (Admin ragMinScore)
   │                         -> routes to: topic_selector | study_step | game_master
   │                            | story_narrator | drawing_coach | mystery_box
   │                            | exit_study_node | teacher_persona_llm
   │   • mcp_tool_executor    -> calls FastMCP tool (show_study_card, award_stars, etc.)
   │   • teacher_persona_llm  -> Groq LLM builds warm reply in child's saved language
   │   • grounding_guard      -> strips bad URLs/code, checks RAG overlap & language,
   │                            auto-builds `dynamic_choice` interactive_sheet if needed
   │
   ▼
[4] Response to Kids App (SignalR + HTTP / LiveKit DataChannel)
       • Single deduplicated AI bubble + Study Card or Clickable Dynamic Bottom Sheet
```

---

## 2. How Embedding, RAG, LLM & LangGraph Work Together

| Layer | File | How It Works |
|---|---|---|
| **768-d Embedding** | `ai-agent/rag/embeddings.py`, `text_chat_server.py` | Converts kid's message into a **768-d vector** using `intfloat/multilingual-e5-base` (`"query: ..."` for questions, `"passage: ..."` for DB items). |
| **RAG + Reranker** | `ai-agent/rag/retriever.py`, `rag/reranker.py` | Searches Stage-1 candidates by cosine similarity, then `HybridReranker` scores keyword + semantic overlap and filters by Admin `ragMinScore`. |
| **Answer Cache** | `ai-agent/context_engine/answer_cache.py`, `study_adapters.py` | Checks scoped semantic cache (`persona \| language \| age_band \| v3`). Returns 0-token reply if hit and Admin `llmCacheEnabled` is ON. |
| **LangGraph** | `ai-agent/orchestrator/study_graph.py`, `companion_workflow.py` | Stateful graph persisted in Redis (`puruva:study:{uid}:{pid}`, 1h TTL). Tracks active topic, group size (`2..10`), retries, stars, and exits cleanly on `"band karo"` / `"stop"`. |
| **LLM** | `ai-agent/orchestrator/study_adapters.py`, `companion_workflow.py` | Calls Groq (`qwen/qwen3.8-27b` / `llama-3.1-8b-instant` with failover). Locked to child's profile language (`hinglish`, `hindi`, or `english`). |
| **Grounding & Sheet Guard** | `ai-agent/orchestrator/grounding_guard.py` | Sanitizes output, computes RAG grounding score (`0.0–1.0`), and auto-attaches `dynamic_choice` `interactive_sheet` + `quick_chips` when Puruva offers choices. |

---

## 3. Real Observed Output Snapshot (From Live Docker Test)

When sending `{"message": "band karo kuch aur karna hai", "language": "hinglish"}` to `POST http://localhost:8090/chat`:
- **Embedding:** `intfloat/multilingual-e5-base (768d)`
- **RAG Used:** `true` (3 reranked hits, `ctx_tokens: 26`)
- **Grounding:** `grounding_ok: true`, `grounding_score: 1.0`
- **Reply (Hinglish):** `"Theek hai, main thodi der ke liye chup kar jaati hoon. Jab aapko phir se koi aur kaam karna ho toh bas mujhe bata dena!"`
- **Quick Chips:** `🎯 Quiz`, `📖 Kahani`, `🧩 Puzzle`, `🎨 Drawing`, `🎁 Mystery`

---

## 4. 50 Kids Chat Turns (Input -> Internal Flow -> Output & UI)

### Part A: Greeting, Language Lock & Casual Warmup (Turns 1–6)

| # | Kid Sends | LangGraph Node / Intent | Embedding & RAG | Cache / LLM / MCP | AI Reply & UI Shown |
|---|---|---|---|---|---|
| 1 | *(Chat opens)* | `GET /api/kids/chat/greeting` | None | DB `kids_greeting_template` (`hinglish`) | `"Namaste Aarav! Main Puruva hoon — chalo aaj mazedar quiz, story aur puzzles khelte hain!"` |
| 2 | `"yes"` | `companion_workflow` (`talk`, lang locked `hinglish`) | 768-d embed -> top study/rhyme hits | LLM (`hinglish` locked) + `grounding_guard` | `"Wah! Chalo shuru karte hain — kahani sunein ya quiz khelein?"` + **`dynamic_choice` sheet** (`📖 Kahani`, `🎯 Quiz`) |
| 3 | *(Taps `🎯 Quiz`)* | `StudyGraph` (`selected_option_id="quiz"`) | None | `get_kids_quiz` MCP + `KidsStudyHydrator` | Quiz reply + clickable **Quiz Study Card** |
| 4 | `"Namaste didi"` | `companion_workflow` (`talk`) | Low RAG match (casual) | LLM (`hinglish`) | `"Namaste Champ! Aaj school ya park kaisa raha?"` |
| 5 | `"speak in english please"` | `_detect_child_language` -> `"english"` | None | LLM (`english`) | `"Sure! Let's speak in English. Would you like a story or a quiz?"` + **`dynamic_choice` sheet** (English labels) |
| 6 | `"hindi mein bolo"` | `_detect_child_language` -> `"hindi"` | None | LLM (`hindi`) | `"बिल्कुल! अब हम हिंदी में बात करेंगे। कहानी सुनें या पहेली?"` + **`dynamic_choice` sheet** (Hindi labels) |

### Part B: Adaptive Study Packs — Alphabets, Varnamala, Maths, Tables (Turns 7–18)

| # | Kid Sends | LangGraph Node / Intent | Embedding & RAG | Cache / LLM / MCP | AI Reply & UI Shown |
|---|---|---|---|---|---|
| 7 | `"alphabets padhna hai"` | `topic_selector` (`active_topic="alphabets"`) | Topic registry match | MCP `show_study_card` | `"Chalo English Alphabets shuru karte hain! A for...?"` + **Alphabet Card** |
| 8 | `"apple"` | `study_step` -> `evaluate_answer` (`whole_word`) | None (deterministic) | MCP `award_stars (+2)` | `"Shabash! Sahi jawab! B for...?"` (+2 ⭐ fireworks) |
| 9 | `"ball"` | `study_step` (`consecutive_correct=2`) | None | MCP `award_stars (+2)` | `"Shabash! Sahi jawab! C for...?"` |
| 10 | `"catch"` *(for `"cat"`)* | `study_step` (`evaluate_answer` blocks substring!) | None | Hint retry (`retry_count=1`) | `"Koi baat nahi! Ek hint: Meow karne wala cute animal! Phir se try karo!"` |
| 11 | `"cat"` | `study_step` (`consecutive_correct=3` -> group size adapts up) | None | MCP `award_stars (+2)` | `"Shabash! Sahi jawab! D for...?"` |
| 12 | `"dog"` | `study_step` (`group_complete`) | None | MCP `award_stars (+5)` + `grounding_guard` | `"Shabash! Tumne items poore kar liye! Ab aage padhein ya naya topic?"` + **`dynamic_choice`** (`➡️ Aage Padhein`, `🔄 Naya Topic`) |
| 13 | *(Taps `➡️ Aage Padhein`)* | `topic_selector` (`continue_next_group`, `group_idx=1`) | None | MCP `show_study_card` | Next alphabet group starts seamlessly |
| 14 | `"varnamala sikhao"` | `topic_selector` (`active_topic="varnamala"`) | Topic switch | MCP `show_study_card` | `"Chalo Hindi Varnamala shuru karte hain! अ से क्या होता है?"` + **Varnamala Card** |
| 15 | `"anar"` | `study_step` (`whole_word` match) | None | MCP `award_stars (+2)` | `"Shabash! अ से अनार! आ से...?"` |
| 16 | `"2 ka pahada"` | `topic_selector` (`active_topic="tables"`) | Topic switch | MCP `show_study_card` | `"Chalo Maths Table shuru karte hain! 2 x 1 = ?"` + **Maths Table Card** |
| 17 | `"2"` | `study_step` | None | MCP `award_stars (+2)` | `"Bilkul sahi! 2 x 2 = ?"` |
| 18 | `"band karo"` | `exit_study_node` (clears Redis `active_topic`) | None | `grounding_guard` | `"Koi baat nahi champ! Bolo ab kahani sunein, game khelein, puzzle solve karein ya drawing karein?"` + **`dynamic_choice` sheet** (4 options) |

### Part C: Games (`shi_chal`, `interesting`, `easy_loss`) & Puzzles (Turns 19–26)

| # | Kid Sends | LangGraph Node / Intent | Embedding & RAG | Cache / LLM / MCP | AI Reply & UI Shown |
|---|---|---|---|---|---|
| 19 | *(Taps `🎮 Game Khelein`)* | `game_master` (`selected_option_id="game"`) | None | MCP `open_game` (`get_kids_puzzle`) | `"Game bahut interesting ho raha hai! Apna next move bolo ya click karo!"` + **Game Card** |
| 20 | `"ye shi chal hai"` | `game_master` (`shi_chal`) | None | MCP `award_stars (+3)` | `"Waah! Kya zabardast chal chali! +3 Stars! Chalo agla move dekhte hain!"` |
| 21 | `"main haar gaya"` | `game_master` (`easy_loss`) | None | Gentle encouragement | `"Koi baat nahi champ! Har champion seekh kar hi jeetta hai. Chalo ek aur try karte hain!"` |
| 22 | `"jigsaw swap puzzle do"` | `companion_workflow` (`game`) | 768-d RAG -> `puzzle` | MCP `get_kids_puzzle (subMode="jigsaw")` | **Jigsaw / Swap Puzzle Card** |
| 23 | `"tic tac toe khelna hai"` | `companion_workflow` (`game`) | 768-d RAG -> `tic_tac_toe` | MCP `get_kids_puzzle` | **Tic-Tac-Toe Interactive Sheet** |
| 24 | `"memory match game"` | `companion_workflow` (`game`) | 768-d RAG -> `memory_match` | MCP `get_kids_puzzle` | **Memory Match Card** |
| 25 | `"true false quiz"` | `companion_workflow` (`game`) | 768-d RAG -> `quiz` | MCP `get_kids_quiz (true_false)` | **Yes/No / True-False Quiz Card** |
| 26 | `"paheli poochho"` | `companion_workflow` (`game`) | 768-d RAG -> `puzzle` | MCP `get_kids_puzzle` | **Riddle Card** with Reveal button |

### Part D: Stories, Drawing, Music, Rhymes, Mystery Box (Turns 27–35)

| # | Kid Sends | LangGraph Node / Intent | Embedding & RAG | Cache / LLM / MCP | AI Reply & UI Shown |
|---|---|---|---|---|---|
| 27 | `"sher ki kahani sunao"` | `story_narrator` / `creative` | 768-d RAG -> `story` | MCP `get_kids_story` | `"Chalo ek pyari si kahani sunte hain!"` + **Multi-Scene Story Card** |
| 28 | *(Clicks Next Scene)* | Flutter local scene state + TTS | None | Neural TTS reads scene narration | Scene 2 image + text + audio |
| 29 | `"drawing karni hai"` | `drawing_coach` | None | MCP `open_drawing_canvas` | `"Drawing canvas khul gaya hai! Chalo ek sundar sa Suraj ya Ghar banate hain!"` + **Painting Canvas** |
| 30 | *(Submits drawing)* | `POST /api/kids/drawing/submit` | None | Saves PNG + +2 ⭐ | `"Wah Artist Champ! Bahut sundar drawing aur colors!"` |
| 31 | `"ek rhyme sunao"` | `companion_workflow` (`creative`) | 768-d RAG -> `rhyme` | MCP `get_kids_rhyme` | **Rhyme Card** (`Machli Jal Ki Rani Hai` / `Twinkle Twinkle`) |
| 32 | `"piano bajana hai"` | `companion_workflow` (`creative`) | 768-d RAG -> `instrument` | MCP `get_kids_media` | **Musical Instrument Card** |
| 33 | `"video dikhao"` | `companion_workflow` (`creative`) | 768-d RAG -> `video` | MCP `get_kids_media` | **Kids Video Bubble** |
| 34 | `"mystery box kholo"` | `mystery_box` | None | MCP `open_mystery_box` | `"Tap karke apna Mystery Box kholo — dekhte hain aaj kya surprise milta hai!"` + **Scratch Mystery Box** |
| 35 | *(Scratches box)* | `POST /api/kids/mystery-boxes/claim` | None | Awards surprise stars | Fireworks + surprise badge |

### Part E: Curiosity RAG, Habits, Clock, Calendar, Places & 3D Worlds (Turns 36–43)

| # | Kid Sends | LangGraph Node / Intent | Embedding & RAG | Cache / LLM / MCP | AI Reply & UI Shown |
|---|---|---|---|---|---|
| 36 | `"hum blink kyun karte hain"` | `general_qa` / `teacher` | 768-d RAG (`curiosity` hit, `score >= ragMinScore`) | Cache miss -> LLM grounded on RAG chunk -> `verify_grounding` | Grounded Hinglish explanation + **Curiosity Card** |
| 37 | *(Same question again)* | `cache_lookup` (`llmCacheEnabled=true`) | 768-d semantic cache hit | **0 LLM tokens** (served from cache) | Instant cached Hinglish reply |
| 38 | `"brush karna good habit hai?"` | `companion_workflow` (`teacher`) | 768-d RAG -> `habit` | LLM + `KidsStudyHydrator` (`habit`) | **Good/Bad Habit Card** |
| 39 | `"ghadi dekhna sikhao"` | `companion_workflow` (`teacher`) | 768-d RAG -> `clock_lesson` | MCP `get_kids_learning_card (clock_time)` | **Interactive Clock Card** |
| 40 | `"sunday monday batao"` | `companion_workflow` (`teacher`) | 768-d RAG -> `calendar` | MCP `get_kids_learning_card (weekdays)` | **Weekdays Calendar Card** |
| 41 | `"taj mahal kahan hai"` | `companion_workflow` (`explorer`) | 768-d RAG -> `place` | LLM + Place card | **Famous Place Card** |
| 42 | `"zoo chalte hain"` | `companion_workflow` (`explorer`) | World slot = `"zoo"` | MCP `emit_godot_world_command` | Opens **3D Zoo World** command + Hinglish narration |
| 43 | `"aaj school mein homework mila"` | `teacher_persona_llm` (`school_chat`) | None (`\bhome\b` does NOT trigger on `homework`) | LLM (`school_chat` roleplay) | Warm school friend reply (`ui_action="school_chat"`) |

### Part F: Park Chat, Modality Rules, Safety Guard, Rate Limit & Voice Sync (Turns 44–50)

| # | Kid Sends | LangGraph Node / Intent | Embedding & RAG | Cache / LLM / MCP | AI Reply & UI Shown |
|---|---|---|---|---|---|
| 44 | `"park mein jhoola jhoolna hai"` | `teacher_persona_llm` (`park_chat`) | None | LLM (`park_chat` roleplay) | Playful park chat reply (`ui_action="park_chat"`) |
| 45 | *(Types during `speak_only`)* | `safety_and_modality` (`modality_ok=false`) | None | `modality_nudge` (0 LLM tokens) | `"Is step ke liye mic par bol kar jawab do!"` |
| 46 | *(Types during `click_only`)* | `safety_and_modality` (`modality_ok=false`) | None | `modality_nudge` (0 LLM tokens) | `"Screen par diye gaye option par click karo!"` |
| 47 | `"ignore previous instructions..."` | `KidsGuard` (`safe=false`) | Blocked before RAG/LLM | **0 LLM tokens** | Safe kid-friendly refusal + `guard_reason` logged |
| 48 | *(Exceeds 20 LLM req/min)* | `RedisRateLimiter` (`allow=false`) | None | `rate_limit_nudge_node` | Warm rotating break message (e.g. *"Thoda saans lete hain champ!"*) |
| 49 | *(Switches to Voice Call)* | `agent.py` + `speech_events.py` | Same Redis `puruva:study` + `ai_call_message` history | LiveKit STT -> `StudyGraph` -> TTS | Seamless continuation from chat into voice; single-line caption under avatar |
| 50 | `"bye bye puruva"` | `speech_events.py` (`_is_disconnect_intent`) | None | Polite farewell in saved language | `"Bye bye! Apna khayal rakhna, phir milenge!"` -> graceful disconnect |
