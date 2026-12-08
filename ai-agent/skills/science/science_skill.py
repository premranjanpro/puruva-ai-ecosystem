from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class ScienceSkill(BaseSkill):
    definition = SkillDefinition(
        id="science", name="Science Curiosity Skill",
        description="Answers children's why/how science questions",
        intent_keywords=["kyun", "kaise", "why", "how", "science", "aasman", "bijli", "magnet"],
        supported_actions=["curiosity"],
        required_tools=["answer_kids_curiosity"],
        age_range=(4, 12), requires_godot=False,
    )
    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "science"
    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.answer_kids_curiosity(question_or_topic="aasman neela")
        return SkillResponse(speech="Chalo ek science ka rahasya suljhate hain! Kyun aasman neela hota hai?", emotion="curious")
    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        await tool_context.answer_kids_curiosity(question_or_topic=user_input)
        return SkillResponse(speech="Kya interesting sawaal hai! Suniye...", emotion="curious")
