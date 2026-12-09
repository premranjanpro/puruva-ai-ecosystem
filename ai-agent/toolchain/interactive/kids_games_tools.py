"""
kids_games_tools.py - Interactive Kids Games & Adaptive Voice Commentary Toolchain.

Features:
1. Tic-Tac-Toe (Zero-Kaata / X & O): 3x3 interactive board, minimax/smart move,
   win/draw detection, and live voice reaction on every child hit.
2. Memory Match Game: Cute animal card pairs (🦁, 🐘, 🐼, 🐵), card flip tracking,
   encouraging voice feedback on every match or mismatch.
3. Maths Tables (Pahade): 2 to 20 interactive visual table cards.
4. Hindi Varnamala: Swar & Vyanjan (अ से अनार, क से कबूतर) visual flashcards.
"""

import os
import json
import logging
import random
import asyncio
import time
from typing import Annotated, Dict, Any, List, Optional
from livekit.agents import llm

logger = logging.getLogger("toolchain.interactive.kids_games")

KIDS_DATA_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "data", "kids")

def _load_kids_json(filename: str) -> List[Dict[str, Any]]:
    path = os.path.join(KIDS_DATA_DIR, filename)
    if os.path.exists(path):
        try:
            with open(path, "r", encoding="utf-8") as f:
                return json.load(f)
        except Exception as e:
            logger.warning(f"Error loading {path}: {e}")
    return []

CURIOSITY_BANK = _load_kids_json("curiosity_bank.json")
RIDDLES_BANK = _load_kids_json("riddles_bank.json")
GOOD_HABITS = _load_kids_json("good_habits.json")
ROLEPLAY_MISSIONS = _load_kids_json("roleplay_missions.json")
KIDS_VIDEOS = _load_kids_json("kids_videos.json")

def _load_kids_dict(filename: str) -> Dict[str, Any]:
    path = os.path.join(KIDS_DATA_DIR, filename)
    if os.path.exists(path):
        try:
            with open(path, "r", encoding="utf-8") as f:
                return json.load(f)
        except Exception as e:
            logger.warning(f"Error loading {path}: {e}")
    return {}

CURIOSITY_BANK = _load_kids_json("curiosity_bank.json")
RIDDLES_BANK = _load_kids_json("riddles_bank.json")
GOOD_HABITS = _load_kids_json("good_habits.json")
KIDS_VIDEOS: Dict[str, Any] = _load_kids_dict("kids_videos.json")

# Full Comprehensive Datasets (52 Varnamala, 1-100 Counting, Good vs Bad Habits, 365 Daily Quotes, Musical Instruments, Reading Words)
HINDI_VARNAMALA: Dict[str, Any] = _load_kids_dict("hindi_varnamala_full.json")
VARNAMALA_LETTERS = list(HINDI_VARNAMALA.keys())
COUNTING_1_TO_100: List[Dict[str, Any]] = _load_kids_json("counting_1_to_100_full.json")
GOOD_AND_BAD_HABITS: List[Dict[str, Any]] = _load_kids_json("habits_good_and_bad.json")
DAILY_QUOTES_365: List[Dict[str, Any]] = _load_kids_json("daily_quotes_365.json")
MUSICAL_DATASET: Dict[str, Any] = _load_kids_dict("musical_instruments.json")
HINDI_READING_WORDS: List[Dict[str, Any]] = _load_kids_json("hindi_reading_words.json")
ENGLISH_READING_WORDS: List[Dict[str, Any]] = _load_kids_json("english_reading_words.json")
PRIMARY_CLASS2_VOCABULARY: List[Dict[str, Any]] = _load_kids_json("primary_class2_vocabulary.json")

# Jigsaw Puzzle Image Library (Animals, Birds, Fruits with HD Unsplash URLs and spelling)
JIGSAW_PUZZLES: Dict[str, Dict[str, Any]] = {
    "elephant": {
        "id": "elephant",
        "name_hindi": "Haathi",
        "name_english": "Elephant",
        "spelling": "E-L-E-P-H-A-N-T",
        "image_url": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
        "fact": "Haathi apni soond se paani peeta hai aur sabse bada janwar hai!",
        "sound": "Paaooon! (Trumpet)",
    },
    "lion": {
        "id": "lion",
        "name_hindi": "Sher",
        "name_english": "Lion",
        "spelling": "L-I-O-N",
        "image_url": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
        "fact": "Sher jungle ka raja hai aur tez dahaad maarta hai!",
        "sound": "Grrr roar!",
    },
    "peacock": {
        "id": "peacock",
        "name_hindi": "Mor",
        "name_english": "Peacock",
        "spelling": "P-E-A-C-O-C-K",
        "image_url": "https://images.unsplash.com/photo-1536514498073-50e69d39c6cf?w=600",
        "fact": "Mor hamara rashtriya pakshi hai aur baarish me pankh phaila kar naachta hai!",
        "sound": "Peehu peehu!",
    },
    "tiger": {
        "id": "tiger",
        "name_hindi": "Baagh",
        "name_english": "Tiger",
        "spelling": "T-I-G-E-R",
        "image_url": "https://images.unsplash.com/photo-1561731216-c3a4d99437d5?w=600",
        "fact": "Baagh hamara National Animal hai aur iske shareer par kaali dhaariyan hoti hain!",
        "sound": "Roaaar!",
    },
    "rabbit": {
        "id": "rabbit",
        "name_hindi": "Khargosh",
        "name_english": "Rabbit",
        "spelling": "R-A-B-B-I-T",
        "image_url": "https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600",
        "fact": "Khargosh gulgula aur tez daudne wala pyara janwar hai!",
        "sound": "Hop hop!",
    },
    "mango": {
        "id": "mango",
        "name_hindi": "Aam",
        "name_english": "Mango",
        "spelling": "M-A-N-G-O",
        "image_url": "https://images.unsplash.com/photo-1553279768-865429fa0078?w=600",
        "fact": "Aam phalon ka raja hai aur behad meetha hota hai!",
        "sound": "Yum yum!",
    },
}

# Real Photo Memory Card Items (pairs of real animals/fruits)
PHOTO_MEMORY_ITEMS: List[Dict[str, Any]] = [
    {
        "id": "lion",
        "name_english": "Lion",
        "name_hindi": "Sher",
        "spelling": "L-I-O-N",
        "image_url": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
        "emoji": "🦁",
        "sound": "Roar!",
    },
    {
        "id": "elephant",
        "name_english": "Elephant",
        "name_hindi": "Haathi",
        "spelling": "E-L-E-P-H-A-N-T",
        "image_url": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
        "emoji": "🐘",
        "sound": "Trumpet!",
    },
    {
        "id": "peacock",
        "name_english": "Peacock",
        "name_hindi": "Mor",
        "spelling": "P-E-A-C-O-C-K",
        "image_url": "https://images.unsplash.com/photo-1518791841217-8f162f1e1131?w=600",
        "emoji": "🦚",
        "sound": "Peehu!",
    },
    {
        "id": "rabbit",
        "name_english": "Rabbit",
        "name_hindi": "Khargosh",
        "spelling": "R-A-B-B-I-T",
        "image_url": "https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600",
        "emoji": "🐰",
        "sound": "Hop hop!",
    },
    {
        "id": "tiger",
        "name_english": "Tiger",
        "name_hindi": "Baagh",
        "spelling": "T-I-G-E-R",
        "image_url": "https://images.unsplash.com/photo-1561731216-c3a4d99437d5?w=600",
        "emoji": "🐯",
        "sound": "Grrr!",
    },
    {
        "id": "mango",
        "name_english": "Mango",
        "name_hindi": "Aam",
        "spelling": "M-A-N-G-O",
        "image_url": "https://images.unsplash.com/photo-1553279768-865429fa0078?w=600",
        "emoji": "🥭",
        "sound": "Yum!",
    },
]

# Universal Continuous Kid Engagement Topics Rotation
TOPIC_ROTATION_CATALOG: List[Dict[str, Any]] = [
    {
        "id": "visual_quiz",
        "title": "Janwar Pehchano Quiz",
        "badge": "QUIZ 🦁",
        "icon": "🦁",
        "description": "Photo dekhkar janwar pehchano aur spell karo!",
        "tool": "start_visual_image_quiz",
    },
    {
        "id": "jigsaw_puzzle",
        "title": "Jigsaw Photo Puzzle",
        "badge": "PUZZLE 🧩",
        "icon": "🧩",
        "description": "Tukde jodkar sundar tasveer banao!",
        "tool": "start_jigsaw_puzzle",
    },
    {
        "id": "photo_memory",
        "title": "Photo Memory Match",
        "badge": "MEMORY 🃏",
        "icon": "🃏",
        "description": "Photos ko yaad rakho aur pair match karo!",
        "tool": "start_photo_memory_game",
    },
    {
        "id": "story",
        "title": "Mazedaar Kahaniyan",
        "badge": "STORY 📖",
        "icon": "📖",
        "description": "Sher aur Chuhe ki mast kahani sunein!",
        "tool": "narrate_story",
    },
    {
        "id": "painting",
        "title": "Drawing & Painting",
        "badge": "PAINT 🎨",
        "icon": "🎨",
        "description": "Screen par rang-birangi drawing banao!",
        "tool": "open_painting_canvas",
    },
    {
        "id": "alphabet",
        "title": "ABCD & Phonics",
        "badge": "ALPHABET 🔤",
        "icon": "🔤",
        "description": "A for Apple aur Phonics seekhein!",
        "tool": "show_alphabet_flashcard",
    },
    {
        "id": "riddle",
        "title": "Bujho Toh Jaanein Paheliyan",
        "badge": "RIDDLE ❓",
        "icon": "❓",
        "description": "Dimag lagao aur pyari paheli bujho!",
        "tool": "ask_kids_riddle",
    },
    {
        "id": "rhyme",
        "title": "Pyare Balgeet & Rhymes",
        "badge": "RHYME 🎵",
        "icon": "🎵",
        "description": "Chanda Mama aur Titli Udi rhyme gaayein!",
        "tool": "recite_rhyme",
    },
    {
        "id": "places_tour",
        "title": "India Safari & Monuments",
        "badge": "SAFARI 🏛️",
        "icon": "🏛️",
        "description": "Taj Mahal aur Darjeeling ghoomein!",
        "tool": "explore_india_place",
    },
    {
        "id": "maths_tables",
        "title": "Maths & Pahade",
        "badge": "MATHS 🔢",
        "icon": "🔢",
        "description": "Ginti aur 2 ka pahada masti me seekhein!",
        "tool": "teach_maths_tables",
    },
    {
        "id": "good_habit",
        "title": "Good vs Bad Habits",
        "badge": "HABITS 🌟",
        "icon": "🌟",
        "description": "Brushing aur healthy food superhero habits!",
        "tool": "teach_good_and_bad_habit",
    },
]


