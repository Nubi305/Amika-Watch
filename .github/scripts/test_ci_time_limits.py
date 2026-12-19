"""CI's macOS jobs: a job cut off by its own time limit keeps no log at all (run 46994252834, 2026-12-03: the iPhone
step ran 47 minutes, the 60-minute job was cut off mid-Watch, and GitHub returned "BlobNotFound" for its log). So
every step that runs xcodebuild or swift test has its own limit, below the job's, and the export step runs always."""
from pathlib import Path

import yaml

CI = Path(__file__).resolve().parents[2] / ".github" / "workflows" / "ci.yml"
LONG = ("xcodebuild test", "swift test")


def macos_jobs():
    jobs = yaml.safe_load(CI.read_text(encoding="utf-8"))["jobs"]
    return {name: job for name, job in jobs.items() if str(job.get("runs-on", "")).startswith("macos")}


def test_every_long_step_stops_before_its_job():
    problems = []
    for name, job in macos_jobs().items():
        job_limit = job.get("timeout-minutes")
        for step in job.get("steps", []):
            run = step.get("run") or ""
            if any(word in run for word in LONG):
                limit = step.get("timeout-minutes")
                if limit is None or job_limit is None or limit >= job_limit:
                    problems.append(f"{name}: {step.get('name')!r} limit {limit}, job {job_limit}")
    assert problems == []


def test_the_apps_are_built_in_two_jobs_that_keep_their_screens():
    jobs = macos_jobs()
    for name, scheme in (("apple", "AmikaPhone"), ("apple-watch", "AmikaWatch")):
        steps = jobs[name]["steps"]
        assert any(f"-scheme {scheme}" in (s.get("run") or "") for s in steps), name
        export = [s for s in steps if s.get("name") == "Export screenshots"]
        assert export and export[0].get("if") == "always()", name


def test_both_app_jobs_keep_the_lead_and_main_gate():
    for name in ("apple", "apple-watch"):
        gate = macos_jobs()[name]["if"]
        assert "refs/heads/claude/epic-brown-wgr4lg" in gate and "refs/heads/main" in gate and "github.event_name != 'push'" in gate


def test_the_iphone_suite_runs_in_three_shards_that_cover_every_class_once():
    """Run 47474147288: the whole iPhone suite ran past its 115-minute step. The "dynamic" shard runs only the SLOW
    classes; "rest" (A-L) and "late" (M-Z) split the others by name (ci-green: "rest" alone never finished from
    2026-12-05 to run 50387419750), so each class runs in one shard; a stopped shard still shows its lines."""
    import phone_shards

    job = macos_jobs()["apple"]
    assert job["strategy"]["fail-fast"] is False
    assert job["strategy"]["matrix"]["shard"] == list(phone_shards.SHARDS)
    slow = job["env"]["SLOW"].split()
    assert slow and len(set(slow)) == len(slow)
    every = phone_shards.classes()
    for name in slow:
        assert name in every, name
    run = next(s["run"] for s in job["steps"] if "-scheme AmikaPhone" in (s.get("run") or ""))
    assert 'phone_shards.py "${{ matrix.shard }}"' in run and "$PICK" in run
    assert "grep --line-buffered" in run and "fflush()" in run
    upload = next(s for s in job["steps"] if s.get("name") == "Upload results")
    assert "${{ matrix.shard }}" in upload["with"]["name"]
    # Each class in exactly one shard: what "dynamic" and "late" list, "rest" skips, and nothing else.
    only = {shard: [p.split("/", 1)[1] for p in phone_shards.picks(shard, slow, every)] for shard in phone_shards.SHARDS}
    assert all(p.startswith("-only-testing:") for p in phone_shards.picks("late", slow, every))
    assert all(p.startswith("-skip-testing:") for p in phone_shards.picks("rest", slow, every))
    assert sorted(only["rest"]) == sorted(only["dynamic"] + only["late"])
    assert not set(only["dynamic"]) & set(only["late"])
    rest = [c for c in every if c not in only["rest"]]
    assert rest and only["late"] and all(not phone_shards.is_late(c) for c in rest)
    assert sorted(rest + only["dynamic"] + only["late"]) == every


def test_a_new_ui_test_class_lands_in_one_shard(tmp_path):
    import phone_shards

    (tmp_path / "A.swift").write_text("final class ZebraUITests: XCTestCase {}\nclass AppleUITests : XCTestCase {}\n")
    (tmp_path / "B.swift").write_text("/// Like `class Helper: XCTestCase`, but not one.\nstruct Helper {}\n")
    every = phone_shards.classes(tmp_path)
    assert every == ["AppleUITests", "ZebraUITests"]
    assert phone_shards.picks("late", ["AppleUITests"], every) == ["-only-testing:AmikaPhoneUITests/ZebraUITests"]
    assert phone_shards.picks("rest", ["AppleUITests"], every) == [
        "-skip-testing:AmikaPhoneUITests/AppleUITests", "-skip-testing:AmikaPhoneUITests/ZebraUITests"]


def test_her_phone_memory_is_held_to_python_in_a_release_build_on_linux():
    """phone-memory (D-306): MemoryStore's parity with memory.py and its 20 ms speed bar, asserted under -c release
    only, run on Linux beside the macOS shards. The tee must not hide a failing test (pipefail through shell: bash)."""
    job = yaml.safe_load(CI.read_text(encoding="utf-8"))["jobs"]["phone-memory"]
    assert job["runs-on"].startswith("ubuntu") and job["needs"] == "changes"
    step = next(s for s in job["steps"] if "swift test" in (s.get("run") or ""))
    assert '-c release --filter "MemoryStoreTests|MemoryParity"' in step["run"]
    assert step.get("shell") == "bash" and step["timeout-minutes"] < job["timeout-minutes"]
    assert any("libsqlite3-dev" in (s.get("run") or "") for s in job["steps"])
