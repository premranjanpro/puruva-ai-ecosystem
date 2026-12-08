from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class MemorySkill(BaseSkill):
    definition = SkillDefinition(
        id="memory", name="Memory Skill",
        description="Photo memory card matching game",
        intent_keywords=["memory", "card match", "pair", "flip", "yaad rakho"],
        supported_actions=["photo_memory", "emoji_memory"],
        required_tools=["start_photo_memory_game", "play_memory_game"],
        age_range=(4, 10), requires_godot=False,
    )
    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "memory"
    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.start_photo_memory_game(category="animals", num_pairs=3)
        return SkillResponse(speech="Chalo Photo Memory Match khelte hain! Cards yaad karo aur pairs dhundho!", emotion="curious")
    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        await tool_context.start_photo_memory_game(category="animals", num_pairs=3)
        return SkillResponse(speech="Naya memory game shuru!", emotion="happy")
