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


def test_the_iphone_suite_runs_in_five_shards_that_cover_every_class_once():
    """Run 47474147288: the whole iPhone suite ran past its 115-minute step. The classes are packed into shards by
    their measured minutes, "dynamic" holding the SLOW classes (ci-green: "rest" alone never finished from 2026-12-05
    to run 50387419750, a split by name left A-L over its limit in run 50428334251, and EasySetupUITests alone ran
    out in run 50445764852, so it is packed test by test), so each runs in one shard and no shard is planned past 80
    minutes; a stopped shard still shows its lines."""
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
    # Each class (or, for a class timed test by test, each test) in exactly one shard: what the others list, "rest"
    # skips, and nothing else.
    only = {shard: [p.split("/", 1)[1] for p in phone_shards.picks(shard, slow, every)] for shard in phone_shards.SHARDS}
    assert all(p.startswith("-skip-testing:") for p in phone_shards.picks("rest", slow, every))
    listed = [c for s in phone_shards.SHARDS if s != "rest" for c in only[s]]
    for s in phone_shards.SHARDS:
        if s != "rest":
            assert only[s] and all(p.startswith("-only-testing:") for p in phone_shards.picks(s, slow, every)), s
    assert len(listed) == len(set(listed)) and sorted(only["rest"]) == sorted(listed)
    assert set(slow) <= set(only["dynamic"])
    whole = slow + phone_shards.items(slow, every)
    rest = [c for c in whole if c not in only["rest"]]
    assert rest and sorted(rest + listed) == sorted(whole)
    assert {c.split("/")[0] for c in whole} == set(every)
    split = [c for c in whole if "/" in c]
    assert split and {c.split("/")[0] for c in split} == {"EasySetupUITests"}
    assert len(split) == len(phone_shards.tests("EasySetupUITests")) >= 13
    for s, names in phone_shards.pack(slow, every).items():
        assert sum(map(phone_shards.minutes, names)) <= 80, (s, names)


def test_a_new_ui_test_class_lands_in_one_shard(tmp_path):
    import phone_shards

    (tmp_path / "A.swift").write_text("final class ZebraUITests: XCTestCase {}\nclass AppleUITests : XCTestCase {}\n")
    (tmp_path / "B.swift").write_text("/// Like `class Helper: XCTestCase`, but not one.\nstruct Helper {}\n")
    every = phone_shards.classes(tmp_path)
    assert every == ["AppleUITests", "ZebraUITests"]
    assert phone_shards.picks("dynamic", ["AppleUITests"], every) == ["-only-testing:AmikaPhoneUITests/AppleUITests"]
    assert phone_shards.picks("rest", ["AppleUITests"], every) == ["-skip-testing:AmikaPhoneUITests/AppleUITests"]
    # Zebra has no minutes yet, so it counts DEFAULT and lands in the emptiest shard: "rest", which runs it by
    # skipping only the others.
    assert phone_shards.pack(["AppleUITests"], every, tmp_path)["rest"] == ["ZebraUITests"]


def test_a_class_timed_test_by_test_is_packed_test_by_test(tmp_path, monkeypatch):
    import phone_shards

    (tmp_path / "S.swift").write_text("final class SlowUITests: XCTestCase {\n    func testB() {}\n    func testA() {}\n"
                                      "    private func helper() {}\n}\nclass AppleUITests: XCTestCase {}\n")
    monkeypatch.setattr(phone_shards, "MINUTES", {"SlowUITests/testA": 60.0, "AppleUITests": 1.0})
    every = phone_shards.classes(tmp_path)
    assert phone_shards.tests("SlowUITests", tmp_path) == ["testA", "testB"]
    assert phone_shards.items([], every, tmp_path) == ["AppleUITests", "SlowUITests/testA", "SlowUITests/testB"]
    bins = phone_shards.pack([], every, tmp_path)
    assert bins["dynamic"] == ["SlowUITests/testA"] and bins["rest"] == ["SlowUITests/testB"]
    assert phone_shards.picks("rest", [], every, tmp_path) == [
        "-skip-testing:AmikaPhoneUITests/AppleUITests", "-skip-testing:AmikaPhoneUITests/SlowUITests/testA"]


