"""
orchestrator/study_packs.py - Data-driven, extensible StudyPackRegistry.
Supports Alphabets, Varnamala (Swar & Vyanjan), Maths, Tables, and custom packs
without hardcoding subject logic in the LangGraph orchestrator.
"""

from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional


@dataclass(frozen=True)
class StudyItem:
    prompt: str
    expected_keywords: List[str]
    hint: str
    explanation: str
    activity_type: str = "simple_question"
    media_payload: Optional[Dict[str, Any]] = None


@dataclass(frozen=True)
class StudyPack:
    topic_id: str
    title: str
    language: str
    items: List[StudyItem] = field(default_factory=list)
    min_group_size: int = 2
    default_group_size: int = 5
    max_group_size: int = 10


class StudyPackRegistry:
    """Decoupled registry for curriculum study packs."""

    def __init__(self, packs: Optional[Dict[str, StudyPack]] = None):
        self._packs: Dict[str, StudyPack] = packs if packs is not None else _default_packs()

    def get(self, topic_id: str) -> Optional[StudyPack]:
        return self._packs.get(topic_id.lower().strip())

    def register(self, pack: StudyPack) -> None:
        self._packs[pack.topic_id.lower().strip()] = pack

    def list_topics(self) -> List[str]:
        return list(self._packs.keys())

    def resolve_topic(self, text: str) -> Optional[str]:
        """Match user utterance to a registered topic_id."""
        low = text.lower()
        aliases = {
            "alphabet": "alphabets",
            "abcd": "alphabets",
            "a b c": "alphabets",
            "vyanjan": "vyanjan",
            "varnamala": "vyanjan",
            "क ख ग": "vyanjan",
            "swar": "swar",
            "अ आ इ": "swar",
            "math": "maths_counting",
            "counting": "maths_counting",
            "ginti": "maths_counting",
            "table": "table_2",
            "pahada": "table_2",
        }
        for key, tid in aliases.items():
            if key in low and tid in self._packs:
                return tid
        for tid in self._packs:
            if tid in low:
                return tid
        return None


