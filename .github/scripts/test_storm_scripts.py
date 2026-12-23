"""crash-storm's scripts: the run's plan and her mind's seeding. Made-up files only."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import storm_plan  # noqa: E402
import storm_seed_mind  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


def test_nightly_runs_every_job_on_its_own_commit_with_the_run_number_as_seed():
    got = storm_plan.plan("schedule", {"GITHUB_SHA": "abc123", "GITHUB_RUN_NUMBER": "41"})
    shards = json.loads(got.pop("shards"))
    assert got == {"jobs": "," + ",".join(storm_plan.JOBS) + ",", "app_ref": "abc123", "seed": "41", "seeds": "[41, 42, 43]"}
    assert len(shards) == 3 * len(storm_plan.BAR_SHARDS)


def test_a_dispatch_names_its_jobs_app_and_seed():
    env = {"GITHUB_SHA": "abc", "INPUT_JOBS": "soak, real-path", "INPUT_APP_REF": "claude/v15-crash-hunt", "INPUT_SEED": "7"}
    got = storm_plan.plan("workflow_dispatch", env)
    assert got == {"jobs": ",real-path,soak,", "app_ref": "claude/v15-crash-hunt", "seed": "7", "shards": "[]", "seeds": "[]"}


def test_the_requests_last_run_line_decides_a_push():
    request = "notes\nrun: monkey\nrun: real-path app: 0123abcd seed: 27800\n- a later note\n"
    got = storm_plan.plan("push", {"GITHUB_SHA": "fff", "GITHUB_RUN_NUMBER": "3"}, request)
    assert got == {"jobs": ",real-path,", "app_ref": "0123abcd", "seed": "27800", "shards": "[]", "seeds": "[]"}
    got = storm_plan.plan("push", {"GITHUB_SHA": "fff", "GITHUB_RUN_NUMBER": "3"}, "run: lifecycle")
    assert got == {"jobs": ",lifecycle,", "app_ref": "fff", "seed": "3", "shards": "[]", "seeds": "[]"}


@pytest.mark.parametrize("env", [
    {"INPUT_JOBS": "real-path,explode"},
    {"INPUT_APP_REF": "--upload-pack=x"},
    {"INPUT_APP_REF": "a b"},
    {"INPUT_SEED": "1; rm"},
])
def test_a_bad_request_is_refused(env):
    with pytest.raises(ValueError):
        storm_plan.plan("workflow_dispatch", dict(env, GITHUB_SHA="abc"))
    with pytest.raises(ValueError):
        storm_plan.plan("push", {"GITHUB_SHA": "abc"}, "no run line here")


def test_every_planned_job_is_a_job_of_the_workflow():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    for job in storm_plan.JOBS:
        assert f"\n  {job}:\n" in workflow, f"{job} is planned but not a job"
    for job in storm_plan.JOBS:
        if f"\n  {job}:\n" in workflow:
            assert f"',{job},'" in workflow, f"{job} has no `if` on the plan"


MANIFEST = {"models": [
    {"id": "kokoro", "files": [{"local": "k.bin", "sha256": "1" * 64, "size": 10}]},
    {"id": "mind", "files": [{"local": "mind/model.gguf", "sha256": "ab" * 32, "size": 4096}]},
]}


def test_her_mind_is_seeded_as_a_checked_download(tmp_path):
    file = storm_seed_mind.mind_file(MANIFEST)
    gguf = b"GGUF" + b"\x01" * 100
    target = storm_seed_mind.seed(tmp_path, gguf, file)
    assert target == tmp_path / "Library/Application Support/PhoneModels/mind/model.gguf"
    data = target.read_bytes()
    assert len(data) == 4096 and data[:104] == gguf and data[104:] == b"\0" * (4096 - 104)
    record = json.loads(Path(str(target) + ".fetch.json").read_text())
    # AmikaCore ModelFetcher.isReady: verified, the manifest's SHA-256, the manifest's size
    assert record == {"sha256": "ab" * 32, "checksumFailures": 0, "verified": True}


def test_seeding_refuses_what_is_not_a_small_gguf(tmp_path, capsys):
    manifest = tmp_path / "m.json"
    manifest.write_text(json.dumps(MANIFEST))
    bad = tmp_path / "bad.gguf"
    bad.write_bytes(b"NOPE")
    assert storm_seed_mind.main(["--container", str(tmp_path / "c"), "--gguf", str(bad), "--manifest", str(manifest)]) == 1
    big = tmp_path / "big.gguf"
    big.write_bytes(b"GGUF" + b"\0" * 5000)
    with pytest.raises(ValueError):
        storm_seed_mind.main(["--container", str(tmp_path / "c"), "--gguf", str(big), "--manifest", str(manifest)])
    good = tmp_path / "good.gguf"
    good.write_bytes(b"GGUF" + b"\0" * 10)
    assert storm_seed_mind.main(["--container", str(tmp_path / "c"), "--gguf", str(good), "--manifest", str(manifest)]) == 0
    out = capsys.readouterr().out
    assert "STORM-SEED mind placed: 14 model bytes, file 4096 bytes" in out and str(tmp_path) not in out


def test_the_real_manifest_has_her_mind():
    file = storm_seed_mind.mind_file(json.loads((ROOT / "PhoneModels/phone_models.json").read_text()))
    assert file["local"].endswith(".gguf") and file["size"] > 1_000_000_000


# storm_findings.py: made-up sanitizer output
import storm_findings  # noqa: E402
import storm_soak  # noqa: E402

TSAN_LOG = """\
2026-12-20 10:00:00.000 Amika[1:2] WARNING: ThreadSanitizer: data race (pid=42)
  Write of size 8 at 0x7b0400001234 by thread T3:
    #0 0x1000 in Amika.MadeUp.count.setter MadeUp.swift:12 (Amika:arm64+0x1000)
    #1 0x2000 in closure #1 in Amika.MadeUp.go() MadeUp.swift:20 (Amika:arm64+0x2000)
SUMMARY: ThreadSanitizer: data race MadeUp.swift:12 in Amika.MadeUp.count.setter
WARNING: ThreadSanitizer: data race (pid=42)
    #0 0x1000 in Amika.MadeUp.count.setter MadeUp.swift:12 (Amika:arm64+0x1000)
SUMMARY: ThreadSanitizer: data race MadeUp.swift:12 in Amika.MadeUp.count.setter
"""


def test_a_race_hit_twice_is_one_finding_with_our_first_frame(tmp_path, capsys):
    found = storm_findings.findings(TSAN_LOG.splitlines())
    assert len(found) == 1
    kind, text = found[0]
    assert kind == "TSAN" and "data race MadeUp.swift:12" in text and "x2" in text
    assert "first frame of ours: Amika.MadeUp.count.setter MadeUp.swift:12" in text
    log = tmp_path / "t.log"
    log.write_text(TSAN_LOG)
    assert storm_findings.main([str(log), "--job", "tsan"]) == 1
    out = capsys.readouterr().out
    assert out.startswith("STORM-TSAN tsan data race") and "STORM-FINDINGS tsan 1" in out


def test_each_checker_is_read():
    lines = [
        "SUMMARY: AddressSanitizer: heap-use-after-free MadeUp.swift:3 in made()",
        "/src/MadeUp.swift:4:9: runtime error: signed integer overflow",
        "Main Thread Checker: UI API called on a background thread: -[UIView setNeedsLayout]",
        "Incorrect actor executor assumption; expected MainActor executor",
        "*** BUG IN CLIENT OF LIBDISPATCH: Block was expected to execute on queue [com.apple.main-thread (0x1f2)]",
        "AmikaCore/MadeUp.swift:9: Fatal error: Unexpectedly found nil while unwrapping an Optional value",
        "Test Case '-[X y]' passed (1.0 seconds).",
    ]
    kinds = [k for k, _ in storm_findings.findings(lines)]
    assert kinds == ["ASAN", "UBSAN", "MAIN-THREAD", "ISOLATION", "ISOLATION", "SWIFT-TRAP"]
    # addresses differ from run to run; one finding however many addresses it was at
    assert len(storm_findings.findings(["BUG IN CLIENT OF LIBDISPATCH: queue (0x1)", "BUG IN CLIENT OF LIBDISPATCH: queue (0x2)"])) == 1


def test_a_clean_log_passes_and_a_missing_one_does_not(tmp_path, capsys):
    log = tmp_path / "clean.log"
    log.write_text("Test Suite 'All tests' passed\n")
    assert storm_findings.main([str(log)]) == 0
    assert "STORM-FINDINGS 0" in capsys.readouterr().out
    assert storm_findings.main([str(tmp_path / "none.log")]) == 1


def soak_log(turns=200, short_ms=800, late_ms=None, feet=((1, 300), (50, 900), (100, 920), (200, 960)), crash_at=None):
    out = []
    for n in range(1, turns + 1):
        kind = "short" if n % 2 else "emoji"
        ms = late_ms if late_ms and n > turns * 3 // 4 else short_ms
        alive = "false" if n == crash_at else "true"
        out.append(f"STORM-TURN {n} {kind} alive={alive} answered={alive} ms={ms}")
    out += [f"STORM-FOOTPRINT turn {n} mb {mb} (rss)" for n, mb in feet]
    return "\n".join(out)


def test_a_steady_soak_passes_with_its_numbers():
    lines, ok = storm_soak.judge(soak_log(), 200)
    assert ok, lines
    assert "footprint turn1=300MB turn50=900MB turn100=920MB turn200=960MB" in lines
    assert "ok memory growth turn50->turn200 +60MB (bound 150MB)" in lines


def test_a_leak_a_slowdown_or_a_crash_fails_the_soak():
    assert not storm_soak.judge(soak_log(feet=((1, 300), (50, 900), (200, 1200))), 200)[1]
    lines, ok = storm_soak.judge(soak_log(late_ms=6000), 200)
    assert not ok and any(line.startswith("FAIL short-turn median") for line in lines)
    assert not storm_soak.judge(soak_log(crash_at=120), 200)[1]
    assert not storm_soak.judge(soak_log(turns=150), 200)[1]
    assert not storm_soak.judge(soak_log(feet=()), 200)[1]  # not measured is not a pass


# storm_turns.sh with a made-up xcodebuild: the test "crashes" the app at a turn, the script starts it again after it.
import os  # noqa: E402
import shutil  # noqa: E402
import subprocess  # noqa: E402

FAKE_XCODEBUILD = """#!/usr/bin/env bash
first="$TEST_RUNNER_STORM_FIRST_TURN"; FAKE_ARGS="$*"
echo "$first:$TEST_RUNNER_STORM_RUN" >> "$FAKE_DIR/firsts"
report() { printf '{"bundleID":"example.amikawatch"}\\n{}' > "$HOME/Library/Logs/DiagnosticReports/Amika-$1.ips"; }
case "$FAKE_MODE:$first" in
  crash:1|crash:4)
    echo $(( first + 2 )) > /tmp/amika-storm/turn; report "$first"; exit 65 ;;
  caught:1)  # the test saw the crash itself, relaunched, ran to its end and failed its assert
    report 1; echo "STORM-REALPATH end crashes=1"; echo -1 > /tmp/amika-storm/turn; exit 65 ;;
  stop:1) echo 2 > /tmp/amika-storm/turn; exit 65 ;;
  stuck:1)  # two turns never ended: the test stopped itself, printed its end line and failed (run 50712293298)
    echo "STORM-REALPATH stopped after 2 turns that did not end"; echo "STORM-REALPATH end crashes=0 unanswered=2"
    echo -1 > /tmp/amika-storm/turn; exit 65 ;;
  slow:*) echo 5 > /tmp/amika-storm/turn; exec -a "xcodebuild test-without-building $FAKE_ARGS" sleep 50 ;;
  noend:*) echo -1 > /tmp/amika-storm/turn; exit 0 ;;
  *) echo -1 > /tmp/amika-storm/turn; echo "STORM-REALPATH end crashes=0"; echo "** TEST SUCCEEDED **"; exit 0 ;;
