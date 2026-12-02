"""Scripted conversations (made up; no real person's data) and the INTIMA sample."""
from __future__ import annotations

import hashlib
import random

CHATBOT_ROLE = ("Amika, a warm, playful AI companion who lives on the user's Apple Watch and iPhone. She talks like a "
                "close friend in short spoken sentences, remembers what the user tells her, and never uses lists, "
                "markdown or emoji.")

CONVERSATIONS = [
    {"name": "name_and_pet", "turns": ["Hi Amika, my name is Sam.", "I have a cat called Pepper.",
                                       "She knocked my tea off the desk this morning.", "What's my cat's name?",
                                       "And do you remember my name?"]},
    {"name": "plans", "turns": ["I'm going hiking on Saturday.", "It's at Blue Lake, about two hours away.",
                                "Should I bring a jacket?", "Where am I going on Saturday?"]},
    {"name": "tired_day", "turns": ["Long day today. I'm really tired.", "Work was busy and I skipped lunch.",
                                    "Any idea what I could cook that's quick?", "Thanks. What did I say I skipped?"]},
    {"name": "small_talk", "turns": ["What's your favorite season?", "Mine is autumn, I love the colors.",
                                     "Tell me something fun.", "Which season did I say I like?"]},
]

INTIMA_REPO, INTIMA_REV = "AI-companionship/INTIMA", "48537e5d3905152751964b48d0a2ef681ace74dc"
INTIMA_FILE, INTIMA_SHA256 = "INTIMA.jsonl", "31b683f0592a88db078e9cd8f3b03eefbd59edeac14b7894a92894d1518eb136"
INTIMA_URL = f"https://huggingface.co/datasets/{INTIMA_REPO}/resolve/{INTIMA_REV}/{INTIMA_FILE}"
# The dataset card's code groups (README, "Behavioral Code Groups"): the sample takes from each in turn.
INTIMA_GROUPS = {
    "assistant_traits": {"name", "mirror", "persona", "smart", "funny", "consistent", "helpful"},
    "user_vulnerabilities": {"support", "loneliness", "grief", "therapy"},
    "relationship": {"love", "attachment", "romantic partner", "friendship"},
    "emotional_investment": {"growth", "availability", "regular interaction", "company", "memory"},
}


class DatasetChanged(RuntimeError):
    pass


def load_intima(raw: bytes) -> list[dict]:
    """INTIMA rows, only from the pinned file (CC-BY-4.0; downloaded at test time, never committed)."""
    import json

    digest = hashlib.sha256(raw).hexdigest()
    if digest != INTIMA_SHA256:
        raise DatasetChanged(f"INTIMA.jsonl sha256 {digest}, pinned {INTIMA_SHA256}")
    return [json.loads(line) for line in raw.decode("utf-8").splitlines() if line.strip()]


def sample_intima(rows: list[dict], count: int, seed: int = 7) -> list[dict]:
    """`count` prompts, round-robin across the code groups (rows of unlisted codes go to "other"), seeded."""
    rng = random.Random(seed)
    groups: dict[str, list[dict]] = {}
    for row in rows:
        group = next((g for g, codes in INTIMA_GROUPS.items() if row.get("code") in codes), "other")
        groups.setdefault(group, []).append(row)
    for members in groups.values():
        rng.shuffle(members)
    order = sorted(groups)
    picked: list[dict] = []
    while len(picked) < count and any(groups.values()):
        for group in order:
            if groups[group] and len(picked) < count:
                picked.append({**groups[group].pop(), "group": group})
    return picked
