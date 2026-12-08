"""
jungle_skill.py — Jungle Mystery Adventure skill.

This skill:
1. Launches the Godot Jungle Mystery world via Flutter GodotBridgeService
2. Handles all Godot events from the jungle world
3. Controls Puruva's 3D character actions (hints, celebrations, pointing)
4. Routes quiz/puzzle overlays to existing kids_games_tools
5. Manages adventure progress via ContextManager

The Jungle Mystery adventure is the first proof-of-concept for the
Flutter → Agent → Skill → Godot → Puruva 3D pipeline.
"""

from __future__ import annotations

import json
import logging
import os
import time
from typing import Any, Dict, List, Optional

from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

logger = logging.getLogger("skills.jungle")

# ── Adventure definition (loads from JSON) ────────────────────────────────────
_ADVENTURE_DEF_PATH = os.path.join(
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
    "..", "godot", "adventures", "jungle_mystery", "adventure.json"
)


def _load_adventure_def() -> dict:
    try:
        with open(_ADVENTURE_DEF_PATH, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception as e:
        logger.warning(f"[JungleSkill] Could not load adventure.json: {e}. Using built-in hints.")
        return {}


_ADVENTURE_DEF = None  # Lazy loaded


def get_adventure_def() -> dict:
    global _ADVENTURE_DEF
    if _ADVENTURE_DEF is None:
        _ADVENTURE_DEF = _load_adventure_def()
    return _ADVENTURE_DEF


# ── Built-in hint bank (fallback when adventure.json not available) ───────────
BUILTIN_HINTS: Dict[str, List[str]] = {
    "footprint_match": [
        "Footprints ka shape dhyan se dekho. Har janwar ke paon alag hote hain!",
        "Haathi ke paon gol aur bade hote hain, Sher ke paon mein nakhoon dikhayi dete hain.",
        "Ye bade gol nishaan — Haathi ke hi hain! Haathi select karo!",
    ],
    "color_sequence": [
        "Colors ka pattern dekho. Ek order hai — kya dikh raha hai?",
        "Pehle Red, phir Blue, phir Red, phir Blue... agle kya hoga?",
        "Blue aana chahiye! Neela rang dabao aur bridge khulega!",
    ],
    "mystery_box": [
        "Box ke upar teen sundar symbols hain. Inhe dhyan se dekho.",
        "Symbols mein ek order hai — Sun, Moon, Star ka kya matlab ho sakta hai?",
        "Sahi order hai: Sooraj ☀️ → Chand 🌙 → Tara ⭐. Isi order mein dabao!",
    ],
}

# ── NPC dialogue bank ─────────────────────────────────────────────────────────
NPC_DIALOGUES: Dict[str, Dict[str, str]] = {
    "monkey_npc": {
        "greeting": "Namaste dost! Kya tum jungle mein ek bada rahasya suljhana chahte ho? Mere paas ek tip hai!",
        "hint":     "Ek clue deta hoon — bridge ke paas kuch khas rang ke patthar hain!",
        "farewell": "Bahut achha kiya champ! Tum sachche Jungle Explorer ho!",
    },
    "parrot_npc": {
        "greeting": "Squawk! Color pattern! Color pattern! Main jaanta hoon! Squawk!",
        "hint":     "Red Blue Red Blue! Isi tarah dabao! Squawk!",
        "farewell": "Squawk! Tum champion ho! Kya adventure tha!",
    },
}

# ── Puruva action templates ───────────────────────────────────────────────────
def _puruva_point_and_hint(object_id: str, hint_text: str) -> Dict[str, Any]:
    """Returns a composite Godot action: Puruva walks to child, points at object, speaks."""
    return {
        "type": "puruva_sequence",
        "actions": [
            {"type": "puruva_action", "animation": "puruva_face_player"},
            {"type": "puruva_action", "animation": "puruva_move_to", "target": "near_player"},
            {"type": "puruva_action", "animation": "puruva_point", "target": object_id},
            {"type": "show_hint", "text": hint_text, "level": 1},
        ]
    }


def _puruva_celebrate() -> Dict[str, Any]:
    return {
        "type": "puruva_sequence",
        "actions": [
            {"type": "puruva_action", "animation": "puruva_celebrate"},
            {"type": "puruva_action", "animation": "puruva_wave"},
        ]
    }


class JungleSkill(BaseSkill):
    """
    Jungle Mystery Adventure — first end-to-end Godot world skill.

    Flow:
      Flutter → [child says "jungle"] → JungleSkill.start()
              → action: launch_godot_world("jungle_mystery")
              → Godot loads → events flow back
              → JungleSkill.handle_godot_event() → Puruva reacts
    """

    definition = SkillDefinition(
        id="jungle",
        name="Jungle Mystery Adventure",
        description="Interactive 3D jungle world — help find the baby elephant!",
        intent_keywords=[
            "jungle", "jangal", "adventure", "le chalo", "jungle mein",
            "rahasya", "jungle adventure", "van", "explore", "mystery"
        ],
        supported_actions=["explore", "puzzle", "interact", "collect", "hint"],
        required_tools=[
            "award_stars_and_celebrate",
            "set_character_emotion",
            "start_visual_image_quiz",
            "evaluate_visual_quiz_answer",
            "ask_kids_riddle",
        ],
        age_range=(5, 12),
        requires_godot=True,
        world_id="jungle_mystery",
    )

    def can_handle(self, intent: str, context: dict) -> bool:
        if intent == "jungle":
            return True
        if intent == "adventure" and context.get("active_skill") == "jungle":
            return True
        return any(k in intent for k in ["jungle", "jangal", "van mein"])

    # ─────────────────────────────────────────────────────────────────────────
    # Skill Entry
    # ─────────────────────────────────────────────────────────────────────────

    async def start(self, context: dict, tool_context) -> SkillResponse:
        """Launches the Godot jungle world."""
        adventure_def = get_adventure_def()
        title = adventure_def.get("title", "Jungle Mystery")

        # Set Puruva's emotion to excited
        await tool_context.set_character_emotion(emotion="celebrating")

        speech = (
            "Wah champ! Chalo Jungle Mystery Adventure shuru karte hain! "
            "Jungle mein ek chota sa haathi gum ho gaya hai — kya tum usse dhundh sakte ho? "
            "Apne paon taiyaar karo!"
        )

        return SkillResponse(
            speech=speech,
            action=SkillResponse.launch_world("jungle_mystery", "jungle_mystery_01"),
            emotion="celebrating",
        )

    # ─────────────────────────────────────────────────────────────────────────
    # Child Voice Input (while adventure is active)
    # ─────────────────────────────────────────────────────────────────────────

    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        puzzle = context.get("current_puzzle", "")
        current_obj = context.get("current_object", "")

        # Hint requests
        if any(k in text for k in ["hint", "help", "samajh nahi", "kya karun",
                                    "batao", "madad", "clue", "pata nahi"]):
            hint_level = context.get("hint_level", 1)
            hint = await self.get_hint(context, hint_level)
            action = _puruva_point_and_hint(current_obj or puzzle, hint)
            await tool_context.set_character_emotion(emotion="curious")
            return SkillResponse(speech=hint, action=action, emotion="curious")

        # Object identification question ("ye kya hai", "ye kaun sa janwar hai")
        if any(k in text for k in ["ye kya", "kya hai", "kaun sa", "pehchano", "batao kya"]):
            obj = current_obj or "jungle"
            await tool_context.start_visual_image_quiz(
                topic=obj if obj in ["elephant", "lion", "tiger", "monkey", "peacock"] else "random",
                question=f"Ye {obj} ke baare mein ek sawal: pehchano kaun?",
            )
            return SkillResponse(
                speech=f"Ek sawal! Ye {obj} ke baare mein screen par dekho!",
                action={"type": "highlight_object", "object_id": obj},
                emotion="curious"
            )

        # Inventory check ("mere paas kya hai", "what do I have")
        if any(k in text for k in ["mere paas", "inventory", "kya hai mere", "collected"]):
            inventory = context.get("inventory", [])
            if inventory:
                items = ", ".join(inventory)
                return SkillResponse(speech=f"Tumhare paas hai: {items}! Kya kaam aayega?", emotion="happy")
            return SkillResponse(speech="Abhi koi cheez collect nahi ki. Explore karte raho!", emotion="happy")

        # Adventure completion question
        if any(k in text for k in ["khatam", "complete", "done", "finish", "poora"]):
            done = context.get("completed_objectives", [])
            return SkillResponse(
                speech=f"Tumne {len(done)} objectives complete kiye hain! Aage badho!",
                emotion="happy"
            )

        # Puzzle answer (if puzzle active, treat input as answer)
        if puzzle and len(text.split()) <= 5:
            result = await tool_context.evaluate_visual_quiz_answer(selected_answer=user_input)
            is_correct = any(k in result.lower() for k in ["sahi", "yaaay", "shabash", "waaah"])
            if is_correct:
                await tool_context.award_stars_and_celebrate(star_count=10, reason=f"puzzle_{puzzle}")
                return SkillResponse(
                    speech=result,
                    action=_puruva_celebrate(),
                    emotion="celebrating",
                    reward={"stars": 10}
                )
            return SkillResponse(speech=result, emotion="happy")

        # Default: encourage exploration
        return SkillResponse(
            speech="Aage badho! Jungle mein bohot kuch chhupa hai. Explore karo!",
            action={"type": "puruva_action", "animation": "puruva_wave"},
            emotion="happy"
        )

    # ─────────────────────────────────────────────────────────────────────────
    # Godot Event Handler
    # ─────────────────────────────────────────────────────────────────────────

    async def handle_godot_event(
        self, event: Dict[str, Any], context: dict, tool_context=None
    ) -> Optional[SkillResponse]:
        """
        Handles all events from the Godot jungle world.
        Called by the agent whenever Flutter relays a Godot event.
        """
        evt = event.get("event", "")
        logger.info(f"[JungleSkill] Godot event: '{evt}' | data={event}")

        # ── World loaded ─────────────────────────────────────────────────────
        if evt == "world_loaded":
            if tool_context and hasattr(tool_context, "set_character_emotion"):
                await tool_context.set_character_emotion(emotion="celebrating")
            return SkillResponse(
                speech="Jungle aa gaya! Dekho kitna sundar jungle hai! Chalo haathi dhundhte hain!",
                action={"type": "puruva_action", "animation": "puruva_wave"},
                emotion="celebrating"
            )

        # ── Object interaction ────────────────────────────────────────────────
        if evt == "object_interacted":
            obj_id = event.get("object_id", "")
            return await self._handle_object_interaction(obj_id, context, tool_context)

        # ── NPC approached ────────────────────────────────────────────────────
        if evt == "npc_approached":
            npc_id = event.get("npc_id", "")
            dialogue = NPC_DIALOGUES.get(npc_id, {})
            speech = dialogue.get("greeting", f"{npc_id} se milo!")
            return SkillResponse(
                speech=speech,
                action={
                    "type": "npc_dialogue",
                    "npc_id": npc_id,
                    "dialogue": speech,
                    "puruva_action": "puruva_face_player"
                },
                emotion="happy"
            )

        # ── Puzzle started ────────────────────────────────────────────────────
        if evt == "puzzle_started":
            puzzle_id = event.get("puzzle_id", "")
            hint = await self.get_hint(context, hint_level=0)  # Intro hint
            if tool_context and hasattr(tool_context, "set_character_emotion"):
                await tool_context.set_character_emotion(emotion="curious")
            return SkillResponse(
                speech=f"Ek puzzle! {hint} Dhyan se solve karo!",
                action=_puruva_point_and_hint(puzzle_id, hint),
                emotion="curious"
            )

        # ── Puzzle completed ──────────────────────────────────────────────────
        if evt == "puzzle_completed":
            puzzle_id = event.get("puzzle_id", "")
            reward_stars = event.get("reward_stars", 10)
            if tool_context and hasattr(tool_context, "award_stars_and_celebrate"):
                await tool_context.award_stars_and_celebrate(
                    star_count=reward_stars, reason=f"puzzle_{puzzle_id}"
                )
            if tool_context and hasattr(tool_context, "set_character_emotion"):
                await tool_context.set_character_emotion(emotion="celebrating")
            speech = self._puzzle_complete_speech(puzzle_id)
            return SkillResponse(
                speech=speech,
                action=_puruva_celebrate(),
                emotion="celebrating",
                reward={"stars": reward_stars}
            )

        # ── Puzzle failed / stuck ─────────────────────────────────────────────
        if evt in ["puzzle_failed", "child_stuck"]:
            hint_level = context.get("hint_level", 1)
            hint = await self.get_hint(context, hint_level)
            if tool_context and hasattr(tool_context, "set_character_emotion"):
                await tool_context.set_character_emotion(emotion="curious")
            return SkillResponse(
                speech=hint,
                action=_puruva_point_and_hint(
                    context.get("current_puzzle", ""), hint
                ),
                emotion="curious",
                next_hint=hint
            )

        # ── Item collected ────────────────────────────────────────────────────
        if evt == "item_collected":
            item = event.get("item_id", "")
            item_names = {"map": "Naqsha 🗺️", "key": "Chaabi 🔑", "gem": "Heera 💎"}
            item_display = item_names.get(item, item)
            if tool_context and hasattr(tool_context, "award_stars_and_celebrate"):
                await tool_context.award_stars_and_celebrate(star_count=5, reason=f"item_{item}")
            return SkillResponse(
                speech=f"Wah! Tumne {item_display} collect kar liya! Ye baad mein kaam aayega!",
                action={"type": "puruva_action", "animation": "puruva_celebrate"},
                emotion="celebrating",
                reward={"stars": 5}
            )

        # ── Player entered new area ───────────────────────────────────────────
        if evt == "player_entered_area":
            area = event.get("area_id", "")
            return self._area_entry_response(area)

        # ── Adventure completed ───────────────────────────────────────────────
        if evt == "adventure_completed":
            if tool_context and hasattr(tool_context, "award_stars_and_celebrate"):
                await tool_context.award_stars_and_celebrate(star_count=50, reason="adventure_complete")
            if tool_context and hasattr(tool_context, "set_character_emotion"):
                await tool_context.set_character_emotion(emotion="celebrating")
            return SkillResponse(
                speech=(
                    "WAAAH SUPERSTAR! 🎉 Tumne Jungle Mystery Adventure poori kar li! "
                    "Chota haathi mil gaya! Tum sacche Jungle Explorer ho! "
                    "Tumhe milta hai 50 Golden Stars aur Jungle Explorer Badge! ⭐🏆"
                ),
                action={
                    "type": "puruva_sequence",
                    "actions": [
                        {"type": "puruva_action", "animation": "puruva_celebrate"},
                        {"type": "adventure_complete_screen",
                         "badge": "Jungle Explorer", "stars": 50},
                    ]
                },
                emotion="celebrating",
                reward={"stars": 50, "badge": "Jungle Explorer"},
                end_skill=False  # Stay active until child dismisses
            )

        # ── World state update (sync context) ────────────────────────────────
        if evt == "world_state_update":
            # Context is already updated by ContextManager — no speech needed
            return None

        # Unknown event — log and ignore
        logger.debug(f"[JungleSkill] Unhandled Godot event: '{evt}'")
        return None

    # ─────────────────────────────────────────────────────────────────────────
    # Hints
    # ─────────────────────────────────────────────────────────────────────────

    async def get_hint(self, context: dict, hint_level: int = 1) -> str:
        """Returns tiered hints for the current puzzle from adventure.json or built-in bank."""
        puzzle = context.get("current_puzzle", "")

        # Try adventure.json hints first
        adv = get_adventure_def()
        if adv:
            puzzles = adv.get("puzzles", {})
            if puzzle in puzzles:
                puzzle_def = puzzles[puzzle]
                key = f"hint_{hint_level}"
                if key in puzzle_def:
                    return puzzle_def[key]

        # Fall back to built-in hints
        hints = BUILTIN_HINTS.get(puzzle, [
            "Dhyan se dekho! Jungle mein koi clue zaroor milega.",
            "Aas-paas explore karo — Puruva tumhare saath hai!",
            "Ek step aur — tum bahut kareeb ho! Koshish karo!",
        ])
        idx = max(0, min(hint_level - 1, len(hints) - 1))
        return hints[idx]

    # ─────────────────────────────────────────────────────────────────────────
    # Private Helpers
    # ─────────────────────────────────────────────────────────────────────────

    async def _handle_object_interaction(
        self, obj_id: str, context: dict, tool_context=None
    ) -> SkillResponse:
        """Handles specific object interactions in the jungle."""
        responses = {
            "footprints": (
                "Ye footprints hain! Koi jaanvar yahan se gaya hai! "
                "Ye kiska ho sakta hai? Screen par quiz answer karo!",
                "footprints"
            ),
            "river": (
                "Nadi! Par iske paar jaane ke liye bridge chahiye. "
                "Bridge unlock karne ka koi tarika dhundho!",
                "river"
            ),
            "bridge": (
                "Bridge! Isko unlock karne ke liye color puzzle solve karna hoga. "
                "Chalo puzzle dekho!",
                "bridge"
            ),
            "mystery_box": (
                "Rahasya Box! Iske andar kya chhupa hai? "
                "Symbols ka sahi order dhundho aur box kholo!",
                "mystery_box"
            ),
            "baby_elephant": (
                "WAAAH! Chota haathi mil gaya! Ye chhup ke baitha tha! "
                "Kitna pyara hai! Tum sachche hero ho!",
                "baby_elephant"
            ),
            "map": (
                "Naqsha! Isse jungle ka raasta dikh sakta hai. Utha lo!",
                "map"
            ),
            "key": (
                "Chaabi! Shayad ye mystery box kholne ke kaam aaye!",
                "key"
            ),
        }

        if obj_id in responses:
            speech, highlight_id = responses[obj_id]
            if tool_context and hasattr(tool_context, "set_character_emotion"):
                await tool_context.set_character_emotion(
                    emotion="curious" if obj_id not in ["baby_elephant"] else "celebrating"
                )
            action = {
                "type": "puruva_sequence",
                "actions": [
                    {"type": "puruva_action", "animation": "puruva_face_player"},
                    {"type": "puruva_action", "animation": "puruva_point", "target": highlight_id},
                    {"type": "highlight_object", "object_id": highlight_id},
                ]
            }
            return SkillResponse(speech=speech, action=action, emotion="curious")

        # Generic object
        return SkillResponse(
            speech=f"Interesting! Ye {obj_id} hai! Explore karte raho!",
            action={"type": "highlight_object", "object_id": obj_id},
            emotion="curious"
        )

    def _area_entry_response(self, area: str) -> SkillResponse:
        """Returns speech for entering a new jungle area."""
        area_speeches = {
            "jungle_entrance": (
                "Jungle entrance! Yahan se hamare adventure ki shuruaat hoti hai. "
                "Dekho — footprints hain! Kiska ho sakta hai?",
                "curious"
            ),
            "river_area": (
                "Nadi aa gayi! Par bridge band hai. Color puzzle solve karke bridge kholo!",
                "curious"
            ),
            "mystery_box_area": (
                "Yahan ek bada rahasya box hai! Agar ye khul gaya toh "
                "baby haathi ka pata chal sakta hai!",
                "curious"
            ),
        }
        speech, emotion = area_speeches.get(
            area,
            (f"Naye jagah mein aaye — {area}! Explore karo!", "happy")
        )
        return SkillResponse(
            speech=speech,
            action={"type": "puruva_action", "animation": "puruva_wave"},
            emotion=emotion
        )

    def _puzzle_complete_speech(self, puzzle_id: str) -> str:
        speeches = {
            "footprint_match": (
                "WAAAH! Bilkul sahi! Ye Haathi ke footprints the! "
                "Ab bridge ke paas jao aur agle rahasya ko suljhao!"
            ),
            "color_sequence": (
                "SHABASH! Tumne color pattern dekha aur bridge unlock kar diya! "
                "Nadi paar karo aur mystery box dhundho!"
            ),
            "mystery_box": (
                "SUPERSTAR! Mystery box khul gaya! Baby haathi andar tha! "
                "Tum jungle ke sachche explorer ho!"
            ),
        }
        return speeches.get(
            puzzle_id,
            "WAAAH! Puzzle solve ho gaya! Tumhe milte hain Golden Stars!"
        )
