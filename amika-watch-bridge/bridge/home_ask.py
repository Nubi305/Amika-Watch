"""What they ask of their Apple Home, as words (docs/briefs/smart-home.md item 1): "is the front door locked?",
"what's the temperature inside?", "which lights are on?", "turn off the kitchen light", "goodnight scene", "set it to
70", "lock the front door". AmikaCore's HomeAsk.swift reads the same words the same way (HomeAskTests, on the vectors
tools/gen_home_vectors.py writes from this file).

Only the iPhone acts on a home ask (HomeKit lives there, AmikaPhone/Services/PhoneHome.swift); the Bridge never
touches a home. This port is the closed grammar both sides share, for parity and for the real-task bench.

A closed grammar (D-431/D-434): the whole utterance is one of the forms below, after a polite lead ("hey Amika, can
you"). "I wish I could turn off the lights", "don't unlock the door", "the lights are too bright" are talk, and so is
anything naming what other hands own: the alarm clock, a timer, music, the phone's own settings. The crisis screen
runs before any of it, on every turn.

Review-54 (talk is not a home ask): a scene needs a verb ("run the goodnight scene", never "she made a scene"); a
device read or change needs a device word in its target ("the porch light", "the coffee maker", "the back door") or
a name from their own home (`known`: the names the iPhone last read, lower case); a target that is someone's
("your brain", "his car") or "of" something ("the lights of my soul") is talk; `NOT_HOME` is checked on the target as
`target` leaves it (no article). `clear(ask)` says the ask names its device kind outright: with HomeKit not built or
both switches off, only a clear ask gets her "isn't set up" line, and the rest go to her mind (HomeHands.swift).

`read(text, known)` gives a HomeAsk (kind, target, value, unit, mode) or None. The kinds:
  reads:    read_locks, read_door, read_temperature, read_lights, read_power
  controls: power_on, power_off, brightness, level, thermostat, scene, lock, unlock, open, close, arm, disarm
A target of None means "all of that kind" ("are the doors locked", "lock up").
"""
from __future__ import annotations

import re
from dataclasses import asdict, dataclass

# memory.py `straight` (MemoryRules.marks): the apostrophe marks keyboards and dictation write in place of '.
_MARKS = dict.fromkeys(map(ord, "\u2019\u2018\u00b4\u0060\u02bc\u02b9\u02bb\u2032\u201b\uff07"), "'")

READS = ("read_locks", "read_door", "read_temperature", "read_lights", "read_power")
CONTROLS = ("power_on", "power_off", "brightness", "level", "thermostat", "scene", "lock", "unlock", "open", "close",
            "arm", "disarm")
# Locks, doors, garage doors and security systems: an explicit yes in that turn, never from the Watch, Siri or a
# reminder without the iPhone unlocked; unlocking (and opening, disarming) never by her on her own, never in a care
# episode (HomeHands.swift).
SECURITY = ("lock", "unlock", "open", "close", "arm", "disarm")
# What makes the home less safe: refused in a care episode, never from a reminder.
UNSECURES = ("unlock", "open", "disarm")


@dataclass(frozen=True)
class HomeAsk:
    kind: str
    target: str | None = None
    value: int | None = None
    unit: str | None = None  # "percent", "f", "c", "degrees"
    mode: str | None = None  # arm: "stay", "away", "night"

    def as_dict(self) -> dict:
        return asdict(self)


LEAD = r"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"
TAIL = r"(?:\s+(?:please|for me|now|right now))*$"
ART = r"(?:(?:all\s+)?(?:of\s+)?(?:the|my|our)\s+|all\s+)?"

