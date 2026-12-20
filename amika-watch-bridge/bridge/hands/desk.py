"""Desk checks (docs/briefs/desk-life.md, step 3): what is new, for the Mac's desk window.

    POST /hands/desk {"sources": ["mail", "messages", "calendar", "reminders", "updates"], "previews": false}
      -> {"care": false, "sources": {"mail": {"status": "done", "count": 2, "names": ["Robin Test"], "ids": [...]}, ...}}

Each source runs through the tool host (docs/MAC_HANDS.md) as a turn that is not the person's (origin "desk"): only a
read AGENT.md has on runs; "ask first" answers {"status": "ask"} and "off" {"status": "off"}, and nothing is read. In a
care episode (a flagged turn on any device, 60 minutes) nothing is read and `care` is true: the Mac shows nothing.

Counts and names only. Who wrote is their name in Contacts, and nobody is named without contacts.read on (a mail
sender's own display name is never used). What they wrote never leaves here, but with "Show previews" on: a mail's
subject, an event's title, a reminder's name (cleaned, at most 80 characters each). Messages never carry their words.
Nothing is logged.

- mail       mail.read: the unread among the latest in Mail's inbox (mail_latest).
- messages   messages.read: conversations with unread messages (messages_recent).
- calendar   calendar.read, and the iPhone's Calendar switch: the next timed event starting within 15 minutes, from the
             list the iPhone sent (POST /calendar-context). Its title is untrusted text, cleaned.
- reminders  the `reminders` line: Reminders.app's open reminders due from an hour ago to 5 minutes ahead
             (reminders_due, a read; macOS asks once for Automation of Reminders).
- updates    no AGENT.md line (no personal data; the Mac's own Updates switch, off by default, is the consent):
             `softwareupdate --list` at most once a day and only on power (`pmset -g batt`). The App Store's updates
             cannot be read without an extra tool, so they are not. The last answer is kept in memory for the day;
             Delete All forgets it.
"""
from __future__ import annotations

import hashlib
import re
from datetime import datetime, timedelta
from typing import Any, Mapping, Optional

from .. import agent_gate
from ..sanitize import clean_untrusted
from . import Hands, Result, Tool, ToolContext, ToolError, Turn, osascript, schema
from . import imessage, mailapp

SOURCES = ("mail", "messages", "calendar", "reminders", "updates")
SESSION = "desk"
ORIGIN = "desk"
SOON = timedelta(minutes=15)
DUE_BEFORE = timedelta(hours=1)
DUE_AHEAD = timedelta(minutes=5)
UPDATES_EVERY = timedelta(days=1)
PREVIEW = 80
MAIL_LOOK = 15
MESSAGES_LOOK = 10
STATE_KEY = "desk_updates"

US = "\x1f"
RS = "\x1e"

# A reminder's name never carries the separators the script frames fields with (as mailapp's scripts do).
FIELD_HANDLER = """
on field(t)
  set t to t as text
  repeat with c in {28, 29, 30, 31}
    set AppleScript's text item delimiters to (character id c)
    set parts to text items of t
    set AppleScript's text item delimiters to " "
    set t to parts as text
  end repeat
  set AppleScript's text item delimiters to ""
  return t
end field"""

# Reminders.app: open reminders with a due date, and the seconds until each is due (negative: overdue). Seconds, not
# a date, so no locale's words are read.
DUE = """on run argv
  set out to ""
  tell application "Reminders"
    set rs to (reminders whose completed is false and due date is not missing value)
    repeat with r in rs
      set secs to ((due date of r) - (current date))
      set out to out & (my field(name of r)) & (character id 31) & (secs as integer) & (character id 30)
    end repeat
  end tell
  return out
end run""" + FIELD_HANDLER


def _id(*parts: Any) -> str:
    """A short stable id for something seen (the Mac compares ids to know what is new); no content in it."""
    return hashlib.sha256("\x00".join(str(p) for p in parts).encode("utf-8")).hexdigest()[:16]


def reminders_due(args: Mapping, ctx: ToolContext) -> Result:
    ran = osascript(ctx, DUE)
    if not ran.ok:
        raise ToolError("Reminders didn't tell me what's due.")
    due = []
    for record in ran.out.split(RS):
        parts = record.strip("\n").split(US)
        if len(parts) != 2:  # a forged separator: skipped, not misread
            continue
        name, secs = mailapp._plain(parts[0]), parts[1].strip()
        if not re.fullmatch(r"-?\d+", secs):
            continue
        seconds = int(secs)
        if -DUE_BEFORE.total_seconds() <= seconds <= DUE_AHEAD.total_seconds():
            due.append({"name": name, "in_s": seconds})
    if not due:
        return Result("Nothing in Reminders is due now.", {"due": []})
    return Result(f"{len(due)} due in Reminders.", {"due": due}, untrusted=True)


TOOLS = (
    Tool("reminders_due", "reminders", "Open reminders in Reminders.app due now (an hour back to 5 minutes ahead).",
         reminders_due, schema({}), kind="read"),
)


def _turn(now: datetime) -> Turn:
    return Turn(session=SESSION, origin=ORIGIN, at=now)


def _not_run(outcome) -> Optional[dict]:
    """A source that did not run: why, in one word, and macOS's permission line when one is missing."""
    if outcome.status == "done":
        return None
    status = {"refused": "ask", "off": "off", "needs_permission": "needs_permission"}.get(outcome.status, "error")
    found: dict[str, Any] = {"status": status}
    if outcome.status == "needs_permission":
        found["line"] = outcome.text
    return found


