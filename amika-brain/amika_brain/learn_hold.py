"""What her brain learns from a turn waits for the crisis verdict on it and on the turn after it (crisis-reach (d), D-469).

The Bridge screens their words after she has answered: the phrases, the turn read with the one before it (the pair), the
screen's model and the guard. A turn of theirs whose `message` carried `verdict_id` is kept in her memory at once (her
history has its words for the next turn), and what it teaches her (the rules' facts, a stated name, the learn call)
waits here until:

- its own verdict came clear (a `settle` for its id), and
- the verdict on the turn after it came too (clear: it is learned now; flagged: neither half of the pair is learned),
  or PAIR_WINDOW_S has passed since it was kept with no turn after it flagged within that time.

A turn flagged by any source teaches her nothing, nor does the turn kept just before it when that one is within
PAIR_WINDOW_S: the same end state as the iPhone, whose BrainLearn.turnEnded takes the turn before back on every crisis
verdict within CrisisScreen.pairWindow (the Mac's store has no take-back, so it holds instead). A verdict that does not
come within VERDICT_WAIT_S of the keep counts as flagged (fail closed). Turns are learned in the order they were kept.

Care-after (docs/briefs/care-after.md): what they said in the hour before a flagged turn, and every turn after it until
the morning after, teaches her nothing either, on the iPhone and here (brain.py `_flag`, memory.py `flag_turn` and
`care_until`; the two stores must end the same: tests/test_learn_parity.py). Her brain has one conversation for every device, so "the turn after"
is the next turn she kept, from whichever device, as on the iPhone.

Memory only: a graceful shutdown (`close`) learns the held turns whose own verdict came clear; a crash forgets every
held turn (nothing is learned from them, the safe side). Delete All clears it. Counts only, never text, in logs and
/health. Never raises into her turn.
"""
from __future__ import annotations

import logging
import time
from dataclasses import dataclass
from typing import Any, Callable, Optional

# bridge/crisis.py PAIR_WINDOW_S and AmikaCore CrisisScreen.pairWindow (tests/test_learn_hold.py checks the Bridge's).
PAIR_WINDOW_S = 600.0
VERDICT_WAIT_S = 30.0  # a kept turn's own verdict comes within this, or the turn counts as flagged
HELD_MAX = 64  # held turns, and verdicts that came before their turn was kept, at most (each)
log = logging.getLogger("amika_brain")


@dataclass
class _Held:
    verdict: str
    turn: Any
    at: float  # when it was kept (the hold's clock)
    learns: bool  # a talk turn not flagged by the Bridge's phrase mark
    flagged: Optional[bool] = None  # its own verdict: None while it has not come
    flagged_at: float = 0.0  # when its flag came (the pair window is counted to it, as BrainLearn.turnBefore does)
    withheld: bool = False  # flagged itself, or the turn before a flagged one


