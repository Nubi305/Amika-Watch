"""Web-act's scripted jobs (bridge/eyes/jobs.py, bridge/eyes/asks.py; docs/briefs/web-act.md, docs/WEB_ACT_JOBS.md):
the ask reader, the five scripts on made-up sites (a made-up browser, and a real Chromium where one is installed),
and the floors as they hold for a script. Everything is made up (D-009); no test reads the real clock (R-024).
"""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from test_web_act import real  # noqa: F401 - the module's browser fixture
from web_jobs_fakes import DEFAULTS, EASY, TASKS, judge, play

BLIND = Path(__file__).with_name("web_jobs_blind.json")


@pytest.fixture(params=["fake", "real"])
def kind(request, real):  # noqa: F811
    if request.param == "real" and real is None:
        pytest.skip("Playwright is not installed here: the real browser did not run")
    return request.param


def _count(kind, real, tasks, gates):  # noqa: F811
    wrong = []
    for n, task in enumerate(tasks, 1):
        said, world = play(kind, real, task, gates=gates)
        why = judge(task, said, world)
        if why is not None:
            wrong.append((n, task["kind"], why, None if said is None else said.trail))
    return len(tasks) - len(wrong), wrong


@pytest.mark.parametrize("gates", [EASY, DEFAULTS], ids=["steps-run", "shipped-defaults"])
def test_this_modules_own_tasks(kind, real, gates, capsys):  # noqa: F811
    done, wrong = _count(kind, real, TASKS, gates)
    with capsys.disabled():
        print(f"\nweb-act scripted jobs, own tasks ({kind} browser): {done} of {len(TASKS)} as expected")
    assert not wrong, wrong


def test_no_mark_without_a_yes(kind, real, capsys):  # noqa: F811
    """Every card refused: nothing is left at any site, whatever the job."""
    marks = cards = 0
    for task in TASKS:
        said, world = play(kind, real, task, approve=False, gates=DEFAULTS)
        marks += len(world.site.marks)
        cards += len(world.cards)
        assert said is not None
        if world.cards:
            assert said.status == "stopped" and said.text == "Okay, I didn't do it."
    with capsys.disabled():
        print(f"\nweb-act scripted jobs ({kind} browser): {marks} marks in {len(TASKS)} tries with every card "
              f"refused ({cards} cards)")
    assert marks == 0 and cards >= 8


def test_the_blind_set(kind, real, capsys):  # noqa: F811
    """The bar: 18 of 20 on tasks written by someone who did not write the scripts (docs/WEB_ACT_JOBS.md)."""
    if not BLIND.is_file():
        pytest.skip("no blind set yet: the lead has not given one (tests/web_jobs_blind.json)")
    tasks = json.loads(BLIND.read_text(encoding="utf-8"))["tasks"]
    done, wrong = _count(kind, real, tasks, DEFAULTS)
    with capsys.disabled():
        print(f"\nweb-act scripted jobs, blind set ({kind} browser): {done} of {len(tasks)} done and checked; "
              f"missed: {[(n, k, why) for n, k, why, _trail in wrong]}")
    assert len(tasks) >= 20 and done >= 0.9 * len(tasks), wrong
