from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class HindiSkill(BaseSkill):
    definition = SkillDefinition(
        id="hindi",
        name="Hindi Skill",
        description="Hindi varnamala, reading, and phonics",
        intent_keywords=["hindi", "varnamala", "akshar", "ka kha ga", "devanagari", "shabd"],
        supported_actions=["varnamala", "reading", "word"],
        required_tools=["teach_hindi_varnamala", "teach_hindi_reading"],
        age_range=(4, 10),
        requires_godot=False,
    )

    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "hindi" or any(k in intent for k in self.definition.intent_keywords)

    async def start(self, context: dict, tool_context) -> SkillResponse:
        tier = context.get("curriculum_tier", "primary")
        if tier == "nursery":
            await tool_context.teach_hindi_varnamala(letter="अ")
            return SkillResponse(speech="Chalo Hindi Varnamala sikhte hain! Pehla akshar hai 'अ' — अ se Aam!", emotion="happy")
        else:
            await tool_context.teach_hindi_reading(word="कमल", tier="primary")
            return SkillResponse(speech="Chalo Hindi padhna sikhte hain! Pehla shabd hai 'कमल'!", emotion="curious")

    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        if any(k in text for k in ["varnamala", "akshar", "letter", "ka kha", "alphabets"]):
            await tool_context.teach_hindi_varnamala(letter="next")
            return SkillResponse(speech="Agla Hindi akshar dekho!", emotion="happy")
        if any(k in text for k in ["padhna", "reading", "shabd", "word"]):
            await tool_context.teach_hindi_reading(word="next", tier="all")
            return SkillResponse(speech="Agla Hindi shabd padhte hain!", emotion="curious")
        # Default: continue varnamala
        await tool_context.teach_hindi_varnamala(letter="next")
        return SkillResponse(speech="Chalo agle akshar ki taraf badhte hain!", emotion="happy")
