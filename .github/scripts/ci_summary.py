"""One CI run in a few lines: which jobs failed, which tests, every AUDIT line, compile errors, "not measured" notes.

Usage:
  python3 .github/scripts/ci_summary.py --branch claude/v15-alive      # newest run on that branch
  python3 .github/scripts/ci_summary.py --run 46839280876              # one run
  python3 .github/scripts/ci_summary.py --log saved_job.log            # a job log you already have
Needs `gh` (authenticated) for --branch/--run. Job logs are only downloadable once the job has finished.
"""
import argparse
import json
import re
import subprocess
import sys

REPO = "nubi305/amika-watch"
STAMP = re.compile(r"^\d{4}-\d\d-\d\dT[\d:.]+Z ")
KEEP = [
    ("failed test", re.compile(r"Test Case '-\[([^\]]+)\]' failed \(([\d.]+) seconds\)")),
    ("passed test", re.compile(r"Test Case '-\[([^\]]+)\]' passed")),
    ("xcodebuild", re.compile(r"\*\* (TEST|BUILD) (FAILED|SUCCEEDED) \*\*")),
    # AUDIT [Tab] ..., AUDIT-DARK [Tab] ..., AUDIT-IGNORED (reason, D-46) AUDIT [Tab] ..., AUDIT-DT-SCALE [Tab] ...
    ("audit", re.compile(r"^(AUDIT(?:-[A-Z]+)*(?: \([^)]*\))?(?: AUDIT(?:-[A-Z]+)*)? \[.*)$")),
    ("swift error", re.compile(r"(\S+\.swift:\d+:\d+: error: .*)$")),
    ("pytest", re.compile(r"^(FAILED tests/\S+.*|=+ .*(passed|failed).* =+|\d+ (passed|failed).*)$")),
    ("not measured", re.compile(r"(not measured: .*)$")),
    ("gh error", re.compile(r"^##\[error\](.*)$")),
]
NOISE = re.compile(r'print\("AUDIT|◇ Test case passing|grep -E')
# D-170: the apple job runs xcodebuild with -retry-tests-on-failure. A test's failure message line, and its result.
TEST_ERROR = re.compile(r"\.swift:\d+: error: -\[(\S+) (\S+)\] : (.*)$")
TEST_RESULT = re.compile(r"Test Case '-\[(\S+) (\S+)\]' (passed|failed)")


def retried(log: str) -> list[str]:
    """Pure (D-170): each test that failed and then passed on a retry, with its first failure message, in order."""
    first_error: dict[str, str] = {}
    failed: set[str] = set()
    out: list[str] = []
    for raw in log.splitlines():
        line = STAMP.sub("", raw).rstrip()
        if line.startswith("##[group]Run "):
            # A new step is a new xcodebuild run, not a retry: the Watch job runs DesignUITests on two sizes, and a
            # failure on one with a pass on the other is a failure (run 47259536886 printed it as "passed on retry").
            failed.clear()
            first_error.clear()
            continue
        m = TEST_ERROR.search(line)
        if m:
            first_error.setdefault(f"{m.group(1)} {m.group(2)}", m.group(3)[:200])
            continue
        m = TEST_RESULT.search(line)
        if not m:
            continue
        name = f"{m.group(1)} {m.group(2)}"
        if m.group(3) == "failed":
            failed.add(name)
        elif name in failed and not any(entry.startswith(name + " (") for entry in out):
            out.append(f"{name} (first failure: {first_error.get(name, 'no message in the log')})")
    return out


def summarize(log: str, limit: int = 40) -> dict:
    """Pure: a job log -> {kind: [lines]} with duplicates removed and each kind capped at `limit`."""
    found: dict[str, list[str]] = {}
    for raw in log.splitlines():
        line = STAMP.sub("", raw).rstrip()
        if NOISE.search(line):
            continue
        for kind, pattern in KEEP:
            m = pattern.search(line)
            if not m:
                continue
            text = m.group(1) if kind not in ("failed test",) else f"{m.group(1)} ({m.group(2)} s)"
            if kind == "xcodebuild":
                text = m.group(0)
            bucket = found.setdefault(kind, [])
            if text not in bucket and len(bucket) < limit:
                bucket.append(text[:300])
            break
    # D-170: a test that passed on retry is reported as that, not as failed; the run's job still passed.
    again = retried(log)
    if again:
        names = {entry.split(" (first failure: ")[0] for entry in again}
        failed = [t for t in found.get("failed test", []) if t.rsplit(" (", 1)[0] not in names]
        if failed:
            found["failed test"] = failed
        else:
            found.pop("failed test", None)
        found["passed on retry"] = again[:limit]
    return found


# Steps that run tests or a probe, by name; GitHub's own steps (Set up job, Post ..., Complete job) never match.
TEST_STEP = re.compile(r"test|probe", re.I)
ASK_STEP = re.compile(r"^Asked\?$")


def minutes(job: dict) -> int | None:
    from datetime import datetime
    if not job.get("started_at") or not job.get("completed_at"):
        return None
    t = lambda s: datetime.fromisoformat(s.replace("Z", "+00:00"))
    return round((t(job["completed_at"]) - t(job["started_at"])).total_seconds() / 60)