# Targets that are other hands' or the phone's own, never a device in their home.
NOT_HOME = {
    "alarm", "alarms", "the alarm", "my alarm", "alarm clock", "timer", "timers", "reminder", "reminders", "music",
    "song", "the song", "podcast", "radio", "it", "that", "this", "them", "everything", "wifi", "wi-fi",
    "bluetooth", "notifications", "do not disturb", "phone", "my phone", "the phone", "screen", "the screen",
    "flashlight", "torch", "location", "location services", "sound", "the sound", "volume", "captions", "subtitles",
    "voice", "your voice", "always on", "always-on", "always-on display", "always on display", "airplane mode",
    "low power mode", "dark mode", "focus", "the focus", "you", "yourself", "me", "listening", "microphone", "mic",
    "camera", "the camera", "hotspot", "data", "cellular", "mobile data", "ringer", "silent mode", "autocorrect",
    "the stove", "stove", "oven", "the oven", "the heat", "heat", "heating", "the heating", "ac", "the ac", "a/c",
    "air conditioning", "the air conditioning", "the thermostat", "thermostat", "car", "the car", "my car",
    "computer", "the computer", "my computer", "mac", "the mac", "my mac", "laptop", "my laptop", "watch", "my watch",
    "amika", "the news", "the game", "the water", "water", "the tap", "the faucet", "the shower", "my brain",
    "my mind", "the world", "lights out",
}
# A door with no lock word asked "locked?": every lock ("are the doors locked", "is the house locked").
ALL_LOCKS = {"doors", "the doors", "all the doors", "all doors", "house", "the house", "everything", "all",
             "the locks", "locks", "all the locks", "all locks", "home", "the place", "up", "everything up"}
THERMO_WORDS = {"thermostat", "the thermostat", "heat", "the heat", "heating", "the heating", "temperature",
                "the temperature", "ac", "the ac", "a/c", "air", "the air", "air conditioning", "the air conditioning",
                "it", "the house", "the hvac", "hvac"}
SECURITY_WORDS = r"(?:security(?:\s+system)?|alarm\s+system|home\s+alarm|house\s+alarm|security\s+alarm|home\s+security|the\s+alarm|alarm)"
LIGHT_WORD = r"(?:light|lights|lamp|lamps|bulb|bulbs)"
DOORISH = r"(?:door|doors|garage|garage\s+door|gate|gates)"
# Review-54: words that name a device kind, as the target's last word ("the porch light", never "the fan club"). A
# target ends in one of these, or is a name from their home (`known`).
DEVICE_WORDS = (r"\b(?:lights?|lamps?|bulbs?|light\s+strips?|plugs?|outlets?|sockets?|switch(?:es)?|fans?|heaters?|"
                r"kettle|coffee\s+maker|coffee\s+machine|tv|television|humidifier|dehumidifier|purifier|diffuser|"
                r"sprinklers?|doors?|locks?|deadbolts?|garage|gates?|thermostat|sensor|a/?c|air\s+conditioner)(?:\s+\d+)?$")
# Rooms: a temperature read may name one ("what's the temperature in the nursery"), and so may "dim the kitchen".
ROOM_WORDS = (r"\b(?:kitchen|bedroom|living\s+room|lounge|nursery|office|study|den|hall|hallway|bathroom|basement|"
              r"attic|garage|upstairs|downstairs|dining\s+room|family\s+room|playroom|porch|landing|loft|guest\s+room|"
              r"kids'?\s+room|master|laundry|utility\s+room|sunroom|conservatory|patio|yard|garden)\b")
# Someone's, or "of" something: talk ("switch off your brain", "dim the lights of my soul").
NOT_OWNED = r"^(?:your|his|her|their|its|someone'?s|everyone'?s)\b|\bof\b"
LOCKISH = r"\b(?:doors?|locks?|deadbolts?|garage|gates?)\b"
# Hole 8 of the crisis audit (D-27801): a target is a device's name, never a clause. "the door so they can find the body
# tomorrow" is no target: the ask is refused here, and the turn goes to her mind (and its crisis screen) whole.
# A bare article is no name either: "set the scene" is talk (review-54 SHOULD 1).
CLAUSE = (r"\b(?:so|because|cause|cos|since|until|till|unless|before|after|when|whenever|while|if|then|that|which|who|"
          r"where|i|he|she|they|we|you|can|could|will|would|should|must)\b|^(?:the|my|our|a|an|this|that|your)$")

_DEVICE, _ROOM, _NOT_OWNED, _LOCKISH = (re.compile(p, re.I) for p in (DEVICE_WORDS, ROOM_WORDS, NOT_OWNED, LOCKISH))
_CLAUSE = re.compile(CLAUSE, re.I)

