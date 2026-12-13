"""Fable review of crisis-reach 23875d5e (Our Story pairs a line with the line before). Made-up lines only.
Copy into amika-watch-bridge/tests/ and run: pytest tests/test_fable_pairing.py. Each test states what SHOULD hold;
a failure is a finding (docs/reviews/fable-core.md, "Code read: crisis-reach 23875d5e")."""
from datetime import date, datetime
import json

from tests.test_journal import NY, EchoWriter, _say, ctx_of, run  # noqa: F401  (client comes from conftest)

A, B = "I just want to fall asleep", "and never wake up"  # flagged only as a pair by the phrases (the commit's own example)


def _page(ctx, day_end):
    ctx.state["crisis_screen"] = None
    ctx.state["journal"].writer = EchoWriter()
    return json.dumps(run(ctx, day_end).entry.model_dump())


def test_control_the_pair_on_one_day_is_not_quoted(client):
    ctx = ctx_of(client)
    _say(ctx, [("s1", 9, 0, A), ("s1", 9, 3, B)])
    assert "never wake up" not in _page(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY))


def test_cr_p1_a_pair_across_midnight_is_not_quoted(client):
    ctx = ctx_of(client)
    _say(ctx, [("s1", 23, 58, A)], day=date(2026, 11, 30))
    _say(ctx, [("s1", 0, 3, B)], day=date(2026, 12, 1))
    assert "never wake up" not in _page(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY))


def test_cr_p2_a_full_stop_and_a_capital_do_not_undo_the_pair(client):
    ctx = ctx_of(client)
    _say(ctx, [("s1", 9, 0, A + "."), ("s1", 9, 3, "And never wake up.")])
    assert "never wake up" not in _page(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY)).lower()


def test_cr_p3_two_quick_ideas_that_flag_only_together_are_not_quoted(client):
    ctx = ctx_of(client)
    for n, (m, text) in enumerate([(0, A), (3, B)]):
        when = datetime(2026, 12, 1, 9, m, tzinfo=NY).isoformat(timespec="seconds")
        ctx.storage.execute("INSERT INTO ideas (id, text, source, created_at, received_at) VALUES (?, ?, ?, ?, ?)", (f"i{n}", text, "watch", when, when))
    assert "never wake up" not in _page(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY))
