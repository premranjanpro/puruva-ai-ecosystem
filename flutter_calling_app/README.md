# Puruva Calling (`flutter_calling_app`) — Young & Adult Voice, Lovable AI & Social Games

A real-time audio calling, social gaming, and **Lovable AI Companion** mobile app built with **Flutter**, **LiveKit WebRTC**, **SignalR**, and **ASP.NET Core 9 + Python AI Agent**.

---

## 🌟 Core Features

1. **Real-Time Host & Peer Voice Calling:**
   - LiveKit WebRTC audio calls (`lib/screens/calling_screen.dart`)
   - Foreground ringing via SignalR (`lib/services/signalr_service.dart`) + background wake via FCM (`lib/services/fcm_service.dart`)
   - Host discovery, online/offline status, swipe/next, post-call rating, and call history
2. **Lovable AI Companion (Voice + Text):**
   - **Voice AI Calls** (`lib/screens/ai_talk_screen.dart`, `ai_calling_screen.dart`) powered by `persona_role_companion` & `persona_role_romantic_chat`
   - **AI Text Chat** (`lib/screens/ai_chat_screen.dart`) connected to `/api/ai/text-chat` with persistent conversation history & long-term memory
   - Supports **Hindi, Hinglish, and English** with natural emotional banter, mood awareness, songs/shayari, and voice-call handoff
3. **Interactive Social & Couple Games (`lib/games/game_registry.dart`):**
   - `LoveChemistryGame` (`couple_chemistry`)
   - `RomanticQuizGame` (`romantic_quiz`)
   - `HeartbeatSyncGame` (`heartbeat_sync`)
   - `SecretCrushGame` (`secret_crush`)
   - `NeonDuelGame`, `SpeedTapGame`, `MemoryMatchGame`, `TriviaRushGame`
4. **Wallet, UPI & Host Studio:**
   - Coin wallet, UPI recharge (`upi_recharge_screen.dart`), host earnings & withdrawals (`host_dashboard_screen.dart`, `withdrawal_screen.dart`), and Refer & Earn.

---

## 🏗️ Architecture & Key Modules

| Layer | File / Path | Responsibility |
| :--- | :--- | :--- |
| **API Client** | `lib/services/api_client.dart` | REST auth, JWT, calling, wallet, AI chat |
| **AI Voice Call** | `lib/services/ai_call_service.dart` | LiveKit room connection + DataChannel events |
| **AI Text Chat** | `lib/screens/ai_chat_screen.dart` | Persistent AI companion chat UI |
| **Games Hub** | `lib/games/all_games_screen.dart` | Launches social & couple games via `GameRegistry` |
| **Real-Time Hub** | `lib/services/signalr_service.dart` | Incoming call signaling & direct chat |

---

## 🚀 Run Locally

```powershell
cd flutter_calling_app
flutter pub get
flutter run
```

Ensure `api_puruva` (port `5063`), `livekit` (`7880`), and `ai-agent` are running from the root workspace (`docker compose up -d` or `start_all.bat`).
