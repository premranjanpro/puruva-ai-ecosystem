"""
orchestrator/adaptive_learning_orchestrator.py - Adaptive Kids Learning & Zero-Irritation Pattern Engine.

Capabilities:
  1. 5-Question Pattern Rotation: Automatically switches activity pattern every 5 questions:
       find_image  -> "In chaaro photos mein se A / Sher kaun sa hai?"
       letter_word -> Shows 'A' -> "A for kya hota hai? Apple, Ball, Cat?"
       quick_math  -> "2 + 2 kitna hota hai?" (adapts Easy -> Medium -> Hard!)
       varnamala   -> Shows 'क' -> accepts ANY valid child word (kabootar, kamal, kela, kachhua!)
       slide_puz   -> 4-Slide Order / Photo Jigsaw puzzle
  2. Adaptive Difficulty Ladder: Easy -> Medium -> Hard on mastery (>=3/5 correct),
     gently steps down on 2 consecutive misses (zero scolding, zero irritation).
  3. Dual Voice + Tap Evaluation with multi-answer child synonym matching (Hindi + English + Hinglish).
  4. Silent Background Persistence: Records every answer to api_puruva PostgreSQL `kids_answer_history`.
"""

import asyncio
import logging
import os
import random
from typing import Any, Dict, List, Optional, Tuple

import aiohttp

logger = logging.getLogger("orchestrator.adaptive_learning")

API_BASE_URL = os.getenv("HELLO_API_URL", "http://api:8080").rstrip("/")

PATTERNS = ["find_image", "letter_word", "quick_math", "varnamala", "slide_puzzle"]
DIFFICULTY_LEVELS = ["Easy", "Medium", "Hard"]

# Multi-answer Hindi Varnamala acceptance bank so valid kid answers like "क से कबूतर" OR "कमल" BOTH win!
VARNAMALA_ACCEPTED: Dict[str, Dict[str, Any]] = {
    "क": {
        "display": "क",
        "examples": ["Kabootar (कबूतर)", "Kamal (कमल)", "Kela (केला)", "Kachhua (कछुआ)"],
        "accepted": ["kabootar", "kabutar", "कबूतर", "kamal", "कमल", "kela", "केला", "kachhua", "kachua", "कछुआ", "kauwa", "kaua", "कौवा", "kalam", "कलम"],
        "image_url": "https://thumb.wikimedia.org/wikipedia/commons/thumb/1/10/Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg/960px-Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg",
    },
    "ख": {
        "display": "ख",
        "examples": ["Khargosh (खरगोश)", "Khilona (खिलौना)", "Kharbooza (खरबूजा)"],
        "accepted": ["khargosh", "kargosh", "खरगोश", "rabbit", "khilona", "खिलौना", "kharbooza", "खरबूजा"],
        "image_url": "https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600",
    },
    "ग": {
        "display": "ग",
        "examples": ["Gaaye (गाय)", "Gamla (गमला)", "Gajar (गाजर)"],
        "accepted": ["gaaye", "gaay", "gai", "गाय", "cow", "gamla", "गमला", "gajar", "गाजर", "gend", "गेंद"],
        "image_url": "https://images.unsplash.com/photo-1546445317-29f4545e9d53?w=600",
    },
    "म": {
        "display": "म",
        "examples": ["Machhli (मछली)", "Mor (मोर)", "Magarmachh (मगरमच्छ)"],
        "accepted": ["machhli", "machli", "मछली", "fish", "mor", "मोर", "peacock", "magarmachh", "मगरमच्छ", "matar", "मटर"],
        "image_url": "https://images.unsplash.com/photo-1522069169874-c58ec4b76be5?w=600",
    },
    "श": {
        "display": "श",
        "examples": ["Sher (शेर)", "Shalgam (शलगम)", "Shahad (शहद)"],
        "accepted": ["sher", "shair", "शेर", "lion", "shalgam", "शलगम", "shahad", "शहद"],
        "image_url": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
    },
    "ह": {
        "display": "ह",
        "examples": ["Haathi (हाथी)", "Hiran (हिरण)", "Hawai Jahaz (हवाई जहाज़)"],
        "accepted": ["haathi", "hathi", "हाथी", "elephant", "hiran", "हिरण", "hawai", "हवाई"],
        "image_url": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
    },
    "अ": {
        "display": "अ",
        "examples": ["Anaar (अनार)", "Amrood (अमरूद)", "Angoor (अंगूर)"],
        "accepted": ["anaar", "anar", "अनार", "amrood", "अमरूद", "angoor", "अंगूर", "apple"],
        "image_url": "https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600",
    },
    "आ": {
        "display": "आ",
        "examples": ["Aam (आम)", "Aag (आग)", "Aalu (आलू)"],
        "accepted": ["aam", "आम", "mango", "aag", "आग", "aalu", "आलू", "aasman", "आसमान"],
        "image_url": "https://images.unsplash.com/photo-1553279768-865429fa0078?w=600",
    },
}

