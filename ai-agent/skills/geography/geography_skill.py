from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class GeographySkill(BaseSkill):
    definition = SkillDefinition(
        id="geography", name="India Explorer Skill",
        description="Virtual tour of India's monuments and places",
        intent_keywords=["india", "taj mahal", "delhi", "mumbai", "bharat", "places", "jagah"],
        supported_actions=["explore_place"],
        required_tools=["explore_india_place"],
        age_range=(5, 12), requires_godot=False,
    )
    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "geography"
    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.explore_india_place(place_name="darjeeling")
        return SkillResponse(speech="Chalo India ki virtual yatra par nikalte hain! Pehla padav hai Darjeeling!", emotion="celebrating")
    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        place = user_input.strip() if len(user_input.strip()) > 2 else "next"
        await tool_context.explore_india_place(place_name=place)
        return SkillResponse(speech=f"Chalo {place} dekhte hain!", emotion="happy")