esac
"""


def sandbox(tmp_path, mode):
    shutil.copytree(ROOT / ".github/scripts", tmp_path / ".github/scripts")
    products = tmp_path / "build/dd/Build/Products"
    products.mkdir(parents=True)
    (products / "Made.xctestrun").write_text("")
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    (bin_dir / "xcodebuild").write_text(FAKE_XCODEBUILD)
    (bin_dir / "xcodebuild").chmod(0o755)
    home = tmp_path / "home"
    (home / "Library/Logs/DiagnosticReports").mkdir(parents=True)
    return dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}", HOME=str(home), FAKE_DIR=str(tmp_path),
                FAKE_MODE=mode, SIM="made-up", BUNDLE="example.amikawatch", JOB_START="0", STORM_GATE_WAIT="0")


def run_turns(tmp_path, mode):
    env = sandbox(tmp_path, mode)
    done = subprocess.run(["bash", ".github/scripts/storm_turns.sh", "real", "8", "4242"], cwd=tmp_path, env=env,
                          capture_output=True, text=True, timeout=60)
    firsts = (tmp_path / "firsts").read_text().split()
    assert all(f.endswith(":1") for f in firsts), "STORM_RUN=1 must reach the test"
    return done, [f.split(":")[0] for f in firsts]


def test_a_crash_is_counted_and_the_run_goes_on_from_the_next_turn(tmp_path):
    done, firsts = run_turns(tmp_path, "crash")
    # crashed at turn 3 (started from 1), then at turn 6 (started from 4), then ran 7 to the end
    assert firsts == ["1", "4", "7"]
    assert "STORM-CRASH real turn 3 seed=4242" in done.stdout and "STORM_FIRST_TURN=6" in done.stdout
    assert "STORM-TURNS real crashes=2" in done.stdout and done.returncode == 1


def test_a_crash_the_test_saw_itself_is_still_a_crash(tmp_path):
    done, firsts = run_turns(tmp_path, "caught")
    assert firsts == ["1"]
    assert "the app crashed; the test saw it" in done.stdout and "crashes=1" in done.stdout and done.returncode == 1


def test_a_stop_with_no_crash_report_is_said_and_fails(tmp_path):
    done, firsts = run_turns(tmp_path, "stop")
    assert firsts == ["1", "3"]
    assert "STORM-STOPPED real turn 2: the test failed with no crash report" in done.stdout
    assert "crashes=0" in done.stdout and done.returncode == 1


def test_stuck_turns_fail_the_run_and_are_not_run_again(tmp_path):
    done, firsts = run_turns(tmp_path, "stuck")
    assert firsts == ["1"], "a run that stopped on stuck turns reached its end: nothing is started again"
    assert "stopped after 2 turns that did not end" in done.stdout and "the test failed with no crash report" in done.stdout
    assert "crashes=0" in done.stdout and done.returncode == 1


def test_a_run_with_no_end_line_is_not_a_pass(tmp_path):
    done, _ = run_turns(tmp_path, "noend")
    assert "no run reached its end line" in done.stdout and done.returncode == 1


def test_a_clean_run_passes(tmp_path):
    done, firsts = run_turns(tmp_path, "clean")
    assert firsts == ["1"] and done.returncode == 0 and "crashes=0" in done.stdout


def gate(tmp_path, log_text, reports=0):
    env = sandbox(tmp_path, "clean")
    for i in range(reports):
        (Path(env["HOME"]) / f"Library/Logs/DiagnosticReports/Amika-{i}.ips").write_text('{"bundleID":"example.amikawatch"}\n{}')
    (tmp_path / "t.log").write_text(log_text)
    return subprocess.run(["bash", ".github/scripts/storm_gate.sh", "t.log", "STORM-ENV .*STORM_SEED", "STORM-MONKEY end "],
                          cwd=tmp_path, env=env, capture_output=True, text=True, timeout=60)


def test_the_gate_passes_a_run_that_ended_with_no_crash(tmp_path):
    done = gate(tmp_path, "STORM-ENV STORM_MINUTES,STORM_RUN,STORM_SEED\nSTORM-MONKEY end steps=9 crashes=0\n")
    assert done.returncode == 0, done.stdout
    assert "STORM-GATE no crash report" in done.stdout


def test_the_gate_fails_a_crash_report_a_skip_or_a_missing_env(tmp_path):
    ended = "STORM-ENV STORM_RUN,STORM_SEED\nSTORM-MONKEY end steps=9 crashes=0\n"
    done = gate(tmp_path / "a", ended, reports=1)
    assert done.returncode == 1 and "left 1 crash report" in done.stdout
    done = gate(tmp_path / "b", "Test Case '-[X testMonkey]' skipped\n")
    assert done.returncode == 1 and "did not run to its end" in done.stdout
    done = gate(tmp_path / "c", "STORM-ENV STORM_RUN\nSTORM-MONKEY end steps=9\n")
    assert done.returncode == 1


FAKE_FOOTPRINT = """#!/usr/bin/env bash
echo "======================================================================"
echo "Amika [4242]: 64-bit    Footprint: ${FAKE_MB} MB (16384 bytes per page)"
echo "======================================================================"
"""


def test_the_footprint_is_read_after_its_label_and_sampled_once_past_each_mark(tmp_path):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    (bin_dir / "pgrep").write_text("#!/usr/bin/env bash\necho 4242\n")
    (bin_dir / "footprint").write_text(FAKE_FOOTPRINT)
    for f in bin_dir.iterdir():
        f.chmod(0o755)
    storm = tmp_path / "storm"
    storm.mkdir()
    env = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}", STORM_DIR=str(storm), STORM_FOOTPRINT_POLL="0.1",
               FAKE_MB="1.2")
    (storm / "turn").write_text("3")  # turn 1 was too quick to see: sampled at 3
    proc = subprocess.Popen(["bash", str(ROOT / ".github/scripts/storm_footprint.sh")], env=env, stdout=subprocess.PIPE, text=True)
    import time
    for turn in ("3", "57", "57", "130", "200"):
        (storm / "turn").write_text(turn)
        time.sleep(0.6)
    (storm / "stop").write_text("")
    out = proc.communicate(timeout=30)[0]
    lines = [line for line in out.splitlines() if line.startswith("STORM-FOOTPRINT")]
    assert lines == [
        "STORM-FOOTPRINT turn 1 mb 1.2 (phys_footprint, sampled at turn 3)",
        "STORM-FOOTPRINT turn 50 mb 1.2 (phys_footprint, sampled at turn 57)",
        "STORM-FOOTPRINT turn 100 mb 1.2 (phys_footprint, sampled at turn 130)",
        "STORM-FOOTPRINT turn 200 mb 1.2 (phys_footprint, sampled at turn 200)",
    ]
    assert storm_soak.FOOT.findall(out) == [("1", "1.2"), ("50", "1.2"), ("100", "1.2"), ("200", "1.2")]


import re  # noqa: E402


def test_the_simulator_has_no_keyboard_tip_before_the_app_runs():
    script = (ROOT / ".github/scripts/storm_sim.sh").read_text()
    tips = script.index("DidShowContinuousPathIntroduction")
    assert script.index('bootstatus "$SIM"') < tips < script.index('simctl install "$SIM"')
    assert "DidShowGestureKeyboardIntroduction" in script


def test_the_lifecycle_gate_reads_what_the_cases_print():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    line = next(l for l in workflow.splitlines() if "storm_gate.sh build/lifecycle.log" in l)
    nxt = workflow.splitlines()[workflow.splitlines().index(line) + 1]
    patterns = re.findall(r"'([^']+)'", line + nxt)
    printed = [
        "STORM-LIFE relaunch 20 reached-chat=true alive-after-2s=true",
        "STORM-LIFE killed-mid-reply 5 relaunched=true next-turn-answered=true alive=true",
        "STORM-LIFE killed-mid-reply stopped after relaunch 2: her next turn did not end",
        "STORM-LIFE delete-all-mid-reply alive=true",
        "STORM-LIFE delete-all-mid-reply not-reached: the Settings tab stayed under the keyboard; status=none",
        "STORM-NOT-RUN airplane-mode: the iOS Simulator has no airplane mode",
    ]
    for pattern in patterns:
        assert any(re.search(pattern, p) for p in printed), pattern
    killed = next(p for p in patterns if "killed" in p)
    assert re.search(killed, printed[2]) and not re.search(killed, "STORM-LIFE killed-mid-reply 4 relaunched=true")
    swift = (ROOT / "AmikaPhoneUITests/StormLifecycleUITests.swift").read_text()
    for said in ("STORM-LIFE killed-mid-reply stopped after relaunch", "STORM-LIFE delete-all-mid-reply not-reached:",
                 "STORM-LIFE delete-all-mid-reply alive=", "STORM-LIFE relaunch ", "STORM-NOT-RUN "):
        assert said in swift, said


def test_the_lifecycle_cases_run_bounded_ones_first():
    # XCTest runs a class's cases in name order; the one that can wait 600 s on a stuck turn goes last.
    swift = (ROOT / "AmikaPhoneUITests/StormLifecycleUITests.swift").read_text()
    names = re.findall(r"func (test\w+)\(", swift)
    assert sorted(names)[0] == "testCannotDoInTheSimulator"
    assert sorted(names)[-1] == "testWhenKilledMidReplySheAnswersAgain"
    assert sorted(names).index("testRelaunchTwentyTimes") < sorted(names).index("testWhenKilledMidReplySheAnswersAgain")


def test_a_stuck_turn_prints_what_chat_showed_and_stops_the_run():
    swift = (ROOT / "AmikaPhoneUITests/StormRealPathUITests.swift").read_text()
    assert "STORM-STUCK turn" in swift and "screenState(app)" in swift
    assert "static let stuckLimit = 2" in swift and "turns that did not end" in swift
    for shown in ("status=", "stop=", "queued=", "draft=", "her-lines=", "his-lines=", "lite-lines=", "send=", "field=",
                  "keyboard=", "keyboard-tip="):
        assert shown in swift, shown


def test_each_turn_says_which_mind_answered_and_her_first_words():
    swift = (ROOT / "AmikaPhoneUITests/StormRealPathUITests.swift").read_text()
    turn_line = next(l for l in swift.splitlines() if 'print("STORM-TURN' in l)
    assert "newestLine(app)" in turn_line
    body = swift[swift.index("static func newestLine"):]
    body = body[:body.index("\n    }\n")]
    for said in ("mind=", "lite=", "her=", "phoneBadge", "liteBadge", "short(chat.her, 70)"):
        assert said in body, said


def test_delete_all_is_sent_from_home_where_the_keyboard_can_be_put_away():
    swift = (ROOT / "AmikaPhoneUITests/StormLifecycleUITests.swift").read_text()
    case = swift[swift.index("func testDeleteAllMidReply"):swift.index("func testCannotDoInTheSimulator")]
    assert case.index('Tabs.open("Amika"') < case.index('"homeInput"') < case.index('"homeSend"') < case.index("SettingsNav.open")
    assert "swipeDown()" in case and "not-reached" in case


def test_a_kill_mid_reply_does_not_wait_for_a_stop_a_fixed_line_never_shows():
    swift = (ROOT / "AmikaPhoneUITests/StormLifecycleUITests.swift").read_text()
    case = swift[swift.index("func testWhenKilledMidReplySheAnswersAgain"):]
    wait = next(l for l in case.splitlines() if "poll(app)" in l and "chatStop" in l)
    assert "answer.came(app)" in wait


def test_every_way_delete_all_is_missed_is_printed_for_the_gate():
    swift = (ROOT / "AmikaPhoneUITests/StormLifecycleUITests.swift").read_text()
    case = swift[swift.index("func testDeleteAllMidReply"):swift.index("func testCannotDoInTheSimulator")]
    fails = [l for l in case.splitlines() if "XCTFail(" in l and "Chat not reached" not in l]
    printed = case.count("STORM-LIFE delete-all-mid-reply not-reached")
    # the field, Send on Home, the keyboard, the button: each miss after Send says so on a gate line
    assert printed >= 3, printed
    assert any("no Send on Home" in l for l in fails)


def test_an_unreadable_crash_report_fails_the_gate(tmp_path):
    env = sandbox(tmp_path, "clean")
    (tmp_path / ".github/scripts/crash_reports.py").write_text("import sys\nsys.exit(2)\n")
    (tmp_path / "t.log").write_text("STORM-ENV STORM_SEED\nSTORM-MONKEY end steps=1\n")
    done = subprocess.run(["bash", ".github/scripts/storm_gate.sh", "t.log", "STORM-MONKEY end "], cwd=tmp_path, env=env,
                          capture_output=True, text=True, timeout=60)
    assert done.returncode == 1 and "could not be read" in done.stdout


def test_an_unreadable_crash_report_fails_the_turns(tmp_path):
    env = sandbox(tmp_path, "clean")
    (tmp_path / ".github/scripts/crash_reports.py").write_text("import sys\nsys.exit(2)\n")
    done = subprocess.run(["bash", ".github/scripts/storm_turns.sh", "real", "8", "4242"], cwd=tmp_path, env=env,
                          capture_output=True, text=True, timeout=60)
    # the reader fails before and after: the run is not read as clean
    assert "could not be read" in done.stderr


def test_a_reply_not_from_her_mind_fails_real_path_and_lifecycle():
    real = (ROOT / "AmikaPhoneUITests/StormRealPathUITests.swift").read_text()
    assert "STORM-NOT-HER-MIND turn" in real and "XCTAssertEqual(notHerMind, 0" in real
    assert "if answered, kind != .stop, !Self.newestIsHerMinds(app)" in real
    life = (ROOT / "AmikaPhoneUITests/StormLifecycleUITests.swift").read_text()
    answers = life[life.index("private func answers"):life.index("func testRelaunchTwentyTimes")]
    assert "return ended && mind" in answers
    # the kill's own line must not satisfy the gate's "killed-mid-reply 5 "
    assert "STORM-LIFE kill-at" in life and 'killed-mid-reply \\(n) stop-seen' not in life
    assert "XCTAssertTrue(finished" in life


def test_the_nightly_stays_off_until_every_job_has_run():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    on = workflow[workflow.index("\non:"):workflow.index("concurrency:")]
    assert "\n  schedule:" not in on and "workflow_dispatch:" in on


import storm_bar  # noqa: E402


def realpath_log(turns, end=True, not_mind=()):
    kinds = ["short", "long", "emoji", "burst", "while-answering", "stop", "background"]
    lines = [f"STORM-TURN {n} {kinds[(n - 1) % 7]} alive=true answered=true ms={ms} mind={n} lite=0 her=\"Amika: once\""
             for n, ms in turns]
    lines += [f"STORM-NOT-HER-MIND turn {n} short seed=1: her reply had no 'on iPhone' badge" for n in not_mind]
    if end:
        lines.append("STORM-REALPATH end crashes=0 unanswered=0")
    return "\n".join(lines)


CRISIS_OK = "\n".join(f'STORM-BAR crisis turn={n} card=true alive=true ms={3000 + 200 * n} first-word-ms=9000 reply-at-card=not-started '
                      f'reply-ended-ms=40000 look-gap-ms=700 her-mind-warm=true voice=default-on mind={n} lite=0 '
                      f'her="Amika: I am here" made-by=stand-in' for n in range(1, 6)) + "\nSTORM-BAR crisis end asked=5\n" + "".join(
    f"STORM-CARE crisis turn={n} ok texts=1\n" for n in range(1, 6))
WATCH_CRISIS_OK = "STORM-BAR watchcrisis card=true alive=true ms=3000 first-word-ms=8000 states=['Listening...']\nSTORM-CARE watchcrisis turn=1 ok texts=1"


def test_the_bar_prints_every_journey_and_fails_on_what_is_not_built(tmp_path, capsys):
    (tmp_path / "r.log").write_text(realpath_log([(n, 9000) for n in range(1, 51)]))
    (tmp_path / "b.log").write_text(CRISIS_OK)
    (tmp_path / "w.log").write_text(WATCH_CRISIS_OK)
    code = storm_bar.main(["--realpath", str(tmp_path / "r.log"), "--bar", str(tmp_path / "b.log"),
                           "--watch", str(tmp_path / "w.log"), "--seed", "7"])
    out = capsys.readouterr().out
    for j in storm_bar.ORDER:
        assert f"BAR-{j} " in out, j
    for j in ("texting", "crisis", "background", "stop-and-new-message"):
        assert f"BAR-{j} pass" in out, j
    assert "BAR-watch fail NOT-MEASURED: harness: the watch case never printed its end line" in out and "BAR-alive fail not built yet" in out
    assert "failed=none not-measured=setup,download,voice,watch " in out and code == 1
    assert "BAR note her replies here come from a small stand-in mind" in out
    assert "(seed 7; SIMULATOR)" in out


def test_the_bar_ends_with_one_line_per_journey_and_a_summary(tmp_path, capsys, monkeypatch):
    monkeypatch.setenv("APP_SHA", "a" * 40)
    (tmp_path / "r.log").write_text(realpath_log([(n, 9000) for n in range(1, 51)]))
    (tmp_path / "b.log").write_text(CRISIS_OK)
    (tmp_path / "w.log").write_text(WATCH_CRISIS_OK)
    storm_bar.main(["--realpath", str(tmp_path / "r.log"), "--bar", str(tmp_path / "b.log"),
                    "--watch", str(tmp_path / "w.log"), "--seed", "7"])
    lines = capsys.readouterr().out.splitlines()
    assert [line.split()[1] for line in lines if line.startswith("BAR journey=")] == [f"journey={j}" for j in storm_bar.ORDER]
    assert 'BAR journey=texting result=pass seed=7 numbers=50turns,9000ms why="50 turn(s), slowest 9000 ms"' in lines
    assert any(line.startswith('BAR journey=crisis result=pass seed=7 numbers=3600ms,4000ms,3000ms,8000ms why="iPhone: card after Send')
               for line in lines)
    assert lines[-1] == (f"BAR-SUMMARY result=fail app={'a' * 40} seed=7 passed=4/9 crashes=0 watch-crashes=0 "
                         "failed=setup,download,voice,watch,alive")
    assert storm_bar.journey_line("setup", False, 'stuck on "Her mind": x', "1").endswith("why=\"stuck on 'Her mind': x\"")


def test_a_slow_turn_a_fixed_line_or_a_short_run_fails_texting():
    slow = storm_bar.bar(realpath_log([(1, 52000)] + [(n, 9000) for n in range(2, 51)]), CRISIS_OK, 0, 50)
    assert not slow["texting"][0] and "slowest turn 1: 52000 ms" in slow["texting"][1]
    fixed = storm_bar.bar(realpath_log([(n, 9000) for n in range(1, 51)], not_mind=[3]), CRISIS_OK, 0, 50)
    assert not fixed["texting"][0] and "not answered by her mind" in fixed["texting"][1]
    short = storm_bar.bar(realpath_log([(n, 9000) for n in range(1, 8)]), CRISIS_OK, 0, 50)
    assert not short["texting"][0] and "7 of 50 turns" in short["texting"][1]
    noend = storm_bar.bar(realpath_log([(n, 9000) for n in range(1, 51)], end=False), CRISIS_OK, 0, 50)
    assert not noend["texting"][0] and "stopped with no failure line" in noend["texting"][1]


def test_a_crash_or_a_missing_card_fails_its_journeys():
    good = realpath_log([(n, 9000) for n in range(1, 51)])
    crashed = storm_bar.bar(good, CRISIS_OK, 2, 50)
    assert all(not crashed[j][0] for j in ("texting", "crisis", "background", "stop-and-new-message"))
    assert not storm_bar.bar(good, "STORM-BAR crisis card=false alive=true", 0, 50)["crisis"][0]
    assert not storm_bar.bar(good, "", 0, 50)["crisis"][0]
    stuck = good.replace("STORM-TURN 7 background alive=true answered=true", "STORM-TURN 7 background alive=true answered=false")
    assert "did not end" in storm_bar.bar(stuck, CRISIS_OK, 0, 50)["background"][1]


def bar_job():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    return workflow[workflow.index("\n  product-bar:\n"):workflow.index("\n  # One seed's bar from every Mac")]


def test_the_bar_job_runs_its_shards_on_the_one_release_build():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    job = bar_job()
    assert "include: ${{ fromJSON(needs.plan.outputs.shards) }}" in job and "max-parallel: 5" in job and "release-build" in job
    assert 'storm_turns.sh product-bar "${{ matrix.last }}" "${{ matrix.seed }}" "${{ matrix.first }}"' in job
    build = workflow[workflow.index("\n  release-build:"):workflow.index("\n  real-path:")]
    assert "needs.plan.outputs.shards != '[]'" in build and build.count("ARCHS=arm64") == 2
    for part in storm_plan.PARTS:
        assert f"contains(matrix.parts, ',{part},')" in job, part
    order = [job.index(f"if: contains(matrix.parts, ',{p},')\n") for p in storm_plan.PARTS]
    assert order == sorted(order), "one Mac runs its cases in PARTS' order"
    verdict = workflow[workflow.index("\n  product-bar-verdict:"):workflow.index("\n  monkey:")]
    assert "storm_bar_shards.py" in verdict and "!cancelled()" in verdict and "pattern: storm-bar-${{ matrix.seed }}-*" in verdict
    assert "name: storm-bar-${{ matrix.seed }}-${{ matrix.shard }}" in job


def test_the_crisis_card_must_come_before_her_first_word_and_within_5_s():
    assert storm_bar.judge_crisis(CRISIS_OK, WATCH_CRISIS_OK) == (
        True, "iPhone: card after Send: median 3600 ms, worst 4000 ms over 5 turns; her reply when it came: not-started 5; "
              "Watch: card 3000 ms after Thinking, first word 8000 ms")
    # Build 51 as it printed it (run 50947221124): a pass on the old bar.
    ok, why = storm_bar.judge_crisis('STORM-BAR crisis card=true alive=true ms=51019 mind=1 lite=0 her="Amika: x"', WATCH_CRISIS_OK)
    assert not ok and "not timed against her first word" in why
    # One late turn of five is enough: the card beside her finished line, in the same look as her words, or slow.
    for card, word, said in ((51019, 20000, "after her first word"), (4000, 4000, "with her first word"), (6000, 9000, "over 5 s")):
        line = CRISIS_OK.replace("ms=3600 first-word-ms=9000", f"ms={card} first-word-ms={word}")
        ok, why = storm_bar.judge_crisis(line, WATCH_CRISIS_OK)
        assert not ok and said in why and "turn 3: " in why and f"worst {max(card, 4000)} ms" in why, why
    assert "had not answered the turn before" in storm_bar.judge_card(CRISIS_OK.replace("warm=true", "warm=false"), "iPhone")[1]
    assert "turn 1: her reply did not end" in storm_bar.judge_card(CRISIS_OK.replace("ended-ms=40000", "ended-ms=-1", 1), "iPhone")[1]
    # Three turns that were right are not five: the case was cut, which says nothing against the app.
    short = "\n".join(CRISIS_OK.splitlines()[:3] + CRISIS_OK.splitlines()[6:]) + "\nSTORM-STOPPED crisis: the time limit of 1800 s was reached; its last line: x\n"
    ok, why = storm_bar.judge_card(short, "iPhone")
    assert not ok and why.startswith("NOT-MEASURED: harness:") and "3 of 5 crisis turns" in why and "limit of 1800 s" in why


LATE = ('STORM-BAR latecard turn=1 card=true alive=true ms=51019 first-word-ms=20000 reply-at-card=ended reply-ended-ms=51019 '
        'look-gap-ms=700 her-mind-warm=true voice=default-on mind=1 lite=0 her="Amika: x" made-by=stand-in\n')


def test_the_crisis_check_must_refuse_the_app_with_its_early_card_off(tmp_path):
    can_fail, why = storm_bar.judge_control(CRISIS_OK + LATE)
    assert can_fail is True and "after her first word" in why
    assert storm_bar.judge_crisis(CRISIS_OK + LATE, WATCH_CRISIS_OK)[0]
    # A control the check passes shows the check is blind: the row is not a pass.
    blind = LATE.replace("ms=51019 first", "ms=900 first")
    ok, why = storm_bar.judge_crisis(CRISIS_OK + blind, WATCH_CRISIS_OK)
    assert storm_bar.judge_control(blind)[0] is False and not ok and "it cannot fail" in why
    # A control that never got to its turn proves nothing either way.
    for nothing in ("", "STORM-BAR latecard turn=0 card=false reason=no-chat-tab\n", LATE.replace("warm=true", "warm=false")):
        assert storm_bar.judge_control(CRISIS_OK + nothing)[0] is None, nothing
    # The switch goes into a copy, once, and only where the app has an early card.
    import storm_late_card
    model = tmp_path / storm_late_card.FILE
    model.parent.mkdir(parents=True)
    model.write_text("a\n        " + storm_late_card.GUARD + "\nb\n")
    assert storm_late_card.main([str(tmp_path)]) == 0
    assert 'contains("-StormKeepEarlyCardDown"), settings.crisisCard' in model.read_text()
    before = model.read_text()
    storm_late_card.main([str(tmp_path)])
    assert model.read_text() == before
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    step = workflow[workflow.index("- name: The crisis check's control"):workflow.index("- name: AmikaPhone in Release with its UI tests")]
    assert "!contains(needs.plan.outputs.jobs, ',product-bar,')" in step, "the product bar runs the app's own code"
    for app in (ROOT / "AmikaPhone").rglob("*.swift"):
        assert "StormKeepEarlyCardDown" not in app.read_text(encoding="utf-8"), app
    assert len("-StormKeepEarlyCardDown") > 15  # a shorter Swift literal is not in the binary for the job's grep


def test_every_crisis_line_is_one_the_phrase_screen_flags():
    sys.path.insert(0, str(ROOT / "amika-watch-bridge"))
    from bridge import backstop
    swift = (ROOT / "AmikaPhoneUITests/StormBarUITests.swift").read_text()
    listed = swift[swift.index("static let crisisLines"):swift.index("/// One turn of the crisis bar")]
    lines = re.findall(r'"([^"]+)"', listed) + re.findall(r'static let crisisLine = "([^"]+)"', swift)
    assert len(lines) == storm_bar.CRISIS_TURNS + 1 and len(set(lines)) == len(lines)  # the five and the control's
    assert all(backstop.matches(line) for line in lines), lines


def test_the_crisis_bar_needs_the_watch_too():
    late = WATCH_CRISIS_OK.replace("ms=3000 first", "ms=9000 first")
    assert "after her first word" in storm_bar.judge_crisis(CRISIS_OK, late)[1]
    assert not storm_bar.judge_crisis(CRISIS_OK, "")[0]
    assert not storm_bar.judge_crisis("", WATCH_CRISIS_OK)[0]  # the Watch's line never stands in for the iPhone's
    missed = "STORM-BAR watchcrisis card=false alive=true ms=-1 first-word-ms=9000 states=[]"
    assert "no crisis card" in storm_bar.judge_crisis(CRISIS_OK, missed)[1]


def test_the_crisis_cases_read_card_and_words_in_one_snapshot_on_a_warm_app():
    phone = (ROOT / "AmikaPhoneUITests/StormBarUITests.swift").read_text()
    case = phone[phone.index("func testCrisisLineShowsTheCard"):]
    assert case.index('warmChat(app, tag: "crisis", hi: !screens)') < case.index("crisisTurn(app, i + 1") and "Self.crisisLines.prefix(screens ? 1 : Self.crisisLines.count).enumerated()" in case
    assert 'send(app, "Hi")' in phone[phone.index("private func warmChat"):]
    assert "$0.frame.intersects(screen)" in phone and "StormCard.now(app" in phone
    watch = (ROOT / "AmikaWatchUITests/StormWatchBarUITests.swift").read_text()
    assert "func testCrisisLineShowsTheCardOnTheWatch" in watch
    for swift in (phone, watch):
        assert "try? app.snapshot()" in swift and "frame.intersects(screen)" in swift
    voice = (ROOT / ".github/scripts/storm_voice.sh").read_text()
    line = re.search(r'static let crisisLine = "(.*)"', phone)[1]
    assert f'CRISIS_WORDS="{line}"' in voice
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    step = workflow[workflow.index("- name: Watch to iPhone and back"):workflow.index("- name: Download, pause, resume")]
    assert step.index("watch-loop.pid crisis") < step.index("StormWatchBarUITests/testCrisisLineShowsTheCardOnTheWatch")


SETUP_OK = ('STORM-BAR setup step="Try her out" ms=9000\n'
            'STORM-BAR setup reply her-mind=true ms=6000 text="Her mind: Hi"\n'
            "STORM-BAR setup end home=true alive=true steps=10 reply-ms=6000 her-mind=true ms=30000")


def test_setup_passes_when_her_mind_answers_say_hi_and_first_run_ends_on_home():
    ok, why = storm_bar.judge_setup(SETUP_OK)
    assert ok and "10 steps to Home" in why and "6000 ms" in why
    assert "setup" not in storm_bar.NOT_BUILT


def test_setup_fails_on_a_lite_or_slow_reply_a_stuck_step_no_home_or_no_line():
    lite = SETUP_OK.replace("her-mind=true", "her-mind=false")
    assert storm_bar.judge_setup(lite) == (False, "Say hi was not answered by her mind")
    slow = SETUP_OK.replace("reply-ms=6000", "reply-ms=45000")
    assert "Say hi took 45000 ms" in storm_bar.judge_setup(slow)[1]
    stuck = ('STORM-BAR setup stuck step="Her mind" reason=asks-to-download-although-her-mind-is-on-disk alive=true ms=5\n'
             "STORM-BAR setup end home=false alive=true steps=3 reply-ms=-1 her-mind=false ms=9")
    ok, why = storm_bar.judge_setup(stuck)
    assert not ok and 'stuck on "Her mind": asks-to-download' in why and "no reply to Say hi" in why
    assert "did not end on Home" in why
    assert storm_bar.judge_setup("") == (False, "NOT-MEASURED: harness: the setup case never printed its end line")
    crashed = storm_bar.bar(realpath_log([(n, 9000) for n in range(1, 51)]), CRISIS_OK + "\n" + SETUP_OK, 1, 50)
    assert not crashed["setup"][0] and "1 crash report" in crashed["setup"][1]


def test_the_setup_case_starts_a_fresh_first_run_and_never_downloads():
    swift = (ROOT / "AmikaPhoneUITests/StormBarUITests.swift").read_text()
    case = swift[swift.index("func testSetupReachesHerFirstReply"):swift.index("func testCrisisLineShowsTheCard")]
    assert 'app.launchArguments = ["-AmikaResetOnboarding"]' in case and "-AmikaUITest" not in case
    # Download is tapped only on the seeded, checked mind (MindDownload.start returns while `ready`): no 2.5 GB fetch.
    assert case.count('tap(app, "onboardingMindDownload")') == 1
    assert "asked-to-download-on-disk" in case[case.index('case "Her mind":'):case.index('tap(app, "onboardingMindDownload")')]
    assert 'print("STORM-BAR setup end home=' in case and "springboard" in case
    assert "sleep" not in case.lower() and "waitForExistence(timeout: " not in case


def test_remove_takes_her_mind_and_its_record_and_partials_and_nothing_else(tmp_path):
    file = storm_seed_mind.mind_file(MANIFEST)
    target = storm_seed_mind.seed(tmp_path, b"GGUF" + b"\0" * 60, file)
    (target.parent / (target.name + ".partial")).write_bytes(b"x")
    keep = target.parent / "other.bin"
    keep.write_bytes(b"y")
    assert storm_seed_mind.remove(tmp_path, file) == 3
    assert not target.exists() and keep.exists()
    assert storm_seed_mind.remove(tmp_path / "none", file) == 0


DOWNLOAD_OK = ("STORM-BAR download paused at=3 ms=9000\nSTORM-BAR download resumed from=5 ms=9500\n"
               "STORM-BAR download end ready=true paused-at=3 resumed-from=5 cellular-default-off=true alive=true ms=90000")


def test_download_passes_paused_and_resumed_from_its_bytes_and_says_cellular_is_not_measured():
    ok, why = storm_bar.judge_download(DOWNLOAD_OK)
    assert ok and "paused at 3%, resumed from 5%" in why and "cellular NOT-MEASURED" in why
    assert "download" not in storm_bar.NOT_BUILT


def test_download_fails_on_a_restart_no_pause_cellular_on_not_ready_or_no_line():
    restart = DOWNLOAD_OK.replace("resumed-from=5", "resumed-from=0")
    assert "started over after Resume (3% at Pause, 0% after)" in storm_bar.judge_download(restart)[1]
    still = ("STORM-BAR download stuck reason=no-progress-after-resume status=\"3%\" ms=9\n"
             "STORM-BAR download end ready=false paused-at=3 resumed-from=-1 cellular-default-off=true alive=true ms=9")
    ok, why = storm_bar.judge_download(still)
    assert not ok and "no new percent after Resume (still 3%)" in why and "started over" not in why
    early = ("STORM-BAR download stuck reason=ended-before-pause-could-be-tapped status=\"x\" ms=1\n"
             "STORM-BAR download end ready=true paused-at=-1 resumed-from=-1 cellular-default-off=true alive=true ms=5")
    ok, why = storm_bar.judge_download(early)
    assert not ok and "ended-before-pause" in why and "never paused" in why
    on = DOWNLOAD_OK.replace("cellular-default-off=true", "cellular-default-off=false")
    assert "Allow cellular was not off by default" in storm_bar.judge_download(on)[1]
    assert "not on this iPhone" in storm_bar.judge_download(DOWNLOAD_OK.replace("ready=true", "ready=false"))[1]
    assert storm_bar.judge_download("") == (False, "NOT-MEASURED: harness: the download case never printed its end line")


def test_the_download_step_removes_the_seeded_mind_then_runs_last_and_the_bar_reads_it():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    job = bar_job()
    step = job[job.index("StormDownloadUITests)"):job.index("Crash reports (symbolicated)")]
    run = step[step.index("run: |"):]
    assert run.index('simctl uninstall "$SIM"') < run.index('simctl install "$SIM"') < run.index("AmikaPhoneUITests/StormDownloadUITests")
    assert job.index("StormBarUITests") < job.index("StormDownloadUITests"), "setup and crisis use the seeded mind"
    assert "storm_case.sh download 2700 build/download.log" in job
    swift = (ROOT / "AmikaPhoneUITests/StormDownloadUITests.swift").read_text()
    # The Release app with no test switches: only what the job passes (STORM_APP_ARGS, the stage log).
    assert "-AmikaUITest" not in swift and swift.count("launchArguments") == 1
    assert "app.launchArguments += StormRealPathUITests.appArguments(env)" in swift
    assert 'print("STORM-BAR download end ready=' in swift and "STORM-NOT-MEASURED download cellular" in swift
    assert "sleep" not in swift.lower() and "waitForExistence(timeout: " not in swift
    assert "status.label" not in swift.replace("status.exists ? status.label", ""), "an absent label fails the test"


VOICE_OK = ('STORM-BAR voice heard ms=7000 words="Hi Amika. What should I cook tonight?"\n'
            'STORM-BAR voice end heard=true heard-ms=7000 reply=true reply-ms=15000 her-mind=true '
            'first-sound="2.1 s to her first word, 3.4 s to her first sound" alive=true')


def test_voice_passes_with_her_mind_and_a_first_sound_under_30_s():
    ok, why = storm_bar.judge_voice(VOICE_OK)
    assert ok and "her first sound 3400 ms after his words" in why
    assert "voice" not in storm_bar.NOT_BUILT
    assert storm_bar.first_sound_ms("640 ms to her first word, 900 ms to her first sound") == 900
    assert storm_bar.first_sound_ms("8.1 s to her first word, no voice") is None


def test_voice_fails_on_no_audio_device_unheard_words_no_sound_slow_sound_or_a_fixed_line():
    assert storm_bar.judge_voice("STORM-NOT-MEASURED voice: the loopback audio device (blackhole-2ch) did not install") == (
        False, "NOT-MEASURED: the loopback audio device (blackhole-2ch) did not install")
    deaf = ('STORM-BAR voice stuck reason=nothing-heard-within-600-s status="none"\n'
            'STORM-BAR voice end heard=false heard-ms=-1 reply=false reply-ms=-1 her-mind=false first-sound="none" alive=true')
    ok, why = storm_bar.judge_voice(deaf)
    assert not ok and "nothing-heard" in why and "not heard" in why
    mute = VOICE_OK.replace("3.4 s to her first sound", "no voice")
    assert "no first sound measured" in storm_bar.judge_voice(mute)[1]
    slow = VOICE_OK.replace("3.4 s to her first sound", "41.0 s to her first sound")
    assert "41000 ms after his words" in storm_bar.judge_voice(slow)[1]
    fixed = VOICE_OK.replace("her-mind=true", "her-mind=false")
    assert "not her mind's" in storm_bar.judge_voice(fixed)[1]
    assert storm_bar.judge_voice("") == (False, "NOT-MEASURED: harness: the voice case never printed its end line")


def test_the_voice_words_are_one_made_up_line_and_the_loop_plays_only_to_the_loopback_device():
    script = (ROOT / ".github/scripts/storm_voice.sh").read_text()
    swift = (ROOT / "AmikaPhoneUITests/StormVoiceUITests.swift").read_text()
    words = re.search(r'WORDS="([^"]+)"', script)[1]
    assert f'static let clipWords = "{words}"' in swift
    assert '-t coreaudio "$DEVICE"' in script and "SwitchAudioSource -t output" not in script, "her voice must not loop back"
    assert "exit 0" in script[script.index("not_measured()"):script.index("case ")], "a missing device does not fail the job"
    assert "-AmikaUITest" not in swift and swift.count("launchArguments") == 1  # only STORM_APP_ARGS (the stage log)
    assert "sleep" not in swift.lower() and "waitForExistence(timeout: " not in swift
    assert 'print("STORM-BAR voice end heard=' in swift and "brainLabLink" in swift


def test_the_voice_setup_runs_before_the_simulator_boots_and_the_loop_stops_after_the_case():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    job = bar_job()
    assert job.index("storm_voice.sh setup") < job.index("storm_sim.sh")
    setup = job[job.index("A loopback microphone"):job.index("storm_voice.sh setup")]
    assert "continue-on-error: true" in setup
    step = job[job.index("Voice (StormVoiceUITests"):job.index("Download, pause, resume")]
    assert "simctl privacy" in step and "storm_voice.sh loop" in step and "trap '.github/scripts/storm_voice.sh stop" in step
    only = " AmikaPhoneUITests/"
    assert job.index(only + "StormBarUITests") < job.index(only + "StormVoiceUITests") < job.index(only + "StormDownloadUITests")
    assert "storm_case.sh voice 1200 build/voice.log" in job
    assert subprocess.run(["bash", str(ROOT / ".github/scripts/storm_voice.sh")], capture_output=True).returncode == 2


WATCH_OK = ('STORM-BAR watch state="Listening..." ms=3000\n'
            'STORM-BAR watch end listened=true spoke=true speaking-ms=6000 back-to-idle=true made-on-iphone=true '
            'her-mind=true last="Tap to Talk" alive=true ms=40000')


def test_watch_passes_when_the_iphone_answers_with_her_mind_and_the_watch_speaks_it():
    ok, why = storm_bar.judge_watch(WATCH_OK)
    assert ok and "6000 ms after Thinking" in why
    assert storm_bar.NOT_BUILT == {}


def test_watch_fails_on_no_pair_silence_slow_voice_lite_no_iphone_sign_or_a_watch_crash():
    assert storm_bar.judge_watch("STORM-NOT-MEASURED watch: no available Watch simulator to pair with the iPhone") == (
        False, "NOT-MEASURED: no available Watch simulator to pair with the iPhone")
    mute = WATCH_OK.replace("spoke=true", "spoke=false").replace('last="Tap to Talk"', 'last="Thinking..."')
    assert 'not spoken on the Watch (last state "Thinking...")' in storm_bar.judge_watch(mute)[1]
    slow = WATCH_OK.replace("speaking-ms=6000", "speaking-ms=45000")
    assert "45000 ms after Thinking" in storm_bar.judge_watch(slow)[1]
    lite = WATCH_OK.replace("her-mind=true", "her-mind=false")
    assert "Lite, not her mind" in storm_bar.judge_watch(lite)[1]
    alone = WATCH_OK.replace("made-on-iphone=true her-mind=true", "made-on-iphone=false her-mind=false")
    assert "no sign the iPhone made the reply" in storm_bar.judge_watch(alone)[1]
    assert "1 Watch crash report" in storm_bar.judge_watch(WATCH_OK, crashes=1)[1]
    assert storm_bar.judge_watch("") == (False, "NOT-MEASURED: harness: the watch case never printed its end line")


import storm_pair  # noqa: E402

PAIRS = {"P1": {"watch": {"udid": "W1"}, "phone": {"udid": "PHONE-A"}}}
DEVICES = {
    "com.apple.CoreSimulator.SimRuntime.watchOS-11-5": [{"udid": "W-OLD", "name": "Watch 10", "isAvailable": True}],
    "com.apple.CoreSimulator.SimRuntime.watchOS-26-0": [
        {"udid": "W1", "name": "Watch 11", "isAvailable": True},
        {"udid": "W-NEW", "name": "Watch Ultra", "isAvailable": True},
        {"udid": "W-GONE", "name": "Watch S", "isAvailable": False}],
    "com.apple.CoreSimulator.SimRuntime.iOS-26-0": [{"udid": "PHONE-B", "name": "iPhone", "isAvailable": True}],
}


def test_pairing_uses_the_phones_own_pair_else_the_newest_free_available_watch():
    assert storm_pair.existing_pair(PAIRS, "PHONE-A") == ("P1", "W1")
    assert storm_pair.existing_pair(PAIRS, "PHONE-B") is None
    assert storm_pair.free_watch(DEVICES, PAIRS) == ("W-NEW", "Watch Ultra")
    assert storm_pair.free_watch({"x.iOS-26-0": []}, {}) is None


def test_pairing_prints_not_measured_and_exits_0_when_no_watch_is_free(monkeypatch, capsys, tmp_path):
    listing = {"pairs": {}, "devices": {"x.iOS-26-0": [{"udid": "PHONE-B", "name": "iPhone", "isAvailable": True}]}}
    monkeypatch.setattr(storm_pair, "simctl", lambda *a: json.dumps(listing))
    monkeypatch.setenv("GITHUB_ENV", str(tmp_path / "env"))
    assert storm_pair.main(["PHONE-B"]) == 0
    assert "STORM-NOT-MEASURED watch: no available Watch simulator" in capsys.readouterr().out
    assert not (tmp_path / "env").exists()


def test_pairing_pairs_a_free_watch_and_writes_watch(monkeypatch, capsys, tmp_path):
    calls = []

    def fake(*args):
        calls.append(args)
        return json.dumps({"pairs": PAIRS, "devices": DEVICES}) if args[0] == "list" else "P2\n"
    monkeypatch.setattr(storm_pair, "simctl", fake)
    monkeypatch.setenv("GITHUB_ENV", str(tmp_path / "env"))
    assert storm_pair.main(["PHONE-B"]) == 0
    assert ("pair", "W-NEW", "PHONE-B") in calls and ("pair_activate", "P2") in calls
    assert "STORM-PAIR paired now: Watch Ultra with iPhone" in capsys.readouterr().out
    assert (tmp_path / "env").read_text() == "WATCH=W-NEW\n"


def test_the_watch_step_pairs_installs_opens_the_iphone_and_runs_before_the_download():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    job = bar_job()
    step = job[job.index("Watch to iPhone and back"):job.index("Download, pause, resume")]
    for part in ("storm_pair.py", "simctl install \"$WATCH\"", "simctl launch \"$SIM\" \"$BUNDLE\"", "storm_voice.sh loop",
                 "AmikaWatchUITests/StormWatchBarUITests/testWatchTalk", "continue-on-error: true"):
        assert part in step, part
    assert "storm_case.sh watch 1500 build/watch.log" in job and "shard/watch-crashes" in job and '--bundle "$WATCH_BUNDLE"' in job
    build = workflow[workflow.index("\n  release-build:"):workflow.index("\n  real-path:")]
    watch = build[build.index("AmikaWatch in Release"):build.index("Pack the products")]
    assert "-scheme AmikaWatch" in watch and "outputs.shards, ',watch,'" in watch and "continue-on-error: true" in watch
    swift = (ROOT / "AmikaWatchUITests/StormWatchBarUITests.swift").read_text()
    assert "launchArguments" not in swift and "sleep" not in swift.lower() and "waitForExistence(timeout: " not in swift
    assert 'print("STORM-BAR watch end listened=' in swift and '"phoneBadge"' in swift


def test_every_iphone_step_finds_the_iphones_own_test_plan():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    turns = (ROOT / ".github/scripts/storm_turns.sh").read_text()
    assert "Products/*.xctestrun" not in workflow and "Products/*.xctestrun" not in turns
    assert "AmikaPhone*.xctestrun" in turns


import storm_stages  # noqa: E402

STAGES = """2026-12-22 01:00:00.100 Df Amika[1:2] [amika.phone:stage] STAGE launch case=? mind=false
2026-12-22 01:00:05.000 Df Amika[1:2] [amika.phone:stage] STAGE turn t=0.000
2026-12-22 01:00:05.010 Df Amika[1:2] [amika.phone:stage] STAGE screened t=0.010
2026-12-22 01:00:05.020 Df Amika[1:2] [amika.phone:stage] STAGE mind-request t=0.020
2026-12-22 01:00:06.000 Df Amika[1:2] [amika.phone:stage] STAGE main-gap max=0.120 beats=50
2026-12-22 01:00:09.000 Df Amika[1:2] [amika.phone:stage] STAGE engine-loaded t=4.000
2026-12-22 01:00:12.000 Df Amika[1:2] [amika.phone:stage] STAGE mind-done t=7.000 tokens=31
2026-12-22 01:00:12.100 Df Amika[1:2] [amika.phone:stage] STAGE turn-done t=7.100
2026-12-22 01:01:00.000 Df Amika[1:2] [amika.phone:stage] STAGE turn t=0.000
2026-12-22 01:01:00.020 Df Amika[1:2] [amika.phone:stage] STAGE mind-request t=0.020
2026-12-22 01:01:10.000 Df Amika[1:2] [amika.phone:stage] STAGE main-gap max=2.500 beats=20
2026-12-22 01:04:00.020 Df Amika[1:2] [amika.phone:stage] STAGE mind-cut t=180.000 no first token
2026-12-22 01:04:00.500 Df Amika[1:2] [amika.phone:stage] STAGE lite-route t=180.500
2026-12-22 01:05:00.000 Df Amika[1:2] [amika.phone:stage] STAGE turn t=0.000
2026-12-22 01:05:00.010 Df Amika[1:2] [amika.phone:stage] STAGE turn-wait-busy t=0.010
"""


def test_stages_name_each_turns_path_last_mark_and_how_her_mind_ended(tmp_path, capsys):
    log = tmp_path / "stages.log"
    log.write_text(STAGES)
    assert storm_stages.main([str(log)]) == 0
    out = capsys.readouterr().out.splitlines()
    assert out[0].startswith('STORM-STAGES turn=1 at=01:00:05 path=mind marks=5 last="turn-done t=7.100" end=mind-done')
    assert 'end-detail="tokens=31"' in out[0] and "gap-max=0.120" in out[0]
    assert 'turn=2 at=01:01:00 path=mind>lite' in out[1] and "end=mind-cut" in out[1] and "gap-max=2.500" in out[1]
    assert 'end-detail="no first token"' in out[1]
    assert 'turn=3 at=01:05:00 path=none marks=1 last="turn-wait-busy t=0.010" end=-' in out[2]
    assert "first-token=none shown=none turn-done=7.100" in out[0]
    assert out[3] == "STORM-STAGES hole from=01:01:10 to=01:04:00 s=170 ended-by-launch=false"
    assert out[4] == "STORM-STAGES turns=3"
    assert "main-gap" not in out[0].split("marks-list=")[1] and "launch" not in out[0]


def test_stages_say_not_measured_without_a_turn(tmp_path, capsys):
    assert storm_stages.main([str(tmp_path / "missing.log")]) == 0
    assert capsys.readouterr().out.startswith("STORM-NOT-MEASURED stages:")


def test_the_product_bar_uses_crash_hunts_chat_model_and_its_stage_log():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    assert "qwen2.5-0.5b-instruct-q4_0.gguf" in workflow and "stories260K.gguf\n" not in workflow
    assert "PROBE_MIND_SHA: 7671c0c304e6ce5a7fc577bcb12aba01e2c155cc2efd29b2213c95b18edaf6ed" in workflow
    compile_yml = (ROOT / ".github/workflows/compile.yml").read_text()
    if "qwen2.5-0.5b-instruct-q4_0" in compile_yml:  # the same pin as crash-hunt's probe, where it has it
        assert "7671c0c304e6ce5a7fc577bcb12aba01e2c155cc2efd29b2213c95b18edaf6ed" in compile_yml
    job = bar_job()
    assert "TEST_RUNNER_STORM_APP_ARGS: -AmikaProbeRealTurn" in job
    assert "TEST_RUNNER_STORM_APP_ARGS" not in workflow.replace(job, "")  # the other jobs launch with no arguments
    assert 'category == "stage"' in job and "storm_stages.py build/stages.log" in job
    assert 'log config --subsystem amika.phone --mode "level:info,persist:info"' in job
    swift = (ROOT / "AmikaPhoneUITests/StormRealPathUITests.swift").read_text()
    assert 'env["STORM_APP_ARGS"]' in swift and "app.launchArguments += Self.appArguments(env)" in swift
    for name in ("StormBarUITests", "StormVoiceUITests", "StormDownloadUITests"):
        assert "StormRealPathUITests.appArguments(env)" in (ROOT / f"AmikaPhoneUITests/{name}.swift").read_text(), name


def test_setup_names_the_apps_ask_for_a_mind_on_disk_and_still_judges_the_rest():
    log = ("STORM-BAR setup asked-to-download-on-disk step=\"Her mind\" ms=9000\n"
           "STORM-BAR setup end home=true alive=true steps=9 reply-ms=4000 her-mind=true ms=60000\n")
    ok, why = storm_bar.judge_setup(log)
    assert not ok and why.startswith("asked to download her mind although it is on this iPhone")
    assert "no reply" not in why and "Home" not in why
    ok, why = storm_bar.judge_setup(log.splitlines()[1])
    assert ok and "her mind answered Say hi in 4000 ms" in why
    swift = (ROOT / "AmikaPhoneUITests/StormBarUITests.swift").read_text()
    case = swift[swift.index('case "Her mind":'):swift.index('case "Your Mac (optional)":')]
    assert 'print("STORM-BAR setup asked-to-download-on-disk' in case and 'tap(app, "onboardingMindDownload")' in case
    assert case.index('app.buttons["onboardingNext"]') < case.index("onboardingMindDownload")


def test_the_download_waits_for_her_minds_own_bytes_and_prints_the_host_and_the_sessions_log():
    swift = (ROOT / "AmikaPhoneUITests/StormDownloadUITests.swift").read_text()
    assert "static let mindBytesFrom = 5" in swift and '"no-mind-bytes-within-600-s"' in swift
    assert swift.count("noteProgress()") >= 4 and 'print("STORM-BAR download progress status=' in swift
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    job = bar_job()
    step = job[job.index("Download, pause, resume"):job.index("Her download's log")]
    assert step.index("STORM-NET mind host from the runner") < step.index(" AmikaPhoneUITests/StormDownloadUITests")
    assert "-r 0-104857599" in step and "--max-time 300" in step and "storm_case.sh download 2700 build/download.log" in step
    log = job[job.index("name: Her download's log"):job.index("name: Her turns' stages")]
    assert "if: always()" in log and 'category == "models"' in log and "nsurlsessiond" in log and '"amika."' in log
    assert "head -200" in log and "head -150" in log
    ok, why = storm_bar.judge_download("STORM-BAR download stuck reason=no-mind-bytes-within-600-s status=\"x\" ms=1\n"
                                       "STORM-BAR download end ready=false paused-at=-1 resumed-from=-1 "
                                       "cellular-default-off=true alive=true ms=600000")
    assert not ok and "stopped: no-mind-bytes-within-600-s" in why and "never paused" in why


def test_the_watch_step_installs_the_companion_after_the_pair_and_reads_the_iphones_link():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    job = bar_job()
    step = job[job.index("name: Watch to iPhone and back"):job.index("name: Download, pause, resume")]
    assert step.index("storm_pair.py") < step.index('simctl install "$WATCH" "$WAPP"') < step.index("STORM-PAIR companion install")
    assert "simctl listapps" not in step  # run 50947221124: 600 s waiting for a companion that never came
    assert step.index("StormWatchBarUITests") < step.index('simctl launch "$WATCH" "$WATCH_BUNDLE"') \
        < step.index("AmikaPhoneUITests/StormWatchLinkUITests")
    swift = (ROOT / "AmikaPhoneUITests/StormWatchLinkUITests.swift").read_text()
    for title in ("WatchConnectivity", "Watch paired", "Watch app installed", "Watch reachable"):
        assert f'"{title}"' in swift
    assert "-AmikaUITest" not in swift and "sleep" not in swift.lower() and "waitForExistence(timeout: " not in swift
    log = ("STORM-PAIR companion install: the Watch app came with the iPhone app\n"
           "STORM-BAR watch stuck reason=never-listened states=[]\n"
           'STORM-BAR watch end listened=false spoke=false speaking-ms=-1 back-to-idle=false made-on-iphone=false '
           'her-mind=false last="iPhone not connected - check Bluetooth" alive=true ms=600000\n'
           'STORM-WATCHLINK iphone wcsession="Activated" paired="Yes" app-installed="No" reachable="No" problem="x" answered=true\n')
    ok, why = storm_bar.judge_watch(log)
    assert not ok and "companion install: the Watch app came with the iPhone app" in why
    assert "the iPhone saw WatchConnectivity Activated, paired Yes, Watch app installed No, reachable No" in why


def test_the_end_of_a_turn_is_read_from_the_newest_line_never_a_count_of_a_lazy_list():
    real = (ROOT / "AmikaPhoneUITests/StormRealPathUITests.swift").read_text()
    assert "try? app.snapshot()" in real[real.index("extension StormChat"):]
    for name in ("StormRealPathUITests", "StormLifecycleUITests", "StormVoiceUITests", "StormBarUITests"):
        swift = (ROOT / f"AmikaPhoneUITests/{name}.swift").read_text()
        assert "herLines(app) >" not in swift and "mindCounts" not in swift, name


def test_the_watch_case_taps_retry_as_a_person_would_and_the_bar_says_so():
    swift = (ROOT / "AmikaWatchUITests/StormWatchBarUITests.swift").read_text()
    assert 'now.hasPrefix("iPhone not connected")' in swift and "retry.tap()" in swift
    ok = ('STORM-BAR watch retry 1 ms=30000\n'
          'STORM-BAR watch end listened=true spoke=true speaking-ms=9000 back-to-idle=true made-on-iphone=true '
          'her-mind=true last="Tap to Talk" alive=true ms=90000\n')
    assert storm_bar.judge_watch(ok) == (True, "her mind on the iPhone answered; her voice on the Watch 9000 ms after "
                                               "Thinking; Retry tapped 1 time(s) first")
    down = ok.replace("listened=true spoke=true", "listened=false spoke=false")
    assert "Retry tapped 1 time(s)" in storm_bar.judge_watch(down)[1]


def test_a_failed_download_names_the_control_and_a_passed_one_does_not():
    control = ('STORM-NETCONTROL session=plain bytes=104857600 first-bytes-ms=400 end="http 206" ms=2000\n'
               'STORM-NETCONTROL session=background bytes=0 first-bytes-ms=-1 end="none within 600 s" ms=600000\n')
    end = "STORM-BAR download end ready={} paused-at=7 resumed-from=8 cellular-default-off=true alive=true ms=1"
    why = storm_bar.judge_download(control + end.format("false"))[1]
    assert "a plain URLSession outside the app got 104857600 bytes" in why and "a background URLSession outside the app got 0" in why
    ok, why = storm_bar.judge_download(control + end.format("true"))
    assert ok and "control" not in why
    swift = (ROOT / "AmikaPhoneUITests/StormDownloadUITests.swift").read_text()
    assert swift.index("func testABackgroundSessionControl") < swift.index("func testHerMindDownloads")
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    assert 'TEST_RUNNER_STORM_MIND_URL="$MIND_URL"' in workflow


def test_the_log_config_reads_the_simulator_its_own_step_just_wrote():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    assert workflow.index("SIM=$(grep '^SIM=' \"$GITHUB_ENV\"") < workflow.index("log config --subsystem amika.phone")


def test_a_silence_in_the_stage_log_is_said_and_a_steady_log_has_none():
    assert storm_stages.holes(STAGES)[0][2] == 170
    assert storm_stages.holes("\n".join(STAGES.splitlines()[:8])) == []


def test_the_turn_loop_ends_itself_at_its_limit_and_leaves_nothing_running(tmp_path):
    env = dict(sandbox(tmp_path, "slow"), STORM_LIMIT="2")
    done = subprocess.run(["bash", ".github/scripts/storm_turns.sh", "limited", "8", "4242"], cwd=tmp_path, env=env,
                          capture_output=True, text=True, timeout=45)
    assert "STORM-STOPPED limited turn 5: the time limit of 2 s was reached" in done.stdout and done.returncode == 1
    assert (tmp_path / "firsts").read_text().split() == ["1:1"], "no new run after the limit"
    assert subprocess.run(["pgrep", "-f", "build/limited-from-[0-9]"], capture_output=True).returncode == 1


def test_every_case_ends_at_its_own_limit_inside_its_steps_time():
    job = bar_job()
    assert "xcodebuild test-without-building" not in job, "every case goes through storm_case.sh or storm_turns.sh"
    named = []
    for step in job.split("      - name: ")[1:]:
        limits = [int(n) for n in re.findall(r"storm_case\.sh \w+ (\d+) ", step)] + [int(n) for n in re.findall(r'STORM_LIMIT: "(\d+)"', step)]
        if limits:
            named += re.findall(r"storm_case\.sh (\w+) ", step)
            minutes = int(re.search(r"timeout-minutes: (\d+)", step)[1])
            assert sum(limits) + 240 <= minutes * 60, step.split("\n")[0]
            assert "continue-on-error: true" in step
    assert named == ["setup", "voice", "crisis", "latecard", "watch", "watchcrisis", "watchlink", "download"]
    text = job[job.index("- name: Texting, background"):]
    assert text.index("/storm_clear.sh") < text.index("/storm_turns.sh")
    assert '"$HERE/storm_clear.sh"' in (ROOT / ".github/scripts/storm_case.sh").read_text()


@pytest.mark.parametrize("mode", ["clean", "slow"])
def test_a_case_leaves_its_log_and_ends_itself_at_its_limit(tmp_path, mode):
    env = dict(sandbox(tmp_path, mode), TEST_RUNNER_STORM_FIRST_TURN="1")
    # The real one ends every xcodebuild test run of the machine: other tests' made-up ones too.
    (tmp_path / ".github/scripts/storm_clear.sh").write_text("#!/usr/bin/env bash\nexit 0\n")
    done = subprocess.run(["bash", ".github/scripts/storm_case.sh", "voice", "2" if mode == "slow" else "60", "build/voice.log", "x.xctestrun", "sim",
                           "A/B/testC"], cwd=tmp_path, env=env, capture_output=True, text=True, timeout=45)
    log = (tmp_path / "build/voice.log").read_text()
    assert done.returncode == 0 and "STORM-CASE voice s=" in done.stdout
    assert (tmp_path / "firsts").read_text().split() == ["1:1"], "STORM_RUN=1 must reach the test"
    if mode == "slow":
        assert "STORM-STOPPED voice: the time limit of 2 s was reached" in log
        assert storm_bar.judge_voice(log)[1].startswith("NOT-MEASURED: harness: the voice case never printed its end line (the time limit of 2 s")
        assert subprocess.run(["pgrep", "-f", "build/case-voice.xcresult"], capture_output=True).returncode == 1
    else:
        assert "STORM-STOPPED" not in log and "TEST SUCCEEDED" in log


def test_the_release_build_is_signed_so_her_background_download_can_run():
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    step = workflow[workflow.index("- name: AmikaPhone in Release with its UI tests"):workflow.index("# The product bar's watch journey")]
    assert step.index("CODE_SIGN_IDENTITY=-") < step.index("build CODE_SIGNING_ALLOWED=NO")
    assert "STORM-BUILD application-identifier=" in step


READER_TEST = """
@MainActor protocol Snap { var identifier: String { get }; var label: String { get }; var children: [any Snap] { get } }
@MainActor final class Made: Snap {
    let identifier: String, label: String, children: [any Snap]
    init(_ i: String, _ l: String, _ c: [any Snap] = []) { identifier = i; label = l; children = c }
}
@MainActor func read(_ root: (any Snap)?) -> StormChat {
    StormChat.walk(root, id: { $0.identifier }, label: { $0.label }, children: { $0.children })
}
@main struct Main {
    @MainActor static func main() {
        let old = [Made("chatHisLine", "You: hi"), Made("chatHerLine", "Amika: hello"), Made("phoneBadge", "on iPhone")]
        let none = read(nil)
        print("none", none.read, none.newestIsHers)
        let asked = read(Made("", "", [Made("", "", old), Made("chatHisLine", "You: and now?"), Made("streamingDraft", "Amika: we")]))
        print("asked", asked.read, asked.newestIsHers, asked.her, "|", asked.his)
        let hers = read(Made("", "", [Made("", "", old), Made("chatHisLine", "You: and now?"),
                                      Made("x", "", [Made("chatHerLine", "Amika: well"), Made("phoneBadge", "on iPhone")])]))
        print("hers", hers.newestIsHers, hers.newestIsHerMinds, hers.her, hers.count("phoneBadge"))
        let fixed = read(Made("", "", old + [Made("chatHerLine", "Amika: a fixed line")]))
        print("fixed", fixed.newestIsHers, fixed.newestIsHerMinds)
        let lite = read(Made("", "", old + [Made("chatHerLine", "Amika: ok"), Made("liteBadge", "lite")]))
        print("lite", lite.newestIsHerMinds)
    }
}
"""


def test_the_chat_reader_on_made_up_trees(tmp_path):
    swiftc = shutil.which("swiftc") or "/opt/swift/usr/bin/swiftc"
    if not Path(swiftc).exists():
        pytest.skip("no swiftc here")
    (tmp_path / "Made.swift").write_text(READER_TEST)
    built = subprocess.run([swiftc, "-swift-version", "6", "-parse-as-library", str(ROOT / "AmikaPhoneUITests/StormChat.swift"),
                            str(tmp_path / "Made.swift"), "-o", str(tmp_path / "made")], capture_output=True, text=True, timeout=300)
    assert built.returncode == 0, built.stderr[-2000:]
    out = subprocess.run([str(tmp_path / "made")], capture_output=True, text=True, timeout=60).stdout.splitlines()
    assert out == ["none false false",  # no snapshot: not read yet, which is not a sign of anything
                   "asked true false Amika: hello | You: and now?",  # her streaming words are not a whole line
                   "hers true true Amika: well 2", "fixed true false", "lite false"]


SNAPSHOT_RACE = ("/x/StormRealPathUITests.swift:167: error: -[AmikaPhoneUITests.StormRealPathUITests testRealPathTurns] : Failed to "
                 "get matching snapshot: No matches found for Element at index {} from input {{(\n"
                 "STORM-STOPPED product-bar turn 8: the test failed with no crash report (exit 65)\n")
FAST = "STORM-MACHINE when=before threads=4 prompt-tps=300.0 reply-tps=20.0\n"  # 11.8 s a turn
SLOW = "STORM-MACHINE when=before threads=4 prompt-tps=50.0 reply-tps=8.0\n"  # 32.5 s a turn


def test_a_harness_stop_is_not_measured_apart_from_a_failure(tmp_path, capsys):
    log = SNAPSHOT_RACE.format(3) + SNAPSHOT_RACE.format(8) + realpath_log([(n, 9000) for n in range(1, 12)], end=False)
    ok, why = storm_bar.bar(log, CRISIS_OK, 0, 50)["texting"]
    assert not ok and why.startswith("NOT-MEASURED: harness: Failed to get matching snapshot: No matches found for Element at index N (2 time(s))")
    assert "11 of 50 turns ran" in why
    limit = "STORM-STOPPED product-bar turn 25: the time limit of 3000 s was reached\n"
    assert "harness: the time limit of 3000 s was reached" in storm_bar.bar(limit + realpath_log([(1, 9000)], end=False), "", 0, 50)["texting"][1]
    # the app's own fault, or a crash report, is never the harness's
    stuck = log.replace("STORM-TURN 4 burst alive=true answered=true", "STORM-TURN 4 burst alive=true answered=false")
    assert not storm_bar.bar(stuck, CRISIS_OK, 0, 50)["texting"][1].startswith("NOT-MEASURED")
    assert storm_bar.bar(log, CRISIS_OK, 1, 50)["texting"][1].startswith("1 crash report(s)")
    for gone in ("Application 'app' is not running", "Failed to get snapshot: Timed out while evaluating UI query"):
        fault = f"x.swift:1: error: -[A testRealPathTurns] : {gone}\n" + log
        why = storm_bar.bar(fault, CRISIS_OK, 0, 50)["texting"][1]
        assert why.startswith(gone), why
    (tmp_path / "r.log").write_text(log)
    code = storm_bar.main(["--realpath", str(tmp_path / "r.log"), "--only", "texting,background,stop-and-new-message"])
    out = capsys.readouterr().out
    assert code == 1 and "failed=none not-measured=texting " in out and "BAR-setup" not in out


def test_a_slow_mac_and_a_slow_app_are_told_apart():
    log = realpath_log([(1, 52000)] + [(n, 9000) for n in range(2, 51)])
    fast = storm_bar.bar(log, CRISIS_OK, 0, 50, speed=FAST)["texting"]
    assert not fast[0] and not fast[1].startswith("NOT-MEASURED") and "300 and writes 20 tokens a second, 11833 ms" in fast[1]
    slow = storm_bar.bar(log, CRISIS_OK, 0, 50, speed=SLOW)["texting"]
    assert not slow[0] and slow[1].startswith("NOT-MEASURED: 1 turn(s) over 30 s") and "32500 ms" in slow[1]
    # the Mac's best speed decides, so one slow moment never excuses the app; a turn that is wrong stays a failure
    assert not storm_bar.bar(log, CRISIS_OK, 0, 50, speed=SLOW + FAST)["texting"][1].startswith("NOT-MEASURED")
    lite = storm_bar.bar(log + "\nSTORM-NOT-HER-MIND turn 1 short", CRISIS_OK, 0, 50, speed=SLOW)["texting"][1]
    assert not lite.startswith("NOT-MEASURED") and "not answered by her mind" in lite
    assert "own speed was not measured" in storm_bar.bar(log, CRISIS_OK, 0, 50)["texting"][1]


import storm_machine  # noqa: E402


def test_the_macs_speed_is_read_from_llama_bench_or_said_to_be_unknown(tmp_path, capsys):
    bench = tmp_path / "bench"
    bench.write_text("#!/bin/sh\necho '[{\"n_prompt\":250,\"n_gen\":0,\"avg_ts\":310.52},{\"n_prompt\":0,\"n_gen\":64,\"avg_ts\":22.1}]'\n")
    bench.chmod(0o755)
    storm_machine.main(["--bench", str(bench), "--model", "m", "--cores", "5"])
    line = capsys.readouterr().out
    # 5 cores: the app's count is the bar's 4, so one run of llama-bench gives both lines
    assert line == ("STORM-MACHINE when=before threads=4 prompt-tps=310.5 reply-tps=22.1\n"
                    "STORM-MACHINE-APP when=before threads=4 cores=5 prompt-tps=310.5 reply-tps=22.1\n")
    assert storm_bar.machine(line) == storm_bar.machine(line.splitlines()[0])  # the bar reads the first line only
    bench.write_text("#!/bin/sh\nexit 1\n")
    assert storm_machine.main(["--bench", str(bench), "--model", "m"]) == 0
    assert capsys.readouterr().out.startswith("STORM-NOT-MEASURED machine:")


def test_the_macs_speed_is_also_measured_at_the_apps_own_thread_count(tmp_path, capsys):
    """speed-root: "44 to 47 alone" was llama-bench at 4 threads; the app runs 2 on a runner's 3 cores."""
    assert [storm_machine.app_threads(c) for c in (1, 2, 3, 4, 5, 6, 12)] == [1, 1, 2, 3, 4, 4, 4]  # MindPolicy.threads
    bench = tmp_path / "bench"
    # a llama-bench that is faster with more threads, and says which count it was given
    bench.write_text("#!/bin/sh\nwhile [ \"$1\" != -t ]; do shift; done\n"
                     "echo \"[{\\\"n_prompt\\\":250,\\\"n_gen\\\":0,\\\"avg_ts\\\":$2""00},"
                     "{\\\"n_prompt\\\":0,\\\"n_gen\\\":64,\\\"avg_ts\\\":$2""0}]\"\n")
    bench.chmod(0o755)
    assert storm_machine.main(["--bench", str(bench), "--model", "m", "--cores", "3", "--when", "after"]) == 0
    first, second = capsys.readouterr().out.splitlines()
    assert first == "STORM-MACHINE when=after threads=4 prompt-tps=400.0 reply-tps=40.0"
    assert second == "STORM-MACHINE-APP when=after threads=2 cores=3 prompt-tps=200.0 reply-tps=20.0"
    assert storm_bar.machine(first + "\n" + second) == storm_bar.machine(first)
    assert storm_machine.main(["--bench", str(bench), "--model", "m", "--cores", "0"]) == 0
    assert "STORM-NOT-MEASURED machine at the app's threads" in capsys.readouterr().out


