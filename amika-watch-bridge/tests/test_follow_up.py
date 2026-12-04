"""The follow-up's scheduled note (bridge/scheduler.py `builtin-follow-up`, docs/FOLLOW_UP.md): the Bridge peeks at her
memory and gives her FOLLOW_UP_NOTE only when an open thread is due, outside quiet hours and Focus, within the 2-a-day
proactive cap. The thread itself (open, asked, settled; Delete All; "forget that"; crisis words) is amika-brain's
(amika-brain/tests/test_follow_up.py). All made up."""
from __future__ import annotations

import asyncio
from datetime import datetime
from zoneinfo import ZoneInfo

from bridge import moments
from bridge.scheduler import FOLLOW_UP_CRON, FOLLOW_UP_ID, FOLLOW_UP_MARK, FOLLOW_UP_NOTE, FOLLOW_UP_PEEK, RECALL_PATH
from test_alerts import AUTH, make, no_quiet_hours

NY = ZoneInfo("America/New_York")
DUE = "Something he told you that a friend would ask about now. On Mon 30 Nov he told you: \"My mum's been ill.\""


class Brain:
    """Her brain's recall route and inject, as the Bridge reaches them."""

    def __init__(self, block: str = DUE, status: int = 200, fail: bool = False):
        self.block, self.status, self.fail = block, status, fail
        self.peeks: list[dict] = []
        self.injected: list[tuple[str, str]] = []

    async def post(self, path: str, body: dict, timeout: float):
        if self.fail:
            raise OSError("brain away")
        self.peeks.append({"path": path, **body})
        return self.status, {"ok": True, "facts": [], "moments": [], "block": self.block}

    async def inject(self, note: str, context: str) -> str:
        self.injected.append((note, context))
        return "How's your mum doing now?"


def setup(tmp_path, brain: Brain, at: datetime = datetime(2026, 12, 1, 17, 40, tzinfo=NY)):
    client, ctx, clock, log_dir = make(tmp_path, at=at)
    ctx.state["phone_brain_poster"] = brain.post
    ctx.openamika.inject = brain.inject
    return client, ctx


def run(ctx, at: datetime):
    ctx.now.at = at
    return asyncio.run(ctx.state["scheduler"].run(FOLLOW_UP_ID, at))


def alerts(client) -> list[dict]:
    return client.get("/alerts", headers=AUTH).json()["alerts"]


def test_it_is_a_proactive_builtin_in_the_early_evening(tmp_path):
    client, _ctx = setup(tmp_path, Brain())
    task = {t["id"]: t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"]}[FOLLOW_UP_ID]
    assert task["proactive"] and task["enabled"] and task["cron"] == FOLLOW_UP_CRON and task["runs_on"] == "bridge"
    assert FOLLOW_UP_MARK in FOLLOW_UP_NOTE


def test_due_thread_peeked_then_asked_once_as_a_proactive_alert(tmp_path):
    brain = Brain()
    client, ctx = setup(tmp_path, brain)
    status, delivery = run(ctx, datetime(2026, 12, 1, 17, 40, tzinfo=NY))
    assert status == "sent" and delivery is not None and delivery.delivered
    assert brain.peeks == [{"path": RECALL_PATH, "message": FOLLOW_UP_PEEK}]
    assert [note for note, _ in brain.injected] == [FOLLOW_UP_NOTE]
    listed = alerts(client)
    assert len(listed) == 1 and listed[0]["body"] == "How's your mum doing now?"
    assert ctx.state["alerts"].proactive_today() == 1  # counted toward the cap


def test_none_due_sends_nothing_and_uses_no_slot(tmp_path):
    brain = Brain(block="")
    client, ctx = setup(tmp_path, brain)
    status, delivery = run(ctx, datetime(2026, 12, 1, 17, 40, tzinfo=NY))
    assert status == "nothing_to_send" and brain.injected == [] and alerts(client) == []
    assert ctx.state["alerts"].proactive_today() == 0


def test_quiet_hours_no_peek_no_inject(tmp_path):
    brain = Brain()
    client, ctx = setup(tmp_path, brain, at=datetime(2026, 12, 1, 23, 30, tzinfo=NY))
    status, _ = run(ctx, datetime(2026, 12, 1, 23, 30, tzinfo=NY))
    assert status == "nothing_to_send" and brain.peeks == [] and brain.injected == [] and alerts(client) == []


def test_focus_no_peek(tmp_path):
    brain = Brain()
    client, ctx = setup(tmp_path, brain)
    client.post("/alerts/focus", json={"focus": True}, headers=AUTH)
    status, _ = run(ctx, datetime(2026, 12, 1, 17, 40, tzinfo=NY))
    assert status == "nothing_to_send" and brain.peeks == [] and alerts(client) == []


def test_the_cap_spent_no_peek_and_her_thread_stays_open(tmp_path):
    brain = Brain()
    client, ctx = setup(tmp_path, brain)
    no_quiet_hours(ctx)
    hub = ctx.state["alerts"]
    assert hub.claim_proactive("moment") and hub.claim_proactive("moment")
    status, _ = run(ctx, datetime(2026, 12, 1, 17, 40, tzinfo=NY))
    assert status == "capped" and brain.peeks == [] and brain.injected == []


def test_brain_away_or_refusing_sends_nothing(tmp_path):
    for brain in (Brain(fail=True), Brain(status=404)):
        client, ctx = setup(tmp_path / str(id(brain)), brain)
        status, _ = run(ctx, datetime(2026, 12, 1, 17, 40, tzinfo=NY))
        assert status == "nothing_to_send" and brain.injected == [] and alerts(client) == []


def test_her_silence_is_not_sent_in_her_name(tmp_path):
    brain = Brain()

    async def down(note, context):
        raise TimeoutError

    client, ctx = setup(tmp_path, brain)
    ctx.openamika.inject = down
    status, _ = run(ctx, datetime(2026, 12, 1, 17, 40, tzinfo=NY))
    assert status == "nothing_to_send" and alerts(client) == []  # unlike a reminder: no "(Amika is offline)" question


def test_the_user_can_turn_it_off(tmp_path):
    brain = Brain()
    client, ctx = setup(tmp_path, brain)
    assert client.patch(f"/scheduled-tasks/{FOLLOW_UP_ID}", json={"enabled": False}, headers=AUTH).status_code == 200
    ctx.now.at = datetime(2026, 12, 1, 17, 40, tzinfo=NY)
    asyncio.run(ctx.state["scheduler"].tick(datetime(2026, 12, 1, 17, 40, tzinfo=NY)))
    assert brain.peeks == [] and alerts(client) == []


def test_the_morning_notes_ask_for_a_follow_up():
    for note in (moments.MORNING_NOTE, moments.BRIEF_NOTE, moments.AHEAD_NOTE):
        assert note.endswith(moments.FOLLOW_UP_ASK) and FOLLOW_UP_MARK in note
    assert "Say nothing about his life" in moments.FOLLOW_UP_ASK  # nothing made up (run 47281690520: "Lena")
    assert "Only when your memory gives you something" in moments.FOLLOW_UP_ASK
