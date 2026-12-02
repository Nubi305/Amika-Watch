"""Amika Studio's shared parts: preflight (GPU, VRAM, disk), resume state, pinned downloads, estimates, the CLI's
guards. Everything external is faked: no nvidia-smi, no network."""
from __future__ import annotations

import hashlib
import io
import json
import urllib.error
from pathlib import Path

import pytest

from studio import cli, preflight
from studio.common import Out, StudioError, atomic_write_json
from studio.download import PinnedFile, PinnedRepo, fetch, missing_bytes, verify
from studio.estimate import Estimator, fmt_duration
from studio.pins import GENIE_DATA, HER_VOICE_FILES, WAN22_TI2V_5B
from studio.state import JobState

GIB = 1024 ** 3
SMI = "NVIDIA GeForce RTX 4090, 24564, 23000, 560.94\n"


def out() -> tuple[Out, io.StringIO]:
    s = io.StringIO()
    return Out(s), s


# ------------------------------------------------------------------------------------------------ preflight
def test_gpu_query_parses_nvidia_smi_and_survives_its_absence():
    gpus = preflight.query_gpus(lambda argv: SMI + "garbage line\n")
    assert len(gpus) == 1 and gpus[0].name == "NVIDIA GeForce RTX 4090" and gpus[0].free_mib == 23000

    def missing(argv):
        raise FileNotFoundError("nvidia-smi")

    assert preflight.query_gpus(missing) == []


def test_preflight_passes_with_enough_vram_and_disk(tmp_path):
    rep = preflight.check(preflight.Needs("motion", 22, {tmp_path: 10 * GIB}), run=lambda a: SMI,
                          free_of=lambda p: 100 * GIB)
    assert not rep.problems and any("RTX 4090" in line for line in rep.lines())


def test_preflight_lists_every_problem_at_once(tmp_path):
    with pytest.raises(StudioError) as e:
        preflight.check(preflight.Needs("motion", 22, {tmp_path: 50 * GIB}),
                        run=lambda a: "RTX 3060, 12288, 9000, 551\n", free_of=lambda p: 10 * GIB)
    msg = str(e.value)
    assert "22 GiB of free VRAM" in msg and "Close OpenAmika" in msg and "50.0 GiB free" in msg


def test_no_gpu_is_a_problem_unless_dry_run(tmp_path):
    def none(argv):
        raise FileNotFoundError

    with pytest.raises(StudioError, match="nvidia-smi found none"):
        preflight.check(preflight.Needs("motion", 22), run=none, free_of=lambda p: GIB)
    rep = preflight.check(preflight.Needs("motion", 22), run=none, free_of=lambda p: GIB, dry_run=True)
    assert rep.notes and rep.notes[0].startswith("dry run:")


def test_force_vram_turns_low_vram_into_a_note():
    rep = preflight.check(preflight.Needs("motion", 22), run=lambda a: "RTX 3060, 12288, 9000, 551\n",
                          free_of=lambda p: GIB, force_vram=True)
    assert rep.notes[0].startswith("--force-vram:")


def test_folders_on_one_disk_add_up(tmp_path):
    a, b = tmp_path / "a", tmp_path / "b"
    with pytest.raises(StudioError):  # 6 + 6 > 10 on the same disk
        preflight.check(preflight.Needs("x", 0, {a: 6 * GIB, b: 6 * GIB}), run=lambda x: "", free_of=lambda p: 10 * GIB)


def test_disk_free_of_a_folder_not_made_yet(tmp_path):
    assert preflight.disk_free(tmp_path / "not" / "yet") > 0


# ------------------------------------------------------------------------------------------------ resume
def test_a_step_counts_as_done_only_with_its_files_intact(tmp_path):
    st = JobState(tmp_path, "motion")
    f = tmp_path / "a.bin"
    f.write_bytes(b"one")
    st.finish("gen", [f], key={"seed": 1})
    again = JobState(tmp_path, "motion")
    assert again.done("gen", {"seed": 1})
    assert again.done("gen", {"seed": 2}) is None  # other settings: redo
    f.write_bytes(b"two")
    assert again.done("gen", {"seed": 1}) is None  # changed file: redo
    f.unlink()
    assert again.done("gen", {"seed": 1}) is None
    assert JobState(tmp_path, "voice").done("gen", {"seed": 1}) is None  # another job's state is not this one's


def test_damaged_state_starts_over(tmp_path):
    (tmp_path / "state.json").write_text("{half")
    assert JobState(tmp_path, "motion").steps == {}


# ------------------------------------------------------------------------------------------------ downloads
class FakeResp(io.BytesIO):
    def __init__(self, data: bytes, status: int = 200):
        super().__init__(data)
        self.status = status


def pin_for(data: bytes) -> PinnedRepo:
    return PinnedRepo("org/model", "a" * 40, "MIT", (PinnedFile("sub/w.bin", len(data), hashlib.sha256(data).hexdigest()),))


