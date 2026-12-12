"""setup-mac.sh restarts the Bridge in several steps (a changed .env, the crisis screen's files). The Bridge reads its
settings and loads its models when it starts, so a check made right after a restart finds nothing on the port: the
nightly "setup-mac on Intel" run was red from 2026-12-05 because "What works now" came straight after the crisis
screen's restart and said "Bridge PROBLEM nothing answers on port 8000" about a Bridge that was up a second later.
Every restart is now followed by a bounded wait for /health."""
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = (ROOT / "setup-mac.sh").read_text(encoding="utf-8")


def helper() -> str:
    found = re.search(r"^wait_for_bridge\(\) \{\n.*?^\}\n", SCRIPT, re.S | re.M)
    assert found, "setup-mac.sh has no wait_for_bridge"
    return found.group(0)


def test_every_bridge_restart_is_followed_by_a_wait_for_its_health():
    lines = SCRIPT.splitlines()
    restarts = [i for i, line in enumerate(lines) if "launchctl kickstart" in line and "$L_BRIDGE" in line]
    assert len(restarts) >= 4, "the script's Bridge restarts were not found"
    for i in restarts:
        after = "\n".join(lines[i + 1:i + 4])
        waits = "wait_for_bridge" in after or ("http_ok" in after and "/health" in after and "sleep" in after)
        assert waits, f"line {i + 1} restarts the Bridge and nothing waits for it: {lines[i].strip()}"


def test_the_status_comes_after_the_last_restart_has_been_waited_for():
    last_wait = max(found.start() for found in re.finditer(r"^\s+wait_for_bridge\b", SCRIPT, re.M))
    status = SCRIPT.index('step "What works now"')
    crisis = SCRIPT.index("the Bridge restarts to load them")
    assert crisis < last_wait < status


def run(curl_body: str, wait: str = "") -> tuple[int, list[str]]:
    """The helper under bash with curl and sleep stubbed: its exit code and the calls it made, in order."""
    script = "\n".join([
        "set -eu",
        "BRIDGE_PORT=8000",
        "calls=0",
        f"curl() {{ calls=$((calls + 1)); echo \"curl $*\"; {curl_body}; }}",
        'sleep() { echo "sleep $1"; }',
        'http_ok() { curl -fsS -m 4 -o /dev/null "$1"; }',
        helper(),
        "wait_for_bridge",
        'echo "done"',
    ])
    env = {"PATH": "/usr/bin:/bin"}
    if wait:
        env["AMIKA_SETUP_WAIT"] = wait
    done = subprocess.run(["bash", "-c", script], capture_output=True, text=True, env=env, timeout=30)
    return done.returncode, done.stdout.splitlines()


def test_it_stops_as_soon_as_the_bridge_answers():
    code, out = run('[ "$calls" -ge 3 ]')  # the third ask is answered
    assert code == 0 and out[-1] == "done"
    assert [line.split()[0] for line in out[:-1]] == ["curl", "sleep", "curl", "sleep", "curl"]
    assert all("http://127.0.0.1:8000/health" in line for line in out if line.startswith("curl"))


def test_a_bridge_that_never_answers_ends_the_wait_at_its_bound_and_never_fails_the_setup():
    code, out = run("return 1")
    assert code == 0 and out[-1] == "done"  # set -e is on: the helper itself must not fail
    assert out.count("sleep 2") == 20  # 40 seconds by default
    code, out = run("return 1", wait="120")  # the Intel workflow's bound
    assert code == 0 and out.count("sleep 2") == 60


def test_a_bridge_already_up_costs_one_ask_and_no_sleep():
    code, out = run("return 0")
    assert code == 0 and out == ["curl -fsS -m 4 -o /dev/null http://127.0.0.1:8000/health", "done"]
