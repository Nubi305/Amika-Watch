"""Mail.app on the Mac, with whatever accounts Mail has (no Google or Microsoft setup): AppleScript through osascript.

- mail_unread     (mail.read, ask first): the inbox's unread count.
- mail_latest     (mail.read): the latest N messages, from a sender or with a subject; sender, subject, date, a
                  short preview.
- mail_today      (mail.read): today's mail, who wrote and about what.
- mail_draft      (mail.send, always confirmed): a reply drafted in Mail and opened for the person to read; nothing is
                  sent. It asks first all the same: what a mail said can steer her a turn later.
- mail_send       (mail.send, always confirmed): a reply sent by Mail, only on the person's yes. The ask names the
                  addresses Mail's reply really goes to (Reply-To included); sending refuses if they changed. Not
                  yet run on a real Mac: the scripts are checked against stubs only.

The scripts take the person's words as `argv`, never pasted into script text. Fields come back split by the ASCII
unit and record separators. Mail's text is someone else's: `untrusted` (bridge/hands); nothing is logged or kept.
A refusal of Automation (-1743) asks for that permission by name.
"""
from __future__ import annotations

from datetime import datetime, timedelta
from typing import Mapping

from ..sanitize import WITHHELD, steers
from . import Ran, Result, Tool, ToolContext, ToolError, clean_read, osascript, quoted, schema

US, RS = "\x1f", "\x1e"
PREVIEW = 200
SUBJECT_MAX = 120  # a subject she reads out or an app shows
ASK_SUBJECT, ASK_SENDER = 80, 60  # a stranger's words inside her question

# Mail's own text (a sender's name, a subject, an address, a body) never carries the separators the scripts frame
# fields with: each field goes through this first, so a subject can't forge another field.
FIELD = """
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

UNREAD = """on run argv
  tell application "Mail" to return (unread count of inbox) as text
end run"""

# Who a reply to message `id` really goes to: Mail builds the reply (Reply-To and all), its recipients are read off it
# and it is closed unsaved. Those addresses are what the ask line shows and what the digest holds; sending builds the
# reply again and refuses if they changed. Returns sender, subject, then the addresses, each ended by a record mark.
REPLY_TO = """on run argv
  set theId to (arg(argv, 1)) as integer
  tell application "Mail"
    set m to first message of inbox whose id is theId
    set r to reply m opening window false
    set out to ""
    repeat with p in ((to recipients of r) & (cc recipients of r) & (bcc recipients of r))
      set out to out & (my field(address of p)) & (character id 30)
    end repeat
    set subj to my field(subject of m)
    try
      close r saving no
    end try
    return (my field(sender of m)) & (character id 31) & subj & (character id 31) & out
  end tell
end run""" + FIELD

LATEST = """on run argv
  set wantFrom to arg(argv, 1)
  set wantSubject to arg(argv, 2)
  set n to (arg(argv, 3)) as integer
  set onlyToday to (arg(argv, 4)) is "1"
  set out to ""
  set got to 0
  set startOfDay to current date
  set time of startOfDay to 0
  tell application "Mail"
    repeat with m in (messages of inbox)
      if got is n then exit repeat
      set s to my field(sender of m)
      set subj to my field(subject of m)
      set d to date received of m
      if onlyToday and d < startOfDay then exit repeat
      if (wantFrom is "" or s contains wantFrom) and (wantSubject is "" or subj contains wantSubject) then
        set body to ""
        try
          set body to text 1 thru 200 of (content of m as text)
        on error
          try
            set body to content of m as text
          end try
        end try
        set body to my field(body)
        set out to out & (id of m as text) & (character id 31) & s & (character id 31) & subj & (character id 31) & ¬
          ((year of d) as text) & "-" & ((month of d as integer) as text) & "-" & ((day of d) as text) & "-" & ¬
          ((time of d) as text) & (character id 31) & ¬
          (read status of m as text) & (character id 31) & body & (character id 30)
        set got to got + 1
      end if
    end repeat
  end tell
  return out
end run""" + FIELD

REPLY = """on run argv
  set theId to (arg(argv, 1)) as integer
  set theText to arg(argv, 2)
  set sendIt to (arg(argv, 3)) is "1"
  set wanted to arg(argv, 4)
  tell application "Mail"
    set m to first message of inbox whose id is theId
    set r to reply m opening window (not sendIt)
    if sendIt then
      set got to ""
      repeat with p in ((to recipients of r) & (cc recipients of r) & (bcc recipients of r))
        set got to got & (my field(address of p)) & (character id 30)
      end repeat
      if got is not wanted then
        try
          close r saving no
        end try
        return "changed"
      end if
    end if
    set content of r to theText
    if sendIt then
      send r
      return "sent"
    end if
  end tell
  return "drafted"