def _address(sender: str) -> str:
    """The address in a mail's From ("Name <a@b>" or "a@b"): only it is looked up, never the display name."""
    found = re.search(r"<([^<>]+)>", sender)
    return (found.group(1) if found else sender).strip().lower()


def _mail(hands: Hands, now: datetime, previews: bool) -> dict:
    got = hands.call("mail_latest", {"n": MAIL_LOOK}, _turn(now))
    if (skip := _not_run(got)) is not None:
        return skip
    unread = [m for m in (got.data or {}).get("messages", []) if m.get("unread")]
    named = imessage.contacts_gate(hands.ctx) == "run"
    people = imessage.load_people(hands.ctx) if named and unread else []
    names: list[str] = []
    unnamed = 0
    items = []
    for m in unread:
        address = _address(m.get("from", ""))
        name = imessage.name_for(address, people) if people else address
        if name != address:
            if name not in names:
                names.append(name)
        else:
            unnamed += 1
        item = {"id": _id("mail", m.get("id"))}
        if previews:
            item["preview"] = clean_untrusted(m.get("subject", ""), PREVIEW)
        items.append(item)
    return {"status": "done", "count": len(unread), "names": names, "unnamed": unnamed, "items": items}


def _messages(hands: Hands, now: datetime) -> dict:
    got = hands.call("messages_recent", {"n": MESSAGES_LOOK}, _turn(now))
    if (skip := _not_run(got)) is not None:
        return skip
    chats = [c for c in (got.data or {}).get("chats", []) if c.get("unread")]
    names = [clean_untrusted(c["with"], PREVIEW) for c in chats if c.get("named")]
    return {"status": "done", "count": sum(int(c["unread"]) for c in chats), "names": names,
            "unnamed": sum(1 for c in chats if not c.get("named")),
            "items": [{"id": _id("messages", c.get("with"), c.get("last"), c.get("unread"))} for c in chats]}


def _calendar(state: dict, now: datetime, previews: bool) -> dict:
    g = agent_gate.gate(state, "calendar.read")
    if g != "run":
        return {"status": "off" if g == "refuse" else "ask"}
    settings = state.get("bridge_settings")
    day = state.get("day_context")
    if day is None or settings is None or not settings.calendar_context_enabled:
        return {"status": "off"}
    soon = [e for e in day.calendar.upcoming(now) if not e.all_day and timedelta(0) < e.start - now <= SOON]
    if not soon:
        return {"status": "done", "count": 0, "names": [], "items": []}
    first = soon[0]
    minutes = max(1, int((first.start - now).total_seconds() // 60))
    return {"status": "done", "count": 1, "names": [clean_untrusted(first.title, PREVIEW)] if previews and first.title else [],
            "minutes": minutes,
            "items": [{"id": _id("calendar", first.title, first.start.isoformat()), "expires": first.start.isoformat()}]}


def _reminders(hands: Hands, now: datetime, previews: bool) -> dict:
    got = hands.call("reminders_due", {}, _turn(now))
    if (skip := _not_run(got)) is not None:
        return skip
    due = (got.data or {}).get("due", [])
    return {"status": "done", "count": len(due), "names": [clean_untrusted(d["name"], PREVIEW) for d in due] if previews else [],
            "items": [{"id": _id("reminders", d["name"], (now + timedelta(seconds=d["in_s"])).replace(second=0, microsecond=0)
                                 .isoformat())} for d in due]}


ON_POWER = re.compile(r"'AC Power'")
LABEL = re.compile(r"^\s*\*\s*Label:\s*(.+?)\s*$", re.M)


def _updates(ctx: ToolContext, now: datetime) -> dict:
    kept = ctx.state.get(STATE_KEY)
    if kept is not None and now - kept["at"] < UPDATES_EVERY:
        return kept["found"]
    power = ctx.run(["/usr/bin/pmset", "-g", "batt"], timeout=10)
    if not power.ok or not ON_POWER.search(power.out):
        # On battery (or unknown): not checked now, and nothing kept, so the next check on power runs.
        return {"status": "waiting", "count": 0, "names": [], "items": []}
    ran = ctx.run(["/usr/sbin/softwareupdate", "--list"], timeout=180)
    if not ran.ok and not LABEL.search(ran.out):
        return {"status": "error"}
    labels = [mailapp._plain(label)[:PREVIEW] for label in LABEL.findall(ran.out)]
    found = {"status": "done", "count": len(labels), "names": labels,
             "items": [{"id": _id("updates", label)} for label in labels]}
    ctx.state[STATE_KEY] = {"at": now, "found": found}
    return found


def check(state: dict, hands: Hands, sources: list[str], previews: bool, now: datetime) -> dict:
    """The sources asked for, each through its gate; nothing at all in a care episode."""
    if hands.in_care(now):
        return {"care": True, "sources": {}}
    out: dict[str, dict] = {}
    for source in dict.fromkeys(s for s in sources if s in SOURCES):
        try:
            if source == "mail":
                out[source] = _mail(hands, now, previews)
            elif source == "messages":
                out[source] = _messages(hands, now)
            elif source == "calendar":
                out[source] = _calendar(state, now, previews)
            elif source == "reminders":
                out[source] = _reminders(hands, now, previews)
            else:
                out[source] = _updates(hands.ctx, now)
        except Exception:  # noqa: BLE001 - one source failing never takes the others down, and says nothing it read
            out[source] = {"status": "error"}
    return {"care": False, "sources": out}


def forget(ctx: ToolContext) -> None:
    """Delete All: the kept update check goes."""
    ctx.state.pop(STATE_KEY, None)
