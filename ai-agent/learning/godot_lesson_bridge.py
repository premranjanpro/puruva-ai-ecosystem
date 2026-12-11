"""
learning/godot_lesson_bridge.py - Maps Godot 3D worlds to Central Learning Catalog
subjects and tags so 3D exploration triggers aligned educational lessons.
"""

from typing import Dict, Tuple

WORLD_TO_LESSON: Dict[str, Tuple[str, str]] = {
    "zoo": ("science", "animals"),
    "jungle": ("science", "animals"),
    "space": ("science", "space"),
    "school": ("math", "counting"),
    "india": ("social_science", "india"),
    "museum": ("social_science", "history"),
}


def get_lesson_filter_for_world(world_name: str) -> Tuple[str, str]:
    return WORLD_TO_LESSON.get((world_name or "").strip().lower(), ("science", "general"))