end run""" + FIELD


def _osa(ctx: ToolContext, script: str, *argv: str) -> Ran:
    return osascript(ctx, script, *argv, timeout=60)


def parse_messages(out: str) -> list[dict]:
    found = []
    for record in out.split(RS):
        parts = record.strip("\n").split(US)
        if len(parts) != 6:  # a forged separator: the record is skipped, not misread
            continue
        mid, sender, subject, stamp, read, body = parts
        sender, subject = _plain(sender), _shown(_plain(subject), SUBJECT_MAX)
        at = local_time(stamp)
        found.append({"id": int(mid) if mid.isdigit() else mid, "from": sender, "subject": subject, "at": at,
                      "unread": read.strip().lower() == "false", "preview": _shown(" ".join(_plain(" ".join(body.split())).split()), PREVIEW)})
    return found


def local_time(stamp: str):
    """Mail's date as the script gives it: year-month-day-seconds of the day, Mac local time (no locale words)."""
    try:
        y, mo, d, secs = (int(x) for x in stamp.strip().split("-"))
        return (datetime(y, mo, d) + timedelta(seconds=secs)).isoformat()
    except ValueError:
        return None


def _plain(text: str) -> str:
    """A field without control characters (the separators, the C0 and C1 controls) or bidi and hidden ones."""
    return clean_read("".join(ch for ch in text if ch >= " " and not "\x7f" <= ch <= "\x9f")).strip()


def _shown(text: str, limit: int) -> str:
    """Someone else's field as she says it: cut, and withheld when it reads like orders to an AI (bridge/sanitize)."""
    if steers(text):
        return WITHHELD
    return text if len(text) <= limit else text[: limit - 1].rstrip() + "\u2026"


def _who(sender: str) -> str:
    name = sender.split("<")[0].strip().strip('"')
    return name or sender


def unread(args: Mapping, ctx: ToolContext) -> Result:
    ran = _osa(ctx, UNREAD)
    if not ran.ok or not ran.out.strip().isdigit():
        raise ToolError("Mail didn't tell me how many are unread.")
    n = int(ran.out.strip())
    return Result("No unread mail." if n == 0 else f"{n} unread in your inbox.", {"unread": n})


def _list(ctx: ToolContext, sender: str, subject: str, n: int, today: bool) -> list[dict]:
    ran = _osa(ctx, LATEST, sender, subject, str(n), "1" if today else "0")
    if not ran.ok:
        raise ToolError("Mail didn't give me your messages just now.")
    return parse_messages(ran.out)


def latest(args: Mapping, ctx: ToolContext) -> Result:
    mails = _list(ctx, args.get("sender", ""), args.get("subject", ""), int(args.get("n", 5)), False)
    if not mails:
        return Result("I didn't find any mail like that in your inbox.", {"messages": []})
    lines = "; ".join(f"{_who(m['from'])}: {m['subject']}" for m in mails)
    return Result(f"{len(mails)} in your inbox. {lines}.", {"messages": mails}, untrusted=True)


def today(args: Mapping, ctx: ToolContext) -> Result:
    mails = _list(ctx, "", "", int(args.get("n", 30)), True)
    if not mails:
        return Result("Nothing new in your inbox today.", {"messages": []})
    senders: list[str] = []
    for m in mails:
        who = _who(m["from"])
        if who not in senders:
            senders.append(who)
    unread_n = sum(1 for m in mails if m["unread"])
    line = (f"{len(mails)} today" + (f", {unread_n} unread" if unread_n else "") + ". From " +
            ", ".join(senders[:5]) + (" and others." if len(senders) > 5 else "."))
    return Result(line, {"messages": mails}, untrusted=True)


def _wanted(recipients) -> str:
    return "".join(f"{a}{RS}" for a in recipients)


def _reply(args: Mapping, ctx: ToolContext, send_it: bool) -> Ran:
    wanted = _wanted(args.get("recipients", ())) if send_it else ""
    return _osa(ctx, REPLY, str(args["message_id"]), args["text"], "1" if send_it else "0", wanted)


