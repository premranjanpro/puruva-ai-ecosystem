# Puruva Kids — End-to-End Product & Engineering Plan

> **Role:** Project Manager & Lead Architect Blueprint  
> **Target App:** `flutter_puruva_kids` + `godot/` + `ai-agent/` + `api_puruva/`

---

## 1. Product Vision (Next-Level Kids Experience)

1. **Safe Kids-to-Kids Social Calling (Audio + Video) & Online Games:**
   - **Random Safe Match:** Kids can match with another child in the **same age band** (`5–7`, `8–10`, `11–12`) for moderated Audio/Video calls + co-op mini-games (Memory Match, Trivia Rush, Puzzle Race).
   - **Make Friends (Friend Code):** Kids can add friends via a parent-approved **6-digit Friend Code** and call them directly (Audio + Video).
   - **Zero Adult Mixing:** Enforced at API + JWT (`X-App-Type: puruva_kids`) + LiveKit room level.

2. **Real 3D Adventure Worlds (Godot 4.3) with Mystery Box, Puzzle Box & Next Level:**
   - **Worlds:** **Zoo**, **Jungle**, **Park**, **City**, **Hill Station**, **School**, **Space**.
   - **Core Loop per Level:** Explore 3D landmarks → Open **Mystery Box** (clue/fact) → Solve **Puzzle Box** (interactive study question/riddle) → Unlock **Next Level** + earn Stars.

3. **Dual-Tier Kids Memory (Short-Term + Long-Term):**
   - **Short-Term Memory:** Tracks current conversation turns, active 3D world, last tapped object/animal, and recent quiz mistakes in-session.
   - **Long-Term Memory:** Persists child's name, age group, favorite world, stars, completed topics, and next recommendation in PostgreSQL (`kids_learning_progress` + `ai_user_memory` + `memory_embeddings`).

---

## 2. Copyright-Free (CC0 / Open-License) Resource Sourcing

| Resource Type | Recommended Source | License | How to Use in Puruva |
| :--- | :--- | :--- | :--- |
| **3D Nature, Park, Zoo, Jungle, Hill Station** | [Kenney.nl Nature Kit](https://kenney.nl/assets/nature-kit) & [Quaternius Ultimate Nature](https://quaternius.com) | **CC0 (Public Domain)** | Export `.glb` into `godot/assets/3d/{park,jungle,hill_station}/` |
| **3D City, Buildings, Vehicles** | [Kenney.nl City Kit (Suburban/Roads)](https://kenney.nl/assets/city-kit-suburban) | **CC0 (Public Domain)** | Export `.glb` into `godot/assets/3d/city/` |
| **3D Mystery Box, Puzzle Box, Props** | [Kenney.nl Platformer Kit](https://kenney.nl/assets/platformer-kit) & [Poly Pizza (CC0 filter)](https://poly.pizza) | **CC0 (Public Domain)** | Mystery Chests, Stars, Keys, Doors |
| **3D Characters & Animals** | [Quaternius Cute Monsters / Animals](https://quaternius.com) | **CC0 (Public Domain)** | Animated `.glb` characters & animals |
| **Study Material (Class 1–5)** | **NCERT / DIKSHA** Open Textbooks + **NASA Open APIs** + **Wikimedia Commons** | **Open Educational / CC0** | Structured into `ai-agent/data/kids/` & indexed in `CurriculumLoader` |

---

## 3. Execution Sprints

| Sprint | Scope | Status |
| :--- | :--- | :--- |
| **Sprint 1 (Now)** | Dual-tier Kids Memory (`kids_memory_service.py`), Safe Kids Friend/Random Audio-Video Matchmaking API (`KidsSocialEndpoints.cs`), Godot Mystery/Puzzle Box & Next Level Progression (`level_progression_manager.gd`), + Park/City/Hill Station world scripts. | **In Progress** |
| **Sprint 2** | Flutter Kids Friend/Random Video Call UI + Enhanced Interactive Question & Mystery Box Bottom Sheet. | Planned |
| **Sprint 3** | Download & bundle Kenney CC0 `.glb` packs into `godot/assets/3d/{park,city,hill_station}/` and export `.pck` bundles. | Planned |
| **Sprint 4** | Live moderation & parent consent dashboard in `PuruvaKidsAdmin.jsx`. | Planned |