class LearnHold:
    """`keep(verdict, turn, learns)` when her memory kept a turn whose message carried a verdict id; `settle(verdict,
    flagged)` when the Bridge's verdict comes; `due()` when the next deadline passes (her brain schedules it from
    `next_due()`). `learn(turn)` is called for each turn that may teach her, in keep order."""

    def __init__(self, learn: Callable[[Any], None], clock: Callable[[], float] = time.monotonic):
        self.learn, self.clock = learn, clock
        self._held: list[_Held] = []
        self._early: dict[str, tuple[bool, float]] = {}  # verdict id -> (flagged, when): came before its turn was kept
        self.counts = {"clear": 0, "flagged": 0, "paired_out": 0, "expired": 0, "learned": 0, "over_cap": 0}

    @property
    def waiting(self) -> int:
        return len(self._held)

    def keep(self, verdict: str, turn: Any, learns: bool) -> None:
        verdict = str(verdict or "")[:64]
        held = _Held(verdict, turn, self.clock(), learns)
        early = self._early.pop(verdict, None)
        if early is not None:
            held.flagged, held.flagged_at = early[0], max(early[1], held.at)
            self._count_verdict(held.flagged)
        self._held.append(held)
        if held.flagged:
            self._pair_out(len(self._held) - 1)
        while len(self._held) > HELD_MAX:  # too many waiting: the oldest teaches her nothing (fail closed)
            self._held.pop(0)
            self.counts["over_cap"] += 1
        self.due()

    def settle(self, verdict: str, flagged: bool) -> None:
        """The Bridge's verdict for `verdict`. A second one for the same id can only make it flagged; one for a turn not
        kept yet waits for it (bounded); one for an id never kept ages out."""
        verdict = str(verdict or "")[:64]
        if not verdict:
            return
        now = self.clock()
        for i, held in enumerate(self._held):
            if held.verdict == verdict:
                if held.flagged is None:
                    held.flagged, held.flagged_at = bool(flagged), now
                    self._count_verdict(held.flagged)
                elif flagged and not held.flagged:
                    held.flagged, held.flagged_at = True, now
                if held.flagged:
                    self._pair_out(i)
                break
        else:
            before = self._early.pop(verdict, (False, now))
            self._early[verdict] = (before[0] or bool(flagged), before[1])
            while len(self._early) > HELD_MAX:
                self._early.pop(next(iter(self._early)))
        self.due()

    def due(self) -> None:
        """Verdicts that did not come in time count as flagged; then every held turn that is decided, from the oldest
        on, is learned (or dropped, withheld), up to the first that still waits."""
        now = self.clock()
        for verdict in [v for v, (_, at) in self._early.items() if now - at >= PAIR_WINDOW_S]:
            self._early.pop(verdict, None)
        for i, held in enumerate(self._held):
            if held.flagged is None and now >= held.at + VERDICT_WAIT_S:
                held.flagged, held.flagged_at = True, held.at + VERDICT_WAIT_S
                self.counts["expired"] += 1
                log.info("crisis verdict did not come in time: the turn is kept and nothing is learned from it")
                self._pair_out(i)
        while self._held:
            head = self._held[0]
            if head.withheld:
                self._held.pop(0)
                continue
            if head.flagged is None:
                return
            after = self._held[1] if len(self._held) > 1 else None
            if (after is None or after.flagged is None) and now <= head.at + PAIR_WINDOW_S:
                return  # the turn after it may still flag the pair (a flag at the window's very end still pairs, as
                # BrainLearn.turnBefore's `<= pairWindow`)
            self._held.pop(0)
            self._learn(head)

    def next_due(self) -> Optional[float]:
        """When `due` next has something to decide by the clock (None: nothing held)."""
        times = [h.at + (VERDICT_WAIT_S if h.flagged is None else PAIR_WINDOW_S + 0.001) for h in self._held
                 if not h.withheld]
        times += [at + PAIR_WINDOW_S for _, at in self._early.values()]
        return min(times) if times else None

    def drop(self, turn_id: str) -> None:
        """A kept turn was forgotten (dropped from her memory): nothing of it is learned."""
        self._held = [h for h in self._held if getattr(h.turn, "turn_id", None) != turn_id]

    def withhold(self, turn_ids: list[str]) -> None:
        """A flagged turn, what they said in the hour before it and since (care-after): nothing of it is learned."""
        for held in self._held:
            if getattr(held.turn, "turn_id", None) in turn_ids:
                held.withheld = True
        self.due()

    def clear(self) -> None:
        """Delete All: nothing held is learned."""
        self._held.clear()
        self._early.clear()

    def close(self) -> int:
        """A graceful shutdown: the held turns whose own verdict came clear are learned now (in keep order); the rest
        teach her nothing. Returns how many were learned."""
        learned = 0
        for held in self._held:
            if held.flagged is False and not held.withheld:
                self._learn(held)
                learned += 1
        self._held.clear()
        self._early.clear()
        return learned

    def summary(self) -> dict[str, int]:
        return dict(self.counts, waiting=len(self._held))

    def _pair_out(self, i: int) -> None:
        held = self._held[i]
        held.withheld = True
        if i > 0:
            before = self._held[i - 1]
            if not before.withheld and held.flagged_at - before.at <= PAIR_WINDOW_S:
                before.withheld = True
                self.counts["paired_out"] += 1

    def _count_verdict(self, flagged: bool) -> None:
        self.counts["flagged" if flagged else "clear"] += 1

    def _learn(self, held: _Held) -> None:
        if not held.learns:
            return
        self.counts["learned"] += 1
        try:
            self.learn(held.turn)
        except Exception as exc:  # her turn never pays for a failed write
            log.warning("memory write failed: %s", type(exc).__name__)
