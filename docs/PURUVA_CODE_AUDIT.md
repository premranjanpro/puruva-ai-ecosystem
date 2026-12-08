# PURUVA KIDS — CODE AUDIT & PHASE EXECUTION STATUS

**Audited Repository:** `puruva-ai-ecosystem` (`main`)
**Reference Directive:** `docs/PURUVA_KIDS_MASTER_PERSONA_AND_PHASE_ROADMAP.md`

---

## 1. Real Architecture & Module Map (Code-Backed)

1. **Kids App (`flutter_puruva_kids/`)**:
   - Voice Entry: `lib/screens/ai_talk_screen.dart` -> `lib/services/ai_call_service.dart` -> LiveKit `ai_calling_screen.dart`.
   - Interactive Dashboard & Study Cards: `lib/screens/kids_interactive_dashboard_screen.dart`
   - 3D Adventure Map & Godot Host: `lib/screens/adventure_map_screen.dart` -> `lib/screens/godot_adventure_screen.dart` -> `android/app/src/main/kotlin/hello24/app/GodotAdventureActivity.kt` & `GodotBridgePlugin.kt`.
   - Mystery Box & Social: `lib/widgets/mystery_box_sheet.dart`, `lib/services/mystery_box_service.dart`, `lib/screens/kids_social_lobby_screen.dart`, `lib/screens/kids_buddy_call_screen.dart`.
2. **AI Brain & MCP (`ai-agent/`)**:
   - FastAPI HTTP Brain: `ai-agent/text_chat_server.py` (port `8090`).
   - LiveKit Voice Agent: `ai-agent/agent.py` (Groq Whisper STT + Edge/Sarvam TTS + Silero VAD + LiveKit DataChannel).
   - LangGraph Orchestrator: `ai-agent/workflows/companion_workflow.py`.
   - MCP Server & Client Adapter: `ai-agent/mcp_server/puruva_mcp.py` + `ai-agent/mcp_server/tool_client.py`.
   - Memory & RAG: `ai-agent/orchestrator/kids_memory_service.py` (Redis short-term + PostgreSQL long-term) + `ai-agent/rag/curriculum_loader.py` + `ai-agent/rag/retriever.py`.
3. **Backend API & Admin (`api_puruva/`, `admin_puruva/`)**:
   - `api_puruva/Program.cs`, `api_puruva/Endpoints/AiCallEndpoints.cs`, `api_puruva/Endpoints/KidsSocialEndpoints.cs`.
   - `admin_puruva/src/pages/PuruvaKidsAdmin.jsx` (Session-wise Kids Transcripts & Progress Viewer).

---

## 2. Issues Found & Fixed

| Priority | Issue | Root Cause | Fix Applied |
| :--- | :--- | :--- | :--- |
| **P0** | `"Unable to setup the Godot engine. Aborting..."` on Android | `GodotAdventureActivity.kt` passed `--main-pack assets://main.pck` which Godot C++ `FileAccess` does not resolve on Android | Extract `main.pck` from Android `assets` into `filesDir/main.pck` in `onCreate` and pass `outFile.absolutePath` to `--main-pack` |
| **P0** | Adventure World card overlap (`3D Zoo`/`Science World`, `Water Park`/`India Adventure`, `3D Park`/`3D City`) | `adventure_map_screen.dart` used `AnimatedSlide(offset: Offset(0, _entryController.value < 0.95 ? 0.08 * (index % 3) : 0))` without `AnimatedBuilder`, leaving `index % 3 == 2` permanently shifted down onto `index % 3 == 0` | Removed broken `AnimatedSlide` offset and set clean `bottom: 12` margin + accurate `${_adventures.length}` count |
| **P0** | Mismatched curiosity & study images (`"Dinosaur kahan chale gaye?"` showed Taj Mahal; `"Raat ko sooraj kahan chala jata hai?"` showed a game controller; Lotus, Pigeon, Butterfly, Peacock, Crow, Toothbrush, Coconut, Tic-Tac-Toe mismatched) | Hardcoded wrong Unsplash photo IDs in `kids_interactive_dashboard_screen.dart` | Replaced with subject-verified Wikimedia Commons URLs |
| **P1** | `ai_talk_screen.dart` had adult wallet balance gate (`LOW_BALANCE`, `Recharge Wallet`, `"connect with hosts"`) | Leftover adult calling template code in kids screen | Removed wallet/host/recharge checks and UI; `persona_role_kids_learning` launches directly |
| **P1** | `companion_workflow.py` imported MCP tool functions directly and silently defaulted unknown worlds to `zoo` | Direct Python import (`from mcp_server.puruva_mcp import ...`) and fallback `"zoo"` in `enrich_with_rag_and_mcp` | Added `ToolExecutor` interface + `McpStdioToolClient` / `InProcessMcpToolClient` (`tool_client.py`), schema allowlist validation, `correlation_id`, Redis short-term context, and explicit clarification prompt when world is ambiguous |
| **P1** | Fresh Docker PostgreSQL startup failed in `api_puruva` | Missing bootstrap `CREATE TABLE IF NOT EXISTS` columns (`telephony_provider_credential.tenant_id`, `ai_campaign`, `task_campaign`, `user_presence.schedule_online_at`) + hardcoded `UseUrls(":5063")` | Added auto-create DDL and honored `ASPNETCORE_URLS` in `api_puruva/Program.cs` and `docker-compose.yml` |
