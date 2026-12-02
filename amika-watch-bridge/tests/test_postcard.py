"""Our Story postcards with a fake ComfyUI (bridge/postcard.py). No network, no image of a person anywhere."""
from __future__ import annotations

import asyncio
import json
import struct
import zlib
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

import httpx
import pytest

from bridge import postcard as pc
from bridge.journal import run_nightly
from conftest import NOW, read_log_content
from test_journal import SECRET_IDEA, SECRET_TALK, EchoWriter, FakeFeed, seed_day

NY = ZoneInfo("America/New_York")


def chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


def tiny_png(text: bytes = b"prompt\x00{\"secret\": \"workflow\"}") -> bytes:
    """A 1x1 grey PNG with a tEXt chunk, like ComfyUI's SaveImage writes (it embeds the prompt and workflow)."""
    ihdr = struct.pack(">IIBBBBB", 1, 1, 8, 0, 0, 0, 0)
    return (pc.PNG_SIGNATURE + chunk(b"IHDR", ihdr) + chunk(b"tEXt", text)
            + chunk(b"IDAT", zlib.compress(b"\x00\x80")) + chunk(b"IEND", b""))


class FakeComfy:
    def __init__(self, png=None, done=True, queue_status=200):
        self.png = tiny_png() if png is None else png
        self.done, self.queue_status = done, queue_status
        self.prompts, self.paths = [], []

    def __call__(self, request: httpx.Request) -> httpx.Response:
        self.paths.append(request.url.path)
        if request.url.path == "/prompt":
            self.prompts.append(json.loads(request.content))
            return httpx.Response(self.queue_status, json={"prompt_id": "job-1", "number": 1})
        if request.url.path == "/history/job-1":
            if not self.done:
                return httpx.Response(200, json={})
            return httpx.Response(200, json={"job-1": {"outputs": {"9": {"images": [
                {"filename": "amika_postcard_00001_.png", "subfolder": "", "type": "output"}]}}}})
        if request.url.path == "/view":
            assert request.url.params["filename"] == "amika_postcard_00001_.png"
            return httpx.Response(200, content=self.png)
        return httpx.Response(404)


@pytest.fixture(autouse=True)
def no_comfyui_in_env(monkeypatch):
    """A developer's own .env or shell must not turn postcards on in tests."""
    for key in ("COMFYUI_URL", "COMFYUI_CHECKPOINT", "COMFYUI_OUTPUT_DIR"):
        monkeypatch.delenv(key, raising=False)


def install(client, fake, tmp_path, private=None, output_dir=None):
    ctx = client.app.state.amika_ctx
    path = tmp_path / "postcard_workflow.json"
    if private is not None:
        path.write_text(json.dumps(private))
    cards = pc.Postcards(ctx, "http://127.0.0.1:8188", transport=httpx.MockTransport(fake), private_workflow=path,
                         output_dir=output_dir, sync_transport=httpx.MockTransport(fake))
    cards.register_store()
    ctx.state["postcard"] = cards
    ctx.state["journal"].writer = EchoWriter()
    return ctx


def write_entry(ctx):
    return asyncio.run(run_nightly(ctx, datetime(2026, 12, 1, 21, tzinfo=NY))).entry


def test_off_without_url_and_refuses_a_cloud_url(client):
    ctx = client.app.state.amika_ctx
    assert "postcard" not in ctx.state  # COMFYUI_URL is unset in tests
    pc.register(client.app, ctx, env={"COMFYUI_URL": "https://comfy.example.com"})
    assert "postcard" not in ctx.state
    pc.register(client.app, ctx, env={"COMFYUI_URL": "ftp://127.0.0.1"})
    assert "postcard" not in ctx.state
    pc.register(client.app, ctx, env={"COMFYUI_URL": "http://192.168.1.20:8188", "COMFYUI_CHECKPOINT": "mine.safetensors"})
    assert ctx.state["postcard"].url == "http://192.168.1.20:8188" and ctx.state["postcard"].checkpoint == "mine.safetensors"


def test_queue_uses_the_committed_workflow_without_a_person_or_user_text(client, tmp_path, log_dir):
    fake = FakeComfy()
    ctx = install(client, fake, tmp_path)
    seed_day(ctx)
    entry = write_entry(ctx)
    assert entry.postcard == "queued"
    graph = fake.prompts[0]["prompt"]
    positive, negative = graph["6"]["inputs"]["text"], graph["7"]["inputs"]["text"]
    assert positive.startswith(pc.BASE_PROMPT)
    assert "two cups of tea" in positive and "notebook" in positive and "running shoes" in positive and "envelopes" in positive
    for word in ("person", "people", "face"):
        assert word in negative
    flat = json.dumps(fake.prompts)
    for private in (SECRET_TALK, SECRET_IDEA, "dentist", "{{"):
        assert private not in flat
    assert graph["3"]["inputs"]["seed"] == 20261201 and graph["4"]["inputs"]["ckpt_name"] == pc.DEFAULT_CHECKPOINT
    assert '"status": "queued"' in read_log_content(log_dir) and positive not in read_log_content(log_dir)


