"""Digest building (spec 4.9): the ordering and cutting rules, and the mock threads (DIGEST_MODE=mock).

Gmail/Outlook fetching is in mail_sources.py, classification in triage_llm.py, the live feed in messages.py (M5).
"""
from __future__ import annotations

import hashlib
import json
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from typing import Iterable

from .sanitize import steers
from .schemas import SNIPPET_MAX, DigestItem, DigestResponse, DigestSection

WATCH_MAX, PHONE_MAX = 10, 50
WATCH_SNIPPET = 120  # spec 4.9: "only snippet 120 chars" on the Watch
_ORDER = {"NEEDS_REPLY": 0, "WAITING": 1, "SUSPICIOUS": 2, "DONE": 3}
_PRIORITY = {"high": 0, "medium": 1, "low": 2}
# Spec 18.4 / 24.1: the digest's sections, in this order. Always all of them (an empty one is hidden by the apps);
# calendar and reminders join later (the context piece). "suspicious" (D-53) is the warning section.
SECTIONS = (("needs_reply", "NEEDS REPLY", "NEEDS_REPLY"), ("waiting", "WAITING", "WAITING"),
            ("suspicious", "SUSPICIOUS", "SUSPICIOUS"), ("done", "DONE", "DONE"))


def sections_for(shown: list[DigestItem]) -> list[DigestSection]:
    return [DigestSection(kind=kind, title=title, item_ids=[i.id for i in shown if i.urgency == urgency])
            for kind, title, urgency in SECTIONS]


def cut(text: str, limit: int) -> str:
    text = " ".join(text.split())
    return text if len(text) <= limit else text[: limit - 1].rstrip() + "…"


def order_items(items: Iterable[DigestItem]) -> list[DigestItem]:
    """Dedup by id (the newest copy wins), then NEEDS_REPLY (high priority first), WAITING, SUSPICIOUS, DONE; newest
    first within each."""
    newest: dict[str, DigestItem] = {}
    for item in items:
        kept = newest.get(item.id)
        if kept is None or item.received_at > kept.received_at:
            newest[item.id] = item
    by_time = sorted(newest.values(), key=lambda i: i.received_at, reverse=True)
    return sorted(by_time, key=lambda i: (_ORDER[i.urgency], _PRIORITY[i.priority] if i.urgency == "NEEDS_REPLY" else 0))


def spoken_name(item: DigestItem, whole_name: bool = False) -> str:
    """How she names one message aloud or to the model: "Sarah about dinner". From a sender the user has never
    written to (D-59 b) the subject is left out, whatever it says: "a message from Sarah" (first word of the name,
    24 characters at most: the name is the stranger's own text too). The same for a known sender whose message gives
    her orders (sanitize.steers)."""
    words = item.sender_name.split()
    first = cut(words[0], 24) if words else "someone"
    if not item.sender_known or steers(item.subject, item.snippet):
        return f"a message from {'someone' if steers(item.sender_name) else first}"
    return f"{item.sender_name if whole_name else first} about {cut(item.subject, 40)}"


def summary_line(items: list[DigestItem]) -> str:
    """What she says after the time (the Watch says the time itself, in the user's 12h/24h format). Only NEEDS_REPLY
    is counted and named: a SUSPICIOUS message's sender and subject are never part of what she speaks (D-53), and
    neither is the subject of mail from a sender the user has never written to (D-59 b)."""
    needing = [i for i in items if i.urgency == "NEEDS_REPLY"]
    if not needing:
        return "All caught up. Nothing needs you."
    named = ", ".join(spoken_name(i) for i in needing[:3])
    extra = f", and {len(needing) - 3} more" if len(needing) > 3 else ""
    return f"You have {len(needing)} that need{'s' if len(needing) == 1 else ''} you: {named}{extra}."


def build_digest(items: Iterable[DigestItem], now: datetime, device: str, source_status: dict[str, str] | None = None,
                 summary: str | None = None) -> DigestResponse:
    """`source_status` (live mode) is part of the digest id, so a "Gmail disconnected" badge alone changes the ETag.
    `summary` replaces the spoken line (e.g. while the first fetch is still running)."""
    ordered = order_items(items)
    limit = WATCH_MAX if device == "watch" else PHONE_MAX
    snippet_max = WATCH_SNIPPET if device == "watch" else SNIPPET_MAX
    shown = [i.model_copy(update={"snippet": cut(i.snippet, snippet_max)}) for i in ordered[:limit]]
    content = json.dumps([i.model_dump() for i in shown] + ([source_status] if source_status else []), sort_keys=True)
    return DigestResponse(
        digest_id=hashlib.sha256(content.encode()).hexdigest()[:16],
        timestamp=now.isoformat(timespec="seconds"),
        needs_reply_count=sum(1 for i in ordered if i.urgency == "NEEDS_REPLY"),
        waiting_count=sum(1 for i in ordered if i.urgency == "WAITING"),
        items=shown,
        summary=summary if summary is not None else summary_line(ordered),
        more_count=max(0, len(ordered) - limit),
        source_status=dict(source_status or {}),
        sections=sections_for(shown),
        alert_count=sum(1 for i in ordered if i.urgency == "NEEDS_REPLY" and i.sender_known),
    )


@dataclass
class MockInbox:
    """Made-up threads for the mock digest (spec 8.1: "use mock data if Gmail not connected")."""

    now: datetime
    replied: set[str] = field(default_factory=set)

    def items(self) -> list[DigestItem]:
        def ago(minutes: int) -> str:
            return (self.now - timedelta(minutes=minutes)).isoformat(timespec="seconds")

        raw = [
            ("mock-g-1", "Sarah Lee", "sarah@example.com", "dinner", "Are we still on for dinner tonight at 7? Let me know before 5.",
             "NEEDS_REPLY", "Asks a question with a deadline today", "Yes, 7 works. See you there.", 35, "gmail", "high", False),
            ("mock-o-2", "Mike Chen", "mike@example.org", "code review", "Can you look at the PR before tomorrow's standup?",
             "NEEDS_REPLY", "Requests an action", "I'll review it tonight.", 90, "outlook", "medium", False),
            ("mock-g-3", "Ana Ruiz", "ana@example.net", "photos", "Sent you the photos from Saturday, thanks again!",
             "WAITING", "You replied last", None, 180, "gmail", "low", True),
            ("mock-g-4", "Weekly News", "noreply@news.example.com", "This week's digest", "Top stories this week. Unsubscribe any time.",
             "DONE", "Newsletter (noreply sender)", None, 240, "gmail", "low", False),
        ]
        items = []
        for (tid, name, email, subject, snippet, urgency, reason, suggestion, minutes, source, priority, attachment) in raw:
            if tid in self.replied:
                urgency, reason, suggestion = "WAITING", "You replied last", None
            items.append(DigestItem(id=tid, sender_name=name, sender_email=email, subject=subject, snippet=snippet,
                                    urgency=urgency, urgency_reason=reason, suggested_reply=suggestion,
                                    received_at=ago(minutes), source=source, priority=priority, has_attachment=attachment))
        return items

    def reply(self, thread_id: str) -> bool:
        if thread_id not in {i.id for i in self.items()}:
            return False
        self.replied.add(thread_id)
        return True
