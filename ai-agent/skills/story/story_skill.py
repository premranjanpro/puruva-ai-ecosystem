from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class StorySkill(BaseSkill):
    definition = SkillDefinition(
        id="story", name="Story Skill",
        description="Multi-scene illustrated moral stories",
        intent_keywords=["story", "kahani", "sunao", "moral", "kissa"],
        supported_actions=["narrate"],
        required_tools=["narrate_story"],
        age_range=(4, 12), requires_godot=False,
    )
    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "story"
    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.narrate_story()
        return SkillResponse(speech="Chalo ek mast kahani sunte hain! Screen par sundar tasveerein bhi dekhein!", emotion="curious")
    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        await tool_context.narrate_story()
        return SkillResponse(speech="Agle scene ki taraf chal te hain!", emotion="happy")
