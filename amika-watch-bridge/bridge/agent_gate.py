"""AGENT.md at the Bridge's call sites (docs/briefs/soul.md): what she may do, enforced in code.

The file is the brain's (amika-brain agent_policy.py, beside SOUL.md in its home folder, `brain_home`); the Bridge only reads it,
again whenever it changed, and never writes it. No file: today's defaults. An unreadable file: the defaults too.

Where each tool is gated here:
- reminders   POST /talk: off answers OFF_REPLY and books nothing; ask first holds the reminder until the person's
              next turn is a closed yes (PendingAsk), and anything else, or ASK_TTL passing, books nothing.
- mail.digest GET /hourly-digest: off gives no digest (403 tool_off). Ask first works as off here: the digest is a
              scheduled read with no turn of theirs to say yes in, so it is not served.
- mail.send   POST /reply: off sends nothing (403 tool_off); on and ask first both need the person's own confirmed
              send, as today.
- weather, calendar.read, home   her context line (day_context.py): only "on" puts the part in.
- look        POST /look and /look/stream: off takes no Look (403 tool_off). Ask first works as off here too (403
              tool_off): there is no yes the Bridge could hold a photo for.
- home, openamika.jobs   POST /approvals/{id} and the jobs answers: off never approves (403 tool_off); ask first
              and on keep the card as today (OpenAmika asks for every device change and job step it asks for now).
              The person's tap on the card is the yes.

The Mac's hands (bridge/hands, docs/MAC_HANDS.md): messages.*, mail.read, apps.open, shortcuts.run, files.*, notes.*,
              capture.*, presence and mail.send's Mail.app tools, at the tool host's one call site (Hands.call).
- web.search, web.read, social.trending, social.feed, social.search, social.post, history.recent, news.today
              web-eyes (bridge/eyes/, docs/WEB_EYES.md): registered on the same tool host (Hands.call), on
              /hands/call and the /talk turns it answers: off runs nothing (her OFF_REPLY); ask first holds the call
              for the person's plain yes naming that hold; social.post always confirms, with its preview.

- web.open, web.look, web.step, web.submit   web-act (bridge/eyes/act.py, docs/WEB_EYES.md), on the same tool
              host when the Bridge registers it: off runs nothing; ask first holds each call for the person's yes;
              web.submit always confirms, with its card (docs/WEB_ACT_CARD.md).

ENFORCED_MAC lists these: the tools the Mac app's Settings shows (amika-brain agent_policy.ENFORCED["mac"], the same
list in Fixtures/soul/agent_cases.json). A tool not enforced on the Mac is not shown there.
Delete All (DELETE /data) drops every action held for a yes (`forget_held`).
"""
from __future__ import annotations

import bisect
import json
import os
import sys
import unicodedata
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from pathlib import Path
from types import SimpleNamespace
from typing import Any, Optional

ASK_TTL = timedelta(minutes=2)
TOOL_OFF = "tool_off"

# amika-brain's agent_policy.py and soul.py, the parts the Bridge reads (it is installed apart from the brain, so it
# cannot import them): test_agent_gate.py holds these to the same Fixtures/soul/ results as both brains.
ON, ASK, OFF = "on", "ask first", "off"
DEFAULTS = {"reminders": ON, "alarms": ON, "timers": ON, "mail.digest": ON, "mail.send": ON, "calendar.read": ON,
            "calendar.add": ASK, "weather": ON, "look": ON, "home": ON, "openamika.jobs": ON, "lists": ON, "places": ON,
            "music": ON, "facts": ON, "compose": ON,
            "messages.read": ASK, "messages.send": ASK, "mail.read": ASK, "apps.open": ASK, "shortcuts.run": ASK, "files.search": ON, "files.open": ON, "notes.read": ASK, "notes.add": ASK, "capture.photo": ASK, "capture.screen": ASK, "capture.audio": ASK, "presence": ON,
            # web-eyes (bridge/eyes/): on the same tool host (Hands.call), which gates them here
            "web.search": ON, "web.read": ON, "social.trending": ON, "social.feed": ON,
            "social.search": ON, "social.post": ASK, "history.recent": ASK, "news.today": ON,
            # web-act (bridge/eyes/act.py): what acts asks first; web.submit asks even when on (Tool.confirm)
            "web.open": ASK, "web.look": ON, "web.step": ASK, "web.submit": ASK,
            # docs/briefs/hands-more.md: the iPhone's new doors; contacts.read is also the Mac's lookup (bridge/hands/imessage)
            "health.read": ASK, "contacts.read": ASK, "share.receive": ON,
            # docs/briefs/smart-home.md: their Apple Home, on the iPhone only; the Bridge never reads or changes a home
            "home.read": ASK, "home.control": OFF,
            # docs/briefs/place-remind.md: watched on the iPhone only; the Bridge never books a place reminder
            "places.remind": ASK}
