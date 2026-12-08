from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class QuizSkill(BaseSkill):
    definition = SkillDefinition(
        id="quiz",
        name="Quiz Skill",
        description="Visual photo quiz and knowledge questions",
        intent_keywords=["quiz", "sawal", "pehchano", "guess", "mcq", "question"],
        supported_actions=["photo_quiz", "evaluate"],
        required_tools=["start_visual_image_quiz", "evaluate_visual_quiz_answer"],
        age_range=(4, 12),
        requires_godot=False,
    )

    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "quiz"

    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.start_visual_image_quiz(topic="random")
        return SkillResponse(speech="Chalo photo quiz shuru karte hain! Screen par tasveer dekho aur pehchano kaun!", emotion="curious")

    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        if any(k in text for k in ["next", "agla", "dusra"]):
            await tool_context.start_visual_image_quiz(topic="random")
            return SkillResponse(speech="Agla sawal aa gaya!", emotion="happy")
        # Treat as answer
        result = await tool_context.evaluate_visual_quiz_answer(selected_answer=user_input)
        return SkillResponse(speech=result, emotion="celebrating" if "Yaaay" in result or "Shabash" in result else "happy")
