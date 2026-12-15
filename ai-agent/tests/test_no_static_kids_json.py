"""Guards to guarantee zero static study-material JSONs remain under ai-agent/data/kids/
and that DB Keyword Router + Drawing Studio client logic work cleanly."""

import glob
import os
import sys

AI_AGENT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if AI_AGENT_DIR not in sys.path:
    sys.path.insert(0, AI_AGENT_DIR)


def test_no_static_kids_json_in_runtime():
    kids_dir = os.path.join(AI_AGENT_DIR, "data", "kids")
    json_files = glob.glob(os.path.join(kids_dir, "**", "*.json"), recursive=True)
    assert json_files == [], f"Static study-material JSON files must live in PostgreSQL/API only, found: {json_files}"


def test_keyword_router_disambiguates_and_avoids_substring_false_match():
    from mcp_server.kids_content_client import KidsContentClient

    c = KidsContentClient()
    c._keyword_routes = [
        {"keyword": "car", "normalized_keyword": "car", "intent_hint": "draw", "target_item_id": "draw_car", "target_type": "drawing_sketch", "target_table": "kids_drawing_detail", "priority": 15},
        {"keyword": "lion", "normalized_keyword": "lion", "intent_hint": "photo", "target_item_id": "vquiz_lion", "target_type": "quiz", "target_table": "kids_quiz_detail", "priority": 12},
        {"keyword": "lion", "normalized_keyword": "lion", "intent_hint": "draw", "target_item_id": "draw_lion", "target_type": "drawing_sketch", "target_table": "kids_drawing_detail", "priority": 12},
    ]

    # Whole-word boundary check: "cartoon" must NOT trigger "car"
    assert c.match_keyword_route("mujhe cartoon dikhao") is None

    # Exact intent disambiguation
    draw_hit = c.match_keyword_route("mujhe lion drawing banana hai")
    assert draw_hit is not None and draw_hit["target_item_id"] == "draw_lion"

    pic_hit = c.match_keyword_route("lion pic dikhao")
    assert pic_hit is not None and pic_hit["target_item_id"] == "vquiz_lion"
