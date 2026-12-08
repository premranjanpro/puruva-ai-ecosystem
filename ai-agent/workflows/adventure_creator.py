"""
workflows/adventure_creator.py - AI Adventure Creator & Manifest Validator.

Allows authoring complete, structured 3D adventures (story chapters, characters,
environment, audio cues, puzzles, learning objectives, and verified asset audit)
without letting the LLM emit raw GDScript.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any, Dict, List, Optional

from pydantic import BaseModel, Field


class ChapterSpec(BaseModel):
    id: str
    title: str
    opening_dialogue: str
    objectives: List[str] = Field(default_factory=list)
    puzzle_ids: List[str] = Field(default_factory=list)
    music_cue: str = "jungle_exploration"
    hints: List[str] = Field(default_factory=list)
    next_chapter: str = ""


class WorldSpec(BaseModel):
    environment: str = "tropical_jungle"
    weather: str = "sunny"
    time: str = "morning"
    scene: str = "res://scenes/JungleMystery.tscn"
    ambient_sound: str = "forest_morning"


class AdventureManifest(BaseModel):
    schema_version: str = "1.0"
    adventure_id: str
    title: str
    title_hi: str = ""
    age_group: str = "5-8"
    languages: List[str] = Field(default_factory=lambda: ["hindi", "hinglish", "english"])
    difficulty: str = "adaptive"
    world: WorldSpec
    characters: List[Dict[str, Any]] = Field(default_factory=list)
    audio: Dict[str, str] = Field(default_factory=dict)
    story: Dict[str, List[ChapterSpec]]


def load_adventure_manifest(adventure_id: str, repo_root: Optional[Path] = None) -> Optional[AdventureManifest]:
    """Load and validate an adventure manifest JSON from godot/content/adventures/."""
    root = repo_root or Path(__file__).resolve().parents[2]
    canonical = adventure_id.replace("_01", "")
    manifest_path = root / "godot" / "content" / "adventures" / canonical / "manifest.json"
    if not manifest_path.exists():
        return None
    raw = json.loads(manifest_path.read_text(encoding="utf-8"))
    return AdventureManifest.model_validate(raw)


def audit_manifest_assets(manifest: AdventureManifest, repo_root: Optional[Path] = None) -> Dict[str, List[str]]:
    """Verify which res:// assets referenced in the manifest actually exist vs are missing."""
    root = repo_root or Path(__file__).resolve().parents[2]
    godot_dir = root / "godot"
    present: List[str] = []
    missing: List[str] = []

    candidates = [manifest.world.scene]
    for ch in manifest.characters:
        asset = ch.get("asset")
        if isinstance(asset, str) and asset.startswith("res://"):
            candidates.append(asset)

    for res_path in candidates:
        rel = res_path.replace("res://", "")
        if (godot_dir / rel).exists():
            present.append(res_path)
        else:
            missing.append(res_path)

    return {"present": present, "missing": missing}


def create_adventure_blueprint(
    adventure_id: str,
    title: str,
    age_group: str = "5-8",
    environment: str = "tropical_jungle",
    chapters: Optional[List[Dict[str, Any]]] = None,
) -> AdventureManifest:
    """Create a schema-validated adventure manifest for Adventure Creator workflows."""
    scene_map = {
        "tropical_jungle": "res://scenes/JungleMystery.tscn",
        "safari_zoo": "res://scenes/ZooAdventure.tscn",
        "outer_space": "res://scenes/SpaceAdventure.tscn",
        "kids_school": "res://scenes/SchoolAdventure.tscn",
        "city_park": "res://scenes/ParkAdventure.tscn",
    }
    default_chapters = chapters or [
        {
            "id": "chapter_01_intro",
            "title": f"Welcome to {title}",
            "opening_dialogue": f"Chalo {title} explore karte hain!",
            "objectives": ["explore_entry"],
            "puzzle_ids": ["entry_clue"],
            "music_cue": "jungle_exploration",
            "hints": ["Aas-paas ke objects par tap karo!"],
            "next_chapter": "chapter_02_finale",
        },
        {
            "id": "chapter_02_finale",
            "title": f"{title} Celebration",
            "opening_dialogue": "Shabash champ! Tumne adventure jeet liya!",
            "objectives": ["complete_mission"],
            "puzzle_ids": [],
            "music_cue": "victory",
            "hints": [],
            "next_chapter": "",
        },
    ]
    return AdventureManifest(
        adventure_id=adventure_id,
        title=title,
        age_group=age_group,
        world=WorldSpec(
            environment=environment,
            scene=scene_map.get(environment, "res://scenes/AdventureWorld.tscn"),
        ),
        characters=[
            {"id": "puruva", "role": "guide", "animations": ["puruva_idle", "puruva_walk", "puruva_talk", "puruva_celebrate"]},
        ],
        audio={"background_music": "jungle_exploration", "victory": "victory"},
        story={"chapters": [ChapterSpec(**c) for c in default_chapters]},
    )