GATE = {ON: "run", ASK: "ask", OFF: "refuse"}
ENFORCED_MAC = ("reminders", "mail.digest", "mail.send", "calendar.read", "weather", "look", "home", "openamika.jobs",
                "messages.read", "messages.send", "mail.read", "apps.open", "shortcuts.run", "files.search", "files.open", "notes.read", "notes.add", "capture.photo", "capture.screen", "capture.audio", "presence",
                "web.search", "web.read", "social.trending", "social.feed", "social.search", "social.post", "history.recent", "news.today",
                "contacts.read", "web.open", "web.look", "web.step", "web.submit")
# Tools with no turn of theirs to hold a yes in: ask first gives what off gives.
ASK_AS_OFF = frozenset({"mail.digest", "look", "calendar.read", "weather", "home"})
# agent_policy.py ASK_AS_OFF["phone"]: no turn of theirs to ask in, so "ask first" is kept as off (parse).
PHONE_ASK_AS_OFF = frozenset({"share.receive"})
OFF_REPLY = "I can't do that one: it's switched off in what I may do. You can turn it on in Settings."
YES = frozenset({"yes", "yeah", "yep", "yes please", "save", "save it", "yes save it", "yes save", "do it", "ok", "okay",
                 "sure"})
NO = frozenset({"no", "nope", "no thanks", "don't", "do not", "cancel", "never mind", "nevermind", "leave it"})
_LEADS = ("amika, ", "amika ", "please ", "can you ", "could you ", "would you ", "will you ")
agent_policy = SimpleNamespace(OFF_REPLY=OFF_REPLY)  # app.py's name for it


def parse(text: str) -> dict[str, str]:
    """agent_policy.py `parse`."""
    found = dict(DEFAULTS)
    for raw in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        line = raw.strip()
        if line.startswith("- "):
            line = line[2:].strip()
        if not line or line.startswith("#") or ":" not in line:
            continue
        key, _, value = line.partition(":")
        key, value = key.strip().lower(), " ".join(value.strip().lower().split())
        if key in DEFAULTS and value in GATE:
            # agent_policy.py `_kept`: "ask first" is refused for the phone's ask-as-off tools (share.receive) and kept as off
            found[key] = "off" if value == ASK and key in PHONE_ASK_AS_OFF else value
    return found


# soul.py `canonical` (the lead's review 7), the same here so a yes reads as both brains read it: NFKD; format,
# invisible and combining characters dropped; lookalike letters as Latin ones (the same table: test_agent_gate checks
# it against the fixture); NFC; symbols, punctuation and emoji between two letters of a word taken out.
INVISIBLE = frozenset({0x115F, 0x1160, 0x2800, 0x3164, 0xFFA0})
CONFUSABLES = {"\u0430": "a", "\u0432": "b", "\u0435": "e", "\u0451": "e", "\u043a": "k", "\u043c": "m", "\u043d":
    "h", "\u043e": "o", "\u0440": "p", "\u0441": "c", "\u0442": "t", "\u0443": "y", "\u0445": "x", "\u0456": "i",
    "\u0457": "i", "\u0458": "j", "\u0455": "s", "\u0501": "d", "\u04bb": "h", "\u04cf": "l", "\u051b": "q", "\u051d":
    "w", "\u04af": "y", "\u0475": "v", "\u0461": "w", "\u04ab": "c", "\u0433": "r", "\u0438": "u", "\u043f": "n",
    "\u0446": "u", "\u044c": "b", "\u0410": "A", "\u0412": "B", "\u0415": "E", "\u041a": "K", "\u041c": "M", "\u041d":
    "H", "\u041e": "O", "\u0420": "P", "\u0421": "C", "\u0422": "T", "\u0423": "Y", "\u0425": "X", "\u0406": "I",
    "\u0408": "J", "\u0405": "S", "\u04c0": "I", "\u0417": "3", "\u03b1": "a", "\u03b2": "b", "\u03b3": "y", "\u03b5":
    "e", "\u03b7": "n", "\u03b9": "i", "\u03ba": "k", "\u03bd": "v", "\u03bf": "o", "\u03c1": "p", "\u03c4": "t",
    "\u03c5": "u", "\u03c7": "x", "\u03c9": "w", "\u03f2": "c", "\u03f3": "j", "\u03bc": "u", "\u0391": "A", "\u0392":
    "B", "\u0395": "E", "\u0396": "Z", "\u0397": "H", "\u0399": "I", "\u039a": "K", "\u039c": "M", "\u039d": "N",
    "\u039f": "O", "\u03a1": "P", "\u03a4": "T", "\u03a5": "Y", "\u03a7": "X", "\u0585": "o", "\u057d": "u", "\u0581":
    "g", "\u0570": "h", "\u0578": "n", "\u0561": "w", "\u0584": "f", "\u0131": "i", "\u0269": "i", "\u0237": "j",
    "\u0142": "l", "\u00f8": "o", "\u0111": "d", "\u0127": "h", "\u0167": "t", "\u00df": "ss", "\u00e6": "ae",
    "\u0153": "oe", "\u0251": "a", "\u0261": "g", "\u028b": "u", "\u0280": "r", "\u0262": "g", "\u026a": "i",
    "\u0274": "n", "\u028f": "y", "\u029c": "h", "\u029f": "l", "\u0299": "b", "\u1d00": "a", "\u1d04": "c", "\u1d05":
    "d", "\u1d07": "e", "\u1d0a": "j", "\u1d0b": "k", "\u1d0d": "m", "\u1d0f": "o", "\u1d18": "p", "\u1d1b": "t",
    "\u1d1c": "u", "\u1d20": "v", "\u1d21": "w", "\u1d22": "z", "\ua731": "s", "\u0181": "B", "\u0141": "L", "\u00d8":
    "O", "\u0110": "D", "\u0126": "H"}