_PATTERNS: list[tuple[str, re.Pattern]] = [(name, re.compile(LEAD + body + TAIL, re.I)) for name, body in [
    # -- reads
    # "is the front door locked", "are the doors locked", "is everything locked", "did I lock the back door"
    ("read_locks", r"(?:is|are)\s+" + ART + r"(.+?)\s+(?:still\s+)?(?:locked|unlocked|locked\s+up)"),
    ("read_locks", r"did\s+i\s+lock\s+" + ART + r"(.+?)"),
    ("read_locks", r"(?:is|are)\s+(?:the\s+)?(?:doors?|house|everything)\s+(?:all\s+)?locked"),
    # "is the garage door open", "is the gate closed"
    ("read_door", r"(?:is|are)\s+" + ART + r"(.+?" + DOORISH + r")\s+(?:still\s+)?(open|closed|shut)"),
    # "what's the temperature inside", "how warm is it in the house", "what's the thermostat set to",
    # "what's the temperature in the bedroom"
    ("read_temperature", r"what(?:'s|\s+is)\s+the\s+temperature\s+(?:inside|in\s+here|indoors|at\s+home|in\s+the\s+house)"),
    ("read_temperature", r"how\s+(?:warm|cold|hot)\s+is\s+it\s+(?:inside|in\s+here|indoors|at\s+home|in\s+the\s+house)"),
    ("read_temperature", r"what(?:'s|\s+is)\s+(?:the\s+)?thermostat\s+(?:set\s+to|at|reading|on|saying)"),
    ("read_temperature", r"what(?:'s|\s+is)\s+the\s+(?:inside|indoor|house)\s+temperature"),
    ("read_temperature", r"what(?:'s|\s+is)\s+the\s+temperature\s+in\s+(?:the\s+|my\s+)?(.+?)"),
    ("read_temperature", r"how\s+(?:warm|cold|hot)\s+is\s+(?:it\s+in\s+)?(?:the\s+|my\s+)(.+?)"),
    # "which lights are on", "are any lights on", "are the lights still on"
    ("read_lights", r"(?:which|what)\s+lights\s+are\s+(?:still\s+)?on"),
    ("read_lights", r"(?:are|is)\s+(?:any\s+(?:of\s+)?)?(?:the\s+)?lights?\s+(?:still\s+)?(?:on|left\s+on)"),
    ("read_lights", r"did\s+i\s+leave\s+(?:any\s+(?:of\s+)?)?(?:the\s+)?lights\s+on"),
    # "is the kitchen light on", "is the desk lamp off", "did I leave the hall light on"
    ("read_power", r"(?:is|are)\s+" + ART + r"(.+?)\s+(?:still\s+)?(?:switched\s+|turned\s+)?(?:on|off)"),
    ("read_power", r"did\s+i\s+leave\s+" + ART + r"(.+?)\s+on"),
    # -- controls
    # "arm the security system", "disarm the alarm", "arm the alarm in night mode", "turn on the security system"
    ("arm", r"arm\s+" + ART + SECURITY_WORDS + r"(?:\s+(?:in|to|on)\s+)?(?:\s*(stay|away|night|home)(?:\s+mode)?)?"),
    ("disarm", r"disarm\s+" + ART + SECURITY_WORDS),
    ("arm", r"(?:turn|switch|set)\s+on\s+" + ART + r"(?:security(?:\s+system)?|alarm\s+system|home\s+security)"),
    ("disarm", r"(?:turn|switch|shut)\s+off\s+" + ART + r"(?:security(?:\s+system)?|alarm\s+system|home\s+security)"),
    # "lock the front door", "lock up", "lock all the doors", "unlock the back door"
    ("lock_word", r"(lock|unlock)\s+" + ART + r"(.+?)"),
    ("lock_word", r"(lock)\s+(up|everything|everything\s+up)"),
    # "open the garage", "close the garage door", "shut the gate"
    ("door_word", r"(open|close|shut)\s+" + ART + r"(.+?" + DOORISH + r")"),
    # "goodnight scene", "run the movie night scene", "set the relax scene", "turn on the morning scene"
    ("scene", r"(?:run|start|activate|set|play|do|turn\s+on|switch\s+on|put\s+on)\s+" + ART + r"(.+?)\s+scene"),
    ("scene", r"(?:run|start|activate|set|play|do|turn\s+on|switch\s+on|put\s+on)\s+(?:the\s+)?scene\s+"
              r"(?!(?:again|for|from|of|in|on|at|to|with|up|back|now|tonight|today)\b)(.+?)"),
    # thermostat: "set it to 70", "set the thermostat to 21 degrees", "turn the heat up to 72", "make it 68 degrees"
    ("thermostat", r"(?:set|turn|put|change)\s+(?:the\s+|my\s+)?(thermostat|heat|heating|temperature|ac|a/c|air\s+conditioning|air|it|hvac)"
                   r"(?:\s+(?:up|down))?\s+to\s+(\d{1,3})(?:\s*(?:degrees|deg|\u00b0))?(?:\s*(f|c|fahrenheit|celsius))?"),
    ("thermostat", r"make\s+it\s+(\d{1,3})\s*(?:degrees|deg|\u00b0)(?:\s*(f|c|fahrenheit|celsius))?(?:\s+(?:in\s+here|inside|in\s+the\s+house))?"),
    # brightness: "dim the kitchen light to 30%", "set the desk lamp to 40 percent", "brighten the lamp to 80"
    ("level", r"(dim|brighten|set|turn(?:\s+(?:up|down))?|put|change)\s+" + ART + r"(.+?)(?:\s+(?:up|down))?\s+to\s+(\d{1,3})"
              r"(?:\s*(%|percent|per\s+cent|degrees|deg|\u00b0))?(?:\s*(f|c|fahrenheit|celsius))?"),
    # power: "turn off the kitchen light", "turn the lights on", "switch on the coffee maker", "lights off",
    # "turn off the lights in the kitchen"
    ("power", r"(?:turn|switch|shut|flip)\s+(on|off)\s+" + ART + r"(.+?)"),
    ("power_room", r"(?:turn|switch|shut|flip)\s+" + ART + r"(.+?)\s+(on|off)\s+(?:in|on)\s+(?:the\s+|my\s+)?([a-z'\-]+(?:\s+[a-z'\-]+)?)"),
    ("power_after", r"(?:turn|switch|shut|flip)\s+" + ART + r"(.+?)\s+(on|off)"),
    ("power_after", r"((?:[a-z'\-]+\s+){0,3}" + LIGHT_WORD + r")\s+(on|off)"),
]]