def job_state(job: dict) -> str | None:
    """Pure, from the job's steps in the API (not its log): what the job's conclusion alone hides, or None.

    - a job whose test steps were all skipped: "not run (not asked for)" (Compile 50990558785's release-probe ended
      "success" with every test step skipped);
    - some test steps skipped: which ran;
    - cancelled with no failed step: "cancelled after N min, no failed step" (Compile 50992992223's core-mac ran 37
      minutes and kept no log);
    - still running: "still running"."""
    if job.get("status") != "completed":
        return "still running"
    steps = job.get("steps", [])
    failed = [s for s in steps if s.get("conclusion") == "failure"]
    if job.get("conclusion") == "cancelled" and not failed:
        n = minutes(job)
        return f"cancelled after {n if n is not None else '?'} min, no failed step"
    tests = [s for s in steps if TEST_STEP.search(s.get("name", "")) and not ASK_STEP.match(s.get("name", ""))]
    if not tests:
        return None
    ran = [s for s in tests if s.get("conclusion") not in ("skipped", None)]
    if not ran:
        return "not run (not asked for)"
    if len(ran) < len(tests):
        return f"{len(ran)} of {len(tests)} test steps ran: " + "; ".join(s["name"] for s in ran)
    return None


def stopped(state: str | None) -> bool:
    """Pure: a state that says the job ran no test at all, so it has no failure and no log to read."""
    return bool(state) and state.startswith(("not run", "cancelled"))


def heading(job: dict, state: str | None) -> str:
    """Pure: the job's heading: its state where that says more than GitHub's conclusion, else the conclusion."""
    if state and not state[0].isdigit():
        return state
    return f"{job.get('status')} {job.get('conclusion')}"


def ui_tests_passed(log: str) -> list[str]:
    """Pure: the UI tests that ran and passed, from xcodebuild's own result lines (each once, in order)."""
    out: list[str] = []
    for raw in log.splitlines():
        m = TEST_RESULT.search(STAMP.sub("", raw))
        if m and m.group(3) == "passed":
            name = f"{m.group(1)}/{m.group(2)}"
            if name not in out:
                out.append(name)
    return out


def ui_line(log: str) -> str:
    """Pure: the apple job's line on its UI tests."""
    passed = ui_tests_passed(log)
    if not passed:
        return "no UI test asked for"
    return f"UI tests that ran and passed: {len(passed)}: " + ", ".join(passed)


def gh(path: str, raw: bool = False):
    out = subprocess.run(["gh", "api", path], capture_output=True, text=True)
    if out.returncode != 0:
        raise RuntimeError(f"gh api {path}: {out.stderr.strip() or out.stdout.strip()}")
    return out.stdout if raw else json.loads(out.stdout)


def report(run_id: int) -> int:
    run = gh(f"repos/{REPO}/actions/runs/{run_id}")
    print(f"run {run_id} on {run['head_branch']} @ {run['head_sha'][:7]}: {run['status']} {run.get('conclusion')}")
    jobs = gh(f"repos/{REPO}/actions/runs/{run_id}/jobs?per_page=100")["jobs"]
    bad = 0
    for job in jobs:
        state = job_state(job)
        print(f"\n== {job['name']}: {heading(job, state)}")
        if state and state[0].isdigit():
            print(f"   {state}")
        if job["name"].startswith("apple") and job["status"] == "completed" and not stopped(state):
            try:
                job_id = job["id"]
                print(f"   {ui_line(gh(f'repos/{REPO}/actions/jobs/{job_id}/logs', raw=True))}")
            except RuntimeError as err:
                print(f"   UI tests: logs: {err}")
        if stopped(state):
            continue
        steps = [s for s in job.get("steps", []) if s.get("conclusion") == "failure"]
        for step in steps:
            print(f"   failed step: {step['name']}")
        if job.get("conclusion") not in ("failure",) and job["status"] == "completed":
            # D-170: a job that passed may hold tests that passed only on retry; say which.
            if job.get("conclusion") == "success" and any(s["name"].endswith("UI tests") for s in job.get("steps", [])):
                try:
                    again = summarize(gh(f"repos/{REPO}/actions/jobs/{job['id']}/logs", raw=True)).get("passed on retry", [])
                except RuntimeError as err:
                    again = [f"(logs: {err})"]
                if again:
                    print("   passed on retry:")
                    for line in again:
                        print(f"     {line}")
            continue
        if job["status"] != "completed":
            print("   (still running: logs come when it finishes)")
            continue
        bad += 1
        try:
            found = summarize(gh(f"repos/{REPO}/actions/jobs/{job['id']}/logs", raw=True))
        except RuntimeError as err:
            print(f"   logs: {err}")
            continue
        passed = found.pop("passed test", [])
        if passed:
            print(f"   passed tests: {len(passed)}")
        for kind, lines in found.items():
            print(f"   {kind}:")
            for line in lines:
                print(f"     {line}")
    return 1 if bad else 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--run", type=int)
    ap.add_argument("--branch")
    ap.add_argument("--log")
    args = ap.parse_args()
    if args.log:
        for kind, lines in summarize(open(args.log, encoding="utf-8", errors="replace").read()).items():
            print(f"{kind}: {len(lines)}")
            for line in lines:
                print(f"  {line}")
        return 0
    run_id = args.run
    if not run_id:
        if not args.branch:
            ap.error("give --run, --branch or --log")
        runs = gh(f"repos/{REPO}/actions/runs?branch={args.branch}&per_page=1")["workflow_runs"]
        if not runs:
            print(f"no runs on {args.branch}")
            return 1
        run_id = runs[0]["id"]
    return report(run_id)


if __name__ == "__main__":
    sys.exit(main())
