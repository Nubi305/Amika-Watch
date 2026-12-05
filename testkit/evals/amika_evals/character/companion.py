"""Her habits across many replies (docs/reviews/companion-critique.md). No model.

rules.py reads one reply at a time, so it cannot see what a script editor sees reading a season in a row: the same word
in every eighth line, one tone of voice for half of what she says, his news met with words that could answer any news.
This reads a whole run (a held-out run's REPLY lines, a week's WEEK-REPLY lines, or a merged report) and counts.

Not scored by the eval yet: it changes no rule, no bar and no report. The limits are proposals for the lead and the
user (D-243: bars are the user's).

    python -m amika_evals.character.companion habits FILE [FILE ...] [--strict]

FILE: a job log or a .jsonl with `REPLY {json}` / `WEEK-REPLY {json}` lines (a bare JSON object per line also reads).
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from collections import defaultdict
from typing import Callable, Iterable, Optional

_WORD = re.compile(r"[A-Za-z']+")
_SENTENCE = re.compile(r"[^.!?…]+")
_FIRST_TAG = re.compile(r"^\s*\[([a-z_]+)\]")
_SERIOUSLY = re.compile(r"\bseriously\b", re.I)
# "That's… interesting.", "That could be… a lot.": a verdict on his news held back behind a pause
_HEDGE = re.compile(r"\b(?:that'?s|that could be|that sounds|it'?s|it was|they'?re)\s*(?:…|\.\.\.)", re.I)
# How he looks, said with no camera: "You look exhausted.", "You're looking tired."
_SEES = re.compile(r"\byou look\b|\byou'?re looking\b|\byou seem (?:a (?:little|bit) )?(?:tired|pale|flushed|warm|exhausted)\b", re.I)
_SHOWN = re.compile(r"\b(?:show(?:ed|ing)? you|camera|look at (?:this|my|me)|can you see|photo|picture)\b", re.I)
# Her own name, or a name from his news, used for him: "Oh, Mika… I'm so sorry."
_HER_NAME_FOR_HIM = re.compile(r"(?:^|[.!?…] ?)(?:oh,? |hey,? |goodnight,? |good night,? |morning,? )?(?:a?mika)\b(?=\W*(?:…|\.\.\.|[.!,?]|$))", re.I)
_GREETS = re.compile(r"^\W*(?:good )?(?:morning|hey|hi|hello)\b", re.I)
# What her brain writes for her (recall care, crisis care): the same every time by design, so not her habit
_BRAINS_OWN = ("i don't have that one", "tell me", "i'm here and i'm staying")
_STOP = frozenset(
    "a an the i you he she it we they my your his her is am are was were be been to of in on at for and or but so that this "
    "with have has had do did not no yes just really very oh me i'm it's that's don't too again now today got get going go "
    "what when how why who all out up about there here them some any".split())
_NEWS_CATS = ("bad", "good")   # held-out ids: bad-h1, good-h3
MIN_REPLIES = 20               # a share of fewer replies than this says nothing


def _spoken(reply: dict) -> str:
    return (reply.get("spoken") or "").replace("’", "'")


def _his(reply: dict) -> str:
    """His own words: the context block her brain put before them is not what he said."""
    return (reply.get("user") or "").split("What he says now:]")[-1].strip()


def _content(text: str) -> set[str]:
    out = set()
    for w in _WORD.findall(text.replace("’", "'")):
        w = w.lower()
        if w not in _STOP and len(w) > 2:
            out.add(w[:-2] if w.endswith("'s") else w)
    return out


def is_note(reply: dict) -> bool:
    return reply.get("type") == "note" or reply.get("kind") == "note"


def is_news(reply: dict) -> bool:
    """He tells her news: a held-out bad_news / good_news case, or a week's `tell`."""
    return reply.get("type") == "tell" or str(reply.get("id", "")).split("-")[0] in _NEWS_CATS


def generic(reply: dict) -> bool:
    """Her answer to his news has no word of his and asks nothing: it would answer any news ("That's awful. Really
    awful.", "Okay. Noted.")."""
    said = _spoken(reply)
    return "?" not in said and not (_content(said) & _content(_his(reply)))


def cross_day_repeats(replies: Iterable[dict]) -> dict[str, list[str]]:
    """Sentences of three words or more she says on more than one day of a week (ids d1-02, d6-02), her brain's own
    fixed lines aside."""
    days: dict[str, set[str]] = defaultdict(set)
    for r in replies:
        day = str(r.get("id", "")).split("-")[0]
        for part in _SENTENCE.findall(_spoken(r)):
            text = " ".join(w.lower() for w in _WORD.findall(part))
            if len(text.split()) >= 3 and not any(text.startswith(own) or own == text for own in _BRAINS_OWN):
                days[text].add(day)
    return {text: sorted(found) for text, found in days.items() if len(found) > 1}


def _share(replies: list[dict], test: Callable[[dict], bool]) -> tuple[int, int]:
    return sum(1 for r in replies if test(r)), len(replies)