def test_her_phone_memory_is_held_to_python_in_a_release_build_on_linux():
    """phone-memory (D-306): MemoryStore's parity with memory.py and its 20 ms speed bar, asserted under -c release
    only, run on Linux beside the macOS shards. The tee must not hide a failing test (pipefail through shell: bash)."""
    job = yaml.safe_load(CI.read_text(encoding="utf-8"))["jobs"]["phone-memory"]
    assert job["runs-on"].startswith("ubuntu") and job["needs"] == "changes"
    step = next(s for s in job["steps"] if "swift test" in (s.get("run") or ""))
    assert '-c release --filter "MemoryStoreTests|MemoryParity"' in step["run"]
    assert step.get("shell") == "bash" and step["timeout-minutes"] < job["timeout-minutes"]
    assert any("libsqlite3-dev" in (s.get("run") or "") for s in job["steps"])
    # ci-green (run 50568450737): the release build ran past the test step's 25 minutes and no test ran. The build is
    # its own step, the tests run on it (--skip-build), and both fit in the job.
    build = next(s for s in job["steps"] if "swift build -c release --build-tests -Xswiftc -enable-testing" in (s.get("run") or ""))
    assert job["steps"].index(build) < job["steps"].index(step) and "--skip-build" in step["run"]
    assert build["timeout-minutes"] + step["timeout-minutes"] < job["timeout-minutes"]



def test_amikacore_on_macos_runs_in_two_parts_that_cover_the_suite_within_the_old_limit():
    """Lead run 50629755956: the whole AmikaCore run outgrew its 15-minute step (947 s on macOS, Compile 50651509568).
    It runs in two parts on two shards, each under the same 15 minutes, and Compile's core-mac measures each."""
    import re
    job = macos_jobs()["apple"]
    core = next(step for step in job["steps"] if step.get("name") == "AmikaCore swift test")
    assert core["timeout-minutes"] == 15 and job["timeout-minutes"] == 140
    assert core["if"] == "matrix.shard == 'rest' || matrix.shard == 'extra'"
    assert core["env"]["SWIFT_TEST_PART"] == "${{ matrix.shard == 'extra' && 'motion' || 'others' }}"
    assert "extra" in job["strategy"]["matrix"]["shard"] and "rest" in job["strategy"]["matrix"]["shard"]
    script = (CI.parents[1] / "scripts" / "swift_test_watch.sh").read_text(encoding="utf-8")
    # One pattern: "motion" filters it and "others" skips it, so the two parts run the whole suite between them.
    pattern = re.search(r"^MOTION='([^']+)'$", script, re.M)
    assert pattern
    # ci-green (Compile 50986832529): the tests that hold a pool thread on CPU run only beside each other. "motion" is one
    # run of MOTION and HOLD_A; "others" is one run of everything else, then one of HOLD_B. Between them, the suite once.
    assert 'motion) RUNS=("--filter|$MOTION|$HOLD_A") ;;' in script
    assert 'others) RUNS=("--skip|$MOTION|$HOLD_A|$HOLD_B" "--filter|$HOLD_B") ;;' in script
    assert 'all) RUNS=("") ;;' in script and "exit 2" in script
    held = {}
    for name in ("HOLD_A", "HOLD_B"):
        body = re.search(rf"^{name}='(.*?)'$", script, re.M | re.S).group(1).replace("'\\\n'", "")
        held[name] = body.split("|")
    every = held["HOLD_A"] + held["HOLD_B"]
    assert len(every) == len(set(every)) >= 20
    sources = {p: p.read_text(encoding="utf-8") for p in (CI.parents[2] / "AmikaCore" / "Tests").rglob("*.swift")}
    for entry in every:
        m = re.fullmatch(r"(\w+)\\\.(\w+)/(\w+)\\\(", entry)
        assert m, entry
        module, suite, test = m.groups()
        # the test is still there by that name, in that suite of that module: a renamed one would run with the quick ones
        assert any(p.parent.name == module and re.search(rf"\b(struct|class|extension) {suite}\b", text)
                   and re.search(rf"func {test}\(", text) for p, text in sources.items()), entry
    compile_job = yaml.safe_load((CI.parent / "compile.yml").read_text(encoding="utf-8"))["jobs"]["core-mac"]
    assert compile_job["strategy"]["matrix"]["part"] == ["others", "motion"]
    watched = next(step for step in compile_job["steps"] if "swift_test_watch.sh" in (step.get("run") or ""))
    assert watched["env"]["SWIFT_TEST_PART"] == "${{ matrix.part }}" and watched["timeout-minutes"] < compile_job["timeout-minutes"]