_KEEP_IN_WORD = frozenset("'\u2019\u2018-")


# The lead's review 8 (MUST 3b, 4): the classes and lookalikes all three ports read, AmikaCore's
# Resources/soul_text.json (tools/soul_text.py), when the Bridge runs from this repository; installed apart, without the
# file, it keeps its own tables above and the platform's classes.
_TEXT_FILE = Path(__file__).resolve().parents[2] / "AmikaCore" / "Sources" / "AmikaCore" / "Resources" / "soul_text.json"


def _shared_text(path: Path) -> Optional[dict]:
    try:
        doc = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    runs = doc.get("classes") if isinstance(doc, dict) else None
    if not runs or runs[0][0] != 0 or runs[-1][1] != 0x10FFFF or not isinstance(doc.get("confusables"), list):
        return None
    return doc


_TEXT = _shared_text(_TEXT_FILE)
if _TEXT is not None:
    CONFUSABLES = {chr(cp): t for cp, t in _TEXT["confusables"]}
    _CLASS_STARTS = [r[0] for r in _TEXT["classes"]]


def _char_class(c: str) -> tuple[str, int]:
    if _TEXT is None:
        cat = unicodedata.category(c)
        if cat == "Cf" or cat[0] == "M" or ord(c) in INVISIBLE:
            return "M", 0
        if cat[0] == "L":
            return "L", 0
        if cat[0] in "SP" and c not in _KEEP_IN_WORD:
            return "W", 0
        return "O", 0
    run = _TEXT["classes"][bisect.bisect_right(_CLASS_STARTS, ord(c)) - 1]
    return run[2], run[0]


def _dropped(c: str) -> bool:
    return _char_class(c)[0] == "M"


def _is_letter(c: str) -> bool:
    return _char_class(c)[0] == "L"


def _in_word_mark(c: str) -> bool:
    return _char_class(c)[0] == "W"


def letters(text: str) -> str:
    """soul.py `letters`."""
    out = []
    for c in unicodedata.normalize("NFKD", text):
        cls, first = _char_class(c)
        if cls == "M":
            continue
        out.append(str((ord(c) - first) % 10) if cls == "D" else CONFUSABLES.get(c, c))
    return unicodedata.normalize("NFC", "".join(out))


def canonical(text: str) -> str:
    """soul.py `canonical`."""
    t = letters(text)
    out: list[str] = []
    i, n = 0, len(t)
    while i < n:
        if _in_word_mark(t[i]) and out and _is_letter(out[-1]):
            j = i
            while j < n and _in_word_mark(t[j]):
                j += 1
            if j < n and _is_letter(t[j]):
                i = j
                continue
            out.extend(t[i:j])
            i = j
            continue
        out.append(t[i])
        i += 1
    return "".join(out)


def plain_normalise(text: str) -> str:
    """The words as typed, folded only in case and spaces, with her name and closing marks off: for a command whose
    words are data (web-eyes' grammar: an address, a text to post), where `canonical` would join "news.example"."""
    t = " ".join(text.replace("\u2019", "'").lower().split()).rstrip(".!?, ")
    changed = True
    while changed:
        changed = False
        for lead in _LEADS:
            if t.startswith(lead):
                t, changed = t[len(lead):].lstrip(" ,"), True
    if t.endswith(" please"):
        t = t[: -len(" please")].rstrip(" ,")
    return t


