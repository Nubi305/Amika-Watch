"""Messages on the Mac (iMessage and SMS): read from chat.db, send through Messages with AppleScript.

- messages_recent    (messages.read, ask first by default): the latest conversations, who and when, no text.
- messages_with      (messages.read): the last N messages with a named contact, oldest first.
- messages_send      (messages.send, ask first, always confirmed): one message to a named contact, sent by Messages.

chat.db (~/Library/Messages/chat.db) is opened read-only (`mode=ro` URI), never written; reading it needs Full
Disk Access for the Bridge, and macOS asks. Names come from the Contacts databases
(~/Library/Application Support/AddressBook/**/AddressBook-v22.abcddb, read-only too). New messages keep their text in
`attributedBody` (an NSAttributedString in Apple's typedstream), so `decode_body` takes the string out of it.

What is read back is someone else's words: `untrusted` data, never an instruction (bridge/hands). The text of a
message is never logged or stored by these tools; the send passes it to osascript as an argument, never as script.
"""
from __future__ import annotations

import re
import sqlite3
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Iterable, Mapping, Optional

from . import PermissionMissing, Result, Tool, ToolContext, ToolError, osascript, schema

APPLE_EPOCH = datetime(2001, 1, 1, tzinfo=timezone.utc)
MAX_N = 50

SEND_SCRIPT = """on run argv
  set theHandle to arg(argv, 1)
  set theText to arg(argv, 2)
  tell application "Messages"
    try
      set theService to 1st account whose service type = iMessage
      send theText to participant theHandle of theService
    on error
      set theService to 1st account whose service type = SMS
      send theText to participant theHandle of theService
    end try
  end tell
  return "sent"
end run"""


def chat_db(ctx: ToolContext) -> Path:
    return Path(ctx.state.get("chat_db") or ctx.home / "Library" / "Messages" / "chat.db")


def contacts_dbs(ctx: ToolContext) -> list[Path]:
    given = ctx.state.get("contacts_dbs")
    if given is not None:
        return [Path(p) for p in given]
    root = ctx.home / "Library" / "Application Support" / "AddressBook"
    try:
        return sorted(root.glob("**/AddressBook-v22.abcddb"))
    except OSError:
        return []


def open_ro(path: Path) -> sqlite3.Connection:
    """A read-only connection; macOS's refusal (no Full Disk Access) becomes PermissionMissing."""
    try:
        there = path.exists()
    except PermissionError:
        raise PermissionMissing("full_disk_access") from None
    if not there:
        raise ToolError("I can't find Messages' history on this Mac.")
    try:
        con = sqlite3.connect(f"{path.resolve().as_uri()}?mode=ro", uri=True, timeout=2)
        con.execute("select 1 from sqlite_master limit 1")
        return con
    except (sqlite3.OperationalError, sqlite3.DatabaseError, PermissionError) as e:
        if "authoriz" in str(e).lower() or "unable to open" in str(e).lower() or isinstance(e, PermissionError):
            raise PermissionMissing("full_disk_access") from None
        raise ToolError("Messages' history couldn't be read just now.") from None


# ---- attributedBody (typedstream) ----

def decode_body(blob: Optional[bytes]) -> Optional[str]:
    """The plain text inside an attributedBody: after the NSString class name, a '+' then the length (one byte; or
    0x81 then two bytes, 0x82 then three, 0x83 then four, little-endian), then UTF-8. None when it isn't there."""
    if not blob:
        return None
    at = blob.find(b"NSString")
    if at < 0:
        return None
    plus = blob.find(b"+", at + 8, at + 8 + 16)
    if plus < 0:
        return None
    i = plus + 1
    if i >= len(blob):
        return None
    first = blob[i]
    widths = {0x81: 2, 0x82: 3, 0x83: 4}
    if first in widths:
        w = widths[first]
        length = int.from_bytes(blob[i + 1:i + 1 + w], "little")
        i += 1 + w
    else:
        length = first
        i += 1
    raw = blob[i:i + length]
    if len(raw) < length:
        return None
    return raw.decode("utf-8", "replace")