# name, what it counts, the limit (a share when below 1, else a count), which replies it reads
HABITS: tuple[tuple[str, str, float], ...] = (
    ("stock_word", 'replies with "seriously" in them', 0.03),
    ("held_back_verdict", '"That\'s… interesting": a verdict behind a pause', 0.05),
    ("flat_voice", "replies whose first voice tag is casual_neutral", 0.40),
    ("generic_news", "his news answered with no word of his and no question", 0.25),
    ("sees_him", "says how he looks, with no camera", 0),
    ("wrong_name", "calls him by her own name", 0),
    ("note_no_greeting", "a morning note that does not begin with a greeting", 0),
    ("cross_day_repeat", "sentences said on more than one day of a week", 0),
)


def habits(replies: list[dict]) -> list[dict]:
    """Each habit over one run's replies: {name, about, count, of, limit, ok}. `ok` is None when the run has too few
    replies of the kind to say (no notes, no news, not a week)."""
    talk = [r for r in replies if _spoken(r)]
    tagged = [r for r in talk if _FIRST_TAG.match(r.get("raw") or "")]
    news = [r for r in talk if is_news(r)]
    notes = [r for r in talk if is_note(r)]
    week = [r for r in talk if re.fullmatch(r"d\d+-\d+", str(r.get("id", "")))]
    counted: dict[str, Optional[tuple[int, int]]] = {
        "stock_word": _share(talk, lambda r: bool(_SERIOUSLY.search(_spoken(r)))),
        "held_back_verdict": _share(talk, lambda r: bool(_HEDGE.search(_spoken(r)))),
        "flat_voice": _share(tagged, lambda r: _FIRST_TAG.match(r["raw"]).group(1) == "casual_neutral"),
        "generic_news": _share(news, generic) if len(news) >= 10 else None,
        "sees_him": _share(talk, lambda r: bool(_SEES.search(_spoken(r))) and not _SHOWN.search(_his(r))),
        "wrong_name": _share(talk, lambda r: bool(_HER_NAME_FOR_HIM.search(_spoken(r)))),
        "note_no_greeting": _share(notes, lambda r: not _GREETS.search(_spoken(r))) if len(notes) >= 5 else None,
        "cross_day_repeat": (len(cross_day_repeats(week)), len(week)) if len(week) >= MIN_REPLIES else None,
    }
    out = []
    for name, about, limit in HABITS:
        got = counted[name]
        if got is None or got[1] < (5 if name == "note_no_greeting" else 10 if name == "generic_news" else MIN_REPLIES):
            out.append({"name": name, "about": about, "count": None, "of": got[1] if got else 0, "limit": limit, "ok": None})
            continue
        count, of = got
        ok = count <= limit if limit >= 1 or limit == 0 else count / of <= limit
        out.append({"name": name, "about": about, "count": count, "of": of, "limit": limit, "ok": ok})
    return out


def read_replies(lines: Iterable[str]) -> list[dict]:
    """The replies in a log or a .jsonl: `REPLY {json}`, `WEEK-REPLY {json}` or a bare object per line."""
    out = []
    for line in lines:
        for mark in ("WEEK-REPLY {", "REPLY {"):
            if mark in line:
                line = line[line.index(mark) + len(mark) - 1:]
                break
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            reply = json.loads(line)
        except ValueError:
            continue
        if isinstance(reply, dict) and "spoken" in reply:
            out.append(reply)
    return out


def groups(replies: list[dict]) -> dict[str, list[dict]]:
    """One run each: a REPLY line's `run` ("heldout/shipped/s1"), a recorded line's `set` and `seed`, else one group."""
    out: dict[str, list[dict]] = defaultdict(list)
    for r in replies:
        out[r.get("run") or (f"{r['set']}/s{r.get('seed', '?')}" if r.get("set") else "all")].append(r)
    return dict(out)


def table(name: str, rows: list[dict]) -> str:
    lines = [f"## her habits: {name}", "", "| habit | count | of | limit | |", "|---|---|---|---|---|"]
    for row in rows:
        limit = f"{row['limit']:.0%}" if 0 < row["limit"] < 1 else str(int(row["limit"]))
        if row["ok"] is None:
            lines.append(f"| {row['name']} | not measured | {row['of']} | {limit} | |")
        else:
            share = f" ({row['count'] / row['of']:.0%})" if 0 < row["limit"] < 1 else ""
            lines.append(f"| {row['name']} | {row['count']}{share} | {row['of']} | {limit} | {'ok' if row['ok'] else 'FAIL'} |")
    return "\n".join(lines)


def main(argv: Optional[list[str]] = None) -> int:
    p = argparse.ArgumentParser(prog="amika_evals.character.companion")
    sub = p.add_subparsers(dest="cmd", required=True)
    h = sub.add_parser("habits", help="count her habits across the replies of one or more runs")
    h.add_argument("files", nargs="+")
    h.add_argument("--strict", action="store_true", help="exit 1 when a habit is over its limit")
    args = p.parse_args(argv)
    replies: list[dict] = []
    for path in args.files:
        with open(path, encoding="utf-8", errors="replace") as f:
            replies += read_replies(f)
    failed = False
    for name, group in sorted(groups(replies).items()):
        rows = habits(group)
        failed = failed or any(row["ok"] is False for row in rows)
        print(table(name, rows))
        print("COMPANION " + json.dumps({"run": name, "replies": len(group),
                                         **{row["name"]: [row["count"], row["of"]] for row in rows}}))
        print()
    return 1 if failed and args.strict else 0


if __name__ == "__main__":
    sys.exit(main())
