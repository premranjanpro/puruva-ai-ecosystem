"""
pipeline/sentence_stream.py - Streams complete sentences from an LLM token stream
so TTS can start synthesizing on the first sentence without waiting for the full reply.
"""

import re
from typing import AsyncIterator

_SENTENCE_END_RE = re.compile(r"([.!?।]+(?:\s+|$))")


async def iter_complete_sentences(
    token_stream: AsyncIterator[str],
    max_sentences: int = 3,
) -> AsyncIterator[str]:
    buffer = ""
    emitted = 0
    async for chunk in token_stream:
        if not chunk:
            continue
        buffer += chunk
        while True:
            match = _SENTENCE_END_RE.search(buffer)
            if not match:
                break
            end_idx = match.end()
            sentence = buffer[:end_idx].strip()
            buffer = buffer[end_idx:]
            if sentence:
                yield sentence
                emitted += 1
                if max_sentences > 0 and emitted >= max_sentences:
                    return

    tail = buffer.strip()
    if tail and (max_sentences <= 0 or emitted < max_sentences):
        yield tail
