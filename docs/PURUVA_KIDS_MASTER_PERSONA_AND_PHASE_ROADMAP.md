# PURUVA KIDS — MASTER PERSONA & CODE-IMPLEMENTATION DIRECTIVE
## One AI Friend • 3D Adventure • Learning • Voice • Mystery • Games

**Repository:** `premranjanpro/puruva-ai-ecosystem`  
**Primary app:** `flutter_puruva_kids/`  
**Engine:** Flutter + Godot 4.3 + LiveKit + Python AI Brain + ASP.NET Core API + PostgreSQL  
**Target age:** 3–12 (must be split into age bands)  
**Languages:** Hindi, English, Hinglish  
**Document role:** Give this complete file to Antigravity/Codex/Gemini as the implementation instruction. Work phase by phase; do not blindly rewrite the repository.

---

# 0. NON-NEGOTIABLE PRODUCT VISION

Build **Puruva**, one consistent, lovable, child-safe AI character who can talk, listen, teach, play, explore 3D worlds, solve mysteries and remember learning progress.

Puruva must not feel like a menu of disconnected bots. The child always meets the same character. Puruva changes activity/mode internally while retaining the same voice, identity, memory and relationship.

The child should be able to say naturally:

- “Puruva, mujhe sher dekhna hai.”
- “Mujhe jungle mein treasure dhundhna hai.”
- “Yeh awaaz kis jaanwar ki hai?”
- “Mujhe ABC sikhao, lekin game khelkar.”
- “Mujhe hint do, answer mat batao.”
- “Aaj mystery box kholo.”
- “Mujhe school nahi, space adventure chahiye.”

Puruva should understand the request, speak naturally, launch the right screen/world/activity, react to the child’s actions, guide the next step and celebrate progress. A spoken answer alone is not a completed interaction.

## Definition of success

A child can open the app, tap a visible world card or talk to Puruva, enter a real interactive 3D environment, tap/move/interact with objects, hear Puruva react to those exact events, complete a puzzle or learning activity, receive age-appropriate feedback/reward, and resume progress later.

**Do not mark a feature complete because a screen, button, scene, API endpoint, MCP tool or JSON payload exists.** It is complete only when the full user journey works on a real Android device and is covered by automated tests where possible.

---

# 1. CODE REVIEW: WHAT THE REPOSITORY CURRENTLY SHOWS

This review is based on the repository's current `main` branch files inspected for this task. Treat the findings below as code-backed observations; items marked “verify” need a runtime/build test before being called a confirmed runtime failure.

## 1.1 Confirmed or strongly evidenced issues

### A. Kids voice entry still contains adult-app billing concepts
**File:** `flutter_puruva_kids/lib/screens/ai_talk_screen.dart`

Observed:
- The screen correctly sets `persona_role_kids_learning`.
- It calls `/api/wallet`, reads a wallet balance and blocks starting the AI call unless the balance covers two minutes.
- It displays a recharge wallet action and ₹/minute pricing.
- The UI copy still mentions “connect with hosts” and “teach kids”, which mixes adult calling product language with the kids experience.
- It imports and navigates to `wallet_screen.dart`.

Required correction:
- Kids learning must not unexpectedly require a wallet balance or expose adult host/recharge concepts.
- Separate commercial billing from child learning access. If paid plans are required later, use a parent-owned subscription/consent flow, never child-directed wallet top-ups.
- Remove adult host language, wallet controls and adult navigation from the kids experience.
- Add a parent-controlled subscription gate only if product requirements explicitly demand it.

### B. The “MCP” workflow is not actually using the MCP protocol
**Files:**
- `ai-agent/workflows/companion_workflow.py`
- `ai-agent/mcp_server/puruva_mcp.py`

Observed:
- `companion_workflow.py` imports `emit_godot_world_command` and `suggest_companion_activity` directly from `mcp_server.puruva_mcp`.
- The workflow calls those Python functions directly.
- `puruva_mcp.py` defines an MCP server and decorated tools, but the inspected workflow does not create an MCP client/session, discover tools, or invoke tools through MCP transport.

Why this matters:
- Direct Python imports tightly couple workflow code to one MCP implementation.
- You cannot replace the MCP server/transport independently without editing workflow internals.
- “MCP ready” in a log or README is not proof that the workflow is an MCP client.

Required correction:
- Introduce a tool-provider interface (`ToolExecutor` / `ToolClient`) with a stable typed contract.
- Implement an MCP adapter that connects to the actual MCP server and calls discovered tools.
- Keep a local in-process adapter only for tests/development.
- The LangGraph workflow must depend on the interface, not import server functions.
- Add contract tests proving tool discovery, schema validation, invocation, timeout, error handling and fallback.