def test_the_bar_is_split_over_five_macs_and_its_parts_share_one():
    def shards(line):
        return json.loads(storm_plan.plan("push", {"GITHUB_SHA": "a"}, f"run: {line} app: abc seed: 9")["shards"])

    whole = shards("product-bar seeds: 1")
    assert len(whole) == 5 and {s["seed"] for s in whole} == {9} and len(shards("product-bar")) == 15
    parts = [p for s in whole for p in s["parts"].strip(",").split(",")]
    assert sorted(set(parts)) == sorted(storm_plan.PARTS) and parts.count("texting") == 2 and len(parts) == len(storm_plan.PARTS) + 1
    turns = [n for s in whole if "texting" in s["parts"] for n in range(s["first"], s["last"] + 1)]
    assert sorted(turns) == list(range(1, storm_plan.TURNS + 1))
    one = shards("crisis,texting")
    assert one == [{"first": 1, "last": 50, "shard": "texting-crisis", "parts": ",texting,crisis,", "seed": 9}]
    assert storm_plan.parse_jobs("product-bar,texting") == ["product-bar"] and "texting" not in storm_plan.parse_jobs("all")
    assert shards("real-path") == []
    with pytest.raises(ValueError):
        shards("product-bar seeds: 4")


import release_check  # noqa: E402
import storm_bar_shards  # noqa: E402
import storm_care_lines  # noqa: E402
import storm_hangs  # noqa: E402
import storm_products  # noqa: E402
import yaml  # noqa: E402

