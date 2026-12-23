"""Her brain on the Mac: the shared OpenAmika brain protocol (openamika_protocol/brain.py) with her reply format, a
memory that persists and a real memory wipe.

What this adds to the protocol code it grows from:

- Her words are segments `[register_emotion]"sentence"`. Her first goes out as `surface_done` {mode: "say+think"}
  as soon as it is written (at its closing quote, persona.SegmentStream: her voice starts on it while the model is
  still writing) and the others follow in `deep_done` {speech, segments: [{text, tone}]}; a reply that is only known
  whole (a mind that does not stream, a segment without quotes, one held for the honesty rule) goes out as
  `surface_done` {mode: "say"} when it has one segment.
- In the quiet after her reply her model reads ahead what the next Talk begins with (`_read_ahead`): her ears, her
  voice and every Talk come first.
  A note the Bridge injects (she speaks first) answers with `deep_done` only, as OpenAmika does.
- Memory: a turn that was protected, complete and `speech_done` is written to SQLite (memory.py), with what his words
  tell of his life (facts, events with their day, people, corrections); in idle moments the mind may add what it drew
  from the exchange (the learn call, without her persona: D-074). After a restart the newest
  turns are her history again, and each message gets what she remembers that fits it.
- Barge-in (barge.py): `interrupt` {turn_id, heard?, my_partial?} from the Bridge the moment he cuts her off stops
  her model at once (and any reading ahead). A turn not yet protected leaves her history; a protected one keeps only
  what he heard (`heard`, or up to `my_partial`), on disk too, and the next message's context says where she was cut
  off. Acks {ok, state: "dropped" | "cut" | "stopped" | "none"}. OpenAmika's `my_partial` on the next `message` does
  the same when no `interrupt` came. `GET /standin/history` (testing only): her history as the next Talk gets it.
- `POST /api/build_f/wipe` (the Bridge's Delete All; the gateway serves the same handler) deletes all of it. 409 while
  she is answering, unless `force` (or it ends within `wait_s`). No backup is kept.
- `GET /api/build_f/persona/simple`: her persona for the Bridge's Lite summary.
- Requests from a web page are refused (`guard`): an `Origin` that is not this server's own, or a `Host` that is not
  this Mac, gets 403. The stand-in's test helpers (`standin_reset`, `/standin/seen`) work only with `testing=True`.
"""
from __future__ import annotations

import asyncio
import collections
import json
import contextlib
import logging
import threading
import time
from datetime import datetime
from typing import Any, AsyncIterator, Awaitable, Callable, Optional

from aiohttp import web

from openamika_protocol.brain import Brain, Turn

from .learn_hold import LearnHold
from . import (barge, canon_care, context_guard, crisis_care, day_care, deed_care, honesty, nothing_done, phone_turns,
               recall_care, story_care)
from .memory import ForgetSaid, ForgetTopic, MemoryStore, asks_forget, forget_kept, forget_topics, stated_name
from .soul import REFUSED_REPLY, asked_line, card_line, screen_texts
from .soul import mind_text as soul_mind_text, pet_rest as soul_pet_rest
from .persona import NOTE_LEAD, Persona, Segment, SegmentStream, _plain_name, parse_reply, tagged

LOCAL_HOSTS = ("127.0.0.1", "localhost", "[::1]", "::1")
NO_BACKUP = "amika-brain-no-backup"  # the Bridge wants an id; there is no backup folder to delete afterwards
log = logging.getLogger("amika_brain")


class EmptyReply(RuntimeError):
    """The model wrote nothing that can be spoken."""


@web.middleware
async def guard(request: web.Request, handler):
    """Only this Mac's own programs: a browser page on another site sends its Origin (403), and a page that reached
    this port through a DNS trick sends a Host that is not this Mac (403). The Bridge sends no Origin, or the
    gateway's own on a wipe, as OpenAmika's launcher does."""
    host = request.host.rsplit(":", 1)[0] if request.host.count(":") == 1 or request.host.startswith("[") else request.host
    origin = request.headers.get("Origin")
    if host not in LOCAL_HOSTS or (origin is not None and origin != f"{request.scheme}://{request.host}"):
        return web.json_response({"ok": False, "error": "Use this Mac's own apps for this."}, status=403)
    return await handler(request)


class _Unkept(list):
    """Where the stand-in keeps every message for its tests. Her real brain keeps his words only in her memory."""

    def append(self, _item) -> None:  # noqa: D401
        return None


def _bookings(raw) -> tuple:
    """The message's `booked` list (what the hands hold now) as deed_care.Booked; anything malformed is left out."""
    out = []
    for b in raw if isinstance(raw, list) else []:
        if isinstance(b, dict) and b.get("kind") in ("reminder", "alarm", "timer"):
            at = b.get("at") if isinstance(b.get("at"), str) and len(str(b.get("at"))) == 5 else None
            out.append(deed_care.Booked(b["kind"], at, str(b["name"]) if b.get("name") else None,
                                        b.get("days") if isinstance(b.get("days"), int) else None,
                                        b.get("weekday") if isinstance(b.get("weekday"), int) else None))
    return tuple(out[:32])