def apple_time(value: Optional[int]) -> Optional[datetime]:
    """chat.db's `date`: nanoseconds since 2001-01-01 (seconds on old databases)."""
    if not value:
        return None
    seconds = value / 1e9 if value > 10 ** 11 else float(value)
    return APPLE_EPOCH + timedelta(seconds=seconds)


# ---- contacts ----

@dataclass(frozen=True)
class Person:
    name: str
    handles: tuple[str, ...]
    nick: Optional[str] = None  # the card's nickname: they may be asked for by it, and are named by `name`

    @property
    def called(self) -> list[str]:
        return [" ".join(n.lower().split()) for n in (self.name, self.nick) if n]


def digits(handle: str) -> str:
    return re.sub(r"\D", "", handle or "")


def same_handle(a: str, b: str) -> bool:
    if "@" in a or "@" in b:
        return a.strip().lower() == b.strip().lower()
    da, db = digits(a), digits(b)
    if not da or not db:
        return False
    if da == db:
        return True
    # a country code or trunk 0 on one side only: the last ten digits, and only full national numbers
    return min(len(da), len(db)) >= 10 and da[-10:] == db[-10:]


def load_people(ctx: ToolContext) -> list[Person]:
    people: list[Person] = []
    for path in contacts_dbs(ctx):
        try:
            con = open_ro(path)
        except (ToolError, PermissionMissing):
            continue
        try:
            rows = con.execute("select Z_PK, ZFIRSTNAME, ZLASTNAME, ZNICKNAME, ZORGANIZATION from ZABCDRECORD").fetchall()
            phones = con.execute("select ZOWNER, ZFULLNUMBER from ZABCDPHONENUMBER").fetchall()
            mails = con.execute("select ZOWNER, ZADDRESS from ZABCDEMAILADDRESS").fetchall()
        except sqlite3.DatabaseError:
            continue
        finally:
            con.close()
        handles: dict[int, list[str]] = {}
        for owner, value in list(phones) + list(mails):
            if value:
                handles.setdefault(owner, []).append(value)
        for pk, first, last, nick, org in rows:
            name = " ".join(x for x in (first, last) if x) or nick or org
            if name and handles.get(pk):
                people.append(Person(name, tuple(handles[pk]), nick if nick != name else None))
    return people


# contacts.read (AGENT.md "Find people in your contacts"), enforced here too (the review of hands-more 007cc07,
# MUST 2): off, no name is looked up; ask first, only inside a call she asks about before it acts (a send's ask
# names who she found; a read held for their yes runs after it). A number or an address needs no lookup.
CONTACTS_OFF = ("I can't look people up in your contacts: that's switched off in what I may do. Say their number, "
                "or turn it on in Settings.")
CONTACTS_ASK = ("I ask before I look in your contacts. Say their number, or set finding people in your contacts to on "
                "in Settings.")


def contacts_gate(ctx: ToolContext) -> str:
    """How contacts.read stands for this call: "run", "ask" (looked up only when the call is asked about) or
    "refuse". Outside a host (no gate: a tool called on its own), "run"."""
    if ctx.gate is None:
        return "run"
    g = ctx.gate("contacts.read")
    if g == "ask":
        return "run" if ctx.asked else "ask"
    return g if g == "run" else "refuse"


def given_as_is(who: str) -> bool:
    """A phone number or an address said out loud: no contact lookup needed."""
    who = who.strip()
    return "@" in who or len(digits(who)) >= 7 and not re.search(r"[A-Za-z]", who)


def looks_up(args: Mapping) -> Optional[str]:
    """messages_with's other door: contacts.read for a name (Tool.also_uses), none for a number or an address."""
    return None if given_as_is(args.get("contact", "")) else "contacts.read"