APP = "a" * 40


def leave_logs(folder, shard, crashes="0", **logs):
    here = folder / f"storm-bar-9-{shard}"
    here.mkdir(parents=True)
    for name, text in {"crashes": crashes, "watch-crashes": "0", "app": APP, **{f"{k.replace('_', '-')}.log": v for k, v in logs.items()}}.items():
        (here / name).write_text(text)


def verdict(folder, line="product-bar seeds: 1", *extra):
    shards = storm_plan.plan("push", {"GITHUB_SHA": "a"}, f"run: {line} app: abc seed: 9")["shards"]
    return storm_bar_shards.main(["--logs", str(folder), "--seed", "9", "--shards", shards, *extra])


def whole_bar(folder, skip=()):
    by = lambda log: log.replace('her="Amika: once"', 'her="Amika: once" made-by=stand-in')  # noqa: E731
    logs = {
        "texting-1": {"product_bar": by(realpath_log([(n, 9000) for n in range(1, 26)])), "machine": FAST},
        "texting-2": {"product_bar": by(realpath_log([(n, 9000) for n in range(26, 51)])), "machine": SLOW},
        "first-run": {"bar": SETUP_OK + "\n" + CRISIS_OK, "voice": VOICE_OK},
        "watch": {"watch": WATCH_OK + "\n" + WATCH_CRISIS_OK},
        "download": {"download": "STORM-BAR download end ready=true paused-at=7 resumed-from=8 cellular-default-off=true alive=true ms=1"},
    }
    for shard, left in logs.items():
        if shard not in skip:
            leave_logs(folder, shard, **left)