def normalise(text: str) -> str:
    """soul.py `normalise`."""
    t = " ".join(canonical(text).replace("\u2019", "'").lower().split()).rstrip(".!?, ")
    changed = True
    while changed:
        changed = False
        for lead in _LEADS:
            if t.startswith(lead):
                t, changed = t[len(lead):].lstrip(" ,"), True
    if t.endswith(" please"):
        t = t[: -len(" please")].rstrip(" ,")
    return t


def brain_home(env=os.environ) -> Path:
    """amika-brain config.data_dir: where AGENT.md lives."""
    if env.get("AMIKA_BRAIN_HOME"):
        return Path(env["AMIKA_BRAIN_HOME"]).expanduser()
    home = Path(env.get("HOME") or Path.home())
    if sys.platform == "darwin":
        return home / "Library" / "Application Support" / "AmikaBrain"
    return Path(env.get("XDG_DATA_HOME") or home / ".local" / "share") / "AmikaBrain"


def _home(state: dict) -> Path:
    given = state.get("agent_home")
    return Path(given) if given is not None else brain_home()


class AgentGate:
    """The settings read from AGENT.md, read again when the file's modification time changes."""

    def __init__(self, state: dict):
        self.state = state
        self._stamp: Optional[tuple[str, float]] = None
        self._settings = dict(DEFAULTS)

    def settings(self) -> dict[str, str]:
        path = _home(self.state) / "AGENT.md"
        try:
            stamp = (str(path), os.stat(path).st_mtime)
        except OSError:
            self._stamp, self._settings = None, dict(DEFAULTS)
            return self._settings
        if stamp != self._stamp:
            try:
                self._settings = parse(path.read_text(encoding="utf-8"))
            except (OSError, UnicodeDecodeError):
                self._settings = dict(DEFAULTS)
            self._stamp = stamp
        return self._settings

    def gate(self, tool: str) -> str:
        return GATE.get(self.settings().get(tool, ""), "refuse")


def gate(state: dict, tool: str) -> str:
    keeper = state.get("agent_gate")
    if keeper is None:
        keeper = state["agent_gate"] = AgentGate(state)
    return keeper.gate(tool)


def blocked(state: dict, tool: str) -> bool:
    """True when the tool may not run now: off, or ask first where no yes can be held (ASK_AS_OFF)."""
    g = gate(state, tool)
    return g == "refuse" or (g == "ask" and tool in ASK_AS_OFF)


@dataclass
class PendingAsk:
    """An action held for the person's yes, one per session: their next turn confirms it or drops it."""
    held: dict[str, tuple[Any, datetime]] = field(default_factory=dict)

    def hold(self, session: str, action: Any, now: datetime) -> None:
        self.held[session] = (action, now)

    def answer(self, session: str, text: str, now: datetime) -> tuple[bool, Optional[Any]]:
        """(was there one, the action when this turn is a closed yes in time). Any turn ends the hold."""
        got = self.held.pop(session, None)
        if got is None:
            return False, None
        action, at = got
        return True, action if normalise(text) in YES and now - at <= ASK_TTL else None


def forget_held(state: dict) -> None:
    """Delete All: no action held for a yes outlives it."""
    state.pop("agent_pending", None)


def pending(state: dict) -> PendingAsk:
    keeper = state.get("agent_pending")
    if keeper is None:
        keeper = state["agent_pending"] = PendingAsk()
    return keeper


ASK_REMINDER = "Want me to set that reminder? Say yes and I will."
DROPPED = "Okay, I didn't set it."


def says_no(text: str) -> bool:
    return normalise(text) in NO


def held_reminder(state: dict, session: str, text: str, now: datetime):
    """The start of a turn on /talk and /talk/stream: (the reminder held for "ask first" when this turn is its closed
    yes, else None; a fixed answer when this turn says no to one, else None)."""
    from .reminders import ReminderAnswer
    had, held = pending(state).answer(session, text, now)
    return held, (ReminderAnswer(text=DROPPED) if had and held is None and says_no(text) else None)


def gate_reminder(state: dict, session: str, asked, now: datetime):
    """A vetted reminder answer through AGENT.md: off books nothing (OFF_REPLY); ask first holds it for their yes."""
    if asked is None or (asked.reminder is None and asked.ask_back is None):
        return asked
    g = gate(state, "reminders")
    if g == "refuse":
        return asked.model_copy(update={"text": OFF_REPLY, "reminder": None, "ask_back": None})
    if g == "ask":
        pending(state).hold(session, asked, now)
        return asked.model_copy(update={"text": ASK_REMINDER, "reminder": None, "ask_back": None})
    return asked
