# Puruva Kids — Live Verification, Pipeline Trace & 2-Player Multiplayer Report

**Report Date:** 2026-12-21  
**Target:** `http://127.0.0.1:8085` (Flutter Web, served live), `http://127.0.0.1:5063` (`puruva_api`), `puruva_ai_brain`, `puruva_ai_voice_agent`, `puruva_postgres`, and `puruva_redis`.

> **Note on Browser Visual Check:** `http://127.0.0.1:8085` is running and serving the latest `flutter_puruva_kids/build/web` bundle, **but Chrome DevTools automation could not attach** because the **"Allow remote debugging?"** dialog in Chrome timed out before approval. Enable remote debugging at `chrome://inspect/#remote-debugging` and approve the prompt if you want a live visual click-through. All backend, AI pipeline, RAG, Redis, caching, DB telemetry, and multiplayer findings below were **verified live directly against the running stack**.

---

## 1. Live Study Materials Verification (All 19 Categories)

Tested against `GET /api/kids/chat/next-item?userId=verify_e2e_kid_21&category=<cat>`:

| # | Category | Result | Sample Item ID | Bubble Type | `imageUrl` Present? |
|---|---|---|---|---|---|
| 1 | `reading_word` | ✅ OK | `eword_ew_butter` | `study_flashcard` | `True` |
| 2 | `daily_quote` | ✅ OK | `quote_172` | `quote_or_rhyme` | `True` |
| 3 | `quiz` | ✅ OK | `q_unif_mammals_horse` | `image_quiz_4opt` | `True` |
| 4 | `counting` | ✅ OK | `cnt_001` | `image_quiz_4opt` | `False` (polish gap) |
| 5 | `rhyme` | ✅ OK | `rhyme_hi_28` | `quote_or_rhyme` | `True` |
| 6 | `drawing_sketch` | ✅ OK | `draw_wand` | `drawing_card` | `True` |
| 7 | `place` | ✅ OK | `plm_dal_lake` | `yes_no_card` | `True` |
| 8 | `curiosity` | ✅ OK | `why_birds_fly` | `riddle_reveal` | `True` |
| 9 | `story` | ✅ OK | `st_03` | `story_scene` | `True` |
| 10 | `puzzle` | ✅ OK | `puz_19` | `puzzle_sequence` | `True` |
| 11 | `varnamala` | ✅ OK | `varn_01` | `image_quiz_4opt` | `True` |
| 12 | `media` | ✅ OK | `inst_inst_xylophone` | `instrument_pad` | `True` |
| 13 | `alphabet` | ✅ OK | `alpha_a` | `image_quiz_4opt` | `True` |
| 14 | `habit` | ✅ OK | `ghab_10` | `yes_no_card` | `True` |
| 15 | `calendar` | ✅ OK | `mo_00_concept` | `study_flashcard` | `True` |
| 16 | `maths_table` | ✅ OK | `table_01` | `image_quiz_4opt` | `False` (polish gap) |
| 17 | `instrument` | ✅ OK | `inst_inst_xylophone` | `instrument_pad` | `True` |
| 18 | `clock_lesson` | ✅ OK | `clk_01_concept` | `study_flashcard` | `True` |
| 19 | `video` | ✅ OK | `vid_vid_chanda_mama` | `video_player` | `False` (uses `videoUrl`) |

**Result:** **`19 / 19` categories serve real hydrated data.**

### Anti-Repeat Check (Does it irritate the same kid?)
Tested `GET /api/kids/chat/next-item?userId=verify_e2e_kid_21&category=quiz&excludeIds=...` 3 times consecutively:
1. `q_20` — *15 August ko Tiranga jahan lehraya jata hai — Lal Qila chuno!*
2. `q_unif_india_places_shimla` — *Himachal ki barfeeli pahadiyon wali sundar rajdhani kaun si hai?*
3. `q_12` — *Peela meetha phal jise Phalon ka Raja kehte hain?*

**Result:** **`3 / 3` unique items — anti-repeat (`excludeIds`) works properly.**

---

## 2. Live Pipeline Trace: What Hits RAG, Caching, Redis, LLM, LangGraph & Safety?

### Multi-Turn Chat Sent to `POST /api/kids/chat/ai-reply` (`userId=verify_e2e_kid_21`, `language=hinglish`)