def test_fetch_resumes_a_partial_file_with_a_range_request(tmp_path):
    data = bytes(range(256)) * 40
    pin = pin_for(data)
    part = tmp_path / "sub" / "w.bin.part"
    part.parent.mkdir(parents=True)
    part.write_bytes(data[:1000])
    seen = []

    def opener(req):
        seen.append((req.full_url, req.headers.get("Range")))
        return FakeResp(data[1000:], 206)

    o, _ = out()
    fetch(pin, tmp_path, o, opener=opener)
    assert (tmp_path / "sub" / "w.bin").read_bytes() == data and not part.exists()
    assert seen == [(f"https://huggingface.co/org/model/resolve/{'a' * 40}/sub/w.bin", "bytes=1000-")]
    assert verify(pin, tmp_path) is None and missing_bytes(pin, tmp_path) == 0
    fetch(pin, tmp_path, o, opener=lambda r: pytest.fail("a verified file is not downloaded again"))


def test_fetch_deletes_a_file_that_does_not_match_its_pin(tmp_path):
    pin = pin_for(b"the real weights")
    o, _ = out()
    with pytest.raises(StudioError, match="does not match its pinned SHA-256"):
        fetch(pin, tmp_path, o, opener=lambda r: FakeResp(b"tampered weights"))
    assert not list(tmp_path.rglob("w.bin*"))


def test_fetch_retries_then_gives_up(tmp_path):
    pin = pin_for(b"x")
    calls = []

    def flaky(req):
        calls.append(1)
        raise urllib.error.URLError("reset")

    o, s = out()
    with pytest.raises(StudioError, match="Could not download"):
        fetch(pin, tmp_path, o, opener=flaky, retries=2, sleep=lambda s: None)
    assert len(calls) == 3 and "retry 2 of 2" in s.getvalue()


def test_pins_are_revisions_and_hashes_not_branches():
    for pin in (WAN22_TI2V_5B, GENIE_DATA):
        assert len(pin.revision) == 40 and all(len(f.sha256) == 64 for f in pin.files) and pin.files
        assert pin.license
    assert WAN22_TI2V_5B.license == "Apache-2.0" and abs(WAN22_TI2V_5B.total_bytes / 1e9 - 34.2) < 0.1
    assert {"MekaHime_Amika.ckpt", "MekaHime_Amika.pth"} <= set(HER_VOICE_FILES)


# ------------------------------------------------------------------------------------------------ estimates
def test_estimate_says_not_measured_until_a_step_is_measured():
    est = Estimator(10, reference="Wan's table: 525 s")
    assert "not measured yet" in est.line() and "Reference only (not measured here): Wan's table" in est.line()
    est.skip()  # resumed steps say nothing about speed
    assert "not measured yet" in est.line()
    est.record(100)
    assert est.line() == "8 steps left, about 13 min 20 s (measured: 1 min 40 s per step over 1 step on this computer)."
    assert fmt_duration(3725) == "1 h 02 min"


# ------------------------------------------------------------------------------------------------ the CLI
def test_out_inside_the_repository_is_refused():
    o, s = out()
    repo = Path(cli.__file__).resolve().parents[2]
    assert cli.main(["--out", str(repo / "private"), "--dry-run", "lipsync"], out=o) == 2
    assert "inside the repository" in s.getvalue()


def test_bad_face_box_is_a_clear_error(tmp_path):
    o, s = out()
    assert cli.main(["--out", str(tmp_path), "motion", "--look", str(tmp_path / "x.png"), "--face-box", "1,2"],
                    out=o, run_cmd=lambda a: SMI, free_of=lambda p: 100 * GIB) == 2
    assert "--face-box" in s.getvalue()


def test_motion_list_prints_the_clip_catalog(tmp_path):
    o, s = out()
    assert cli.main(["--out", str(tmp_path), "motion", "--list"], out=o) == 0
    for clip in ("idle_breath", "greet_wave", "laugh", "thinking", "nod_yes", "shake_no", "shy_look_away",
                 "excited_bounce", "sleepy", "listening_lean"):
        assert clip in s.getvalue()


def test_real_motion_run_stops_before_downloading_when_the_gpu_is_too_small(tmp_path):
    o, s = out()
    rc = cli.main(["--out", str(tmp_path), "motion", "--look", str(tmp_path / "x.png")], out=o,
                  run_cmd=lambda a: "RTX 3060, 12288, 9000, 551\n", free_of=lambda p: 100 * GIB)
    assert rc == 2 and "free VRAM" in s.getvalue() and not (tmp_path / "models").exists()


def test_atomic_json_never_leaves_a_part_file(tmp_path):
    atomic_write_json(tmp_path / "a.json", {"x": 1})
    assert json.loads((tmp_path / "a.json").read_text()) == {"x": 1} and not list(tmp_path.glob("*.part"))