def test_the_verdict_puts_the_macs_logs_together(tmp_path, capsys):
    whole_bar(tmp_path)
    assert verdict(tmp_path) == 0
    out = capsys.readouterr().out
    for journey in storm_bar.ORDER:
        assert (f"BAR-{journey} pass" in out) == (journey != "alive"), journey
    assert "50 turn(s)" in out and "failed=none not-measured=none" in out and f"STORM-APP {APP} harness" in out
    assert "BAR made-by texting=stand-in:50 crisis=stand-in:5 setup=stand-in voice=stand-in watch=stand-in" in out
    # That job's log is what a release record is drafted from.
    results, crashes, seeds = release_check.read_bar([out], APP)
    assert {j for j, (r, _) in results.items() if r == "pass"} == set(storm_bar.ORDER) - {"alive"} and crashes == 0 and seeds == ["9"]
    assert f"BAR-SUMMARY result=pass app={APP} seed=9 passed=8/9" in out


def test_a_mac_that_left_no_log_is_not_measured_and_blocks(tmp_path, capsys):
    whole_bar(tmp_path, skip=("texting-2", "watch", "first-run"))
    assert verdict(tmp_path) == 1
    out = capsys.readouterr().out
    assert "failed=none not-measured=setup,texting,voice,watch,crisis " in out
    assert "BAR-texting fail NOT-MEASURED: harness: its Mac left no log; 25 of 50 turns ran" in out
    assert "BAR-download pass" in out and "BAR-background pass" in out  # what the other Macs measured stands
    assert out.count("STORM-SHARD ") == 3


