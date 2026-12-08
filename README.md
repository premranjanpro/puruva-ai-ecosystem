<div align="center">

# 🌟 Puruva AI Ecosystem

**Real-Time AI Voice, Lovable Companion & 3D Interactive Kids Learning Platform**

[![LiveKit WebRTC](https://img.shields.io/badge/LiveKit-WebRTC%20Realtime-00D4FF?style=for-the-badge&logo=webrtc&logoColor=white)](https://livekit.io)
[![Flutter](https://img.shields.io/badge/Flutter-2%20Mobile%20Apps-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Godot 4.3](https://img.shields.io/badge/Godot-4.3%203D%20Worlds-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org)
[![ASP.NET Core 9](https://img.shields.io/badge/.NET%209-REST%20%2B%20SignalR-512BD4?style=for-the-badge&logo=dotnet&logoColor=white)](https://dotnet.microsoft.com)
[![LangGraph + MCP](https://img.shields.io/badge/AI%20Stack-LangGraph%20%2B%20MCP-10B981?style=for-the-badge&logo=python&logoColor=white)](https://modelcontextprotocol.io)
[![PostgreSQL 16](https://img.shields.io/badge/PostgreSQL%2016-pgvector%20RAG-336791?style=for-the-badge&logo=postgresql&logoColor=white)](https://www.postgresql.org)

*A unified real-time AI platform powering two flagship mobile experiences: **Puruva 3D AI Companion** for children and **Lovable AI Voice & Social Calling** for young adults.*

</div>

---

## 🎯 Two Flagship Experiences, One Unified Brain

| App | Target Audience | Core Experience |
| :--- | :--- | :--- |
| **[`flutter_puruva_kids/`](./flutter_puruva_kids/README.md)** | **Kids (Ages 3–12)** | **One Unified Puruva AI Companion** (`persona_role_kids_learning`) — Talk, Teacher (ABC, Hindi Varnamala, Maths, Science), Daily Mystery Box, Safe Kids Audio/Video Social Play, & **Godot 4.3 3D Worlds** (Zoo, School, Park, City, Hill Station, Jungle, Space). |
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

- **Unified Kids Character (Zero Bot Switching):** Children always interact with **Puruva**, who seamlessly switches between **Talk → Teacher → Game → 3D Explorer** modes based on context.
- **Real AI Everywhere (No Hardcoded Replies):** Both live voice calls (`LiveKit`) and text chat (`/api/ai/text-chat`) are powered by **LangGraph + MCP + RAG + Groq LLM**.
- **Godot 4.3 3D World Bridge:** Structured JSON commands (`enter_world`, `puruva_action`, `highlight_object`) and live 3D tap events (`object_interacted`, `puzzle_completed`) stream in real time between AI and Godot.
- **Strict Multi-App Safety (`app_type` Isolation):** Sharing one `.NET 9` API and LiveKit cluster while keeping `puruva_kids` and `calling_adult` strictly isolated — children can never access adult personas, wallet/UPI, or host calling.
- **Built for Scale:** Stateless FastAPI + LiveKit horizontal workers, Redis-backed SignalR, and PostgreSQL `pgvector` indexes.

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
| **[`docs/KIDS_E2E_PRODUCT_PLAN.md`](./docs/KIDS_E2E_PRODUCT_PLAN.md)** | E2E Kids Social Audio/Video Calling, CC0 3D & Study Resources, Mystery/Puzzle Box & Dual-Tier Memory Plan |

---

## 🚀 Quick Start (Docker-First Stack)

All backend, AI, database, WebRTC, and Admin services run in **Docker Compose** (`postgres` with `pgvector`, `redis`, `livekit`, `api`, `ai-brain`, `ai-voice-agent`, and `admin`).

### 1. Configure Environment & Start All Services
```powershell
cp .env.example .env
# Edit .env and add your GROQ_API_KEY
docker compose up -d --build
```

| Service | Container | Port | Purpose |
| :--- | :--- | :--- | :--- |
| **Admin Dashboard** | `puruva_admin` | `http://localhost:3000` | React + Vite Admin (Calling & Kids Workspaces) |
| **Core API** | `puruva_api` | `http://localhost:5063` | ASP.NET Core 9 REST + SignalR + LiveKit Tokens |
| **AI Text Brain** | `puruva_ai_brain` | `http://localhost:8090` | FastAPI + LangGraph + MCP + RAG Server |
| **AI Voice Agent** | `puruva_ai_voice_agent` | — | LiveKit Real-Time Voice Worker |
| **LiveKit Server** | `puruva_livekit` | `ws://localhost:7880` | WebRTC Audio & DataChannel |
| **PostgreSQL 16** | `puruva_postgres` | `5432` | `pgvector` + Persistent Memory & Progress |
| **Redis 7** | `puruva_redis` | `6379` | SignalR Backplane & Caching |

### 2. Run Mobile Apps (Flutter)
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
