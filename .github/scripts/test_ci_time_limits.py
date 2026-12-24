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


def test_the_iphone_suite_runs_in_shards_that_cover_every_class_once():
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
    assert split and {c.split("/")[0] for c in split} == {"EasySetupUITests", "FirstDayChatUITests", "FirstDayUITests", "HandsProofUITests",
                                                            "WorkingUITests"}
    # All of each split class's tests, none lost by the reader.
    assert sorted(split) == sorted(f"{c}/{t}" for c in {c.split("/")[0] for c in split} for t in phone_shards.tests(c))
    assert len(phone_shards.tests("EasySetupUITests")) >= 13
    # Every class or test timed by name is still there: a renamed one would fall back to DEFAULT unseen.
    for key in phone_shards.MINUTES:
        name, _, test = key.partition("/")
        assert name in every and (not test or test in phone_shards.tests(name)), key
    for s, names in phone_shards.pack(slow, every).items():
        assert sum(map(phone_shards.minutes, names)) <= 80, (s, names)


def test_the_stability_workflows_ui_tests_skip_themselves_in_ci():
    """phone_shards counts them 0.1 minutes: true only while each test skips itself without the switch that only
    stability.yml and the release-screens job set."""
    import re

    import phone_shards

    found = [c for c in phone_shards.classes() if c.startswith("Storm")]
    assert found and all(phone_shards.minutes(c) == 0.1 for c in found), found
    guard = re.compile(r"try (StormRealPathUITests|Self)\.onlyInStability\(env\)|guard Self\.pass\(env\) != nil else \{ throw XCTSkip\(")
    for name in found:
        text = (phone_shards.UI / f"{name}.swift").read_text(encoding="utf-8")
        setup = re.search(r"override func setUpWithError\(\) throws \{\n(.*?)\n    \}\n", text, re.S)
        if setup and guard.search(setup.group(1)):
            continue
        for test in phone_shards.tests(name):  # else each test's first line is the guard
            assert re.search(rf"func {test}\(\) throws \{{\n\s*(?:{guard.pattern})", text), f"{name}/{test}"
    ci = (phone_shards.ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
    assert "STORM_RUN" not in ci and "STORM_SCREENS" not in ci


def test_the_release_probe_skips_itself_in_ci():
    """phone_shards counts it 0.1 minutes: true only while its setup skips without AMIKA_PROBE and ci.yml sets none."""
    import phone_shards

    assert phone_shards.minutes("ReleaseProbeUITests") == 0.1
    text = (phone_shards.UI / "ReleaseProbeUITests.swift").read_text(encoding="utf-8")
    setup = text.split("override func setUpWithError() throws {", 1)[1].split("\n    }\n", 1)[0]
    assert 'environment["AMIKA_PROBE"] == "1" else { throw XCTSkip(' in setup
    assert "AMIKA_PROBE" not in (phone_shards.ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")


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
    assert 'motion) set -- --filter "$MOTION" "$@"' in script and 'others) set -- --skip "$MOTION" "$@"' in script
    assert "all) ;;" in script and "exit 2" in script
    compile_job = yaml.safe_load((CI.parent / "compile.yml").read_text(encoding="utf-8"))["jobs"]["core-mac"]
    assert compile_job["strategy"]["matrix"]["part"] == ["others", "motion"]
    watched = next(step for step in compile_job["steps"] if "swift_test_watch.sh" in (step.get("run") or ""))
    assert watched["env"]["SWIFT_TEST_PART"] == "${{ matrix.part }}" and watched["timeout-minutes"] < compile_job["timeout-minutes"]
