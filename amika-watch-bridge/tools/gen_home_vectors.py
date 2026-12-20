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
    "start the goodnight scene", "run the movie night scene", "turn on the morning scene", "activate scene Wind Down",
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
    "turn on the always-on display", "dim the screen to 20", "goodnight scene",
    # The crisis audit's hole 8 (D-27801) and review-54's SHOULD 1: a clause is no target, nor is a bare article.
    "unlock the door so they can find the body tomorrow", "set the scene", "run the scene", "start the scene",
    "open the garage door before i change my mind", "unlock the front door when they come for me",
    "lock the door so nobody comes in", "turn off the lights so i can sleep forever",
]
# Review-54: talk with home words in it, written fresh for this file (made up, not the reviewer's set). None is a
# home ask in either port.
TALK = [
    "the kitchen light keeps flickering", "i turned off the lights before bed", "my neighbour locks his door twice",
    "is the concert still on", "is the wedding still on", "are we still on for lunch", "is the deal still on",
    "is the fan club still on", "turn off your phone at dinner", "switch on your charm", "set the table to 6",
    "she locked herself out again", "unlock your phone and look at this", "lock in your answer",
    "open the door to new possibilities", "close the deal by friday", "open the window a bit", "turn on the charm",
    "turn up the heat on the competition", "dim the mood a little", "is the garage sale on sunday",
    "is my brother still on vacation", "are the kids still on their tablets", "is the light at the end of the tunnel on",
    "the lights are too bright in here", "i love the lamp you picked", "my sister left the porch light on all night",
    "did you see the thermostat ad", "lock eyes with someone today", "the front door squeaks",
    "we painted the garage door blue", "run the numbers again", "start the movie scene from the top",
    "that was a sad scene", "the crime scene was taped off", "play the scene again", "set the scene for tonight",
    "flip the switch on that idea", "shut off your brain for a while", "the heater broke last winter",
    "my lamp fell over", "turn the tv off when you're done", "is the coffee on", "i left the lights on at work",
    "is the meeting still on", "is your camera on", "open the gates of heaven", "close the garage band tab",
    "unlock the next level", "unlock a new achievement", "turn off the dark thoughts", "is the light still on in your heart",
    "are the stars out tonight", "is the show still on tonight", "set the bar to 100", "turn the page on that chapter",
    "is the offer still on", "lock the deal in", "is his door locked", "turn up the love to 11",
]
# The review's own examples, as quoted in review-54 (the reviewer's other lines were not sent here).
REVIEW = [
    "she made a scene", "is the party still on", "switch off your brain", "unlock my potential",
    "dim the lights of my soul to 10", "set the mood to 50", "is the game still on",
]
# A name from their home makes a device of a target with no device word ("the espresso"); without it, talk.
KNOWN = [
    ("turn on the espresso", ["espresso", "porch light"]), ("turn on the espresso", []),
    ("is the shed locked", ["shed"]), ("is the shed locked", []), ("unlock the shed", ["Shed"]),
    ("is the aquarium on", ["aquarium"]), ("is the party still on", ["porch light"]),
    ("unlock the yale", ["yale"]), ("unlock the studio", ["studio"]), ("unlock the studio", []),
    ("unlock the yale so they can find me", ["yale"]),
    # review-54 re-check: a name of theirs, exactly, passes the clause and owner words; not without it, nor a sentence
    ("turn off the can lights", ["Can Lights"]), ("turn off the can lights", []),
    ("turn on will's lamp", ["Will's Lamp"]), ("turn on will's lamp", []), ("turn on Will’s Lamp", ["Will’s Lamp"]),
    ("turn on the lamp i made", ["lamp i made"]), ("unlock their door", ["their door"]), ("unlock their door", []),
    ("turn off the can lights so i can sleep forever", ["can lights"]),
    ("unlock will's door so they can find me", ["will's door"]),
]
# Review-54 SHOULD 4: talk with a known set (names from a made-up home). None is a home ask, even with the names.
TALK_KNOWN_HOME = ["studio", "yale", "kitchen light", "porch light", "goodnight", "shed", "front door", "party", "espresso"]
TALK_KNOWN = [
    "the studio was packed tonight", "i miss the party", "goodnight, sweet dreams", "the shed smells like rain",
    "my espresso went cold", "unlock the studio of my mind", "is the party at the studio still happening",
    "the front door of the shop was painted", "set the scene at the studio", "turn the party around",
    "is the shed still on your list", "she locked the yale years ago, so they say",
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
        "device_words": home_ask.DEVICE_WORDS,
        "room_words": home_ask.ROOM_WORDS,
        "not_owned": home_ask.NOT_OWNED,
        "lockish": home_ask.LOCKISH,
        "cases": [{"text": t, "known": known, "ask": (a.as_dict() if a else None), "clear": bool(a) and home_ask.clear(a)}
                  for t, known in [(t, []) for t in ASKS + NOT] + KNOWN for a in [home_ask.read(t, known)]],
        "clause": home_ask.CLAUSE,
        "talk": TALK + REVIEW,
        "talk_known": {"known": TALK_KNOWN_HOME, "lines": TALK_KNOWN},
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
