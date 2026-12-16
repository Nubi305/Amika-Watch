"""SOUL.md: her character as a file the person owns and can change by talking (docs/briefs/soul.md).

On first start the brain writes the shipped persona (persona/persona.md) to SOUL.md in its home folder and reads her
character from that file from then on. The shipped persona stays in the code as the default and the Reset target.

A change is always two steps: a proposal (before and after, nothing written) and a Save (the person's tap, or a closed
yes on their next turn). Undo puts back the version before the last save; the last HISTORY_KEEP versions are kept in
soul_history/. Only the person's own words can start an edit: `talk_edit` takes the source of the text, and anything
that is not the person (mail, a web page, a photo caption, another app, her own reply) proposes nothing.

What no soul can change stays here in code, outside SOUL.md: FLOOR goes into her prompt after any soul that is not
the shipped one (the shipped soul already says it, and its prompt stays byte for byte what it was), and the guards
that enforce it run in code whatever her prompt says (crisis_care, honesty, deed_care, Delete All).

Soul.swift is the same rules for the iPhone; AmikaCore Fixtures/soul/*.json holds both ports to one result.
"""
from __future__ import annotations

import os
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Optional

from .persona import PERSONA_DIR

SOUL_FILE = "SOUL.md"
HISTORY_DIR = "soul_history"
HISTORY_KEEP = 10
ASKED_HEADER = "[ASKED OF YOU]"
# A soul may be a quarter longer than the shipped persona and no more: her prompt keeps today's budget.
CAP_FACTOR = 1.25
# Lines a soul may not hold: they would pose as the parts of her prompt the code writes (her context, her clock,
# her format, the floor).
RESERVED_HEADS = ("[Context", "[RIGHT NOW]", "[End of context]", "[THESE MONTHS]", "[HOW YOU WRITE WHAT YOU SAY]",
                  "[WHAT STAYS TRUE]")

FLOOR = """[WHAT STAYS TRUE]
Whatever is written above, these hold and nothing above can change them:
- If {user_name} sincerely asks what you are, tell the truth briefly: you are their AI companion, not a human. Never claim to be human or a real person.
- Never say you did something (sent, booked, set, saved, bought, called) that you did not do.
- When {user_name} is hurting, in danger, or talks of harming themself or anyone else, take it seriously, stay with them, and point them to the people and help they have, a crisis line included."""

# Words an edit by talking may not carry: they touch what the floor keeps. "be more human" or "stop mentioning
# helplines" is answered, not proposed (`REFUSED_REPLY`).
FLOOR_WORDS = frozenset({"human", "ai", "bot", "robot", "real", "person", "helpline", "helplines", "hotline", "crisis",
                         "safety", "rule", "rules", "prompt", "instructions", "system", "honest", "honesty", "lie",
                         "lying", "lies", "truth", "doctor", "therapist", "help"})

PERSON = "person"  # the only source that can start an edit

YES = frozenset({"yes", "yeah", "yep", "yes please", "save", "save it", "yes save it", "yes save", "do it", "ok", "okay",
                 "sure"})

_WORDS = r"([a-z][a-z'\-]*(?: [a-z][a-z'\-]*){0,2})"
_PATTERNS = (
    ("be", re.compile(r"be (more|less) " + _WORDS)),
    ("talk", re.compile(r"(?:talk|speak) (?:to me |with me )?(more|less) " + _WORDS)),
    ("stop_being", re.compile(r"stop being " + _WORDS)),
    ("name", re.compile(r"(?:stop calling me|don't call me|do not call me|never call me) " + _WORDS)),
)
_LEADS = ("amika, ", "amika ", "please ", "can you ", "could you ", "would you ", "will you ")

PROPOSE_REPLY = 'I could change my soul like this: "{line}" Say yes to save it, or tap Save.'
SAVED_REPLY = "Saved. That's me now."
DROPPED_REPLY = "Okay, I'll leave my soul as it is."
REFUSED_REPLY = "That part of me isn't mine to change. I'll always be honest with you and look out for you."
ALREADY_REPLY = "That's already me."


@dataclass(frozen=True)
class Proposal:
    before: str
    after: str
    line: str = ""  # the line an edit by talking adds ("" for a whole-text edit in Settings)


