"""AGENT.md: what she may do, one line per tool, `on`, `ask first` or `off` (docs/briefs/soul.md).

The file lives beside SOUL.md in the brain's home (the iPhone app's container on the phone) and is the person's:
Settings on the iPhone and the Mac app show it and change it. It is enforced in code at each tool's call site, never
in her prompt: `gate(tool)` is "run", "ask" or "refuse".

- refuse: the tool is never called; she says it is switched off.
- ask: the existing approval card (or the tool's own read-back) comes first, and the tool runs only on an explicit
  yes. A timeout, a denial or an answer that is not a clear yes runs nothing (`may_run`).
- run: as today. "on" keeps every ask the tool already had (Home Assistant device changes still ask through
  OpenAmika; a mail reply is still sent by the person's own hold).

The defaults are today's behaviour. A tool id the table does not know gates "refuse": a typo fails closed.
AgentPolicy.swift is the same rules for the iPhone; AmikaCore Fixtures/soul/agent_cases.json holds both ports to one result.
"""
from __future__ import annotations

import os
from pathlib import Path
from typing import Optional

AGENT_FILE = "AGENT.md"
ON, ASK, OFF = "on", "ask first", "off"
VALUES = (ON, ASK, OFF)
GATE = {ON: "run", ASK: "ask", OFF: "refuse"}

# (id, default, what Settings calls it). The ids are the call sites' names; errands' tools are listed here too, so
# one table owns them all.
TOOLS: tuple[tuple[str, str, str], ...] = (
    ("reminders", ON, "Reminders"),
    ("alarms", ON, "Alarms"),
    ("timers", ON, "Timers"),
    ("mail.digest", ON, "Read your mail digest"),
    ("mail.send", ON, "Send a mail reply you dictated"),
    ("calendar.read", ON, "Read your calendar"),
    ("calendar.add", ASK, "Add to your calendar"),
    ("weather", ON, "Weather"),
    ("look", ON, "Look through the camera"),
    ("home", ON, "Home Assistant"),
    ("openamika.jobs", ON, "OpenAmika helper jobs"),
    ("lists", ON, "Lists"),
    ("places", ON, "Places"),
    ("music", ON, "Music"),
    ("facts", ON, "Facts"),
    ("compose", ON, "Messages and calls you send yourself"),
    # The Mac's hands (amika-watch-bridge bridge/hands, docs/MAC_HANDS.md): enforced by the Bridge's tool host.
    ("messages.read", ASK, "Read your Messages on the Mac"),
    ("messages.send", ASK, "Send a message from the Mac"),
    ("mail.read", ASK, "Read your mail in Mail on the Mac"),
    ("apps.open", ASK, "Open apps on the Mac"),
    # Enforced on both the Mac and the iPhone: each device runs its own Shortcuts (the lead's ruling, batch47).
    ("shortcuts.run", ASK, "Run your Shortcuts"),
    ("files.search", ON, "Find files on the Mac"),
    ("files.open", ON, "Open files on the Mac"),
    ("notes.read", ASK, "Read your Notes"),
    ("notes.add", ASK, "Make a note in Notes"),
    ("capture.photo", ASK, "Take a picture with the Mac's camera"),
    ("capture.screen", ASK, "Look at your Mac's screen"),
    ("capture.audio", ASK, "Record a voice memo on the Mac"),
    ("presence", ON, "Know which device you're on"),
    # web-eyes (amika-watch-bridge bridge/eyes/): enforced on the Mac by the same tool host (bridge/hands); social.post asks first even when on
    ("web.search", ON, "Search the web"),
    ("web.read", ON, "Read web pages"),
    ("social.trending", ON, "What's trending on your sites"),
    ("social.feed", ON, "Read your social feeds"),
    ("social.search", ON, "Search your social sites"),
    ("social.post", ASK, "Post or reply for you, with a preview"),
    ("history.recent", ASK, "What you've been looking for online"),
    ("news.today", ON, "News and today's trends"),
    # web-act (amika-watch-bridge bridge/eyes/act.py, docs/WEB_EYES.md): her browser acts on sites they turned on.
    # Everything that acts asks first; web.submit (a press that leaves a mark) asks even when on.
    ("web.open", ASK, "Open a site you turned on and work there"),
    ("web.look", ON, "Look at the page she has open"),
    ("web.step", ASK, "Type, pick and follow links on that site"),
    ("web.submit", ASK, "Press a button that sends or changes something, with a card first"),
    # docs/briefs/hands-more.md: each new door asks first until the person says otherwise.
    ("health.read", ASK, "Read your sleep, steps and heart rate"),
    ("contacts.read", ASK, "Find people in your contacts"),
    # the lead's step 5: the share extension's items (AmikaCore ShareInbox), on by default
    ("share.receive", ON, "Things you share to her from other apps"),
    # docs/briefs/smart-home.md: their Apple Home, on the iPhone only (AmikaCore HomeHands). Off asks iOS for nothing;
    # control starts off and is only for what they put on their list.
    ("home.read", ASK, "Read your Apple Home"),
    ("home.control", OFF, "Change things in your Apple Home"),
    # docs/briefs/place-remind.md: reminders that ring when they arrive or leave a place, watched on the iPhone only
    ("places.remind", ASK, "Remind you when you arrive or leave a place"),
)
DEFAULTS = {tool: default for tool, default, _ in TOOLS}
# Where each tool is enforced in code, and so shown in that app's Settings (the lead's review: every switch shown is
# enforced, or not shown). "mac": the Bridge's call sites (amika-watch-bridge bridge/agent_gate.py ENFORCED_MAC);
# "phone": the iPhone's hands (AmikaCore AgentHands.swift). A tool in neither is kept in AGENT.md and not shown.
ENFORCED = {
    "mac": ("reminders", "mail.digest", "mail.send", "calendar.read", "weather", "look", "home", "openamika.jobs",
            "messages.read", "messages.send", "mail.read", "apps.open", "shortcuts.run", "files.search", "files.open", "notes.read", "notes.add", "capture.photo", "capture.screen", "capture.audio", "presence",
            "web.search", "web.read", "social.trending", "social.feed", "social.search", "social.post", "history.recent", "news.today", "contacts.read",
            "web.open", "web.look", "web.step", "web.submit"),
    "phone": ("reminders", "alarms", "timers", "calendar.read", "lists", "calendar.add", "weather", "places", "music", "facts", "compose",
              "shortcuts.run", "health.read", "contacts.read", "share.receive", "home.read", "home.control", "places.remind"),
}
# Where there is no turn to ask in (the hourly digest, a Look, the day's context: calendar, weather, home), "ask first"
# works as off on the Mac (bridge/agent_gate.py ASK_AS_OFF): Settings does not offer it for these.
ASK_AS_OFF = {"mac": ("mail.digest", "look", "calendar.read", "weather", "home"), "phone": ("share.receive",)}
LABELS = {tool: label for tool, _, label in TOOLS}
# Settings warns before these can be set to "on" (sending a message as the person, running a Shortcut that can do
# anything). On, each still asks for a yes per action (bridge/hands: messages.send always confirms; a Shortcut's
# input is shown).
WARN_ON = ("messages.send", "shortcuts.run")


