import asyncio

from orchestrator.study_graph import StudyGraph
from orchestrator.study_packs import StudyPackRegistry


def test_topic_selection_and_correct_progression():
    async def _run():
        graph = StudyGraph()
        state = await graph.ainvoke({"channel": "voice", "user_message": "Alphabets padhao"})
        assert state["active_topic"] == "alphabets"
        assert state["item_index_in_group"] == 0
        assert "A for Apple" in state["response_text"]

        # Correct answer -> advances
        state = await graph.ainvoke({**state, "user_message": "A"})
        assert state["evaluation_result"] == "correct"
        assert state["item_index_in_group"] == 1
        assert state["ui_action"] == "celebrate"

    asyncio.run(_run())


def test_wrong_answer_hint_then_advance():
    async def _run():
        graph = StudyGraph()
        state = await graph.ainvoke({"channel": "text", "user_message": "Table sunao"})
        assert state["active_topic"] == "table_2"

        # 1st wrong answer -> hint + retry
        state = await graph.ainvoke({**state, "user_message": "99"})
        assert state["evaluation_result"] == "wrong_retry"
        assert state["retry_count"] == 1
        assert state["ui_action"] == "hint"

        # 2nd wrong answer -> kindly shows answer & advances
        state = await graph.ainvoke({**state, "user_message": "88"})
        assert state["evaluation_result"] == "wrong_advance"
        assert state["item_index_in_group"] == 1

    asyncio.run(_run())


def test_adaptive_group_completion_and_topic_choice():
    async def _run():
        graph = StudyGraph()
        state = await graph.ainvoke({
            "channel": "voice",
            "user_message": "Vyanjan",
        })
        assert state["active_topic"] == "vyanjan"
        state["target_group_size"] = 2

        state = await graph.ainvoke({**state, "user_message": "क"})
        assert state["evaluation_result"] == "correct"

        state = await graph.ainvoke({**state, "user_message": "ख"})
        assert state["evaluation_result"] == "group_complete"
        assert state["awaiting_topic_choice"] is True

    asyncio.run(_run())


def test_general_qa_uses_rag_and_llm():
    async def _run():
        async def mock_rag(query: str, topic):
            return "Sun is a star."

        async def mock_llm(query: str, rag_ctx: str, channel: str):
            return f"[{channel}] {rag_ctx}"

        graph = StudyGraph(rag_fn=mock_rag, llm_fn=mock_llm)
        state = await graph.ainvoke({"channel": "text", "user_message": "What is the sun?"})
        assert state["response_text"] == "[text] Sun is a star."

    asyncio.run(_run())


def test_registry_resolves_all_core_topics():
    reg = StudyPackRegistry()
    assert reg.resolve_topic("ABCD padhao") == "alphabets"
    assert reg.resolve_topic("Vyanjan sikhao") == "vyanjan"
    assert reg.resolve_topic("Swar") == "swar"
    assert reg.resolve_topic("Maths counting") == "maths_counting"
    assert reg.resolve_topic("2 ka pahada") == "table_2"


def test_activity_handlers_and_roleplay_modes():
    from orchestrator.activity_handlers import ActivityHandlerRegistry

    ok, _ = ActivityHandlerRegistry.evaluate("yes_no", "Haan ji!", ["yes"])
    assert ok is True
    assert ActivityHandlerRegistry.ui_action_for("drawing") == "open_drawing_canvas"
    assert ActivityHandlerRegistry.ui_action_for("rhymes") == "play_rhyme"

    async def _run():
        async def mock_llm(query: str, rag_ctx: str, channel: str):
            return f"LLM:{query}"

        graph = StudyGraph(llm_fn=mock_llm)
        s1 = await graph.ainvoke({"channel": "voice", "user_message": "Aaj school mein maza aaya"})
        assert s1["ui_action"] == "school_chat"
        assert "[school_chat]" in s1["response_text"]

        s2 = await graph.ainvoke({"channel": "text", "user_message": "Chalo park mein jhoola jhoolein"})
        assert s2["ui_action"] == "park_chat"
        assert "[park_chat]" in s2["response_text"]

    asyncio.run(_run())


def test_v2_modality_cache_game_and_tools():
    async def _run():
        called_tools = []

        async def mock_cache(q: str, topic):
            return "Cached: Sun is a star!" if "the sun" in q.lower() else None

        async def mock_tool(name: str, payload: dict):
            called_tools.append((name, payload))

        graph = StudyGraph(cache_fn=mock_cache, tool_fn=mock_tool)

        # 1. Modality restriction: speak_only but user typed
        m = await graph.ainvoke({
            "channel": "text",
            "input_modality": "type",
            "required_input_mode": "speak_only",
            "user_message": "A",
        })
        assert m["ui_action"] == "modality_nudge"

        # 2. Cache hit -> 0 LLM tokens
        c = await graph.ainvoke({"channel": "text", "user_message": "What is the sun?"})
        assert c["cache_hit"] is True
        assert "Cached:" in c["response_text"]

        # 3. Game Master: shi_chal & easy_loss + MCP tool
        g1 = await graph.ainvoke({"channel": "voice", "user_message": "Game mein shi chal chali"})
        assert g1["ui_action"] == "celebrate"
        assert ("award_stars", {"stars": 3}) in called_tools

        g2 = await graph.ainvoke({"channel": "voice", "user_message": "Main game haar gaya"})
        assert g2["ui_action"] == "encourage"

        # 4. Story, Drawing, Mystery Box
        st = await graph.ainvoke({"channel": "voice", "user_message": "Kahani sunao"})
        assert st["ui_action"] == "story_card"

        dr = await graph.ainvoke({"channel": "text", "user_message": "Drawing karni hai"})
        assert dr["ui_action"] == "open_drawing_canvas"

        mb = await graph.ainvoke({"channel": "text", "user_message": "Mystery box kholo"})
        assert mb["ui_action"] == "mystery_box"

    asyncio.run(_run())


def test_per_user_rate_limit_nudge():
    from orchestrator.study_adapters import RedisRateLimiter

    async def _run():
        limiter = RedisRateLimiter(limit_per_min=2, redis_url="")
        graph = StudyGraph(rate_limit_fn=limiter.allow)

        r1 = await graph.ainvoke({"user_id": "kid_1", "channel": "text", "user_message": "Hello"})
        assert r1.get("ui_action") != "rate_limit_nudge"
        r2 = await graph.ainvoke({"user_id": "kid_1", "channel": "text", "user_message": "Tell me more"})
        assert r2.get("ui_action") != "rate_limit_nudge"
        r3 = await graph.ainvoke({"user_id": "kid_1", "channel": "text", "user_message": "Again"})
        assert r3["ui_action"] == "rate_limit_nudge"
        assert len(r3["response_text"]) > 10

        # Different user still allowed
        r_other = await graph.ainvoke({"user_id": "kid_2", "channel": "text", "user_message": "Hi"})
        assert r_other.get("ui_action") != "rate_limit_nudge"

    asyncio.run(_run())
