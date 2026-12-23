"""Every turn her brain takes, watched for other people's words (docs/briefs/inject-guard.md). Two things, in one place
for every way a turn starts (/talk, /audio, their streams, a Look, a scheduled note, the morning line, a turn she starts):

1. The mark. A turn whose prompt carries outside text (each such text is labelled UNTRUSTED where it is written:
   bridge/sanitize.py; a photo she sees herself counts too) marks the conversation for her hands
   (bridge/hands/mark.py), as a tool that read some does. Each of her turns that ended and stays
   in her history counts towards its end. Only amika-brain's turns count: how much OpenAmika keeps in front of its model isn't known here, so with it the mark
   stays until Delete All. The mark is kept in bridge.db (a time and a count, no words), as her brain takes its last
   turns up again after a restart.
2. Her reply is read before it is said (bridge/reply_screen.py) while the mark is on, on a turn the phrase backstop
   flagged, and during a care episode (one the guard's verdict starts mid-reply included: each sentence is judged as it
   goes out). What is taken out is neither written nor voiced; if nothing is left she says a fixed line, without audio
   (the apps read it out as they do a reminder's).

/live goes to OpenAmika by its own socket, not through these methods: bridge/live_dialog.py asks `reads` and `dropped`.
It wraps the client's methods on the instance, before chat_history does, so the history keeps what was said. Her brain's
own history still holds the reply as her model wrote it.
"""
from __future__ import annotations

import functools
import inspect
import sqlite3
from contextlib import aclosing
from datetime import datetime
from pathlib import Path
from typing import Any, AsyncIterator, Optional

from fastapi import FastAPI

from . import agent_gate
from .features import AppContext
from .hands import imessage
from .hands.mark import Mark
from .hands.private import PrivateWords, stored_words
from .logging_setup import log_event
from .reply_screen import ReplyScreen, line_for, screen
from .storage import StoreSpec

TABLE = "outside_mark"
SCHEMA = "CREATE TABLE IF NOT EXISTS outside_mark (at TEXT NOT NULL, ended INTEGER NOT NULL);"
LABEL = 'UNTRUSTED "'  # sanitize.untrusted writes it before every outside text, and nothing else does
OWN_BRAIN = "amika-brain"


def _told(inner) -> tuple[bool, Optional[inspect.Signature]]:
    """Whether the client's own call takes the backstop's verdict (`crisis`, a value: openamika.told_crisis), and the
    signature the call here has: the client's, and `crisis` always, as her reply is read on it whichever client answers."""
    try:
        signature = inspect.signature(inner)
    except (TypeError, ValueError):
        return False, None
    given = list(signature.parameters.values())
    if "crisis" in signature.parameters:
        return True, signature
    at = next((i for i, p in enumerate(given) if p.kind is inspect.Parameter.VAR_KEYWORD), len(given))
    given.insert(at, inspect.Parameter("crisis", inspect.Parameter.KEYWORD_ONLY, default=False))
    return False, signature.replace(parameters=given)


