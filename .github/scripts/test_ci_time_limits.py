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


def test_the_iphone_suite_runs_in_two_shards_that_cover_every_class_once():
    """Run 47474147288: the whole iPhone suite ran past its 115-minute step. The "dynamic" shard runs only the SLOW
    classes and "rest" skips exactly those, so each class runs in one shard; a stopped shard still shows its lines."""
    job = macos_jobs()["apple"]
    assert job["strategy"]["fail-fast"] is False
    assert job["strategy"]["matrix"]["shard"] == ["dynamic", "rest"]
    slow = job["env"]["SLOW"].split()
    assert slow and len(set(slow)) == len(slow)
    ui = Path(__file__).resolve().parents[2] / "AmikaPhoneUITests"
    for name in slow:
        assert any(f"class {name}" in f.read_text(encoding="utf-8") for f in ui.glob("*.swift")), name
    run = next(s["run"] for s in job["steps"] if "-scheme AmikaPhone" in (s.get("run") or ""))
    assert "-only-testing:AmikaPhoneUITests/$c" in run and "-skip-testing:AmikaPhoneUITests/$c" in run
    assert "grep --line-buffered" in run and "fflush()" in run
    upload = next(s for s in job["steps"] if s.get("name") == "Upload results")
    assert "${{ matrix.shard }}" in upload["with"]["name"]


def test_her_phone_memory_is_held_to_python_in_a_release_build_on_linux():
    """phone-memory (D-306): MemoryStore's parity with memory.py and its 20 ms speed bar, asserted under -c release
    only, run on Linux beside the macOS shards. The tee must not hide a failing test (pipefail through shell: bash)."""
    job = yaml.safe_load(CI.read_text(encoding="utf-8"))["jobs"]["phone-memory"]
    assert job["runs-on"].startswith("ubuntu") and job["needs"] == "changes"
    step = next(s for s in job["steps"] if "swift test" in (s.get("run") or ""))
    assert '-c release --filter "MemoryStoreTests|MemoryParity"' in step["run"]
    assert step.get("shell") == "bash" and step["timeout-minutes"] < job["timeout-minutes"]
    assert any("libsqlite3-dev" in (s.get("run") or "") for s in job["steps"])
