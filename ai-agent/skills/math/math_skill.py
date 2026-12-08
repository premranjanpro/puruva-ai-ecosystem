from skills.base_skill import BaseSkill, SkillDefinition, SkillResponse
import re

class MathSkill(BaseSkill):
    definition = SkillDefinition(
        id="math",
        name="Math Skill",
        description="Mathematics: counting, multiplication tables, addition, subtraction",
        intent_keywords=["math", "maths", "pahada", "ginti", "counting", "numbers", "table"],
        supported_actions=["tables", "counting", "quiz"],
        required_tools=["teach_maths_tables", "teach_counting_1_to_100"],
        age_range=(4, 12),
        requires_godot=False,
    )

    def can_handle(self, intent: str, context: dict) -> bool:
        return intent == "math" or any(k in intent for k in self.definition.intent_keywords)

    async def start(self, context: dict, tool_context) -> SkillResponse:
        tier = context.get("curriculum_tier", "primary")
        if tier == "nursery":
            await tool_context.teach_counting_1_to_100(start_num=1, count=10)
            return SkillResponse(speech="Chalo maths shuru karte hain! Pehle 1 se 10 tak ginti sikhein!", emotion="happy")
        else:
            level = context.get("streak_count", 0)
            table_num = min(2 + level, 20)
            await tool_context.teach_maths_tables(number=table_num)
            return SkillResponse(speech=f"Chalo {table_num} ka pahada sikhte hain!", emotion="curious")

    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        text = user_input.lower()
        nums = re.findall(r"\b(\d{1,3})\b", text)

        if any(k in text for k in ["pahada", "table", "pahada sikhao"]):
            num = int(nums[0]) if nums else 2
            await tool_context.teach_maths_tables(number=num)
            return SkillResponse(speech=f"{num} ka pahada screen par aa gaya hai!", emotion="happy")

        if any(k in text for k in ["ginti", "counting", "count", "1 to", "1 se"]):
            start = int(nums[0]) if nums else 1
            await tool_context.teach_counting_1_to_100(start_num=start, count=10)
            return SkillResponse(speech=f"{start} se ginti sikhte hain!", emotion="happy")

        # Default: show next table
        num = int(nums[0]) if nums else 2
        await tool_context.teach_maths_tables(number=num)
        return SkillResponse(speech=f"Dekho {num} ka pahada!", emotion="curious")
