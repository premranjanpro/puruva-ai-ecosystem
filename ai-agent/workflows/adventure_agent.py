"""
workflows/adventure_agent.py - Dedicated 3D Adventure AI Agent.

Completely separate from study_graph.py (normal Chat/Voice/Study flows).
All puzzle questions, options, hints, and explanations are sourced 100%
from the approved Kids Study Materials API via KidsContentClient.
"""

from __future__ import annotations

import random
from typing import Any, Dict, List, Optional

from mcp_server.kids_content_client import KidsContentClient


_STAGE_TOPIC_MAP: Dict[int, Dict[str, str]] = {
    1: {"topic": "animal", "difficulty": "Easy", "zone": "Glowing Footprints"},
    2: {"topic": "math", "difficulty": "Easy", "zone": "Magic Mango Tree"},
    3: {"topic": "nature", "difficulty": "Easy", "zone": "Spotted Deer Meadow"},
    4: {"topic": "animal", "difficulty": "Medium", "zone": "Coco Monkey Tree"},
    5: {"topic": "counting", "difficulty": "Easy", "zone": "River Lotus"},
    6: {"topic": "color", "difficulty": "Easy", "zone": "Rainbow Bridge"},
    7: {"topic": "music", "difficulty": "Easy", "zone": "Jungle Drums"},
    8: {"topic": "story", "difficulty": "Easy", "zone": "Campfire Valley"},
    9: {"topic": "alphabet", "difficulty": "Medium", "zone": "Crystal Cave Lock"},
    10: {"topic": "gk", "difficulty": "Medium", "zone": "Baby Elephant Sanctuary"},
}

_LEARNING_CITY_STAGE_MAP: Dict[int, Dict[str, str]] = {
    1: {"topic": "alphabet", "difficulty": "Easy", "zone": "ABC Learning Park"},
    2: {"topic": "fruit", "difficulty": "Easy", "zone": "Fruit & Veggie Garden"},
    3: {"topic": "math", "difficulty": "Easy", "zone": "Maths World Tower"},
    4: {"topic": "hindi", "difficulty": "Easy", "zone": "Hindi Varnamala Bhavan"},
    5: {"topic": "science", "difficulty": "Medium", "zone": "Science Lab Dome"},
    6: {"topic": "gk", "difficulty": "Medium", "zone": "City Helpers & Hospital"},
}

_INTRO_TEMPLATES = [
    "Dekho {name}! {zone} par ek naya challenge mila hai — chalo milkar solve karein!",
    "Wah {name}, hum {zone} pahunch gaye! Ye sawaal solve karte hi aage ka rasta khulega!",
    "Shabash {name}! {zone} ka clue ready hai, dhyan se dekho aur sahi jawab chuno!",
]

_CORRECT_TEMPLATES = [
    "Yeeee! Bilkul sahi {name}! Chalo agle mission ki taraf badhte hain!",
    "Kamaal kar diya {name}! Sahi jawab! Dekho naya rasta khul gaya!",
    "Brilliant {name}! Tumne bilkul sahi pehchana — aage aur bhi maza aayega!",
]

_WRONG_L1_TEMPLATES = [
    "Koi baat nahi {name}! Ek baar phir dhyan se options dekho, tum kar sakte ho!",
    "Almost there {name}! Thoda aur socho aur dobara try karo!",
]