def test_private_workflow_is_preferred_when_present(client, tmp_path, log_dir):
    fake = FakeComfy()
    private = {"1": {"class_type": "MyIPAdapterThing", "inputs": {"text": "{{PROMPT}}", "seed": "{{SEED}}"}}}
    ctx = install(client, fake, tmp_path, private=private)
    write_entry(ctx)
    assert fake.prompts[0]["prompt"]["1"]["class_type"] == "MyIPAdapterThing"
    assert '"mode": "private"' in read_log_content(log_dir)


def test_private_workflow_path_is_git_ignored():
    """D-009: the user's own workflow (which may point at the private reference) lives in art/private/."""
    import subprocess

    repo = pc.PRIVATE_WORKFLOW.parents[2]
    result = subprocess.run(["git", "check-ignore", "-q", str(pc.PRIVATE_WORKFLOW)], cwd=repo)
    assert result.returncode == 0


def test_committed_workflow_has_every_placeholder_and_no_person():
    text = pc.COMMITTED_WORKFLOW.read_text()
    for marker in ("{{PROMPT}}", "{{NEGATIVE}}", "{{SEED}}", "{{CHECKPOINT}}"):
        assert marker in text
    assert "IPAdapter" not in text and "LoadImage" not in text  # no reference image in the committed graph


def test_fetch_stores_a_stripped_png_and_serves_it(client, auth, tmp_path):
    fake = FakeComfy(done=False)
    ctx = install(client, fake, tmp_path)
    write_entry(ctx)
    assert client.get("/journal/2026-12-01/postcard", headers=auth).status_code == 404  # still rendering
    assert client.get("/journal", headers=auth).json()["entries"][0]["postcard"] == "queued"
    fake.done = True
    assert client.get("/journal", headers=auth).json()["entries"][0]["postcard"] == "ready"
    r = client.get("/journal/2026-12-01/postcard", headers=auth)
    assert r.status_code == 200 and r.headers["content-type"] == "image/png"
    assert r.content.startswith(pc.PNG_SIGNATURE) and b"tEXt" not in r.content and b"workflow" not in r.content
    assert b"IDAT" in r.content and r.content.endswith(chunk(b"IEND", b""))
    assert "no-store" in r.headers["cache-control"]
    assert client.get("/journal/2026-12-01/postcard").status_code == 401


@pytest.mark.parametrize("png", [b"GIF89a not a png", tiny_png()[:-6], b"x" * 10])
def test_a_bad_image_marks_the_postcard_failed(client, auth, tmp_path, png):
    ctx = install(client, FakeComfy(png=png), tmp_path)
    write_entry(ctx)
    assert client.get("/journal/2026-12-01/postcard", headers=auth).status_code == 404
    assert client.get("/journal", headers=auth).json()["entries"][0]["postcard"] == "failed"


def test_comfyui_down_or_refusing_marks_failed_without_breaking_the_entry(client, tmp_path):
    def down(request):
        raise httpx.ConnectError("refused")

    ctx = install(client, down, tmp_path)
    entry = write_entry(ctx)
    assert entry.postcard == "failed"
    ctx2 = install(client, FakeComfy(queue_status=400), tmp_path)
    ctx2.storage.execute("DELETE FROM journal_entries")
    assert write_entry(ctx2).postcard == "failed"


def test_comfyui_away_while_rendering_keeps_it_queued(client, auth, tmp_path):
    fake = FakeComfy()
    ctx = install(client, fake, tmp_path)
    write_entry(ctx)

    def away(request):
        raise httpx.ConnectError("gone")

    ctx.state["postcard"].transport = httpx.MockTransport(away)
    assert asyncio.run(ctx.state["postcard"].refresh("2026-12-01")) == "queued"


def test_delete_all_removes_the_postcard(client, auth, tmp_path):
    ctx = install(client, FakeComfy(), tmp_path)
    ctx.state["digest_feed"] = FakeFeed([])
    write_entry(ctx)
    assert client.get("/journal/2026-12-01/postcard", headers=auth).status_code == 200
    client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert ctx.storage.query("SELECT COUNT(*) AS n FROM journal_entries")[0]["n"] == 0
    assert client.get("/journal/2026-12-01/postcard", headers=auth).status_code == 404


def test_strip_text_chunks():
    clean = pc.strip_text_chunks(tiny_png())
    assert clean is not None and b"tEXt" not in clean
    assert pc.strip_text_chunks(b"nope") is None
    assert pc.strip_text_chunks(pc.PNG_SIGNATURE + chunk(b"IHDR", b"x" * 13)) is None  # no IEND


