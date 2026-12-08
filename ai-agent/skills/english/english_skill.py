from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class EnglishSkill(BaseSkill):
    definition = SkillDefinition(
        id="english",
        name="English Skill",
        description="English alphabet, phonics, CVC words, and syllables",
        intent_keywords=["english", "abcd", "abc", "phonics", "alphabet", "spelling"],
        supported_actions=["alphabet", "phonics", "syllables"],
        required_tools=["show_alphabet_flashcard", "teach_english_phonics", "teach_syllables_and_phonics"],
        age_range=(4, 10),
        requires_godot=False,
    )

    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "english" or any(k in intent for k in self.definition.intent_keywords)

    async def start(self, context: dict, tool_context) -> SkillResponse:
        tier = context.get("curriculum_tier", "primary")
        if tier == "nursery":
            await tool_context.show_alphabet_flashcard(letter="A")
            return SkillResponse(speech="Let's learn the English alphabet! A for Apple!", emotion="happy")
        else:
            await tool_context.teach_english_phonics(word="CAT", vowel_group="short_a")
            return SkillResponse(speech="Let's learn phonics! C-A-T makes CAT!", emotion="curious")

    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        if any(k in text for k in ["alphabet", "abcd", "letter"]):
            await tool_context.show_alphabet_flashcard(letter="next")
            return SkillResponse(speech="Next letter coming up!", emotion="happy")
        if any(k in text for k in ["phonics", "cvc", "sound"]):
            await tool_context.teach_english_phonics(word="next", vowel_group="any")
            return SkillResponse(speech="Next phonics word!", emotion="curious")
        if any(k in text for k in ["syllable", "clap", "taali"]):
            await tool_context.teach_syllables_and_phonics(word="rabbit")
            return SkillResponse(speech="Let's clap syllables! RAB-BIT — 2 claps!", emotion="celebrating")
        await tool_context.show_alphabet_flashcard(letter="next")
        return SkillResponse(speech="Keep going with the alphabet!", emotion="happy")