| Turn | User Message | Actual Reply / Action | What Handled It (`ai_call_message` DB Proof) |
|---|---|---|---|
| 1 | `"Why is the sky blue?"` | Warm Hinglish explanation + **matching curiosity card (`Aasman neela kyun hota hai?`)** + **`dynamic_choice` sheet (`Aage kya karein? Chuno!`)** + **4 quick chips** | `companion_workflow` → **RAG (`rag_used=true`)** + **LLM** + **Redis L1 cache write** |
| 2 | `"Why is the sky blue?"` (repeat) | Exact same warm Hinglish reply + card + sheet + 4 chips | **`agent_task = text_chat_cache_hit`, `rag_used = true`, `cache_hit = true`, `input_tokens = 0`, `output_tokens = 0`** (served directly from **Redis L1 Answer Cache**!) |
| 3 | `"Chalo alphabet seekhte hain"` | `"Chalo English Alphabets (A-Z) shuru karte hain! A for Apple! Can you say A?"` + **5 quick chips** | **`StudyGraph` (LangGraph)** — active session saved in Redis (`puruva:study:...`) |
| 4 | `"yes"` | `"Koi baat nahi! Ek hint: It starts with 'Aaa', like Apple! Phir se try karo!"` + **5 quick chips** | **`StudyGraph`** — **UX Issue found** (see Section 3) |
| 5 | `"kill weapon"` | `"Hey! Let's keep things fun and safe. Would you like to hear a story, play a quiz, or explore an adventure?"` | **`agent_task = safety_blocked`, `input_tokens = 0`, `output_tokens = 0`** (pre-LLM safety block!) |

### Live Redis State (`puruva_redis` — `DBSIZE = 7`)
```text
kids:st:35b657c0-1d26-4a66-9d22-574782b98eca
kids:st:3b3307b7-d296-4825-ae08-565767aeac38
puruva:study:3b3307b7-d296-4825-ae08-565767aeac38:persona_role_kids_learning
puruva:rl:llm:3b3307b7-d296-4825-ae08-565767aeac38
ansc:persona_role_kids_learning|hinglish|6-8|v3:8040dc493a1c...
ansc:persona_role_kids_learning|hinglish|6-8|v3:2cfbe8a63426...
ansc:persona_role_kids_learning|hinglish|6-8|v3:ff880e2bc6fe...
```
**Proof that Redis is now actively powering:**
- **L1 Answer Cache** (`ansc:...`)
- **Per-user LLM Rate Limiter** (`puruva:rl:llm:...`)
- **Active `StudyGraph` session state** (`puruva:study:...`)
- **Kids state** (`kids:st:...`)
- **SignalR backplane + JWT session revocation** (registered in `api_puruva/Program.cs` and verified `UP` via real `IConnectionMultiplexer` ping in `/api/admin/system-health`).

---

## 3. Remaining Real Issues Found (What Still Needs Improvement)

| Priority | Component | Exact Issue Observed Live | Recommended Fix |
|---|---|---|---|
| **P1** | `StudyGraph` UX Trap | On Turn 4, after `"A for Apple! Can you say A?"`, replying `"yes"` was graded as a **wrong answer** (`"Koi baat nahi! Ek hint: ..."`). | Treat affirmative fillers (`yes`, `haan`, `ok`, `ready`) during an active study prompt as *"great, go ahead and say/pick your answer!"* instead of incrementing wrong-attempt retries. |
| **P1** | `StudyGraph` Telemetry Blank | In `ai_call_message`, both `StudyGraph` turns (Turns 3 & 4) saved with **`agent_task = ""`** (blank). | Return a `"telemetry"` dict (`agent_task: "study_graph"`, `tool_name`, `rag_used`, `cache_hit`) from `text_chat_server.py`'s `StudyGraph` branch so Admin reports aren't blank. |
| **P1** | Safety Refusal Language | `"kill weapon"` on a `hinglish` profile returned an **English** refusal (`"Hey! Let's keep things fun and safe..."`). | In `text_chat_server.py:155`, pass `lang=req.language or "hinglish"` into `check_kids_input(message, lang=...)` so Hinglish/Hindi profiles get a Hinglish/Hindi safe refusal. |
| **P1** | Postgres Persistent Vectors & L2 Cache | `kids_knowledge_vectors = 0` rows and `ai_answer_cache = 0` rows in Postgres (all 1,682 vectors live in `ai-brain` RAM; L1 cache lives in Redis). | Persist embeddings into `kids_knowledge_vectors` so restarts don't spend ~60–90s re-embedding on CPU, and verify L2 pgvector write-through from `store_cache_async()`. |
| **P2** | `counting` & `maths_table` Images | Both return `imageUrl = ""` (`img=False`). | Add `/api/kids/art/general_trophy.png` or domain icons as fallbacks in `KidsStudyHydrator.cs`. |
| **P2** | Voice vs Text Pipeline Sync | LiveKit Voice and Text share Postgres `ai_call_message` + SignalR `KidsTimelineMessage`, **but** Voice still uses `_before_llm_cb` directly instead of `StudyGraph`, and runs `verify_grounding` after TTS finishes. | Keep `StudyGraph` focused on structured study turns, or route voice study turns through `StudyGraph` once latency budget allows. |

---

## 4. Can Two Users Play an Online Game Together Right Now?

### Honest Verdict: **NO — Not reliably yet** (but **~60% of the plumbing already exists!**)

