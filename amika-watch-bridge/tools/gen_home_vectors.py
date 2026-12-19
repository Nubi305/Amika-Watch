"""Writes the parity vectors for home asks (docs/briefs/smart-home.md item 1): what bridge/home_ask.py reads, which
AmikaCore's HomeAsk.swift must read too (HomeAskTests): its patterns, word lists and the answer for each sentence.
Run after changing either:

  python tools/gen_home_vectors.py           writes AmikaCore/Tests/AmikaCoreTests/Fixtures/home_ask_vectors.json
  python tools/gen_home_vectors.py --check   exit 1 while the file is behind the Python

Every sentence, home and device here is made up (D-009).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import home_ask  # noqa: E402

OUT = ROOT.parent / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "home_ask_vectors.json"

# Asks she takes: reads, controls, locks and doors, with leads, tails and curly apostrophes.
ASKS = [
    "is the front door locked?", "Are the doors locked", "is everything locked", "did I lock the back door",
    "is the side gate locked", "is the garage door open", "is the garage closed?",
    "what\u2019s the temperature inside?", "how warm is it in the house", "what is the thermostat set to",
    "what's the indoor temperature", "what's the temperature in the bedroom", "how cold is the nursery",
    "which lights are on?", "are any lights still on", "did I leave the lights on", "are the lights on",
    "is the kitchen light on", "is the coffee maker still on", "did I leave the hall lamp on",
    "turn off the kitchen light", "Turn the lights off in the kitchen", "lights off", "kitchen lights on",
    "switch on the coffee maker", "turn the porch light on", "Hey Amika, can you turn on the porch light please",
    "switch the lamp on in the living room", "turn off all the lights", "shut off the fan",
    "dim the desk lamp to 30%", "set the kitchen light to 40", "brighten the reading lamp to 80 percent",
    "set the bedroom to 68 degrees", "set it to 70", "set the thermostat to 21 degrees c", "make it 72 degrees",
    "turn the heat up to 72", "set the hallway thermostat to 70", "set the ac to 24 celsius", "set the fan to 3",
    "goodnight scene", "run the movie night scene", "turn on the morning scene", "activate scene Wind Down",
    "lock the front door", "lock up", "lock all the doors", "unlock the back door", "unlock everything",
    "please unlock the side gate", "open the garage", "close the garage door", "shut the gate",
    "arm the security system", "arm the alarm in night mode", "arm the security system to away", "disarm the alarm",
    "turn on the security system", "turn off the home security",
]
# Talk, and what other hands own: never a home ask.
NOT = [
    "turn off the alarm", "set the alarm to 7", "set a timer for 10 minutes", "turn off the music", "lock my phone",
    "I wish I could turn off the lights", "don't unlock the door", "the lights are too bright", "is it on",
    "is the stove on", "turn on do not disturb", "turn off wifi", "turn on low power mode", "lock in", "lock the screen",
    "open the app", "set the volume to 20", "remind me to lock the door", "what's the temperature outside",
    "the front door is locked", "my alarm went off", "turn it off", "turn off the heat", "unlock my achievement",
    "how hot is it", "what's the weather", "is the door locked or not, I keep worrying", "",
    "turn on the always-on display", "dim the screen to 20",
]


def vectors() -> dict:
    return {
        "patterns": [[name, p.pattern] for name, p in home_ask._PATTERNS],
        "not_home": sorted(home_ask.NOT_HOME),
        "all_locks": sorted(home_ask.ALL_LOCKS),
        "thermo_words": sorted(home_ask.THERMO_WORDS),
        "security": list(home_ask.SECURITY),
        "unsecures": list(home_ask.UNSECURES),
        "reads": list(home_ask.READS),
        "cases": [{"text": t, "ask": (a.as_dict() if (a := home_ask.read(t)) else None)} for t in ASKS + NOT],
    }


def main() -> int:
    text = json.dumps(vectors(), indent=1, ensure_ascii=False) + "\n"
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            print(f"{OUT} is behind bridge/home_ask.py: run python tools/gen_home_vectors.py")
            return 1
        return 0
    OUT.write_text(text, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
