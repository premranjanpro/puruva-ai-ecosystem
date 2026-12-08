<div align="center">

# 🌟 Puruva AI Ecosystem

**Real-Time AI Voice, Lovable Companion & 3D Interactive Kids Learning Platform**

[![LiveKit WebRTC](https://img.shields.io/badge/LiveKit-WebRTC%20Realtime-00D4FF?style=for-the-badge&logo=webrtc&logoColor=white)](https://livekit.io)
[![Flutter](https://img.shields.io/badge/Flutter-2%20Mobile%20Apps-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Godot 4.3](https://img.shields.io/badge/Godot-4.3%203D%20Worlds-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org)
[![ASP.NET Core 9](https://img.shields.io/badge/.NET%209-REST%20%2B%20SignalR-512BD4?style=for-the-badge&logo=dotnet&logoColor=white)](https://dotnet.microsoft.com)
[![LangGraph + MCP](https://img.shields.io/badge/AI%20Stack-LangGraph%20%2B%20MCP-10B981?style=for-the-badge&logo=python&logoColor=white)](https://modelcontextprotocol.io)
[![PostgreSQL 16](https://img.shields.io/badge/PostgreSQL%2016-pgvector%20RAG-336791?style=for-the-badge&logo=postgresql&logoColor=white)](https://www.postgresql.org)

*Ek hi unified platform par do flagship mobile experiences: bachon ke liye **Puruva 3D AI Companion** aur young/adults ke liye **Lovable AI Voice & Social Calling**.*

</div>

---

## 🎯 Two Flagship Experiences, One Unified Brain

| App | Target Audience | Core Experience |
| :--- | :--- | :--- |
| **[`flutter_puruva_kids/`](./flutter_puruva_kids/README.md)** | **Kids (Ages 3–12)** | **One Unified Puruva AI Companion** (`persona_role_kids_learning`) — Talk, Teacher (ABC, Hindi Varnamala, Maths, Science), Games, Stories, & **Real Godot 4.3 3D Worlds** (Zoo, School, Jungle, Space). |
| **[`flutter_calling_app/`](./flutter_calling_app/README.md)** | **Young & Adults (18+)** | **Real-Time Host/Peer Voice Calling** + **Lovable AI Companion** (Voice + Text Chat with memory, mood awareness, shayari/songs) + Social/Couple Games (`LoveChemistry`, `RomanticQuiz`, `SecretCrush`, `HeartbeatSync`). |

---

## 🧠 System Architecture (Real AI + 3D + WebRTC)

```mermaid
flowchart TB
    subgraph Mobile["Flutter Mobile Apps"]
        KIDS["flutter_puruva_kids<br/>Unified Puruva + Godot 4.3 3D"]
        CALL["flutter_calling_app<br/>Host Calling + Lovable AI + Games"]
    end

    subgraph Realtime["Real-Time Transport & Backend"]
        LK["LiveKit Server (WebRTC Audio + DataChannel)<br/>Port 7880"]
        API["api_puruva (.NET 9 + SignalR + Auth)<br/>Port 5063 · app_type Isolation"]
        ADMIN["admin_puruva (React + Vite)<br/>Kids & Calling Admin"]
    end

    subgraph AIBrain["Python AI Brain (ai-agent)"]
        VOICE["LiveKit Voice Agent<br/>Groq STT/LLM + Edge/Sarvam/Kokoro TTS"]
        TEXT["FastAPI AI Brain (text_chat_server.py)<br/>Port 8090"]
        WF["LangGraph Stateful Workflows<br/>Safety Guard → Mode Router → RAG/MCP → LLM"]
        MCP["Official MCP Server (puruva_mcp.py)<br/>Godot · Curriculum · Games · Memory"]
        RAG["Multilingual Embeddings & RAG<br/>Hindi + English + Hinglish"]
    end

    DB[("PostgreSQL 16 + pgvector + Redis<br/>Users · Memory · Learning Progress · Embeddings")]

    KIDS <-->|"Voice + Godot Events"| LK
    KIDS <-->|"MethodChannel / EventChannel"| GODOT["Godot 4.3 Android Engine"]
    CALL <-->|"Voice Calls"| LK
    KIDS & CALL <-->|"REST + SignalR"| API
    ADMIN <--> API

    LK <--> VOICE
    API <-->|"/api/ai/text-chat"| TEXT
    VOICE & TEXT --> WF
    WF --> MCP
    WF --> RAG
    MCP & RAG & API --> DB
```

---

## 🔥 What Makes This Platform Stand Out

- **Unified Kids Character (Zero Bot Switching):** Bachcha hamesha apni **Puruva** se baat karta hai; Puruva context ke hisaab se seamlessly **Talk → Teacher → Game → 3D Explorer** modes switch karti hai.
- **Real AI Everywhere (No Hardcoded Replies):** Voice calls (`LiveKit`) aur Text Chat (`/api/ai/text-chat`) dono **LangGraph + MCP + RAG + Groq LLM** pipeline se chalte hain.
- **Godot 4.3 3D World Bridge:** Structured JSON commands (`enter_world`, `puruva_action`, `highlight_object`) aur live 3D tap events (`object_interacted`, `puzzle_completed`) AI aur Godot ke beech real-time flow karte hain.
- **Strict Multi-App Safety (`app_type` Isolation):** Ek hi `.NET 9` API aur LiveKit cluster share karte hue bhi `puruva_kids` aur `calling_adult` strictly isolated hain — bachon ko kabhi adult personas, wallet/UPI, ya host calling expose nahi hoti.
- **Built for Scale:** Stateless FastAPI + LiveKit horizontal workers, Redis-backed SignalR, aur PostgreSQL `pgvector` indexes.

---

## 📦 Monorepo Structure

```text
puruva-ai-ecosystem/
├── flutter_puruva_kids/        # Kids AI Companion + Godot 4.3 Android Bridge
├── flutter_calling_app/        # Young/Adult Calling, Games & Lovable AI App
├── ai-agent/                   # Python AI Brain (LiveKit, LangGraph, FastMCP, RAG, Training)
│   ├── mcp_server/             # Official MCP Tool Server (puruva_mcp.py)
│   ├── workflows/              # LangGraph Stateful Workflows (companion_workflow.py)
│   ├── personas/               # Unified Puruva Kids & Companion Personas
│   ├── toolchain/              # Modular LiveKit @ai_callable Tool Registry
│   ├── rag/                    # Deterministic Multilingual Embeddings & Vector Store
│   ├── data/                   # Study Material (ABC, Varnamala, Math, Stories, Shayari)
│   ├── training/               # SFT Datasets & Unsloth Fine-Tuning Scripts
│   └── text_chat_server.py     # FastAPI AI Brain HTTP Service (Port 8090)
├── api_puruva/                 # ASP.NET Core 9 API + SignalR + LiveKit Token Service
├── admin_puruva/               # React + Vite Admin Dashboard
├── godot/                      # Godot 4.3 3D Worlds (Zoo, School, Jungle, India, Space)
├── database/                   # PostgreSQL 16 + pgvector Migrations
├── infra/ & livekit-server/    # Docker & LiveKit Server Config
└── docs/                       # Deep-Dive Architecture & Integration Guides
```

---

## 📚 Deep-Dive Documentation

| Document | What's Inside |
| :--- | :--- |
| **[`PROJECT_MASTER_ARCHITECTURE.md`](./PROJECT_MASTER_ARCHITECTURE.md)** | Full codebase audit, Shared vs Separate API/Admin blueprint, MCP + LangGraph + Embeddings design, & Phase 1–6 Roadmap |
| **[`docs/API_AND_ADMIN_GUIDE.md`](./docs/API_AND_ADMIN_GUIDE.md)** | `.NET 9` endpoints, `app_type` isolation, SignalR + LiveKit flow, & DB schema |
| **[`docs/GODOT_3D_BRIDGE_GUIDE.md`](./docs/GODOT_3D_BRIDGE_GUIDE.md)** | Godot 4.3 AAR + Kotlin `MethodChannel`/`EventChannel` + `AIBridge.gd` JSON contract |
| **[`docs/AI_AGENT_AND_STUDY_MATERIAL.md`](./docs/AI_AGENT_AND_STUDY_MATERIAL.md)** | Unified Puruva agent, Lovable Companion AI, RAG curriculum, & fine-tuning |

---

## 🚀 Quick Start (Local Development)

### 1. Start Core Infrastructure (`postgres`, `redis`, `livekit`, `api`)
```powershell
docker compose up -d
```

### 2. Start Python AI Brain (Voice + Text Chat)
```powershell
cd ai-agent
.\venv\Scripts\activate
# Terminal A: LiveKit Real-Time Voice Worker
python agent.py dev
# Terminal B: FastAPI LangGraph + MCP Text Chat Server (Port 8090)
python text_chat_server.py
```

### 3. Start Admin Dashboard
```powershell
cd admin_puruva
npm install
npm run dev
```

### 4. Run Mobile Apps
```powershell
# Kids 3D Companion App
cd flutter_puruva_kids ; flutter pub get ; flutter run

# Young/Adult Calling & Lovable AI App
cd flutter_calling_app ; flutter pub get ; flutter run
```

---

<div align="center">

Built with ❤️ for **Puruva AI Ecosystem**

</div>