def _kept(key: str, value: str) -> str:
    """The value a tool keeps. The lead's review of hands-more 5-6: "ask first" is refused for the phone's ASK_AS_OFF
    tools (a share arrives from another app, with no turn of theirs to ask in): written or read, it is kept as off, so
    the file, Settings and the gate say the same thing."""
    return OFF if value == ASK and key in ASK_AS_OFF["phone"] else value

HEADER = ("# What Amika may do\n"
          "# One tool per line: on, ask first or off. Settings changes this file; you can edit it too.")

OFF_REPLY = "I can't do that one: it's switched off in what I may do. You can turn it on in Settings."


def parse(text: str) -> dict[str, str]:
    """Every tool's setting from the file's text: `<id>: <value>` lines; '#' lines, blanks, unknown ids and unknown
    values are passed over; a tool with no valid line keeps its default; the last valid line for a tool wins."""
    found = dict(DEFAULTS)
    for raw in text.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
        line = raw.strip()
        if line.startswith("- "):
            line = line[2:].strip()
        if not line or line.startswith("#") or ":" not in line:
            continue
        key, _, value = line.partition(":")
        key = key.strip().lower()
        value = " ".join(value.strip().lower().split())
        if key in DEFAULTS and value in VALUES:
            found[key] = _kept(key, value)
    return found


def render(settings: dict[str, str]) -> str:
    """The file's text for these settings: the header, then every tool in the table's order."""
    lines = [HEADER, ""]
    for tool, default, _ in TOOLS:
        value = settings.get(tool, default)
        lines.append(f"{tool}: {value if value in VALUES else default}")
    return "\n".join(lines) + "\n"


def may_run(gate: str, approved: Optional[bool] = None) -> bool:
    """Whether a call goes ahead: "run" always; "ask" only when the person said yes (`approved` is True, not
    merely truthy: a timeout is None, a denial False); "refuse" never."""
    return gate == "run" or (gate == "ask" and approved is True)


class AgentPolicy:
    def __init__(self, settings: Optional[dict[str, str]] = None, path: Optional[Path] = None):
        self.settings = dict(DEFAULTS)
        self.settings.update({k: _kept(k, v) for k, v in (settings or {}).items() if k in DEFAULTS and v in VALUES})
        self.path = path

    @classmethod
    def load(cls, home: Path) -> "AgentPolicy":
        """AGENT.md in `home`, written with the defaults on first start. A file that cannot be read gives the
        defaults."""
        path = Path(home) / AGENT_FILE
        if not path.exists():
            policy = cls(path=path)
            policy.write()
            return policy
        try:
            return cls(parse(path.read_text(encoding="utf-8")), path=path)
        except (OSError, UnicodeDecodeError):
            return cls(path=path)

    def reload(self) -> "AgentPolicy":
        if self.path is not None and self.path.exists():
            try:
                self.settings = parse(self.path.read_text(encoding="utf-8"))
            except (OSError, UnicodeDecodeError):
                self.settings = dict(DEFAULTS)
        return self

    def gate(self, tool: str) -> str:
        value = self.settings.get(tool)
        return GATE[value] if value in GATE else "refuse"

    def allows(self, tool: str) -> bool:
        return self.gate(tool) == "run"

    def set(self, tool: str, value: str) -> bool:
        """One tool's setting, written to the file; False for an unknown tool or value."""
        if tool not in DEFAULTS or value not in VALUES:
            return False
        self.settings[tool] = _kept(tool, value)
        self.write()
        return True

    def text(self) -> str:
        return render(self.settings)

    def reset(self) -> None:
        """Delete All: every tool back to what ships (DEFAULTS, today's behaviour), written to AGENT.md."""
        self.settings = dict(DEFAULTS)
        self.write()

    def write(self) -> None:
        if self.path is None:
            return
        self.path.parent.mkdir(parents=True, exist_ok=True)
        tmp = self.path.with_name(self.path.name + ".tmp")
        tmp.write_text(self.text(), encoding="utf-8")
        os.chmod(tmp, 0o600)
        os.replace(tmp, self.path)