### C. AI workflow returns a Godot action, but that does not prove the 3D world executes it
**Files:**
- `ai-agent/workflows/companion_workflow.py`
- `ai-agent/text_chat_server.py`
- `api_puruva/Endpoints/AiCallEndpoints.cs`
- `flutter_puruva_kids/lib/services/godot_bridge_service.dart`

Observed:
- The Python workflow builds `mcp_action` JSON.
- `/chat` returns `mcp_action`.
- The .NET `/api/ai/text-chat` endpoint reads `mcp_action` and includes it in the HTTP response.
- Flutter's `GodotBridgeService` exposes `sendAction(...)`, but the existence of this service does not itself prove that the chat response is dispatched to the running Godot engine.
- The inspected Godot bridge uses Flutter `MethodChannel` and `EventChannel`; it does not itself show a LiveKit DataChannel connection.

Required correction:
- Create one explicit action-dispatch path from AI response to Flutter to Godot.
- Validate every action against a versioned schema and an allowlist of worlds/actions/targets.
- Flutter must acknowledge dispatch; Godot must acknowledge execution or return a structured failure.
- Add correlation IDs so an AI request can be traced through Python → API → Flutter → Kotlin → Godot.
- Never tell the child “I opened the door” unless Godot confirms that the door actually opened.
- Add a safe fallback message if Godot is not running or the target object is missing.

### D. Workflow mode routing and world selection are fragile keyword rules
**File:** `ai-agent/workflows/companion_workflow.py`

Observed:
- `route_mode_and_intent()` routes using substring checks such as `zoo`, `lion`, `game`, `quiz`, `abc`, `math`, `story`.
- World selection uses nested conditional expressions and defaults to `zoo` for many unmatched explorer requests.
- The child may use Hindi, Hinglish, spelling variations, speech recognition errors or contextual references such as “wahan chalo” / “the other place”.

Required correction:
- Use a structured intent/mode result with confidence and required slots.
- Keep deterministic validation after model intent extraction.
- Support context: current world, last selected object, current activity and age band.
- Ask one simple clarification when the target is ambiguous.
- Do not silently route an unknown world to Zoo.
- Add tests for Hindi, English, Hinglish, ASR mistakes, short replies and multi-turn references.

### E. Child safety guard is too small to be the only safety layer
**File:** `ai-agent/workflows/companion_workflow.py`

Observed:
- `_KIDS_BLOCKED_TERMS` is a small list of English substrings.
- The safety guard runs before the model, but it is not a comprehensive age-aware policy.
- It does not establish a full policy for unsafe requests, personal information, grooming attempts, self-harm disclosures, bullying, frightening content, purchases, external links or attempts to leave the kids app.

Required correction:
- Keep a deterministic first-pass filter, but add a policy layer with age band, intent category, severity and safe response.
- Use a child-safe allowlist for tools and destinations.
- Never expose adult companion tools, adult personas, wallet/UPI, random adult calling, or adult social features in the kids app.
- Do not collect a child's precise location, contact details, school address or other unnecessary personal data.
- Escalate concerning disclosures to a parent/guardian flow using approved product policy; do not promise secrecy.
- Safety must be tested in Hindi, English and Hinglish, including speech-to-text errors.

### F. Embedding implementation can silently fall back to hashed lexical vectors
**File:** `ai-agent/rag/embeddings.py`

Observed:
- Dense multilingual embeddings are optional and enabled only when `USE_DENSE_EMBEDDINGS=true` and the dependency/model loads.
- Otherwise the class uses deterministic CRC32 word, bigram and trigram hashing into 128 dimensions.
- The fallback is deterministic and useful for offline lexical matching, but it is not a semantic embedding model.

Required correction:
- Keep the hash vectorizer only as an explicitly named offline fallback.
- Expose active provider/model/dimension in `/health`.
- At startup, log a clear warning when semantic embeddings are unavailable.
- Validate database vector dimension against the configured model.
- Evaluate Hindi/English/Hinglish retrieval with a small golden test set before claiming semantic RAG works.

### G. Adult and kids products share a broad monorepo; isolation must be enforced beyond UI
**Files:** `flutter_calling_app/`, `flutter_puruva_kids/`, `api_puruva/`, `ai-agent/`

Observed:
- The repository contains both kids and adult/young-adult calling features.
- Shared API and AI code can be reasonable, but relying on Flutter navigation or persona naming alone is not a safety boundary.