def test_prompt_for_a_quiet_day():
    from bridge.journal import JournalCounts, JournalEntry

    entry = JournalEntry(date="2026-12-01", title="t", text="", sentences=[], facts=[], counts=JournalCounts(), written_by="plain",
                         covered_from="", covered_to="", created_at="")
    assert pc.postcard_prompt(entry).endswith("a quiet room with a lamp")


# ---- review N1: a postcard stuck in "queued" ----

def test_a_postcard_queued_for_six_hours_fails(client, auth, tmp_path):
    ctx = install(client, FakeComfy(done=False), tmp_path)
    write_entry(ctx)
    ctx.storage.execute("UPDATE journal_postcard_jobs SET queued_at = ?",
                        ((NOW - pc.QUEUED_FOR_AT_MOST - timedelta(minutes=1)).isoformat(),))
    assert client.get("/journal", headers=auth).json()["entries"][0]["postcard"] == "failed"


def test_listing_stops_at_the_first_network_failure(client, auth, tmp_path):
    fake = FakeComfy(done=False)
    ctx = install(client, fake, tmp_path)
    ctx.state["digest_feed"] = FakeFeed([])
    for d in (29, 30):
        asyncio.run(run_nightly(ctx, datetime(2026, 11, d, 21, tzinfo=NY)))
    write_entry(ctx)
    calls = []

    def away(request):
        calls.append(request.url.path)
        raise httpx.ConnectTimeout("asleep")

    ctx.state["postcard"].transport = httpx.MockTransport(away)
    entries = client.get("/journal", headers=auth).json()["entries"]
    assert len(entries) == 3 and all(e["postcard"] == "queued" for e in entries)
    assert len(calls) == 1  # one try, not one per queued postcard


def test_postcard_only_on_the_nightly_run(client, tmp_path):
    fake = FakeComfy()
    ctx = install(client, fake, tmp_path)
    ctx.state["digest_feed"] = FakeFeed([])
    assert asyncio.run(run_nightly(ctx, datetime(2026, 12, 1, 10, tzinfo=NY))).entry.postcard == "none"
    assert fake.prompts == []
    assert write_entry(ctx).postcard == "queued" and len(fake.prompts) == 1
    asyncio.run(run_nightly(ctx, datetime(2026, 12, 2, 1, tzinfo=NY)))  # extended after midnight: not painted twice
    assert len(fake.prompts) == 1


# ---- review B1 / N7: Delete All ----

def test_delete_all_during_the_queue_takes_the_job_back(client, tmp_path):
    fake = FakeComfy()
    ctx = install(client, fake, tmp_path)
    ctx.state["digest_feed"] = FakeFeed([])
    cards = ctx.state["postcard"]
    entry = write_entry(ctx).model_copy(update={"date": "2026-12-02"})
    asyncio.run(cards.queue(entry, still_current=lambda: False))
    assert "/queue" in fake.paths and "/history" in fake.paths
    assert ctx.storage.query("SELECT COUNT(*) AS n FROM journal_postcard_jobs WHERE day = '2026-12-02'")[0]["n"] == 0


def test_delete_all_clears_comfyui_history_and_output_files(client, auth, tmp_path, log_dir):
    out = tmp_path / "output"
    out.mkdir()
    for name in ("amika_postcard_00001_.png", "amika_postcard_00002_.png", "someone_else.png"):
        (out / name).write_bytes(b"x")
    fake = FakeComfy()
    ctx = install(client, fake, tmp_path, output_dir=out)
    write_entry(ctx)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200
    assert sorted(p.name for p in out.iterdir()) == ["someone_else.png"]
    assert fake.paths.count("/history") == 1


def test_delete_all_says_when_a_file_cannot_be_deleted(client, auth, tmp_path, monkeypatch):
    out = tmp_path / "output"
    out.mkdir()
    (out / "amika_postcard_00001_.png").write_bytes(b"x")
    ctx = install(client, FakeComfy(), tmp_path, output_dir=out)
    write_entry(ctx)

    def refuse(self, missing_ok=False):
        raise PermissionError("locked")

    monkeypatch.setattr(pc.Path, "unlink", refuse)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 500 and r.json()["error"] == "store_wipe_failed"


def test_delete_all_without_an_output_folder_logs_what_is_left(client, auth, tmp_path, log_dir):
    ctx = install(client, FakeComfy(), tmp_path)
    write_entry(ctx)
    assert client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).status_code == 200
    assert '"error_kind": "output_not_deleted"' in read_log_content(log_dir)


def test_register_reads_the_output_folder(client, tmp_path):
    ctx = client.app.state.amika_ctx
    pc.register(client.app, ctx, env={"COMFYUI_URL": "http://127.0.0.1:8188", "COMFYUI_OUTPUT_DIR": str(tmp_path)})
    assert ctx.state["postcard"].output_dir == tmp_path and "postcard" in ctx.storage.store_names
