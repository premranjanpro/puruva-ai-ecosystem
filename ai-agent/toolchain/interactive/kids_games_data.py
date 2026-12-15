"""Static rotation/game metadata only — ALL curriculum datasets load live from PostgreSQL API via KidsContentClient."""

import logging
from typing import Dict, Any, List

logger = logging.getLogger("toolchain.interactive.kids_games")

# Empty legacy placeholders kept only for backward-compatible symbol imports while mixins query KidsContentClient live.
CURIOSITY_BANK: List[Dict[str, Any]] = []
RIDDLES_BANK: List[Dict[str, Any]] = []
GOOD_HABITS: List[Dict[str, Any]] = []
ROLEPLAY_MISSIONS: List[Dict[str, Any]] = []
KIDS_VIDEOS: Dict[str, Any] = {}
HINDI_VARNAMALA: Dict[str, Any] = {}
VARNAMALA_LETTERS: List[str] = []
COUNTING_1_TO_100: List[Dict[str, Any]] = []
GOOD_AND_BAD_HABITS: List[Dict[str, Any]] = []
DAILY_QUOTES_365: List[Dict[str, Any]] = []
MUSICAL_DATASET: Dict[str, Any] = {}
HINDI_READING_WORDS: List[Dict[str, Any]] = []
ENGLISH_READING_WORDS: List[Dict[str, Any]] = []
PRIMARY_CLASS2_VOCABULARY: List[Dict[str, Any]] = []

JIGSAW_PUZZLES: Dict[str, Dict[str, Any]] = {
    "elephant": {
        "id": "elephant", "name_hindi": "Haathi", "name_english": "Elephant",
        "spelling": "E-L-E-P-H-A-N-T",
        "image_url": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
        "fact": "Haathi apni soond se paani peeta hai aur sabse bada janwar hai!", "sound": "Paaooon!",
    },
    "lion": {
        "id": "lion", "name_hindi": "Sher", "name_english": "Lion",
        "spelling": "L-I-O-N",
        "image_url": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
        "fact": "Sher jungle ka raja hai!", "sound": "Grrr roar!",
    },
}

PHOTO_MEMORY_ITEMS: List[Dict[str, str]] = [
    {"id": "lion", "label": "Sher 🦁", "image_url": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=400"},
    {"id": "elephant", "label": "Haathi 🐘", "image_url": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=400"},
    {"id": "peacock", "label": "Mor 🦚", "image_url": "https://images.unsplash.com/photo-1536514498073-50e69d39c6cf?w=400"},
    {"id": "mango", "label": "Aam 🥭", "image_url": "https://images.unsplash.com/photo-1553279768-865429fa0078?w=400"},
]

TOPIC_ROTATION_CATALOG: List[Dict[str, Any]] = [
    {"id": "visual_quiz", "title": "Animal Photo Quiz", "badge": "QUIZ 🧩", "icon": "🦁", "description": "Photos dekh kar sahi janwar pehchano!", "tool": "start_visual_image_quiz"},
    {"id": "drawing_paint", "title": "Drawing Studio (100+)", "badge": "DRAWING 🎨", "icon": "🎨", "description": "Sketches mein color fill aur brush paint karo!", "tool": "open_painting_canvas"},
    {"id": "weekdays", "title": "7 Weekdays (Hindi & English)", "badge": "WEEKDAYS 📅", "icon": "📅", "description": "Sunday se Saturday tak!", "tool": "teach_weekdays"},
    {"id": "months", "title": "12 Months (Hindi & English)", "badge": "MONTHS 🗓️", "icon": "🗓️", "description": "January se December aur seasons!", "tool": "teach_months"},
    {"id": "clock_time", "title": "Watch & Time Reading", "badge": "CLOCK ⏰", "icon": "⏰", "description": "Concept se Basic, Half/Quarter aur Exact Time!", "tool": "teach_clock_time"},
    {"id": "hindi_varnamala", "title": "Hindi Varnamala (अ-ज्ञ)", "badge": "HINDI 🕉️", "icon": "🕉️", "description": "Swar aur Vyanjan seekhein!", "tool": "teach_hindi_varnamala"},
    {"id": "maths_tables", "title": "Maths & Pahade", "badge": "MATHS 🔢", "icon": "🔢", "description": "Ginti aur pahade masti me seekhein!", "tool": "teach_maths_tables"},
    {"id": "good_habit", "title": "Good vs Bad Habits", "badge": "HABITS 🌟", "icon": "🌟", "description": "Brushing aur healthy food superhero habits!", "tool": "teach_good_and_bad_habit"},
    {"id": "story_time", "title": "Kahani Time", "badge": "STORY 📖", "icon": "📖", "description": "Sundar naitik kahaniyaan!", "tool": "narrate_story"},
]