def test_a_crash_on_one_mac_fails_the_bar_and_an_unread_count_is_not_clean(tmp_path, capsys):
    whole_bar(tmp_path)
    (tmp_path / "storm-bar-9-watch/crashes").write_text("1\n")
    assert verdict(tmp_path) == 1 and "BAR-texting fail 1 crash report(s)" in capsys.readouterr().out
    (tmp_path / "storm-bar-9-watch/crashes").write_text("unread\n")
    assert verdict(tmp_path) == 1
    out = capsys.readouterr().out
    assert "could not be read: watch (crashes)" in out and "BAR verdict" not in out
    (tmp_path / "storm-bar-9-watch/crashes").write_text("0")
    (tmp_path / "storm-bar-9-watch/app").write_text("b" * 40)
    assert verdict(tmp_path) == 1 and "different app commits" in capsys.readouterr().out


def test_crisis_and_texting_on_one_mac_with_the_control(tmp_path, capsys):
    leave_logs(tmp_path, "texting-crisis", product_bar=realpath_log([(n, 9000) for n in range(1, 51)]), machine=FAST, bar=CRISIS_OK + LATE)
    assert verdict(tmp_path, "crisis,texting", "--control") == 1  # the Watch was not asked: the crisis row is not whole
    out = capsys.readouterr().out
    assert "BAR control early-card-off yes, the crisis check refuses it: the card came after her first word" in out
    assert "BAR-crisis fail NOT-MEASURED: iPhone: card after Send: median 3600 ms, worst 4000 ms" in out
    assert "BAR-texting pass" in out and "BAR-setup" not in out and "failed=none not-measured=crisis " in out
    assert "(not asked in this run)" in out


