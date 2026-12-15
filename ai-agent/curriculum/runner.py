"""Sequential Curriculum Runner for ABC (26), Varnamala (52), and Counting (1-20+)."""
from dataclasses import dataclass, field
from typing import List, Dict, Any
import random


@dataclass
class CurriculumState:
    curriculum_type: str  # "alphabet" | "varnamala" | "vyanjan" | "counting"
    items: List[Dict[str, Any]] = field(default_factory=list)
    current_index: int = 0
    stage: int = 1  # 1=Letter, 2=Picture Recall, 3=Spelling Mastery
    taught_items: List[Dict[str, Any]] = field(default_factory=list)
    quiz_pending: bool = False

    def build_stage_prompt(self, item: Dict[str, Any]) -> str:
        """Return 3-stage mastery prompt (Letter -> Picture Recall -> Spelling)."""
        letter = item.get("letter") or item.get("title_en") or item.get("title_hi") or ""
        word = item.get("word_en") or item.get("word_hi") or letter
        if self.stage == 1:
            return f"Dekho aur bolo: {letter}"
        if self.stage == 2:
            return f"{letter} se kya hota hai? Picture dekho aur bolo!"
        return f"Shabash! Ab '{word}' ki spelling bolo!"

    def next_batch(self, batch_size: int = 5) -> List[Dict[str, Any]]:
        """Return the next sequential batch of items and advance current_index."""
        if self.current_index >= len(self.items):
            self.quiz_pending = True
            return []
        end = min(self.current_index + batch_size, len(self.items))
        batch = self.items[self.current_index:end]
        self.taught_items.extend(batch)
        self.current_index = end
        if self.current_index >= len(self.items):
            self.quiz_pending = True
        return batch

    def build_quiz_questions(self, count: int = 4) -> List[Dict[str, Any]]:
        """Sample 2-5 quiz questions from taught_items."""
        pool = self.taught_items or self.items
        if not pool:
            return []
        k = max(2, min(5, count, len(pool)))
        sampled = random.sample(pool, k)
        questions = []
        for item in sampled:
            label = item.get("title_en") or item.get("title_hi") or str(item.get("id", ""))
            questions.append({
                "id": item.get("id"),
                "prompt": f"Batao yeh kya hai: {label}?",
                "answer": label,
                "emoji": item.get("emoji", "⭐"),
            })
        return questions
