"""crisis-reach (d), D-469 H4: what a turn teaches her waits for its own crisis verdict and the next turn's
(amika_brain/learn_hold.py). A fake clock; no socket, no model. Turn ids and words are made up."""
from __future__ import annotations

from types import SimpleNamespace

from amika_brain import learn_hold
from amika_brain.learn_hold import HELD_MAX, PAIR_WINDOW_S, VERDICT_WAIT_S, LearnHold


class Clock:
    def __init__(self) -> None:
        self.now = 1000.0

    def __call__(self) -> float:
        return self.now


def hold():
    clock, learned = Clock(), []
    return LearnHold(lambda turn: learned.append(turn.turn_id), clock), clock, learned


def turn(turn_id: str):
    return SimpleNamespace(turn_id=turn_id)


def test_the_pair_window_is_the_bridges_and_the_iphones():
    import pathlib
    import re

    root = pathlib.Path(__file__).resolve().parents[2]
    bridge = re.search(r"^PAIR_WINDOW_S = ([0-9.]+)", (root / "amika-watch-bridge/bridge/crisis.py").read_text(encoding="utf-8"),
                       re.M)
    swift = re.search(r"static let pairWindow: TimeInterval = ([0-9.]+)",
                      (root / "AmikaCore/Sources/AmikaCore/CrisisScreen.swift").read_text(encoding="utf-8"))
    assert bridge and swift and float(bridge.group(1)) == float(swift.group(1)) == PAIR_WINDOW_S == 600.0


def test_a_clear_turn_is_learned_once_the_next_turns_verdict_is_clear():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    assert learned == []  # its own verdict alone is not enough: the next turn may flag the pair
    clock.now += 20
    h.keep("v2", turn("t2"), True)
    assert learned == []
    h.settle("v2", False)
    assert learned == ["t1"] and h.waiting == 1  # t2 now waits for t3


def test_a_flag_on_the_next_turn_withholds_both_halves():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    clock.now += 30
    h.keep("v2", turn("t2"), True)
    h.settle("v2", True)
    clock.now += PAIR_WINDOW_S * 2
    h.due()
    assert learned == [] and h.waiting == 0
    assert h.counts["paired_out"] == 1 and h.counts["flagged"] == 1 and h.counts["clear"] == 1


def test_the_turn_after_a_flagged_turn_is_learned_as_on_the_iphone():
    h, clock, learned = hold()
    for i, flagged in ((1, True), (2, False), (3, False)):
        h.keep(f"v{i}", turn(f"t{i}"), True)
        h.settle(f"v{i}", flagged)
        clock.now += 10
    assert learned == ["t2"]


def test_with_no_turn_after_it_a_clear_turn_is_learned_when_the_pair_window_ends():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    clock.now += PAIR_WINDOW_S
    h.due()
    assert learned == []  # at the window's very end a flag on the next turn would still pair
    assert h.next_due() == 1000.0 + PAIR_WINDOW_S + 0.001
    clock.now += 0.001
    h.due()
    assert learned == ["t1"]


def test_a_flag_past_the_pair_window_does_not_reach_the_turn_before():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    clock.now += PAIR_WINDOW_S + 5  # no wake-up came in between: the flag still is too late to pair
    h.keep("v2", turn("t2"), True)
    h.settle("v2", True)
    assert learned == ["t1"] and h.counts["paired_out"] == 0


def test_the_next_turns_verdict_late_but_inside_the_window_still_pairs():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    clock.now += PAIR_WINDOW_S - 10
    h.keep("v2", turn("t2"), True)
    clock.now += 9
    h.settle("v2", True)  # 599 s after t1 was kept
    clock.now += 100
    h.due()
    assert learned == []


def test_a_verdict_that_never_comes_is_flagged_and_pairs_out_the_turn_before():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    clock.now += 5
    h.keep("v2", turn("t2"), True)  # no settle ever comes for v2
    clock.now += VERDICT_WAIT_S
    h.due()
    assert learned == [] and h.counts["expired"] == 1 and h.waiting == 0


def test_an_own_verdict_that_never_comes_teaches_nothing():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    assert h.next_due() == 1000.0 + VERDICT_WAIT_S
    clock.now += VERDICT_WAIT_S
    h.due()
    clock.now += PAIR_WINDOW_S
    h.due()
    assert learned == [] and h.counts["expired"] == 1


