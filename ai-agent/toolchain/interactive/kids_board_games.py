"""kids_board_games.py - Game state, tier selection, Tic-Tac-Toe, and classic Memory Match tools."""

import os
import json
import logging
import random
import asyncio
import time
from typing import Annotated, Dict, Any, List, Optional
from livekit.agents import llm
from .kids_games_data import (
    CURIOSITY_BANK,
    RIDDLES_BANK,
    GOOD_HABITS,
    ROLEPLAY_MISSIONS,
    KIDS_VIDEOS,
    HINDI_VARNAMALA,
    VARNAMALA_LETTERS,
    COUNTING_1_TO_100,
    GOOD_AND_BAD_HABITS,
    DAILY_QUOTES_365,
    MUSICAL_DATASET,
    HINDI_READING_WORDS,
    ENGLISH_READING_WORDS,
    PRIMARY_CLASS2_VOCABULARY,
    JIGSAW_PUZZLES,
    PHOTO_MEMORY_ITEMS,
    TOPIC_ROTATION_CATALOG,
)

logger = logging.getLogger("toolchain.interactive.kids_games")


class KidsBoardGamesMixin:
    """Game state, tier selection, Tic-Tac-Toe, and classic Memory Match tools."""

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
            "auto_dismiss_seconds": 0,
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
