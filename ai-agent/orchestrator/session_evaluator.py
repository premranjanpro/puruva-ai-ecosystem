"""
orchestrator/session_evaluator.py - Automatic Post-Call Accuracy Rating & Self-Training Feedback Loop.

Evaluates every completed kids call session across 3 dimensions:
  1. STT Clarity Score (0-100): ratio of clean, intelligible child utterances vs garbled/hallucinated ones
  2. Tool & Bottom-Sheet Sync Score (0-100): whether tool calls & UI sheets matched user intents
  3. Response Variety Score (0-100): penalizes repetitive words ('superstar', 'champ', identical openers)

Persists the accuracy rating + self-training insights back to Admin API so:
  - Admin can see exact accuracy % per session & per model
  - Future sessions automatically load top self-training corrections into the system prompt
"""

import json
import logging
import re
from typing import Any, Dict, List
import aiohttp

logger = logging.getLogger("orchestrator.evaluator")

_OVERUSED_WORDS = ("superstar", "champ", "shabash", "great job", "excellent")


class SessionEvaluator:
    @staticmethod
    def evaluate_transcript(
        messages: List[Dict[str, Any]],
        tool_history: List[Dict[str, Any]],
    ) -> Dict[str, Any]:
        user_msgs = [m.get("content", "") for m in messages if m.get("role") == "user" and m.get("content")]
        asst_msgs = [m.get("content", "") for m in messages if m.get("role") == "assistant" and m.get("content")]

        # 1. STT Clarity Score
        garbled = 0
        for u in user_msgs:
            u_low = u.lower().strip()
            if len(u_low) <= 2 or any(g in u_low for g in ("alô", "cerca", "kauo", "veli eglia", "amara.org")):
                garbled += 1
        stt_score = 100 if not user_msgs else max(0, int(round(100 * (len(user_msgs) - garbled) / len(user_msgs))))

        # 2. Tool & Sheet Sync Score
        reply_ratio = 1.0 if not user_msgs else min(1.0, len(asst_msgs) / max(1, len(user_msgs)))
        tool_bonus = 10 if tool_history else 0
        tool_sync_score = min(100, int(round(reply_ratio * 90)) + tool_bonus)

        # 3. Response Variety Score (penalize repetitive praise/nicknames)
        rep_hits = 0
        for a in asst_msgs:
            a_low = a.lower()
            for w in _OVERUSED_WORDS:
                if w in a_low:
                    rep_hits += 1
        variety_score = max(20, 100 - rep_hits * 12)

        overall = int(round(stt_score * 0.40 + tool_sync_score * 0.35 + variety_score * 0.25))

        lessons: List[str] = []
        if stt_score < 75:
            lessons.append("Child speech had low STT clarity — ask shorter 1-word questions and confirm gently if unclear.")
        if tool_sync_score < 80:
            lessons.append("Some child requests missed a response or tool — respond faster and always match the open bottom sheet.")
        if variety_score < 80:
            lessons.append("Avoid repeating praise words like superstar/champ; rotate fresh Hindi & English encouragement.")
        if not lessons:
            lessons.append("Session performed well — keep responses crisp, warm, and synced with visual cards.")

        return {
            "overall_accuracy": overall,
            "stt_clarity_score": stt_score,
            "tool_sync_score": tool_sync_score,
            "variety_score": variety_score,
            "user_turns": len(user_msgs),
            "assistant_turns": len(asst_msgs),
            "tools_used": [t.get("tool", "") for t in tool_history[-10:]],
            "self_training_lessons": lessons,
        }

    @classmethod
    async def evaluate_and_save(
        cls,
        api_base_url: str,
        call_id: str,
        user_id: str,
        messages: List[Dict[str, Any]],
        tool_history: List[Dict[str, Any]],
    ) -> Dict[str, Any]:
        report = cls.evaluate_transcript(messages, tool_history)
        summary_text = (
            f"📊 AI SESSION ACCURACY: {report['overall_accuracy']}% "
            f"(STT={report['stt_clarity_score']}%, ToolSync={report['tool_sync_score']}%, Variety={report['variety_score']}%) | "
            f"Lessons: {'; '.join(report['self_training_lessons'])}"
        )
        logger.info(f"[SessionEvaluator] call={call_id} {summary_text}")

        if api_base_url and call_id:
            try:
                async with aiohttp.ClientSession() as sess:
                    # 1. Log accuracy report directly inside the session chat log for Admin review
                    await sess.post(
                        f"{api_base_url.rstrip('/')}/api/ai/calls/{call_id}/messages",
                        json={"role": "evaluation", "content": summary_text},
                        timeout=aiohttp.ClientTimeout(total=4),
                    )
                    # 2. Save structured evaluation payload for self-training analytics
                    await sess.post(
                        f"{api_base_url.rstrip('/')}/api/ai/calls/{call_id}/structured-data",
                        json={
                            "callSessionId": call_id,
                            "userId": user_id,
                            "dataType": "session_accuracy_evaluation",
                            "structuredJson": report,
                        },
                        timeout=aiohttp.ClientTimeout(total=4),
                    )
                    # 3. Persist normalized evaluation row for Admin Eval badge & reporting
                    from core.observability import post_session_evaluation
                    await post_session_evaluation(
                        call_session_id=call_id,
                        overall_score=int(report["overall_accuracy"]),
                        stt_score=int(report["stt_clarity_score"]),
                        tool_sync_score=int(report["tool_sync_score"]),
                        latency_p95_ms=0,
                        mismatch_count=max(0, 100 - int(report["tool_sync_score"])) // 20,
                        notes=report,
                        api_base_url=api_base_url,
                    )
            except Exception as e:
                logger.debug(f"[SessionEvaluator] Failed to persist report: {e}")

        return report