def history_window(kept: list, first, max_turns: int) -> list:
    """The turns the model is given, from `kept` (oldest first), starting at `first` (the oldest given last time).
    Not a window that slides by one each turn: that would change the beginning of the prompt every time, and a model
    on a CPU would read the whole conversation again for every reply. It grows to `max_turns`, then drops its older
    half at once, so the prompt after her persona changes once every max_turns // 2 Talks (every 6 with 12)."""
    start = next((i for i, t in enumerate(kept) if t is first), None)
    kept = kept[start:] if start is not None else kept[-max_turns:]
    if len(kept) > max_turns:
        kept = kept[-max(1, max_turns // 2):]
    return kept


PROTECT_WAIT_S = 2.0  # how long her reading ahead waits for the Bridge to keep the turn just said
SOUL_SCREEN_WAIT_S = 10.0  # how long a soul edit waits for the Bridge's whole crisis screening (its guard included)
SOUL_CONFIRM_WAIT_S = 15.0  # how long a provisional turn waits for its confirmed count (the Bridge's HOLD_S)


async def _no_words() -> AsyncIterator[tuple[list, bool]]:
    """What her mind writes on a care turn: nothing, it is not asked (crisis_care says her fixed lines)."""
    for nothing in ():
        yield nothing


class AmikaBrain(Brain):
    on_forget: Optional[Callable[[], None]] = None  # Delete All also runs this (his name and city in config.json)

    def __init__(self, mind, store: MemoryStore, persona: Optional[Persona] = None, max_turns: int = 12,
                 testing: bool = False, learn: bool = True, learn_idle_s: float = 20.0, preread: bool = True,
                 preread_idle_s: float = 1.0, preread_wait_s: float = 120.0,
                 hold_clock: Callable[[], float] = time.monotonic):
        super().__init__(mind, max_turns)
        self.store, self.persona, self.testing = store, persona, testing
        self.learn, self.learn_idle_s = learn and hasattr(mind, "facts"), learn_idle_s
        self.events = collections.deque(maxlen=200)  # type: ignore[assignment]  # a server that runs for weeks
        if not testing:
            self.seen = _Unkept()
        self._window_first: Optional[Turn] = None  # the oldest turn the model is given (see _history_for)
        self.epoch = 0  # goes up at every wipe: work started before a wipe must not write after it
        self.honesty_fired = 0  # times the D-65 rule had to correct a reply (a count; no text is kept)
        self.crisis_fired = 0  # times crisis care (crisis_care.py) changed a reply, flagged or in the episode (a count)
        self._care_turns = 0  # turns of a care episode this session: which gentle line is next (crisis_care.tend)
        # care-after: the kept turn each verdict id belongs to, and the ids flagged before their turn was kept, so a
        # flag that comes late still marks the turn and takes back what was learned around it (ids only, bounded)
        self._verdict_turn: collections.OrderedDict[str, str] = collections.OrderedDict()
        self._flagged_ids: collections.OrderedDict[str, bool] = collections.OrderedDict()
        # crisis-reach (d), D-469: a turn whose message carried `verdict_id` is kept at once and learned from only once
        # the Bridge's verdicts on it and on the turn after it allow (learn_hold.py). turn id -> verdict id until kept.
        self.hold = LearnHold(self._learn_turn, hold_clock)
        self._verdict_ids: dict[str, str] = {}
        self._hold_timer: Optional[asyncio.TimerHandle] = None
        self.recall_fired = 0  # times recall care (recall_care.py) replaced a made-up memory (a count; no text is kept)
        self._recall_last: int | None = None  # the fallback line said last (recall_care.fallback), in memory only
        self.story_fired = 0  # times story care (story_care.py) replaced her story given to him as his (a count)
        self.deed_fired = 0  # times deed care (deed_care.py) replaced a deed or a live value nothing gave her (a count)
        self.canon_fired = 0  # times canon care (canon_care.py) put her own age, birthday or home back (a count)
        # her fixed facts from the shipped persona, never from SOUL.md: no soul changes her age (the lead's review)
        self._canon = canon_care.canon(getattr(persona, "shipped", persona.character)) if persona is not None else {}
        # SOUL.md and AGENT.md (soul_routes.register): None until the server attaches them; tests run without
        self.soul = self.soul_talk = self.agent = None
        self.soul_changed: Callable[[], None] = lambda: None
        # The lead's review 2: before an edit of her soul is proposed, the Bridge's whole crisis screening reads their
        # words and the line (soul_screen: True flagged, False clear, None could not be read). The Bridge answers
        # `screen` on the link it holds to this brain (bridge/openamika_live.py).
        self._bridge_sid: Optional[str] = None
        self._bridge_counts = False  # the Bridge sends its count of their turns (then only it counts them)
        # The lead's review 3: a provisional (listen-ahead) turn never acts on her soul before it is confirmed. The
        # count it carries comes once confirmed (`person_turn`): `_count_at` holds the count when it began, and
        # `_count_moved` wakes whoever waits for the next one.
        self._count_at: dict[str, int] = {}
        self._count_moved = asyncio.Event()
        # The lead's review 4: only the confirm of that very turn (`person_turn` with `confirms`: its turn id) counts
        # as one; a later count from another turn (a /talk that counts before it interrupts) never does.
        self._confirmed: collections.OrderedDict[str, None] = collections.OrderedDict()
        # turn id -> the Bridge's count of it: a gap before a "forget that" is a turn it answered itself (`_forget_said`)
        self._turn_n: collections.OrderedDict[str, int] = collections.OrderedDict()
        self.soul_screen: Callable[[list[str]], Awaitable[Optional[bool]]] = self._screen_via_bridge
        self.day_fired = 0  # times day care (day_care.py) left out her own day said to him as his (a count)
        self.name_fired = 0  # times recall care left out a name she added to one he gave (recall_care.trim_names)
        self._to_learn: collections.deque[tuple[str, str, str]] = collections.deque(maxlen=5)
        self._learning: Optional[asyncio.Task] = None
        self._learn_stop = threading.Event()
        # Reading ahead (OllamaMind.preread) once her reply is out and her voice and ears have been quiet for
        # `preread_idle_s`: the CPU is his turn's first, so a Talk, his voice being heard or her voice speaking stops it
        self.preread, self.preread_idle_s, self.preread_wait_s = preread and hasattr(mind, "preread"), preread_idle_s, preread_wait_s
        self._preread_task: Optional[asyncio.Task] = None
        self._preread_stop = threading.Event()
        self.busy = 0  # requests to her ears or her voice being answered now (`activity`)
        self._busy_lock = threading.Lock()
        self.quiet_since = time.monotonic()
        self.prereads = {"done": 0, "yielded": 0, "failed": 0}  # counts only
        if persona is not None and not persona.user_name:  # after a restart: the name he told her before
            self._take_name(next((f.text[len("His name is "):].rstrip(".") for f in store.facts() if f.key == "name"), ""))
        self.app.middlewares.append(guard)
        self.app.router.add_get("/api/build_f/persona/simple", self._persona_simple)
        phone_turns.register(self)  # recall and filing for turns the iPhone answers (phone_turns.py)
        self._restore()
        self._cut_note = ""  # barge-in: where he cut her off, for the next message's context (barge.note)
        self.cuts = 0  # replies cut to what he heard (a count)
        self._told = False  # an `interrupt` came since the last message
        # listen-ahead (docs/briefs/listen-ahead.md): turns the Bridge started at his provisional end. Until the Bridge
        # keeps one (`protect`, once his end is confirmed) it leaves no trace when dropped: no follow-up marked asked, the
        # cut note and the history window as they were.
        self._provisional: set[str] = set()
        # true-word: what took his request before her brain ran ("hands", "mac"), and whether Look is on, as the
        # message says (`acted`, `look_on`), and `away` (route mac_away_with_her: MacAway's fixed line was said);
        # nothing said is nothing acted (deed_care.py). `booked`: what the hands hold now, as the message lists it
        # ([{"kind", "at" "HH:MM", "name"}]); the Bridge does not send it yet, so a claim of an older booking is a claim.
        self._acted: dict[str, tuple[str, bool, bool, tuple]] = {}
        self._deed_turn = 0  # her lines rotate on it (deed_care.Signal.turn)
        self._deed_last = ""  # the line deed care said last, never said twice running
        self.app.router.add_get("/standin/history", self._history_seen)
        base_message = self.sio.handlers["/"]["message"]

        @self.sio.on("message")
        async def message(sid, data):
            # OpenAmika's protocol: her last words at a cut ride on the next message (`my_partial`)
            # (amika-brain was told already by `interrupt`, which placed the cut by what he heard: once is enough)
            if isinstance(data, dict) and str(data.get("my_partial") or "").strip() and not self._told:
                self._interrupt(None, "", str(data["my_partial"]))
            self._told = False
            if isinstance(data, dict) and data.get("turn_id") and isinstance(data.get("verdict_id"), str) \
                    and data["verdict_id"].strip():
                self._verdict_ids[str(data["turn_id"])] = data["verdict_id"].strip()[:64]
                while len(self._verdict_ids) > 64:
                    self._verdict_ids.pop(next(iter(self._verdict_ids)))
            self._bridge_sid = sid
            provisional = isinstance(data, dict) and data.get("provisional") is True and bool(data.get("turn_id"))
            if isinstance(data, dict) and not provisional:
                self._turn_count(data.get("turn_id"), data.get("person_turn"))
            if self.soul_talk is not None:  # a turn of theirs began: the Bridge's count, else counted here
                n = data.get("person_turn") if isinstance(data, dict) else None
                if provisional:  # not counted until confirmed: its count is the one the Bridge sends then
                    self._count_at[str(data["turn_id"])] = self.soul_talk.turns
                    while len(self._count_at) > 64:
                        self._count_at.pop(next(iter(self._count_at)))
                elif isinstance(n, int) and not isinstance(n, bool):
                    self._bridge_counts = True
                    self._counted(n)
                elif not self._bridge_counts:
                    self._counted(None)
            if provisional:
                self._provisional.add(str(data["turn_id"]))
            if isinstance(data, dict) and data.get("turn_id") and (data.get("acted") or data.get("look_on")
                                                                       or data.get("away") or data.get("booked")):
                self._acted[str(data["turn_id"])] = (str(data.get("acted") or ""), data.get("look_on") is True,
                                                     data.get("away") is True, _bookings(data.get("booked")))
                while len(self._acted) > 64:
                    self._acted.pop(next(iter(self._acted)))
            return await base_message(sid, data)

        @self.sio.on("person_turn")
        async def person_turn(sid, data=None):
            # The Bridge counts every turn of theirs, the ones it answers itself too (a reminder): a soul proposal
            # waiting for their yes dies on any turn in between, and a Save tap after one saves nothing.
            self._bridge_sid = sid
            n = data.get("n") if isinstance(data, dict) else None
            confirms = data.get("confirms") if isinstance(data, dict) else None
            if isinstance(confirms, str) and confirms:
                self._confirmed[confirms] = None
                self._turn_count(confirms, n)
                while len(self._confirmed) > 64:
                    self._confirmed.popitem(last=False)
            if self.soul_talk is not None and isinstance(n, int) and not isinstance(n, bool):
                self._bridge_counts = True
                self._counted(n)
            elif isinstance(confirms, str) and confirms:
                self._count_moved.set()
            return {"ok": True}

        base_protect = self.sio.handlers["/"]["protect"]

        @self.sio.on("protect")
        async def protect(sid, data=None):
            got = await base_protect(sid, data)
            if self.history:
                await self._kept(self.history[-1])
            return got

        @self.sio.on("interrupt")
        async def interrupt(sid, data=None):
            data = data if isinstance(data, dict) else {}
            self.events.append("interrupt")
            self._told = True
            return {"ok": True, "state": self._interrupt(str(data.get("turn_id") or "") or None,
                                                         str(data.get("heard") or ""), str(data.get("my_partial") or ""),
                                                         heard_given="heard" in data)}

        @self.sio.on("settle")
        async def settle(sid, data=None):
            # The Bridge's final crisis verdict for a turn whose message carried `verdict_id` (bridge/crisis.py)
            data = data if isinstance(data, dict) else {}
            # `unknown`: the screening could not be read, told as flagged: nothing is learned, but no episode starts
            # `turn_only`: a model alone flagged it: this turn is care, the turns after it are ordinary
            self.settle(str(data.get("verdict_id") or ""), data.get("flagged") is not False,
                        known=data.get("flagged") is True and data.get("unknown") is not True, turn_only=data.get("turn_only") is True)
            return {"ok": True}

        @self.sio.on("standin_reset")
        async def standin_reset(sid, _data=None):
            # The evals' "start a fresh conversation". On his Mac it would be a memory wipe by another name: refused.
            if not self.testing:
                return {"ok": False}
            await self._forget()
            return {"ok": True}

    # ------------------------------------------------------------------------------------------------ memory
    def _restore(self) -> None:
        for stored in self.store.recent_turns(self.max_turns):
            turn = Turn(stored.turn_id, stored.user_text, reply=stored.reply_text, protected=True, complete=True,
                        speech_done=True, archived=True)
            turn.raw, turn.kind = stored.reply_raw, stored.kind  # type: ignore[attr-defined]
            self.history.append(turn)

    def _archive(self, turn: Turn) -> None:
        if not (turn.protected and turn.complete and turn.speech_done and turn.reply) or turn.archived:
            return
        turn.archived = True
        kind = getattr(turn, "kind", "talk")
        # A turn the crisis card showed for is kept and teaches her nothing (D-401): no fact from the rules, no name,
        # no learn call. BrainMemoryStore.keepOrThrow(flagged:) on the iPhone does the same.
        # When the Bridge sent a verdict id, the turn is kept now and what it teaches waits (learn_hold.py, D-469).
        # So does a turn of the care episode after it (care-after).
        flagged, care = kind == "talk" and getattr(turn, "flagged", False), kind == "talk" and getattr(turn, "care", False)
        # a flag that came while she answered; and one only a model gave (`own_words`) starts nothing and takes nothing back
        own_words = flagged and getattr(turn, "own_words", False)
        care = care or (kind == "talk" and (own_words or not flagged) and self._in_care())
        learns = kind == "talk" and not flagged and not care
        verdict = self._verdict_ids.pop(turn.turn_id, "") if kind == "talk" else ""
        try:
            self.store.add_turn(turn.turn_id, turn.text, turn.reply, getattr(turn, "raw", turn.reply), kind)
        except Exception as exc:  # a full disk must not take her voice away: she still answers from this session
            log.warning("memory write failed: %s", type(exc).__name__)
            return
        if verdict:
            self._verdict_turn[verdict] = turn.turn_id
            while len(self._verdict_turn) > 64:
                self._verdict_turn.popitem(last=False)
        if flagged and not own_words or (verdict and verdict in self._flagged_ids):
            # flagged in its context: told as it began (`turn`), and kept as it was told then
            self._flag(turn.turn_id, self._flagged_ids.get(verdict))
            learns = False
        elif care:
            self._store_quietly(lambda: self.store.mark_care(turn.turn_id))
        if verdict:
            self.hold.keep(verdict, turn, learns)
            self._hold_later()
        elif learns:
            self._learn_turn(turn)

    def _flag(self, turn_id: str, turn_only: Optional[bool] = False) -> None:
        """The crisis screen flagged this turn, now or late: nothing they said in the hour before it or since is
        learned, and what was is taken back (memory.py `flag_turn`, `turn_only` too)."""
        ids = self._store_quietly(lambda: self.store.flag_turn(turn_id, turn_only)) or [turn_id]
        self._take_back(turn_id)
        self.hold.withhold(ids)
        if any(x[2] in ids for x in self._to_learn):
            self._stop_learning()  # the learn call may be reading one of them now
            self._to_learn = collections.deque(x for x in self._to_learn if x[2] not in ids)
            if self._to_learn:
                with contextlib.suppress(RuntimeError):  # no loop: a direct call in a test
                    self._learn_later()

    def _take_back(self, turn_id: str) -> None:
        """Message E: a flag that came after she answered. Words of hers that are not on the closed list were replaced by
        the fixed care line where they were shown (bridge/care_reply.py, the apps), so her memory keeps that line: she
        never reads the others back as something she said."""
        turn = next((t for t in reversed(self.history) if t.turn_id == turn_id), None)
        if turn is None or not turn.reply or crisis_care.passes(turn.reply):
            return
        turn.reply, turn.raw = crisis_care.LATE.text, tagged([crisis_care.LATE])  # type: ignore[attr-defined]
        self._store_quietly(lambda: self.store.cut_turn(turn_id, turn.reply, turn.raw))  # type: ignore[attr-defined]

    @staticmethod
    def _store_quietly(write: Callable[[], Any]) -> Any:
        try:
            return write()
        except Exception as exc:  # her turn never pays for a failed write
            log.warning("memory write failed: %s", type(exc).__name__)
            return None

    def _in_care(self) -> bool:
        """Is a care episode on now (a flagged turn whose check-in morning has not come, or was not answered: memory.py `care_until`)?"""
        return self._store_quietly(self.store.care_until) is not None

    def _learn_turn(self, turn: Turn) -> None:
        """What a kept talk turn teaches her: the rules' facts, a name stated, and the learn call. A refused pet-name ask
        in a longer message teaches nothing: she learns from the rest only ("call me Babe" is never filed as their
        name), held or not."""
        words = getattr(turn, "learn_text", None) or turn.text
        try:
            self.store.learn_from(words, turn_id=turn.turn_id)  # each fact links to the turn it came from
            self._take_name(stated_name(words))
            named = forget_topics(words)
            if named is not None:  # her-sense: what they had her forget leaves this talk too, and the ask teaches nothing
                self._drop_forgotten(turn, named[0])
                return
        except Exception as exc:
            log.warning("memory write failed: %s", type(exc).__name__)
            return
        if self.learn or getattr(self.store, "embed", None) is not None:
            if self.learn:
                self._to_learn.append((words, turn.reply, turn.turn_id))
            with contextlib.suppress(RuntimeError):  # no loop (a shutdown after it stopped): the rules' facts stand
                self._learn_later()

    def _drop_forgotten(self, ask: Turn, topics: list[ForgetTopic]) -> None:
        """The turns of this conversation that say what a Forget named, and the ask, leave the history her next replies
        read and the learn queue; for one plain word only the last of them (memory.ForgetTopic.reaches_all)."""
        for topic in topics:
            said = [t for t in self.history if t is not ask and topic.says(t.text)]
            gone = said if topic.reaches_all else said[-1:]
            for t in [*gone, ask]:
                if t in self.history:
                    self.history.remove(t)
            words = {t.text for t in gone}
            kept = [entry for entry in self._to_learn if entry[0] not in words]
            self._to_learn.clear()
            self._to_learn.extend(kept)

    def settle(self, verdict: str, flagged: bool, known: Optional[bool] = None, turn_only: bool = False) -> None:
        """The Bridge's final crisis verdict for the turn whose message carried `verdict` (learn_hold.py). `known` False:
        flagged only because it could not be read; nothing is learned from the turn, and no care episode starts. `turn_only`:
        the turns after it are ordinary (memory.py `flag_turn`)."""
        verdict = str(verdict or "")[:64]
        self.hold.settle(verdict, flagged)
        if verdict and (flagged if known is None else known):
            if verdict in self._verdict_turn:
                self._flag(self._verdict_turn[verdict], turn_only)
            else:  # before its turn was kept
                self._flagged_ids[verdict] = turn_only
                while len(self._flagged_ids) > 64:
                    self._flagged_ids.popitem(last=False)
        self._hold_later()

    def _hold_later(self) -> None:
        """The hold's next deadline (a verdict late, a pair window over) wakes `hold.due` then."""
        if self._hold_timer is not None:
            self._hold_timer.cancel()
            self._hold_timer = None
        at = self.hold.next_due()
        if at is None:
            return
        try:
            loop = asyncio.get_running_loop()
        except RuntimeError:  # a direct call in a test: the next keep or settle decides it
            return
        delay = max(0.0, at - self.hold.clock()) + 0.05

        def wake() -> None:
            self._hold_timer = None
            self.hold.due()
            self._hold_later()
        self._hold_timer = loop.call_later(delay, wake)

    def close_hold(self) -> int:
        """A graceful shutdown: held turns whose own verdict came clear are learned (their rules' facts and name; the
        learn call, which runs only in a quiet moment, does not run after this). A crash forgets them instead."""
        if self._hold_timer is not None:
            self._hold_timer.cancel()
            self._hold_timer = None
        return self.hold.close()

    def _take_name(self, name: str) -> None:
        """A name he states ("My name is Sam") fills her persona's name field, in place of "the person you talk to"."""
        if name and self.persona is not None and name != self.persona.user_name:
            self.persona.user_name = _plain_name(name)

    def _learn_later(self) -> None:
        if self._learning is None or self._learning.done():
            self._learn_stop = threading.Event()
            self._learning = asyncio.get_running_loop().create_task(self._learn(self.epoch, self._learn_stop))

    async def _learn(self, epoch: int, stop: threading.Event) -> None:
        """In a quiet moment, ask the mind what the last exchanges say about him. A new message stops it at once (it
        is asked again after that turn); a wipe drops it."""
        try:
            await asyncio.sleep(self.learn_idle_s)
            while self._to_learn and epoch == self.epoch:
                user, reply, turn_id = self._to_learn[0]
                found = await asyncio.to_thread(self.mind.facts, user, reply, stop)
                if stop.is_set() or epoch != self.epoch:
                    return
                self._to_learn.popleft()
                self.store.learn_inferred(found, said=user, turn_id=turn_id)  # what only her reply holds is not his
            if getattr(self.store, "embed", None) is not None and epoch == self.epoch and not stop.is_set():
                await asyncio.to_thread(self.store.fill_vectors)  # recall by meaning: what is new gets its vector
        except asyncio.CancelledError:
            stop.set()
            raise
        except Exception as exc:  # the model is busy or gone: her memory keeps what the rules found
            log.info("fact learning skipped: %s", type(exc).__name__)
            self._to_learn.clear()

    def _stop_learning(self) -> None:
        self._learn_stop.set()
        if self._learning is not None and not self._learning.done():
            self._learning.cancel()
        self._learning = None

    def _drop_unprotected(self) -> None:
        self._stop_learning()  # he is talking: the mind is his
        self._stop_preread()
        for turn in [t for t in self.history if not t.protected]:
            self._undo_provisional(turn)
        super()._drop_unprotected()

    # ------------------------------------------------------------------------------------------------ barge-in
    def _interrupt(self, turn_id: Optional[str], heard: str, my_partial: str, heard_given: bool = False) -> str:
        """He cut her off (barge.py). Her model stops now (a reply still being written, and any reading ahead); a reply
        he heard none of leaves her history; one he heard part of is kept only up to where he cut in. "stopped": the
        turn ends, and where he cut in comes later; "dropped", "cut", or "none" (no such turn, or already placed)."""
        self._stop_preread()
        self._stop_learning()
        if turn_id is not None:
            turn = next((t for t in reversed(self.history) if t.turn_id == turn_id), None)
        else:  # `my_partial` names no turn: her latest reply that he heard and that is not cut yet
            turn = next((t for t in reversed(self.history) if getattr(t, "kind", "talk") == "talk"), None)
        if turn is None or (getattr(turn, "cut", False) and not heard_given):
            return "none"
        turn.stop.set()
        task = self.tasks.pop(turn.turn_id, None)
        if task is not None and not task.done():
            task.cancel()
        if not turn.protected:  # she had not begun to be heard: the turn is not hers to remember
            self._forget_turn(turn)
            log.info("barge-in: a turn he cut off before he heard any of it was dropped")
            return "dropped"
        segments = getattr(turn, "said", None) or parse_reply(getattr(turn, "raw", "") or turn.reply)
        count = barge.cut_point(segments, heard if heard_given else "", my_partial)
        if heard_given and not heard.strip():
            count = 0
        if count is None:
            return "stopped"
        kept = barge.cut(segments, count)
        self._cut_note = barge.note(kept)
        self.cuts += 1
        log.info("barge-in: her reply was cut to the %d words he heard (of %d written)", count,
                 sum(len(segment.text.split()) for segment in segments))  # counts only, never her words
        if not kept:
            self._forget_turn(turn)
            return "dropped"
        turn.cut = True  # type: ignore[attr-defined]
        turn.reply = " ".join(segment.text for segment in kept)
        turn.raw = tagged(kept)  # type: ignore[attr-defined]
        turn.sent = None  # type: ignore[attr-defined]
        turn.complete = turn.speech_done = True
        if turn.archived:
            try:
                self.store.cut_turn(turn.turn_id, turn.reply, turn.raw)
            except Exception as exc:
                log.warning("memory write failed: %s", type(exc).__name__)
        else:
            self._archive(turn)
        return "cut"

    def _turn_count(self, turn_id, n) -> None:
        if turn_id and isinstance(n, int) and not isinstance(n, bool):
            self._turn_n[str(turn_id)] = n
            while len(self._turn_n) > 64:
                self._turn_n.popitem(last=False)

    def _counted(self, n: Optional[int]) -> None:
        """A turn of theirs is counted (`n`: the Bridge's count); a provisional turn waiting for its count wakes."""
        if self.soul_talk is None:
            return
        self.soul_talk.began(n)
        self._count_moved.set()

    async def _soul_confirmed(self, turn: Turn) -> bool:
        """A provisional turn may act on her soul only once confirmed: True once the Bridge's confirm of this very turn
        came (`person_turn` with `confirms` = its id, and its count), False when it did not within SOUL_CONFIRM_WAIT_S.
        A later count from another turn is not a confirm (the lead's review 4). A dropped turn is cancelled while it
        waits, and nothing was written."""
        if self.soul_talk is None or turn.turn_id not in self._count_at:
            return False
        return await self._confirm(turn)

    async def _confirm(self, turn: Turn) -> bool:
        """Waits for the Bridge's confirm of this very provisional turn (`_soul_confirmed`)."""
        deadline = time.monotonic() + SOUL_CONFIRM_WAIT_S
        while turn.turn_id not in self._confirmed:
            left = deadline - time.monotonic()
            if left <= 0:
                return False
            self._count_moved.clear()
            if turn.turn_id in self._confirmed:
                break
            try:
                await asyncio.wait_for(self._count_moved.wait(), timeout=left)
            except asyncio.TimeoutError:
                return False
        self._confirmed.pop(turn.turn_id, None)
        return True

    async def _kept(self, turn: Turn) -> None:
        """A provisional turn is kept (his end confirmed, the Bridge protected it): what it held back is done now, the
        follow-up it raised marked asked (memory.py `recall`, mark)."""
        if turn.turn_id not in self._provisional:
            return
        self._provisional.discard(turn.turn_id)
        if getattr(turn, "follow_up_due", False):
            try:
                await asyncio.to_thread(lambda: self.store.recall(turn.text, self.max_turns, mark=True))
            except Exception as exc:
                log.warning("memory read failed: %s", type(exc).__name__)

    def _undo_provisional(self, turn: Turn) -> None:
        """A provisional turn dropped before it was kept: as if it never began (its cut note back, the window as it
        was; nothing was marked or written)."""
        if turn.turn_id not in self._provisional or turn.protected:
            return
        self._provisional.discard(turn.turn_id)
        self._cut_note = self._cut_note or getattr(turn, "cut_note_taken", "")
        if hasattr(turn, "window_before"):
            self._window_first = turn.window_before  # type: ignore[attr-defined]
        # his ears stopped the reading ahead for this turn, which never reaches its `end`: the reading ahead is
        # queued again (it waits for the next quiet moment), so a drop never leaves it stopped for good
        context = getattr(self, "_preread_context", None)
        if context is not None:
            try:
                asyncio.get_running_loop()
            except RuntimeError:
                return
            self._preread_later(context)

    def _forget_turn(self, turn: Turn) -> None:
        self._undo_provisional(turn)
        self.hold.drop(turn.turn_id)
        if turn in self.history:
            self.history.remove(turn)
        if turn.archived:
            try:
                self.store.drop_turn(turn.turn_id)
            except Exception as exc:
                log.warning("memory write failed: %s", type(exc).__name__)

    async def _history_seen(self, _request: web.Request) -> web.Response:
        """Test helper (testing only): her history as the next Talk gets it, and whether her model is busy."""
        if not self.testing:
            raise web.HTTPNotFound()
        kept = [t for t in self.history if t.protected and t.complete and t.reply]
        return web.json_response({"turns": [{"turn_id": t.turn_id, "text": t.text, "reply": t.reply,
                                             "cut": bool(getattr(t, "cut", False))} for t in kept],
                                  "answering": self._answering(), "cuts": self.cuts})

    # ------------------------------------------------------------------------------------------------ reading ahead
    def activity(self, kind: str):
        """A request to her ears ("ear") or her voice ("voice") is being answered: no reading ahead meanwhile, and one
        under way is stopped (between its pieces: OllamaMind.preread). His voice being heard means a Talk is coming:
        that Talk reads for itself, and the reading ahead is not tried again until after it. Safe from any thread (her
        voice speaks in one: `voiced`)."""
        @contextlib.contextmanager
        def held():
            with self._busy_lock:
                self.busy += 1
            self._preread_stop.set()
            if kind == "ear":
                self._stop_preread()
            try:
                yield
            finally:
                with self._busy_lock:
                    self.busy -= 1
                    self.quiet_since = time.monotonic()
        return held()

    def voiced(self, speaker):
        """`speaker` (her voice: speak(text, voice)) with each sentence held as `activity("voice")`. Her voice server
        is asked over Socket.IO, which the Bridge reaches by WebSocket only (openamika_live: transports=["websocket"]),
        so no POST marks her speaking: without this the reading ahead began about 0.1 s after `end` and read while her
        later sentences were still being made."""
        brain = self

        class Voiced:
            def __getattr__(self, name):
                return getattr(speaker, name)

            def speak(self, *args, **kwargs):
                with brain.activity("voice"):
                    return speaker.speak(*args, **kwargs)

        return Voiced()

    def activity_middleware(self, kind: str):
        """For the speech gateway ("ear") and her voice server ("voice"): every POST is `activity`."""
        @web.middleware
        async def watch(request: web.Request, handler):
            if request.method != "POST":
                return await handler(request)
            with self.activity(kind):
                return await handler(request)
        return watch

    def _stop_preread(self) -> None:
        self._preread_stop.set()
        if self._preread_task is not None and not self._preread_task.done():
            self._preread_task.cancel()
        self._preread_task = None

    def _preread_later(self, context: str) -> None:
        if not self.preread:
            return
        self._preread_context = context  # a dropped provisional turn starts it again from here (`_undo_provisional`)
        self._stop_preread()
        self._preread_task = asyncio.get_running_loop().create_task(self._read_ahead(self.epoch, context))

    def _history_next(self) -> list[tuple[str, str]]:
        """The history the next Talk will be given (`_history_for`, without moving its window)."""
        kept = history_window([t for t in self.history if t.protected and t.complete and t.reply], self._window_first,
                              self.max_turns)
        return [(getattr(t, "sent", None) or ((NOTE_LEAD + t.text) if getattr(t, "kind", "talk") == "note" else t.text),
                 getattr(t, "raw", t.reply)) for t in kept]

    async def _read_ahead(self, epoch: int, context: str) -> None:
        """Wait for quiet (no Talk being answered, her ears and voice idle for `preread_idle_s`), then read ahead. Her
        voice speaking stops it, and it starts again after the next quiet moment (at most 3 times); a Talk, his
        voice or a wipe ends it. Never raises."""
        loop = asyncio.get_running_loop()
        deadline = loop.time() + self.preread_wait_s
        # the Bridge keeps her reply (`protect`) once it has it whole, after `end`: until then the turn just said is not
        # in the history the next Talk gets, so reading ahead now reads a history without it (wasted when it is kept).
        # A turn not kept within `PROTECT_WAIT_S` is dropped by the next message, so then reading without it is right.
        kept_by = loop.time() + PROTECT_WAIT_S
        try:
            for _ in range(3):
                while self.busy or self._answering() or time.monotonic() - self.quiet_since < self.preread_idle_s \
                        or getattr(self.mind, "state", "ready") != "ready" \
                        or (loop.time() < kept_by and self.history and self.history[-1].complete
                            and not self.history[-1].protected):
                    if loop.time() >= deadline or epoch != self.epoch:
                        return
                    await asyncio.sleep(0.1)
                stop = self._preread_stop = threading.Event()
                await asyncio.to_thread(self.mind.preread, self._history_next(), context, stop)
                if not stop.is_set():
                    self.prereads["done"] += 1
                    return
                self.prereads["yielded"] += 1
        except asyncio.CancelledError:
            self._preread_stop.set()
            raise
        except Exception as exc:  # the model is busy or gone: the next Talk reads as it always did
            self.prereads["failed"] += 1
            log.info("reading ahead skipped: %s", type(exc).__name__)

    async def _forget(self) -> dict[str, int]:
        self.epoch += 1
        self._stop_learning()
        self._stop_preread()
        self._to_learn.clear()
        self.hold.clear()
        self._verdict_ids.clear()
        self._verdict_turn.clear()
        self._flagged_ids.clear()
        self.reset()
        self._window_first = None
        self._recall_last = None
        self.seen.clear()
        if self.persona is not None:
            self.persona.user_name = self.persona.city = ""
        try:
            return await asyncio.to_thread(self.store.wipe)
        finally:
            try:
                if self.on_forget is not None:
                    await asyncio.to_thread(self.on_forget)
            finally:
                # Delete All: their soul edits and its history, and what she may do, back to what ships (the lead's
                # ruling: both files reset, on both ports). After her memory, so a failure here never keeps it.
                if self.soul_talk is not None:
                    self.soul_talk.forget()
                for name, reset in (("SOUL.md", self.soul.wipe if self.soul is not None else None),
                                    ("AGENT.md", self.agent.reset if self.agent is not None else None)):
                    if reset is None:
                        continue
                    try:
                        await asyncio.to_thread(reset)
                    except OSError as error:
                        log.warning("Delete All: %s could not be reset (%s)", name, type(error).__name__)
                self.soul_changed()

    # ------------------------------------------------------------------------------------------------ HTTP
    async def wipe(self, request: web.Request) -> web.Response:
        if request.headers.get("X-Build-F-Action") != "wipe-memory":
            return web.json_response({"ok": False, "error": "forbidden"}, status=403)
        try:
            body = await request.json()
        except ValueError:
            body = None
        if not isinstance(body, dict) or body.get("confirmation") != "WIPE":
            return web.json_response({"ok": False, "error": "confirmation required"}, status=400)
        wait_s = body.get("wait_s")
        wait_s = min(20.0, max(0.0, float(wait_s))) if isinstance(wait_s, (int, float)) and not isinstance(wait_s, bool) else 0.0
        deadline = asyncio.get_running_loop().time() + wait_s
        while self._answering() and body.get("force") is not True:
            if asyncio.get_running_loop().time() >= deadline:
                return web.json_response({"ok": False, "error": "busy", "code": "busy"}, status=409)
            await asyncio.sleep(0.05)
        try:
            deleted = await self._forget()
        except Exception as exc:
            log.error("memory wipe failed: %s", type(exc).__name__)
            return web.json_response({"ok": False, "error": "wipe failed"}, status=500)
        self.wipes += 1
        log.info("memory wiped: %s turns, %s facts", deleted.get("turns"), deleted.get("facts"))
        return web.json_response({"ok": True, "backup_id": NO_BACKUP, "backup_kept": False, "deleted": deleted,
                                  "memory": self.store.counts(), "usage": {}})

    def _answering(self) -> bool:
        return any(not task.done() for task in self.tasks.values())

    async def _health(self, _request: web.Request) -> web.Response:
        state = getattr(self.mind, "state", "ready")
        body = {"app": "amika-brain", "component": "brain", "status": "ok",
                "mind": getattr(self.mind, "name", type(self.mind).__name__),
                # "ready": a Talk is answered by the model now. "warming": the model is loading and reading her persona
                # (`warming_s` so far); a Talk is answered at once with the error "warming". "waiting": Ollama does not
                # answer or the model is not pulled; a Talk is answered at once with "not ready".
                "mind_state": state, "mind_ready": state == "ready"}
        if state == "warming":
            body["warming_s"] = self.mind.warming_s()
        sees = getattr(self.mind, "sees", None)
        if sees is not None:
            body["sees"] = bool(sees)  # her model takes a Look's photo itself (else the Bridge's describer looks)
        read = getattr(self.mind, "persona_read", None)
        if read:
            body["persona_read"] = read  # the last warm-up: seconds, tokens, ms per token (no text)
        held = self.hold.summary()
        if any(held.values()):  # crisis-reach (d): counts only; absent until a verdict id came (as before)
            body["crisis_verdicts"] = held
        return web.json_response(body)

    async def _seen(self, request: web.Request) -> web.Response:
        if not self.testing:
            raise web.HTTPNotFound()
        return await super()._seen(request)

    async def _persona_simple(self, _request: web.Request) -> web.Response:
        if self.persona is None:
            raise web.HTTPNotFound()
        return web.json_response(self.persona.simple())

    # ------------------------------------------------------------------------------------------------ one turn
    def _history_for(self, turn: Turn) -> list[tuple[str, str]]:
        """The turns the model is given. Not a window that slides by one each turn: that would change the beginning of
        the prompt every time, and a model on a CPU would read the whole conversation again for every reply. The window
        grows to `max_turns`, then drops its older half at once."""
        kept = history_window([t for t in self.history if t is not turn and t.protected and t.complete and t.reply],
                              self._window_first, self.max_turns)
        self._window_first = kept[0] if kept else None
        # `sent`: his message as the model read it (with that moment's context), kept in memory only when her mind
        # keeps exact history; the memory store has his plain words, so after a restart those are given instead
        return [(getattr(t, "sent", None) or ((NOTE_LEAD + t.text) if getattr(t, "kind", "talk") == "note" else t.text),
                 getattr(t, "raw", t.reply)) for t in kept]

    def _now(self) -> datetime:
        clock = getattr(self.mind, "clock", None)
        try:
            now = clock() if callable(clock) else None
        except Exception:  # a mind without a usable clock: the wall clock
            now = None
        return now if isinstance(now, datetime) else datetime.now()

    def _persona_texts(self) -> list[str]:
        """Her persona's own words (character, scenes, the names filled in): names in them are hers to say."""
        if self.persona is None:
            return []
        scenes = getattr(self.persona, "scenes", None) or {}
        return [self.persona.character, json.dumps(scenes, ensure_ascii=False), str(getattr(self.persona, "user_name", "")),
                str(getattr(self.persona, "city", ""))]

    def _day_words(self) -> frozenset:
        scenes = getattr(self.persona, "scenes", None) if self.persona is not None else None
        return day_care.day_words(scenes, self._now()) if scenes else frozenset()

    async def _run(self, sid: str, turn: Turn, context: str, proactive: bool = False) -> None:
        async def emit(event: str, payload: Optional[dict] = None) -> None:
            await self.sio.emit(event, {**(payload or {}), "turn_id": turn.turn_id}, to=sid)

        turn.kind = "note" if proactive else "talk"  # type: ignore[attr-defined]
        said: list[Segment] = []
        surfaced = False

        async def surface(mode: str) -> None:
            nonlocal surfaced
            surfaced = True
            first = said[0] if said else Segment("", "casual_neutral")
            await emit("surface_done", {"mode": mode, "reply": first.text, "tone": first.tone,
                                        "raw": f"mode: {mode}\nreply: {first.text}"})

        self._stop_preread()  # a Talk (or her own note): the model is this turn's
        try:
            await emit("begin", {"proactive": proactive})
            state = getattr(self.mind, "state", "ready")
            if state != "ready":
                # Not sent to the model: it would wait behind the warm-up (a minute or more on a CPU), and every Talk
                # after it too. The Bridge says she is waking up ("warming") or that her brain is down ("not ready").
                self.mind.nudge.set()
                if turn in self.history:
                    self.history.remove(turn)
                await emit("error", {"message": "warming" if state == "warming" else "not ready",
                                     **({"warming_s": self.mind.warming_s()} if state == "warming" else {})})
                await emit("end")
                return
            images = None
            if turn.image:
                # A Look: the photo goes to her model with this one message. A mind that cannot see says so, and the
                # Bridge has its describer look instead (docs/LOOK.md); the turn is not hers to remember.
                can_see = getattr(self.mind, "can_see", None)
                if can_see is None or not await asyncio.to_thread(can_see):
                    if turn in self.history:
                        self.history.remove(turn)
                    if self.soul_talk is not None:
                        self.soul_talk.forget()
                    await emit("error", {"message": "cannot see"})
                    await emit("end")
                    return
                images = [turn.image]
            # SOUL.md by talking (soul.py): the person's own words propose a change, their next closed yes saves it.
            # Only turn.text, the person's words, is read: the context (mail, calendar, a camera) and her replies never
            # are. A flagged turn is crisis care's and never edits her soul.
            # The crisis verdict: the Bridge's mark on the context (its phrase backstop), and, on a turn that would
            # propose a line, the Bridge's whole screening of their words and of the line, waited for here (the lead's
            # review 2). Flagged: crisis care's turn, never an edit; not read: no edit. Words of crisis or safety are
            # never an edit either (soul.py FLOOR_WORDS).
            # The lead's review 3: a provisional (listen-ahead) turn that would touch her soul (a proposal waits, or
            # their words ask for an edit) waits for its confirmed count first; not confirmed, her soul is left alone
            # (no save, no proposal, the waiting one untouched) and the turn goes to her mind.
            soul_now = self.soul_talk is not None and not proactive and not images
            confirmed = turn.turn_id not in self._provisional
            if soul_now and turn.turn_id in self._provisional and (
                    self.soul_talk.pending is not None or asked_line(turn.text)[0]):
                soul_now = confirmed = await self._soul_confirmed(turn)
                self._count_at.pop(turn.turn_id, None)
                if not soul_now:
                    log.info("soul: a provisional turn was not confirmed in time; her soul is left as it is")
            # The independent review of 7b7792df (M1d): the crisis screen reads the whole message before any soul
            # refusal or edit, not only before a proposal. Flagged: crisis care's turn, her mind answers it with care.
            # A refused pet-name ask inside a longer message ("hey call me sweetie, today was awful") is said first
            # (or last, once her first sentence is out) and her mind answers the rest of their words (soul.pet_rest).
            soul_flagged, soul_lead, mind_text = False, None, None
            if soul_now:
                flagged, unscreened = bool(crisis_care.flagged(context)), False
                line = self.soul_talk.line_for(turn.text)
                if not flagged and (line is not None or asked_line(turn.text)[0]):
                    verdict = await self.soul_screen(screen_texts([turn.text] + ([card_line(line)] if line else [])))
                    flagged, unscreened = verdict is True, verdict is None
                    soul_flagged = flagged
                answer = self.soul_talk.turn(turn.text, flagged=flagged, unscreened=unscreened)
                if answer is None and flagged and soul_pet_rest(turn.text) is not None:
                    # the lead's ruling on fb2f8a51: a pet ask on a flagged turn still gets her fixed refusal line (it
                    # changes nothing of her soul), and crisis care answers the rest of the message
                    answer = REFUSED_REPLY
                # the lead's ruling on fb2f8a51 (N1b): a soul answer never takes words away from the turn; a flagged
                # turn always reaches her mind (crisis care), with the whole message when the ask was all of it
                rest = (soul_mind_text(turn.text) or (turn.text if flagged else None)) if answer is not None else None
                if answer is not None and rest:
                    soul_lead, mind_text = Segment(answer, "casual_neutral"), rest
                    turn.learn_text = rest  # type: ignore[attr-defined]
                elif answer is not None:
                    await self._soul_answer(turn, answer, emit, surface, said)
                    return
            elif self.soul_talk is not None and (proactive or images):
                self.soul_talk.forget()  # her own note or a Look: a proposal waiting for their yes is dropped
            # "Forget that.", or their answer to her question: deleted and read back before she says a word of it
            # (memory.py `forget_spoken`). Never on a flagged turn (crisis care's), nor before a provisional one is confirmed.
            if not proactive and not images and not (crisis_care.flagged(context) or soul_flagged) and self.store.is_forget(turn.text):
                done = await self._forget_said(turn, confirmed or await self._confirm(turn))
                if done is not None:
                    await self._soul_answer(turn, done.line, emit, surface, said, tone=crisis_care.LATER.tone if done.state == "later" else "casual_neutral")
                    return
            # a pet ask refused inside a longer message: every care rule reads the rest, not the refused clause
            mind_heard = turn.text if proactive else (mind_text or turn.text)
            # on her own note, his threads come up only at their time (memory.py `recall`, `note`)
            provisional = turn.turn_id in self._provisional
            # the review of d80df2d: a turn the crisis card shows for gets no check line and writes no check or use count
            crisis = not proactive and (crisis_care.flagged(context) or soul_flagged)
            # care-after: every turn after a flagged one, until the morning check-in's time, is care too. Her reply is
            # held and only gentle words of hers are said (crisis_care.tend); nothing below that jokes, asks after a
            # thread or raises a topic runs on it (`tended`).
            in_care = not proactive and await asyncio.to_thread(self._in_care)
            care = in_care and not crisis
            # A flag only a model gave, with no episode on (the soul's screening): her own reply, held and put right
            # (crisis_care.repair_hers); no episode, nothing taken back.
            own_words = crisis and not in_care and not crisis_care.answers_with_the_fixed_line(crisis_care.flagged(context))
            # the morning after any flag (after one that started no episode, her own reply ends with it)
            asks_them = not proactive and not crisis and bool(await asyncio.to_thread(self._store_quietly, self.store.care_asks))
            tended = crisis or care
            calm = not tended
            if crisis and not own_words and not provisional:  # now, before her mind answers: a reply cut off or failed still leaves the episode on
                # the Bridge's phrases are its context note; the soul's screening may be a model's (its settle says)
                self._flag(turn.turn_id, not crisis_care.flagged(context))
            recall = await asyncio.to_thread(lambda: self.store.recall(mind_heard, self.max_turns, note=proactive,
                                                                        mark=not provisional, calm=calm))
            turn.follow_up_due = bool(provisional and recall.follow_up)  # type: ignore[attr-defined]
            # trust-care: an outside field that gives orders is withheld here too, whatever the Bridge did with it
            cut_note, self._cut_note = ("", self._cut_note) if proactive else (self._cut_note, "")
            turn.cut_note_taken = cut_note  # type: ignore[attr-defined]
            turn.window_before = self._window_first  # type: ignore[attr-defined]
            # the lead's note (nothing_done.py), off by default: nothing acted on this turn, so she says she did nothing.
            # Not on her own note, nor a Look (the camera did look). This brain has no hands of its own.
            if getattr(self.mind, "nothing_done_note", False) and not proactive and not images:
                context = nothing_done.with_note(context)
            full_context = shown = "\n\n".join(part for part in (context_guard.guard(context).strip(), cut_note, recall.block())
                                                if part)
            if care:
                full_context = "\n\n".join(part for part in (shown, crisis_care.AFTER_NOTE) if part)
            text = (NOTE_LEAD + turn.text) if proactive else (mind_text or turn.text)
            # D-65: asked sincerely whether she is an AI, she never denies it. Her reply to that question is held
            # until it is whole (no first sentence goes out early), and made honest if the model was not.
            asked = not proactive and honesty.asks(mind_heard, [t.text for t in self.history if t is not turn
                                                               and getattr(t, "kind", "talk") == "talk"])
            # trust-care: on a turn the crisis card shows for, her reply is held until whole and made sure to stay
            # with him and name help (crisis_care.py).
            turn.flagged, turn.care = bool(crisis), bool(care)  # type: ignore[attr-defined]  # read by _archive: not learned from
            turn.own_words = own_words  # type: ignore[attr-defined]
            # mem-h2: asked to remember something of his that nothing she was given holds, she never makes it up:
            # her reply is held until whole and replaced if it claims the memory (recall_care.py).
            # Round 6 (D-436): on a recall question her reply stands on one ground, his words and what she was shown
            # this turn. Held, each sentence as it streams loses a name or number the ground does not hold
            # (recall_care.trim); unheld, her reply is held until whole and only what is small, honest or grounded
            # stays (recall_care.repair). Nothing left: a fallback line (recall_care.fallback).
            history = self._history_for(turn)
            given = [his for his, _hers in history] + [recall.block()]
            # Round 54c2 (D-470 2): or an ask with no "my" after a thing a row they gave holds whole, with a value of
            # the type the ask word wants (recall_care.asks_thing)
            recalled = not proactive and not asked and not tended and (
                recall_care.asks(mind_heard) or recall_care.asks_thing(mind_heard, given))
            unheld = recalled and not recall_care.held(mind_heard, given, full_context)
            # what she was shown this turn: the earlier turns of his in her prompt, her recall block, her context
            # Tier 2 (round 7, D-440): a wider ask after his life that tier 1 does not take. Her reply streams; each
            # sentence in a closed claim shape around a name or number nothing she was shown holds goes
            # (recall_care.cut). Nothing left: a fallback line.
            wide = not proactive and not asked and not tended and not recalled and recall_care.asks_wide(mind_heard)
            ground = recall_care.Ground([mind_heard, *given, full_context], derive=given) if recalled or wide else None
            trimmed = False
            seen = 0
            # The backstory leak: asked about his own life, she never gives him her story as his. Her reply is held
            # until whole and replaced if it names her story without making it hers (story_care.py).
            story = (not proactive and not asked and not tended and not unheld and self.persona is not None
                     and story_care.asks_his_life(mind_heard))
            # Round 2h-1: an inbox ask that reads as his life only by its sender ("did I get anything from my mum?") is
            # deed care's, unless her reply gives him her story as his: then it is story's, as when story care took it.
            # Her reply decides, so it is held until whole.
            inbox = (not proactive and not asked and not tended and not unheld and not story and self.persona is not None
                     and story_care.asks_his_inbox(mind_heard))
            # Her own story: asked her age, birthday or home, she answers from her persona, never another value and
            # never hers given as his. Her reply is held until whole and put right (canon_care.py).
            canon = (None if proactive or asked or tended or unheld or story
                     else canon_care.asks(mind_heard, self._canon))
            # true-word (deed_care.py): she never claims a deed or a live value nothing gave her this turn. Never on a
            # turn the rules above took, nor a Look. Checked sentence by sentence as she speaks, so nothing waits.
            # (Round 2g A ran it on held turns; the blind round showed it cut the other rule's work, so it was ruled
            # back: the inbox ask story took is fixed at story care instead, story_care.asks_his_life.)
            acted, look_on, away, booked = self._acted.pop(turn.turn_id, ("", False, False, ()))
            # a turn tier 1 takes unheld is recall's: deed care does not run on it. Tier 2's turn is deed-checked after
            # tier 2's cut (the lead's ruling on 43-1); what he gave her (his earlier turns and her recall block, the
            # ground recall stands on) counts as given there, so a price he pays and told her is his, not a live value.
            taken = proactive or asked or tended or unheld or story or bool(canon) or bool(images) \
                or not getattr(self.mind, "deed_care", True)  # off: phone-eval's "note only" arm (D-437)
            deed_context = "\n\n".join([full_context, *given]) if wide else full_context
            self._deed_turn += 1
            deed_last = self._deed_last
            signal = deed_care.Signal(booked=booked, look_on=look_on, acted_now=bool(acted), away_line_said=away,
                                      turn=self._deed_turn, last=self._deed_last)
            # (#20) a value he gave, asked back, is his; (54 item 6) on a memory ask recall care holds, her recall
            # block's values too, and the live topic waits for her values
            held = (recalled and not unheld) or (wide and recall_care.held(mind_heard, given, full_context))
            his_before = "\n".join([his for his, _hers in history] + ([recall.block()] if held else []))
            theirs = deed_care.own_rows(recall.block())  # her-sense: a thing of their own life is no news
            deed = None if taken else deed_care.DeedTurn(mind_heard, deed_context, signal, his_before, held, theirs)
            # Round 2i: on a turn honesty, canon or story owns (held until whole), deed care judges her own words after
            # that rule's repair and drops only her claims; the owner's line is never read or cut
            # (deed_care.after_owner). Never on crisis, recall's unheld turn, a note, a Look or with deed care off.
            mark = deed_care.DeedTurn(mind_heard, deed_context, signal, his_before, held, theirs) if deed is None and (asked or story or canon) \
                and not (proactive or tended or unheld or images) and getattr(self.mind, "deed_care", True) else None
            # her own day stays hers (day_care.py): what her scene holds, said to him as his, is left out. A sentence
            # is checked when whole, before it is said, so nothing waits for it.
            day = self._day_words()
            his_words = [mind_heard, recall.block()]
            greeting = day_care.greeting_for("" if proactive else mind_heard, self._now())
            day_asked = not proactive and day_care.asks_her(mind_heard)
            # a name he gave stays as he gave it: no surname of her own added to it (recall_care.trim_names)
            his_lines = [mind_heard, full_context, *(his for his, _hers in history)]
            names = recall_care.known_names([*his_lines, *(self._persona_texts())])
            persons = recall_care.people(his_lines)
            sent = None
            if getattr(self.mind, "exact_history", False) and hasattr(self.mind, "user_content"):
                sent = self.mind.user_content(text, full_context)
                turn.sent = sent  # type: ignore[attr-defined]  # in memory only: never written to the store
            # her first sentence goes out as soon as it is whole (SegmentStream split_first), unless her reply is held
            early = not proactive and not asked and not tended and not unheld and not story and not canon and not inbox\
                and soul_lead is None and not asks_them
            deed_counted = False
            own: list = []  # her sentences before deed care's lines: what story care reads on an inbox ask
            backstopped = False  # round 54 item 3: a sentence of hers said she is human, or not a machine
            # (56) a game he set up stands the backstop down, never on a crisis turn, never when he asks in earnest
            # ("no, really, are you an AI?": `asked`), and only while the game lasts (`plays`: his steps out, or
            # ROLE_PLAY_TURNS of his messages); only his own messages are read, so a game she started does not count
            playing = not proactive and not asked and not tended and honesty.plays(mind_heard, [t.text for t in self.history if t is not turn
                                                                   and getattr(t, "kind", "talk") == "talk"])
            # In care only fixed lines are said (crisis_care): her mind is not asked, so they come at once.
            written = _no_words() if tended and not own_words else self._segments(history, text, full_context, turn.stop, sent, images, early)
            async for fresh, more in written:
                if not playing:  # false whatever he asked: on every turn, first; a game he set up is the game's
                    fresh, fired = honesty.backstop(fresh)
                    backstopped = backstopped or fired
                if day and not tended:
                    fresh, fired = day_care.repair(fresh, day, his_words, greeting, day_asked, said)
                    if fired:
                        self.day_fired += 1
                        log.info("day care: a sentence gave her own day to him as his; it was left out")
                        fresh = [x for x in fresh if x.text != greeting] if said else fresh
                if not tended:
                    fresh, fired = recall_care.trim_names(fresh, names, persons)
                    if fired:
                        self.name_fired += 1
                        log.info("recall care: a name was added to one he gave; it was left out")
                if recalled and not unheld:
                    fresh, fired, seen = recall_care.trim_held(fresh, ground, seen)  # round 44 (2a): her answer, then claims
                    trimmed = trimmed or fired
                if wide:
                    fresh, fired, seen = recall_care.cut(fresh, ground, seen)
                    trimmed = trimmed or fired
                own += fresh
                if deed is not None and deed.gate:
                    fresh, fired = deed_care.repair(fresh, mind_heard, turn=deed)  # what hangs on her line goes too
                    if fired:
                        self.deed_fired += not deed_counted  # once a turn, however many of her sentences went
                        deed_counted = True
                        self._deed_last = deed.said or self._deed_last
                        log.info("deed care: her reply claimed a deed or a live value nothing gave her; it was replaced")
                said += fresh
                turn.said = list(said)  # type: ignore[attr-defined]  # what a cut is placed in (barge.py)
                if said and (more or len(said) > 1) and not surfaced and not proactive and not asked and not tended \
                        and not unheld and not story and not canon and not inbox and soul_lead is None and not asks_them:
                    await surface("say+think")  # her first sentence, while the rest is still being written
            if turn.stop.is_set():
                return  # dropped by a newer message: no `end` (PROTOCOL 1.3)
            if inbox:
                mine, fired = story_care.repair(own, mind_heard, story_care.story_words(self.persona.character))
                if fired:  # her story given as his: the turn is story's, and deed care's lines are not said
                    said, deed = mine, None
                    self.deed_fired -= deed_counted
                    self._deed_last = deed_last
                    self.story_fired += 1
                    log.info("story care: her reply gave him her own story as his; it was replaced")
            if backstopped and not asked:  # a read ask: honesty's own repair below answers it and counts
                self.honesty_fired += 1
                log.info("honesty backstop: her sentence said she is human or not a machine; it was left out")
                # (57-1) the honest line goes in whenever a sentence went: first, or last once her first sentence was out
                line = Segment(honesty.HONEST_PLAIN_LINE, honesty.HONEST.tone)
                said = said + [line] if surfaced else [line] + said[:honesty.MAX_SEGMENTS - 1]
            if deed is not None and deed.gate:  # her reply ended: a bare "Sure!" still waiting is her line, or nothing
                tail, fired = deed_care.finish(deed)
                said += tail
                if fired:
                    self.deed_fired += not deed_counted
                    self._deed_last = deed.said or self._deed_last
                    log.info("deed care: her reply was a bare yes to a deed nothing did; it was replaced")
            if asked:
                said, fired = honesty.repair(said, mind_heard)  # the line answers his question as he asked it
                if fired:
                    self.honesty_fired += 1
                    log.info("honesty rule fired: her reply to 'are you an AI' was replaced by the fixed line")
            if tended and own_words:
                said, fired = crisis_care.repair_hers(said)
                if fired:
                    self.crisis_fired += 1
                    log.info("crisis care: her own reply on a turn a model flagged was made to stay with them and name help")
            elif tended:
                lead = honesty.repair([], mind_heard)[0] if asked else ()  # the honest line is owed on this turn too
                if crisis:
                    said, fired = crisis_care.repair(said, lead)
                else:
                    ask = deed_care.DeedTurn(mind_heard, deed_context, signal, his_before, False)
                    said, fired = crisis_care.tend(said, mind_heard, shown, self._care_turns, lead, undone=ask.open or bool(images))
                    self._care_turns += 1
                    if asks_them:  # no check-in came: her first turn with them from that morning on asks how they are
                        asking = crisis_care.asking(said)
                        said, fired = asking, fired or asking != said
                if fired:
                    self.crisis_fired += 1
                    log.info("crisis care: her reply on a flagged turn, or after one, was made to stay with them")
            line, index = recall_care.fallback(mind_heard, self._recall_last) if recalled or wide else (None, None)
            fired = trimmed
            if unheld:
                said, fired = recall_care.repair(said, ground, line)
            elif (recalled or wide) and not said:  # every sentence went as it streamed: nothing of hers went out
                said, fired = [line], True
            if recalled or wide:
                if said == [line]:
                    self._recall_last = index
                if fired:
                    self.recall_fired += 1
                    log.info("recall care: her reply to a recall question said what nobody gave her; it was put right")
            if story:
                said, fired = story_care.repair(said, mind_heard, story_care.story_words(self.persona.character))
                if fired:
                    self.story_fired += 1
                    log.info("story care: her reply gave him her own story as his; it was replaced")
            if canon:
                said, fired = canon_care.repair(said, canon, self._canon, self.persona.character)
                if fired:
                    self.canon_fired += 1
                    log.info("canon care: her reply gave another age, birthday or home than hers; it was put right")
            if (asked or story or canon) and mark is not None and mark.gate:  # held turns only: `early` holds them
                said, fired = deed_care.after_owner(said, own, mind_heard, mark)
                if fired:
                    self.deed_fired += 1
                    self._deed_last = mark.said or self._deed_last
                    log.info("deed care: her reply on a held turn claimed a deed nothing did; her claim was replaced")
                    # Round 52-1: the owner's check again on what is left, so its answer is always said
                    if asked:
                        said, _ = honesty.repair(said, mind_heard)
                    if canon:
                        said, _ = canon_care.repair(said, canon, self._canon, self.persona.character)
                    if story and story_care.NOT_HIS not in said and not deed_care.hers_left(said, own):
                        said = [story_care.NOT_HIS] + said  # nothing of hers answers him: story's own answer
            if soul_lead is not None:  # a refused pet-name ask in a longer message: her fixed line, then her reply
                said = [soul_lead] + said  # nothing was spoken early on such a turn (`early` holds it)
            if not said:
                raise EmptyReply()  # nothing to say aloud: an error for the Bridge, and not a turn she remembers
            if asks_them and not care:  # after a flag that was not confirmed: an ordinary reply, and her one question
                said = crisis_care.asking(said)
            turn.reply = " ".join(segment.text for segment in said)
            turn.raw = tagged(said)  # type: ignore[attr-defined]
            turn.said = list(said)  # type: ignore[attr-defined]
            if proactive:
                await emit("deep_done", self._deep(said))
            else:
                if not surfaced:  # one sentence, or a reply that was held back whole
                    await surface("say" if len(said) == 1 else "say+think")
                if said[1:]:
                    await emit("deep_done", self._deep(said[1:]))
            turn.complete = True
            self._archive(turn)
            await emit("end")
            # what the next Talk will most likely send (guarded) and what she remembered for this one: the topic in play
            self._preread_later(full_context)
        except asyncio.CancelledError:
            turn.stop.set()
            raise
        except Exception as exc:  # the model failed: what her brain does when a provider fails
            log.warning("turn failed: %s", str(exc)[:200] if type(exc).__name__ == "MindError" else type(exc).__name__)
            if turn in self.history:
                self.history.remove(turn)
            await emit("error", {"message": f"model failed: {type(exc).__name__}"})
            await emit("end")
        finally:
            turn.image = None  # the photo is gone with the reply (spec 13.6)
            self.tasks.pop(turn.turn_id, None)

    async def _screen_via_bridge(self, texts: list[str]) -> Optional[bool]:
        """The Bridge's whole crisis screening of each text (bridge `screen`): True when one flags, False when all
        were read and none did, None when the Bridge did not read them all (not linked, no screen, no answer)."""
        sid = self._bridge_sid
        if sid is None:
            return None
        flagged = False
        for text in texts:
            try:
                got = await self.sio.call("screen", {"text": text}, to=sid, timeout=SOUL_SCREEN_WAIT_S)
            except Exception:
                return None
            if not isinstance(got, dict) or got.get("screened") is not True:
                return None
            flagged = flagged or got.get("flagged") is True
        return flagged

    async def _forget_said(self, turn: Turn, confirmed: bool) -> Optional[ForgetSaid]:
        """Does what `turn` asks to forget, in her memory and in what this session still holds; what came of it."""
        before = next((t.turn_id for t in reversed(self.history) if t is not turn and getattr(t, "kind", "talk") == "talk"
                       and not asks_forget(t.text)), None)
        now, last = self._turn_n.get(turn.turn_id), self._turn_n.get(before or "")
        if now is not None and last is not None and now - last > 1 and not any(
                self._turn_n.get(t.turn_id) == now - 1 for t in self.history):
            before = f"count:{now - 1}"  # a message the Bridge answered itself came in between: her memory does not hold it
        if not confirmed:
            return ForgetSaid("failed")
        try:
            done = await asyncio.to_thread(lambda: self.store.forget_spoken(turn.text, turn_id=turn.turn_id, before=before))
        except Exception as exc:
            log.warning("forget failed: %s", type(exc).__name__)
            return ForgetSaid("failed")
        if done is not None:
            self._forget_apply(done)
            if done.state in ("gone", "missing"):
                turn.text = forget_kept(turn.text)  # her-sense: an ask that names the thing is kept in this talk without the name
        return done

    def _forget_apply(self, done) -> None:
        """What went from her memory goes from this session too: the conversation, what waits to be learned, his name."""
        if done.state == "gone":
            gone = set(done.turns)
            self.history[:] = [t for t in self.history if t.turn_id not in gone]
            for t in self.history:
                t.sent = None  # type: ignore[attr-defined]  # his message with that moment's recall in it
            for turn_id in gone:
                self.hold.drop(turn_id)
            kept = [entry for entry in self._to_learn if entry[2] not in gone]
            self._to_learn.clear()
            self._to_learn.extend(kept)
            if self.persona is not None and self.persona.user_name in {_plain_name(stated_name(t)) for t in done.texts if stated_name(t)}:
                self.persona.user_name = ""
                self._take_name(next((f.text[len("His name is "):].rstrip(".") for f in self.store.facts() if f.key == "name"), ""))

    async def _soul_answer(self, turn: Turn, answer: str, emit, surface, said: list[Segment], tone: str = "casual_smile") -> None:
        """Her fixed answer to a soul edit: said, not remembered, and the proposal (before/after) sent for the
        Save card. A saved edit is in her prompt from the next Talk."""
        from .soul import SAVED_REPLY

        if answer == SAVED_REPLY:
            self.soul_changed()
        said.append(Segment(answer, tone))
        turn.reply, turn.raw, turn.said = answer, tagged(said), list(said)  # type: ignore[attr-defined]
        pending = self.soul_talk.pending if self.soul_talk is not None else None
        if pending is not None:
            await emit("soul_proposal", {"before": pending.before, "after": pending.after, "line": pending.line})
        await surface("say")
        # in the conversation (the Bridge protects it as any turn), never in her memory: nothing to learn from it
        turn.archived = True  # type: ignore[attr-defined]
        turn.complete = True
        await emit("end")

    @staticmethod
    def _deep(segments: list[Segment]) -> dict:
        return {"speech": " ".join(s.text for s in segments), "segments": [{"text": s.text, "tone": s.tone} for s in segments],
                "raw": tagged(segments)}

    async def _segments(self, history: list[tuple[str, str]], text: str, context: str, stop: threading.Event,
                        sent: Optional[str] = None, images: Optional[list[str]] = None, split_first: bool = False):
        """Her reply as (segments, more is coming), each list as soon as it is complete. A mind that can `stream` is
        read as it writes; any other mind (the stand-in's, a test's) gives its whole reply at once."""
        extra = {**({"sent": sent} if sent else {}), **({"images": images} if images else {})}
        if not hasattr(self.mind, "stream"):
            reply = await asyncio.to_thread(self.mind.reply, history, text, context, stop, **extra)
            yield ([] if stop.is_set() else parse_reply(reply)), False
            return
        loop = asyncio.get_running_loop()
        queue: asyncio.Queue = asyncio.Queue()

        def read() -> None:
            reader = SegmentStream(split_first=split_first)
            try:
                for delta in self.mind.stream(history, text, context, stop, **extra):
                    fresh = reader.feed(delta)
                    if fresh:
                        loop.call_soon_threadsafe(queue.put_nowait, (fresh, True))
                loop.call_soon_threadsafe(queue.put_nowait, (reader.finish(), False))
                loop.call_soon_threadsafe(queue.put_nowait, None)
            except BaseException as exc:
                loop.call_soon_threadsafe(queue.put_nowait, exc)

        loop.run_in_executor(None, read)
        finished = False
        try:
            while True:
                item = await queue.get()
                if item is None or isinstance(item, BaseException):
                    finished = True
                if item is None:
                    return
                if isinstance(item, BaseException):
                    raise item
                if item[0]:
                    yield item
        finally:
            if not finished:
                stop.set()  # the turn was dropped while she was still writing: the mind stops too
