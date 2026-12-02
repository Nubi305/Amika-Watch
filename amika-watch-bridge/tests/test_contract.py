"""Contract fixtures shared with the Swift side (AmikaCore/Tests/AmikaCoreTests/Fixtures/bridge).

The Bridge's real responses are kept as golden JSON files; the Swift tests decode the same files. A field renamed on
either side fails one of the two suites. Regenerate after an intended change:  UPDATE_FIXTURES=1 pytest tests/test_contract.py
"""
from __future__ import annotations

import base64
import json
import os
from pathlib import Path

import pytest

from bridge.openamika import OpenAmikaDown
from bridge.schemas import AudioRequest, LookRequest, ReplyRequest, TalkRequest

FIXTURES = Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "bridge"
UPDATE = os.environ.get("UPDATE_FIXTURES") == "1"


def _tiny_jpeg() -> str:
    import io

    from PIL import Image

    out = io.BytesIO()
    Image.new("RGB", (8, 8), (200, 180, 160)).save(out, format="JPEG", quality=90)
    return base64.b64encode(out.getvalue()).decode()


JPEG_B64 = _tiny_jpeg()

REQUESTS = {
    "talk_request.json": (TalkRequest, {
        "user_id": "main", "session_id": "6F1C2D3E-0000-4000-8000-000000000001", "text": "Hi Amika",
        "context": {"time": "2026-12-01T15:00:00-05:00", "timezone": "America/New_York", "device": "watch",
                    "heart_rate": 92, "workout_active": True, "workout_type": "Running", "steps_today": 6500,
                    "location_city": "Miami", "last_look_description": "Kitchen, coffee mug",
                    "digest_summary": "2 need you", "quiet_hours": False}}),
    "audio_request.json": (AudioRequest, {
        "session_id": "6F1C2D3E-0000-4000-8000-000000000001", "audio_format": "pcm16_24k_mono",
        "audio_base64": base64.b64encode(b"\x01\x00" * 24_000).decode(),
        "context": {"time": "2026-12-01T15:00:00-05:00", "timezone": "America/New_York", "device": "watch",
                    "heart_rate": None, "workout_active": False, "workout_type": None, "steps_today": None,
                    "location_city": None, "last_look_description": None, "digest_summary": None, "quiet_hours": False}}),
    "reply_request.json": (ReplyRequest, {"thread_id": "mock-g-1", "source": "gmail", "text": "Yes, 7 works.", "confirmed": True}),
    "look_request.json": (LookRequest, {"user_id": "main", "photo_base64": JPEG_B64, "source": "watch_button"}),
}


def normalize(name: str, body: dict) -> dict:
    if body.get("audio_base64"):
        body = {**body, "audio_base64": body["audio_base64"][:64]}  # keep the fixture small; still valid base64
    return body


def check(name: str, body: dict) -> None:
    path = FIXTURES / name
    text = json.dumps(body, indent=2, sort_keys=True) + "\n"
    if UPDATE or not path.exists():
        FIXTURES.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        if not UPDATE:
            pytest.fail(f"{name} did not exist; written. Run again.")
        return
    assert path.read_text(encoding="utf-8") == text, f"{name} differs from the Bridge's output; if intended, UPDATE_FIXTURES=1"


class DownBrain:
    mode = "live"

    async def health(self):
        raise OpenAmikaDown("down")

    async def talk(self, *args):
        raise OpenAmikaDown("down")


def test_response_fixtures_match_the_bridge(client, auth, make_client):
    check("health.json", client.get("/health").json())
    check("talk_response.json", normalize("talk", client.post("/talk", json=REQUESTS["talk_request.json"][1], headers=auth).json()))
    down = make_client(openamika=DownBrain()).post("/talk", json=REQUESTS["talk_request.json"][1], headers=auth)
    assert down.status_code == 503
    check("talk_response_fallback.json", down.json())
    check("digest_watch.json", client.get("/hourly-digest?device=watch", headers=auth).json())
    check("look_response.json", client.post("/look", json={"photo_base64": JPEG_B64}, headers=auth).json())
    check("reply_response.json", client.post("/reply", json=REQUESTS["reply_request.json"][1], headers=auth).json())
    check("error_unauthorized.json", client.get("/hourly-digest").json())
    check("audio_response.json", normalize("audio", client.post("/audio", json=REQUESTS["audio_request.json"][1], headers=auth).json()))


@pytest.mark.parametrize("name", sorted(REQUESTS))
def test_request_fixtures_are_what_the_bridge_accepts(name):
    model, example = REQUESTS[name]
    assert model.model_validate(example).model_dump() == example
    check(name, example)


# --- v1.5 approvals and helper jobs (docs/V15_DESIGN.md sections 2, 3), from the mock brain ---

def test_approvals_and_jobs_fixtures_match_the_bridge(settings, log_dir, auth):
    from fastapi.testclient import TestClient

    from bridge.app import create_app
    from bridge.logging_setup import setup_logging
    from bridge.openamika_tools import MockBrainTools
    from bridge.schemas import ApprovalDecision, JobAnswer
    from bridge.storage import Storage
    from conftest import NOW

    app = create_app(settings, logger=setup_logging(log_dir, [settings.api_key], to_stdout=False), now=lambda: NOW,
                     storage=Storage(None))
    app.state.ctx.state["brain_tools"] = MockBrainTools(now=NOW.timestamp())
    client = TestClient(app)
    check("approvals_response.json", client.get("/approvals", headers=auth).json())
    check("jobs_response.json", client.get("/jobs", headers=auth).json())
    decision = {"decision": "approve", "text": None}
    assert ApprovalDecision.model_validate(decision).model_dump() == decision
    check("approval_decision_request.json", decision)
    check("job_answer_request.json", JobAnswer(text="Rome").model_dump())
    check("action_result.json", client.post("/approvals/oc-mock01", json={"decision": "approve"}, headers=auth).json())
    check("action_result_unknown.json", client.post("/approvals/oc-mock01", json={"decision": "approve"}, headers=auth).json())