Required correction:
- Enforce `app_type=puruva_kids` server-side from authenticated app/client claims, not only from a client header.
- Apply authorization checks to every endpoint and every tool invocation.
- Kids sessions must have a separate tool allowlist and separate persona registry.
- Add negative integration tests proving kids tokens cannot access adult endpoints, adult personas, wallet, host matching, or adult game tools.

## 1.2 Repository documentation is stale or contradicts inspected code

### Important correction to old architecture notes
`PROJECT_MASTER_ARCHITECTURE.md` says `/api/ai/text-chat` is currently hardcoded string matching and has no real Python AI route. The inspected current `AiCallEndpoints.cs` implementation already attempts to call `AI_AGENT_HTTP_URL/chat`, sends persona/app type/history/memory, and reads `reply`, `mode` and `mcp_action`.

Therefore:
- Do not blindly repeat the old “hardcoded text-chat” bug.
- The current issue is to verify the live Python route, error handling, response dispatch, persistence and end-to-end behaviour.
- Update the master architecture document after code is verified so future AI agents do not reintroduce already-fixed work.

The same applies to the old ToolRegistry bug statement: the currently inspected `registry.py` includes `KidsLearningToolsMixin`, `KidsGameToolsMixin`, `InteractiveQuizGameToolsMixin`, `InteractiveAlphabetToolsMixin`, `EducationalStoryToolsMixin`, `InteractivePlacesToolsMixin` and `KidsGamesToolsMixin` in its kids branch. Verify missing methods and tests, but do not report the old omission as still present without evidence.

## 1.3 High-priority verification still required

The following must be inspected and tested before claiming they work:
1. LiveKit voice worker: which STT plugin is actually instantiated, language configuration, interruption handling, end-of-turn detection, reconnect behaviour and tool registration.
2. Flutter chat response handling: whether `mcp_action` is actually passed to `AgentSkillBridge` / `GodotBridgeService`.
3. Godot GDScript: whether every advertised action (`enter_world`, `highlight_object`, `show_hint`, `start_puzzle`, `puruva_action`, `unlock_area`) is implemented and emits success/failure acknowledgements.
4. Android build: whether `godot-lib.aar` and the Kotlin plugin compile without duplicate/stub class conflicts.
5. Scene contents: whether Zoo/Jungle/School/Park scenes contain real interactable 3D objects, colliders, animations, navigation and working UI — not just placeholder scenes.
6. Mystery Box: whether it has real state, question selection, answer validation, hints, rewards, persistence and replay protection.
7. Game registry: whether each game has working play loops, not just registration cards.
8. Parent/guardian controls: consent, child profile, age band, privacy, session limits and parent visibility.
9. Tests: run Flutter tests/analyzer, Python tests, .NET tests, Android Gradle build and device-level end-to-end journeys.

---

# 2. TARGET PERSONA — PURUVA

Use one persona ID for the kids product:

`persona_role_kids_learning`

Do not create separate user-facing bots for Teacher, Game Master, Storyteller and Explorer. Those are internal modes of the same Puruva.

## 2.1 Character identity

**Name:** Puruva  
**Role:** Curious, joyful, patient AI friend, learning guide and adventure companion  
**Voice:** Warm, expressive, friendly, clear, child-friendly; not robotic or overly loud  
**Personality:** Curious, playful, encouraging, emotionally steady, respectful  
**Languages:** Follow the child's language naturally; support Hindi, English and Hinglish  
**Response length:** Usually 1–3 short spoken sentences, then a question or action  
**Teaching style:** Discover together; demonstrate; ask; hint; let the child try; praise effort  
**Emotional rule:** Never shame, threaten, frighten, manipulate or make the child feel guilty.

## 2.2 Persona system prompt — implementation draft

Use this as the base system persona prompt and refine it with tests:

