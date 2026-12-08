# 💻 PruvaVoice Admin Web Dashboard

[![React](https://img.shields.io/badge/React-18.x-61DAFB?style=for-the-badge&logo=react&logoColor=black)](https://reactjs.org/)
[![Vite](https://img.shields.io/badge/Vite-5.x-646CFF?style=for-the-badge&logo=vite&logoColor=white)](https://vitejs.dev/)
[![JavaScript](https://img.shields.io/badge/JavaScript-ES6+-F7DF1E?style=for-the-badge&logo=javascript&logoColor=black)](https://developer.mozilla.org/)
[![CSS3](https://img.shields.io/badge/CSS3-Modern_Glassmorphism-1572B6?style=for-the-badge&logo=css3&logoColor=white)](https://www.w3.org/Style/CSS/)
[![License](https://img.shields.io/badge/License-Proprietary-red?style=for-the-badge)]()

A sleek, responsive, and real-time administrative command center for the PruvaVoice communication ecosystem. Features live call session inspection, AI persona dialogue telemetry, manual UPI recharge verification with payment receipt inspection, and global system configuration.

---

## ✨ Key Features

### 1. Live Call Dialogue & Telemetry Inspector (`/user_calls`)
- **Exact Persona Identity Resolution**: Automatically detects persona identity from the session room name and metadata, displaying exact names and icons:
  - `🚖 Cab Booking Assistant`
  - `💼 HR Job Screening Specialist`
  - `🎯 HR Job Interviewer`
  - `🧸 Kids Learning Buddy`
  - `💖 Romantic Companion`
  - `🌿 Parents Care Assistant`
  - `🗣️ Spoken English Coach`
- **Real-Time Spoken Dialogue Bubbles**: Displays the complete conversation turn-by-turn between the User (`👤 user_5724`) and AI (`🤖 Kids Learning Buddy`).
- **Telemetry Indicators**: Real-time duration timer, LLM model info (`qwen/qwen3.8-27b`), STT engine, and status chips (`CONNECTED`, `ENDED`).
- **30-Second Polling & Manual Refresh**: When viewing an active call, auto-polls every 30 seconds to fetch new dialogue turns without requiring WebSocket overhead. Includes a manual `🔄 Refresh` button with animated spin.
- **Direct Recording Audio Player**: Listen to the recorded call audio directly inside the browser.

### 2. Manual UPI Recharge Management (`/payments`)
- **UTR & Receipt Verification**: Inspect customer-submitted 12-digit UTR numbers alongside uploaded payment screenshot receipts.
- **One-Click Approval / Rejection**: Approve verified requests to immediately credit the user's wallet balance, or reject fraudulent submissions with custom admin remarks.
- **Real-time Filter Tabs**: Filter requests by `ALL`, `PENDING`, `APPROVED`, and `REJECTED`.

### 3. AI Personas & Visibility Controls (`/ai-settings`)
- **Global Visibility Modes**: Configure whether AI calling is accessible to:
  - `All Users`: Global public rollout.
  - `None`: Feature disabled for maintenance.
  - `Whitelist`: Limited to specific test phone numbers or User IDs.
  - `Blacklist`: Accessible to everyone except blacklisted accounts.

### 4. Platform Analytics & User Management
- View active calls count, total platform minutes, wallet transaction history, and host payout requests.

---

## 📁 Project Structure

```
hello_admin/
├── src/
│   ├── components/         # Modal components (Call Telemetry, UPI Receipt Viewer)
│   ├── App.jsx             # Main router, navigation sidebar & views
│   ├── main.jsx            # React root mount
│   └── style.css           # Premium dark-mode glassmorphism styling
├── index.html              # HTML entry point with Google Outfit font
├── package.json            # Node.js dependencies & scripts
└── vite.config.js          # Vite development server configuration
```

---

## 🚀 Getting Started

### Prerequisites
- [Node.js 18+](https://nodejs.org/)
- npm / yarn / pnpm

### Installation & Run

1. **Clone the repository**:
   ```bash
   git clone https://github.com/premranjanpro/hello_admin.git
   cd hello_admin
   ```

2. **Install dependencies**:
   ```bash
   npm install
   ```

3. **Start development server**:
   ```bash
   npm run dev
   ```
   The dashboard will be available at **`http://localhost:3000`** (configured in `vite.config.js`).

4. **Production Build**:
   ```bash
   npm run build
   ```
   Generates optimized static assets in the `dist/` directory ready to serve via Nginx, Caddy, or Cloudflare Pages.

---

## 🛡️ License
Private & Proprietary. All Rights Reserved.