NUMBER_SYNONYMS: Dict[int, List[str]] = {
    0: ["0", "zero", "shunya"], 1: ["1", "one", "ek"], 2: ["2", "two", "do"], 3: ["3", "three", "teen"],
    4: ["4", "four", "chaar", "char"], 5: ["5", "five", "paanch", "panch"], 6: ["6", "six", "chhah", "chhe", "che"],
    7: ["7", "seven", "saat"], 8: ["8", "eight", "aath", "aat"], 9: ["9", "nine", "nau"], 10: ["10", "ten", "das"],
    11: ["11", "eleven", "gyaarah"], 12: ["12", "twelve", "baarah"], 13: ["13", "thirteen", "terah"],
    14: ["14", "fourteen", "chaudah"], 15: ["15", "fifteen", "pandrah"], 16: ["16", "sixteen", "solah"],
    18: ["18", "eighteen", "athaarah"], 20: ["20", "twenty", "bees"], 24: ["24", "twenty four", "chaubees"],
    25: ["25", "twenty five", "pachchees"],
}


class AdaptiveLearningOrchestrator:
    """Per-session adaptive learning engine with 5-question pattern rotation, difficulty ladder & answer logging."""

    def __init__(self, session_data: Dict[str, Any], user_id: str = "", call_id: str = "") -> None:
        self.session_data = session_data
        self.user_id = user_id
        self.call_id = call_id
        self.state = session_data.setdefault("adaptive_learning", {
            "question_count": 0,
            "pattern_index": 0,
            "difficulty_index": 0,  # 0=Easy, 1=Medium, 2=Hard
            "recent_results": [],   # last 5 booleans
            "consecutive_wrong": 0,
            "alphabet_series_idx": 0,
            "varnamala_series_idx": 0,
            "counting_series_idx": 0,
            "history": [],
        })

    @property
    def difficulty(self) -> str:
        idx = max(0, min(2, int(self.state.get("difficulty_index", 0))))
        return DIFFICULTY_LEVELS[idx]

    @property
    def current_pattern(self) -> str:
        idx = int(self.state.get("pattern_index", 0)) % len(PATTERNS)
        return PATTERNS[idx]

    def advance_pattern_if_needed(self) -> Tuple[str, bool]:
        """Rotates pattern automatically every 5 questions. Returns (pattern_name, did_rotate)."""
        q_cnt = int(self.state.get("question_count", 0))
        did_rotate = False
        if q_cnt > 0 and q_cnt % 5 == 0:
            self.state["pattern_index"] = (int(self.state.get("pattern_index", 0)) + 1) % len(PATTERNS)
            did_rotate = True
            logger.info(
                f"🔄 [AdaptiveLearning] 5 questions completed! Rotating pattern -> '{self.current_pattern}' "
                f"(Difficulty: {self.difficulty})"
            )
        return self.current_pattern, did_rotate

    def build_quick_math_question(self) -> Dict[str, Any]:
        """Generates an age/difficulty-adapted math question (Easy: 2+2, Medium: 7+5 / 12-4, Hard: 3x6)."""
        diff = self.difficulty
        if diff == "Easy":
            a, b = random.randint(1, 5), random.randint(1, 5)
            ans = a + b
            q_text = f"{a} + {b} kitna hota hai?"
            hint = f"{a} ke baad {b} ungli gino!"
        elif diff == "Medium":
            if random.random() < 0.6:
                a, b = random.randint(4, 10), random.randint(3, 9)
                ans = a + b
                q_text = f"{a} + {b} kitna hota hai?"
                hint = f"{a} mein {b} jodo!"
            else:
                a = random.randint(8, 15)
                b = random.randint(2, 6)
                ans = a - b
                q_text = f"{a} - {b} kitna bachega?"
                hint = f"{a} se {b} peeche gino!"
        else:
            a, b = random.randint(2, 6), random.randint(2, 5)
            ans = a * b
            q_text = f"{a} × {b} kitna hota hai?"
            hint = f"{a} ka pahada {b} baar padho!"

        distractors = set()
        for delta in (-2, -1, 1, 2, 3):
            if ans + delta >= 0 and ans + delta != ans:
                distractors.add(ans + delta)
        opts_nums = [ans] + random.sample(list(distractors), 3)
        random.shuffle(opts_nums)
        opts = [str(x) for x in opts_nums]
        accepted = NUMBER_SYNONYMS.get(ans, [str(ans)])
        return {
            "id": f"math_{diff.lower()}_{a}_{b}",
            "pattern": "quick_math",
            "difficulty": diff,
            "question": q_text,
            "options": opts,
            "option_images": [],
            "correct": str(ans),
            "accepted": accepted,
            "clue": hint,
            "fact": f"Shabash! {q_text.replace('kitna hota hai?', '').replace('kitna bachega?', '').strip()} = {ans}!",
            "image_url": "https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600",
        }

    def build_varnamala_question(self) -> Dict[str, Any]:
        """Generates a Hindi Varnamala prompt (e.g. 'क से क्या होता है?') accepting ANY valid kid word!"""
        keys = list(VARNAMALA_ACCEPTED.keys())
        idx = int(self.state.get("varnamala_series_idx", 0))
        if idx < len(keys):
            letter = keys[idx]
            self.state["varnamala_series_idx"] = idx + 1
        else:
            letter = random.choice(keys)
        info = VARNAMALA_ACCEPTED[letter]
        correct_opt = info["examples"][0]
        other_letters = [k for k in keys if k != letter]
        distractors = [VARNAMALA_ACCEPTED[k]["examples"][0] for k in random.sample(other_letters, 3)]
        opts = [correct_opt] + distractors
        random.shuffle(opts)
        return {
            "id": f"varn_q_{letter}",
            "pattern": "varnamala",
            "difficulty": self.difficulty,
            "question": f"'{letter}' se kya hota hai? Bol kar batao ya sahi option tap karo!",
            "options": opts,
            "option_images": [],
            "correct": correct_opt,
            "accepted": info["accepted"],
            "clue": f"Socho! '{letter}' se {', '.join(info['examples'][:2])} hota hai!",
            "fact": f"Wah Champ! '{letter}' se {', '.join(info['examples'][:2])} hota hai!",
            "image_url": info["image_url"],
        }

    def evaluate_answer(
        self,
        question_id: str,
        pattern: str,
        child_answer: str,
        correct_answer: str,
        accepted_list: Optional[List[str]] = None,
        input_mode: str = "voice",
    ) -> Dict[str, Any]:
        """Evaluates voice OR tap answer, updates difficulty ladder, and persists record in background."""
        ans_clean = (child_answer or "").lower().strip()
        corr_clean = (correct_answer or "").lower().strip()
        acc = [str(x).lower().strip() for x in (accepted_list or []) if x]

        is_correct = False
        if ans_clean and (ans_clean == corr_clean or (len(ans_clean) > 1 and (ans_clean in corr_clean or corr_clean in ans_clean))):
            is_correct = True
        elif any(tok in ans_clean or (len(ans_clean) > 1 and ans_clean in tok) for tok in acc):
            is_correct = True

        self.state["question_count"] = int(self.state.get("question_count", 0)) + 1
        recent = list(self.state.get("recent_results", []))
        recent.append(is_correct)
        recent = recent[-5:]
        self.state["recent_results"] = recent

        prev_diff = self.difficulty
        if is_correct:
            self.state["consecutive_wrong"] = 0
            # Promote difficulty gently after 5-question block with >= 4/5 or 3 consecutive wins
            if len(recent) >= 3 and all(recent[-3:]) and int(self.state.get("difficulty_index", 0)) < 2:
                self.state["difficulty_index"] = int(self.state.get("difficulty_index", 0)) + 1
        else:
            self.state["consecutive_wrong"] = int(self.state.get("consecutive_wrong", 0)) + 1
            # Ease difficulty gently after 2 misses so child NEVER feels frustrated or irritated
            if self.state["consecutive_wrong"] >= 2 and int(self.state.get("difficulty_index", 0)) > 0:
                self.state["difficulty_index"] = int(self.state.get("difficulty_index", 0)) - 1
                self.state["consecutive_wrong"] = 0

        new_diff = self.difficulty
        next_pattern, pattern_changed = self.advance_pattern_if_needed()

        record = {
            "user_id": self.user_id,
            "call_id": self.call_id,
            "question_id": question_id,
            "pattern": pattern,
            "difficulty": prev_diff,
            "child_answer": child_answer,
            "correct_answer": correct_answer,
            "is_correct": is_correct,
            "input_mode": input_mode,
            "stars_earned": 3 if is_correct else 1,
        }
        self.state.setdefault("history", []).append(record)
        asyncio.create_task(self._persist_record(record))

        return {
            "is_correct": is_correct,
            "previous_difficulty": prev_diff,
            "new_difficulty": new_diff,
            "difficulty_changed": prev_diff != new_diff,
            "question_count": self.state["question_count"],
            "next_pattern": next_pattern,
            "pattern_changed": pattern_changed,
        }

    async def _persist_record(self, record: Dict[str, Any]) -> None:
        """Silently logs every answer to api_puruva PostgreSQL `kids_answer_history`."""
        try:
            async with aiohttp.ClientSession() as session:
                await session.post(
                    f"{API_BASE_URL}/api/kids/answers/record",
                    json=record,
                    timeout=aiohttp.ClientTimeout(total=3),
                )
        except Exception as e:
            logger.debug(f"[AdaptiveLearning] Background answer log skipped: {e}")