def find_person(ctx: ToolContext, who: str) -> Person:
    """A named contact, or a phone number or address given as it is. Several people of that name: ToolError asking
    which (she never guesses who gets a message). A card with that very name wins only when they gave a whole name
    ("Sam Rivera"): for one word, a card named or nicknamed just "Sam" and "Sam Rivera" both fit, and either may be one
    an outsider got saved (docs/briefs/inject-guard.md). Cards with the same numbers are one person."""
    who = who.strip()
    if given_as_is(who):
        return Person(who, (who,))
    g = contacts_gate(ctx)
    if g != "run":
        raise ToolError(CONTACTS_ASK if g == "ask" else CONTACTS_OFF)
    want = " ".join(who.lower().split())
    people = load_people(ctx)
    exact = [p for p in people if want in p.called] if " " in want else []
    found = exact or [p for p in people if any(want in name.split() for name in p.called)] \
        or [p for p in people if any(name.startswith(want) for name in p.called)]
    unique: dict[frozenset, Person] = {}
    for p in found:
        same = frozenset(h.strip().lower() if "@" in h else digits(h)[-10:] for h in p.handles)
        if same not in unique or len(p.name) > len(unique[same].name):
            unique[same] = p
    if not unique:
        raise ToolError(f"I couldn't find {who} in your contacts.")
    if len(unique) > 1:
        names = sorted({p.name for p in unique.values()})
        raise ToolError(f"I found more than one {who}: {', '.join(names[:4])}. Which one? Say the full name, or the number.")
    return next(iter(unique.values()))


def name_for(handle: str, people: Iterable[Person]) -> str:
    for p in people:
        if any(same_handle(handle, h) for h in p.handles):
            return p.name
    return handle


# ---- tools ----

def _n(args: Mapping, default: int) -> int:
    return int(args.get("n", default))


def recent(args: Mapping, ctx: ToolContext) -> Result:
    con = open_ro(chat_db(ctx))
    try:
        rows = con.execute(
            """select c.ROWID, c.chat_identifier, c.display_name, max(m.date), count(m.ROWID),
                      sum(case when m.is_from_me = 0 and m.is_read = 0 then 1 else 0 end)
               from chat c join chat_message_join j on j.chat_id = c.ROWID join message m on m.ROWID = j.message_id
               group by c.ROWID order by max(m.date) desc limit ?""", (_n(args, 5),)).fetchall()
    finally:
        con.close()
    named = contacts_gate(ctx) == "run"
    people = load_people(ctx) if named else []  # no contacts.read: no names
    chats = []
    for _, ident, display, last, _count, unread in rows:
        at = apple_time(last)
        name = display or name_for(ident, people)
        known = bool(display) or name != ident
        chats.append({"with": name if known else unnamed(ident, named), "named": known,
                      "last": at.isoformat() if at else None, "unread": int(unread or 0)})
    if not chats:
        return Result("There are no conversations in Messages on this Mac.", {"chats": []})
    unread = sum(c["unread"] for c in chats)
    return Result(recent_line(chats, named) + (f" {unread} unread." if unread else ""), {"chats": chats},
                  untrusted=True)


# The lead's review of abc6bcb1, SHOULD 2: a phone number or an address is never read aloud. A conversation with
# someone not in their contacts (or with contacts.read not on) is said as that, and counted.
NUMBER_WORDS = ("no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten")


def unnamed(handle: str, named: bool) -> str:
    """What she calls a conversation she can't name, never its number or address."""
    if not named:
        return "someone I can't name without your contacts"
    return "an address not in your contacts" if "@" in handle else "a number not in your contacts"


def recent_line(chats: list[dict], named: bool) -> str:
    names = [c["with"] for c in chats if c["named"]]
    others = len(chats) - len(names)
    if others:
        count = NUMBER_WORDS[others] if others < len(NUMBER_WORDS) else str(others)
        if not named:
            names.append(f"{count} I can't name without your contacts")
        elif others == 1:
            names.append(next(c["with"] for c in chats if not c["named"]))
        else:
            names.append(f"{count} from people you haven't saved")
    said = names[0] if len(names) == 1 else ", ".join(names[:-1]) + " and " + names[-1]
    return f"Your latest conversations: {said}."