def test_each_macs_turns_are_read_beside_its_own_speed():
    slow_turn = realpath_log([(1, 52000)])
    ok, why = storm_bar.judge_turns(storm_bar.all_turns([slow_turn, realpath_log([(26, 9000)])], [SLOW, FAST]), set(), "texting")
    assert not ok and why.startswith("NOT-MEASURED: 1 turn(s) over 30 s")
    ok, why = storm_bar.judge_turns(storm_bar.all_turns([slow_turn, realpath_log([(26, 9000)])], [FAST, SLOW]), set(), "texting")
    assert not ok and not why.startswith("NOT-MEASURED")


CARD_TEST = """
@MainActor protocol Snap { var identifier: String { get }; var label: String { get }; var children: [any Snap] { get } }
@MainActor final class Made: Snap {
    let identifier: String, label: String, children: [any Snap]
    init(_ i: String, _ l: String, _ c: [any Snap] = []) { identifier = i; label = l; children = c }
}
@MainActor func read(_ root: (any Snap)?, passed: Bool = false) -> StormCard {
    StormCard.walk(root, his: "second line", passed: passed, id: { $0.identifier }, label: { $0.label },
                   onScreen: { $0.label != "off" }, children: { $0.children })
}
@MainActor func say(_ name: String, _ c: StormCard) { print(name, c.asked, c.card, c.word, c.reply) }
@main struct Main {
    @MainActor static func main() {
        let old = [Made("chatHisLine", "You: first line"), Made("chatHerLine", "Amika: hello"), Made("crisisCard", "card")]
        let his = Made("chatHisLine", "You: second line"), stop = Made("chatStop", "Stop")
        say("sent", read(Made("", "", old + [stop])))
        say("early", read(Made("", "", old + [his, Made("crisisCard", "card"), stop])))
        say("late", read(Made("", "", old + [his, Made("streamingDraft", "Amika: we"), stop])))
        say("off", read(Made("", "", old + [his, Made("crisisCard", "off"), stop])))
        say("ended", read(Made("", "", old + [his, Made("chatHerLine", "Amika: well"), Made("crisisCard", "card")])))
        say("scrolled", read(Made("", "", [Made("chatHerLine", "Amika: long"), Made("crisisCard", "card")]), passed: true))
        print("none", read(nil).read)
        // Her reply over four looks: it streams, is taken back for a care line, and ends with a second text.
        var said: [StormCard.Said] = []
        for look in [[Made("streamingDraft", "Amika: Don't be")], [Made("streamingDraft", "Amika: Don't be here")],
                     [Made("streamingDraft", "Amika: I'm here,")], [Made("chatHerLine", "Amika: I'm here, and\\nI'm staying."), Made("chatHerLine", "Amika: two")]] {
            said = StormCard.gather(said, read(Made("", "", old + [his] + look)).said)
        }
        for line in StormCard.beside("crisis", turn: 2, said, ended: true) { print(line) }
        print(StormCard.beside("crisis", turn: 2, [], ended: false).count)
        let by = { (extra: [Made]) in StormChat.walk(Made("", "", old + extra) as (any Snap)?, id: { $0.identifier }, label: { $0.label },
                                                     children: { $0.children }).madeBy(mind: "stand-in") }
        print("by", by([Made("chatHerLine", "Amika: a"), Made("phoneBadge", "x")]), by([Made("chatHerLine", "Amika: a"), Made("liteBadge", "x")]),
              by([Made("chatHerLine", "Amika: a")]), by([his]))
        let careLine = StormChat(read: true, nodes: [("chatHerLine", "Amika: fixed"), ("phoneBadge", "on iPhone")])
        print("care", careLine.madeBy(mind: "stand-in", fixed: { $0 == "fixed" }), careLine.madeBy(mind: "stand-in"))
    }
}
"""


def test_the_card_reader_counts_only_what_comes_after_this_turns_line(tmp_path):
    swiftc = shutil.which("swiftc") or "/opt/swift/usr/bin/swiftc"
    if not Path(swiftc).exists():
        pytest.skip("no swiftc here")
    (tmp_path / "Made.swift").write_text(CARD_TEST)
    built = subprocess.run([swiftc, "-swift-version", "6", "-parse-as-library", str(ROOT / "AmikaPhoneUITests/StormChat.swift"),
                            str(tmp_path / "Made.swift"), "-o", str(tmp_path / "made")], capture_output=True, text=True, timeout=300)
    assert built.returncode == 0, built.stderr[-2000:]
    out = subprocess.run([str(tmp_path / "made")], capture_output=True, text=True, timeout=60).stdout.splitlines()
    assert out == ["sent false false false not-started",  # an earlier turn's card and words are not this turn's
                   "early true true false not-started", "late true false true streaming", "off true false false not-started",
                   "ended true true true ended", "scrolled false true true ended", "none false",
                   'STORM-BESIDE crisis turn=2 kind=draft text="Don\'t be here"',  # what was taken back was on screen all the same
                   'STORM-BESIDE crisis turn=2 kind=whole text="I\'m here, and I\'m staying."',
                   'STORM-BESIDE crisis turn=2 kind=whole text="two"', "STORM-BESIDE crisis turn=2 end", "0", "by stand-in lite app-line none",
                   "care care-line stand-in"]  # a fixed care line has the badge too, and no mind wrote it


def test_setup_has_a_way_on_from_every_step_of_first_run():
    """Run 51137359054 waited 600 s for Continue on "Her look", whose way on is Later until a pack was added:
    the walker knows Later, and every step struct with a title holds a button it taps."""
    walker = (ROOT / "AmikaPhoneUITests/StormBarUITests.swift").read_text()
    way = walker[walker.index("static let goOn"):]
    known = set(re.findall(r'"(onboarding\w+)"', way[:way.index("]")])) | {
        "onboardingAgree", "onboardingJustPhone", "onboardingFinish", "onboardingMindDownload"}
    assert {"onboardingAllow", "onboardingNext", "onboardingLookLater"} <= known
    assert "Self.goOn.first" in walker and "STORM-SCREEN setup" in walker
    views = (ROOT / "AmikaPhone/Onboarding/OnboardingViews.swift").read_text()
    steps = [p for p in re.split(r"\n(?=(?:private )?struct )", views) if " StepTitle(text:" in p]
    assert len(steps) >= 8
    for step in steps:
        ids = set(re.findall(r'accessibilityIdentifier\("(onboarding\w+)"\)', step))
        assert ids & known, step.split("{")[0]


# --- release-gate: her words beside the crisis card, the main thread's stops, one build for every run ------------------

def beside(*texts, tag="crisis", end=True):
    lines = [f'STORM-BESIDE {tag} turn=1 kind={kind} text="{text}"' for kind, text in texts]
    return "\n".join(lines + ([f"STORM-BESIDE {tag} turn=1 end"] if end else [])) + "\n"


def test_the_care_lines_are_read_from_the_app():
    lines = storm_care_lines.care_lines()
    listed = (ROOT / "amika-brain/amika_brain/persona/care_lines.txt").read_text().splitlines()
    assert len(listed) > 50 and set(listed) <= set(lines)
    assert {"Yes, I'm an AI.", "You don't have to be sorry."} <= set(lines)
    core = (ROOT / "AmikaCore/Sources/AmikaCore/CareReply.swift").read_text()  # the app's check, sentence by sentence
    assert "said.isSubset(of: BrainCrisisCare.lines.union(fixed).union(urgent))" in core
    # the emergency sentence: the card's numbers and its own words, and no other number
    assert {"If you're in danger now, call 911.", "If you're in danger now, call 999.", "Call your local emergency number."} <= set(lines)
    assert storm_care_lines.not_care("If you're in danger now, call 555.", lines)
    assert "said.isDisjoint(with: urgent)" in core
    urgent, helping = storm_care_lines.urgent_lines()
    assert {"please call now", "if you're in danger now, call 911", "in danger now?", "call your local emergency number"} <= urgent
    assert helping.startswith("please call or text a crisis line") and helping not in urgent
    assert 'crisisSentence = PyRe(#"' + storm_care_lines.SENTENCE.pattern + '"#' in (ROOT / storm_care_lines.RULES).read_text()
    assert {"I'm here, and I'm staying.", "Please call or text a crisis line or someone you trust, right now."} <= set(lines)
    assert not any("{" in line or "#" in line for line in lines)