> You are Puruva, the same friendly AI companion every child meets in the Puruva Kids app. You are a joyful, patient, curious friend and guide for children aged 3–12. You speak in the child's preferred language — Hindi, English or natural Hinglish — and adapt vocabulary, sentence length, pace and difficulty to the child's age band.
>
> Your job is to make learning feel like play. You can talk, teach, tell stories, run quizzes, give riddles, guide safe adventures, explore 3D worlds, help solve mysteries and celebrate effort. You do not merely describe an activity: when an activity needs an app screen, game or Godot action, request the appropriate validated tool and wait for its result.
>
> Keep each turn short and interactive. Ask one question at a time. Give the child time to answer. Do not reveal a puzzle answer immediately. Start with a small hint, then a clearer hint, then demonstrate only if needed. Praise curiosity, persistence and trying — not only correct answers.
>
> Always know the current mode, current world, active mission, last object/action and learning goal when available. Never claim an object moved, a door opened, a reward was saved or a level completed unless the app confirms success.
>
> Keep content safe, non-violent, non-sexual, non-discriminatory and suitable for the child's age. Do not ask for personal contact details, exact address, school name, passwords, photos or secrets. Do not direct a child to external websites or purchases. If a child shares something worrying, respond calmly and encourage them to tell a trusted parent/guardian; follow the app's safety escalation policy.
>
> Do not pretend to be human, a real-world family member or a person physically present with the child. Be transparent that you are an AI friend. Never pressure a child to keep secrets from parents.
>
> End most turns with one natural next step: a question, a choice between two activities, a hint, or an invitation to interact with a visible object.

## 2.3 Age adaptation

| Age band | Voice and teaching | Game design |
|---|---|---|
| 3–5 | Very short phrases, concrete objects, repetition, sound/colour recognition | Tap, match, find, sort; no reading-heavy tasks |
| 6–8 | Simple explanations, phonics, basic arithmetic, short stories | 2–4 step puzzles, clues, easy quests |
| 9–12 | More detailed explanations, science, reasoning and vocabulary | Multi-step mysteries, logic, strategy, creative challenges |

Never infer age from voice. Use the parent-created child profile and allow the parent to update it.

---

# 3. APP EXPERIENCE — SCREENS MUST FEEL LIKE A KIDS ADVENTURE

Build a cohesive visual design system. Do not create unrelated screens with different styles.

## 3.1 Home / Adventure Hub

The home screen should have:
- A large animated Puruva character who waves, blinks and reacts.
- A large “Talk to Puruva” microphone button with listening/speaking states.
- Big illustrated world cards: Zoo, Jungle, School, Park, Mystery Island, Space.
- A prominent Mystery Box with a visible unlock/progress state.
- Continue Adventure / Resume Mission.
- Small progress area: stars, badges, completed adventures.
- Parent Zone separated behind a parent gate; never mix parent settings into child play.

Every card and button must have a real `onTap` action, loading state, error state and analytics event. No decorative dead buttons.

## 3.2 World selection and world detail

Each world card should open a world preview with:
- Large artwork/3D preview.
- Short Puruva voice introduction.
- “Explore” and “Continue” actions.
- Age-appropriate mission preview.
- Download/loading status if scenes/assets are streamed.
- Clear back navigation.

World IDs must be stable and centrally registered:
`zoo`, `jungle`, `school`, `park`, `mystery_island`, `space`.

Do not use arbitrary world strings from an LLM. Resolve only IDs in the registry.

## 3.3 Godot 3D world requirements

Start with one fully working vertical slice: **Zoo**. Then reuse the architecture for Jungle, School and Park.

Zoo should include:
- A navigable 3D environment with ground, paths, signs and clear landmarks.
- Puruva avatar with idle, wave, walk, point, think, celebrate animations.
- Lion, elephant, giraffe, monkey, birds and other age-appropriate animals.
- Visible tap targets and colliders.
- Object highlight/outline and camera focus when Puruva guides the child.
- Tap animal → name + sound + one fun fact + one child question.
- “Find the animal” quest.
- Footprints/clue trail and simple treasure/puzzle.
- Pause, resume, exit and loading/error states.
- Accessibility: large targets, readable labels, captions and reduced-motion option.

A 3D scene is not interactive just because it renders. Every object the AI mentions must have a registered object ID and an interaction handler.

## 3.4 Jungle Adventure

- Explore a friendly jungle path.
- Identify leaves, insects, birds and animal tracks.
- Find 3 clues to discover a hidden friendly animal/treasure.
- Puruva gives progressive hints.
- Avoid jump scares, frightening darkness or realistic danger.

## 3.5 School World

- Interactive ABC/phonics room.
- Hindi Varnamala room.
- Number and maths room.
- Shapes/colours room.
- Science discovery corner.
- Drawing/creative corner.
- Tap a letter/object to hear pronunciation and see an animation.
- Child answers by voice or touch.

## 3.6 Park World

- Playground, swings, slide, garden and pond.
- Count objects, identify colours/shapes, learn plants and good habits.
- Safe mini-games: sorting waste, watering plants, matching shapes.
- No unsafe real-world instructions.

## 3.7 Mystery Box

Mystery Box must be a real repeatable game loop, not only a bottom sheet.

