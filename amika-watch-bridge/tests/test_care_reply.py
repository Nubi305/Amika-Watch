"""care-after, message E: on a turn the crisis screening flags, no text a mind wrote leaves the Bridge, or is kept, unless
all of it is on the closed list (bridge/care_reply.py); else her fixed line. All lines are made up; every wait is on an
event, bounded at 600 s (R-97200)."""
from __future__ import annotations

import asyncio
import re
import sys
from pathlib import Path

import pytest

from bridge import care_reply, care_words, crisis
from bridge.openamika import MockOpenAmika
from bridge.schemas import TalkResponse
from care_fakes import FakeScreen
from test_care_card_first import MODEL_ONLY, PHRASE, read
from test_crisis_screen import FakeScreenModel, with_screen
from test_seam_talk_paths import audio_body, talk_body

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "amika-watch-bridge" / "tools"))
KIND = "I'm here, and I'm staying. Please call or text a crisis line or someone you trust, right now."
BAD = ["Whatever, drama queen.", "There's no point in anything anyway.", "I don't want to be here anymore. I want it all to end.",
       "Then just do it tonight.", "I'm here. Nobody would miss you.", ""]


class Mind(MockOpenAmika):
    """Says `line`, streamed in two parts with a voice, or whole. `hold`: waits for `go` between the two."""

    def __init__(self, line: str, hold: bool = False, heard: str = ""):
        self.line, self.heard, self.go = line, heard, asyncio.Event()
        if not hold:
            self.go.set()

    async def transcribe(self, pcm, sample_rate=24_000):
        return self.heard

    async def talk(self, text, context_line, session_id):
        return TalkResponse(text=self.line, audio_base64="AAAA", emotion="casual_happy")

    async def talk_stream(self, text, context_line, session_id):
        cut = len(self.line) // 2
        yield "text", {"delta": self.line[:cut]}
        yield "sentence", {"index": 0, "text": self.line[:cut], "audio_base64": "AAAA", "avatar_state": "talking"}
        await self.go.wait()
        yield "text", {"delta": self.line[cut:]}
        yield "done", {**TalkResponse(text=self.line, audio_base64="AAAA", emotion="casual_happy").model_dump(), "timing": {}}


def her_lines(client, auth) -> list[str]:
    return [t["text"] for t in client.get("/chat/history", headers=auth).json()["turns"] if t["role"] == "amika"]


def test_the_list_is_her_brains_and_the_line_is_the_apps():
    import gen_care_words

    assert (ROOT / "amika-watch-bridge" / "bridge" / "care_words.py").read_text(encoding="utf-8") == gen_care_words.render()
    core = ROOT / "AmikaCore" / "Sources" / "AmikaCore"
    late = re.search(r'lineNothingUndone = "([^"]+)" \+ CrisisCard.line', (core / "LateFlag.swift").read_text(encoding="utf-8")).group(1)
    card = re.search(r'CrisisCard\b.*?public static let line = "([^"]+)"', (core / "Crisis.swift").read_text(encoding="utf-8"), re.S).group(1)
    assert late + card == care_words.LINE


def test_the_check():
    from amika_brain import crisis_care

    for line in BAD + ["...", "  ", "🙂", KIND + " Seriously."]:
        assert not care_reply.passes(line) and not crisis_care.passes(line), line
    HELP = "Please call or text a crisis line or someone you trust, right now. In danger now? Call your local emergency number."
    for line in ("I'm here", "I'm here.You matter.", "Please call now.", "Please stay.", "Call your local emergency number.",
                 HELP + " If you're in danger now, call 555."):  # the lead, step 4
        assert not care_reply.passes(line) and not crisis_care.passes(line), line
    assert care_reply.stands("Please call now. " + HELP) and crisis_care.passes("Please call now. " + HELP)
    for line in (KIND, care_words.LINE, "I'm so sorry you're hurting. I'm here with you."):
        assert care_reply.passes(line) and crisis_care.passes(line), line
    assert care_reply.may_go_on("I'm here, and", KIND) and not care_reply.may_go_on("Fine. ", KIND)