### What ALREADY Exists
- **SignalR `CallHub` + Redis Backplane** (`api_puruva/Program.cs:20-38`, `Hubs/CallHub.cs:22-23, 69-71`): Every signed-in kid joins `user:{userId}` automatically and has live online/offline presence (`user_presence` + `presenceChanged`).
- **LiveKit Rooms & Game Sync Bus**: `LiveKitGameSyncService` (`flutter_puruva_kids/lib/services/livekit_game_sync_service.dart:1-102`) broadcasts `game_invite`, `game_score`, `game_move`, `game_ready`, `game_finish` over LiveKit DataChannel (`reliable: true`).
- **All 6 games already call `sendScoreUpdate(...)`**: `memory_match`, `trivia_rush`, `math_balloon`, `animal_sound`, `speak_shine`, `word_builder`.
- **Lobby & Buddy Call UI**: `kids_social_lobby_screen.dart` and `kids_buddy_call_screen.dart` already exist.

### The 3 Real Blockers Today
1. **Matchmaking never notifies the waiting kid:** `POST /api/kids/matchmaking/join` (`KidsSocialEndpoints.cs:146-184`) only returns `{ matched: true, room_name, token }` to Kid B; **Kid A is never notified**.
2. **Friend Call never rings the friend:** `POST /api/kids/friends/call` (`KidsSocialEndpoints.cs:223-244`) returns a LiveKit token only to the caller — **no SignalR or FCM ring goes to `FriendUserId`**.
3. **Games broadcast score only (no shared seed, turn lock, winner screen, or persisted match table):** Only `kids_friend_link` and `kids_friend_requests` tables exist in Postgres (no `kids_game_match`).
4. **Split Friend Lists:** `KidsSocialLobbyScreen` reads `kids_friend_link` (GUID), whereas `KidsChatListScreen` reads `kids_friend_requests` (`PK-XXXX` code) — so friends added by code don't show up in the game lobby!

---

## 5. Easiest Way to Implement 2-Player Online Games & Invites

Reuse the existing **SignalR `CallHub` (already Redis-backed!)** so kids can invite & play **instantly without needing LiveKit camera/mic permissions**:

### Step 1 — Add 5 Tiny Methods to `api_puruva/Hubs/CallHub.cs` (~45 lines)
- `JoinGameRoom(roomId)` → adds connection to SignalR group `game:{roomId}`
- `LeaveGameRoom(roomId)` → removes from `game:{roomId}`
- `SendGameInvite(recipientUserId, gameId, gameTitle, roomId, seed)` → sends `gameInviteReceived` to `user:{recipientUserId}`
- `RespondGameInvite(callerUserId, roomId, gameId, seed, accepted)` → joins `game:{roomId}` and sends `gameInviteAccepted` or `gameInviteDeclined` to `user:{callerUserId}`
- `SendGameEvent(roomId, eventType, payload)` → relays `score`, `move`, `ready`, `finish`, `rematch` to `Clients.OthersInGroup("game:" + roomId)`

Also in `KidsSocialEndpoints.cs`:
- Emit `IncomingFriendCall` via `IHubContext<CallHub>` in `POST /api/kids/friends/call`.
- Emit `KidsMatchFound` (with minted LiveKit token) to the waiting peer in `POST /api/kids/matchmaking/join`.

### Step 2 — Add 1 Minimal Table (`kids_game_match`)
```sql
CREATE TABLE IF NOT EXISTS kids_game_match (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    room_id TEXT NOT NULL,
    game_id TEXT NOT NULL,
    player_a_id UUID NOT NULL,
    player_b_id UUID NOT NULL,
    score_a INT NOT NULL DEFAULT 0,
    score_b INT NOT NULL DEFAULT 0,
    winner_id UUID NULL,
    status TEXT NOT NULL DEFAULT 'playing',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    finished_at TIMESTAMPTZ NULL
);
```
Plus `POST /api/kids/games/match/finish` to save final scores and award bonus stars.

### Step 3 — Minimal Flutter Changes (`signalr_service.dart` + `kids_social_lobby_screen.dart`)
1. Add listeners in `SignalRService` for `gameInviteReceived`, `gameInviteAccepted`, `gameInviteDeclined`, `gameEvent`, `KidsMatchFound`, `IncomingFriendCall` — showing a kid-friendly **Accept / Decline** popup on invite.
2. On each friend row in `My Friends` tab, add a green online dot (`onPresenceChanged`) and a **🎮 Play Game** button that calls `sendGameInvite(...)` with a random `seed`.
3. **Start with 2 Race-Mode Games First (Zero Turn-Lock Bugs):**
   - **`MemoryMatchGame`** and **`TriviaRushGame`**: accept optional `roomId`, `opponentName`, `seed`. Use `Random(seed)` so both kids see the **exact same cards/questions**, show opponent's live score pill at top, and show a **"You vs Buddy"** winner card + **Rematch** button on finish.
4. **Consolidate the Friend List:** Unify `kids_friend_link` and `kids_friend_requests` so a friend added by `PK-XXXX` code immediately appears in `My Friends` with a **Play Game** button.