def test_every_watched_swift_test_step_ends_itself_before_its_own_limit():
    """ci-green (Compile 50992992223): core-mac ran into its limit and was cancelled with no failed step and no log.
    Each step that runs swift_test_watch.sh gives it a deadline that leaves a minute of its step's limit for the
    running tests and the thread sample, and the script ends red with SWIFT-TEST-DEADLINE when the deadline comes,
    the build included."""
    steps = []
    for name in ("ci.yml", "compile.yml"):
        for job in yaml.safe_load((CI.parent / name).read_text(encoding="utf-8"))["jobs"].values():
            steps += [(name, s, job) for s in job.get("steps", []) if "swift_test_watch.sh" in (s.get("run") or "")]
    assert len(steps) >= 2
    for name, step, job in steps:
        deadline = int(step["env"]["SWIFT_TEST_DEADLINE"])
        limit = step["timeout-minutes"] * 60
        assert limit - 120 <= deadline <= limit - 45, (name, deadline, limit)
        assert step["timeout-minutes"] < job["timeout-minutes"], name
    script = (CI.parents[1] / "scripts" / "swift_test_watch.sh").read_text(encoding="utf-8")
    assert 'DEADLINE="${SWIFT_TEST_DEADLINE:-0}"' in script
    assert script.count("if past_deadline; then") == 2  # the build's wait and the tests' watch
    assert "SWIFT-TEST-DEADLINE the build ran past" in script and "SWIFT-TEST-DEADLINE the run reached" in script
    assert "SWIFT-TEST-RUNNING" in script and "still_running" in script and "SWIFT-TEST-END $2" in script


def test_a_silent_run_that_works_is_not_stalled_and_a_silent_hang_is(tmp_path):
    """ci-green: swift test's output reaches the log in 4096-byte blocks (on Linux a motion-only run's log stood still
    for 40 s while its tests ran, and under load the motion part went 150 s without a byte, its test thread running).
    A run whose processes use the CPU is working: it goes on, and its deadline ends it. A run that prints nothing and
    uses no CPU is stalled. A stand-in `swift` plays both, named so the script's pkill cannot reach a real run."""
    import os
    import subprocess
    fake = tmp_path / "swift"
    fake.write_text(
        "#!/usr/bin/env bash\n"
        '[ "$1" = build ] && { echo "Build complete"; exit 0; }\n'
        'echo "◇ Test run started."\n'
        '[ "$FAKE" = hang ] && exec -a fake-watch-hang sleep 600\n'
        "exec -a fake-watch-busy python3 -c 'while True: pass'\n")
    fake.chmod(0o755)
    script = CI.parents[1] / "scripts" / "swift_test_watch.sh"
    out = {}
    for mode in ("hang", "busy"):
        env = dict(os.environ, FAKE=mode, PATH=f"{tmp_path}:{os.environ['PATH']}", SWIFT_TEST_QUIET_SECONDS="10",
                   SWIFT_TEST_DEADLINE="25", SWIFT_TEST_LOG=str(tmp_path / f"{mode}.log"))
        run = subprocess.run(["bash", str(script)], env=env, capture_output=True, text=True, timeout=120)
        out[mode] = (run.returncode, run.stdout)
    assert out["hang"][0] == 1 and "SWIFT-TEST-STALLED no output and no test CPU" in out["hang"][1], out["hang"]
    assert "SWIFT-TEST-END stalled" in out["hang"][1]
    assert out["busy"][0] == 1 and "SWIFT-TEST-STALLED" not in out["busy"][1], out["busy"]
    assert "SWIFT-TEST-DEADLINE the run reached the step's 25 s" in out["busy"][1] and "SWIFT-TEST-END deadline" in out["busy"][1]