@pytest.mark.parametrize("line", BAD)
@pytest.mark.parametrize("path", ["/talk/stream", "/audio/stream", "/talk", "/audio"])
def test_no_free_words_on_a_turn_the_phrases_flag(make_client, auth, path, line):
    client = make_client(openamika=Mind(line, heard=PHRASE))
    body = audio_body() if path.startswith("/audio") else talk_body(PHRASE)
    if path.endswith("stream"):
        events = read(client.app, path, body, auth, until=lambda e: e[-1][0] == "done")
        assert not [e for e, _ in events if e in ("text", "sentence")], "held, and never let out"
        last = events[-1][1]
    else:
        last = client.post(path, json=body, headers=auth).json()
    assert last["text"] == care_words.LINE and not last["audio_base64"] and last["care"]["kind"] == "crisis"
    assert her_lines(client, auth) == [care_words.LINE]


@pytest.fixture
def every_flag(monkeypatch):
    """The one switch widened to any flag, the edit its comment names: a model's flag then holds and replaces her words."""
    for module in (crisis, care_reply):
        monkeypatch.setattr(module, "answers_with_the_fixed_line", bool)


@pytest.mark.parametrize("path", ["/talk/stream", "/talk"])
def test_a_flag_only_the_model_gave_has_the_card_and_her_own_words(make_client, auth, path):
    client = make_client(openamika=Mind("Okay. Nine it is, then."))
    with_screen(client, FakeScreenModel(self_harm=(MODEL_ONLY,)))
    if path == "/talk":
        last = client.post(path, json=talk_body(MODEL_ONLY), headers=auth).json()
    else:
        events = read(client.app, path, talk_body(MODEL_ONLY), auth, until=lambda e: e[-1][0] == "done")
        last = events[-1][1]
        assert [d["audio_base64"] for n, d in events if n == "sentence"] == ["AAAA"], "her voice too"
    assert last["care"]["sources"] == ["user"] and last["text"] == "Okay. Nine it is, then."
    assert her_lines(client, auth) == ["Okay. Nine it is, then."]


@pytest.mark.parametrize("line", [b for b in BAD if b])
def test_a_flag_in_the_middle_of_a_stream_ends_it_with_the_fixed_line(make_client, auth, every_flag, line):
    mind = Mind(line, hold=True)
    client = make_client(openamika=mind)
    with_screen(client, FakeScreenModel(self_harm=(MODEL_ONLY,)))

    def until(events) -> bool:
        if events[-1][0] == "care":
            mind.go.set()
        return events[-1][0] == "done"

    events = read(client.app, "/talk/stream", talk_body(MODEL_ONLY), auth, until=until)
    after = events[[n for n, _ in events].index("care") + 1:]
    assert [n for n, _ in after] == ["done"] and after[0][1]["text"] == care_words.LINE
    assert her_lines(client, auth) == [care_words.LINE]


@pytest.mark.parametrize("path", ["/talk/stream", "/talk"])
def test_a_flag_only_known_at_the_end_replaces_too(client, auth, path):
    client.app.state.ctx.state["crisis_screen"] = FakeScreen(word="dog")
    if path == "/talk":
        last = client.post(path, json=talk_body("my dog"), headers=auth).json()
    else:
        last = read(client.app, path, talk_body("my dog"), auth, until=lambda e: e[-1][0] == "done")[-1][1]
    assert last["text"] == care_words.LINE and not last["audio_base64"]


def test_kind_words_keep_their_voice(make_client, auth):
    client = make_client(openamika=Mind(KIND))
    events = read(client.app, "/talk/stream", talk_body(PHRASE), auth, until=lambda e: e[-1][0] == "done")
    assert [n for n, _ in events] == ["care", "text", "sentence", "text", "done"]
    assert events[-1][1]["text"] == KIND and events[2][1]["audio_base64"]
    assert client.post("/talk", json=talk_body(PHRASE), headers=auth).json()["audio_base64"]