class AdventureAgent:
    """Dedicated AI Agent for 3D Adventure Worlds powered 100% by Study Materials API."""

    @staticmethod
    async def handle_turn(payload: Dict[str, Any]) -> Dict[str, Any]:
        event = str(payload.get("event") or "quest_puzzle_requested").strip()
        user_id = str(payload.get("user_id") or "").strip()
        child_name = str(payload.get("child_name") or "Champ").strip() or "Champ"
        age = payload.get("age")
        try:
            age_int: Optional[int] = int(age) if age is not None else None
        except (TypeError, ValueError):
            age_int = None
        quest_stage = int(payload.get("quest_stage") or 1)
        adventure_id = str(payload.get("adventure_id") or "jungle_mystery_01").strip()
        stage_map = (
            _LEARNING_CITY_STAGE_MAP
            if adventure_id == "learning_city_01"
            else _STAGE_TOPIC_MAP
        )
        stage_cfg = stage_map.get(quest_stage, stage_map[1])

        client = KidsContentClient.get_instance()
        await client.ensure_synced()

        if event == "quest_puzzle_requested":
            seen_ids = await client.get_seen_item_ids(user_id) if user_id else set()
            topic = str(payload.get("topic") or stage_cfg["topic"]).strip()
            difficulty = stage_cfg["difficulty"]

            # 1) Try topic + difficulty + unseen
            quiz = await client.pick_quiz(
                topic=topic, age=age_int, difficulty=difficulty, exclude_ids=seen_ids
            )
            # 2) Fallback: topic + any difficulty + unseen
            if not quiz:
                quiz = await client.pick_quiz(
                    topic=topic, age=age_int, difficulty="", exclude_ids=seen_ids
                )
            # 3) Fallback: any approved unseen study quiz for child's age
            if not quiz:
                quiz = await client.pick_quiz(
                    topic="", age=age_int, difficulty="", exclude_ids=seen_ids
                )
            # 4) Final fallback if all seen: allow revision from approved pool
            if not quiz:
                quiz = await client.pick_quiz(topic="", age=age_int, difficulty="")

            if not quiz:
                return {
                    "success": False,
                    "speech": f"Arre {child_name}, abhi study material load nahi ho paya! Thodi der mein try karein.",
                    "emotion": "curious",
                    "puzzle_card": None,
                }

            intro = random.choice(_INTRO_TEMPLATES).format(
                name=child_name, zone=stage_cfg["zone"]
            )
            return {
                "success": True,
                "speech": intro,
                "emotion": "excited",
                "puzzle_card": quiz,
                "mcp_action": {
                    "type": "show_api_puzzle",
                    "quest_stage": quest_stage,
                    "puzzle_card": quiz,
                },
            }

        if event == "puzzle_answered":
            puzzle_id = str(payload.get("puzzle_id") or "").strip()
            is_correct = bool(payload.get("is_correct"))
            attempt = int(payload.get("attempt_count") or 1)
            clue = str(payload.get("clue") or "").strip()
            fact = str(payload.get("fact") or "").strip()
            correct_answer = str(payload.get("correct_answer") or "").strip()
            reward_stars = int(payload.get("reward_stars") or 3)

            if user_id and puzzle_id:
                try:
                    await client.submit_answer(
                        user_id=user_id,
                        item_id=puzzle_id,
                        is_correct=is_correct,
                        selected_option=str(payload.get("selected_option") or ""),
                    )
                except Exception:
                    pass

            if is_correct:
                speech = random.choice(_CORRECT_TEMPLATES).format(name=child_name)
                if fact:
                    speech = f"{speech} {fact}"
                return {
                    "success": True,
                    "is_correct": True,
                    "speech": speech,
                    "emotion": "celebrating",
                    "mcp_action": {
                        "type": "puzzle_unlock_next",
                        "reward_stars": reward_stars,
                        "speech": speech,
                    },
                }

            # Progressive 3-level hints
            if attempt <= 1:
                hint_msg = random.choice(_WRONG_L1_TEMPLATES).format(name=child_name)
            elif attempt == 2:
                hint_msg = (
                    f"Chhota sa clue {child_name}: {clue}"
                    if clue
                    else f"Dhyaan se socho {child_name}, hint dekho aur ek baar aur try karo!"
                )
            else:
                hint_msg = (
                    f"Koi baat nahi {child_name}! Sahi jawab hai '{correct_answer}'. {fact}".strip()
                )

            return {
                "success": True,
                "is_correct": False,
                "speech": hint_msg,
                "emotion": "encouraging",
                "mcp_action": {
                    "type": "show_hint",
                    "text": hint_msg,
                    "level": min(attempt, 3),
                },
            }

        if event == "story_choice":
            choice = str(payload.get("choice") or "").strip()
            return {
                "success": True,
                "speech": f"Mast choice {child_name}! '{choice}' ke saath humari kahani aur exciting ho gayi!",
                "emotion": "excited",
                "mcp_action": {"type": "puruva_speak", "text": f"Wah! {choice}!"},
            }

        return {
            "success": True,
            "speech": f"Chalo {child_name}, yellow glowing ring ki taraf chalo — wahan naya mission hai!",
            "emotion": "curious",
            "mcp_action": {
                "type": "show_hint",
                "text": "Yellow glowing ring ki taraf chalo!",
            },
        }
