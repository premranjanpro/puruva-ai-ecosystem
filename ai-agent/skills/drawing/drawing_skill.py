from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class DrawingSkill(BaseSkill):
    definition = SkillDefinition(
        id="drawing",
        name="Drawing Skill",
        description="Painting canvas for drawing houses, animals, and free art",
        intent_keywords=["drawing", "draw", "paint", "banana", "rang", "canvas", "brush"],
        supported_actions=["open_canvas", "analyze"],
        required_tools=["open_painting_canvas", "analyze_child_drawing"],
        age_range=(4, 12),
        requires_godot=False,
    )

    TOPIC_MAP = {
        "ghar": "house", "house": "house", "home": "house",
        "ped": "tree", "tree": "tree",
        "sooraj": "sun", "sun": "sun",
        "billi": "cat", "cat": "cat",
        "phool": "flower", "flower": "flower",
    }

    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "drawing"

    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.open_painting_canvas(topic="house", outline_guide="house")
        return SkillResponse(speech="Chalo ek pyara sa ghar draw karein! Screen par colors aur brush mil jayenge!", emotion="celebrating")

    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        topic = "house"
        for k, v in self.TOPIC_MAP.items():
            if k in text:
                topic = v
                break
        if any(k in text for k in ["achha", "hua", "bana diya", "ho gaya", "complete", "finish"]):
            result = await tool_context.analyze_child_drawing(topic=topic, quality_feedback="bahut sundar")
            return SkillResponse(speech=result, emotion="celebrating")
        await tool_context.open_painting_canvas(topic=topic, outline_guide=topic)
        return SkillResponse(speech=f"Chalo {topic} draw karein! Apni pasand ka rang chunein!", emotion="happy")