class KidsGamesToolsMixin:
    """Interactive games and child-adaptive educational tools with live commentary."""

    def _ensure_game_state(self):
        if not hasattr(self, "session_data"):
            self.session_data = {}
        if "tic_tac_toe" not in self.session_data:
            self.session_data["tic_tac_toe"] = {
                "board": ["", "", "", "", "", "", "", "", ""],
                "player": "X",
                "ai": "O",
                "status": "idle",
                "round": 0,
                "player_score": 0,
                "ai_score": 0
            }
        if "memory_game" not in self.session_data:
            self.session_data["memory_game"] = {
                "cards": [],
                "flipped_indices": [],
                "matched_pairs": 0,
                "total_pairs": 3,
                "status": "idle",
                "turns": 0
            }
        if "jigsaw_puzzle" not in self.session_data:
            self.session_data["jigsaw_puzzle"] = {
                "topic": "elephant",
                "target_image": "",
                "tiles": [],
                "is_solved": False,
                "moves": 0
            }
        if "photo_memory_game" not in self.session_data:
            self.session_data["photo_memory_game"] = {
                "cards": [],
                "flipped_indices": [],
                "matched_pairs": 0,
                "total_pairs": 3,
                "status": "idle",
                "turns": 0
            }
        if "topic_rotation" not in self.session_data:
            self.session_data["topic_rotation"] = {
                "current_index": 0,
                "last_activity": "visual_quiz",
                "pending_preference": False
            }
        if "kids_gamification" not in self.session_data:
            self.session_data["kids_gamification"] = {
                "stars": 0,
                "level": 1,
                "level_title": "Junior Explorer 🥈",
                "curriculum_tier": "primary", # nursery, primary, advanced
                "topics_explored": [],
                "words_learned": [],
                "games_won": 0,
                "badges": ["Welcome Star ⭐"]
            }
        if "child_mastery" not in self.session_data:
            self.session_data["child_mastery"] = {
                "current_milestone": "milestone_1_abcd",
                "abcd_mastered": False,
                "varnamala_mastered": False,
                "counting_mastered": False,
                "phonics_mastered": False,
                "cvc_mastered": False,
                "syllables_mastered": False,
                "curriculum_level": 1,
                "correct_streak": 0,
                "completed_milestones": []
            }

    def _add_star_and_check_level(self, bonus: int = 1, reason: str = "activity_complete") -> Dict[str, Any]:
        gam = self.session_data["kids_gamification"]
        gam["stars"] += bonus
        level_up = False
        new_level = 1 + (gam["stars"] // 5)
        if new_level > gam["level"]:
            gam["level"] = new_level
            levels = {
                1: "Novice Cub 🥉",
                2: "Junior Explorer 🥈",
                3: "Master Superstar 🥇",
                4: "Grand Champion 👑"
            }
            gam["level_title"] = levels.get(gam["level"], "Superstar Genius 🌟")
            gam["badges"].append(f"Level {gam['level']}: {gam['level_title']}")
            level_up = True

        # Broadcast live star reward & celebration packet to Flutter
        if bonus > 0 and hasattr(self, "room") and self.room and self.room.local_participant:
            try:
                reward_pkt = {
                    "type": "celebration_reward",
                    "stars_earned": bonus,
                    "total_stars": gam["stars"],
                    "level": gam["level"],
                    "level_title": gam["level_title"],
                    "level_up": level_up,
                    "reason": reason,
                    "emotion": "celebrating",
                    "confetti": True
                }
                asyncio.create_task(self.room.local_participant.publish_data(
                    json.dumps(reward_pkt).encode("utf-8"),
                    reliable=True
                ))
            except Exception as ex:
                logger.debug(f"Failed to publish celebration_reward: {ex}")

        return {
            "stars": gam["stars"],
            "level": gam["level"],
            "level_title": gam["level_title"],
            "level_up": level_up,
            "curriculum_tier": gam["curriculum_tier"]
        }

    @llm.ai_callable(description="Set or change child's learning curriculum tier based on age: 'nursery' (Age 3-5, colors, sounds, rhymes), 'primary' (Age 6-8, 2-10 pahade, varnamala, stories), or 'advanced' (Age 9+, space, solar system, science riddles).")
    async def set_curriculum_tier(
        self,
        tier: Annotated[str, "Curriculum tier: 'nursery', 'primary', or 'advanced'"] = "primary"
    ) -> str:
        """Sets curriculum level and adapts learning complexity."""
        logger.info(f"📚 [KidsGame] set_curriculum_tier: tier='{tier}'")
        self.record_tool_invocation("set_curriculum_tier", {"tier": tier})
        self._ensure_game_state()

        clean = tier.lower().strip()
        if any(k in clean for k in ["nursery", "lkg", "ukg", "toddler", "chhota", "3", "4", "5"]):
            t = "nursery"
            msg = "Yaaay! Nursery & LKG mode activate ho gaya! Ab hum pyari rhymes, rang-birange colors aur animals ke sounds seekhenge! Chalo batao, lion kaise karta hai? Roaaar!"
        elif any(k in clean for k in ["adv", "bada", "science", "space", "9", "10", "11", "12"]):
            t = "advanced"
            msg = "Woohoo! Super Champ mode unlock! Ab hum Solar System, Space ke rahasya, gravity aur tough riddles solve karenge!"
        else:
            t = "primary"
            msg = "Superstar! Primary Explorer mode active hai! Ab hum 2 se 10 ke Pahade, Hindi Varnamala aur seekh bhari kahaniyan explore karenge!"

        self.session_data["kids_gamification"]["curriculum_tier"] = t
        gam_meta = self._add_star_and_check_level(0)

        sheet_payload = {
            "action": "open",
            "sheet_id": "curriculum_tier_update",
            "component": "banner",
            "title": f"Curriculum: {t.capitalize()} Explorer 🚀",
            "subtitle": f"Level: {gam_meta['level_title']} • {gam_meta['stars']} Stars",
            "badge": "CURRICULUM ACTIVE",
            "auto_dismiss_seconds": 15,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": t,
                "sfx": "level_up"
            },
            "quick_facts": [
                f"🌟 Current Tier: {t.capitalize()} Mode",
                f"🏆 Rank: {gam_meta['level_title']}",
                f"💡 Learning Focus: {msg}"
            ],
            "speech_hint": msg
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return msg

    @llm.ai_callable(
        description="Start a fun interactive game with the child on their screen. Call this IMMEDIATELY when the child asks to play a game ('game khelna hai', 'game khelo', 'chalo game khelte hain', 'khelte hain', 'khelna', 'games'). Defaults to Tic-Tac-Toe."
    )
    async def start_game(
        self,
        game_name: Annotated[str, "Game to launch: 'tic_tac_toe', 'zero_kaata', 'memory_game', 'photo_memory', 'jigsaw_puzzle'"] = "tic_tac_toe"
    ) -> str:
        """Launches the requested game or Tic-Tac-Toe by default."""
        logger.info(f"🎮 [KidsGame] start_game invoked: game_name='{game_name}'")
        g = (game_name or "").lower().strip()
        if "memory" in g or "card" in g:
            return await self.play_memory_game(action="start")
        elif "photo" in g:
            return await self.start_photo_memory_game()
        elif "puzzle" in g or "jigsaw" in g:
            return await self.start_jigsaw_puzzle()
        else:
            return await self.play_tic_tac_toe(action="start")

    @llm.ai_callable(description="Start or play a move in Tic-Tac-Toe (Zero-Kaata / X & O) with the child on the interactive bottom sheet. Call this IMMEDIATELY when the child says 'game khelna hai', 'game khelo', 'tic tac toe', or 'zero kaata'. Give energetic voice commentary on every hit.")
    async def play_tic_tac_toe(
        self,
        action: Annotated[str, "Action: 'start', 'move', 'reset', or 'status'"] = "start",
        position: Annotated[int, "Position index from 0 to 8 (0=top-left, 4=center, 8=bottom-right)"] = -1,
    ) -> str:
        """Plays interactive Tic-Tac-Toe with voice reaction."""
        logger.info(f"🎮 [KidsGame] play_tic_tac_toe: action='{action}', pos={position}")
        self.record_tool_invocation("play_tic_tac_toe", {"action": action, "position": position})
        self._ensure_game_state()

        ttt = self.session_data["tic_tac_toe"]
        gam = self.session_data["kids_gamification"]

        # Reset or Start new game
        if action in ("start", "reset") or ttt["status"] in ("idle", "player_won", "ai_won", "draw"):
            ttt["board"] = ["", "", "", "", "", "", "", "", ""]
            ttt["status"] = "playing"
            ttt["round"] += 1

            welcome_msg = "Chalo Zero-Kaata (Tic-Tac-Toe) khelte hain! Tum ho 'X' aur main hoon 'O'. Apni pehli chaal chalo screen par tap karke!"
            sheet_payload = {
                "action": "open",
                "sheet_id": "game_tic_tac_toe",
                "component": "tic_tac_toe",
                "title": "Tic-Tac-Toe (Zero-Kaata)",
                "subtitle": f"Round {ttt['round']} • Tum ho X ❌ | AI hai O ⭕",
                "badge": "GAME TIME",
                "auto_dismiss_seconds": 60,
                "gamification": {
                    "stars": gam["stars"],
                    "level": gam["level"],
                    "level_title": gam["level_title"],
                    "curriculum_tier": gam["curriculum_tier"],
                    "sfx": "game_pop"
                },
                "game_data": {
                    "board": ttt["board"],
                    "player": "X",
                    "ai": "O",
                    "status": "playing",
                    "turn": "player",
                    "player_score": ttt["player_score"],
                    "ai_score": ttt["ai_score"],
                    "commentary": welcome_msg
                },
                "speech_hint": welcome_msg
            }
            if hasattr(self, "emit_interactive_sheet"):
                await self.emit_interactive_sheet(sheet_payload)
            return welcome_msg

        # Handle child move
        board = ttt["board"]
        commentary = ""

        if 0 <= position <= 8:
            if board[position] != "":
                commentary = "Arre, wo box pehle se bhara hua hai! Kisi doosre khali box par tap karo!"
            else:
                board[position] = "X"

                # Check if player won
                win_lines = [
                    (0,1,2), (3,4,5), (6,7,8), # rows
                    (0,3,6), (1,4,7), (2,5,8), # cols
                    (0,4,8), (2,4,6)           # diags
                ]
                player_won = any(board[a] == board[b] == board[c] == "X" for a, b, c in win_lines)
                if player_won:
                    ttt["status"] = "player_won"
                    ttt["player_score"] += 1
                    gam_meta = self._add_star_and_check_level(2)
                    gam["games_won"] += 1
                    sfx = "celebration_fanfare"
                    commentary = f"Hooray! Wah bhai wah! Tum jeet gaye! You earned 2 Stars ⭐! Total Stars: {gam_meta['stars']}! {gam_meta['level_title']}"
                elif "" not in board:
                    ttt["status"] = "draw"
                    gam_meta = self._add_star_and_check_level(1)
                    sfx = "match_chime"
                    commentary = "Arre waah! Zabardast muqabla! Match draw ho gaya! Dono barabar ke khiladi hain! +1 Star ⭐"
                else:
                    # AI takes a move
                    ai_pos = self._find_best_move(board)
                    sfx = "game_pop"
                    if ai_pos != -1:
                        board[ai_pos] = "O"
                        ai_won = any(board[a] == board[b] == board[c] == "O" for a, b, c in win_lines)
                        if ai_won:
                            ttt["status"] = "ai_won"
                            ttt["ai_score"] += 1
                            sfx = "game_over"
                            commentary = "Aha! Maine line bana li! Is baar main jeet gayi haha! Chalo ek aur round khelein?"
                        elif "" not in board:
                            ttt["status"] = "draw"
                            gam_meta = self._add_star_and_check_level(1)
                            sfx = "match_chime"
                            commentary = "Kya match tha! Board bhar gaya aur match draw ho gaya! +1 Star ⭐"
                        else:
                            # Dynamic commentary based on position
                            reactions = [
                                "Nice move! Par dekho maine yahan 'O' lagaya hai. Ab tumhari baari!",
                                "Oho! Tum line banane ki koshish kar rahe ho? Maine block kar diya!",
                                "Wah! Center par acchi nazar hai tumhari! Ab dekho meri chaal!",
                                "Bahut badhiya! Chalo ab agla box chun-o!"
                            ]
                            commentary = random.choice(reactions)

        sheet_payload = {
            "action": "open",
            "sheet_id": "game_tic_tac_toe",
            "component": "tic_tac_toe",
            "title": "Tic-Tac-Toe (Zero-Kaata)",
            "subtitle": f"Round {ttt['round']} • Tum ho X ❌ | AI hai O ⭕",
            "badge": "GAME TIME",
            "auto_dismiss_seconds": 60,
            "gamification": {
                "stars": gam["stars"],
                "level": gam["level"],
                "level_title": gam["level_title"],
                "curriculum_tier": gam["curriculum_tier"],
                "sfx": sfx if 'sfx' in locals() else "game_pop"
            },
            "game_data": {
                "board": ttt["board"],
                "player": "X",
                "ai": "O",
                "status": ttt["status"],
                "turn": "player",
                "player_score": ttt["player_score"],
                "ai_score": ttt["ai_score"],
                "commentary": commentary
            },
            "speech_hint": commentary
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return commentary

    def _find_best_move(self, board: List[str]) -> int:
        """Finds smart/adaptive move for AI."""
        win_lines = [
            (0,1,2), (3,4,5), (6,7,8),
            (0,3,6), (1,4,7), (2,5,8),
            (0,4,8), (2,4,6)
        ]
        # 1. Can AI win right now?
        for a, b, c in win_lines:
            vals = [board[a], board[b], board[c]]
            if vals.count("O") == 2 and vals.count("") == 1:
                for idx in (a, b, c):
                    if board[idx] == "":
                        return idx
        # 2. Must AI block player from winning?
        for a, b, c in win_lines:
            vals = [board[a], board[b], board[c]]
            if vals.count("X") == 2 and vals.count("") == 1:
                for idx in (a, b, c):
                    if board[idx] == "":
                        return idx
        # 3. Take center if available
        if board[4] == "":
            return 4
        # 4. Take random available spot
        available = [i for i, v in enumerate(board) if v == ""]
        return random.choice(available) if available else -1

    @llm.ai_callable(description="Start or play Memory Match Card Flip Game with the child in the bottom sheet. React energetically to every card tap.")
    async def play_memory_game(
        self,
        action: Annotated[str, "Action: 'start', 'flip', 'reset'"] = "start",
        card_index: Annotated[int, "Card index tapped by child (0 to 5)"] = -1,
    ) -> str:
        """Plays interactive Memory Card Match with cute animals and live vocal cheer."""
        logger.info(f"🃏 [KidsGame] play_memory_game: action='{action}', card_idx={card_index}")
        self.record_tool_invocation("play_memory_game", {"action": action, "card_index": card_index})
        self._ensure_game_state()

        mem = self.session_data["memory_game"]
        gam = self.session_data["kids_gamification"]
        sfx = "card_flip"

        if action in ("start", "reset") or not mem["cards"]:
            symbols = ["🦁", "🐘", "🐼"]
            deck = symbols * 2
            random.shuffle(deck)
            mem["cards"] = [{"id": i, "symbol": s, "is_matched": False, "is_flipped": False} for i, s in enumerate(deck)]
            mem["flipped_indices"] = []
            mem["matched_pairs"] = 0
            mem["total_pairs"] = len(symbols)
            mem["status"] = "playing"
            mem["turns"] = 0

            msg = "Chalo Memory Match game khelte hain! Parde ke peeche 3 pyare jaanwar chupe hain. Do ek jaise cards dhoondho! Kisi bhi card par tap karo!"
            sheet_payload = {
                "action": "open",
                "sheet_id": "game_memory_match",
                "component": "memory_match",
                "title": "Memory Match Game 🃏",
                "subtitle": f"Matched: 0/{mem['total_pairs']} Pairs",
                "badge": "BRAIN GAME",
                "auto_dismiss_seconds": 60,
                "gamification": {
                    "stars": gam["stars"],
                    "level": gam["level"],
                    "level_title": gam["level_title"],
                    "curriculum_tier": gam["curriculum_tier"],
                    "sfx": "game_pop"
                },
                "game_data": {
                    "cards": mem["cards"],
                    "matched_pairs": 0,
                    "total_pairs": mem["total_pairs"],
                    "status": "playing",
                    "commentary": msg
                },
                "speech_hint": msg
            }
            if hasattr(self, "emit_interactive_sheet"):
                await self.emit_interactive_sheet(sheet_payload)
            return msg

        # Card flip handling
        commentary = ""
        cards = mem["cards"]
        flipped = mem["flipped_indices"]

        if 0 <= card_index < len(cards):
            card = cards[card_index]
            if not card["is_matched"] and not card["is_flipped"]:
                card["is_flipped"] = True
                flipped.append(card_index)

                if len(flipped) == 1:
                    commentary = f"Aha! Tumne khola {card['symbol']}! Ab iska doosra jodi-daar dhoondho!"
                    sfx = "card_flip"
                elif len(flipped) == 2:
                    mem["turns"] += 1
                    c1 = cards[flipped[0]]
                    c2 = cards[flipped[1]]
                    if c1["symbol"] == c2["symbol"]:
                        c1["is_matched"] = True
                        c2["is_matched"] = True
                        mem["matched_pairs"] += 1
                        flipped.clear()

                        if mem["matched_pairs"] == mem["total_pairs"]:
                            mem["status"] = "won"
                            gam_meta = self._add_star_and_check_level(3)
                            gam["games_won"] += 1
                            sfx = "celebration_fanfare"
                            commentary = f"Balle Balle! Kamaal kar diya! Tumne sabhi pairs dhoond liye! You won 3 stars ⭐! Total stars: {gam_meta['stars']}! {gam_meta['level_title']}"
                        else:
                            gam_meta = self._add_star_and_check_level(1)
                            sfx = "match_chime"
                            commentary = f"Wah bhai wah! Dono {c1['symbol']} match ho gaye! +1 Star ⭐! Agla card kholo!"
                    else:
                        commentary = f"Oops! Ek {c1['symbol']} aur ek {c2['symbol']} tha. Dhyan se yaad rakhna kaun kahan tha!"
                        sfx = "game_pop"
                        c1["is_flipped"] = False
                        c2["is_flipped"] = False
                        flipped.clear()

        sheet_payload = {
            "action": "open",
            "sheet_id": "game_memory_match",
            "component": "memory_match",
            "title": "Memory Match Game 🃏",
            "subtitle": f"Matched: {mem['matched_pairs']}/{mem['total_pairs']} Pairs",
            "badge": "BRAIN GAME",
            "auto_dismiss_seconds": 60,
            "gamification": {
                "stars": gam["stars"],
                "level": gam["level"],
                "level_title": gam["level_title"],
                "curriculum_tier": gam["curriculum_tier"],
                "sfx": sfx
            },
            "game_data": {
                "cards": cards,
                "matched_pairs": mem["matched_pairs"],
                "total_pairs": mem["total_pairs"],
                "status": mem["status"],
                "commentary": commentary
            },
            "speech_hint": commentary
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return commentary

    @llm.ai_callable(description="Teach child Maths Tables (Pahade e.g., 2 ka pahada, 3 ka pahada, 5 ka pahada) with a vibrant visual card in the bottom sheet.")
    async def teach_maths_tables(
        self,
        number: Annotated[int, "The multiplication table number to teach (e.g. 2, 3, 4, 5, 10)"] = 2,
    ) -> str:
        """Teaches multiplication tables with colorful step-by-step visual card."""
        logger.info(f"🔢 [KidsGame] teach_maths_tables: num={number}")
        self.record_tool_invocation("teach_maths_tables", {"number": number})
        self._ensure_game_state()

        num = max(1, min(20, number))
        steps = [f"{num} × {i} = {num * i}" for i in range(1, 11)]
        spoken = f"Chalo sikhte hain {num} ka pahada! {num} ekam {num}, {num} dooni {num*2}, {num} tiya {num*3}, {num} chauke {num*4}, {num} panje {num*5}!"

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Maths Table of {num}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"maths_table_{num}",
            "component": "maths_table",
            "title": f"Maths Table of {num} • {num} का पहाड़ा",
            "subtitle": f"Learn & Recite Together 🧮 • {gam_meta['level_title']}",
            "badge": "MATHS MAGIC",
            "auto_dismiss_seconds": 30,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "table_data": {
                "number": num,
                "steps": steps,
                "title": f"Table of {num}",
                "tip": f"Pro Tip: Har step me {num} jodte jao!"
            },
            "speech_hint": spoken
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return spoken

    @llm.ai_callable(
        description="Teach child Hindi Varnamala letters (all 52 Swar & Vyanjan like अ से अनार, आ से आम, क से कबूतर, ख से खरगोश, ग से गमला, ज्ञ से ज्ञानी, or 'next' for sequential letter) with visual cards, illustrations, and phonetics."
    )
    async def teach_hindi_varnamala(
        self,
        letter: Annotated[str, "The Hindi letter e.g., 'क', 'ख', 'अ', 'आ', 'च', 'ट', 'ज्ञ', or 'next'"] = "क",
    ) -> str:
        """Teaches Hindi Varnamala with picture and phonetics in bottom sheet (all 52 letters)."""
        logger.info(f"🔤 [KidsGame] teach_hindi_varnamala: letter='{letter}'")
        self.record_tool_invocation("teach_hindi_varnamala", {"letter": letter})
        self._ensure_game_state()

        clean_letter = letter.strip()
        if clean_letter.lower() in ["next", "agla", "aur", "next_varnamala"]:
            current = self.session_data.get("last_varnamala", "अ")
            idx = (VARNAMALA_LETTERS.index(current) + 1) if current in VARNAMALA_LETTERS else 0
            if idx >= len(VARNAMALA_LETTERS):
                idx = 0
            clean_letter = VARNAMALA_LETTERS[idx]
        elif clean_letter.lower() in ["prev", "pichla", "peeche", "prev_varnamala"]:
            current = self.session_data.get("last_varnamala", "अ")
            idx = (VARNAMALA_LETTERS.index(current) - 1) if current in VARNAMALA_LETTERS else 0
            if idx < 0:
                idx = len(VARNAMALA_LETTERS) - 1
            clean_letter = VARNAMALA_LETTERS[idx]

        matched = HINDI_VARNAMALA.get(clean_letter)
        if not matched:
            # Match by word if letter not directly found
            for k, v in HINDI_VARNAMALA.items():
                if clean_letter in v.get("word", "") or clean_letter in v.get("english", "").lower():
                    matched = v
                    break
        if not matched and HINDI_VARNAMALA:
            matched = HINDI_VARNAMALA.get("क") or list(HINDI_VARNAMALA.values())[0]

        self.session_data["last_varnamala"] = matched["letter"]

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Hindi Varnamala: {matched['letter']}")
        gam["words_learned"].append(matched["word"])
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"varnamala_{matched['letter']}",
            "component": "hindi_varnamala",
            "title": f"हिन्दी वर्णमाला: {matched['letter']}",
            "subtitle": f"{matched['word']} • {matched['english']}",
            "badge": "HINDI VARNAMALA 🔤",
            "auto_dismiss_seconds": 35,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": matched["fun_fact"],
                "aspect_ratio": 1.4
            },
            "varnamala_data": matched,
            "actions": [
                {"id": "prev_varnamala", "label": "⬅️ Prev", "action": "prev_varnamala"},
                {"id": "next_varnamala", "label": "Next ➡️", "action": "next_varnamala"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ],
            "speech_hint": matched["speech"]
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched["speech"]

    @llm.ai_callable(
        description="Teach counting from 1 to 100 in Hindi and English (e.g. 1 to 10, 11 to 20, 21 to 30, up to 100, or a specific number) with numbers table, pronunciations, and visual cards."
    )
    async def teach_counting_1_to_100(
        self,
        start_num: Annotated[int, "Starting number (1 to 100), e.g. 1 for 1-10, 11 for 11-20, 91 for 91-100"] = 1,
        count: Annotated[int, "How many numbers to recite/show (e.g. 10)"] = 10,
    ) -> str:
        """Teaches counting 1 to 100 in Hindi & English in the interactive bottom sheet."""
        logger.info(f"🔢 [KidsGame] teach_counting_1_to_100: start={start_num}, count={count}")
        self.record_tool_invocation("teach_counting_1_to_100", {"start_num": start_num, "count": count})
        self._ensure_game_state()

        start = max(1, min(100, start_num))
        end = min(100, start + count - 1)

        selected_slice = [n for n in COUNTING_1_TO_100 if start <= n["number"] <= end]
        if not selected_slice:
            selected_slice = COUNTING_1_TO_100[:10]

        steps = [f"{item['number']}: {item['english_name']} • {item['hindi_name']} ({item['roman_hindi']})" for item in selected_slice]
        spoken_numbers = ", ".join([f"{item['number']} ({item['roman_hindi']})" for item in selected_slice[:5]])
        spoken = f"Chalo ginti sikhte hain {start} se {end} tak! {spoken_numbers}, aur aage tak! Screen par poori list dekhiye!"

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Counting {start}-{end}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"counting_{start}_{end}",
            "component": "maths_table",
            "title": f"Numbers Counting: {start} to {end}",
            "subtitle": f"English & Hindi Pronunciation • 1 to 100",
            "badge": "1-100 COUNTING 🔢",
            "auto_dismiss_seconds": 35,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "table_data": {
                "number": start,
                "steps": steps,
                "title": f"Counting {start} to {end}",
                "tip": f"Pro Tip: Har number ko Hindi aur English dono me bolo!"
            },
            "actions": [
                {"id": f"prev_counting_{max(1, start-10)}", "label": "⬅️ Prev 10", "action": "prev_counting"},
                {"id": f"next_counting_{min(91, end+1)}", "label": "Next 10 ➡️", "action": "next_counting"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ],
            "speech_hint": spoken
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return spoken

    @llm.ai_callable(
        description="Teach child Good Habits vs Bad Habits (brushing teeth, hand wash, screen time, sleep early, healthy food) with comparison card and golden rules."
    )
    async def teach_good_and_bad_habit(
        self,
        habit_topic: Annotated[str, "The habit topic, e.g. 'brush', 'handwash', 'screen', 'sleep', 'food'"] = "brush",
    ) -> str:
        """Presents Good Habit vs Bad Habit comparison card with marquee golden rules and karaoke rhyme."""
        logger.info(f"🌟 [KidsGame] teach_good_and_bad_habit: topic='{habit_topic}'")
        self.record_tool_invocation("teach_good_and_bad_habit", {"habit_topic": habit_topic})
        self._ensure_game_state()

        clean = habit_topic.lower().strip()
        matched = None
        if clean in ["next", "next_habit", "dusra", "aage", "aur"]:
            curr_idx = self.session_data.get("last_habit_idx", 0)
            curr_idx = (curr_idx + 1) % len(GOOD_AND_BAD_HABITS)
            matched = GOOD_AND_BAD_HABITS[curr_idx]
            self.session_data["last_habit_idx"] = curr_idx
        elif clean in ["prev", "prev_habit", "pichla", "peeche", "back"]:
            curr_idx = self.session_data.get("last_habit_idx", 0)
            curr_idx = (curr_idx - 1) % len(GOOD_AND_BAD_HABITS)
            matched = GOOD_AND_BAD_HABITS[curr_idx]
            self.session_data["last_habit_idx"] = curr_idx
        else:
            for idx, h in enumerate(GOOD_AND_BAD_HABITS):
                if any(k in clean for k in h.get("keywords", [])):
                    matched = h
                    self.session_data["last_habit_idx"] = idx
                    break
            if not matched and GOOD_AND_BAD_HABITS:
                matched = GOOD_AND_BAD_HABITS[0]
                self.session_data["last_habit_idx"] = 0

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Habit: {matched['title']}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "sheet_id": f"habit_{matched.get('id', '1')}",
            "component": "good_bad_habit",
            "title": f"Good vs Bad Habit: {matched.get('title', 'Habit')}",
            "subtitle": f"Superhero Reward: {matched.get('superhero_reward', 'Golden Star ⭐')}",
            "badge": "GOOD VS BAD HABIT 🌟",
            "auto_dismiss_seconds": 45,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "celebration_fanfare"
            },
            "good_habit": {
                "title": "GOOD HABIT (DO)",
                "text": matched.get("good_habit", ""),
                "image_url": matched.get("good_image_url", matched.get("image_url", "")),
                "badge": "🟢 DO THIS"
            },
            "bad_habit": {
                "title": "BAD HABIT (DON'T)",
                "text": matched.get("bad_habit", ""),
                "why_bad": matched.get("why_bad", ""),
                "image_url": matched.get("bad_image_url", "https://images.unsplash.com/photo-1576091160550-2173dba999ef?w=600&auto=format&fit=crop&q=80"),
                "badge": "🔴 DON'T DO THIS"
            },
            "marquee_ticker": matched.get("marquee_items", [
                f"🟢 DO: {matched.get('good_habit', '')}",
                f"🔴 DON'T: {matched.get('bad_habit', '')}",
                f"🦸 GOLDEN RULE: {matched.get('kid_rule', '')}",
                f"⭐ REWARD: {matched.get('superhero_reward', '')}"
            ]),
            "karaoke": matched.get("karaoke", {
                "rhyme_title": f"🎶 {matched.get('title', 'Habit')} Rhyme",
                "lyrics": matched.get("speech", ""),
                "words": matched.get("speech", "").split()
            }),
            "kid_rule": matched.get("kid_rule", ""),
            "superhero_reward": matched.get("superhero_reward", "Golden Star ⭐"),
            "quick_facts": [
                f"✅ GOOD HABIT: {matched.get('good_habit', '')}",
                f"❌ BAD HABIT: {matched.get('bad_habit', '')}",
                f"⚠️ KYUN BURA HAI: {matched.get('why_bad', '')}",
                f"🦸 GOLDEN RULE: {matched.get('kid_rule', '')}"
            ],
            "actions": [
                {"id": "prev_habit", "label": "⬅️ Prev", "action": "prev_habit"},
                {"id": "next_habit", "label": "Next ➡️", "action": "next_habit"},
                {"id": "sing_karaoke", "label": "🎤 Karaoke Gaao", "action": "sing_karaoke"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ],
            "speech_hint": matched.get("speech", "")
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched.get("speech", "Aao achhi aadatein seekhein!")

    async def connect_friend_from_city(
        self,
        city: Annotated[str, "The city requested by the child, e.g. 'Delhi', 'Mumbai'"] = "Delhi",
    ) -> str:
        """Connects child to a live friend from the requested city via LiveKit room bridge."""
        logger.info(f"📞 [KidsTool] connect_friend_from_city: city='{city}'")
        self.record_tool_invocation("connect_friend_from_city", {"city": city})

        room_name = getattr(getattr(self, "room", None), "name", None) or getattr(self, "call_session_id", "call_room")
        api_url = getattr(self, "api_base_url", "http://localhost:5063")
        caller_id = getattr(self, "user_id", "")

        try:
            import aiohttp
            async with aiohttp.ClientSession() as session:
                payload = {
                    "roomName": room_name,
                    "city": city,
                    "desiredGender": "any",
                    "requirement": "kids friendly chat",
                    "callerUserId": caller_id
                }
                async with session.post(f"{api_url}/api/ai/bridge-call", json=payload, timeout=aiohttp.ClientTimeout(total=5.0)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        if data.get("success"):
                            host_name = data.get("hostUsername", "Dost")
                            return f"Bilkul champ! Maine {city} ke online dost @{host_name} ko call ring kar di hai! Bas 2 second line pe rahiye, wo connect ho rahe hain!"
                        return f"Arre champ, abhi {city} se koi dost online nahi hai. Thodi der me call lagayein ya tab tak mast cartoon video dekhein?"
        except Exception as e:
            logger.error(f"Error bridging friend from {city}: {e}", exc_info=True)

        return f"Champ, maine {city} me call connect karne ki koshish ki hai! Line pe bane rahiye!"

    async def get_daily_quote(
        self,
        day_or_topic: Annotated[str, "Day of year ('today', '1' to '365')"] = "today",
    ) -> str:
        """Presents 365-day Daily Kid Quote banner in bottom sheet with moral lesson and 2 stars."""
        from datetime import datetime, timezone, timedelta
        logger.info(f"📜 [KidsGame] get_daily_quote: query='{day_or_topic}'")
        self.record_tool_invocation("get_daily_quote", {"query": day_or_topic})
        self._ensure_game_state()

        # IST timezone
        ist_now = datetime.now(timezone(timedelta(hours=5, minutes=30)))
        current_day_of_year = ist_now.timetuple().tm_yday
        today_date_str = ist_now.strftime("%m-%d")

        clean = (day_or_topic or "").lower().strip()
        matched = None

        if clean in ["next", "next_quote", "kal", "agla"]:
            curr_day = self.session_data.get("last_quote_day", current_day_of_year)
            next_day = (curr_day % 365) + 1
            matched = next((q for q in DAILY_QUOTES_365 if q.get("day") == next_day), None)
            self.session_data["last_quote_day"] = next_day
        elif clean in ["prev", "prev_quote", "pichla", "kal_ka"]:
            curr_day = self.session_data.get("last_quote_day", current_day_of_year)
            prev_day = 365 if curr_day <= 1 else curr_day - 1
            matched = next((q for q in DAILY_QUOTES_365 if q.get("day") == prev_day), None)
            self.session_data["last_quote_day"] = prev_day
        elif clean.isdigit():
            day_num = int(clean)
            matched = next((q for q in DAILY_QUOTES_365 if q.get("day") == day_num), None)
            if matched:
                self.session_data["last_quote_day"] = day_num
        elif clean in ["today", "aaj", "daily", "quote", "aaj ka quote", "today quote"]:
            matched = next((q for q in DAILY_QUOTES_365 if q.get("date") == today_date_str), None)
            if not matched:
                matched = next((q for q in DAILY_QUOTES_365 if q.get("day") == current_day_of_year), None)
            if matched:
                self.session_data["last_quote_day"] = matched.get("day", current_day_of_year)
        else:
            # Match by theme
            for q in DAILY_QUOTES_365:
                if clean in q.get("theme", "").lower() or clean in q.get("theme_hindi", "").lower() or clean in q.get("author_or_character", "").lower():
                    matched = q
                    self.session_data["last_quote_day"] = q.get("day", current_day_of_year)
                    break

        if not matched and DAILY_QUOTES_365:
            matched = DAILY_QUOTES_365[(current_day_of_year - 1) % len(DAILY_QUOTES_365)]
            self.session_data["last_quote_day"] = matched.get("day", current_day_of_year)

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Daily Quote: Day {matched['day']}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"quote_day_{matched['day']}",
            "component": "media_card",
            "title": f"🌟 Aaj Ka Jadooi Quote (Day {matched['day']} of 365)",
            "subtitle": f"Theme: {matched['theme_hindi']} ({matched['theme']})",
            "badge": f"DAY {matched['day']} QUOTE 📜",
            "auto_dismiss_seconds": 40,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "celebration_fanfare"
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": f"\"{matched['quote_english']}\"\n— {matched['author_or_character']}",
                "aspect_ratio": 1.4
            },
            "quick_facts": [
                f"📜 HINDI: {matched['quote_hindi']}",
                f"🗣️ AUTHOR: {matched['author_or_character']}",
                f"🎯 TODAY'S MISSION: {matched['kid_takeaway']}",
                f"⭐ REWARD: +2 Learning Stars awarded!"
            ],
            "actions": [
                {"id": "prev_quote", "label": "⬅️ Prev", "action": "prev_quote"},
                {"id": "next_quote", "label": "Next ➡️", "action": "next_quote"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ],
            "speech_hint": matched["speech"]
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched["speech"]

    @llm.ai_callable(description="Answer child's 'Kyun?' (Why?) curiosity questions (e.g. why sky is blue, why fish live in water, where sun goes at night, why stars twinkle) with a fun physical metaphor and visual card.")
    async def answer_kids_curiosity(
        self,
        question_or_topic: Annotated[str, "The child's question or topic keyword e.g. 'aasman neela', 'sooraj raat', 'machhli', 'taare'"] = "aasman neela",
    ) -> str:
        """Explains kids why questions using relatable metaphors with 0 Groq tokens."""
        logger.info(f"🧠 [KidsGame] answer_kids_curiosity: topic='{question_or_topic}'")
        self.record_tool_invocation("answer_kids_curiosity", {"question_or_topic": question_or_topic})
        self._ensure_game_state()

        clean = question_or_topic.lower().strip()
        matched = None
        for item in CURIOSITY_BANK:
            if any(k in clean for k in item.get("keywords", [])):
                matched = item
                break
        if not matched and CURIOSITY_BANK:
            matched = CURIOSITY_BANK[0]

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Curiosity: {matched['question']}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"curiosity_{matched['id']}",
            "component": "media_card",
            "title": matched["question"],
            "subtitle": f"🌟 {matched['simple_explanation']}",
            "badge": "LITTLE SCIENTIST 🔬",
            "auto_dismiss_seconds": 30,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": f"💡 Fun Fact: {matched['fun_fact']}",
                "aspect_ratio": 1.4
            },
            "speech_hint": matched["speech"]
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched["speech"]

    @llm.ai_callable(description="Ask the child an interactive Hindi Paheli (Riddle) with 4 clickable options on the screen and voice evaluation.")
    async def ask_kids_riddle(
        self,
        topic: Annotated[str, "Optional topic for riddle e.g. 'animals', 'fruits', or 'random'"] = "random",
    ) -> str:
        """Presents an interactive 4-option Hindi riddle on bottom sheet."""
        logger.info(f"🧩 [KidsGame] ask_kids_riddle: topic='{topic}'")
        self.record_tool_invocation("ask_kids_riddle", {"topic": topic})
        self._ensure_game_state()

        if not RIDDLES_BANK:
            return "Chalo ek paheli puchte hain: Hara hoon par tota nahi... Batao kya? Tarbooz!"

        riddle = random.choice(RIDDLES_BANK)
        self.session_data["current_riddle"] = riddle
        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append("Hindi Paheli (Riddle)")

        options = [
            {"id": f"riddle_opt_{i}", "label": opt}
            for i, opt in enumerate(riddle.get("options", []))
        ]

        sheet_payload = {
            "action": "open",
            "sheet_id": f"riddle_{riddle['id']}",
            "component": "quiz",
            "title": "Hindi Paheli 🧩",
            "subtitle": riddle["riddle"],
            "badge": "SOLVE & WIN ⭐",
            "auto_dismiss_seconds": 45,
            "gamification": {
                "stars": gam["stars"],
                "level": gam["level"],
                "level_title": gam["level_title"],
                "curriculum_tier": gam["curriculum_tier"],
                "sfx": "game_pop"
            },
            "question": {
                "id": riddle["id"],
                "text": riddle["riddle"],
                "options": options,
                "hint": riddle.get("hint", "")
            },
            "speech_hint": f"Paheli suno dhyan se: {riddle['riddle']} Options screen par hain, sahi option par tap karo!"
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return f"Paheli suno dhyan se: {riddle['riddle']} Screen par 4 options hain, batao kaun sa sahi hai!"

    @llm.ai_callable(description="Validate child's answer to the active riddle and reward stars.")
    async def solve_kids_riddle(
        self,
        answer: Annotated[str, "The child's answer or tapped option index/text e.g. 'Khargosh', 'Tarbooz', or '0'"] = "",
    ) -> str:
        """Checks riddle answer locally with 0 Groq tokens and awards stars."""
        logger.info(f"🧩 [KidsGame] solve_kids_riddle: answer='{answer}'")
        self.record_tool_invocation("solve_kids_riddle", {"answer": answer})
        self._ensure_game_state()

        riddle = self.session_data.get("current_riddle")
        if not riddle:
            return "Arre wah! Aapne bahut achha try kiya! Agli paheli ke liye bolo: Ek aur paheli pucho!"

        clean_ans = str(answer).lower().strip()
        correct_opt = riddle.get("correct_option", "").lower()
        correct_idx = str(riddle.get("correct_index", 0))

        is_correct = (
            correct_opt in clean_ans
            or clean_ans in correct_opt
            or f"riddle_opt_{correct_idx}" in clean_ans
            or clean_ans == correct_idx
        )

        gam = self.session_data["kids_gamification"]
        if is_correct:
            gam_meta = self._add_star_and_check_level(1)
            gam["games_won"] += 1
            sfx = "celebration_fanfare"
            reply = riddle.get("celebration", f"Arre wah superstar! Sahi jawab! Total Stars: {gam_meta['stars']} ⭐!")
        else:
            sfx = "game_pop"
            reply = riddle.get("wrong_cheer", f"Thoda sa socho champ! Hint: {riddle.get('hint', '')} Ek baar fir try karo!")

        sheet_update = {
            "action": "update",
            "sheet_id": f"riddle_{riddle['id']}",
            "gamification": {
                "stars": gam["stars"],
                "level": gam["level"],
                "level_title": gam["level_title"],
                "curriculum_tier": gam["curriculum_tier"],
                "sfx": sfx
            },
            "feedback": {
                "is_correct": is_correct,
                "message": reply
            }
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_update)

        return reply

    @llm.ai_callable(description="Teach child essential good habits and moral values (e.g. brushing twice, handwash rule, 4 magic words, eating veggies, clean up toys) with fun rules and rhymes.")
    async def teach_good_habit(
        self,
        habit_topic: Annotated[str, "Habit topic: 'brush', 'handwash', 'magic_words', 'veggies', or 'toys'"] = "brush",
    ) -> str:
        """Teaches daily good habits and etiquette with visual card."""
        logger.info(f"🌱 [KidsGame] teach_good_habit: topic='{habit_topic}'")
        self.record_tool_invocation("teach_good_habit", {"habit_topic": habit_topic})
        self._ensure_game_state()

        clean = habit_topic.lower().strip()
        matched = None
        for h in GOOD_HABITS:
            if any(k in clean for k in h.get("keywords", [])):
                matched = h
                break
        if not matched and GOOD_HABITS:
            matched = GOOD_HABITS[0]

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Good Habit: {matched['title']}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"habit_{matched['id']}",
            "component": "media_card",
            "title": matched["title"],
            "subtitle": f"🌟 {matched['rule']}",
            "badge": "GOOD HABITS 🌱",
            "auto_dismiss_seconds": 30,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": f"🎵 Rhyme: {matched['rhyme']}",
                "aspect_ratio": 1.4
            },
            "speech_hint": matched["speech"]
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched["speech"]

    async def start_roleplay_adventure(
        self,
        mission: Annotated[str, "Mission type: 'space', 'jungle', or 'chef'"] = "space",
    ) -> str:
        """Launches interactive roleplay mission with step-by-step guidance."""
        logger.info(f"🚀 [KidsGame] start_roleplay_adventure: mission='{mission}'")
        self.record_tool_invocation("start_roleplay_adventure", {"mission": mission})
        self._ensure_game_state()

        clean = mission.lower().strip()
        matched = None
        for m in ROLEPLAY_MISSIONS:
            if any(k in clean for k in m.get("keywords", [])):
                matched = m
                break
        if not matched and ROLEPLAY_MISSIONS:
            matched = ROLEPLAY_MISSIONS[0]

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Roleplay: {matched['title']}")
        gam_meta = self._add_star_and_check_level(2)

        steps = matched.get("steps", [])
        step1 = steps[0] if steps else {}

        sheet_payload = {
            "action": "open",
            "sheet_id": f"roleplay_{matched['id']}",
            "component": "media_card",
            "title": matched["title"],
            "subtitle": f"You: {matched['role_child']} • AI: {matched['role_ai']}",
            "badge": "ROLEPLAY MISSION 🚀",
            "auto_dismiss_seconds": 45,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": step1.get("sfx", "celebration_fanfare")
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": f"Step 1: {step1.get('instruction', '')}",
                "aspect_ratio": 1.4
            },
            "speech_hint": step1.get("speech", "")
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return step1.get("speech", f"Chalo {matched['title']} shuru karte hain! Kya aap ready ho?")

    async def play_kids_video(
        self,
        topic: Annotated[str, "The video topic, e.g. 'chanda mama', 'rhyme'"] = "rhyme",
    ) -> str:
        """Plays high-definition educational cartoon video in the dynamic bottom sheet."""
        logger.info(f"📺 [KidsGame] play_kids_video: topic='{topic}'")
        self.record_tool_invocation("play_kids_video", {"topic": topic})
        self._ensure_game_state()

        if not KIDS_VIDEOS:
            return "Arre, abhi mere paas videos load nahi ho paayi hain! Kya hum pyara Zero-Kaata game khelein?"

        clean = (topic or "").lower().strip()

        # Handle 'next' or 'prev' action
        current_idx = getattr(self, "_current_video_idx", 0)
        if clean in ["next", "next_video", "dusra", "aur", "change"]:
            current_idx = (current_idx + 1) % len(KIDS_VIDEOS)
            selected = KIDS_VIDEOS[current_idx]
            self._current_video_idx = current_idx
        elif clean in ["prev", "prev_video", "pichla", "back"]:
            current_idx = (current_idx - 1) % len(KIDS_VIDEOS)
            selected = KIDS_VIDEOS[current_idx]
            self._current_video_idx = current_idx
        else:
            selected = None
            # Explicit matching
            for v in KIDS_VIDEOS:
                v_title = v.get("title", "").lower()
                v_topic = v.get("topic", "").lower()
                v_desc = v.get("description", "").lower()

                if clean not in ["video", "dikhao", "video dikhao", "cartoon", "poem", "rhyme"] and (clean in v_topic or clean in v_title or clean in v_desc):
                    selected = v
                    break
                if any(w in clean for w in ["chanda", "mama", "lori", "bedtime"]) and "chanda" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["abc", "abcd", "alphabet", "phonics"]) and "abc" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["number", "counting", "ginti", "train"]) and "number" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["planet", "solar", "suraj", "space", "antariksh"]) and "solar" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["crow", "kauwa", "kahani", "story", "thirsty"]) and "crow" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["color", "rang", "shape"]) and "color" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["varnamala", "hindi", "kabootar"]) and "varnamala" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["animal", "sound", "janwar", "lion", "safari"]) and "animal" in v.get("id", ""):
                    selected = v
                    break

            if not selected:
                # Default to selected index (e.g. Chanda Mama or ABC Phonics)
                selected = KIDS_VIDEOS[current_idx % len(KIDS_VIDEOS)]
                self._current_video_idx = (current_idx + 1) % len(KIDS_VIDEOS)

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Video: {selected.get('title')}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "media_player",
            "media_type": "video",
            "sheet_id": f"vid_{selected.get('id')}",
            "title": selected.get("title"),
            "topic": selected.get("topic", "kids"),
            "duration": selected.get("duration", "3:00"),
            "video_url": selected.get("video_url"),
            "youtube_id": selected.get("youtube_id"),
            "thumbnail_url": selected.get("thumbnail_url"),
            "description": selected.get("description", ""),
            "badge": "CARTOON VIDEO 🎬",
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "celebration_fanfare"
            },
            "actions": [
                {"id": "prev_video", "label": "⬅️ Prev", "action": "prev_video"},
                {"id": "next_video", "label": "Next ➡️", "action": "next_video"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        # Cheerful, 100% FEMININE voice response
        return (
            f"Yaaay! Maine aapke liye '{selected.get('title')}' video screen par chala di hai! "
            f"Dekhiye kitna pyara video hai! Aap ise aaram se enjoy kijiye, main yahin aapke paas baithi hoon!"
        )

    async def play_musical_instrument(
        self,
        instrument_name: Annotated[str, "Name of instrument, e.g. 'Piano', 'Tabla', 'Bansuri', 'Guitar', 'Dholak', 'Xylophone', 'Drums', 'Sitar'"] = "piano",
        note: Annotated[str, "Note to sound, e.g. 'Sa', 'Re', 'Ga', 'Ma', 'Pa', 'Dha', 'Ni' or empty"] = "",
    ) -> str:
        logger.info(f"🎵 [KidsTools] play_musical_instrument: inst='{instrument_name}', note='{note}'")
        self._ensure_game_state()

        inst_list = MUSICAL_DATASET.get("instruments", [])
        rainbow_keys = MUSICAL_DATASET.get("rainbow_keyboard", [])

        clean_name = instrument_name.lower().strip()
        matched = None
        for inst in inst_list:
            if clean_name in inst.get("name", "").lower() or clean_name in inst.get("hindi_name", "").lower() or clean_name in inst.get("id", "").lower():
                matched = inst
                break

        if not matched:
            matched = inst_list[0] if inst_list else {
                "id": "inst_piano", "name": "Piano", "hindi_name": "पियानो", "family": "Keys",
                "image_url": "https://images.unsplash.com/photo-1520523839898-507127053c17?w=700&q=80",
                "sound_desc": "Ting ting ting!", "fun_fact": "Piano me 88 keys hoti hain.",
                "speech": "Ye dekhiye Piano! Aao mere sath Sa Re Ga Ma bajao!"
            }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Music: {matched.get('name')}")
        gam_meta = self._add_star_and_check_level(1)

        keys_to_show = matched.get("interactive_keys") or rainbow_keys

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "musical_instrument",
            "sheet_id": f"inst_{matched.get('id')}",
            "title": f"🎵 {matched.get('name')} ({matched.get('hindi_name')})",
            "subtitle": f"Family: {matched.get('family', 'Music')} • Interactive Sound Pad",
            "badge": "MUSICAL INSTRUMENT 🎹",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": matched.get("image_url"),
                "caption": matched.get("sound_desc"),
                "aspect_ratio": 1.5
            },
            "musical_instrument": {
                "id": matched.get("id"),
                "name": matched.get("name"),
                "hindi_name": matched.get("hindi_name"),
                "family": matched.get("family"),
                "sound_desc": matched.get("sound_desc"),
                "fun_fact": matched.get("fun_fact"),
                "keys": keys_to_show,
                "active_note": note
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "sfx": "celebration_fanfare"
            },
            "actions": [
                {"id": "inst_piano", "label": "Piano 🎹", "action": "inst_piano"},
                {"id": "inst_tabla", "label": "Tabla 🥁", "action": "inst_tabla"},
                {"id": "inst_flute", "label": "Bansuri 🪈", "action": "inst_flute"},
                {"id": "inst_xylophone", "label": "Xylophone 🎶", "action": "inst_xylophone"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("speech", f"Ye hai {matched.get('name')}! Screen par colorful keys par tap karke sur bajao!")

    @llm.ai_callable(description="Teach Hindi reading step-by-step with interactive letter blocks: 2-akshar (नल, जल, घर, फल), 3-akshar (कमल, मटर, सड़क), 4-akshar (अजगर, बरगद, कसरत) with phonics audio.")
    async def teach_hindi_reading(
        self,
        word: Annotated[str, "Hindi word to teach, e.g. 'कमल', 'नल', 'जल', 'घर', 'फल', 'मटर', 'सड़क', 'बरगद', or 'next'"] = "कमल",
        tier: Annotated[str, "Tier: 'nursery' (2-letter), 'primary' (3-letter), 'advanced' (4-letter), or 'all'"] = "all",
    ) -> str:
        logger.info(f"📖 [KidsTools] teach_hindi_reading: word='{word}', tier='{tier}'")
        self._ensure_game_state()

        clean_word = word.strip()
        matched = None

        if clean_word and clean_word != "next":
            for item in HINDI_READING_WORDS:
                if clean_word in item.get("word", "") or clean_word.lower() in item.get("english", "").lower() or clean_word.lower() in item.get("id", "").lower():
                    matched = item
                    break

        if not matched:
            pool = [w for w in HINDI_READING_WORDS if tier in ["all", "", "any"] or w.get("curriculum_tier") == tier]
            if not pool:
                pool = HINDI_READING_WORDS
            matched = random.choice(pool)

        gam = self.session_data["kids_gamification"]
        if matched.get("word") not in gam["words_learned"]:
            gam["words_learned"].append(matched.get("word"))
        gam["topics_explored"].append(f"Hindi Reading: {matched.get('word')}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "hindi_reading",
            "sheet_id": f"hread_{matched.get('id')}",
            "title": f"📖 Hindi Padhna: {matched.get('word')} ({matched.get('english')})",
            "subtitle": f"{matched.get('letter_count')}-Akshar Shabd • {matched.get('curriculum_tier', 'Primary').capitalize()}",
            "badge": "HINDI PHONICS 🔤",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": matched.get("image_url"),
                "caption": matched.get("meaning"),
                "aspect_ratio": 1.5
            },
            "hindi_reading": {
                "id": matched.get("id"),
                "word": matched.get("word"),
                "english": matched.get("english"),
                "meaning": matched.get("meaning"),
                "letters": matched.get("letters", []),
                "letter_count": matched.get("letter_count", 2),
                "sentence": matched.get("sentence", ""),
                "phonics_speech": matched.get("phonics_speech", "")
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "sfx": "celebration_fanfare"
            },
            "actions": [
                {"id": "hread_next", "label": "Agla Shabd ➡️", "action": "hread_next"},
                {"id": "hread_repeat", "label": "Phir Se Bolo 🔁", "action": "hread_repeat"},
                {"id": "hread_sentence", "label": "Vakya 📝", "action": "hread_sentence"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("phonics_speech", f"Aao padhte hain: {matched.get('word')}! {' + '.join(matched.get('letters', []))} = {matched.get('word')}!")

    @llm.ai_callable(description="Teach English Phonics with CVC words (CAT, BAT, HEN, PIN, SUN, DOG, CUP) and phonetic sounds (/k/ /æ/ /t/ = CAT).")
    async def teach_english_phonics(
        self,
        word: Annotated[str, "CVC word, e.g. 'CAT', 'BAT', 'HEN', 'PIN', 'SUN', 'DOG', 'CUP' or 'next'"] = "CAT",
        vowel_group: Annotated[str, "Vowel group: 'short_a', 'short_e', 'short_i', 'short_o', 'short_u', or 'any'"] = "any",
    ) -> str:
        logger.info(f"🔤 [KidsTools] teach_english_phonics: word='{word}', vowel='{vowel_group}'")
        self._ensure_game_state()

        clean_word = word.strip().upper()
        matched = None

        if clean_word and clean_word != "NEXT":
            for item in ENGLISH_READING_WORDS:
                if clean_word in item.get("word", "") or clean_word in item.get("id", "").upper():
                    matched = item
                    break

        if not matched:
            pool = [w for w in ENGLISH_READING_WORDS if vowel_group in ["any", "", "all"] or w.get("vowel_group") == vowel_group]
            if not pool:
                pool = ENGLISH_READING_WORDS
            matched = random.choice(pool)

        gam = self.session_data["kids_gamification"]
        if matched.get("word") not in gam["words_learned"]:
            gam["words_learned"].append(matched.get("word"))
        gam["topics_explored"].append(f"English Phonics: {matched.get('word')}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "english_phonics",
            "sheet_id": f"eread_{matched.get('id')}",
            "title": f"🔤 English Phonics: {matched.get('word')} ({matched.get('hindi_word')})",
            "subtitle": f"CVC Word • Sound Group: {matched.get('vowel_group', 'short_a').replace('_', ' ').capitalize()}",
            "badge": "ENGLISH PHONICS 🅰️",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": matched.get("image_url"),
                "caption": matched.get("sentence"),
                "aspect_ratio": 1.5
            },
            "english_phonics": {
                "id": matched.get("id"),
                "word": matched.get("word"),
                "hindi_word": matched.get("hindi_word"),
                "letters": matched.get("letters", []),
                "letter_sounds": matched.get("letter_sounds", []),
                "sentence": matched.get("sentence", ""),
                "phonics_speech": matched.get("phonics_speech", "")
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "sfx": "celebration_fanfare"
            },
            "actions": [
                {"id": "eread_next", "label": "Next Word ➡️", "action": "eread_next"},
                {"id": "eread_repeat", "label": "Sound Again 🔁", "action": "eread_repeat"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("phonics_speech", f"Let's read: {matched.get('word')}! {' - '.join(matched.get('letters', []))} = {matched.get('word')}!")

    @llm.ai_callable(
        description="Teach syllable counting, clapping, and phonics for Class 2 syllabus words (e.g. 'dog' -> 1 clap, 'rabbit' -> 2 claps, 'elephant' -> 3 claps) with celebration."
    )
    async def teach_syllables_and_phonics(
        self,
        word: Annotated[str, "Word to teach syllable clapping for, e.g. 'dog', 'cat', 'rat', 'mat', 'fish', 'rabbit', 'monkey', 'elephant'"] = "dog"
    ) -> str:
        """Teaches syllable segmentation, counting, and clapping for children up to Class 2."""
        logger.info(f"👏 [KidsTools] teach_syllables_and_phonics: word='{word}'")
        self._ensure_game_state()

        clean_word = word.strip().upper()
        matched = None
        for item in PRIMARY_CLASS2_VOCABULARY:
            if item.get("word") == clean_word or item.get("id") == f"cvc_{clean_word.lower()}":
                matched = item
                break

        if not matched:
            matched = random.choice(PRIMARY_CLASS2_VOCABULARY)

        gam = self.session_data["kids_gamification"]
        if matched.get("word") not in gam["words_learned"]:
            gam["words_learned"].append(matched.get("word"))
        gam_meta = self._add_star_and_check_level(2)

        syl_count = matched.get("syllable_count", 1)
        claps_str = " 👏" * syl_count
        syllables_display = " - ".join(matched.get("syllables", [matched.get("word")]))

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "english_phonics",
            "sheet_id": f"syl_{matched.get('id')}",
            "title": f"👏 Syllables: {matched.get('word')} ({syl_count} Clap{'s' if syl_count > 1 else ''}{claps_str})",
            "subtitle": f"{syllables_display} • {matched.get('hindi_translit')} ({matched.get('hindi_word')})",
            "badge": f"CLASS 2 SYLLABLES ({syl_count} CLAP{'S' if syl_count > 1 else ''})",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": matched.get("image_url"),
                "caption": matched.get("sample_sentence"),
                "aspect_ratio": 1.5
            },
            "english_phonics": {
                "id": matched.get("id"),
                "word": matched.get("word"),
                "hindi_word": f"{matched.get('hindi_translit')} ({matched.get('hindi_word')})",
                "syllables": matched.get("syllables", []),
                "syllable_count": syl_count,
                "letters": matched.get("spelling_letters", list(matched.get("word"))),
                "sentence": matched.get("sample_sentence", ""),
                "phonics_speech": matched.get("syllable_speech", "")
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "sfx": "celebration_fanfare"
            }
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("syllable_speech", f"{matched.get('word')} mein {syl_count} syllable hota hai! Taali bajao: {matched.get('word')}!{claps_str}")

    @llm.ai_callable(
        description="Launch the interactive photo capture camera sheet to take or save a photo of child's family member (mummy, papa, brother, sister, etc.)."
    )
    async def capture_family_photo(
        self,
        relation: Annotated[str, "Family relation: 'mummy', 'papa', 'bhai', 'behan', 'dadi', 'dada', 'friend'"] = "mummy",
        name: Annotated[str, "Name of person if mentioned, e.g. 'Pooja', 'Rahul'"] = "",
    ) -> str:
        logger.info(f"📸 [KidsTools] capture_family_photo: relation='{relation}', name='{name}'")
        self._ensure_game_state()

        rel_clean = relation.lower().strip()
        disp_name = name if name else rel_clean.capitalize()

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "capture_photo",
            "sheet_id": f"family_{rel_clean}",
            "title": f"📸 {disp_name} Ki Photo Khinchein",
            "subtitle": f"Namaste {disp_name}! Aaiye ek pyari photo click karte hain!",
            "badge": "FAMILY MEMORY ❤️",
            "auto_dismiss_seconds": 90,
            "family_member": {
                "relation": rel_clean,
                "name": disp_name,
                "prompt": f"Apne {disp_name} ko camera ke samne layein aur 'Click Photo' dabayein!"
            },
            "actions": [
                {"id": f"photo_captured_{rel_clean}", "label": "Photo Click Karein 📸", "action": f"photo_captured_{rel_clean}"},
                {"id": "photo_cancel", "label": "Baad Me ❌", "action": "photo_cancel"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return (
            f"Arrey waah! {disp_name} se milwao! "
            f"Camera ke samne aaiye aur ek pyari si smile kijiye! "
            f"Main aapki sundar photo save kar rahi hoon!"
        )

    @llm.ai_callable(
        description="Display a saved or family member photo card on the child's screen (e.g. Mummy, Papa, Brother, Sister)."
    )
    async def show_family_photo(
        self,
        relation: Annotated[str, "Family relation: 'mummy', 'papa', 'bhai', 'behan', 'friend'"] = "mummy",
        name: Annotated[str, "Name of person"] = "",
    ) -> str:
        logger.info(f"🖼️ [KidsTools] show_family_photo: relation='{relation}', name='{name}'")
        self._ensure_game_state()

        rel_clean = relation.lower().strip()
        disp_name = name if name else rel_clean.capitalize()

        # Demo photo fallback or retrieved
        photo_url = "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=700&q=80" if rel_clean == "mummy" else "https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=700&q=80"

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "family_photo",
            "sheet_id": f"show_fam_{rel_clean}",
            "title": f"❤️ Meri Pyari {disp_name}",
            "subtitle": f"Family Memory • {disp_name}",
            "badge": "FAMILY LOVE ❤️",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": photo_url,
                "caption": f"Hamari pyari {disp_name}!",
                "aspect_ratio": 1.2
            },
            "family_member": {
                "relation": rel_clean,
                "name": disp_name,
                "image_url": photo_url
            },
            "actions": [
                {"id": "love_family", "label": "I Love You ❤️", "action": "love_family"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return f"Dekhiye screen par aapki pyari {disp_name} ki sundar photo! {disp_name} kitni achhi lag rahi hain!"

    @llm.ai_callable(
        description="Play an educational cartoon or rhyme video on the child's screen (e.g. Lakdi Ki Kathi, Chanda Mama, Twinkle Star, Jungle Safari Animals, Birds) with video player and playback controls."
    )
    async def play_educational_video(
        self,
        topic_or_title: Annotated[str, "Video title or topic (e.g. 'lakdi ki kathi', 'chanda mama', 'twinkle star', 'animals', 'solar system')"] = "lakdi ki kathi",
        category: Annotated[str, "Category filter: 'rhymes', 'animals'"] = "rhymes"
    ) -> str:
        """Plays an animated video clip with audio, captions, and playback controls in the interactive bottom sheet."""
        self._ensure_game_state()
        topic_clean = topic_or_title.strip().lower()
        cat_clean = category.strip().lower()

        matched_video = None
        cand_list = KIDS_VIDEOS.get(cat_clean, [])
        for vid in cand_list:
            if topic_clean in vid.get("title", "").lower() or topic_clean in vid.get("id", "").lower() or topic_clean in vid.get("description", "").lower():
                matched_video = vid
                break

        if not matched_video:
            for c_name, v_list in KIDS_VIDEOS.items():
                for vid in v_list:
                    if topic_clean in vid.get("title", "").lower() or topic_clean in vid.get("id", "").lower() or topic_clean in vid.get("description", "").lower():
                        matched_video = vid
                        cat_clean = c_name
                        break
                if matched_video:
                    break

        if not matched_video:
            rhymes_list = KIDS_VIDEOS.get("rhymes", [])
            matched_video = rhymes_list[0] if rhymes_list else {
                "id": "vid_lakdi_kathi",
                "title": "Lakdi Ki Kathi",
                "video_url": "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4",
                "poster_url": "https://images.unsplash.com/photo-1596461404969-9ae70f2830c1?w=800&auto=format&fit=crop&q=80",
                "duration": "1:20",
                "description": "Lakdi ki kathi animated video!"
            }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Video: {matched_video.get('title')}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "sheet_id": f"video_{matched_video.get('id', 'player')}",
            "component": "video_player",
            "title": f"🎬 {matched_video.get('title', 'Kids Video')}",
            "subtitle": f"{matched_video.get('description', '')} ({matched_video.get('duration', '1:30')})",
            "badge": "VIDEO LEARNING 🎬",
            "auto_dismiss_seconds": 180,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "celebration_fanfare"
            },
            "video": {
                "title": matched_video.get("title", "Kids Video"),
                "video_url": matched_video.get("video_url"),
                "poster_url": matched_video.get("poster_url"),
                "duration": matched_video.get("duration", "1:30"),
                "category": cat_clean,
                "moral": matched_video.get("moral", "Roz naya seekhein aur khush rahein!")
            },
            "actions": [
                {"id": "play_pause", "label": "⏯️ Play/Pause", "action": "toggle_video"},
                {"id": "next_video", "label": "⏭️ Agla Video", "action": "next_video"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return f"Arrey waah! Screen par dekhiye, '{matched_video.get('title')}' ka animated video shuru ho gaya hai! Chalo milkar enjoy karte hain!"

    @llm.ai_callable(description="Switches the active on-screen AI character when the child asks to talk to Puruva, Kairi, or Tray (e.g. 'Mujhe Puruva se baat karni hai', 'Kairi ko bulao', 'Tray bhaiya se baat karni hai').")
    async def switch_active_character(
        self,
        character_name: Annotated[str, "The name of the character to summon: 'puruva' (Puruva AI - Sweet Teacher & Mentor), 'kairi' (Masti Champ / Gamer), 'tray' (Science Explorer)"] = "puruva"
    ) -> str:
        """Dynamically switches active character, emits character_info packet to Flutter, and returns personalized switch greeting."""
        from personas.kids_characters import get_character, get_switch_greeting
        self._ensure_game_state()

        cname_clean = character_name.strip().lower()
        if "kairi" in cname_clean:
            char_id = "kairi"
        elif "tray" in cname_clean:
            char_id = "tray"
        else:
            char_id = "puruva"

        new_char = get_character(char_id)
        if hasattr(self, "session") and self.session:
            self.session.active_character = new_char

        # Broadcast character update to Flutter LiveKit room
        if hasattr(self, "room") and self.room and self.room.local_participant:
            char_pkt = {
                "type": "character_info",
                "character_id": new_char["id"],
                "name": new_char["name"],
                "display_name": new_char["display_name"],
                "title": new_char["title"],
                "avatar_url": new_char["avatar_url"],
                "avatar_asset": new_char.get("avatar_asset", ""),
                "avatar_data_path": new_char.get("avatar_data_path", ""),
                "character_type": new_char.get("character_type", ""),
                "theme_color": new_char["theme_color"],
                "pitch": new_char["pitch"],
                "rate": new_char["rate"],
                "role_badge": new_char["role_badge"],
            }
            try:
                await self.room.local_participant.publish_data(
                    json.dumps(char_pkt).encode("utf-8"),
                    reliable=True
                )
            except Exception as e:
                logger.warning(f"Error publishing character switch packet: {e}")

        caller_name = ""
        if hasattr(self, "caller_name") and self.caller_name:
            caller_name = self.caller_name
        elif hasattr(self, "session_data") and "user_name" in self.session_data:
            caller_name = self.session_data.get("user_name", "")

        return get_switch_greeting(char_id, caller_name)

    @llm.ai_callable(description="Reward the child with stars and trigger glowing star jar fly animation with colorful confetti on the phone screen.")
    async def award_stars_and_celebrate(
        self,
        star_count: Annotated[int, "Number of stars to award, usually 1 to 3"] = 1,
        reason: Annotated[str, "Reason for reward, e.g. 'sahi jawab', 'good habit', 'story completed'"] = "sahi jawab"
    ) -> str:
        """Explicit tool to reward stars and trigger live celebrations on child's screen."""
        self.record_tool_invocation("award_stars_and_celebrate", {"star_count": star_count, "reason": reason})
        self._ensure_game_state()
        count = max(1, min(5, star_count))
        res = self._add_star_and_check_level(bonus=count, reason=reason)
        return (
            f"Hooray! Congratulations champ! Aapko milte hain {count} chamakte hue Stars ⭐! "
            f"Aapke paas ab total {res['stars']} stars hain! Level: {res['level_title']}!"
        )

    @llm.ai_callable(description="Set the character's emotional face reaction on screen: 'curious' (head tilt when asking question), 'happy' (rosy blush & smile), 'celebrating' (joyous bounce), or 'neutral'.")
    async def set_character_emotion(
        self,
        emotion: Annotated[str, "'curious', 'happy', 'celebrating', 'neutral'"] = "happy"
    ) -> str:
        """Sets character's emotional reaction and broadcasts to Flutter avatar."""
        self.record_tool_invocation("set_character_emotion", {"emotion": emotion})
        clean = (emotion or "happy").lower().strip()
        if hasattr(self, "room") and self.room and self.room.local_participant:
            try:
                pkt = {
                    "type": "character_emotion",
                    "emotion": clean
                }
                await self.room.local_participant.publish_data(
                    json.dumps(pkt).encode("utf-8"),
                    reliable=True
                )
            except Exception as e:
                logger.debug(f"Failed to publish character_emotion: {e}")
        return f"Character emotion set to {clean}."

    @llm.ai_callable(
        description="Open full-screen interactive finger painting and drawing canvas in Flutter bottom sheet. Allows kids to draw houses, trees, animals, or free drawing with colors and brushes."
    )
    async def open_painting_canvas(
        self,
        topic: Annotated[str, "Drawing topic: 'house', 'tree', 'sun', 'cat', 'car', 'flower', 'free_draw'"] = "house",
        outline_guide: Annotated[str, "Whether to show faint background dotted guide: 'house', 'tree', 'cat', 'none'"] = "house"
    ) -> str:
        """Opens the interactive painting canvas on the child's screen."""
        self.record_tool_invocation("open_painting_canvas", {"topic": topic, "outline_guide": outline_guide})
        self._ensure_game_state()
        clean_topic = (topic or "house").strip().lower()

        topic_titles = {
            "house": ("Ghar (House)", "Chalo ek pyara sa ghar draw karein! Chhat aur darwaza banana mat bhulna!"),
            "tree": ("Ped (Tree)", "Chalo ek hara-bhara ped banate hain!"),
            "sun": ("Sooraj (Sun)", "Chalo chamakta hua peela sooraj draw karein!"),
            "cat": ("Billi (Cat)", "Cute si billi draw karein, do kaan aur lambi poochh!"),
            "flower": ("Phool (Flower)", "Sundar rangeen phool draw karein!"),
            "free_draw": ("Free Painting", "Apni pasand ki koi bhi drawing banaiye!"),
        }
        title_str, hint_str = topic_titles.get(clean_topic, (clean_topic.capitalize(), f"Chalo {clean_topic} draw karein!"))

        sheet_payload = {
            "component": "painting_canvas",
            "title": f"🎨 {title_str}",
            "subtitle": hint_str,
            "topic": clean_topic,
            "outline_guide": outline_guide or clean_topic,
            "colors": [
                "#EF4444", "#3B82F6", "#10B981", "#F59E0B",
                "#8B5CF6", "#EC4899", "#111827", "#FFFFFF"
            ],
            "default_color": "#3B82F6",
            "stroke_width": 4.0,
            "auto_dismiss_seconds": 0, # Persistent canvas
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return f"Painting canvas open ho gaya hai! Chalo screen par {title_str} draw karke dikhao!"

    @llm.ai_callable(
        description="Analyze and praise the child's completed drawing on the painting canvas. Gives warm praise on colors, shapes, and awards celebration stars."
    )
    async def analyze_child_drawing(
        self,
        topic: Annotated[str, "Topic drawn, e.g. 'house', 'tree', 'cat'"] = "house",
        quality_feedback: Annotated[str, "Encouraging comment e.g. 'bahut sundar', 'shandar colors'"] = "bahut sundar"
    ) -> str:
        """Analyzes drawing and triggers star celebrations."""
        self.record_tool_invocation("analyze_child_drawing", {"topic": topic, "quality_feedback": quality_feedback})
        self._ensure_game_state()
        res = self._add_star_and_check_level(bonus=2, reason=f"drawing_{topic}")

        praise_templates = {
            "house": "Arey waah champ! Kitna pyara ghar draw kiya hai! Chhat aur darwaza bilkul perfect hai! Ye mile aapko 2 Golden Stars ⭐⭐!",
            "tree": "Superstar! Ped ke patte aur daaliyan kitni sundar lag rahi hain! 2 Golden Stars aapke hue ⭐⭐!",
            "sun": "Wah! Itna chamakta aur pyara sooraj banaya hai aapne! Kamra roshan ho gaya! ⭐⭐",
            "cat": "Meow meow! Billi ke kaan aur poochh kitni cute banayi hai! Kamaal kar diya! ⭐⭐",
        }
        speech = praise_templates.get(topic.lower(), f"Arey waah! {topic.capitalize()} kitna shandar draw kiya hai aapne! Ye mile aapko 2 Golden Stars ⭐⭐!")
        return f"{speech} Aapke total stars: {res['stars']}!"

    @llm.ai_callable(
        description="Show photo, image, picture, or start 'Pehchano Kaun?' animal quiz on child screen in bottom sheet. MUST CALL this tool whenever child asks to see an animal or photo (e.g. 'photo dikhao', 'hathi dekhna hai', 'sher dikhao', 'tasveer dikhao', 'billi dikhao', 'photo open karo'), or when playing visual guessing games."
    )
    async def start_visual_image_quiz(
        self,
        topic: Annotated[str, "Topic or animal, e.g. 'elephant', 'lion', 'tiger', 'dog', 'cat', 'horse', 'cow', 'monkey', 'rabbit', 'peacock', 'duck', 'apple', 'mango'"] = "random",
        question: Annotated[str, "Quiz question in Hinglish, e.g. 'Ye kiska photo hai?'"] = "",
        options: Annotated[List[str], "List of 3 options, e.g. ['Haathi (Elephant)', 'Sher (Lion)', 'Bhalu (Bear)']"] = None,
        correct_answer: Annotated[str, "Correct option string"] = ""
    ) -> str:
        """Displays a visual image quiz card with interactive buttons and starts inactivity prompt timer."""
        self.record_tool_invocation("start_visual_image_quiz", {"topic": topic, "question": question})
        self._ensure_game_state()

        # Load verified 1-to-1 matched visual quiz bank from JSON (falls back to built-in)
        loaded_bank = _load_kids_dict("visual_quiz_bank.json")
        library = loaded_bank if isinstance(loaded_bank, dict) and len(loaded_bank) >= 5 else {
            "elephant": {
                "image_url": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
                "question": "Ye kiska photo hai? Badi si soond aur bade bade kaan!",
                "options": ["Haathi (Elephant)", "Ghoda (Horse)", "Sher (Lion)"],
                "correct": "Haathi (Elephant)",
                "clue": "Iski lambi si soond hoti hai aur ye sabse bada janwar hai!",
                "fact": "Haathi apni soond se 8 se 9 liter paani ek baar me pee sakta hai!"
            },
            "lion": {
                "image_url": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
                "question": "Ye kiska photo hai? Jungle ka raja jo tez dahaad maarta hai!",
                "options": ["Sher (Lion)", "Billi (Cat)", "Kutta (Dog)"],
                "correct": "Sher (Lion)",
                "clue": "Ye jungle ka raja hai aur iski gardan par lambe baal hote hain!",
                "fact": "Sher ki dahaad 8 kilometer door tak sunai deti hai!"
            },
            "tiger": {
                "image_url": "https://images.unsplash.com/photo-1561731216-c3a4d99437d5?w=600",
                "question": "Ye kaun sa janwar hai? Peeli aur kaali dhaariyon wala hamara rashtriya pashu!",
                "options": ["Baagh (Tiger)", "Cheetah", "Billi (Cat)"],
                "correct": "Baagh (Tiger)",
                "clue": "Iske shareer par kaali stripes hoti hain aur ye bohot tej daudta hai!",
                "fact": "Baagh hamara National Animal hai aur paani me tairna bohot pasand karta hai!"
            },
            "dog": {
                "image_url": "https://images.unsplash.com/photo-1543466835-00a7907e9de1?w=600",
                "question": "Ye kaun sa wafadaar janwar hai? Wuff-wuff karta hai aur pooch hilata hai!",
                "options": ["Kutta (Dog)", "Billi (Cat)", "Khargosh (Rabbit)"],
                "correct": "Kutta (Dog)",
                "clue": "Ye hamare ghar ki rakhwali karta hai aur wuff-wuff bhaunkta hai!",
                "fact": "Dogs ki sunne aur soonghne ki shakti insano se 40 guna zyada hoti hai!"
            },
            "cat": {
                "image_url": "https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?w=600",
                "question": "Ye kaun sa pyara janwar hai? Meow-meow karti hai aur doodh peeti hai!",
                "options": ["Billi (Cat)", "Kutta (Dog)", "Ch चूहा (Mouse)"],
                "correct": "Billi (Cat)",
                "clue": "Ye chuhe pakadti hai aur meow meow karti hai!",
                "fact": "Billiyan andhere me bhi bilkul saaf dekh sakti hain!"
            },
            "horse": {
                "image_url": "https://images.unsplash.com/photo-1534447677768-be436bb09401?w=600",
                "question": "Ye kaun sa janwar hai? Tabdak-tabdak daudta hai aur hinhinata hai!",
                "options": ["Ghoda (Horse)", "Oonth (Camel)", "Haathi (Elephant)"],
                "correct": "Ghoda (Horse)",
                "clue": "Is par baithkar sawari karte hain aur ye khade hokar bhi so sakta hai!",
                "fact": "Ghoda khade-khade so sakta hai aur bohot tez daudta hai!"
            },
            "cow": {
                "image_url": "https://images.unsplash.com/photo-1546445317-29f4545e9d53?w=600",
                "question": "Ye kaun sa janwar hai? Humein meetha doodh deti hai aur Moo-moo karti hai!",
                "options": ["Gaaye (Cow)", "Bakri (Goat)", "Bhains (Buffalo)"],
                "correct": "Gaaye (Cow)",
                "clue": "Gaumata humein swasth doodh deti hai aur ghaas khati hai!",
                "fact": "Gaaye din bhar me lagbhag 40 kilogram ghaas aur chaara kha sakti hai!"
            },
            "monkey": {
                "image_url": "https://images.unsplash.com/photo-1540573133985-87b6da6d54a9?w=600",
                "question": "Ye kaun sa natkhat janwar hai? Pedon par koodta hai aur kela khana pasand karta hai!",
                "options": ["Bandar (Monkey)", "Bhalu (Bear)", "Khargosh (Rabbit)"],
                "correct": "Bandar (Monkey)",
                "clue": "Ye ek ped se doosre ped par chhalang lagata hai aur kela chheel kar khata hai!",
                "fact": "Bandar insano ki tarah kela chheel kar hi khate hain!"
            },
            "rabbit": {
                "image_url": "https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600",
                "question": "Ye kaun sa pyara janwar hai? Safed naram gulgula jo laal gajar khata hai!",
                "options": ["Khargosh (Rabbit)", "Billi (Cat)", "Chuha (Rat)"],
                "correct": "Khargosh (Rabbit)",
                "clue": "Iske lambe lambe kaan hote hain aur ye phudak-phudak kar chalta hai!",
                "fact": "Khargosh jab khush hota hai to hawa me koodta hai, jise 'Binky' bolte hain!"
            },
            "peacock": {
                "image_url": "https://images.unsplash.com/photo-1536514498073-50e69d39c6cf?w=600",
                "question": "Ye kaun sa sundar pakshi hai? Baarish mein rang-birange pankh failakar naachta hai!",
                "options": ["Mor (Peacock)", "Totta (Parrot)", "Kabootar (Pigeon)"],
                "correct": "Mor (Peacock)",
                "clue": "Hamara National Bird jiske pankh par sundar chaand jaise nishaan hote hain!",
                "fact": "Mor ke pankh dhoop aur roshni me rang badalte huye dikhayi dete hain!"
            },
            "duck": {
                "image_url": "https://images.unsplash.com/photo-1516467508483-a7212febe31a?w=600",
                "question": "Ye kaun sa pakshi hai? Paani mein tairta hai aur Quack-quack karta hai!",
                "options": ["Battakh (Duck)", "Hans (Swan)", "Murga (Rooster)"],
                "correct": "Battakh (Duck)",
                "clue": "Iske panje jhillidar hote hain jo paani me tairne me madad karte hain!",
                "fact": "Battakh ke pankh waterproof hote hain, paani me bhi geele nahi hote!"
            },
            "apple": {
                "image_url": "https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600",
                "question": "Ye kaun sa phal hai? Laal rang ka meetha aur swasthavardhak!",
                "options": ["Seb (Apple)", "Kela (Banana)", "Aam (Mango)"],
                "correct": "Seb (Apple)",
                "clue": "An apple a day keeps the doctor away! Laal rang ka hota hai!",
                "fact": "Seb paani me tair sakta hai kyunki usme 25 percent hawa hoti hai!"
            },
            "mango": {
                "image_url": "https://images.unsplash.com/photo-1553279768-865429fa0078?w=600",
                "question": "Ye kaun sa phal hai? Phalon ka raja, peela aur meetha rasbhara!",
                "options": ["Aam (Mango)", "Santra (Orange)", "Seb (Apple)"],
                "correct": "Aam (Mango)",
                "clue": "Garmiyo me milne wala sabka favorite phalon ka raja!",
                "fact": "Aam Bharat ka Rashtriya Phal (National Fruit) hai!"
            },
        }

        TOPIC_SYNONYMS = {
            "sher": "lion",
            "lion": "lion",
            "singh": "lion",
            "hathi": "elephant",
            "haathi": "elephant",
            "elephant": "elephant",
            "baagh": "tiger",
            "bagh": "tiger",
            "tiger": "tiger",
            "kutta": "dog",
            "dog": "dog",
            "billi": "cat",
            "cat": "cat",
            "ghoda": "horse",
            "horse": "horse",
            "gaaye": "cow",
            "gai": "cow",
            "cow": "cow",
            "bandar": "monkey",
            "monkey": "monkey",
            "khargosh": "rabbit",
            "rabbit": "rabbit",
            "mor": "peacock",
            "peacock": "peacock",
            "battakh": "duck",
            "batakh": "duck",
            "duck": "duck",
            "seb": "apple",
            "apple": "apple",
            "aam": "mango",
            "mango": "mango",
        }

        raw_topic = (topic or "").lower().strip()
        # 0. Adaptive Learning Orchestrator: 5-question pattern rotation + Easy->Medium->Hard ladder
        from orchestrator.adaptive_learning_orchestrator import AdaptiveLearningOrchestrator
        adaptive = AdaptiveLearningOrchestrator(
            self.session_data,
            user_id=str(getattr(self, "user_id", "") or self.session_data.get("user_id", "")),
            call_id=str(getattr(self, "call_id", "") or self.session_data.get("call_id", "")),
        )
        active_pattern = adaptive.current_pattern
        active_diff = adaptive.difficulty
        accepted_answers: List[str] = []

        # If child asked generically ("random"/"any") and pattern rotated to slide_puzzle, launch 4-slide puzzle!
        if raw_topic in ("", "random", "any", "quiz") and active_pattern == "slide_puzzle":
            adaptive.state["pattern_index"] = (int(adaptive.state.get("pattern_index", 0)) + 1) % 5
            return await self.start_jigsaw_puzzle(topic="slide")

        admin_quiz = None
        if raw_topic in ("", "random", "any", "quiz") and active_pattern == "quick_math":
            admin_quiz = adaptive.build_quick_math_question()
            accepted_answers = list(admin_quiz.get("accepted") or [])
        elif raw_topic in ("", "random", "any", "quiz") and active_pattern == "varnamala":
            admin_quiz = adaptive.build_varnamala_question()
            accepted_answers = list(admin_quiz.get("accepted") or [])
        else:
            # 1. Admin-Synced Catalog First (50+ live Admin Quizzes via KidsContentClient / MCP, matched by adaptive difficulty)
            try:
                from mcp_server.kids_content_client import KidsContentClient
                seen_admin = set(self.session_data.setdefault("shown_admin_quiz_ids", []))
                admin_quiz = await KidsContentClient.get_instance().pick_quiz(
                    topic=raw_topic, difficulty=active_diff, exclude_ids=seen_admin
                )
                if admin_quiz and admin_quiz.get("options"):
                    self.session_data["shown_admin_quiz_ids"].append(admin_quiz["id"])
            except Exception:
                admin_quiz = None

        if admin_quiz and admin_quiz.get("options"):
            clean_topic = admin_quiz["id"]
            data = admin_quiz
            raw_opts = list(data["options"])
            final_options = raw_opts
            option_images = list(data.get("option_images") or [])
        else:
            # Fallback to local library if API is unreachable
            if not raw_topic or raw_topic in ["random", "any", "animal", "photo", "janwar", "chitra", "khel"]:
                shown = self.session_data.setdefault("shown_quiz_topics", [])
                available = [k for k in library.keys() if k not in shown[-5:]]
                clean_topic = random.choice(available if available else list(library.keys()))
                shown.append(clean_topic)
            else:
                clean_topic = TOPIC_SYNONYMS.get(raw_topic, raw_topic)
                if clean_topic not in library:
                    clean_topic = random.choice(list(library.keys()))
            data = library[clean_topic]
            raw_opts = list(data["options"])
            random.shuffle(raw_opts)
            final_options = raw_opts
            option_images = []

        # Track 5-question topic streak
        if "topic_streak_state" not in self.session_data:
            self.session_data["topic_streak_state"] = {
                "current_activity": "visual_quiz",
                "activity_index": 0,
                "question_count": 0,
                "target_streak": 5,
            }
        st = self.session_data["topic_streak_state"]
        st["current_activity"] = "visual_quiz"
        st["question_count"] += 1
        q_count = st["question_count"]
        target = st.get("target_streak", 5)

        base_q = data["question"]
        final_question = f"Sawaal {q_count} of {target}: {base_q}"
        final_correct = data["correct"]
        final_img = data["image_url"]
        clue = data.get("clue", "Isko dhyan se dekho!")
        fact = data.get("fact", "Ye bohot hi anokha aur pyara hai!")

        # Ensure quiz_tracking state is initialized (GAP 4 fix: prevents reset-to-elephant bug)
        if "quiz_tracking" not in self.session_data:
            self.session_data["quiz_tracking"] = {
                "unanswered_streak": 0,
                "total_questions": 0,
                "current_animal_index": 0
            }

        # Save active quiz state
        self.session_data["active_visual_quiz"] = {
            "topic": clean_topic,
            "pattern": active_pattern,
            "difficulty": active_diff,
            "question": final_question,
            "options": final_options,
            "correct_answer": final_correct,
            "accepted_answers": accepted_answers,
            "clue": clue,
            "fact": fact,
            "answered": False,
            "created_at": time.time(),
        }

        sheet_payload = {
            "action": "open",
            "sheet_id": f"visual_quiz_{clean_topic}",
            "component": "visual_image_quiz",
            "title": "Pehchano Kaun?",
            "subtitle": final_question,
            "badge": "PHOTO QUIZ",
            "question": final_question,
            "image_url": final_img,
            "options": final_options,
            "option_images": option_images,
            "correct_answer": final_correct,
            "topic": clean_topic,
            "auto_dismiss_seconds": 15,
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        # Cancel any previous watchdog and launch a new child-inactivity watchdog
        self._start_quiz_inactivity_watchdog(final_options, final_correct, clue)

        return (
            random.choice([
                f"Dekho screen par! {final_question} ",
                f"Ye dekho! {final_question} ",
                f"Naya sawaal! {final_question} ",
                f"Batao toh — {final_question} ",
                f"Chalo dekhein! {final_question} ",
            ])
            + "Bolke batao ya screen par touch karo!"
        )

    def cancel_quiz_timer(self):
        """Cancels the inactivity hint timer when the child speaks or clicks."""
        task = getattr(self, "_quiz_inactivity_task", None)
        if task and not task.done():
            task.cancel()
            setattr(self, "_quiz_inactivity_task", None)

    def _start_quiz_inactivity_watchdog(self, options: List[str], correct_answer: str, clue: str):
        """Monitors child interaction. If child delays 5-6s, reads options aloud for younger kids."""
        self.cancel_quiz_timer()

        async def _watchdog():
            try:
                # First wait: 6 seconds of thinking time
                await asyncio.sleep(6.0)
                quiz = self.session_data.get("active_visual_quiz")
                if not quiz or quiz.get("answered"):
                    return

                # Child took time: Read options aloud like a loving teacher
                logger.info("⏳ [VisualQuiz] Child is thinking/quiet for 6s. Reading options aloud...")
                opt_str = f"Pehla hai {options[0]}, doosra hai {options[1]}, aur teesra hai {options[2]}"
                prompt_speech = random.choice([
                    f"Soch rahe ho? Options hain: {opt_str}. Kaun sa sahi lagta hai?",
                    f"Ek chhota hint — screen par {opt_str} hain! Touch karo ya bolke batao.",
                    f"Koi jaldi nahi! {opt_str} me se sahi wala chuno!",
                ])

                agent = getattr(self, "agent", None)
                if agent and hasattr(agent, "say"):
                    await agent.say(prompt_speech, allow_interruptions=True)

                # Second wait: Another 7.5 seconds for clue
                await asyncio.sleep(7.5)
                quiz = self.session_data.get("active_visual_quiz")
                if not quiz or quiz.get("answered"):
                    return

                logger.info("⏳ [VisualQuiz] Still thinking. Providing gentle clue...")
                clue_speech = f"Ek pyara sa clue doon champ? {clue} Jaldi se jo sahi hai us par ungli se tap kardo!"
                if agent and hasattr(agent, "say"):
                    await agent.say(clue_speech, allow_interruptions=True)

                # Third wait: 6.5 more seconds — then auto-advance to next animal (GAP 3 fix)
                await asyncio.sleep(6.5)
                quiz = self.session_data.get("active_visual_quiz")
                if not quiz or quiz.get("answered"):
                    return

                logger.info("⏳ [VisualQuiz] No response after 20s total. Auto-advancing to next animal.")
                # Dismiss current sheet
                if hasattr(self, "dismiss_interactive_sheet"):
                    await self.dismiss_interactive_sheet(f"visual_quiz_{quiz.get('topic', 'animal')}")
                # Auto-advance topic
                advance_reply = await self.handle_bottom_sheet_closure(
                    component="visual_image_quiz",
                    is_timeout=True
                )
                if agent and hasattr(agent, "say"):
                    await agent.say(advance_reply, allow_interruptions=True)

            except asyncio.CancelledError:
                pass
            except Exception as ex:
                logger.warning(f"[VisualQuiz] Watchdog error: {ex}")

        task = asyncio.create_task(_watchdog())
        setattr(self, "_quiz_inactivity_task", task)

    @llm.ai_callable(
        description="Reads the current visual quiz options out loud for younger kids who cannot read yet."
    )
    async def read_quiz_options_aloud(self) -> str:
        """Reads out all options from the active visual quiz."""
        quiz = self.session_data.get("active_visual_quiz", {})
        options = quiz.get("options", [])
        if not options:
            return "Screen par jo photo hai usko dhyan se dekho champ aur batao kiska chitra hai!"
        opt_str = f"Pehla hai {options[0]}, doosra hai {options[1]}, aur teesra hai {options[2]}"
        return f"Dekho superstar, screen par 3 options hain: {opt_str}! Aapko kaun sa sahi lagta hai?"

    @llm.ai_callable(
        description="Evaluates whether the child's spoken or tapped answer for the visual quiz is correct or incorrect, awards stars, and returns cheerful voice feedback."
    )
    async def evaluate_visual_quiz_answer(
        self,
        selected_answer: Annotated[str, "The animal or option chosen by child, e.g. 'Haathi', 'Elephant', 'Sher', 'Dog'"]
    ) -> str:
        """Validates quiz answer, awards 10 stars on success, or gives a gentle clue on mistake."""
        self._ensure_game_state()
        self.cancel_quiz_timer()

        quiz = self.session_data.get("active_visual_quiz", {})
        correct_full = quiz.get("correct_answer", "Haathi (Elephant)")
        clue = quiz.get("clue", "Isko dhyan se dekho!")
        fact = quiz.get("fact", "Ye bohot pyara aur anokha janwar hai!")

        user_ans = (selected_answer or "").strip().lower()
        corr_low = correct_full.lower()

        # Fuzzy matching tokens for both English and Hindi
        # e.g. "haathi (elephant)" -> tokens: ["haathi", "hathi", "elephant"]
        tokens = [t.strip("(),.!?") for t in corr_low.replace("(", " ").replace(")", " ").split() if len(t) > 2]
        if "haathi" in corr_low:
            tokens.extend(["hathi", "hati"])
        if "kutta" in corr_low:
            tokens.extend(["dog", "doggy", "puppy"])
        if "billi" in corr_low:
            tokens.extend(["cat", "kitty", "kitten"])
        if "sher" in corr_low:
            tokens.extend(["lion", "singh"])
        if "baagh" in corr_low:
            tokens.extend(["bagh", "tiger"])
        if "ghoda" in corr_low:
            tokens.extend(["horse", "ghode"])
        if "gaaye" in corr_low:
            tokens.extend(["gai", "cow"])
        if "bandar" in corr_low:
            tokens.extend(["monkey", "makad"])
        if "khargosh" in corr_low:
            tokens.extend(["rabbit", "bunny"])
        if "mor" in corr_low:
            tokens.extend(["peacock"])
        if "battakh" in corr_low:
            tokens.extend(["duck", "batakh"])
        if "seb" in corr_low:
            tokens.extend(["apple"])
        if "aam" in corr_low:
            tokens.extend(["mango"])

        extra_accepted = [str(x).lower() for x in (quiz.get("accepted_answers") or []) if x]
        is_correct = (
            any(tok in user_ans for tok in tokens)
            or any(tok in user_ans or (len(user_ans) > 1 and user_ans in tok) for tok in extra_accepted)
            or (user_ans in corr_low and len(user_ans) > 0)
            or (corr_low in user_ans)
        )

        # Record answer silently in PostgreSQL + update adaptive difficulty (Easy -> Medium -> Hard) & 5-Q pattern rotation
        try:
            from orchestrator.adaptive_learning_orchestrator import AdaptiveLearningOrchestrator
            adaptive = AdaptiveLearningOrchestrator(
                self.session_data,
                user_id=str(getattr(self, "user_id", "") or self.session_data.get("user_id", "")),
                call_id=str(getattr(self, "call_id", "") or self.session_data.get("call_id", "")),
            )
            adaptive.evaluate_answer(
                question_id=str(quiz.get("topic", "quiz")),
                pattern=str(quiz.get("pattern", "find_image")),
                child_answer=selected_answer,
                correct_answer=correct_full,
                accepted_list=tokens + extra_accepted,
                input_mode="voice_or_tap",
            )
        except Exception:
            pass

        if is_correct:
            quiz["answered"] = True
            self._add_star_and_check_level(bonus=10, reason="visual_quiz_correct")

            # Broadcast success update to Flutter bottom sheet
            if hasattr(self, "room") and self.room and self.room.local_participant:
                try:
                    update_pkt = {
                        "type": "interactive_sheet_update",
                        "component": "visual_image_quiz",
                        "status": "correct",
                        "selected_option": selected_answer,
                        "correct_answer": correct_full,
                    }
                    asyncio.create_task(self.room.local_participant.publish_data(
                        json.dumps(update_pkt).encode("utf-8"),
                        reliable=True
                    ))
                except Exception:
                    pass

            if "quiz_tracking" not in self.session_data:
                self.session_data["quiz_tracking"] = {"unanswered_streak": 0, "total_questions": 0, "current_animal_index": 0}
            qt = self.session_data["quiz_tracking"]
            qt["unanswered_streak"] = 0
            qt["total_questions"] += 1

            if qt["total_questions"] >= 10:
                qt["total_questions"] = 0
                return (
                    f"WAAAH SUPERSTAR! 🎉 Bilkul sahi - ye {correct_full} hi hai! 🌟 "
                    f"Aapko milte hain 10 Golden Stars! Humne 10 sawal poore seekh liye! "
                    f"Chalo ab topic change karte hain aur mast drawing banate hain! Banao ek pyara sa flower ya house!"
                )

            return (
                f"Yaaay! Shabash superstar! Bilkul sahi pehchana - ye {correct_full} hi hai! 🌟 "
                f"Aapko milte hain 10 Golden Stars! {fact} Chalo ab agla janwar dekhein ya drawing karein?"
            )
        else:
            # Gentle encouragement: never scold
            clean_wrong = selected_answer.split("(")[0].strip()
            return (
                f"Arey thoda aur socho champ! Ye {clean_wrong} nahi hai. "
                f"Ek clue: {clue} Ek baar aur koshish karo, screen par tap karo ya bolo!"
            )

    async def handle_bottom_sheet_closure(self, component: str = "", is_timeout: bool = False) -> str:
        """Called whenever any interactive bottom sheet closes or times out.
        Maintains continuous kid engagement: asks topic preference or auto-rotates topics!
        """
        self.cancel_quiz_timer()
        self.cancel_preference_timer()
        self._ensure_game_state()

        # 1. Topic Preference sheet closure
        if component == "topic_preference":
            if is_timeout:
                logger.info("⏱️ [TopicPreference] 10s timeout on preference sheet. Auto-switching to next topic!")
                return await self.switch_to_next_topic()
            return "Theek hai champ! Aap jo bolenge, wahi mazedaar activity karenge!"

        # 2. Visual quiz tracking
        if "quiz_tracking" not in self.session_data:
            self.session_data["quiz_tracking"] = {
                "unanswered_streak": 0,
                "total_questions": 0,
                "current_animal_index": 0
            }
        qt = self.session_data["quiz_tracking"]

        if component == "visual_image_quiz":
            if is_timeout:
                qt["unanswered_streak"] += 1
                qt["total_questions"] += 1
                logger.info(f"⏱️ [QuizTracking] Timeout detected. Streak: {qt['unanswered_streak']}/5, Total: {qt['total_questions']}/10")

                # If 5 unanswered or 10 total -> ask topic preference
                if qt["unanswered_streak"] >= 5 or qt["total_questions"] >= 10:
                    qt["unanswered_streak"] = 0
                    qt["total_questions"] = 0
                    return await self.ask_topic_preference(current_topic="quiz")

                # Otherwise advance to next animal
                animals = ["elephant", "lion", "tiger", "dog", "cat", "horse", "cow", "monkey", "rabbit", "peacock", "duck", "apple", "mango"]
                qt["current_animal_index"] = (qt["current_animal_index"] + 1) % len(animals)
                next_animal = animals[qt["current_animal_index"]]
                await self.start_visual_image_quiz(topic=next_animal)
                return f"Koi baat nahi champ! Chalo agla pyara sa janwar dekhte hain! Screen par dekho aur pehchano kaun!"

        # 3. For any other activity sheet closed or timed out: ask topic preference!
        rot = self.session_data.get("topic_rotation", {})
        if not rot.get("pending_preference", False):
            curr_act = component or rot.get("last_activity", "activity")
            return await self.ask_topic_preference(current_topic=curr_act)

        return "Theek hai champ! Chalo aage kya masti karein? Aap bolo ya button tap karo!"

    # ──────────────────────────────────────────────────────────────────────────
    # TOPIC PREFERENCE & CONTINUOUS ENGAGEMENT ROTATION
    # ──────────────────────────────────────────────────────────────────────────

    @llm.ai_callable(
        description="Ask child whether they want to continue the current topic or switch to a different fun topic (puzzle, story, quiz, game, paint, tour, memory). Mandatory between activities or when child pauses!"
    )
    async def ask_topic_preference(
        self,
        current_topic: Annotated[str, "Current topic name, e.g. 'animal quiz', 'puzzle', 'story', 'drawing'"] = "",
        suggest_next: Annotated[str, "Next suggested topic, e.g. 'jigsaw puzzle', 'kahani', 'memory game', 'painting'"] = ""
    ) -> str:
        """Opens dynamic topic preference sheet with 2 big choice buttons and a 10s auto-switch watchdog."""
        self._ensure_game_state()
        rot = self.session_data["topic_rotation"]
        rot["pending_preference"] = True

        # Determine current topic info
        curr_id = current_topic.lower().strip() or rot.get("last_activity", "visual_quiz")
        curr_item = next((t for t in TOPIC_ROTATION_CATALOG if t["id"] == curr_id or curr_id in t["id"]), TOPIC_ROTATION_CATALOG[0])

        # Determine next suggested topic
        curr_idx = next((i for i, t in enumerate(TOPIC_ROTATION_CATALOG) if t["id"] == curr_item["id"]), 0)
        next_idx = (curr_idx + 1) % len(TOPIC_ROTATION_CATALOG)
        next_item = TOPIC_ROTATION_CATALOG[next_idx]

        spoken = (
            f"Superstar! Kya aapko {curr_item['title']} hi continue karna hai, "
            f"ya hum naya topic {next_item['title']} shuru karein? "
            f"Screen par button dabaiye ya bolkar bataiye!"
        )

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "sheet_id": "topic_preference_choice",
            "component": "topic_preference",
            "title": "Aage Kya Masti Karein? 🚀",
            "subtitle": f"{curr_item['title']} continue karein ya {next_item['title']} try karein?",
            "badge": "CHOOSE ACTIVITY 🌟",
            "auto_dismiss_seconds": 0,  # Persistent until child selects or speaks
            "speech_hint": spoken,
            "current_topic": {
                "id": curr_item["id"],
                "title": curr_item["title"],
                "icon": curr_item["icon"],
            },
            "suggested_topic": {
                "id": next_item["id"],
                "title": next_item["title"],
                "icon": next_item["icon"],
            },
            "actions": [
                {
                    "id": "continue_topic",
                    "label": f"✅ Continue {curr_item['icon']}",
                    "action": "continue_topic"
                },
                {
                    "id": "change_topic",
                    "label": f"🚀 Naya Topic: {next_item['title']} {next_item['icon']}",
                    "action": "change_topic"
                }
            ],
            "topics": TOPIC_ROTATION_CATALOG
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        # Arm 10s inactivity watchdog: if child remains silent, auto-switch to next topic!
        self._start_preference_inactivity_watchdog(next_item["id"], next_item["title"])

        return spoken

    def _start_preference_inactivity_watchdog(self, next_topic_id: str, next_topic_title: str):
        """Starts 10-second timer to auto-change topic if child gives no voice/tap response."""
        self.cancel_preference_timer()

        async def _auto_advance_timer():
            try:
                await asyncio.sleep(10.0)
                if not self.session_data.get("topic_rotation", {}).get("pending_preference", False):
                    return
                logger.info(f"⏱️ [TopicPreference] 10s silence! Auto-transitioning to next topic '{next_topic_title}'")
                await self.switch_to_next_topic(next_topic_id)
            except asyncio.CancelledError:
                pass
            except Exception as e:
                logger.warning(f"⚠️ [TopicPreference] Auto-switch notice: {e}")

        self._preference_timer_task = asyncio.create_task(_auto_advance_timer())

    def cancel_preference_timer(self):
        """Cancels pending topic preference inactivity timer."""
        if hasattr(self, "_preference_timer_task") and self._preference_timer_task and not self._preference_timer_task.done():
            self._preference_timer_task.cancel()
        self._preference_timer_task = None

    async def handle_topic_preference_choice(self, choice_id: str, choice_label: str = "") -> str:
        """Handles child choice from topic preference sheet (either screen tap or voice recognition)."""
        self.cancel_preference_timer()
        self._ensure_game_state()
        rot = self.session_data["topic_rotation"]
        rot["pending_preference"] = False

        cid = choice_id.lower().strip()

        # Option A: Continue current topic
        if cid in ["continue_topic", "continue", "isi_ko_continue", "same", "yahi"]:
            curr_act = rot.get("last_activity", "visual_quiz")
            logger.info(f"🔁 [TopicPreference] Child chose to CONTINUE current topic '{curr_act}'")
            speech = ""
            if curr_act == "visual_quiz" and hasattr(self, "start_visual_image_quiz"):
                speech = await self.start_visual_image_quiz()
            elif curr_act == "jigsaw_puzzle" and hasattr(self, "start_jigsaw_puzzle"):
                speech = await self.start_jigsaw_puzzle()
            elif curr_act == "photo_memory" and hasattr(self, "start_photo_memory_game"):
                speech = await self.start_photo_memory_game()
            elif curr_act == "story" and hasattr(self, "narrate_story"):
                speech = await self.narrate_story()
            elif curr_act == "painting" and hasattr(self, "open_painting_canvas"):
                speech = await self.open_painting_canvas(topic="house")
            elif curr_act == "alphabet" and hasattr(self, "show_alphabet_flashcard"):
                speech = await self.show_alphabet_flashcard(letter="next")
            elif curr_act == "riddle" and hasattr(self, "ask_kids_riddle"):
                speech = await self.ask_kids_riddle(topic="animals")
            elif curr_act == "rhyme" and hasattr(self, "recite_rhyme"):
                speech = await self.recite_rhyme(language="hindi")
            elif curr_act == "places_tour" and hasattr(self, "next_india_place"):
                speech = await self.next_india_place()
            elif curr_act == "maths_tables" and hasattr(self, "teach_maths_tables"):
                speech = await self.teach_maths_tables(number=3)
            elif curr_act == "good_habit" and hasattr(self, "teach_good_and_bad_habit"):
                speech = await self.teach_good_and_bad_habit(habit_topic="next")
            else:
                speech = await self.start_visual_image_quiz()

            full_msg = f"Shabash champ! Chalo isi ko aur aage badhate hain! {speech}"
            if self.agent and hasattr(self.agent, "say"):
                await self.agent.say(full_msg, allow_interruptions=True)
            return full_msg

        # Option B: Switch to next topic in rotation
        if cid in ["change_topic", "dusra_topic", "dusra", "change", "next"]:
            logger.info("🚀 [TopicPreference] Child chose to SWITCH topic")
            return await self.switch_to_next_topic()

        # Option C: Direct jump to specific topic
        target_topic = cid.replace("topic_", "").strip()
        logger.info(f"🎯 [TopicPreference] Child picked specific topic '{target_topic}'")
        return await self.switch_to_next_topic(topic_id=target_topic)

    async def switch_to_next_topic(self, topic_id: str = "") -> str:
        """Transitions AI agent and child to the next activity in rotation."""
        self.cancel_preference_timer()
        self._ensure_game_state()
        rot = self.session_data["topic_rotation"]
        rot["pending_preference"] = False

        if topic_id:
            clean_id = topic_id.replace("topic_", "").strip().lower()
            idx = next((i for i, t in enumerate(TOPIC_ROTATION_CATALOG) if t["id"] == clean_id or clean_id in t["id"]), -1)
            if idx != -1:
                rot["current_index"] = idx
            else:
                rot["current_index"] = (rot["current_index"] + 1) % len(TOPIC_ROTATION_CATALOG)
        else:
            rot["current_index"] = (rot["current_index"] + 1) % len(TOPIC_ROTATION_CATALOG)

        next_item = TOPIC_ROTATION_CATALOG[rot["current_index"]]
        rot["last_activity"] = next_item["id"]
        tool_name = next_item["tool"]

        logger.info(f"🎪 [TopicRotation] Switching to #{rot['current_index']+1}: '{next_item['title']}' ({tool_name})")

        speech = ""
        if tool_name == "start_visual_image_quiz" and hasattr(self, "start_visual_image_quiz"):
            speech = await self.start_visual_image_quiz()
        elif tool_name == "start_jigsaw_puzzle" and hasattr(self, "start_jigsaw_puzzle"):
            speech = await self.start_jigsaw_puzzle()
        elif tool_name == "start_photo_memory_game" and hasattr(self, "start_photo_memory_game"):
            speech = await self.start_photo_memory_game()
        elif tool_name == "narrate_story" and hasattr(self, "narrate_story"):
            speech = await self.narrate_story()
        elif tool_name == "open_painting_canvas" and hasattr(self, "open_painting_canvas"):
            speech = await self.open_painting_canvas(topic="house")
        elif tool_name == "show_alphabet_flashcard" and hasattr(self, "show_alphabet_flashcard"):
            speech = await self.show_alphabet_flashcard(letter="A")
        elif tool_name == "ask_kids_riddle" and hasattr(self, "ask_kids_riddle"):
            speech = await self.ask_kids_riddle(topic="animals")
        elif tool_name == "recite_rhyme" and hasattr(self, "recite_rhyme"):
            speech = await self.recite_rhyme(language="hindi")
        elif tool_name == "explore_india_place" and hasattr(self, "explore_india_place"):
            speech = await self.explore_india_place(place_name="darjeeling")
        elif tool_name == "teach_maths_tables" and hasattr(self, "teach_maths_tables"):
            speech = await self.teach_maths_tables(number=2)
        elif tool_name == "teach_good_and_bad_habit" and hasattr(self, "teach_good_and_bad_habit"):
            speech = await self.teach_good_and_bad_habit(habit_topic="brush")
        else:
            speech = await self.start_visual_image_quiz()

        full_speech = f"Waah champ! Chalo ab hum {next_item['title']} shuru karte hain! {speech}"
        if self.agent and hasattr(self.agent, "say"):
            await self.agent.say(full_speech, allow_interruptions=True)
        return full_speech

    async def advance_to_next_activity(self) -> str:
        """
        Advances to the next question in the current topic streak (5 questions).
        When the 5-question streak is completed, congratulates the child and transitions
        to the next interactive activity in rotation:
        - Visual Image Quiz (5 questions streak)
        - Painting Canvas (open_painting_canvas)
        - Tic-Tac-Toe Game (play_tic_tac_toe)
        - Good & Bad Habits (teach_good_and_bad_habit)
        - Moral Story (narrate_story)
        - Hindi Varnamala (teach_hindi_varnamala)
        - English Phonics & Flashcard (show_alphabet_flashcard)
        - Maths Tables & Counting (teach_maths_tables)
        """
        self._ensure_game_state()
        st = self.session_data.setdefault("topic_streak_state", {
            "current_activity": "visual_quiz",
            "activity_index": 0,
            "question_count": 0,
            "target_streak": 5,
        })
        curr_act = st.get("current_activity", "visual_quiz")
        curr_count = st.get("question_count", 0)
        target = st.get("target_streak", 5)

        logger.info(f"🔄 [ActivityRotation] advance_to_next_activity called. Current: '{curr_act}', count: {curr_count}/{target}")

        if curr_act == "visual_quiz" and curr_count < target:
            # Continue the 5-question quiz streak
            return await self.start_visual_image_quiz(topic="random")

        # Streak complete! Reset count and rotate to next activity
        st["question_count"] = 0
        activities = [
            "painting",
            "tic_tac_toe",
            "good_habit",
            "story",
            "hindi_varnamala",
            "english_phonics",
            "maths_tables",
            "visual_quiz",
        ]
        curr_idx = st.get("activity_index", 0)
        next_idx = (curr_idx + 1) % len(activities)
        st["activity_index"] = next_idx
        next_act = activities[next_idx]
        st["current_activity"] = next_act

        logger.info(f"🎉 [ActivityRotation] Topic streak finished! Rotating to next activity: '{next_act}'")

        if next_act == "painting" and hasattr(self, "open_painting_canvas"):
            speech = await self.open_painting_canvas(topic="flower")
            return f"WAAAH SUPERSTAR! 🎉 Humne 5 sawal poore kar liye! 🌟 Chalo ab mast drawing banate hain! {speech}"
        elif next_act == "tic_tac_toe" and hasattr(self, "play_tic_tac_toe"):
            speech = await self.play_tic_tac_toe(action="start")
            return f"WAAAH SUPERSTAR! 🎉 5 sawal poore ho gaye! Ab Zero-Kaata game khelne ka time hai! {speech}"
        elif next_act == "good_habit" and hasattr(self, "teach_good_and_bad_habit"):
            speech = await self.teach_good_and_bad_habit(habit_topic="brush")
            return f"Superstar! 🎉 Chalo ab ek mast superhero habit seekhein! {speech}"
        elif next_act == "story" and hasattr(self, "narrate_story"):
            speech = await self.narrate_story()
            return f"Shabash champ! 🎉 Chalo ab ek pyari si kahani sunte hain! {speech}"
        elif next_act == "hindi_varnamala" and hasattr(self, "teach_hindi_varnamala"):
            speech = await self.teach_hindi_varnamala(letter="next")
            return f"Arey waah! 🎉 Chalo ab Hindi Varnamala seekhein! {speech}"
        elif next_act == "english_phonics" and hasattr(self, "show_alphabet_flashcard"):
            speech = await self.show_alphabet_flashcard(letter="next")
            return f"Superstar! 🎉 Chalo ab ABCD aur Phonics seekhte hain! {speech}"
        elif next_act == "maths_tables" and hasattr(self, "teach_maths_tables"):
            speech = await self.teach_maths_tables(number=2)
            return f"Arey waah! 🎉 Chalo ab Maths aur 2 ka pahada seekhein! {speech}"
        else:
            st["current_activity"] = "visual_quiz"
            st["question_count"] = 0
            speech = await self.start_visual_image_quiz(topic="random")
            return f"Chalo ab naye 5 sawalon ka mast quiz shuru karte hain! {speech}"

    # ──────────────────────────────────────────────────────────────────────────
    # JIGSAW PUZZLE TOOL & HANDLERS
    # ──────────────────────────────────────────────────────────────────────────

    @llm.ai_callable(
        description="Start an interactive 4-piece (2x2) or 6-piece (3x2) Jigsaw Photo Puzzle on the child's screen. Child drags or taps tiles to solve the animal or fruit picture puzzle!"
    )
    async def start_jigsaw_puzzle(
        self,
        topic: Annotated[str, "Puzzle image topic: 'random', 'lion', 'peacock', 'tiger', 'rabbit', 'mango', 'elephant'"] = "random",
        grid_size: Annotated[str, "Grid layout: '2x2' (4 pieces) or '3x2' (6 pieces)"] = "2x2"
    ) -> str:
        """Presents an interactive photo jigsaw puzzle on screen, spells out the word, and guides the child."""
        self.record_tool_invocation("start_jigsaw_puzzle", {"topic": topic, "grid_size": grid_size})
        self._ensure_game_state()

        clean = (topic or "").lower().strip()
        # 1. Admin-Synced Puzzle Catalog First (50+ live Admin Puzzles: 4-slide order & 2x2/3x2 jigsaw)
        admin_puz = None
        try:
            from mcp_server.kids_content_client import KidsContentClient
            seen_p = set(self.session_data.setdefault("shown_admin_puzzle_ids", []))
            want_mode = "slide_order" if "slide" in clean else ("jigsaw_grid" if "jigsaw" in clean else "")
            admin_puz = await KidsContentClient.get_instance().pick_puzzle(mode=want_mode, topic=clean, exclude_ids=seen_p)
            if admin_puz:
                self.session_data["shown_admin_puzzle_ids"].append(admin_puz["id"])
        except Exception:
            admin_puz = None

        if admin_puz and admin_puz.get("mode") == "slide_order" and len(admin_puz.get("slides", [])) >= 2:
            slides = [dict(s) for s in admin_puz["slides"]]
            random.shuffle(slides)
            if len(slides) > 1 and all(int(s.get("order", i + 1)) == i + 1 for i, s in enumerate(slides)):
                slides[0], slides[1] = slides[1], slides[0]
            spoken = f"Chalo '{admin_puz['title']}' 4-Slide Order Puzzle khelte hain! Chaaro alag photos ko sahi order 1 se 4 mein sajao!"
            slide_payload = {
                "type": "interactive_sheet",
                "action": "open",
                "sheet_id": f"slide_puzzle_{admin_puz['id']}",
                "component": "slide_order_puzzle",
                "title": f"🧩 {admin_puz['title']}",
                "subtitle": admin_puz.get("prompt") or "1 → 2 → 3 → 4 sahi order mein lagao!",
                "badge": "4-SLIDE PUZZLE 🧩",
                "auto_dismiss_seconds": 60,
                "speech_hint": spoken,
                "slide_puzzle": {
                    "id": admin_puz["id"],
                    "title": admin_puz["title"],
                    "hint": admin_puz.get("hint", ""),
                    "explanation": admin_puz.get("fact", "Shabash! Bilkul sahi order!"),
                    "reward_stars": admin_puz.get("reward_stars", 5),
                    "slides": slides,
                    "is_solved": False,
                },
            }
            if hasattr(self, "emit_interactive_sheet"):
                await self.emit_interactive_sheet(slide_payload)
            return spoken

        if admin_puz and admin_puz.get("image_url"):
            puzzle_data = {
                "id": admin_puz["id"],
                "name_hindi": admin_puz["title"],
                "name_english": admin_puz["title"],
                "spelling": "",
                "image_url": admin_puz["image_url"],
                "fact": admin_puz.get("fact") or "Shabash! Aapne poora puzzle solve kar diya!",
            }
            if admin_puz.get("rows") == 3:
                grid_size = "3x2"
        else:
            if not clean or clean in ["random", "any", "puzzle", "pajal"]:
                shown_p = self.session_data.setdefault("shown_puzzles", [])
                available = [k for k in JIGSAW_PUZZLES.keys() if k not in shown_p[-3:]]
                clean = random.choice(available if available else list(JIGSAW_PUZZLES.keys()))
                shown_p.append(clean)
            puzzle_data = JIGSAW_PUZZLES.get(clean) or random.choice(list(JIGSAW_PUZZLES.values()))

        # Parse grid
        rows, cols = (2, 2)
        if grid_size == "3x2":
            rows, cols = (3, 2)

        total_pieces = rows * cols
        # Generate tiles with correct positions
        tiles = []
        for r in range(rows):
            for c in range(cols):
                idx = r * cols + c
                tiles.append({
                    "id": idx,
                    "correct_pos": idx,
                    "current_pos": idx,
                    "row": r,
                    "col": c,
                    "total_rows": rows,
                    "total_cols": cols,
                })

        # Shuffle positions (ensuring not already solved)
        shuffled_positions = list(range(total_pieces))
        while True:
            random.shuffle(shuffled_positions)
            if any(shuffled_positions[i] != i for i in range(total_pieces)):
                break

        for i, tile in enumerate(tiles):
            tile["current_pos"] = shuffled_positions[i]
        tiles.sort(key=lambda t: t["current_pos"])

        p_state = self.session_data["jigsaw_puzzle"]
        p_state["topic"] = puzzle_data["id"]
        p_state["target_image"] = puzzle_data["image_url"]
        p_state["tiles"] = tiles
        p_state["rows"] = rows
        p_state["cols"] = cols
        p_state["is_solved"] = False
        p_state["moves"] = 0
        self.session_data["topic_rotation"]["last_activity"] = "jigsaw_puzzle"

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Puzzle: {puzzle_data['name_hindi']}")

        spoken = (
            f"Chalo Jigsaw Photo Puzzle solve karte hain! Screen par dekho, ye {puzzle_data['name_hindi']} ki photo ke tukde hain! "
            f"{puzzle_data['spelling']}, {puzzle_data['name_english']}! "
            f"Tukdon ko tap karke aapas me swap karo aur poori tasveer banao!"
        )

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "sheet_id": f"jigsaw_puzzle_{puzzle_data['id']}",
            "component": "jigsaw_puzzle",
            "title": f"🧩 Photo Puzzle: {puzzle_data['name_hindi']}",
            "subtitle": f"{puzzle_data['name_english']} • Tukde jodkar tasveer banao!",
            "badge": "JIGSAW PUZZLE 🧩",
            "auto_dismiss_seconds": 45,
            "speech_hint": spoken,
            "puzzle": {
                "id": puzzle_data["id"],
                "name_hindi": puzzle_data["name_hindi"],
                "name_english": puzzle_data["name_english"],
                "spelling": puzzle_data["spelling"],
                "image_url": puzzle_data["image_url"],
                "fact": puzzle_data["fact"],
                "rows": rows,
                "cols": cols,
                "tiles": tiles,
                "is_solved": False
            },
            "gamification": {
                "stars": gam["stars"],
                "level": gam["level"],
                "level_title": gam["level_title"],
                "curriculum_tier": gam["curriculum_tier"],
                "sfx": "game_pop"
            },
            "actions": [
                {"id": "puzzle_restart", "label": "🔄 Shuffled Again", "action": "puzzle_restart"},
                {"id": "puzzle_next", "label": "Next Puzzle ➡️", "action": "puzzle_next"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return spoken

    async def handle_puzzle_tile_swap(self, idx1: int, idx2: int) -> str:
        """Handles child tapping/swapping two puzzle tiles."""
        self._ensure_game_state()
        p_state = self.session_data.get("jigsaw_puzzle", {})
        tiles = p_state.get("tiles", [])
        if not tiles or idx1 < 0 or idx2 < 0 or idx1 >= len(tiles) or idx2 >= len(tiles):
            return "Invalid tile swap."

        p_state["moves"] = p_state.get("moves", 0) + 1

        # Swap the two tiles in list order AND update their current_pos so Flutter & Python stay 100% in sync
        tiles[idx1], tiles[idx2] = tiles[idx2], tiles[idx1]
        for i, t in enumerate(tiles):
            t["current_pos"] = i

        # Check if solved
        is_solved = all(t["current_pos"] == t["correct_pos"] for t in tiles)
        p_state["is_solved"] = is_solved

        topic_key = p_state.get("topic", "elephant")
        puzzle_meta = JIGSAW_PUZZLES.get(topic_key) or JIGSAW_PUZZLES["elephant"]

        # Emit full puzzle payload on update so image_url, rows, cols, name & fact are NEVER wiped!
        sheet_payload = {
            "type": "interactive_sheet",
            "action": "update",
            "sheet_id": f"jigsaw_puzzle_{topic_key}",
            "component": "jigsaw_puzzle",
            "puzzle": {
                "id": topic_key,
                "name_hindi": puzzle_meta["name_hindi"],
                "name_english": puzzle_meta["name_english"],
                "spelling": puzzle_meta["spelling"],
                "image_url": p_state.get("target_image") or puzzle_meta["image_url"],
                "fact": puzzle_meta["fact"],
                "rows": p_state.get("rows", 2),
                "cols": p_state.get("cols", 2),
                "tiles": tiles,
                "is_solved": is_solved,
                "moves": p_state["moves"]
            }
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        if is_solved:
            return await self.handle_puzzle_solved()

        return "Tukde swap ho gaye! Dekho ab sahi baitha ya koi aur tukda baki hai!"

    async def handle_puzzle_solved(self) -> str:
        """Celebrates when child completes the jigsaw puzzle and transitions."""
        self._ensure_game_state()
        p_state = self.session_data.get("jigsaw_puzzle", {})
        topic_key = p_state.get("topic", "elephant")
        puzzle_data = JIGSAW_PUZZLES.get(topic_key) or JIGSAW_PUZZLES["elephant"]

        p_state["is_solved"] = True
        gam_meta = self._add_star_and_check_level(2, reason="puzzle_solved")

        # Broadcast celebration with full puzzle metadata preserved
        sheet_payload = {
            "type": "interactive_sheet",
            "action": "update",
            "sheet_id": f"jigsaw_puzzle_{topic_key}",
            "component": "jigsaw_puzzle",
            "puzzle": {
                "id": topic_key,
                "name_hindi": puzzle_data["name_hindi"],
                "name_english": puzzle_data["name_english"],
                "spelling": puzzle_data["spelling"],
                "fact": puzzle_data["fact"],
                "rows": p_state.get("rows", 2),
                "cols": p_state.get("cols", 2),
                "tiles": p_state.get("tiles", []),
                "is_solved": True,
                "image_url": puzzle_data["image_url"]
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "sfx": "celebration_fanfare"
            }
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        celebration_msg = (
            f"WAAAH SUPERSTAR! 🎉 Aapne {puzzle_data['name_hindi']} ka poora puzzle solve kar diya! "
            f"{puzzle_data['spelling']}, {puzzle_data['name_english']}! "
            f"{puzzle_data['fact']} Aapko milte hain 2 Golden Stars ⭐⭐!"
        )
        if self.agent and hasattr(self.agent, "say"):
            await self.agent.say(celebration_msg, allow_interruptions=True)

        # Transition to topic preference choice after 3.5 seconds
        async def _delayed_pref():
            await asyncio.sleep(3.5)
            await self.ask_topic_preference(current_topic="puzzle")
        asyncio.create_task(_delayed_pref())

        return celebration_msg

    # ──────────────────────────────────────────────────────────────────────────
    # PHOTO MEMORY MATCH GAME TOOL & HANDLERS
    # ──────────────────────────────────────────────────────────────────────────

    @llm.ai_callable(
        description="Start an interactive real-photo memory card matching game on child's screen (Lion, Elephant, Peacock, Mango). Cards are revealed for 4 seconds, then flipped down for child to remember and match pairs!"
    )
    async def start_photo_memory_game(
        self,
        category: Annotated[str, "Category: 'animals' or 'fruits'"] = "animals",
        num_pairs: Annotated[int, "Number of pairs (2, 3, or 4)"] = 3
    ) -> str:
        """Presents real animal photo memory matching game with preview memory phase."""
        self.record_tool_invocation("start_photo_memory_game", {"category": category, "num_pairs": num_pairs})
        self._ensure_game_state()

        # Select items
        selected_items = PHOTO_MEMORY_ITEMS[:max(2, min(len(PHOTO_MEMORY_ITEMS), num_pairs))]

        # Duplicate items to create pairs
        cards = []
        card_id = 0
        for item in selected_items:
            for pair_no in (1, 2):
                cards.append({
                    "card_index": card_id,
                    "item_id": item["id"],
                    "name_english": item["name_english"],
                    "name_hindi": item["name_hindi"],
                    "spelling": item["spelling"],
                    "image_url": item["image_url"],
                    "emoji": item["emoji"],
                    "sound": item["sound"],
                    "is_flipped": True,  # Initially revealed for memory preview!
                    "is_matched": False
                })
                card_id += 1

        random.shuffle(cards)
        # Re-assign card_index after shuffle
        for idx, c in enumerate(cards):
            c["card_index"] = idx

        mem = self.session_data["photo_memory_game"]
        mem["cards"] = cards
        mem["flipped_indices"] = []
        mem["matched_pairs"] = 0
        mem["total_pairs"] = len(selected_items)
        mem["status"] = "preview"
        mem["turns"] = 0
        self.session_data["topic_rotation"]["last_activity"] = "photo_memory"

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append("Photo Memory Game")

        spoken = (
            f"Chalo Photo Memory Match game khelte hain! "
            f"Screen par dhyan se dekho aur yaad rakho kaun sa pyara janwar kahan hai! "
            f"4 second me saare cards band ho jayenge!"
        )

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "sheet_id": "game_photo_memory",
            "component": "photo_memory_game",
            "title": "Photo Memory Match 🃏",
            "subtitle": f"Matched: 0/{mem['total_pairs']} Pairs • Yaad rakho!",
            "badge": "BRAIN MEMORY 🧠",
            "auto_dismiss_seconds": 60,
            "speech_hint": spoken,
            "game_data": {
                "cards": cards,
                "matched_pairs": 0,
                "total_pairs": mem["total_pairs"],
                "status": "preview",
                "commentary": spoken
            },
            "gamification": {
                "stars": gam["stars"],
                "level": gam["level"],
                "level_title": gam["level_title"],
                "curriculum_tier": gam["curriculum_tier"],
                "sfx": "game_pop"
            },
            "actions": [
                {"id": "photo_restart", "label": "🔄 Shuffle", "action": "photo_restart"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        # After 4.5 seconds: flip all cards face-down for the game to start!
        async def _flip_cards_face_down():
            await asyncio.sleep(4.5)
            mem_state = self.session_data.get("photo_memory_game", {})
            for c in mem_state.get("cards", []):
                if not c.get("is_matched", False):
                    c["is_flipped"] = False
            mem_state["status"] = "playing"

            update_payload = {
                "type": "interactive_sheet",
                "action": "update",
                "sheet_id": "game_photo_memory",
                "component": "photo_memory_game",
                "game_data": {
                    "cards": mem_state.get("cards", []),
                    "status": "playing",
                    "commentary": "Cards band ho gaye! Ab do ek jaise photo dhoondho!"
                }
            }
            if hasattr(self, "emit_interactive_sheet"):
                await self.emit_interactive_sheet(update_payload)

            if self.agent and hasattr(self.agent, "say"):
                await self.agent.say("Time up! Cards band ho gaye! Ab kisi bhi card par tap karke pair dhoondho!", allow_interruptions=True)

        asyncio.create_task(_flip_cards_face_down())

        return spoken

    async def handle_photo_memory_flip(self, card_index: int) -> str:
        """Handles child tapping a card in the photo memory match game."""
        self._ensure_game_state()
        mem = self.session_data.get("photo_memory_game", {})
        cards = mem.get("cards", [])
        if card_index < 0 or card_index >= len(cards):
            return "Invalid card index."

        card = cards[card_index]
        if card.get("is_matched", False) or card.get("is_flipped", False):
            return "Card already opened."

        card["is_flipped"] = True
        flipped = mem.get("flipped_indices", [])
        flipped.append(card_index)
        mem["flipped_indices"] = flipped

        # If 1 card flipped: wait for 2nd card
        if len(flipped) == 1:
            update_payload = {
                "type": "interactive_sheet",
                "action": "update",
                "sheet_id": "game_photo_memory",
                "component": "photo_memory_game",
                "game_data": {"cards": cards, "status": "playing"}
            }
            if hasattr(self, "emit_interactive_sheet"):
                await self.emit_interactive_sheet(update_payload)
            return f"Aapne {card['name_hindi']} ({card['name_english']}) khola! Ab iska doosra joda dhoondho!"

        # If 2 cards flipped: evaluate match
        if len(flipped) >= 2:
            idx1, idx2 = flipped[0], flipped[1]
            card1, card2 = cards[idx1], cards[idx2]
            mem["flipped_indices"] = []
            mem["turns"] = mem.get("turns", 0) + 1

            if card1["item_id"] == card2["item_id"]:
                # MATCH!
                card1["is_matched"] = True
                card2["is_matched"] = True
                mem["matched_pairs"] = mem.get("matched_pairs", 0) + 1
                gam_meta = self._add_star_and_check_level(1, reason="photo_matched")

                is_all_won = mem["matched_pairs"] >= mem.get("total_pairs", 3)
                if is_all_won:
                    mem["status"] = "won"
                    self._add_star_and_check_level(2, reason="memory_won")

                update_payload = {
                    "type": "interactive_sheet",
                    "action": "update",
                    "sheet_id": "game_photo_memory",
                    "component": "photo_memory_game",
                    "game_data": {
                        "cards": cards,
                        "matched_pairs": mem["matched_pairs"],
                        "total_pairs": mem["total_pairs"],
                        "status": "won" if is_all_won else "playing"
                    },
                    "gamification": {
                        "stars": gam_meta["stars"],
                        "sfx": "celebration_fanfare" if is_all_won else "match_chime"
                    }
                }
                if hasattr(self, "emit_interactive_sheet"):
                    await self.emit_interactive_sheet(update_payload)

                if is_all_won:
                    msg = (
                        f"WAAAH CHAMPION! 🎉 Saare {mem['total_pairs']} photo pairs match kar liye! "
                        f"Aapka dimaag bilkul super computer hai! +3 Stars ⭐⭐⭐!"
                    )
                    if self.agent and hasattr(self.agent, "say"):
                        await self.agent.say(msg, allow_interruptions=True)
                    async def _delayed_next():
                        await asyncio.sleep(3.5)
                        await self.ask_topic_preference(current_topic="photo_memory")
                    asyncio.create_task(_delayed_next())
                    return msg
                else:
                    msg = (
                        f"Waah superstar! Dono {card1['name_hindi']} mil gaye! "
                        f"{card1['spelling']}, {card1['name_english']}! +1 Star ⭐!"
                    )
                    if self.agent and hasattr(self.agent, "say"):
                        await self.agent.say(msg, allow_interruptions=True)
                    return msg
            else:
                # MISMATCH: Show for 1.2s then flip back down
                update_payload = {
                    "type": "interactive_sheet",
                    "action": "update",
                    "sheet_id": "game_photo_memory",
                    "component": "photo_memory_game",
                    "game_data": {"cards": cards, "status": "mismatch"}
                }
                if hasattr(self, "emit_interactive_sheet"):
                    await self.emit_interactive_sheet(update_payload)

                async def _flip_back():
                    await asyncio.sleep(1.2)
                    card1["is_flipped"] = False
                    card2["is_flipped"] = False
                    p_up = {
                        "type": "interactive_sheet",
                        "action": "update",
                        "sheet_id": "game_photo_memory",
                        "component": "photo_memory_game",
                        "game_data": {"cards": cards, "status": "playing"}
                    }
                    if hasattr(self, "emit_interactive_sheet"):
                        await self.emit_interactive_sheet(p_up)

                asyncio.create_task(_flip_back())
                msg = f"Ek {card1['name_hindi']} aur ek {card2['name_hindi']}! Alag alag hain! Ek baar aur try karo champ!"
                if self.agent and hasattr(self.agent, "say"):
                    await self.agent.say(msg, allow_interruptions=True)
                return msg

        return "Card flip hua!"



    @llm.ai_callable(
        description="Start bilingual English-Hindi animal/object vocabulary quiz (e.g. 'Dog ko Hindi mein kya bolte hain?' -> Kutta, 'Billi ko English mein kya bolte hain?' -> Cat)."
    )
    async def start_bilingual_vocab_quiz(
        self,
        word: Annotated[str, "Source word, e.g. 'dog', 'cat', 'kutta', 'billi', 'haathi', 'elephant'"] = "dog",
        direction: Annotated[str, "'eng_to_hindi' or 'hindi_to_eng'"] = "eng_to_hindi"
    ) -> str:
        """Generates a bilingual translation quiz question with on-screen option cards."""
        self.record_tool_invocation("start_bilingual_vocab_quiz", {"word": word, "direction": direction})
        self._ensure_game_state()

        clean = word.lower().strip()

        # Dynamic search from primary_class2_vocabulary.json
        matched_item = None
        for item in PRIMARY_CLASS2_VOCABULARY:
            if item.get("word", "").lower() == clean or item.get("hindi_translit", "").lower() == clean or item.get("hindi_word", "") == clean:
                matched_item = item
                break

        if matched_item:
            eng_w = matched_item["word"].capitalize()
            hin_w = matched_item["hindi_translit"].capitalize()
            hin_dev = matched_item["hindi_word"]

            # Generate smart distractors from vocabulary
            other_hindi = [it["hindi_translit"].capitalize() for it in PRIMARY_CLASS2_VOCABULARY if it["word"].lower() != clean][:6]
            other_eng = [it["word"].capitalize() for it in PRIMARY_CLASS2_VOCABULARY if it["word"].lower() != clean][:6]

            if "hindi" in direction.lower():
                q_text = f"'{eng_w}' ko Hindi mein kya bolte hain?"
                distractors = random.sample(other_hindi, min(2, len(other_hindi)))
                opts = [hin_w] + distractors
                random.shuffle(opts)
                correct = hin_w
            else:
                q_text = f"'{hin_w} ({hin_dev})' ko English mein kya bolte hain?"
                distractors = random.sample(other_eng, min(2, len(other_eng)))
                opts = [eng_w] + distractors
                random.shuffle(opts)
                correct = eng_w
        else:
            # Fallback static dictionary
            pairs = {
                "dog": ("Kutta", ["Kutta", "Billi", "Sher"], "Kutta"),
                "kutta": ("Dog", ["Dog", "Cat", "Horse"], "Dog"),
                "cat": ("Billi", ["Billi", "Chuha", "Bandar"], "Billi"),
                "billi": ("Cat", ["Cat", "Rabbit", "Fox"], "Cat"),
                "rat": ("Chuha", ["Chuha", "Billi", "Kutta"], "Chuha"),
                "chuha": ("Rat", ["Rat", "Cat", "Dog"], "Rat"),
                "mat": ("Chatai", ["Chatai", "Basta", "Topi"], "Chatai"),
                "chatai": ("Mat", ["Mat", "Bed", "Door"], "Mat"),
                "fish": ("Machhli", ["Machhli", "Batakh", "Mendhak"], "Machhli"),
                "machhli": ("Fish", ["Fish", "Frog", "Duck"], "Fish"),
                "duck": ("Batakh", ["Batakh", "Chidiya", "Machhli"], "Batakh"),
                "batakh": ("Duck", ["Duck", "Bird", "Hen"], "Duck"),
                "milk": ("Doodh", ["Doodh", "Paani", "Kheer"], "Doodh"),
                "doodh": ("Milk", ["Milk", "Water", "Tea"], "Milk"),
                "tree": ("Ped", ["Ped", "Phool", "Patta"], "Ped"),
                "ped": ("Tree", ["Tree", "Flower", "Leaf"], "Tree"),
                "star": ("Taara", ["Taara", "Chanda", "Sooraj"], "Taara"),
                "taara": ("Star", ["Star", "Moon", "Sun"], "Star"),
            }
            pair_info = pairs.get(clean, ("Kutta", ["Kutta", "Billi", "Sher"], "Kutta"))
            if "hindi" in direction.lower():
                q_text = f"'{clean.capitalize()}' ko Hindi mein kya bolte hain?"
            else:
                q_text = f"'{clean.capitalize()}' ko English mein kya bolte hain?"
            opts = pair_info[1]
            correct = pair_info[2]

        sheet_payload = {
            "action": "open",
            "sheet_id": f"vocab_quiz_{clean}_{direction[:3]}",
            "component": "visual_image_quiz",
            "title": "English-Hindi Word Quiz",
            "subtitle": q_text,
            "badge": "WORD QUIZ",
            "question": q_text,
            "options": opts,
            "correct_answer": correct,
            "topic": clean,
            "auto_dismiss_seconds": 20,
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return f"{q_text} Options hain: {', '.join(opts)}. Batao kaun sa sahi hai?"

    @llm.ai_callable(
        description="Challenge the child to trace or write a letter or spelling on screen (e.g. 'A', 'K', 'DOG', 'CAT', 'क'). Shows tracing outline canvas."
    )
    async def show_spelling_tracing_challenge(
        self,
        target_text: Annotated[str, "Letter or word to write, e.g. 'A', 'K', 'क', 'DOG', 'CAT'"] = "A",
        hint: Annotated[str, "Hint or guide text"] = "Ungli se screen par likho!"
    ) -> str:
        """Presents a guided letter/spelling tracing challenge."""
        self.record_tool_invocation("show_spelling_tracing_challenge", {"target_text": target_text})
        self._ensure_game_state()

        clean_text = target_text.upper().strip()
        sheet_payload = {
            "action": "open",
            "sheet_id": f"tracing_{clean_text.lower()}",
            "component": "letter_tracing",
            "title": f"Chalo Likhna Seekhein: '{clean_text}'",
            "subtitle": hint,
            "badge": "TRACING CHALLENGE",
            "target_text": clean_text,
            "auto_dismiss_seconds": 0,
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return f"Chalo '{clean_text}' screen par likh ke dikhao! Ungli se trace karo!"

    @llm.ai_callable(
        description="Display an illustrated story scene on child's screen with colorful picture, Hindi narration, English subtitle, and moral."
    )
    async def show_illustrated_story_scene(
        self,
        title: Annotated[str, "Story title, e.g. 'Sher aur Chuha', 'Pyasa Kauwa'"] = "Sher aur Chuha",
        scene_number: Annotated[int, "Current scene number (1 to 4)"] = 1,
        image_url: Annotated[str, "High-resolution story illustration URL"] = "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
        narrative_hindi: Annotated[str, "Hindi storytelling text for this scene"] = "Ek jungle mein ek bada sher so raha tha...",
        moral: Annotated[str, "Moral of story if final scene"] = ""
    ) -> str:
        """Displays an illustrated scene of a story on the child's screen."""
        self.record_tool_invocation("show_illustrated_story_scene", {"title": title, "scene_number": scene_number})
        self._ensure_game_state()

        sheet_payload = {
            "component": "story_scene",
            "title": f"📖 {title} (Scene {scene_number})",
            "image_url": image_url,
            "text": narrative_hindi,
            "moral": moral,
            "auto_dismiss_seconds": 0,
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return f"Scene {scene_number}: {narrative_hindi}"

    @llm.ai_callable(
        description="Evaluate child's recitation or answer for current educational milestone. When the child masters a topic (e.g. ABCD complete, Varnamala, Counting, Phonics, CVC words, or Syllables), level them up to the next milestone and celebrate!"
    )
    async def evaluate_and_advance_mastery(
        self,
        milestone_tested: Annotated[str, "Skill or milestone tested: 'abcd', 'varnamala', 'counting', 'phonics', 'cvc_words', 'syllables'"] = "abcd",
        is_passed: Annotated[bool, "True if the child demonstrated fluency or correct recitation"] = True,
        child_response: Annotated[str, "What the child recited or said"] = ""
    ) -> str:
        """Dynamically evaluates child learning mastery and promotes to next level."""
        self.record_tool_invocation("evaluate_and_advance_mastery", {"milestone": milestone_tested, "passed": is_passed})
        self._ensure_game_state()

        mastery = self.session_data["child_mastery"]
        gam_meta = self._add_star_and_check_level(3 if is_passed else 1)

        milestones_order = [
            ("abcd", "🔤 Alphabet A-to-Z", "varnamala", "🇮🇳 Hindi Varnamala (क, ख, ग, घ)"),
            ("varnamala", "🇮🇳 Hindi Varnamala (क, ख, ग, घ)", "counting", "🔢 Counting (1, 2, 3, 4, 5)"),
            ("counting", "🔢 Counting (1, 2, 3, 4, 5)", "phonics", "🍎 Phonics (A for Apple, B for Bat)"),
            ("phonics", "🍎 Phonics (A for Apple, B for Bat)", "cvc_words", "🐶 CVC Words & Spellings (Dog, Cat, Rat, Fish)"),
            ("cvc_words", "🐶 CVC Words (Dog, Cat, Rat, Fish)", "syllables", "👏 Syllable Clapping & Class 2 Words (Elephant, Butterfly)"),
            ("syllables", "👏 Syllables (Elephant, Butterfly)", "master_champion", "👑 Class 2 Master Genius!")
        ]

        clean_milestone = milestone_tested.lower().strip()
        current_info = None
        for curr_m, curr_title, next_m, next_title in milestones_order:
            if curr_m in clean_milestone:
                current_info = (curr_m, curr_title, next_m, next_title)
                break

        if not current_info:
            current_info = milestones_order[0]

        curr_m, curr_title, next_m, next_title = current_info

        if is_passed:
            mastery[f"{curr_m}_mastered"] = True
            if curr_title not in mastery["completed_milestones"]:
                mastery["completed_milestones"].append(curr_title)
            mastery["current_milestone"] = f"milestone_{next_m}"
            mastery["curriculum_level"] = min(5, mastery["curriculum_level"] + 1)
            mastery["correct_streak"] += 1

            sheet_payload = {
                "type": "interactive_sheet",
                "action": "open",
                "component": "milestone_level_up",
                "title": f"🎉 LEVEL UP! {next_title}",
                "subtitle": f"Shabash! Aapne '{curr_title}' pura seekh liya! Agla level shuru!",
                "badge": f"LEVEL {mastery['curriculum_level']} UNLOCKED 🌟",
                "auto_dismiss_seconds": 6,
                "gamification": {
                    "stars": gam_meta["stars"],
                    "level": mastery["curriculum_level"],
                    "sfx": "celebration_fanfare"
                }
            }

            if hasattr(self, "emit_interactive_sheet"):
                await self.emit_interactive_sheet(sheet_payload)

            return (
                f"LEVEL UP! Champ ne '{curr_title}' pura successfully bol liya! "
                f"Ab agla level '{next_title}' padhaiye! Boliye: 'Superstar! Ab hum aage badhenge aur {next_title} seekhenge!'"
            )
        else:
            return f"Bahut achha prayas! Boliye: 'Aapne bahut achhi koshish ki champ! Chalo mere sath ek baar aur repeat karte hain!'"






