"""The router's parity fixture (D-66002): what the app's port (AmikaCore HandsRouter) must give byte for byte, written
from the bench's own functions: the prompts, the shortlist and its grammar, the words read as theirs, one-edit typos,
and the tool name's confidence. Made-up lines only (D-009).

    amika-watch-bridge/.venv/bin/python evals/real_tasks/router_fixture.py      (rewrites router_fixture.json)

test_router.py fails when the file is not what this writes; AmikaCore's HandsRouterTests read it.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import router_score as rs  # noqa: E402
import run_router as rr  # noqa: E402

OUT = HERE / "router_fixture.json"

LINES = [
    ("set a timer for ten minutes", ""), ("cancel my seven am alarm", ""), ("will it snow on friday", ""),
    ("add oat milk and eggs to the shopping list", ""), ("how did i sleep", ""), ("i love that song", ""),
    ("my day was long and boring", ""), ("text sam i'm on my way", ""), ("what is the capital of peru", ""),
    ("for twenty minutes", ""), ("for the kids", "asked what is missing for reminder"),
    ("could you time 6 minutes for me", ""), ("is there anywhere close for a coffee", ""),
    ("anything wednesday afternoon?", ""), ("make it fifteen instead", "started a 10 minute timer"),
    ("wake me up at 6:30", ""), ("remind me to call the bank at 4pm", ""), ("take bread off the list", ""),
    ("what's left on the timer", ""), ("run my gym shortcut", ""), ("did my landlord reply to my email", ""),
    ("skip this song", ""), ("how far is the station", ""), ("clear the grocery list", ""),
    ("Is it going to be cold tomorrow morning", ""), ("delete all my reminders", ""), ("what's my heart rate", ""),
]
STATES = [[], ["1. timer 10 minutes pasta", "2. alarm 2026-12-02 07:00 gym", "3. reminder 2026-12-01 16:00 call the bank"]]
WORDS = ["Remind me tmrw at 7", "set a timer for ten minutes", "Café’s open", "forty-five mins", "I'd like half an hour"]
NEAR = [("tomorrow", "tomorow"), ("milk", "mlik"), ("bread", "breads"), ("cat", "cats"), ("cat", "car"),
        ("coffee", "toffee"), ("pasta", "pastas"), ("alarm", "alarms"), ("eggs", "egg"), ("gym", "jim")]
TOKENS = [
    [("{\"", 0.9), ("calls", 0.99), ("\":", 1.0), (" [{\"", 0.95), ("tool", 1.0), ("\":", 1.0), (" \"", 0.97),
     ("tim", 0.8), ("er", 0.9), ("\",", 1.0), (" \"", 1.0), ("args", 1.0), ("\":", 1.0), (" {\"", 1.0),
     ("duration", 0.7), ("\":", 1.0), (" \"", 1.0), ("ten", 0.6), (" minutes", 0.9), ("\"}}", 1.0), ("]}", 1.0)],
    [("{\"calls\": [{\"tool\": \"", 0.5), ("intent", 0.6), ("_unclear", 0.9), ("\", \"args\": {\"reason\": \"", 1.0),
     ("incomplete", 0.4), ("\", \"tool\": \"", 1.0), ("timer", 0.3), ("\"}}, {\"tool\": \"", 0.8), ("alarm", 0.7),
     ("\", \"args\": {}}]}", 1.0)],
]


def build() -> dict:
    lines = []
    for line, asked in LINES:
        only = rr.shortlist(line, asked)
        lines.append({"said": line, "asked": asked, "shortlist": only, "grammar": rr.gbnf(only)})
    conf = []
    for toks in TOKENS:
        probs = [{"token": t, "logprob": math.log(p)} for t, p in toks]
        text = "".join(t for t, _ in toks)
        conf.append({"tokens": [[t, p] for t, p in toks], "text": text,
                     "confidences": [round(c, 9) for c in rr.confidences(text, probs)]})
    return {
        "system": [{"state": s, "prompt": rr.system_prompt("v3", s)} for s in STATES],
        "request": rr.REQUEST_PROMPT,
        "lines": lines,
        "words": [{"said": w, "words": rs.words(w)} for w in WORDS],
        "near": [{"a": a, "b": b, "near": rs.near(a, b)} for a, b in NEAR],
        "confidences": conf,
    }


def text() -> str:
    return json.dumps(build(), indent=1, sort_keys=True) + "\n"


if __name__ == "__main__":
    OUT.write_text(text(), encoding="utf-8")
    print(f"-> {OUT.name}")