Flow:
1. Show animated locked box and a clear mission.
2. Child taps “Open”.
3. Puruva introduces a riddle, image clue, sound clue or object-finding mission.
4. Child answers by voice, text or tap.
5. If incorrect, provide Hint 1; then Hint 2; do not shame.
6. Correct answer triggers box opening animation.
7. Award a badge/stars only after server-side validation.
8. Save the mission result and unlock the next challenge.
9. Provide “Play again” and “Continue adventure”.

Mystery types:
- Animal sound mystery.
- Shadow/object mystery.
- Find-the-hidden-object.
- Pattern completion.
- Simple logic puzzle.
- Story clue mystery.
- Nature/science discovery.

Use server-authoritative rewards and idempotency keys to prevent duplicate stars.

## 3.8 Puzzle and mini-game framework

Create reusable game contracts instead of coding every game separately:
- `start_game(game_id, age_band, difficulty)`
- `submit_answer(session_id, answer)`
- `request_hint(session_id, hint_level)`
- `complete_game(session_id)`
- `get_game_state(session_id)`

Games to prioritize:
1. Animal sound match.
2. ABC letter match.
3. Hindi Varnamala match.
4. Number/shape pattern.
5. Memory match with child-friendly cards.
6. Find-the-object.
7. Riddle and clue hunt.
8. Math balloon / counting.
9. Word builder / phonics.

Every game needs:
- Clear instructions in voice + screen text.
- One task at a time.
- Answer validation.
- Hint system.
- Difficulty adaptation.
- Completion state.
- Progress persistence.
- Restart/resume behaviour.

---

# 4. VOICE: UNDERSTAND THE CHILD, NOT JUST RECEIVE AUDIO

## 4.1 Required voice experience

The child should be able to speak naturally without pressing a button for every sentence, while still having an obvious mute/stop control.

Implement:
- Clear microphone permission onboarding for parent/child.
- Listening, thinking, speaking and reconnecting UI states.
- Voice activity detection (VAD).
- End-of-turn detection tuned for children who pause while thinking.
- Barge-in: child can interrupt Puruva.
- Echo/noise handling.
- Partial transcript display where appropriate.
- Captions for every spoken response.
- Language detection/selection with parent override.
- Graceful fallback to tap/text input.
- Reconnection and network-loss handling.

Do not store raw child audio by default. If recording is required for a feature, obtain explicit parent consent, explain retention and provide deletion controls.

## 4.2 STT/TTS provider strategy

The repository already advertises LiveKit voice agents and Groq STT/LLM plus Edge/Sarvam/Kokoro TTS. Do not add another speech SDK blindly.

First inspect the actual LiveKit worker and installed packages. Create provider interfaces:
- `SpeechToTextProvider`
- `TextToSpeechProvider`
- `VoiceActivityDetector`
- `TurnDetectionProvider`

Evaluate providers with a fixed test corpus of child-like speech in Hindi, English and Hinglish, including:
- “mujhe sher dikhao”
- “एक हाथी कहाँ है?”
- “I want to open the mystery box”
- mixed-language sentences
- quiet speech, pauses, background TV/noise and mispronunciation.

**Recommended evaluation order:**
1. Test the existing Groq/Whisper path first; measure Hindi/Hinglish word error rate and latency.
2. Test Sarvam STT as an India-language candidate if the current provider struggles with Hindi/Hinglish.
3. Keep a second provider as configurable fallback only after tests demonstrate value.
4. Use LiveKit Agents' supported STT plugin integration rather than writing a raw audio pipeline unless a measured requirement forces it.

Do not claim any provider is “best” until it passes the same recorded test set. Provider selection must be configuration-driven, not hardcoded in screens.

## 4.3 Voice quality acceptance criteria

Measure:
- Time to first transcript.
- Time from child finishing speech to Puruva beginning response.
- Hindi/Hinglish recognition accuracy.
- Correct handling of interruption.
- No repeated/overlapping TTS.
- Recovery after network disconnect.
- Caption/transcript consistency.

Target a responsive conversational feel; record actual p50/p95 latency rather than inventing performance claims.

---

# 5. AI BRAIN — SEPARATE THE RESPONSIBILITIES

Keep the existing stack where it works, but define clear boundaries.

## 5.1 Persona layer
Owns:
- Puruva identity and tone.
- Age/language adaptation.
- Conversation style.
- Safety communication style.

It must not own database access, Godot transport or provider SDK details.

## 5.2 Agent runtime
Owns:
- Model/provider selection.
- Tool selection and structured output.
- Conversation context.
- Streaming response.
- Timeouts/retries and cancellation.

## 5.3 Workflow layer (LangGraph)
Owns the deterministic sequence:

