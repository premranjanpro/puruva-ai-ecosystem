"""kids_puzzle_and_mastery_games.py - Jigsaw puzzle, photo memory cards, bilingual vocab quiz, tracing, story scene, and mastery."""

import os
import json
import logging
import random
import asyncio
import time
from typing import Annotated, Dict, Any, List, Optional
from livekit.agents import llm
from mcp_server.kids_content_client import KidsContentClient
from .kids_games_data import (
    JIGSAW_PUZZLES,
    PHOTO_MEMORY_ITEMS,
    TOPIC_ROTATION_CATALOG,
)

logger = logging.getLogger("toolchain.interactive.kids_games")


class KidsPuzzleAndMasteryGamesMixin:
    """Jigsaw puzzle, photo memory cards, bilingual vocab quiz, tracing, story scene, and mastery."""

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

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        vocab = client._reading_words
        matched_item = next(
            (it for it in vocab if str(it.get("word", "")).lower() == clean or str(it.get("hindi_meaning", "")).lower() == clean),
            None,
        )
        if matched_item:
            eng_w = str(matched_item.get("word") or "Lion").capitalize()
            hin_dev = str(matched_item.get("hindi_meaning") or "शेर")
            hin_w = hin_dev
            other_hindi = [str(it.get("hindi_meaning") or "") for it in vocab if it.get("hindi_meaning") and str(it.get("word", "")).lower() != clean][:6] or ["Haathi", "Billi"]
            other_eng = [str(it.get("word") or "").capitalize() for it in vocab if it.get("word") and str(it.get("word", "")).lower() != clean][:6] or ["Elephant", "Tiger"]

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
