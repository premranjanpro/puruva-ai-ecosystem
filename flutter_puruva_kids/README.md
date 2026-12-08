# Puruva Kids (`flutter_puruva_kids`) — Unified AI Kids Companion & 3D World

An interactive, child-safe AI companion mobile app built with **Flutter**, **LiveKit WebRTC**, and **Godot 4.3**, designed for children ages 3–12 in **Hindi, English, and Hinglish**.

---

## 🌟 Core Concept: One Unified Puruva Character

Children never switch between confusing AI bots. They always talk to **Puruva** (`persona_role_kids_learning`), who seamlessly switches modes based on the child's voice or 3D world actions:

- **Talk Mode:** Natural, warm conversation, curiosity Q&A, jokes
- **Teacher Mode:** ABC & phonics, Hindi Varnamala, counting & math tables, science, good habits
- **Game Mode:** Voice & visual quizzes, riddles, Memory Match, Trivia Rush, Tic-Tac-Toe
- **Explorer Mode:** Interactive **Godot 4.3 3D Worlds** (Zoo, School, Jungle, India, Space, Museum)
- **Creative & Achievement Mode:** Drawing canvas, rhymes, stories, stars & progress

---

## 🏗️ Architecture & Key Modules

| Layer | File / Path | Responsibility |
| :--- | :--- | :--- |
| **Voice AI Talk** | `lib/screens/ai_talk_screen.dart` | Connects via LiveKit using `persona_role_kids_learning` |
| **Voice Calling UI** | `lib/screens/ai_calling_screen.dart` | Live waveform, animated character, interactive bottom sheets, quiz & star overlays |
| **Kids Dashboard** | `lib/screens/kids_interactive_dashboard_screen.dart` | Child-friendly hub for learning, stories, and 3D adventures |
| **Godot 3D Screen** | `lib/screens/godot_adventure_screen.dart` | Launches full-screen `GodotAdventureActivity` |
| **Mystery Box** | `lib/widgets/mystery_box_sheet.dart` + `lib/services/mystery_box_service.dart` | Interactive dashboard Mystery Box (MCQ + text typing + star celebration & DB sync) |
| **Safe Kids Social** | `lib/screens/kids_social_lobby_screen.dart` + `kids_buddy_call_screen.dart` | Age-band matched random/friend Audio+Video calls & online games |
| **Godot Bridge** | `lib/services/godot_bridge_service.dart` | `MethodChannel('puruva/godot_bridge')` & `EventChannel('puruva/godot_events')` |
| **Android Native** | `android/app/src/main/kotlin/hello24/app/` | `GodotAdventureActivity.kt`, `GodotBridgePlugin.kt`, `GodotHostPlugin.kt` + `libs/godot-lib.aar` |
| **Educational Games** | `lib/games/game_registry.dart` | 6 age-graded kid-safe games (`MemoryMatch`, `TriviaRush`, `SpeakShine` Hindi/English, `MathBalloon`, `AnimalSound`, `WordBuilder`) with real-time `LiveKitGameSyncService` |
| **Skill Bridge** | `lib/services/agent_skill_bridge.dart` | Dispatches structured UI & learning events from Python AI Agent |

---

## 🔒 Child Safety & Backend Isolation

- Shares `api_puruva` (`.NET 9`) & LiveKit (`7880`) with `app_type = puruva_kids`.
- Adult/romantic personas, wallet/UPI, and host calling are strictly blocked for kids sessions.
- Long-term learning progress (stars, topics completed, age band, next recommendation) persists in PostgreSQL.

---

## 🚀 Run Locally

```powershell
cd flutter_puruva_kids
flutter pub get
flutter run
```

> **Note for Android Godot Builds:** `android/app/libs/godot-lib.aar` (Godot 4.3) is required for 3D world execution, and `godot/scenes/*.tscn` exports to `.pck` under `android/app/src/main/assets/`.