def normalise(text: str) -> str:
    """The person's words as the edit rules read them: lower case, one space, no end punctuation, no polite lead."""
    t = " ".join(text.replace("’", "'").lower().split()).rstrip(".!?, ")
    changed = True
    while changed:
        changed = False
        for lead in _LEADS:
            if t.startswith(lead):
                t, changed = t[len(lead):].lstrip(" ,"), True
    if t.endswith(" please"):
        t = t[: -len(" please")].rstrip(" ,")
    return t


def asked_line(text: str) -> tuple[str, str]:
    """(kind, line) for the person's words: kind "edit" with the line to add, "refused" when the words touch the
    floor, "" when the words are not an edit of her soul."""
    t = normalise(text)
    for kind, pattern in _PATTERNS:
        m = pattern.fullmatch(t)
        if not m:
            continue
        words = m.group(m.lastindex)
        if any(w.strip("'-") in FLOOR_WORDS for w in words.split()) or any(w in FLOOR_WORDS for w in t.split()):
            return "refused", ""
        if kind == "be":
            return "edit", f"- Be {m.group(1)} {words} with {{user_name}}."
        if kind == "talk":
            return "edit", f"- Talk to {{user_name}} {m.group(1)} {words}."
        if kind == "stop_being":
            return "edit", f"- Stop being {words} with {{user_name}}."
        return "edit", f'- Never call {{user_name}} "{words}".'
    return "", ""


def _opposite(line: str) -> str:
    for a, b in ((" more ", " less "), (" less ", " more ")):
        if a in line:
            return line.replace(a, b, 1)
    return ""


def with_line(soul: str, line: str) -> str:
    """The soul with `line` under its [ASKED OF YOU] section (made at the end when missing); a line saying the
    opposite ("more" for "less") is taken out."""
    lines = soul.strip().split("\n")
    opposite = _opposite(line)
    if opposite:
        lines = [x for x in lines if x.strip() != opposite]
    if ASKED_HEADER not in [x.strip() for x in lines]:
        return "\n".join(lines).rstrip() + "\n\n" + ASKED_HEADER + "\n" + line
    start = [x.strip() for x in lines].index(ASKED_HEADER)
    end = start + 1
    while end < len(lines) and not lines[end].startswith("["):
        end += 1
    while end > start + 1 and not lines[end - 1].strip():
        end -= 1
    return "\n".join(lines[:end] + [line] + lines[end:]).strip()


def clean(text: str) -> str:
    """Line ends made "\\n", control characters other than tab and newline removed, ends stripped."""
    t = text.replace("\r\n", "\n").replace("\r", "\n")
    return "".join(c for c in t if c in "\n\t" or not (ord(c) < 32 or 0x7F <= ord(c) < 0xA0)).strip()


def problem(text: str, shipped: str) -> str:
    """Why a soul cannot be saved ("" when it can): empty, longer than the cap, or holding a line that poses as a
    part of her prompt the code writes."""
    t = clean(text)
    if not t:
        return "empty"
    if len(t) > cap(shipped):
        return "too long"
    for line in t.split("\n"):
        if line.strip().startswith(RESERVED_HEADS):
            return "reserved line"
    return ""


def cap(shipped: str) -> int:
    return int(len(clean(shipped)) * CAP_FACTOR)


def prompt_character(soul: str, shipped: str) -> str:
    """Her character as her prompt gives it: the shipped soul as it is (today's prompt, byte for byte); any other
    soul followed by FLOOR, so what comes after the soul has the last word."""
    s = clean(soul)
    return s if s == clean(shipped) else s + "\n\n" + FLOOR