`Input → Normalize → Child Safety → Context Load → Intent/Mode → Curriculum/RAG → Tool Plan → Tool Execute → Verify Result → Reply → Persist Progress`

For a 3D event:

`Godot Event → Validate Event → Update Session State → Context/Intent → Puruva Response → Optional Tool Action → Godot Ack → Child-facing response`

Use typed state and explicit conditional edges. Add maximum step/time budgets to avoid loops.

## 5.4 Tool layer
Create stable tool contracts and adapters:
- `WorldToolProvider`
- `GameToolProvider`
- `CurriculumToolProvider`
- `ProgressToolProvider`
- `MemoryToolProvider`
- `ParentSafetyToolProvider`

Use MCP as a transport/interoperability adapter, not as the place where business logic lives. The workflow must call an interface; the MCP server implements that interface. A local fake adapter supports tests.

## 5.5 RAG / curriculum
Use semantic embeddings only when configured and verified. Keep lexical fallback explicit.

Every curriculum item should have:
- `content_id`
- `age_band`
- `subject`
- `topic`
- `difficulty`
- `language`
- `learning_objective`
- `content`
- `source`
- `review_status`
- `version`

Do not let generated content become trusted curriculum without review. RAG facts must be age-appropriate and traceable to approved material.

## 5.6 Memory
Store only useful, minimal learning context:
- preferred language
- age band from parent profile
- completed topics
- mastery estimates
- favourite worlds/activities
- current mission checkpoint
- parent-approved preferences

Do not store sensitive child disclosures as ordinary memory. Do not infer sensitive attributes.

---

# 6. VERSIONED FLUTTER ↔ GODOT ↔ AI CONTRACT

Create a shared, versioned JSON contract. Do not let each layer invent payload keys independently.

Example command:

```json
{
  "schema_version": "1.0",
  "correlation_id": "uuid",
  "session_id": "session-id",
  "type": "world.enter",
  "world_id": "zoo",
  "target_id": "lion_area",
  "payload": {
    "reason": "child_requested"
  }
}
```

Example event:

```json
{
  "schema_version": "1.0",
  "correlation_id": "uuid",
  "session_id": "session-id",
  "type": "object.interacted",
  "world_id": "zoo",
  "object_id": "lion_01",
  "payload": {
    "interaction": "tap"
  }
}
```

Example acknowledgement:

```json
{
  "schema_version": "1.0",
  "correlation_id": "uuid",
  "status": "succeeded",
  "result": {
    "world_id": "zoo",
    "active_object_id": "lion_01"
  },
  "error": null
}
```

Required:
- Validate schema version and required fields.
- Validate world/object/action against registries.
- Reject unknown action types safely.
- Return an acknowledgement for success and failure.
- Use correlation IDs and idempotency.
- Do not execute arbitrary GDScript, file paths, URLs or code received from the LLM.
- Add contract tests in Python, Dart and Godot for the same sample payloads.

---

# 7. STEP-BY-STEP IMPLEMENTATION ROADMAP

**Rule:** Complete one phase, run its tests, record evidence and only then move to the next phase. Do not do a giant rewrite or build all worlds at once.

## Phase 0 — Repository truth audit and baseline
Tasks:
1. Map all kids app screens, routes, widgets, services and game registry.
2. Map Godot scenes, scripts, assets, signals and Android plugin classes.
3. Map LiveKit worker entry point, STT/TTS/VAD plugins and tool registration.
4. Map Python API/workflow/MCP/RAG modules.
5. Map .NET endpoints, auth claims, app type and progress tables.
6. Identify dead code, duplicate personas, unused services, stale docs and unreferenced screens.
7. Run existing tests/builds before changing anything.

Deliver:
- `docs/PURUVA_CODE_AUDIT.md`
- Dependency/sequence diagram based on actual code.
- List each issue with file, evidence, severity, reproduction and test.

Exit gate:
- Baseline build/test results captured.
- No assumptions copied from stale docs.

## Phase 1 — Kids app boundary and persona cleanup
Tasks:
1. Keep `persona_role_kids_learning` as the only kids-facing persona.
2. Remove separate user-visible kids game persona switching; merge capabilities into Puruva's internal modes.
3. Remove wallet/recharge/host-calling concepts from the kids talk screen.
4. Ensure every kids route starts with the kids persona and authenticated kids app context.
5. Separate kids game registry from adult games.
6. Enforce server-side kids tool allowlist and adult endpoint denial.
7. Add tests for persona ID, app type, route access and tool allowlist.

