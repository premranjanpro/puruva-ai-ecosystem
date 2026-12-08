from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class HabitSkill(BaseSkill):
    definition = SkillDefinition(
        id="habit", name="Good Habits Skill",
        description="Good vs bad habit teaching with karaoke rhymes",
        intent_keywords=["habit", "aadat", "brush", "handwash", "sona", "vegetables", "screen time"],
        supported_actions=["teach_habit"],
        required_tools=["teach_good_and_bad_habit", "teach_good_habit"],
        age_range=(3, 10), requires_godot=False,
    )
    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "habit"
    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.teach_good_and_bad_habit(habit_topic="brush")
        return SkillResponse(speech="Chalo aaj ki achhi aadat sikhte hain! Subah-shaam brush karna kitna zaroori hai!", emotion="happy")
    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        topic = "next"
        for kw in ["brush", "handwash", "haath", "sleep", "sona", "food", "khana", "screen"]:
            if kw in text:
                topic = kw
                break
        await tool_context.teach_good_and_bad_habit(habit_topic=topic)
        return SkillResponse(speech="Ek aur achhi aadat sikhte hain!", emotion="happy")