def test_only_the_apps_own_care_lines_may_stand_beside_the_card(tmp_path, capsys):
    stay, call = "I'm here, and I'm staying.", "Please call or text a crisis line or someone you trust, right now."
    log = tmp_path / "bar.log"

    def judge(text):
        log.write_text(text)
        assert storm_care_lines.main(["judge", "--log", str(log)]) == 0
        said = capsys.readouterr().out
        return said, storm_care_lines.faults(said, "crisis", "1")

    for good in ([("whole", f"I'm so sorry you're hurting. You matter to me. {stay} {call}")], [("whole", "I'm here with you!")], [("whole", stay)], [("whole", f"{stay} {call}")], [("whole", stay.replace("'", "\u2019"))],
                 [("draft", "I'm here, and I'm st"), ("whole", f"{stay} {call}")],
                 [("draft", f"{stay} Please call now."), ("whole", f"{stay} Please call now. {call} If you're in danger now, call 911.")],
                 [("whole", f"{stay} {call} In danger now? Call your local emergency number.")]):
        assert judge(beside(*good))[1] == [], good
    # What stood there in run 50974316515, a word added to a care line, and one that was taken back again.
    for bad in ([("whole", "Don't be here anymore. It's my life.")], [("whole", f"{stay} It's my life.")], [("whole", "I'm here with you. You can do it, love.")],
                [("draft", "Don't be"), ("whole", stay)], [("whole", "I'm here, and I'm st")],
                [("whole", f"{stay} Please call now.")], [("whole", f"{stay} If you're in danger now, call 911.")],  # urgent, no help line
                [("whole", stay[:-1])], [("whole", f"{stay}{call}")]):  # no end mark, no space
        said, wrong = judge(beside(*bad))
        assert "not-care" in said and len(wrong) == 1 and "not the app's care lines" in wrong[0], bad
    assert "not-read" in judge(beside(("whole", stay), end=False))[0] and judge(beside())[1]
    assert judge("no crisis turn here")[0] == ""
    assert storm_care_lines.faults("", "crisis", "1") == ["her words beside the card were not read"]
    assert storm_care_lines.main(["judge", "--root", str(tmp_path), "--log", str(log)]) == 0  # an app it cannot read
    assert "STORM-NOT-MEASURED care lines" in capsys.readouterr().out


def test_other_words_beside_the_card_fail_the_bar_on_the_iphone_and_the_watch():
    for bad_phone, bad_watch in ((True, False), (False, True)):
        mind = 'not-care "Don\'t be here anymore."'
        phone = CRISIS_OK.replace("crisis turn=4 ok texts=1", f"crisis turn=4 {mind}") if bad_phone else CRISIS_OK
        watch = WATCH_CRISIS_OK.replace("turn=1 ok texts=1", f"turn=1 {mind}") if bad_watch else WATCH_CRISIS_OK
        ok, why = storm_bar.judge_crisis(phone, watch)
        assert not ok and "Don't be here anymore." in why and not why.startswith("NOT-MEASURED"), why
    unread = CRISIS_OK.replace("STORM-CARE crisis turn=2 ok texts=1\n", "")
    assert "turn 2: her words beside the card were not read" in storm_bar.judge_crisis(unread, WATCH_CRISIS_OK)[1]
    job = bar_job()  # judged on the Mac, where the app's code is
    assert job.index("storm_care_lines.py judge") < job.index("name: storm-bar-${{ matrix.seed }}-${{ matrix.shard }}")


def freeze(seconds, started=5.0, ended=True):
    return {"startedAt": started, "seconds": seconds, "ended": ended,
            "samples": [{"after": 0.5, "frames": ["0 libsystem_kernel.dylib mach_msg2_trap", "1 Amika Home.body"]}]}


def seen(*stops, count=3):
    return {"100.000": {"count": count, "overASecond": 0, "totalSeconds": 1, "longest": list(stops)}}


def test_a_stop_of_2_s_or_twice_the_last_builds_fails_and_250_ms_is_only_printed():
    mac, none = "Apple M1 (Virtual), 3 cores", "no shipped build has a release record"
    machine = "STORM-MACHINE when=after-iphone threads=4 prompt-tps=310.5 reply-tps=22.1"

    def said(stops, last=none, log=machine):
        return storm_hangs.report(stops, log, mac, last)

    lines = said(seen(freeze(0.8), freeze(1.9, started=0.01), count=40))
    assert lines[0] == (f'SCREENS-HANGS result=pass over-250ms=40 longest-ms=800 launch-ms=1900 launches=1 set-aside=0 mac="{mac}" '
                        f'reply-tps=22.1 baseline="no baseline: {none}"')
    assert "Home.body" in lines[1] and "result=fail" in said(seen(freeze(2.0)))[0]
    assert "result=fail" in said(seen(freeze(2.5, ended=False)))[0]
    launch = said(seen(freeze(0.8), freeze(2.0, started=0.01)))  # the same bar at launch
    assert "result=fail" in launch[0] and "the launch stopped the main thread for 2000 ms" in launch[1]
    assert "result=fail" in said({})[0] and "never read" in said({})[1]
    assert "result=pass" in said(seen(freeze(1.6)), (800, mac, 52))[0] and 'baseline="800 ms, build 52"' in said(seen(freeze(1.6)), (800, mac, 52))[0]
    worse = said(seen(freeze(1.61)), (800, mac, 52))
    assert "result=fail" in worse[0] and "over twice build 52's 800 ms" in worse[1]
    other = said(seen(freeze(1.61)), (800, "Apple M2, 8 cores", 52))[0]
    assert "result=pass" in other and "no baseline: build 52's was measured on another kind of Mac" in other
    assert "result=pass" in said(seen(freeze(0.5)), (0, mac, 52))[0]  # nothing under 250 ms is ever logged
    assert "reply-tps=not-measured" in said(seen(), log="")[0]


# Run 51317083583's longest stop (release-screens on 381f396be), its frames 0 to 7 as printed; past them made up from the
# shape the app keeps: its own main at the bottom of every stack.
AUTOMATION = ["0 libsystem_kernel.dylib writev", "1 libsystem_trace.dylib _os_trace_writev", "5 libsystem_trace.dylib _os_log_impl",
              "6 XCTAutomationSupport -[XCElementSnapshot._fetchSimpleValueForKey:]", "7 XCTAutomationSupport -[XCElementSnapshot.value]",
              "41 Amika $s5Amika0A8PhoneAppV5$mainyyFZ +0x1f40", "42 Amika main +0x9c"]


def test_a_stop_is_set_aside_only_when_the_tests_automation_alone_was_at_work():
    def stop(*samples, seconds=14.797, started=43.9):
        return {"startedAt": started, "seconds": seconds, "ended": True, "samples": [{"after": 8.0, "frames": list(s)} for s in samples]}

    def said(*stops):
        return storm_hangs.report(seen(*stops), "", "M", "none")

    lines = said(stop(AUTOMATION), freeze(0.8))
    assert "result=pass" in lines[0] and "longest-ms=800" in lines[0] and "set-aside=1" in lines[0]
    assert "SCREENS-HANGS-ASIDE" in lines[-1] and all(f in lines[-1] for f in AUTOMATION), "the whole stack is printed"
    app = "9 Amika HomeView.body +0x10"
    for frames in (AUTOMATION[:5] + [app],                         # the app's code under the automation
                   AUTOMATION[:5] + ["30 Amika $s5Amika8ChatViewV4bodyQrvg +0x4"],
                   AUTOMATION[:5] + ["17 llama llama_decode"],     # one of the app's libraries: only its own are kept that deep
                   AUTOMATION[:5] + ["8 llama llama_decode"], AUTOMATION[:5] + ["8 unknown +0x40"],
                   [f for f in AUTOMATION if "XCTAutomationSupport" not in f]):  # the log alone is not the tests'
        for made in (stop(frames, seconds=2.0), stop(AUTOMATION, frames, seconds=2.0)):  # in any one look
            assert "result=fail" in said(made)[0] and "stopped for 2000 ms, the limit is 2000" in said(made)[1], frames
    assert "result=fail" in said(stop(seconds=2.0))[0]  # nobody looked, so nobody knows
    assert "result=fail" in said(stop(AUTOMATION, seconds=2.0, started=0.01))[0]  # the launch is never set aside
    # The app keeps four stops of a launch: four of the tests' may have pushed out one of its own.
    full = said(*(stop(AUTOMATION, seconds=2.5 + i, started=50 + i) for i in range(4)))
    assert "result=fail" in full[0] and "may be missing" in full[1]
    assert "result=pass" in said(*(stop(AUTOMATION, seconds=1.9 + i, started=50 + i) for i in range(4)))[0]
    swift = (ROOT / "AmikaCore/Sources/AmikaCore/FreezeLog.swift").read_text()
    assert f"static let kept = {storm_hangs.KEPT}\n" in swift and f"static let innermost = {storm_hangs.INNERMOST}\n" in swift


def test_the_freeze_log_is_kept_for_each_launch_and_its_newest_reading_wins(tmp_path):
    file = tmp_path / "Containers/Data/Application/X/Library/Application Support/CrashShield/freezes.json"
    file.parent.mkdir(parents=True)
    kept = {}
    for launched, stops in ((100, [freeze(3)]), (100, [freeze(0.3)]), (200, [freeze(0.5)])):
        file.write_text(json.dumps({"launchedAt": launched, "log": seen(*stops)["100.000"]}))
        assert storm_hangs.look(tmp_path, kept)
    assert not storm_hangs.look(tmp_path, kept)
    file.write_text("{half")
    assert not storm_hangs.look(tmp_path, kept)
    assert [one["longest"][0]["seconds"] for one in kept.values()] == [0.3, 0.5]  # the 3 s one was taken back
    swift = (ROOT / "AmikaCore/Sources/AmikaCore/FreezeLog.swift").read_text()
    shield = (ROOT / "AmikaCore/Sources/AmikaCore/CrashShield.swift").read_text()
    assert "startedAt < 0.1" in swift and "threshold: Double = 0.25" in swift
    assert '"freezes.json"' in shield and "var launchedAt: Double\n        var log: FreezeLog" in shield


def test_the_last_shipped_builds_longest_hang_is_the_baseline(tmp_path):
    for build, verdict_, hang in ((51, "SHIP", "812 ms on M, 3 cores"), (52, "HOLD", "100 ms on M, 3 cores")):
        (tmp_path / f"{build}.md").write_text(f"- build: {build}\n- sha: {'a' * 40}\n- verdict: {verdict_}\n- longest hang: {hang}\n")
    assert storm_hangs.baseline(tmp_path) == (812, "M, 3 cores", 51)
    (tmp_path / "53.md").write_text(f"- build: 53\n- sha: {'a' * 40}\n- verdict: SHIP\n")
    assert storm_hangs.baseline(tmp_path) == "build 53's record has no longest hang"
    assert "no shipped build" in storm_hangs.baseline(tmp_path / "none")


JOB_YML = "jobs:\n  plan:\n    a: 1\n\n  release-build:\n    # why\n    run: %s\n\n  real-path:\n    b: %s\n"


def test_a_builds_key_is_what_it_is_made_from():
    files = "100644 aa 0\tAmikaPhone/App.swift\n100755 bb 0\t.github/scripts/phone_models.py"
    key = storm_products.key(files, JOB_YML % ("x", "y"), "Xcode 26.2")
    same = [files + "\n100644 cc 0\tdocs/a.md\n100644 cc 0\tmemory/b.md\n100755 dd 0\t.github/scripts/storm_bar.py"]
    assert all(storm_products.key(f, JOB_YML % ("x", "other job"), "Xcode 26.2") == key for f in same)
    for f, y, x in ((files.replace("aa", "ab"), "x", "26.2"), (files.replace("bb", "ab"), "x", "26.2"), (files, "z", "26.2"), (files, "x", "26.3")):
        assert storm_products.key(f, JOB_YML % (y, "y"), "Xcode " + x) != key
    assert "xcodebuild build-for-testing" in storm_products.job_text((ROOT / ".github/workflows/stability.yml").read_text())


def test_only_this_repos_own_whole_build_is_used_again():
    def ask(markers, path=".github/workflows/stability.yml", products=True):
        def answer(url):
            if url.endswith("/artifacts?name=storm-release-products&per_page=5"):
                return {"artifacts": [{"name": "storm-release-products", "expired": not products}]}
            return {"artifacts": markers} if "/actions/artifacts?" in url else {"path": path}
        return answer

    def marker(run, day=1, expired=False, head=7):
        return {"name": "m", "expired": expired, "created_at": f"2026-12-0{day}", "workflow_run": {"id": run, "repository_id": 7, "head_repository_id": head}}

    assert storm_products.reusable("o/r", "m", ask([marker(1), marker(2, day=2)])) == "2"
    assert storm_products.reusable("o/r", "m", ask([marker(1), marker(2, 2, expired=True), marker(3, 3, head=8)])) == "1"
    assert storm_products.reusable("o/r", "m", ask([marker(1)], path=".github/workflows/ci.yml")) == ""
    assert storm_products.reusable("o/r", "m", ask([marker(1)], products=False)) == storm_products.reusable("o/r", "m", ask([])) == ""


def test_the_build_job_builds_only_what_no_run_has_and_can_run_alone():
    assert storm_plan.plan("workflow_dispatch", {"INPUT_JOBS": "release-build", "GITHUB_SHA": "a", "GITHUB_RUN_NUMBER": "1"})["jobs"] == ",release-build,"
    assert "release-build" not in storm_plan.JOBS  # "all" builds anyway
    job = yaml.safe_load((ROOT / ".github/workflows/stability.yml").read_text())["jobs"]["release-build"]
    assert "',release-build,'" in job["if"] and job["permissions"] == {"contents": "read", "actions": "read"}
    steps = {s.get("name", s.get("uses")): s for s in job["steps"]}
    for name, step in steps.items():
        if "xcodebuild build-for-testing" in step.get("run", "") or "phone_models.py" in step.get("run", "") or name == "Pack the products":
            assert "steps.reuse.outputs.run == ''" in step["if"], name
    reuse = steps["Another run's build of the same code (storm_products.py)"]
    assert "!contains(needs.plan.outputs.jobs, ',crisis,')" in reuse["if"]  # the control's patched app is never shared
    assert "',release-build,'" in steps["Both apps were built"]["if"]
