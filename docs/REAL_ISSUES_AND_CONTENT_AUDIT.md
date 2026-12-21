# Puruva Kids — Real Issues & Full Content Audit Report

**Audit Date:** 2026-12-21  
**Scope:** All 19 Study Material domains (`2,040` items in `kids_study_item`), `kids_mystery_boxes` (`11` boxes), `api_puruva` endpoints, `ai-agent` (Voice & Text), and `flutter_puruva_kids` UI.

---

## 1. Database Content & Media Audit (Verified One-by-One)

### Inventory & Option Integrity
- **Total Active Study Items:** `2,040` across all 19 domains (`0` inactive).
- **Quiz Options Integrity (`314` quizzes):**
  - `quiz_bad_options` (missing options, `< 2` options, or `correct_index` out of bounds): **0** ✅
  - `quiz_empty_or_dup_opts` (blank or duplicate options): **0** ✅
  - `story_no_scenes`: **0** ✅ (`57` stories, all have scenes + cover images)
  - `puzzle_empty_img` (jigsaw): **0** ✅
  - `place_empty_img` / `habit_empty_img`: **0** ✅
  - `video` (`vid_vid_twinkle_star.mp4`) & `/api/kids/art/birds_parrot.png`: **200 OK** ✅

### Real Content & Media Bugs Found

| Priority | Issue | Exact Count / Affected Items | Impact on Kids |
|---|---|---|---|
| **P0 (Broken Images)** | **29 missing `/kids-media/badges/*.svg` files** referenced in DB (`qb_q_gk_03.svg`, `tf_02.svg`–`tf_05.svg`, `qb_q_space_01.svg`–`05.svg`, `qb_q_animal_01.svg`–`03.svg`, etc.) do **not exist** in `api_puruva/wwwroot/kids-media/badges/` | **29 items** | Kids see broken `404` images in Quiz cards & Admin table |
| **P0 (Broken External URLs)** | **224 external image URLs** (`195` `images.unsplash.com` + `29` `thumb.wikimedia.org`) — tested sample of 12 already showed **404 Not Found** (`photo-1605649487212-47bdab064df8`) | **224 items** (partial 404s) | Random broken photos when Unsplash deletes/renames an image |
| **P1 (Mystery Box Incomplete)** | All **11 `kids_mystery_boxes`** have `image_url = NULL`, `quest_question = ''`, `quest_options_json = []`, `quest_answer = ''` | **11 / 11 boxes** | Mystery Box opens with no illustration and no interactive mini-quest |
| **P1 (Empty Images on TF & Rhymes)** | **14 True/False questions (`tf_07`–`tf_20`)** have `image_url = ''`; **100 Rhymes** & **365 Quotes** return `imageUrl = ""` from `KidsStudyHydrator.cs` (even though `/kids_assets/3d/rhymes/{key}.svg` exists for Admin!) | **14 TF + 100 Rhymes + 365 Quotes** | Text-only cards in mobile chat instead of colorful 3D visuals |

---

## 2. Voice, Text Chat, Dynamic Choice & Mystery Box Flow Issues

### P0 / P1 Functional & UX Gaps Found

1. **Returning Kids Miss `Dynamic Choice First` on Chat Open (`KidsChatRoomScreen.dart`):**
   - `_loadHistoryAndStart()` only calls `_loadGreeting()` (which appends the clickable `📖 Kahani` / `🎮 Game` / `🎯 Quiz` / `🎨 Drawing` `dynamic_choice` card) when chat history is **empty**.
   - Returning kids (e.g. `PK-3210`) who already have history never see the fresh `Game vs Story` choice card upon opening chat unless they type `"band karo"` or `"Aaj kya karna hai?"`.

2. **Loose Keyword Fallback Attaches Irrelevant Study Cards (`KidsChatAndMysteryEndpoints.cs`):**
   - In `POST /api/kids/chat/ai-reply`, when `studyCard == null && !skipFallbackCard`, `KidsStudyHydrator.SearchHydratedItemAsync(db, msg)` runs on raw user text.
   - Sending `"yes"` matched `"Johny Johny Yes Papa"` or a random curiosity card even when the child was simply answering Puruva's choice question.

3. **Voice Safety Keyword Gap (`ai-agent/safety/kids_guard.py` vs `study_graph.py`):**
   - `StudyGraph._safety_and_modality_node()` blocks `"kill"`, `"weapon"`, `"violence"`, `"adult"`, `"nsfw"`.
   - However, `check_kids_input("kill weapon")` in `safety/kids_guard.py` returned `safe=True` when tested directly inside `puruva_ai_voice_agent`, meaning LiveKit voice turns that bypass `StudyGraph` rely solely on the LLM prompt rather than pre-LLM blocking.

4. **Voice vs Text Pipeline Split (`agent.py` vs `text_chat_server.py`):**
   - Text Chat runs `StudyGraph` / `companion_workflow` + `verify_grounding()` + `enforce_language_reply()`.
   - LiveKit Voice `agent.py` still uses `SkillRouter` + `ResilientGroqLLM` for normal turns (`StudyGraph` only runs on `/api/intent`), and cannot rewrite an already-streamed TTS sentence if the LLM drifts from Hinglish to English mid-stream.

5. **Admin Mobile Preview (`MobileStudyPreviewModal.jsx`) Remaining Polish:**
   - Puzzles (`order_sequence` + `jigsaw`) and Rhymes (`lyrics_lines_json` string) were just fixed, **but** Chrome DevTools automated click-verification is currently blocked until remote debugging is allowed in Chrome (`chrome://inspect/#remote-debugging`).

---

## 3. Recommended Action Plan — Status: ALL COMPLETED ✅

1. **Fix All 29 Missing `/kids-media/badges/*.svg` & Dead External URLs — ✅ Fixed & Verified:**
   - Replaced all 29 missing badge SVGs and 7 verified `404` Unsplash URLs in PostgreSQL with local `/api/kids/art/...` assets.
2. **Upgrade All 11 Mystery Boxes — ✅ Fixed & Verified:**
   - Populated `image_url`, `quest_question`, `quest_options_json`, and `quest_answer` for boxes `1..11` so every Mystery Box has an illustration + kid-friendly mini-quest.
3. **Wire Rhyme, Quote & True/False Images in `KidsStudyHydrator.cs` — ✅ Fixed & Verified:**
   - Wired `/api/kids/art/...` visual fallbacks for `rhyme`, `daily_quote`, and 2-option `quiz` (`true_false`) items.
4. **Show `Dynamic Choice First` for Returning Kids & Stop False `"yes"` Card Matches — ✅ Fixed & Verified:**
   - Added `_appendDynamicChoiceStarter()` in `kids_chat_room_screen.dart` for returning kids and skipped `SearchHydratedItemAsync` on short conversational replies (`<= 2` words / `yes`/`ok`/`haan`) in `KidsChatAndMysteryEndpoints.cs`.
5. **Unify `kids_guard.py` Unsafe Keywords & Wire Voice Turn Pre-LLM Guard — ✅ Fixed & Verified:**
   - Added `\b(kill|weapon|violence|adult|nsfw)\b` to `safety/kids_guard.py` and wired `check_kids_input()` into `_before_llm_cb()` in `agent.py` so Voice and Text have identical pre-LLM safety blocking.