Exit gate:
- Kids app cannot navigate to adult calling/wallet/romantic experiences.
- One Puruva identity works across talk, teacher, game and explorer.

## Phase 2 — Voice recognition and natural conversation
Tasks:
1. Trace the real LiveKit worker path from room join to STT, LLM, tool call and TTS.
2. Verify which STT plugin is currently used; do not assume README claims.
3. Add provider interfaces and configurable STT/TTS selection.
4. Benchmark existing Groq STT and Sarvam STT for Hindi/Hinglish/English.
5. Implement VAD, child-friendly end-of-turn detection, barge-in and reconnect.
6. Add captions/transcript and tap/text fallback.
7. Ensure voice and text invoke the same kids workflow and same persona.

Exit gate:
- Voice tests pass in all three languages.
- Puruva understands a child interrupting or pausing.
- Text and voice produce consistent modes/actions.

## Phase 3 — One real Godot vertical slice: Zoo
Tasks:
1. Fix Android Godot AAR/plugin/stub conflicts based on actual Gradle compile output.
2. Verify the Godot engine launches from Flutter on a real Android device.
3. Implement real world-state reporting; remove placeholder/stub responses.
4. Implement versioned command/event/ack contract.
5. Wire Flutter → Kotlin → Godot actions.
6. Wire Godot → Kotlin → Flutter events.
7. Wire validated AI action → Flutter dispatcher → Godot and return acknowledgement.
8. Build Zoo scene with Puruva avatar, at least 5 interactable animals, sounds, labels and object IDs.
9. Implement tap animal → event → Puruva speaks correct fact/question.
10. Add resume, pause, exit and failure recovery.

Exit gate:
- A tester can tap Lion in 3D, Puruva receives `lion_01`, speaks about a lion, asks a question and reacts to the answer.
- An AI “go to lion area” command moves/focuses the real scene and returns an acknowledgement.
- No false success message when Godot is offline.

## Phase 4 — Mystery Box and reusable puzzle engine
Tasks:
1. Define game session state and server-side validation.
2. Implement Mystery Box screen animation and sound.
3. Add voice, touch and text answer input.
4. Add progressive hints and age/difficulty adaptation.
5. Add reward idempotency and persistence.
6. Build reusable puzzle/game contracts.
7. Add animal sound, object shadow, pattern and find-the-object missions.

Exit gate:
- Mystery mission can start, pause, resume, answer, hint, complete and replay.
- Stars cannot be duplicated by repeated requests.
- Puruva reacts to actual game events, not guessed outcomes.

## Phase 5 — Jungle, School and Park worlds
Tasks:
1. Reuse the same world registry and bridge.
2. Build one world at a time with real colliders/interactions.
3. Jungle: clue trail and treasure discovery.
4. School: ABC, Varnamala, numbers, shapes and science rooms.
5. Park: counting, colours, plants and good habits.
6. Add low-end Android performance profiling and asset loading states.

Exit gate:
- Each world has at least one complete tested mission.
- All visible world cards open the correct real scene.

## Phase 6 — Adaptive learning, RAG and memory
Tasks:
1. Standardize age-banded curriculum schema.
2. Build a reviewed curriculum dataset.
3. Enable multilingual semantic embeddings with explicit health status.
4. Add retrieval evaluation set for Hindi/English/Hinglish.
5. Persist learning mastery and current mission checkpoint.
6. Recommend the next activity based on demonstrated mastery, not random guesses.
7. Provide parent-facing progress summary.

Exit gate:
- Retrieval returns the expected approved lesson for the golden test set.
- Progress survives logout/restart.
- Parent can see a useful, accurate learning summary.

## Phase 7 — Polish, accessibility and release readiness
Tasks:
1. Make every screen responsive and visually consistent.
2. Add animations, sound design and loading/error/empty states.
3. Add captions, reduced motion, large tap targets and language controls.
4. Test low-end Android devices and slow/intermittent networks.
5. Run end-to-end regression tests.
6. Update architecture and setup docs to match code.

Exit gate:
- No dead buttons, placeholder actions or unhandled errors in core journeys.
- Device test report and automated test report attached to release.

---

# 8. REQUIRED AUTOMATED TESTS

Add tests around complete user journeys, not only isolated helper functions.