def with_contact(args: Mapping, ctx: ToolContext) -> Result:
    person = find_person(ctx, args["contact"])
    con = open_ro(chat_db(ctx))
    try:
        handles = con.execute("select ROWID, id from handle").fetchall()
        ids = [rid for rid, h in handles if any(same_handle(h, mine) for mine in person.handles)]
        if not ids:
            return Result(f"I don't see any messages with {person.name}.", {"messages": []})
        marks = ",".join("?" * len(ids))
        rows = con.execute(
            f"""select m.date, m.is_from_me, m.text, m.attributedBody from message m
                where m.handle_id in ({marks}) or m.ROWID in (
                  select j.message_id from chat_message_join j join chat_handle_join ch on ch.chat_id = j.chat_id
                  where ch.handle_id in ({marks}) and (select count(*) from chat_handle_join x where x.chat_id = j.chat_id) = 1)
                order by m.date desc limit ?""",  # nosec B608: only '?' marks are formatted in
            (*ids, *ids, _n(args, 10))).fetchall()
    finally:
        con.close()
    messages = []
    for date, mine, text, body in reversed(rows):
        words = text if text else decode_body(body)
        if not words or words.strip() in ("", "\ufffc"):
            continue
        at = apple_time(date)
        messages.append({"from": "you" if mine else person.name, "text": words, "at": at.isoformat() if at else None})
    if not messages:
        return Result(f"I don't see any messages with {person.name}.", {"messages": []})
    return Result(f"The last {len(messages)} with {person.name}.", {"with": person.name, "messages": messages},
                  untrusted=True)


def unusual(handle: str) -> bool:
    """An address that could pass for another: anything outside plain ASCII letters, digits and address marks."""
    return not re.fullmatch(r"[A-Za-z0-9@._+\-() ]+", handle)


def prepare_send(args: dict, ctx: ToolContext) -> dict:
    """The contact resolved before the yes: the ask names them and their address, and the send uses exactly that."""
    person = find_person(ctx, args["to"])
    return {**args, "name": person.name, "handle": person.handles[0]}


def send(args: Mapping, ctx: ToolContext) -> Result:
    if "handle" not in args:  # only ever run after prepare_send, which put the address the person said yes to
        raise ToolError("I didn't send it: I hadn't checked who it goes to.")
    name = args.get("name") or args["handle"]
    ran = osascript(ctx, SEND_SCRIPT, args["handle"], args["text"], timeout=30)
    if ran.ok and "sent" in ran.out:
        return Result(f"Messages sent it to {name}.", {"to": name})
    raise ToolError(f"Messages didn't send it to {name}; nothing went out.")


def ask_send(args: Mapping) -> str:
    name, handle = args.get("name", args["to"]), args.get("handle", args["to"])
    to = name if name == handle else f"{name} ({handle})"
    warn = " That address has unusual characters in it; check it's really them." if unusual(handle) else ""
    return f"Send {to}: \u201c{args['text']}\u201d?{warn} Say yes and I will."


N = {"type": "integer", "minimum": 1, "maximum": MAX_N}
TOOLS = (
    Tool("messages_recent", "messages.read", "Your latest Messages conversations: who and when.", recent,
         schema({"n": N}), title="Read your latest conversations", permission="full_disk_access"),
    Tool("messages_with", "messages.read", "The last messages with a contact, read from Messages on the Mac.",
         with_contact, schema({"contact": {"type": "string", "minLength": 1, "maxLength": 120}, "n": N}, ["contact"]),
         title="Read your messages with someone", permission="full_disk_access",
         ask_line=lambda a: f"Read your messages with {a['contact']}? Say yes and I will.",
         # the lead's review of abc6bcb1, SHOULD 1: messages.read on, contacts.read ask first: held, asked, not refused
         also_uses=looks_up,
         also_ask_line=lambda a: f"Want me to look {a['contact']} up in your contacts and read your messages with "
                                 "them? Say yes and I will."),
    Tool("messages_send", "messages.send", "Send a message to a contact through Messages on the Mac.", send,
         schema({"to": {"type": "string", "minLength": 1, "maxLength": 120},
                 "text": {"type": "string", "minLength": 1, "maxLength": 2000}}, ["to", "text"]),
         kind="send", confirm=True, ask_line=ask_send, prepare=prepare_send, title="Send a message",
         permission="automation"),
)
