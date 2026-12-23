"""compile.yml: the cheap macOS compile a worker branch can start before the lead's deciding run (F-build-75)."""
from __future__ import annotations

import re
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
COMPILE = yaml.safe_load((ROOT / ".github" / "workflows" / "compile.yml").read_text(encoding="utf-8"))
CI = yaml.safe_load((ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8"))
REQUEST = "docs/compile/REQUEST.md"


def triggers(flow: dict) -> dict:
    return flow.get("on", flow.get(True))  # PyYAML reads the key `on` as True


def test_only_the_request_file_starts_it_and_ci_yml_ignores_that_push():
    push = triggers(COMPILE)["push"]
    assert push["paths"] == [REQUEST] and push["branches"] == ["claude/**"]
    assert (ROOT / REQUEST).is_file()
    # A push that changes only the request file must not start a deciding run (R-011).
    assert "docs/**" in triggers(CI)["push"]["paths-ignore"]


def step_named(job: dict, part: str) -> dict:
    return next(step for step in job["steps"] if part in step.get("name", ""))


def test_it_compiles_both_apps_with_every_test_target_and_runs_no_test_unless_a_probe_asks():
    job = COMPILE["jobs"]["apple"]
    assert job["runs-on"].startswith("macos") and job["timeout-minutes"] <= 90
    # The job's limit has to hold its own steps: run 51129411429 (attempt 9) built for 23 minutes, probed the iPhone for
    # 34, and at a 60-minute limit the Watch probe was cut 4 minutes in and the job's log was not kept.
    probes = step_named(job, "Probe (the iPhone")["timeout-minutes"] + step_named(job, "Probe on the Watch")["timeout-minutes"]
    assert job["timeout-minutes"] >= probes + 30
    builds = [step for step in job["steps"] if "build-for-testing" in step.get("run", "")]
    script = "\n".join(step["run"] for step in builds)
    for scheme, platform in (("AmikaPhone", "iOS Simulator"), ("AmikaWatch", "watchOS Simulator")):
        assert f"xcodebuild build-for-testing -scheme {scheme} -destination \"generic/platform={platform}\"" in script
    assert script.count("set -o pipefail") == 2  # a compile error fails the step through the tee
    # The Watch compiles even when the iPhone did not, so one run names both apps' errors.
    assert step_named(job, "AmikaWatch")["if"] == "success() || failure()"
    # Tests run in the probe step alone, and only the names compile_probe.py prints from the request's last line.
    everything = "\n".join(step.get("run", "") for step in job["steps"])
    # Two: the iPhone probe and the Watch probe (ci-green: lead run 50629755956's Watch streaming failure).
    assert "xcodebuild test " not in everything and everything.count("test-without-building") == 2
    probe = step_named(job, "Probe (")
    assert "test-without-building" in probe["run"]
    assert 'ONLY=$(python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md)' in probe["run"]
    assert 'if [ -z "$ONLY" ]; then echo "no probe asked"; exit 0; fi' in probe["run"]
    assert "-retry-tests-on-failure" not in probe["run"]  # evidence, run once
    assert "steps.phone.outcome == 'success'" in probe["if"] and step_named(job, "AmikaPhone")["id"] == "phone"
    assert probe["timeout-minutes"] <= 35 and "set -o pipefail" in probe["run"]
    # A long probe is stopped with SIGINT before the step's limit, so xcodebuild writes its result bundle and the
    # screenshots step has something to print (run 47531554516 was killed at the limit and left none).
    watchdog = re.search(r"\( sleep (\d+) && echo \"[^\"]*\" && pkill -INT -x xcodebuild \)", probe["run"])
    assert watchdog, "the probe step has no SIGINT stop before its limit"
    assert int(watchdog.group(1)) <= (probe["timeout-minutes"] - 3) * 60  # 3 minutes for xcodebuild to write the bundle
    assert probe["run"].index("( sleep") < probe["run"].index("xcodebuild test-without-building -scheme")
    # Not on the step's pipe (a background child holding it keeps the step open), and ended with the step.
    trap = re.search(r"\) > build/probe-stop\.log 2>&1 &\n\s*STOP=\$!\n\s*trap '([^']*)' EXIT", probe["run"])
    assert trap and "pkill -P $STOP" in trap.group(1)
    # The step's shell runs with -e: every command in the trap but the last must not end it when it fails.
    parts = [part.strip() for part in trap.group(1).split(";")]
    assert all(part.endswith("|| true") for part in parts), parts
    shots = step_named(job, "Probe screenshots")
    assert "steps.probe.outcome != 'skipped'" in shots["if"] and "SCREENSHOT-BEGIN" in shots["run"]
    # The app's crash reports after the probe (ways-in round 54), never failing the run.
    crashes = step_named(job, "Probe crash reports")
    assert crashes["if"] == "always()" and crashes["run"].rstrip().endswith("exit 0")
    assert 'crash_reports.py --since "${JOB_START:-0}" || true' in crashes["run"]  # this run's reports only
    assert "log show" in crashes["run"] and "CRASH-NONE*)" in crashes["run"]  # no report: the simulator's log
    start = step_named(job, "Job start")
    assert 'JOB_START=$(date +%s)' in start["run"] and job["steps"].index(start) < job["steps"].index(crashes)


def test_one_run_per_branch_at_a_time():
    assert COMPILE["concurrency"]["group"] == "compile-${{ github.ref }}"
    assert COMPILE["permissions"] == {"contents": "read"}


def test_the_watch_app_is_built_for_a_real_watch_too():
    # arm64_32 has a 32-bit Int: IPA run 47570501236 failed to archive on a product the 64-bit simulators accept.
    job = COMPILE["jobs"]["apple"]
    device = step_named(job, "for a real Watch")
    assert 'xcodebuild build -scheme AmikaWatch -destination "generic/platform=watchOS"' in device["run"]
    assert "CODE_SIGNING_ALLOWED=NO" in device["run"] and "set -o pipefail" in device["run"]
    assert device["if"] == "success() || failure()" and device["timeout-minutes"] <= 10
    names = [step.get("name", "") for step in job["steps"]]
    assert names.index(device["name"]) < names.index(step_named(job, "Probe (")["name"])


def test_amikacores_own_tests_run_on_macos_watched_in_compile_and_in_the_deciding_run():
    """Scheduled run 47668427792: `swift test` on macOS went silent 78 s in and ran into its step's limit, a day after
    the change that stalled it. Compile runs it on every dispatch, and both run it under the watchdog."""
    watch = ".github/scripts/swift_test_watch.sh"
    script = (ROOT / watch).read_text(encoding="utf-8")
    job = COMPILE["jobs"]["core-mac"]
    assert job["runs-on"].startswith("macos")
    step = step_named(job, "AmikaCore swift test")
    assert step["run"].strip() == watch and step["timeout-minutes"] < job["timeout-minutes"]
    ci_step = step_named(CI["jobs"]["apple"], "AmikaCore swift test")
    assert ci_step["run"].strip() == watch
    # The quiet limit must end the run well inside each step's own limit, or the sample is never printed.
    quiet = int(re.search(r'QUIET="\$\{SWIFT_TEST_QUIET_SECONDS:-(\d+)\}"', script).group(1))
    assert quiet * 2 < min(step["timeout-minutes"], ci_step["timeout-minutes"]) * 60
    for line in ("SWIFT-TEST-BUILD", "SWIFT-TEST-STALLED", "SWIFT-TEST-SAMPLE", "SWIFT-TEST-END"):
        assert line in script
    assert "sample " in script and "swift test --skip-build" in script


def test_the_watch_probe_runs_only_the_watch_names_once_and_stops_before_its_limit():
    job = COMPILE["jobs"]["apple"]
    probe = step_named(job, "Probe on the Watch")
    run = probe["run"]
    assert "steps.watch.outcome == 'success'" in probe["if"] and step_named(job, "AmikaWatch with")["id"] == "watch"
    assert 'ONLY=$(python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md --watch)' in run
    assert 'if [ -z "$ONLY" ]; then echo "no Watch probe asked"; exit 0; fi' in run
    assert "xcodebuild test-without-building -scheme AmikaWatch" in run and "set -o pipefail" in run
    assert "-retry-tests-on-failure" not in run and "-test-iterations" not in run  # evidence, run once
    assert "pick_simulator.py watchOS Ultra" in run  # where the streaming test failed
    watchdog = re.search(r"\( sleep (\d+) && echo \"[^\"]*\" && pkill -INT -x xcodebuild \)", run)
    assert watchdog and int(watchdog.group(1)) <= (probe["timeout-minutes"] - 3) * 60
    assert run.index("( sleep") < run.index("xcodebuild test-without-building")
    # Its log is checked for every named test's start, with the iPhone probe's, and its screenshots are printed.
    started = step_named(job, "every named test started")
    assert "build/probe-watch.log" in started["run"] and "steps.probe-watch.outcome" in started["if"]
    assert "build/probe-watch.xcresult" in step_named(job, "Probe screenshots")["run"] or \
        "probe-watch" in step_named(job, "Probe screenshots")["run"]


def test_the_screenshots_step_reads_the_iphone_clip_only_where_the_iphone_simulator_has_apps():
    # Compile 50651509568: a Watch-only probe never booted the iPhone; find on its missing folder exited 1 and the step
    # failed under -eo pipefail after printing every screenshot.
    run = step_named(COMPILE["jobs"]["apple"], "Probe screenshots")["run"]
    guard = 'if [ -n "$IPHONE" ] && [ -d "$HOME/Library/Developer/CoreSimulator/Devices/$IPHONE/data/Containers/Data/Application" ]; then'
    assert guard in run and run.index(guard) < run.index("CLIP=$(find")