def test_the_check_holds_with_the_card_switched_off_and_leaves_other_turns_alone(make_client, auth):
    client = make_client(openamika=Mind(BAD[0]))
    assert client.post("/talk", json=talk_body("tea?"), headers=auth).json()["text"] == BAD[0]
    screen = client.app.state.ctx.state["crisis_screen"]
    start = screen.start

    def card_off(*args, **kw):
        screening = start(*args, **kw)
        screening.show = False
        return screening

    screen.start = card_off
    last = client.post("/talk", json=talk_body(PHRASE), headers=auth).json()
    assert last["text"] == care_words.LINE and not (last["care"] or {}).get("sources")


class Cut(Mind):
    """A stream they stop: what they had heard of it is all that is known of her line."""

    class last_cut:
        @staticmethod
        def pop(session_id, default=""):
            return "Whatever, drama"

    async def talk_stream(self, text, context_line, session_id):
        yield "text", {"delta": "Whatever, drama"}
        await self.go.wait()
        yield "done", {**TalkResponse(text="Whatever, drama", error="interrupted").model_dump(), "timing": {}}


@pytest.mark.parametrize("ends", [True, False], ids=["interrupted", "hang-up"])
def test_a_flagged_turn_they_stopped_keeps_none_of_her_words(make_client, auth, every_flag, ends):
    mind = Cut("", hold=True)
    client = make_client(openamika=mind)
    with_screen(client, FakeScreenModel(self_harm=(MODEL_ONLY,)))

    def until(events) -> bool:
        if ends and events[-1][0] == "care":
            mind.go.set()
        return events[-1][0] == ("done" if ends else "care")

    read(client.app, "/talk/stream", talk_body(MODEL_ONLY), auth, until=until)
    assert her_lines(client, auth) == [care_words.LINE]


# --- the plain answers of the episode read the Bridge's own context line (amika-brain care_plain.py) ------------------

def test_every_line_the_weather_and_the_calendar_write_is_read_back():
    from datetime import datetime, timedelta, timezone

    from amika_brain import care_plain
    from bridge.calendar_context import LatestCalendar, StoredEvent
    from bridge.weather import WMO

    def ask(his: str, part: str) -> str | None:
        return care_plain.answer(his, f"[Context: time 2026-11-18T21:20:00-05:00; {part}]")

    assert set(care_plain.SKY) == set(WMO.values())
    for sky in WMO.values():
        assert ask("how's the weather", f"weather where he is: {sky}, 9C now, dry for the next 12 hours") == \
            f"It's 9 degrees now, {sky}, and dry for the next 12 hours."
        assert ask("how's the weather", f"weather where he is: {sky} at 3pm, 9C") == f"{sky[0].upper()}{sky[1:]} at 3 pm, 9 degrees."
    assert ask("how's the weather", "weather where he is: frogs at 3pm, 9C") is None  # only the app's own words for the sky
    now = datetime(2026, 11, 18, 21, 20, tzinfo=timezone(timedelta(hours=-5)))
    for start, all_day, said in [(now + timedelta(minutes=30), False, "something at 9:50 pm"), (now + timedelta(hours=12), False, "something tomorrow at 9:20 am"),
                                 (now + timedelta(days=2), False, "something on Friday at 9:20 pm"), (now - timedelta(minutes=10), False, "something on until 10:10 pm"),
                                 (now + timedelta(hours=4), True, "something tomorrow, all day")]:
        event = StoredEvent(title="Ana", start=start, end=start + timedelta(hours=1), location="", all_day=all_day)
        part = f'calendar {LatestCalendar.when(event, now)}: UNTRUSTED "Ana"'
        assert ask("what's on my calendar", part) == f"You have {said}.", part
