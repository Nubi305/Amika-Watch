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
