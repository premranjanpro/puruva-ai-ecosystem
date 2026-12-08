from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class PuzzleSkill(BaseSkill):
    definition = SkillDefinition(
        id="puzzle",
        name="Puzzle Skill",
        description="Jigsaw puzzles, riddles, and Tic-Tac-Toe",
        intent_keywords=["puzzle", "jigsaw", "riddle", "paheli", "tic tac toe", "zero kaata"],
        supported_actions=["jigsaw", "riddle", "tic_tac_toe"],
        required_tools=["start_jigsaw_puzzle", "ask_kids_riddle", "play_tic_tac_toe"],
        age_range=(5, 12),
        requires_godot=False,
    )

    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "puzzle"

    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.start_jigsaw_puzzle(topic="random", grid_size="2x2")
        return SkillResponse(speech="Chalo photo jigsaw puzzle solve karte hain! Tukdon ko tap karke sahi jagah rakho!", emotion="curious")

    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        if any(k in text for k in ["riddle", "paheli", "boliye"]):
            await tool_context.ask_kids_riddle(topic="random")
            return SkillResponse(speech="Suniye ek mast paheli!", emotion="curious")
        if any(k in text for k in ["tic", "tac", "zero", "kaata", "x o"]):
            await tool_context.play_tic_tac_toe(action="start")
            return SkillResponse(speech="Zero-Kaata game shuru! Aap X ho, main O hoon. Aap pahle chalo!", emotion="celebrating")
        await tool_context.start_jigsaw_puzzle(topic="random", grid_size="2x2")
        return SkillResponse(speech="Naya jigsaw puzzle aa gaya!", emotion="happy")