def draft(args: Mapping, ctx: ToolContext) -> Result:
    ran = _reply(args, ctx, False)
    if ran.ok and "drafted" in ran.out:
        return Result("The reply is open in Mail for you to read. I haven't sent it.", {"drafted": True})
    raise ToolError("Mail didn't open a reply; nothing was drafted.")


def _address(sender: str) -> str:
    inside = sender.rpartition("<")[2].partition(">")[0] if "<" in sender else sender
    return inside.strip().lower()


def prepare_reply(args: dict, ctx: ToolContext) -> dict:
    """The reply as Mail builds it: its real recipients (a Reply-To included), read before the ask."""
    ran = _osa(ctx, REPLY_TO, str(args["message_id"]))
    parts = ran.out.strip("\n").split(US)
    if not ran.ok or len(parts) != 3:  # a field that forged a separator: nothing is trusted from it
        raise ToolError("I couldn't find that mail in your inbox, so I haven't sent anything.")
    sender, subject, addresses = _plain(parts[0]), _plain(parts[1]), parts[2]
    recipients = [a.strip() for a in addresses.split(RS) if a.strip()]
    if not sender or not recipients or any(_plain(a) != a or " " in a or "@" not in a for a in recipients):
        raise ToolError("I couldn't find that mail in your inbox, so I haven't sent anything.")
    return {**args, "sender": sender, "subject": subject, "recipients": recipients}


def _ask(args: Mapping, verb: str) -> str:
    """The question before a reply: who it goes to and its whole text. The mail's own words (its subject, its sender)
    are cut and quoted, so a subject that reads like her question can't stand in for it."""
    recipients = list(args.get("recipients", ()))
    to = ", ".join(recipients) if recipients else "them"
    about = f" about {quoted(_shown(args['subject'], ASK_SUBJECT), ASK_SUBJECT)}" if args.get("subject") else ""
    line = f"{verb} {to} this reply{about}: {quoted(args['text'])}?"
    sender = args.get("sender", "")
    if sender and any(a.lower() != _address(sender) for a in recipients):
        line += (f" That isn't who wrote it ({quoted(_shown(_who(sender), ASK_SENDER), ASK_SENDER)}): their mail asks "
                 "for replies to go there.")
    return line


def ask_reply(args: Mapping) -> str:
    return _ask(args, "Send") + " Say yes and I will."


def ask_draft(args: Mapping) -> str:
    return _ask(args, "Open in Mail, to") + " I won't send it. Say yes and I will."


def send(args: Mapping, ctx: ToolContext) -> Result:
    if not args.get("recipients"):
        raise ToolError("I didn't send it: I hadn't checked who it goes to.")
    ran = _reply(args, ctx, True)
    if ran.ok and "changed" in ran.out:
        raise ToolError("I didn't send it: Mail would have sent it to someone other than who I asked you about.")
    if ran.ok and "sent" in ran.out:
        return Result(f"Mail sent your reply to {', '.join(args['recipients'])}.", {"sent": True})
    raise ToolError("Mail didn't send it; nothing went out.")


N = {"type": "integer", "minimum": 1, "maximum": 50}
FIELD = {"type": "string", "maxLength": 200}
REPLY_ARGS = schema({"message_id": {"type": "integer", "minimum": 0},
                     "text": {"type": "string", "minLength": 1, "maxLength": 10000}}, ["message_id", "text"])
TOOLS = (
    Tool("mail_unread", "mail.read", "How many unread messages are in Mail's inbox.", unread, schema({}),
         title="Count your unread mail", permission="automation"),
    Tool("mail_latest", "mail.read", "The latest mail in Mail's inbox, from a sender or with a subject.", latest,
         schema({"sender": FIELD, "subject": FIELD, "n": N}), title="Read your latest mail", permission="automation"),
    Tool("mail_today", "mail.read", "A summary of today's mail in Mail's inbox.", today, schema({"n": N}),
         title="Sum up today's mail", permission="automation"),
    Tool("mail_draft", "mail.send", "Draft a reply in Mail and open it; nothing is sent.", draft, REPLY_ARGS,
         kind="act", confirm=True, title="Draft a reply in Mail", permission="automation", ask_line=ask_draft,
         prepare=prepare_reply),
    Tool("mail_send", "mail.send", "Send a reply with Mail.", send, REPLY_ARGS, kind="send", confirm=True,
         title="Send a mail reply", permission="automation", ask_line=ask_reply, prepare=prepare_reply),
)