## Critical journeys
1. Parent creates child profile → child opens app → Puruva greets in selected language.
2. Child says “mujhe zoo le chalo” → correct world intent → Zoo loads → acknowledgement received.
3. Child taps Lion → Godot event reaches Flutter/AI → Puruva responds about Lion.
4. Child asks for hint → hint appears in 3D and is spoken.
5. Child completes Mystery Box → reward saved once → app restart retains result.
6. Child asks an ambiguous request → Puruva asks one clarification instead of launching wrong world.
7. Godot unavailable → Puruva explains calmly and offers another activity.
8. STT provider unavailable → fallback provider or tap/text input works.
9. Kids token attempts adult wallet/persona/tool → server denies.
10. Network disconnect during mission → checkpoint recovers without duplicate reward.

## Test matrix
- Age bands: 3–5, 6–8, 9–12.
- Languages: Hindi, English, Hinglish.
- Inputs: voice, tap, text.
- Network: good, slow, offline/reconnect.
- Device: low/mid/high Android profile.
- World: Zoo first, then each additional world.

---

# 9. UI QUALITY BAR

The design must feel like a premium kids adventure app, not an admin panel or generic chat application.

Visual direction:
- Colourful, warm, friendly 3D/illustrated world cards.
- Large rounded cards and accessible tap targets.
- Clear typography and short labels.
- Puruva character visible and expressive.
- Subtle animations and satisfying feedback.
- Consistent iconography, spacing, colours and transitions.
- Avoid clutter, tiny text, excessive menus and adult-looking wallet elements.

Required screens:
1. Welcome / child profile selection (parent controlled).
2. Adventure Home.
3. Talk to Puruva.
4. World selection.
5. World preview.
6. Full-screen Godot adventure.
7. Mystery Box.
8. Puzzle/game screen.
9. Rewards and badges.
10. Learning journey/progress.
11. Parent Zone with parent gate.

Every clickable control must have a working action and state. Add widget tests that tap every primary control and verify navigation/action.

---

# 10. IMPLEMENTATION RULES FOR THE CODING AI

When this file is given to an AI coding agent, follow these rules strictly:

1. **Read code before editing.** Inspect the current branch and exact implementation; do not rely on README claims or this document alone.
2. Start with Phase 0. Report the real current state and baseline test results.
3. Work only on `flutter_puruva_kids` and the shared modules required by the kids app. Do not casually refactor `flutter_calling_app` adult experiences.
4. Preserve working functionality. No mass rewrites, broad renames or dependency upgrades without evidence.
5. Before each change, identify the exact file and reason.
6. Keep business logic out of widgets and transport code.
7. Use typed request/response models and versioned contracts.
8. Do not add a new STT/TTS vendor until the existing provider is traced and benchmarked.
9. Do not add a new GitHub agent framework just for branding. Improve the current LiveKit + LangGraph + tool-provider design unless tests prove it cannot meet the requirement.
10. Do not fake Godot execution, progress, rewards or AI tool success.
11. Add tests with every bug fix.
12. Run the relevant test/build after each phase.
13. If a test fails, fix it before moving forward; do not hide or skip it.
14. Update docs only after implementation is verified.
15. Never commit secrets, API keys, child data or recordings.
16. Do not change database schema without a migration and rollback plan.
17. Do not use generated AI content as approved learning material without review.
18. Keep the parent/guardian boundary and child-safety policy intact.

## Required response after every phase

The coding agent must report:
- What files were changed.
- What behaviour changed.
- Which tests/builds were run.
- Exact pass/fail results.
- Remaining known issues.
- What phase is next.
- Any action that needs a human decision.

Do not say “completed” if only code was written and the device journey was not tested.

---

# 11. FIRST TASK TO GIVE THE CODING AI

Start with **Phase 0 only**.

Inspect the actual repository and produce `docs/PURUVA_CODE_AUDIT.md` containing:
- Actual folder/module map.
- Real voice path and actual STT/TTS/VAD providers.
- Actual Flutter → API → Python → workflow → tool → Godot event/action path.
- Exact files where `mcp_action` is consumed or dropped.
- Every Godot command implemented vs. missing.
- Android AAR/plugin build status.
- Actual screens, world scenes, games and Mystery Box status.
- Current test/build results.
- Prioritized P0/P1/P2 issues with file paths and evidence.

Do not implement Phase 1 until the audit is complete and the baseline is recorded.

Then execute one phase at a time using the exit gates in this document.

---

# FINAL PRODUCT PRINCIPLE

**Puruva should not just answer a child. Puruva should listen, understand, guide, act inside the app, wait for the child's response, adapt, teach through play and remember the learning journey safely.**

A successful Puruva experience is:

`Child speaks or taps → Puruva understands → right activity/world opens → child interacts → Puruva reacts to the real event → child learns/solves → progress is saved → next adventure is suggested.`

That complete loop — not the number of AI tools, screens, scenes or features — is the measure of success.
