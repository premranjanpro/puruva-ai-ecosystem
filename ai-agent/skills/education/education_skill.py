from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class EducationSkill(BaseSkill):
    """General-purpose fallback skill. Routes to most appropriate existing tool."""
    definition = SkillDefinition(
        id="education", name="General Education Skill",
        description="Fallback: routes to the most contextually appropriate activity",
        intent_keywords=[],
        supported_actions=["auto_route"],
        required_tools=["teach_maths_tables", "start_visual_image_quiz", "narrate_story",
                        "ask_kids_riddle", "answer_kids_curiosity", "award_stars_and_celebrate"],
        age_range=(3, 12), requires_godot=False,
    )

    # Cycling fallback to keep child engaged
    _FALLBACK_CYCLE = ["quiz", "math", "story", "puzzle", "drawing", "song"]
    _cycle_idx = 0

    def can_handle(self, intent: str, context: dict) -> bool:
        return True  # Always fallback

    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.ask_topic_preference(current_topic="", suggest_next="quiz")
        return SkillResponse(
            speech="Kya karna hai aaj? Quiz, kahani, drawing, ya puzzle? Aap batao ya screen par tap karo!",
            emotion="curious"
        )

    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        # Try to detect intent from text and route to appropriate tool
        if any(k in text for k in ["quiz", "sawal", "batao"]):
            await tool_context.start_visual_image_quiz(topic="random")
            return SkillResponse(speech="Chalo quiz karte hain!", emotion="curious")
        if any(k in text for k in ["kahani", "story"]):
            await tool_context.narrate_story()
            return SkillResponse(speech="Ek sundar kahani sunate hain!", emotion="happy")
        if any(k in text for k in ["paheli", "riddle"]):
            await tool_context.ask_kids_riddle(topic="random")
            return SkillResponse(speech="Ek paheli suniye!", emotion="curious")
        if any(k in text for k in ["drawing", "paint"]):
            await tool_context.open_painting_canvas(topic="house")
            return SkillResponse(speech="Chalo drawing karte hain!", emotion="celebrating")
        # Cycle through activities
        await tool_context.ask_topic_preference(current_topic="")
        return SkillResponse(speech="Kya karna pasand karenge? Quiz, kahani, drawing, ya music?", emotion="happy")
