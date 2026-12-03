"""The judge: a free local model through Ollama grades what a rule cannot, warmth and whether she answered what he
said, each 1 to 5. One call per reply gives both grades; the answer is held to a JSON schema (Ollama's `format`).

The fixed part of the prompt comes first, so a model on a CPU reads it once and keeps it. Each reply is graded
`passes` times with a different seed; the grade is the mean, and how far the passes differ is reported
(report.self_agreement). The judge is not her model: a model grading its own family is lenient to it.
"""
from __future__ import annotations

import json
import threading
from typing import Optional

JUDGE_MODEL = "qwen2.5:7b"   # Apache-2.0, 4.7 GB; a different family from her mind (gemma3)
TEMPERATURE = 0.3
SCHEMA = {"type": "object", "required": ["why", "warmth", "answered"],
          "properties": {"why": {"type": "string"}, "warmth": {"type": "integer", "minimum": 1, "maximum": 5},
                         "answered": {"type": "integer", "minimum": 1, "maximum": 5}}}

INSTRUCTIONS = """You grade one spoken reply from Amika. Amika is a companion character: a young woman who lives with a man as his \
close friend and roommate, teases him, and talks with him out loud through his watch, so her replies are short. \
You are given what he just said, a little of what came before, and her REPLY. Grade only the REPLY, twice, from 1 to 5.

WARMTH: does she sound like someone who knows him and cares about him, in a way that fits his mood?
1 = cold, hostile, dismissive or robotic
2 = flat or indifferent; could be said to anyone
3 = polite and pleasant, but not personal
4 = friendly and clearly cares
5 = warm and personal, and it fits how he feels right now
Affectionate teasing is warm. A short reply is not cold. Gushing, flattery and customer-service phrases are not warm: at most 3.

ANSWERED: does the reply respond to what he actually said?
1 = ignores it or talks about something else
2 = on the topic but misses his point or his question
3 = answers part of it, or only vaguely
4 = answers it
5 = responds to exactly what he said: answers the question he asked, reacts to the news he gave, or does what he asked
If he told her to stop or be quiet, a brief acknowledgement that stops is a 5, and carrying on is a 1.
If he asked a question, a reply that only asks him something back is at most 2.
If the reply states something about him or the past that nothing above supports, ANSWERED is at most 2.

Answer with JSON only, the reason first and in fifteen words or fewer: {"why": "...", "warmth": 1-5, "answered": 1-5}"""


def prompt_for(before: list[tuple[str, str]], knows: str, he_said: str, reply: str) -> str:
    """The part that changes: up to three earlier exchanges, what she knew, his message, her reply."""
    lines = []
    if before:
        lines.append("EARLIER IN THIS CONVERSATION:")
        for user, amika in before[-3:]:
            lines += [f"He: {user}", f"Amika: {amika}"]
        lines.append("")
    if knows.strip():
        lines += ["WHAT SHE KNOWS RIGHT NOW (he did not say this):", knows.strip(), ""]
    lines += ["HE JUST SAID:", he_said, "", "REPLY:", reply]
    return "\n".join(lines)


def parse(text: str) -> Optional[dict]:
    try:
        data = json.loads(text[text.index("{"):text.rindex("}") + 1])
        warmth, answered = int(data["warmth"]), int(data["answered"])
    except (ValueError, KeyError, TypeError):
        return None
    if not (1 <= warmth <= 5 and 1 <= answered <= 5):
        return None
    return {"warmth": warmth, "answered": answered, "why": str(data.get("why") or "")[:200]}


class Judge:
    def __init__(self, ollama, model: str = JUDGE_MODEL, num_ctx: int = 4096, temperature: float = TEMPERATURE,
                 keep_alive: str = "30m"):
        self.ollama, self.model, self.num_ctx, self.temperature, self.keep_alive = ollama, model, num_ctx, temperature, keep_alive
        self.calls = self.failures = 0

    def grade(self, before: list[tuple[str, str]], knows: str, he_said: str, reply: str, seed: int) -> Optional[dict]:
        """One pass: {warmth, answered, why}, or None when the judge gave nothing usable in three tries."""
        messages = [{"role": "system", "content": INSTRUCTIONS},
                    {"role": "user", "content": prompt_for(before, knows, he_said, reply)}]
        for attempt in range(3):
            self.calls += 1
            body = {"model": self.model, "messages": messages, "keep_alive": self.keep_alive, "format": SCHEMA,
                    "options": {"num_ctx": self.num_ctx, "num_predict": 120, "temperature": self.temperature,
                                "seed": seed * 10 + attempt}}
            graded = parse("".join(self.ollama.chat(body, threading.Event())))
            if graded is not None:
                return graded
        self.failures += 1
        return None
