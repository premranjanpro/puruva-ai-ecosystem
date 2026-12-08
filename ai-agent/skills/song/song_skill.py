from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse

class SongSkill(BaseSkill):
    definition = SkillDefinition(
        id="song", name="Song & Music Skill",
        description="Musical instruments and nursery rhymes",
        intent_keywords=["song", "gana", "music", "rhyme", "instrument", "piano", "tabla", "bansuri", "bajao"],
        supported_actions=["instrument", "rhyme"],
        required_tools=["play_musical_instrument", "recite_rhyme"],
        age_range=(3, 12), requires_godot=False,
    )
    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "song"
    async def start(self, context: dict, tool_context) -> SkillResponse:
        await tool_context.play_musical_instrument(instrument_name="piano", note="")
        return SkillResponse(speech="Aao Piano bajate hain! Screen par colorful keys par tap karo aur music sunao!", emotion="celebrating")
    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        INSTRUMENTS = ["piano", "tabla", "bansuri", "guitar", "dholak", "xylophone", "sitar"]
        for inst in INSTRUMENTS:
            if inst in text:
                await tool_context.play_musical_instrument(instrument_name=inst)
                return SkillResponse(speech=f"{inst.capitalize()} ki awaaz suniye!", emotion="celebrating")
        if any(k in text for k in ["rhyme", "poem", "gana", "balgeet"]):
            await tool_context.recite_rhyme(language="hindi")
            return SkillResponse(speech="Ek pyara sa gana sunate hain!", emotion="happy")
        await tool_context.play_musical_instrument(instrument_name="piano")
        return SkillResponse(speech="Piano bajate hain!", emotion="happy")
