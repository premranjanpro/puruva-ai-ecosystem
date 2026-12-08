import sys
from pathlib import Path

from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from text_chat_server import app
from workflows.adventure_creator import (
    audit_manifest_assets,
    create_adventure_blueprint,
    load_adventure_manifest,
)


def test_jungle_mystery_manifest_has_seven_chapters_and_valid_assets():
    manifest = load_adventure_manifest("jungle_mystery")
    assert manifest is not None
    chapters = manifest.story["chapters"]
    assert len(chapters) == 7
    assert chapters[0].id == "chapter_01_jungle_entry"
    assert chapters[-1].id == "chapter_07_celebration"

    audit = audit_manifest_assets(manifest)
    assert "res://scenes/JungleMystery.tscn" in audit["present"]
    assert "res://assets/3d/jungle/monkey.glb" in audit["present"]
    assert "res://assets/3d/jungle/elephant_calf.glb" in audit["present"]
    assert len(audit["missing"]) == 0


def test_adventure_creator_api_endpoints():
    with TestClient(app) as client:
        r1 = client.get("/adventure/jungle_mystery/manifest")
        assert r1.status_code == 200
        assert r1.json()["manifest"]["adventure_id"] == "jungle_mystery"

        r2 = client.post(
            "/adventure/create",
            json={
                "adventure_id": "dino_island",
                "title": "Dinosaur Island",
                "age_group": "6-8",
                "environment": "tropical_jungle",
            },
        )
        assert r2.status_code == 200
        body = r2.json()
        assert body["success"] is True
        assert body["manifest"]["adventure_id"] == "dino_island"
        assert "res://scenes/JungleMystery.tscn" in body["asset_audit"]["present"]


def test_all_eleven_world_manifests_and_adventure_director():
    from workflows.adventure_director import AdventureDirector

    worlds = [
        "jungle_mystery", "zoo", "school", "space", "science",
        "museum", "water_park", "india", "park", "city", "hill_station",
    ]
    for wid in worlds:
        m = load_adventure_manifest(wid)
        assert m is not None, f"Missing manifest for {wid}"
        assert len(m.story["chapters"]) >= 3
        audit = audit_manifest_assets(m)
        assert len(audit["missing"]) == 0, f"Missing assets for {wid}: {audit['missing']}"

    ctx = AdventureDirector.build_story_context("jungle_mystery", "chapter_02_missing_elephant")
    assert "Missing Baby Elephant" in ctx
    reaction = AdventureDirector.react_to_godot_event({"event": "child_stuck", "world": "jungle_mystery"}, correlation_id="cid-1")
    assert reaction["mcp_action"]["type"] == "show_hint"
    assert reaction["mcp_action"]["correlation_id"] == "cid-1"
