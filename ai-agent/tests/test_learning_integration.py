import asyncio
import json
import logging
import sys
import os
from unittest.mock import AsyncMock, MagicMock, patch

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from mcp_server.kids_content_client import KidsContentClient
from mcp_server import puruva_mcp


def test_sync_ingests_learning_catalog_items():
    client = KidsContentClient()
    payload = {
        "up_to_date": False,
        "version": "v_test_1",
        "questions": [{"id": "q1", "title": "Legacy Q", "age_min": 4, "age_max": 8}],
        "puzzles": [],
        "stories": [],
        "alphabets": [],
        "varnamala": [],
        "counting": [],
        "learning_catalog_items": [
            {"id": "lc_1", "content_type": "quiz", "title": "Canonical Quiz", "age_min": 5, "age_max": 9},
            {"id": "lc_2", "content_type": "story", "title": "Canonical Story", "age_min": 5, "age_max": 9},
        ],
    }

    mock_resp = AsyncMock()
    mock_resp.status = 200
    mock_resp.json = AsyncMock(return_value=payload)
    mock_resp.__aenter__ = AsyncMock(return_value=mock_resp)
    mock_resp.__aexit__ = AsyncMock(return_value=False)

    mock_session = AsyncMock()
    mock_session.get = MagicMock(return_value=mock_resp)
    mock_session.__aenter__ = AsyncMock(return_value=mock_session)
    mock_session.__aexit__ = AsyncMock(return_value=False)

    with patch("aiohttp.ClientSession", return_value=mock_session):
        ok = asyncio.run(client.ensure_synced(force=True))

    assert ok is True
    assert client._version == "v_test_1"
    assert any(q["id"] == "lc_1" and q.get("source") == "api" for q in client._questions)
    assert any(s["id"] == "lc_2" and s.get("source") == "api" for s in client._stories)


def test_offline_fallback_logs_warning(caplog):
    client = KidsContentClient()
    with patch("aiohttp.ClientSession", side_effect=RuntimeError("API down")):
        with caplog.at_level(logging.WARNING):
            ok = asyncio.run(client.ensure_synced(force=True))
    assert ok is False
    assert any("API unreachable; using fallback/cached content" in rec.message for rec in caplog.records)


def test_mcp_submit_and_recommend_and_concerns():
    with patch.object(KidsContentClient, "submit_answer", new=AsyncMock(return_value={"success": True, "stars_earned": 5, "duplicate_prevented": False})), \
         patch.object(KidsContentClient, "recommend_next_activity", new=AsyncMock(return_value={"id": "lc_next", "title": "Next Lesson"})), \
         patch.object(KidsContentClient, "get_kids_concerns", new=AsyncMock(return_value=[{"id": "c1", "status": "open"}])), \
         patch.object(KidsContentClient, "register_kids_concern", new=AsyncMock(return_value={"success": True, "id": "c2", "status": "open"})):

        res_submit = json.loads(asyncio.run(puruva_mcp.submit_kids_answer("u1", "lc_1", "4", True)))
        assert res_submit["success"] is True
        assert res_submit["stars_earned"] == 5

        res_rec = json.loads(asyncio.run(puruva_mcp.recommend_next_activity(user_id="u1", age=6)))
        assert res_rec["id"] == "lc_next"

        res_concerns = json.loads(asyncio.run(puruva_mcp.get_kids_concerns("u1")))
        assert len(res_concerns["concerns"]) == 1

        res_reg = json.loads(asyncio.run(puruva_mcp.register_kids_concern("u1", "Need help with audio", "call")))
        assert res_reg["success"] is True
        assert res_reg["status"] == "open"