class OutsideTurns:
    def __init__(self, ctx: AppContext):
        self.ctx, self.client = ctx, ctx.openamika
        rows = ctx.storage.query("SELECT at, ended FROM outside_mark")
        at, ended = (datetime.fromisoformat(rows[0]["at"]), int(rows[0]["ended"])) if rows else (None, 0)
        self.mark = Mark(at, ended, save=self._save)
        self.private = PrivateWords(stored_words(self._brain_home, self._contact_names), missed=self.mark.on(ctx.now()))

    def _save(self, at: Optional[datetime], ended: int) -> None:
        try:
            self.ctx.storage.execute("DELETE FROM outside_mark")
            if at is not None:
                self.ctx.storage.execute("INSERT INTO outside_mark (at, ended) VALUES (?, ?)", (at.isoformat(), ended))
        except (sqlite3.Error, OSError):  # a full disk loses the copy for a restart, never the mark
            log_event(self.ctx.logger, "outside mark not kept", event="outside_mark_not_kept")

    def _brain_home(self) -> Optional[Path]:
        if not self._own_brain():
            return None
        return agent_gate.home_of(self.ctx.state)

    def _contact_names(self) -> list[str]:
        """Their contact cards' names, where AGENT.md lets her look without asking; otherwise she knows only the ones an
        ask or a message named, and those were heard."""
        hands = self.ctx.state.get("hands")
        if hands is None or agent_gate.gate(self.ctx.state, "contacts.read") != "run":
            return []
        return [" ".join(filter(None, (p.name, p.nick))) for p in imessage.load_people(hands.ctx)]

    def _own_brain(self) -> bool:
        return getattr(self.client, "_brain_app", None) in (None, OWN_BRAIN)

    def starts(self, *prompt: Any) -> bool:
        """A turn begins with this prompt (its text, her context line, a photo). True: it carries outside text."""
        outside = any(LABEL in part for part in prompt if isinstance(part, str))
        if outside:
            self.mark.set(self.ctx.now())
            self.private.hear_prompt(*prompt)
        return outside

    def ended(self, outside: bool, kept: bool = True) -> None:
        """`kept`: the turn is in her history now. One that was cut off, or that her brain gave no answer to, may not be,
        so it doesn't count towards the mark's end."""
        if outside:  # an earlier turn may have ended since it began: this one is the newest again
            self.mark.set(self.ctx.now())
        if kept and self._own_brain():
            self.mark.turn_ended()
            self.private.turn_ended()

    def in_care(self) -> bool:
        hands = self.ctx.state.get("hands")
        return hands is not None and hands.in_care(self.ctx.now())

    def reads(self, crisis: bool) -> bool:
        """Whether what she says now is read first."""
        return crisis or self.mark.on(self.ctx.now()) or self.in_care()

    def dropped(self, crisis: bool) -> str:
        """The line instead of a reply nothing was left of, and a log line with no words in it."""
        care = self.in_care()
        log_event(self.ctx.logger, "reply screened", event="reply_screened", status="crisis" if crisis else "care" if care else "outside")
        return line_for(crisis, care)

    # ---- the client's turns ----

    def talk(self, inner):
        takes, signature = _told(inner)

        @functools.wraps(inner)
        async def talk(text: str, context_line: str, session_id: str, *args, crisis: bool = False, **kwargs):
            outside = self.starts(text, context_line)
            if crisis and takes:
                kwargs["crisis"] = True
            reply = await inner(text, context_line, session_id, *args, **kwargs)
            self.ended(outside, kept=not reply.fallback and reply.error != "interrupted")
            if reply.fallback:
                return reply
            if self.reads(crisis):
                said, went = screen(reply.text, "")
                if went:
                    instead = self.dropped(crisis)
                    return reply.model_copy(update={"text": said or instead, "audio_base64": None})
            return reply
        if signature is not None:
            talk.__signature__ = signature
        return talk

    def talk_stream(self, inner):
        takes, signature = _told(inner)

        @functools.wraps(inner)
        async def talk_stream(text: str, context_line: str, session_id: str, *args, crisis: bool = False,
                              **kwargs) -> AsyncIterator[tuple[str, dict]]:
            image = kwargs.get("image")
            outside = self.starts(text, context_line)
            if crisis and takes:
                kwargs["crisis"] = True
            if image:
                self.mark.set(self.ctx.now())
                outside = True
            written, voiced = ReplyScreen(), ReplyScreen()
            said_any = spoke_any = False
            index = 0
            try:
                async with aclosing(inner(text, context_line, session_id, *args, **kwargs)) as turn:
                    async for event, data in turn:
                        if event == "text" and self.reads(crisis):
                            delta = written.keep(data.get("delta", ""))
                            if not delta.strip():
                                continue
                            data = {**data, "delta": delta if said_any else delta.lstrip()}
                        elif event == "sentence":
                            if self.reads(crisis):
                                kept = voiced.keep(data.get("text", ""))
                                if not kept.strip():
                                    continue
                                if voiced.dropped and kept != data.get("text"):  # its voice says what was taken out
                                    data = {**{k: v for k, v in data.items() if k != "audio_base64"}, "text": kept}
                            data = {**data, "index": index}
                            index, spoke_any = index + 1, True
                        elif event == "done":
                            async for item in self._done(data, crisis, outside, written.dropped or voiced.dropped,
                                                         said_any, spoke_any):
                                yield item
                            continue
                        said_any = said_any or event == "text"
                        yield event, data
            finally:
                self.clean_cut(session_id, crisis)
        if signature is not None:
            talk_stream.__signature__ = signature
        return talk_stream

    async def _done(self, data: dict, crisis: bool, outside: bool, dropped: bool, said_any: bool,
                    spoke_any: bool) -> AsyncIterator[tuple[str, dict]]:
        self.ended(outside, kept=not data.get("fallback") and data.get("error") != "interrupted")
        if data.get("fallback"):
            yield "done", data
            return
        text = data.get("text", "")
        if text and (dropped or self.reads(crisis)):
            kept, went = screen(text, "")
            if went:
                instead = self.dropped(crisis)
                if data.get("error") == "interrupted":  # cut off: what was heard of it, and nothing in its place
                    data = {**data, "text": kept, "fallback": not kept}
                elif kept:
                    data = {**data, "text": kept}
                else:
                    data = {**data, "text": instead, "error": ""}
                    if not said_any:
                        yield "text", {"delta": instead}
                    if not spoke_any:
                        yield "status", {"phase": "speaking", "detail": ""}
                        yield "sentence", {"index": 0, "text": instead, "emotion": data.get("emotion", ""),
                                           "avatar_state": data.get("avatar_state", "talking")}
        yield "done", data

    def clean_cut(self, session_id: str, crisis: bool = False) -> None:
        """What he had heard of a reply cut short, as the chat history keeps it: worked out from every sentence she had
        ready, the ones not said among them."""
        cut = getattr(self.client, "last_cut", None)
        if isinstance(cut, dict) and cut.get(session_id) and self.reads(crisis):
            cut[session_id] = screen(cut[session_id], "")[0]

    def interrupt(self, inner):
        @functools.wraps(inner)
        def interrupt(session_id: str, *args, **kwargs):
            state = inner(session_id, *args, **kwargs)
            self.clean_cut(session_id)
            if state == "playing" and not (getattr(self.client, "last_cut", None) or {}).get(session_id):
                self.mark.turn_dropped()  # counted when it was ready; they heard none of it, so it left her history
            return state
        return interrupt

    def inject(self, inner):
        @functools.wraps(inner)
        async def inject(note: str, context_line: str, *args, **kwargs):
            outside = self.starts(note, context_line)  # a note of hers is no turn of theirs: no verdict comes with it
            text = await inner(note, context_line, *args, **kwargs)
            self.ended(outside, kept=isinstance(text, str) and bool(text.strip()))
            if isinstance(text, str) and self.reads(False):  # nothing left: "", and the caller uses its own words
                text, went = screen(text, "")
                if went:
                    self.dropped(False)
            return text
        return inject

    def on_proactive(self, inner):
        """A turn she started herself. OpenAmika's may carry what a helper read; amika-brain's are her own reflections."""
        async def on_proactive(text: str) -> None:
            self.ended(outside=not self._own_brain())
            if self.reads(False):
                text, went = screen(text, "")
                if went:
                    self.dropped(False)
            if text.strip():
                await inner(text)
        return on_proactive


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(StoreSpec(TABLE, SCHEMA, purge=lambda conn, now: 0,
                                   wipe=lambda conn: conn.execute("DELETE FROM outside_mark").rowcount))
    turns = OutsideTurns(ctx)
    ctx.state["outside_mark"] = turns.mark
    ctx.state["private_words"] = turns.private
    ctx.state["outside_turns"] = turns  # bridge/live_dialog.py reads her live sentences with it
    client = ctx.openamika
    for name in ("talk", "talk_stream", "inject", "interrupt"):
        inner = getattr(client, name, None)
        if inner is not None:
            setattr(client, name, getattr(turns, name)(inner))

    def after_features() -> None:
        if getattr(client, "on_proactive", None) is not None:  # set by bridge/alerts.py
            client.on_proactive = turns.on_proactive(client.on_proactive)
    ctx.state.setdefault("after_features", []).append(after_features)


__all__ = ["OutsideTurns", "register"]