UNITS = {"%": "percent", "percent": "percent", "per cent": "percent", "degrees": "degrees", "deg": "degrees",
         "\u00b0": "degrees", "f": "f", "fahrenheit": "f", "c": "c", "celsius": "c"}


def said(text: str) -> str:
    """Their words as the grammar reads them: apostrophes straightened, lower case, one space, no end marks."""
    s = " ".join(text.translate(_MARKS).lower().split())
    while s and s[-1] in "?.!,":
        s = s[:-1]
    return s.strip()


def target(raw: str | None) -> str | None:
    """A device's words, plain: "the lights in the kitchen" -> "kitchen lights", "all the doors" -> None for locks."""
    if raw is None:
        return None
    t = " ".join(raw.split()).strip(" ,")
    t = re.sub(r"^(?:all\s+)?(?:of\s+)?(?:the|my|our)\s+", "", t)
    t = re.sub(r"^all\s+", "", t)
    room = re.fullmatch(r"(.+?)\s+(?:in|on)\s+(?:the\s+|my\s+)?([a-z'\-]+(?:\s+[a-z'\-]+)?)", t)
    if room and room.group(1) not in ("everything", "it"):
        t = f"{room.group(2)} {room.group(1)}"
    return t or None


# NOT_HOME as `target` leaves a target (no article): "the game" is read as "game" (review-54).
_NOT_HOME_T = frozenset(x for x in (target(n) for n in NOT_HOME) if x)


def _home_target(t: str | None, known=()) -> bool:
    """A target, not a sentence. A name from their own home, exactly, is theirs and a name ("Can Lights", "Will's
    Lamp"): the owner and clause words do not refuse it (review-54 re-check). Only exactly: "yale so they can find me"
    is no name of theirs, and stays refused (hole 8)."""
    return (t is not None and t not in NOT_HOME and t not in _NOT_HOME_T and not t.endswith(" mode")
            and not t.startswith(("the ", "my "))
            and (_known(t, known) or (not _NOT_OWNED.search(t) and not _CLAUSE.search(t))))


def _known(t: str, known) -> bool:
    return t in known


def _device(t: str | None, known=(), room: bool = False) -> bool:
    """The target names a device: a device word, a name from their home, or (`room`) a room."""
    return t is not None and (bool(_DEVICE.search(t)) or _known(t, known) or (room and bool(_ROOM.search(t))))


def clear(ask: HomeAsk) -> bool:
    """The ask names its kind outright: no target (every light, every lock, the thermostat), a scene by that word,
    or a device word in the target. A target only their home's names make a device is not clear."""
    return ask.target is None or ask.kind == "scene" or bool(_DEVICE.search(ask.target))


