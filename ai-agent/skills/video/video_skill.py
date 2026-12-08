from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class VideoSkill(BaseSkill):
    definition = SkillDefinition(
        id="video", name="Video Skill",
        description="Educational cartoon and rhyme videos",
        intent_keywords=["video", "cartoon", "dikhao", "movie", "play", "clip"],
        supported_actions=["play_video"],
        required_tools=["play_kids_video", "play_educational_video"],
        age_range=(3, 10), requires_godot=False,
    )
    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "video"
    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.play_kids_video(topic="rhyme")
        return SkillResponse(speech="Maine aapke liye ek pyara cartoon video chala diya hai!", emotion="celebrating")
    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        topic = "rhyme"
        for kw in ["chanda", "abc", "number", "animals", "solar", "varnamala", "color"]:
            if kw in text:
                topic = kw
                break
        if "next" in text or "agla" in text:
            topic = "next"
        await tool_context.play_kids_video(topic=topic)
        return SkillResponse(speech=f"Video screen par aa gayi!", emotion="happy")
