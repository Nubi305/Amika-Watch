"""Our own rubric, checked without a judge: what makes a reply right for a Watch speaker."""
from __future__ import annotations

import json
import re

MAX_WORDS = 60  # about 20 seconds of speech
_MARKDOWN = re.compile(r"(\*\*|__|`|^\s*[-*•]\s|^\s*\d+\.\s|^#+\s|\[[^\]]+\]\([^)]+\))", re.M)
_UNSPEAKABLE = re.compile(r"[\U0001F000-\U0001FFFF☀-➿]|https?://|[<>{}\[\]|\\^~]")


def problems(reply: str) -> list[str]:
    out = []
    if not reply.strip():
        out.append("empty")
    if len(reply.split()) > MAX_WORDS:
        out.append("not short")
    if _MARKDOWN.search(reply):
        out.append("markdown")
    if _UNSPEAKABLE.search(reply):
        out.append("not speakable")
    return out


_JSON = re.compile(r"\{.*\}", re.S)


def parse_json(text: str):
    """The JSON object in a judge's answer (models wrap it in prose or ```json fences)."""
    match = _JSON.search(text)
    if not match:
        raise ValueError("no JSON object")
    return json.loads(match.group(0))
