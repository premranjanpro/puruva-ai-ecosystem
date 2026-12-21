# Puruva Kids — Complete Study Materials List (19 Categories)

This document lists all **19 Kids Study Material categories** from the Admin Panel (`Puruva Kids`), along with their **DB Domain / Table**, **MCP Tool**, **Payload Parameters**, and **UI Presentation Flow** (Voice + Chat).

---

## Summary Table (All 19 Study Materials)

| # | Sidebar Name | Emoji | DB Domain (`item_type`) | Detail Table | MCP Tool | UI Presentation Format |
|---|---|---|---|---|---|---|
| 1 | **Greetings & Openers (100+)** | 👋 | `greetings` | `kids_greeting_template` + `kids_greeting_translation` | `build_dynamic_kids_greeting` | Time-of-day & visit-stage greeting + `dynamic_choice` sheet |
| 2 | **Mystery Box** | 🎁 | `mystery_box` | `kids_mystery_boxes` | `open_mystery_box` | Scratch card / surprise chest + quest or voice-unlock (`Got it!`) + stars |
| 3 | **Drawing Studio (100+)** | 🎨 | `drawing_sketch` | `kids_drawing_detail` + `kids_drawing_region` | `get_kids_drawing_sketch` | Step-by-step SVG coloring studio (`regions[]`, `targetColor`) + snapshot submit |
| 4 | **Stories & Scenes** | 📖 | `story` | `kids_story_detail` + `kids_story_scene` | `get_kids_story` | **3-Stage Story:** Cover + Intro (`Start Story ▶`) → Scene 1..N → Golden Moral Card (`+N ⭐`) |
| 5 | **All Quizzes** | ❓ | `quiz` | `kids_quiz_detail` | `get_kids_quiz` | 4-option image/text MCQ or 2-option True/False (`options[]`, `correctIndex`, `hint`, `explanation`) |
| 6 | **Puzzles** | 🧩 | `puzzle` | `kids_puzzle_detail` | `get_kids_puzzle` | Jigsaw swap (`2x2`/`3x2`), Slide/Order sequence (`order_sequence`), or Riddle reveal |
| 7 | **Good & Bad Habits** | 🌟 | `habit` | `kids_habit_detail` | `get_kids_learning_card(kind="habit")` | Yes/No interactive card (`👍 Good Habit` vs `👎 Bad Habit`) + moral tip |
| 8 | **ABC (Alphabets)** | 🔤 | `alphabet` | `kids_alphabet_detail` | `get_kids_learning_card(kind="alphabet")` | Letter + Phonics sound + image + 4-option word quiz |
| 9 | **वर्णमाला (52)** | 🕉️ | `varnamala` | `kids_varnamala_detail` | `get_kids_learning_card(kind="varnamala" \| "swar" \| "vyanjan")` | Swar / Vyanjan letter + pronunciation tip + image + 4-option Hindi word quiz |
| 10 | **Counting (1–100)** | 🔢 | `counting` | `kids_counting_detail` | `get_kids_learning_card(kind="counting")` | Emoji visual counter (`emoji_visual`) + English/Hindi number word + 4-option quiz |
| 11 | **Maths Tables (1–20)** | 🧮 | `maths_table` | `kids_maths_table_detail` | `get_kids_learning_card(kind="maths_table")` | Multiplication prompt (`t × mult = ?`) + Hinglish chant + 4-option quiz |
| 12 | **Weekdays & Months** | 📅 | `calendar` | `kids_calendar_detail` | `get_kids_learning_card(kind="weekdays" \| "months")` | Day/Month flashcard (`name_en`, `name_hi`, `season`, `days_count`, `tip`) |
| 13 | **Clock & Time** | 🕰️ | `clock_lesson` | `kids_clock_detail` | `get_kids_learning_card(kind="clock_time")` | Interactive clock face (`hour:minute`, `svg_url`, `rule_hi`, `speech_script`) |
| 14 | **Curiosity & Riddles** | 🔬 | `curiosity` | `kids_curiosity_detail` | `search_kids_knowledge_vector` / `KidsStudyHydrator` | Question prompt + image + `Tap to Reveal Answer!` (`riddle_reveal`) + fun fact |
| 15 | **Rhymes & Poems (100)** | 🎵 | `rhyme` | `kids_rhyme_detail` | `get_kids_rhyme` | Lyrics card (`lyrics_lines_json`) + rhythmic TTS / singing prompt |
| 16 | **Places & Safari (62)** | 🏛️ | `place` | `kids_place_detail` | `emit_godot_world_command` / `KidsStudyHydrator` | Place photo + city + fun fact + Yes/No (`👀 Dekha Hai!` / `🧐 Nahi Dekha`) |
| 17 | **Phonics & Reading** | 📚 | `reading_word` | `kids_reading_detail` | `get_kids_learning_card` | Word + syllables + Hindi meaning + **Voice-unlock (`🎙️ Bolo "<word>"` → green `Got it!`)** |
| 18 | **365 Daily Quotes** | 💬 | `daily_quote` | `kids_quote_detail` | `KidsStudyHydrator` | English + Hindi quote + `kid_takeaway` + TTS read-aloud |
| 19 | **Videos & Instruments** | 🎬 | `media` (`video`, `instrument`) | `kids_media_detail` | `get_kids_media` | **Video:** In-chat `VideoPlayerBubble` (`videoUrl`)<br>**Instrument:** Interactive `InstrumentPadBubble` (Piano/Drum/Tabla notes) |

---

## Presentation Flow Notes (Voice + Chat Sync)

1. **Dynamic Choice First (`dynamic_choice`):** On open/greeting or exit (`"band karo"`), Puruva presents clickable emoji options (`📖 Story`, `🎮 Game`, `🎯 Quiz`, `🎨 Drawing`) so the child can **tap or speak**.
2. **Parameter-Driven Cards:** Every study item renders strictly from its hydrated payload (`bubbleType`, `scenes[]`, `options[]`, `regions[]`, `speakKeyword`, `videoUrl`, etc.).
3. **Voice-First Unlock:** Flashcards / Mystery Box / Reading words with a `speakKeyword` show **`🎙️ Bolo "<keyword>"`** first, then unlock green **`✅ Got it! (+N ⭐)`** + **`Next 👉`** on the right once spoken or typed.
4. **Adaptive Progression & Grounding:** LangGraph (`StudyGraph`) adapts group size (`2–10`) and hints (`1–3`), while `GroundingGuard` enforces child safety, 768-d RAG grounding, and profile language (`Hinglish` / `Hindi` / `English`).