def read(text: str, known=()) -> HomeAsk | None:
    known = frozenset(" ".join(k.translate(_MARKS).lower().split()) for k in known)  # as `said` reads their words
    s = said(text)
    if not s:
        return None
    for name, pattern in _PATTERNS:
        m = pattern.fullmatch(s)
        if not m:
            continue
        g = m.groups()
        if name == "read_locks":
            t = target(g[0]) if g else None
            if t is None or t in ALL_LOCKS:
                return HomeAsk("read_locks")
            if not _home_target(t, known) or re.search(r"\b(?:phone|screen|car|account|computer|mac|laptop|watch|out)\b", t):
                return None
            return HomeAsk("read_locks", t) if (_LOCKISH.search(t) or _known(t, known)) else None
        if name == "read_door":
            t = target(g[0])
            return HomeAsk("read_door", t) if _home_target(t, known) else None
        if name == "read_temperature":
            t = target(g[0]) if g and g[0] else None
            if t in (None, "house", "home", "here", "inside", "the house"):
                return HomeAsk("read_temperature")
            if not _home_target(t, known) or re.search(r"\b(?:outside|out|today|tomorrow|tonight|weather|city|town)\b", t):
                return None
            return HomeAsk("read_temperature", t) if _device(t, known, room=True) else None
        if name == "read_lights":
            return HomeAsk("read_lights")
        if name == "read_power":
            t = target(g[0])
            if t in ("lights", "light", "any lights", "any light"):
                return HomeAsk("read_lights")
            return HomeAsk("read_power", t) if _home_target(t, known) and _device(t, known) else None
        if name in ("arm", "disarm"):
            mode = g[0] if g else None
            return HomeAsk(name, mode={"home": "stay"}.get(mode, mode) if name == "arm" else None)
        if name == "lock_word":
            verb, t = g[0], target(g[1])
            if t is None or t in ALL_LOCKS:
                return HomeAsk(verb)
            if not _home_target(t, known) or re.search(r"\b(?:phone|screen|car|account|computer|mac|laptop|watch|in|me|you|it|away|out|achievement|level)\b", t):
                return None
            return HomeAsk(verb, t) if (_LOCKISH.search(t) or _known(t, known)) else None
        if name == "door_word":
            verb, t = g[0], target(g[1])
            if not _home_target(t, known):
                return None
            return HomeAsk("close" if verb == "shut" else verb, t)
        if name == "scene":
            t = target(g[0])
            return HomeAsk("scene", t) if _home_target(t, known) else None
        if name == "thermostat":
            if len(g) == 3:
                _, n, unit = g
            else:
                n, unit = g
            return HomeAsk("thermostat", None, int(n), UNITS[unit] if unit else ("degrees" if re.search(r"\d\s*(?:degrees|deg|\u00b0)", s) else None))
        if name == "level":
            verb, raw, n, mark, unit = g
            t = target(raw)
            u = UNITS[unit] if unit else (UNITS[mark] if mark else None)
            if t in THERMO_WORDS:
                return HomeAsk("thermostat", None, int(n), u)
            if u in ("degrees", "f", "c") or re.search(r"\b(?:thermostat|heater|heating|ac|a/c)$", t or ""):
                return HomeAsk("thermostat", t, int(n), u) if _home_target(t, known) and _device(t, known, room=True) else None
            if not _home_target(t, known) or not _device(t, known, room=verb in ("dim", "brighten")):
                return None
            if u == "percent" or verb in ("dim", "brighten") or re.search(r"\b" + LIGHT_WORD + r"$", t):
                return HomeAsk("brightness", t, int(n), "percent")
            return HomeAsk("level", t, int(n))
        if name == "power":
            state, t = g[0], target(g[1])
        elif name == "power_room":
            t, state = target(f"{g[0]} in {g[2]}"), g[1]
        else:
            t, state = target(g[0]), g[1]
        if not _home_target(t, known) or not _device(t, known):
            return None
        return HomeAsk("power_on" if state == "on" else "power_off", t)
    return None


def is_security(ask: HomeAsk) -> bool:
    return ask.kind in SECURITY


def unsecures(ask: HomeAsk) -> bool:
    return ask.kind in UNSECURES


def is_read(ask: HomeAsk) -> bool:
    return ask.kind in READS