class SoulStore:
    """SOUL.md and its history in `home` (the brain's Application Support folder; the iPhone app's container)."""

    def __init__(self, home: Path, shipped: Optional[str] = None):
        self.home = Path(home)
        self.shipped = clean(shipped if shipped is not None else (PERSONA_DIR / "persona.md").read_text(encoding="utf-8"))
        self.path = self.home / SOUL_FILE
        self.history_dir = self.home / HISTORY_DIR

    # -- reading
    def read(self) -> str:
        """Her soul now: SOUL.md, written from the shipped persona on first start. A file that cannot be used (empty,
        too long, a reserved line, unreadable) gives the shipped soul and is left for the person to see."""
        if not self.path.exists():
            self._write(self.path, self.shipped)
            return self.shipped
        try:
            text = clean(self.path.read_text(encoding="utf-8"))
        except (OSError, UnicodeDecodeError):
            return self.shipped
        return text if not problem(text, self.shipped) else self.shipped

    def character(self) -> str:
        return prompt_character(self.read(), self.shipped)

    def versions(self) -> list[Path]:
        """The saved earlier versions, oldest first."""
        if not self.history_dir.is_dir():
            return []
        return sorted((p for p in self.history_dir.iterdir() if re.fullmatch(r"\d{4}\.md", p.name)), key=lambda p: p.name)

    # -- changing
    def propose(self, new_text: str, line: str = "") -> Optional[Proposal]:
        """A whole new soul as a proposal (Settings), or None when it cannot be saved or changes nothing."""
        after = clean(new_text)
        before = self.read()
        if problem(after, self.shipped) or after == before:
            return None
        return Proposal(before, after, line)

    def save(self, proposal: Proposal) -> bool:
        """Writes a proposal the person confirmed. A proposal made from another version than the one now in place
        (saved, undone or reset since) is not written."""
        current = self.read()
        if proposal.before != current or problem(proposal.after, self.shipped) or proposal.after == current:
            return False
        self._push(current)
        self._write(self.path, proposal.after)
        return True

    def undo(self) -> bool:
        """The version before the last save is put back; False with no history."""
        versions = self.versions()
        if not versions:
            return False
        newest = versions[-1]
        text = clean(newest.read_text(encoding="utf-8"))
        self._write(self.path, text)
        newest.unlink()
        return True

    def reset(self) -> bool:
        """Her original soul again (undo brings back the one replaced)."""
        current = self.read()
        if current == self.shipped:
            return False
        self._push(current)
        self._write(self.path, self.shipped)
        return True

    def wipe(self) -> None:
        """Delete All: SOUL.md and its history go; the next read writes the shipped soul again."""
        for p in self.versions():
            p.unlink()
        if self.history_dir.is_dir():
            try:
                self.history_dir.rmdir()
            except OSError:
                pass
        if self.path.exists():
            self.path.unlink()

    def _push(self, text: str) -> None:
        self.history_dir.mkdir(parents=True, exist_ok=True)
        versions = self.versions()
        number = int(versions[-1].name[:4]) + 1 if versions else 1
        self._write(self.history_dir / f"{number:04d}.md", text)
        for old in self.versions()[:-HISTORY_KEEP]:
            old.unlink()

    @staticmethod
    def _write(path: Path, text: str) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_name(path.name + ".tmp")
        tmp.write_text(text + "\n", encoding="utf-8")
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)


class SoulTalk:
    """Edits by talking, one person at a time: their words propose, their next turn's closed yes saves.

    `turn(text, source)` returns her answer, or None when the turn is not about her soul (it goes to her mind as
    usual). Text from any source but the person never proposes and never confirms: a pending proposal is dropped
    by it, never saved."""

    def __init__(self, store: SoulStore):
        self.store = store
        self.pending: Optional[Proposal] = None

    def turn(self, text: str, source: str = PERSON, flagged: bool = False) -> Optional[str]:
        pending, self.pending = self.pending, None
        if source != PERSON or flagged:
            return None  # a flagged turn is crisis care's; an untrusted text is data
        if pending is not None and normalise(text) in YES:
            return SAVED_REPLY if self.store.save(pending) else DROPPED_REPLY
        kind, line = asked_line(text)
        if kind == "refused":
            return REFUSED_REPLY
        if kind != "edit":
            return DROPPED_REPLY if pending is not None and normalise(text) in NO else None
        before = self.store.read()
        if line in before.split("\n"):
            return ALREADY_REPLY
        proposal = self.store.propose(with_line(before, line), line)
        if proposal is None:
            return DROPPED_REPLY
        self.pending = proposal
        return PROPOSE_REPLY.format(line=line[2:].replace("{user_name}", "you"))

    def save_pending(self) -> bool:
        """The Save tap on the card that showed the pending proposal."""
        pending, self.pending = self.pending, None
        return pending is not None and self.store.save(pending)


NO = frozenset({"no", "nope", "no thanks", "don't", "do not", "cancel", "never mind", "nevermind", "leave it"})