def _default_packs() -> Dict[str, StudyPack]:
    alphabets = StudyPack(
        topic_id="alphabets",
        title="English Alphabets (A-Z)",
        language="en",
        items=[
            StudyItem("A for Apple! Can you say A?", ["a", "apple"], "It starts with 'Aaa', like Apple!", "A is for Apple."),
            StudyItem("B for Ball! Say B!", ["b", "ball"], "Think of a round Ball — B!", "B is for Ball."),
            StudyItem("C for Cat! Say C!", ["c", "cat"], "Meow! Cat starts with C!", "C is for Cat."),
            StudyItem("D for Dog! Say D!", ["d", "dog"], "Woof! Dog starts with D!", "D is for Dog."),
            StudyItem("E for Elephant! Say E!", ["e", "elephant"], "Big ears! Elephant starts with E!", "E is for Elephant."),
            StudyItem("F for Fish! Say F!", ["f", "fish"], "Swims in water — Fish starts with F!", "F is for Fish."),
            StudyItem("G for Grapes! Say G!", ["g", "grapes"], "Yummy green Grapes start with G!", "G is for Grapes."),
            StudyItem("H for Hat! Say H!", ["h", "hat"], "Wear it on your head — Hat starts with H!", "H is for Hat."),
            StudyItem("I for Ice Cream! Say I!", ["i", "ice"], "Cold and sweet Ice Cream starts with I!", "I is for Ice Cream."),
            StudyItem("J for Jug! Say J!", ["j", "jug"], "Holds water — Jug starts with J!", "J is for Jug."),
        ],
    )

    vyanjan = StudyPack(
        topic_id="vyanjan",
        title="Hindi Vyanjan (क-ज्ञ)",
        language="hi",
        items=[
            StudyItem("क से कबूतर! बोलो क?", ["क", "ka", "kabootar"], "उड़ने वाला पक्षी — क से कबूतर!", "क से कबूतर।"),
            StudyItem("ख से खरगोश! बोलो ख?", ["ख", "kha", "khargosh"], "तेज़ दौड़ने वाला — ख से खरगोश!", "ख से खरगोश।"),
            StudyItem("ग से गमला! बोलो ग?", ["ग", "ga", "gamla"], "जिसमें फूल लगाते हैं — ग से गमला!", "ग से गमला।"),
            StudyItem("घ से घर! बोलो घ?", ["घ", "gha", "ghar"], "जहाँ हम रहते हैं — घ से घर!", "घ से घर।"),
            StudyItem("ङ खाली! बोलो ङ?", ["ङ", "nga", "khali"], "यह क वर्ग का पाँचवाँ अक्षर है — ङ!", "ङ खाली।"),
            StudyItem("च से चम्मच! बोलो च?", ["च", "cha", "chammach"], "जिससे खाना खाते हैं — च से चम्मच!", "च से चम्मच।"),
            StudyItem("छ से छतरी! बोलो छ?", ["छ", "chha", "chhatri"], "बारिश में काम आती है — छ से छतरी!", "छ से छतरी।"),
        ],
    )

    swar = StudyPack(
        topic_id="swar",
        title="Hindi Swar (अ-अः)",
        language="hi",
        items=[
            StudyItem("अ से अनार! बोलो अ?", ["अ", "a", "anar"], "लाल दाने वाला फल — अ से अनार!", "अ से अनार।"),
            StudyItem("आ से आम! बोलो आ?", ["आ", "aa", "aam"], "फलों का राजा — आ से आम!", "आ से आम।"),
            StudyItem("इ से इमली! बोलो इ?", ["इ", "i", "imli"], "खट्टी-मीठी — इ से इमली!", "इ से इमली।"),
            StudyItem("ई से ईख! बोलो ई?", ["ई", "ee", "eekh"], "मीठा गन्ना — ई से ईख!", "ई से ईख।"),
            StudyItem("उ से उल्लू! बोलो उ?", ["उ", "u", "ullu"], "रात को जागता है — उ से उल्लू!", "उ से उल्लू।"),
        ],
    )

    maths = StudyPack(
        topic_id="maths_counting",
        title="Maths Counting & Numbers",
        language="en",
        items=[
            StudyItem("What comes after 1?", ["2", "two", "do"], "Count: 1, then ...?", "2 comes after 1."),
            StudyItem("What is 2 + 1?", ["3", "three", "teen"], "Hold up 2 fingers and add 1 more!", "2 + 1 = 3."),
            StudyItem("What comes after 4?", ["5", "five", "paanch"], "Count: 3, 4, ...?", "5 comes after 4."),
            StudyItem("What is 3 + 2?", ["5", "five", "paanch"], "3 fingers plus 2 fingers!", "3 + 2 = 5."),
            StudyItem("What is 5 + 1?", ["6", "six", "chhah"], "One more than 5!", "5 + 1 = 6."),
        ],
    )

    table_2 = StudyPack(
        topic_id="table_2",
        title="Table of 2 (2 का पहाड़ा)",
        language="en",
        items=[
            StudyItem("2 times 1 is how much?", ["2", "two"], "Any number times 1 is the same number!", "2 × 1 = 2."),
            StudyItem("2 times 2 is how much?", ["4", "four"], "Add 2 + 2!", "2 × 2 = 4."),
            StudyItem("2 times 3 is how much?", ["6", "six"], "Add 4 + 2!", "2 × 3 = 6."),
            StudyItem("2 times 4 is how much?", ["8", "eight"], "Add 6 + 2!", "2 × 4 = 8."),
            StudyItem("2 times 5 is how much?", ["10", "ten"], "Add 8 + 2!", "2 × 5 = 10."),
        ],
    )

    return {
        "alphabets": alphabets,
        "vyanjan": vyanjan,
        "swar": swar,
        "maths_counting": maths,
        "table_2": table_2,
    }