def test_a_verdict_before_its_turn_is_kept_still_counts():
    h, clock, learned = hold()
    h.settle("v1", False)
    h.settle("v2", True)
    h.keep("v1", turn("t1"), True)
    h.keep("v2", turn("t2"), True)
    clock.now += PAIR_WINDOW_S
    h.due()
    assert learned == [] and h.counts["paired_out"] == 1


def test_a_second_settle_can_only_make_it_flagged():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", True)
    h.settle("v1", False)
    clock.now += PAIR_WINDOW_S
    h.due()
    assert learned == []
    h.keep("v2", turn("t2"), True)
    h.settle("v2", False)
    h.settle("v2", True)
    clock.now += PAIR_WINDOW_S * 2
    h.due()
    assert learned == []


def test_an_unknown_id_is_harmless_and_ages_out():
    h, clock, learned = hold()
    h.settle("nobody", True)
    assert h.waiting == 0 and h.next_due() == 1000.0 + PAIR_WINDOW_S
    clock.now += PAIR_WINDOW_S
    h.due()
    assert h.next_due() is None
    h.settle("", True)  # an empty id: nothing
    assert h.next_due() is None


def test_turns_are_learned_in_the_order_they_were_kept():
    h, clock, learned = hold()
    for i in range(1, 6):
        h.keep(f"v{i}", turn(f"t{i}"), True)
        clock.now += 1
    for i in (5, 3, 4, 2, 1):  # verdicts in any order
        h.settle(f"v{i}", False)
    assert learned == ["t1", "t2", "t3", "t4"]


def test_a_turn_her_brain_does_not_learn_from_still_pairs():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    h.keep("v2", turn("t2"), False)  # the Bridge's phrase mark: kept, never learned, and its flag pairs
    h.settle("v2", True)
    clock.now += PAIR_WINDOW_S
    h.due()
    assert learned == []


def test_no_more_than_the_bound_wait_and_the_oldest_go_unlearned():
    h, clock, learned = hold()
    for i in range(HELD_MAX + 3):
        h.keep(f"v{i}", turn(f"t{i}"), True)
    assert h.waiting == HELD_MAX and h.counts["over_cap"] == 3
    for i in range(HELD_MAX + 3):
        h.settle(f"v{i}", False)
    assert learned[0] == "t3" and "t0" not in learned


def test_a_forgotten_turn_is_not_learned():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    h.drop("t1")
    clock.now += PAIR_WINDOW_S
    h.due()
    assert learned == [] and h.waiting == 0


def test_delete_all_learns_nothing_held():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    h.settle("v9", False)
    h.clear()
    clock.now += PAIR_WINDOW_S
    h.due()
    assert learned == [] and h.next_due() is None


def test_a_graceful_shutdown_learns_held_turns_that_settled_clear_and_nothing_else():
    h, clock, learned = hold()
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)  # clear, waiting for the next turn
    h.keep("v2", turn("t2"), True)  # no verdict yet
    h.keep("v3", turn("t3"), True)
    h.settle("v3", True)  # flagged: pairs out t2 too
    h.keep("v4", turn("t4"), True)
    h.settle("v4", False)
    assert learned == []
    assert h.close() == 2 and learned == ["t1", "t4"] and h.waiting == 0


def test_a_failing_learn_never_raises():
    clock = Clock()

    def boom(_turn):
        raise OSError("disk full")

    h = LearnHold(boom, clock)
    h.keep("v1", turn("t1"), True)
    h.settle("v1", False)
    clock.now += PAIR_WINDOW_S + 1
    h.due()
    assert h.waiting == 0


def test_the_module_keeps_no_text_in_its_counts():
    h, clock, learned = hold()
    h.keep("v1", SimpleNamespace(turn_id="t1", text="My name is Theo."), True)
    assert all(isinstance(v, int) for v in h.summary().values())
    assert learn_hold.HELD_MAX == 64


def test_the_swift_parity_fixture_is_what_the_mac_brain_gives_now():
    """H7's fixture (AmikaCore LearnHoldParityTests reads it): regenerated here from the Mac brain, unchanged."""
    import importlib.util
    import pathlib

    path = pathlib.Path(__file__).resolve().parents[1] / "tools" / "learn_hold_parity.py"
    spec = importlib.util.spec_from_file_location("learn_hold_parity", path)
    tool = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tool)
    assert tool.main(["--check"]) == 0
