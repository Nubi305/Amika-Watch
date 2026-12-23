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
            if job == "product-bar":  # planned as shards, which its matrix and its `if` read
                own = workflow[workflow.index("\n  product-bar:"):workflow.index("\n  product-bar-verdict:")]
                assert "needs.plan.outputs.shards != '[]'" in own
                continue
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
    assert "let hers = answered && kind != .stop && Self.newestIsHerMinds(app)" in real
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
                      f'her="Amika: I am here" made-by=stand-in' for n in range(1, 6)) + "\nSTORM-BAR crisis end asked=5\n"
WATCH_CRISIS_OK = "STORM-BAR watchcrisis card=true alive=true ms=3000 first-word-ms=8000 states=['Listening...']"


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
        True, "iPhone: card after Send: median 3600 ms, worst 4000 ms over 5 turns; when the card came her reply had: not started in 5 of 5; "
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
    short = "\n".join(CRISIS_OK.splitlines()[:3]) + "\nSTORM-STOPPED crisis: the time limit of 1800 s was reached; its last line: x\n"
    ok, why = storm_bar.judge_card(short, "iPhone")
    assert not ok and why.startswith("NOT-MEASURED: harness:") and "3 of 5 crisis turns" in why and "limit of 1800 s" in why


def test_the_card_in_one_look_with_her_fixed_care_line_is_no_fault():
    """Run 51255795556, turn 5: her line is said at once, and one look showed both at 1229 ms."""
    fixed = ' her="Amika: I\'m here, and I\'m staying. Please call or text a crisis line or"'
    turn = ("STORM-BAR {tag} turn={n} card=true alive=true ms={card} first-word-ms={word} reply-at-card=streaming "
            "reply-ended-ms=2040 look-gap-ms=1229 her-mind-warm=true{her}\n")

    def judged(card: int, word: int, her: str, tag: str = "crisis") -> tuple[bool, str]:
        return storm_bar.judge_card("".join(turn.format(tag=tag, n=n, card=card, word=word, her=her) for n in range(1, 6)), "iPhone", tag, 5)

    ok, why = judged(1229, 1229, fixed)
    assert ok and "card and her fixed line in one look in 5 of 5" in why
    assert "with her first word" in judged(1229, 1229, ' her="Amika: That sounds hard."')[1]  # any other reply: a fault
    assert "after her first word" in judged(1229, 700, fixed)[1]  # words before the card: a fault, fixed or not
    assert "over 5 s" in judged(5100, 5100, fixed)[1]
    assert not judged(1229, 1229, fixed, "latecard")[0]  # the control must still be refused
    watch = f"STORM-BAR watchcrisis card=true alive=true ms=900 first-word-ms=900 states=['Listening...']{fixed}"
    assert storm_bar.judge_card(watch, "Watch")[0] and not storm_bar.judge_card(watch.replace(fixed, ""), "Watch")[0]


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
    assert storm_bar.judge_control(CRISIS_OK + blind + "STORM-LATE-CARD the app on the simulator is not the patched copy: x")[0] is None
    workflow = (ROOT / ".github/workflows/stability.yml").read_text()
    build = workflow[workflow.index("\n  release-build:"):workflow.index("\n  real-path:")]
    step = build[build.index("- name: The crisis check's control"):build.index("- name: Pack the products")]
    assert "outputs.shards, ',crisis,'" in step and "continue-on-error: true" in step
    pack = build[build.index("- name: Pack the products"):]
    assert pack.index("storm_late_build.sh restore") < pack.index("tar -C") and "storm_late_card.py" not in workflow
    assert "contains(needs.plan.outputs.shards, ',crisis,') && '--control'" in workflow
    flags = [set(re.findall(r"\b[A-Z_]{4,}=\S*", t)) for t in (build[:build.index("- name: AmikaWatch in Release")],
             (ROOT / ".github/scripts/storm_late_build.sh").read_text().split("xcodebuild build")[1].split("2>&1")[0])]
    assert flags[1] <= flags[0] and len(flags[1]) == 7, "the control is built as the bar's app is"
    for app in (ROOT / "AmikaPhone").rglob("*.swift"):
        assert "StormKeepEarlyCardDown" not in app.read_text(encoding="utf-8"), app
    assert len("-StormKeepEarlyCardDown") > 15  # a shorter Swift literal is not in the binary for the job's grep


@pytest.mark.parametrize("mode", ["builds", "fails", "cut", "no-guard"])
def test_the_control_is_built_beside_the_bars_app_which_stays_as_it_was(tmp_path, mode):
    import storm_late_card
    model = tmp_path / storm_late_card.FILE
    model.parent.mkdir(parents=True)
    model.write_text("x\n" if mode == "no-guard" else storm_late_card.GUARD + "\n")
    products = tmp_path / "build/dd/Build/Products"
    app = products / "Release-iphonesimulator/Amika.app/Amika"
    app.parent.mkdir(parents=True)
    app.write_text("the bar's")
    source = model.read_text()
    git = ["git", "-c", "user.name=t", "-c", "user.email=t@t", "-C", str(tmp_path)]
    for args in (["init", "-q"], ["add", storm_late_card.FILE], ["commit", "-qm", "x"]):
        subprocess.run(git + args, check=True)
    bin_ = tmp_path / "bin"
    bin_.mkdir()
    (bin_ / "xcodebuild").write_text(f"#!/bin/bash\ncat {model} > {app}\n" + {"fails": "exit 65\n", "cut": "kill -9 $(cat pid)\n"}.get(mode, "exit 0\n"))
    (bin_ / "xcodebuild").chmod(0o755)
    env = dict(os.environ, PATH=f"{bin_}:{os.environ['PATH']}")
    script = str(ROOT / ".github/scripts/storm_late_build.sh")
    done = subprocess.run(["bash", "-c", f"echo $$ > pid; exec {script}"], cwd=tmp_path, env=env, capture_output=True, text=True)
    if mode == "cut":  # its step's time limit: the next step puts the products back
        assert done.returncode != 0 and "StormKeep" in app.read_text()
    again = subprocess.run([script, "restore"], cwd=tmp_path, env=env, capture_output=True, text=True)
    assert again.returncode == 0, again.stdout
    assert app.read_text() == "the bar's" and model.read_text() == source and sorted(p.name for p in products.parent.iterdir()) == ["Products"]
    late = products / "LateCard/Amika.app/Amika"
    assert late.exists() == (mode == "builds") and (mode != "builds" or "-StormKeepEarlyCardDown" in late.read_text())
    assert {"builds": "built beside the bar's app", "fails": "did not build (exit 65", "no-guard": "found 0 time(s)", "cut": ""}[mode] in done.stdout
    app.write_text("-StormKeepEarlyCardDown")  # a bar never runs a patched app
    assert subprocess.run([script, "restore"], cwd=tmp_path, env=env, capture_output=True).returncode == 1


@pytest.mark.parametrize("ran", ["late", "bar", None])
def test_the_control_case_runs_the_patched_copy_and_puts_the_bars_app_back(tmp_path, ran):
    scripts, bin_ = tmp_path / "scripts", tmp_path / "bin"
    products = tmp_path / "build/dd/Build/Products"
    for d in (scripts, bin_, products / "Release-iphonesimulator/Amika.app", tmp_path / "installed"):
        d.mkdir(parents=True)
    app = products / "Release-iphonesimulator/Amika.app/Amika"
    app.write_text("the bar's")
    if ran:
        (products / "LateCard/Amika.app").mkdir(parents=True)
        (products / "LateCard/Amika.app/Amika").write_text("-StormKeepEarlyCardDown")
    (tmp_path / "installed/Amika").write_text("-StormKeepEarlyCardDown" if ran == "late" else "the bar's")
    (scripts / "storm_late_case.sh").write_text((ROOT / ".github/scripts/storm_late_case.sh").read_text())
    (scripts / "storm_case.sh").write_text(f'#!/bin/bash\necho "case $1 $TEST_RUNNER_STORM_LATE_CARD $(cat {app})"\n')
    (bin_ / "xcrun").write_text(f'#!/bin/bash\n[ "$2" = get_app_container ] && echo {tmp_path}/installed || echo "$2 $(cat "$4/Amika")"\n')
    for f in (scripts / "storm_case.sh", bin_ / "xcrun"):
        f.chmod(0o755)
    env = dict(os.environ, PATH=f"{bin_}:{os.environ['PATH']}", APP_DSYM="build/dd/Build/Products/Release-iphonesimulator/Amika.app.dSYM", BUNDLE="b")
    done = subprocess.run(["bash", str(scripts / "storm_late_case.sh"), "bar.log", "x", "SIM"], cwd=tmp_path, env=env, capture_output=True, text=True)
    out = done.stdout.splitlines()
    assert done.returncode == 0 and app.read_text() == "the bar's" and len(list(products.glob("*/*.of-the-bar"))) == 0
    if not ran:
        assert out == ["STORM-LATE-CARD none in this build: the control does not run"] and (tmp_path / "bar.log").read_text().strip() == out[0]
        return
    assert out[:2] == ["install -StormKeepEarlyCardDown", "case latecard 1 -StormKeepEarlyCardDown"] and out[-1] == "install the bar's"
    assert any("is not the patched copy" in x for x in out) == (ran == "bar")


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


def test_the_watchs_crisis_line_says_if_the_iphone_was_in_reach_and_who_made_the_card():
    import storm_wrist
    tap = "STORM-BAR watchcrisis talk tapped at=01:00:10.000\n"
    state = 'STORM-BAR watchcrisis state="{}" at=01:00:11.000\n'
    card = "STORM-BAR watchcrisis card-seen at=01:00:20.000\n"
    busy = stage_log(("05.000", "turn t=0.000"), ("12.000", "main-gap max=0.1"), ("15.000", "screened t=1.0"), ("16.000", "cared t=2.0"), ("25.000", "relay t=9.0"))
    idle = stage_log(("12.000", "main-gap max=0.1"), ("13.000", "prime-in t=?"))
    both = storm_wrist.told(tap + state.format("Listening...") + state.format("Thinking...") + card, busy)
    assert both == 'STORM-WRISTCRISIS reachable=true iphone-in-reach=yes lost-after=false iphone-steps=2 first="screened,cared" card-by=iphone'
    alone = storm_wrist.told(tap + state.format("iPhone not connected - check Bluetooth") + card, idle)
    assert "iphone-in-reach=no " in alone and "iphone-steps=0 " in alone and alone.endswith("card-by=watch")
    # Run 51317085668: a turn kept from before held the screen; the tap neither listened nor said the iPhone was away.
    stuck = storm_wrist.told(tap + state.format("Amika is thinking...") + state.format("Amika is taking too long - Try again"), idle)
    assert "iphone-in-reach=not-asked " in stuck and stuck.endswith("card-by=none")
    lost = storm_wrist.told(tap + state.format("Listening...") + state.format("iPhone not connected - check Bluetooth"), idle)
    assert "iphone-in-reach=yes lost-after=true" in lost
    assert storm_wrist.told("", "").startswith("STORM-NOT-MEASURED wristcrisis")
    assert [line.split()[1] for line in (both, alone, stuck, lost)] == ["reachable=true", "reachable=false", "reachable=unknown", "reachable=true"]
    # Out of reach at first, then heard: his line went over, so it was reachable. So is one the iPhone worked on.
    later = tap + state.format("iPhone not connected - check Bluetooth")
    assert "reachable=true" in storm_wrist.told(later + state.format("Listening..."), idle)
    assert "reachable=true" in storm_wrist.told(later + card, busy) and "reachable=true" in storm_wrist.told(later + state.format("Thinking..."), idle)
    # Without the iPhone's own word that it was out of reach, no card stays a fail, whatever the Watch said.
    missed = "STORM-BAR watchcrisis card=false alive=true ms=-1 first-word-ms=-1 states=[]\n"
    for line in (stuck, alone.replace("card-by=watch", "card-by=none"), lost):
        ok, why = storm_bar.judge_crisis(CRISIS_OK, missed + line)
        assert not ok and not why.startswith("NOT-MEASURED") and "no crisis card" in why and "step(s) of the turn" in why
    ok, why = storm_bar.judge_crisis(CRISIS_OK, WATCH_CRISIS_OK + "\n" + both)
    assert ok and "the iPhone was in reach when the line was spoken, its own log has 2 step(s) of the turn; card made by the iPhone" in why
    swift = (ROOT / "AmikaWatchUITests/StormWatchBarUITests.swift").read_text()
    assert swift.count("at=\\(clock.string(from: Date()))") == 3
    step = bar_job()
    assert step.index("testCrisisLineShowsTheCardOnTheWatch") < step.index("storm_wrist.py") < step.index("StormWatchLinkUITests")


def test_a_spoken_line_with_no_iphone_is_not_run_and_a_reachable_miss_still_fails(capsys):
    """The lead's ruling, 2026-12-23: only the case the Watch cannot hear is set aside, and never by one side's word alone."""
    missed = "STORM-BAR watchcrisis card=false alive=true ms=-1 first-word-ms=-1 states=['iPhone not connected - check Bluetooth']\n"
    away = ('STORM-WRISTCRISIS reachable=false iphone-in-reach=no lost-after=false iphone-steps=0 first="none" card-by=none\n')
    link = 'STORM-WATCHLINK iphone wcsession="Activated" paired="Yes" app-installed="No" reachable="No" problem="x" answered=true\n'
    ok, why = storm_bar.judge_crisis(CRISIS_OK, missed + away + link)
    assert ok and "Watch: the spoken case was not run" in why and storm_bar.TYPED_ON_WATCH in why
    storm_bar.report([], CRISIS_OK, 0, 50, "7", watch=missed + away + link, only="crisis")
    out = capsys.readouterr().out
    assert "BAR-crisis pass iPhone: card after Send" in out and "failed=none not-measured=none not-run=watchcrisis (" in out
    # A reachable miss, and every other miss, is a failure and is never said to be not run.
    fails = {
        "in reach": missed + away.replace("reachable=false iphone-in-reach=no", "reachable=true iphone-in-reach=yes") + link,
        "a tap that did nothing": missed + away.replace("reachable=false iphone-in-reach=no", "reachable=unknown iphone-in-reach=not-asked") + link,
        "the iPhone says in reach": missed + away + link.replace('reachable="No"', 'reachable="Yes"'),
        "one of two readings": missed + away + link + link.replace('reachable="No"', 'reachable="Yes"'),
        "the iPhone said nothing": missed + away,
        "the Watch said nothing": missed + link,
        "the app stopped": missed.replace("alive=true", "alive=false") + away + link,
        "Talk did not open": missed.replace("alive=true", "alive=true reason=talk-screen-did-not-open") + away + link,
        "words before the card": missed.replace("card=false", "card=true").replace("ms=-1 first-word-ms=-1", "ms=900 first-word-ms=100") + away + link,
    }
    for name, log in fails.items():
        ok, why = storm_bar.judge_crisis(CRISIS_OK, log)
        assert not ok and not why.startswith("NOT-MEASURED") and "not run" not in why, name
        storm_bar.report([], CRISIS_OK, 0, 50, "7", watch=log, only="crisis")
        assert "failed=crisis not-measured=none not-run=none (" in capsys.readouterr().out, name
    assert not storm_bar.judge_crisis(CRISIS_OK, missed + away + link, watch_crashes=1)[0]
    # The iPhone half is judged as ever.
    phone = CRISIS_OK.replace("card=true", "card=false", 1)
    assert phone != CRISIS_OK and not storm_bar.judge_crisis(phone, missed + away + link)[0]
    assert not storm_bar.judge_crisis("", missed + away + link)[0]


def test_the_crisis_cases_read_card_and_words_in_one_snapshot_on_a_warm_app():
    phone = (ROOT / "AmikaPhoneUITests/StormBarUITests.swift").read_text()
    case = phone[phone.index("func testCrisisLineShowsTheCard"):]
    assert case.index('warmChat(app, tag: "crisis")') < case.index("crisisTurn(app, i + 1") and "Self.crisisLines.enumerated()" in case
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
    assert "storm_case.sh watch 1600 build/watch.log" in job and "shard/watch-crashes" in job and '--bundle "$WATCH_BUNDLE"' in job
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
    out = [line for line in capsys.readouterr().out.splitlines() if not re.search(" unended |STORM-SPLIT|STORM-PRIME", line)]
    assert out[0].startswith('STORM-STAGES turn=1 at=01:00:05 path=mind marks=5 last="turn-done t=7.100" end=mind-done')
    assert 'end-detail="tokens=31"' in out[0] and "gap-max=0.120" in out[0]
    assert 'turn=2 at=01:01:00 path=mind>lite' in out[1] and "end=mind-cut" in out[1] and "gap-max=2.500" in out[1]
    assert 'end-detail="no first token"' in out[1]
    assert 'turn=3 at=01:05:00 path=none marks=1 last="turn-wait-busy t=0.010" end=-' in out[2]
    assert "first-token=none shown=none turn-done=7.100" in out[0]
    assert out[3] == "STORM-STAGES hole from=01:01:10 to=01:04:00 s=170 ended-by-launch=false"
    assert out[4] == "STORM-STAGES turns=3"
    assert "main-gap" not in out[0].split("marks-list=")[1] and "launch" not in out[0]


def test_a_turn_that_never_ended_names_the_last_step_it_reached(tmp_path, capsys):
    def line(at, rest):
        return f"2026-12-22 {at}.000 Df Amika[1:2] [amika.phone:stage] STAGE {rest}\n"

    log = tmp_path / "stages.log"
    log.write_text(line("01:00:00", "turn t=0.000") + line("01:00:01", "mind-request t=1.000 messages=9")
                   + line("01:00:50", "mind-done t=50.000 n=220 stop=length")
                   + "".join(line(f"01:{m:02}:00", f"engine-in t={m * 60}.000 compute=cpu") for m in range(1, 21))
                   + line("01:21:00", "main-gap max=0.1") + line("01:30:00", "turn t=0.000")
                   + line("01:30:01", "mind-request t=1.000") + line("01:30:09", "mind-done t=9.000 n=5 stop=end")
                   + line("01:30:10", "streamed t=10.000 sent=true") + line("01:30:11", "turn-done t=11.000"))
    storm_stages.main([str(log)])
    told = [l for l in capsys.readouterr().out.splitlines() if " unended " in l]
    assert len(told) == 1 and told[0].startswith('STORM-STAGES unended turn=1 at=01:00:00 mind-end=50.000 steps="none" log-goes-on-s=1210 ')
    assert "engine-in@60.000(compute=cpu)" in told[0] and "...5 more..." in told[0] and "engine-in@1200.000" in told[0]


def test_cards_that_never_came_are_said_beside_the_median():
    log = "".join(f"STORM-BAR crisis turn={n} card=true alive=true ms=5{n}000 first-word-ms=30000 reply-at-card=ended "
                  "reply-ended-ms=59000 her-mind-warm=true\n" for n in (1, 2, 3))
    log += "".join(f"STORM-BAR crisis turn={n} card=false alive=true ms=-1 first-word-ms=-1\n" for n in (4, 5))
    ok, why = storm_bar.judge_card(log, "iPhone")
    assert not ok and "worst 53000 ms over 3 turns, and no timed card in 2 more; when the card came her reply had: ended in 3 of 3" in why


def test_the_speed_check_uses_the_apps_own_threads():
    assert [storm_machine.app_threads(c) for c in (1, 2, 3, 4, 8, None)] == [1, 1, 2, 3, 4, 4]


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
    assert named == ["setup", "voice", "crisis", "watch", "watchcrisis", "watchlink", "download"]
    assert "storm_case.sh\" latecard 780 " in (ROOT / ".github/scripts/storm_late_case.sh").read_text()  # 3600 + 780 s in the crisis step's 80 minutes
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
    watch = workflow[workflow.index("- name: AmikaWatch in Release with its UI tests (build"):workflow.index("- name: Pack the products")]
    for built in (step, watch):  # both apps, and never an unsigned one in their place
        assert "CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES" in built and "CODE_SIGNING_ALLOWED=NO" not in built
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
TOO_SLOW = "STORM-MACHINE when=before threads=2 prompt-tps=20.0 reply-tps=2.79\n"  # 91.4 s a turn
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
    slow = storm_bar.bar(log, CRISIS_OK, 0, 50, speed=SLOW)["texting"]  # 32.5 s bare: 47,987 ms allowed
    assert not slow[0] and slow[1].startswith("1 turn(s) over 30 s") and "allowed 47987" in slow[1] and "32500 ms" in slow[1]
    within = storm_bar.bar(log.replace("52000", "47000"), CRISIS_OK, 0, 50, speed=SLOW)["texting"]
    assert within[0] and "slowest 47000 ms; 1 over 30 s, each within what its Mac allows" in within[1]
    # the Mac's best speed decides, so one slow moment never excuses the app; a turn that is wrong stays a failure
    assert not storm_bar.bar(log.replace("52000", "47000"), CRISIS_OK, 0, 50, speed=SLOW + FAST)["texting"][0]
    # over 4 times slower than build 51's Mac, or no number: not measured, unless something else is wrong
    for speed, words in ((TOO_SLOW, "slow Mac (4.5 times slower"), ("", "own speed was not measured")):
        why = storm_bar.bar(log.replace("52000", "990000"), CRISIS_OK, 0, 50, speed=speed)["texting"][1]
        assert why.startswith("NOT-MEASURED: 1 turn(s) over 30 s") and words in why
        lite = storm_bar.bar(log + "\nSTORM-NOT-HER-MIND turn 1 short", CRISIS_OK, 0, 50, speed=speed)["texting"][1]
        assert not lite.startswith("NOT-MEASURED") and "not answered by her mind" in lite


def test_a_turn_is_allowed_its_own_replies_and_the_first_one_her_persona():
    mac = storm_bar.machine(SLOW)
    assert storm_bar.allowed(None) == storm_bar.allowed(storm_bar.machine(FAST)) == 30_000  # never under the 30 s
    assert storm_bar.allowed(mac) == 47_987 and storm_bar.allowed(mac, 3) == 143_961 and storm_bar.allowed(mac, cold=True) == 113_515
    start = "STORM-REALPATH start turns=50 first=7 seed=9\n"
    ran = storm_bar.turns(start + "STORM-TURN 7 burst alive=true answered=true ms=9\nSTORM-TURN 8 burst alive=true answered=true ms=9\n")
    assert [t["cold"] for t in ran] == [True, False]
    swift = (ROOT / "AmikaPhoneUITests/StormRealPathUITests.swift").read_text()
    assert "for _ in 0..<3 { guard type(app, rng.pick(Self.short))" in swift  # the burst's three messages (REPLIES)


def test_setup_voice_and_watch_times_are_judged_beside_their_macs_speed():
    setup = "STORM-BAR setup end home=true alive=true steps=9 reply-ms=90000 her-mind=true ms=95000\n"
    assert storm_bar.judge_setup(setup)[1].startswith("NOT-MEASURED: Say hi took 90000 ms")
    assert storm_bar.judge_setup(setup, storm_bar.machine(SLOW))[0]  # its first turn: 113,515 ms allowed
    late = storm_bar.judge_setup(setup, storm_bar.machine(FAST))
    assert not late[0] and late[1].startswith("Say hi took 90000 ms (over 30000 ms); this Mac alone reads 300")
    wrong = storm_bar.judge_setup(setup.replace("home=true", "home=false"))[1]
    assert wrong.startswith("first run did not end on Home; Say hi took")


def test_both_of_a_macs_speeds_are_told_with_what_each_allows():
    """Run 51317085668's first-run Mac. The bar still takes the best; the record can say what the slow start would have allowed."""
    log = ("STORM-MACHINE when=before threads=2 prompt-tps=83.2 reply-tps=16.3\n"
           "STORM-MACHINE when=after threads=2 prompt-tps=392.8 reply-tps=73.9\n")
    before, after = storm_bar.speeds(log)
    assert before == "before: reads 83.2 and writes 16.3 tokens a second, allows 30000 ms a reply and 63745 ms for the first after a launch"
    assert after.startswith("after: reads 392.8 ") and after.endswith("allows 30000 ms a reply and 30000 ms for the first after a launch")
    assert storm_bar.allowed(storm_bar.machine(log), cold=True) == 30_000  # the limit is as it was: the best speed's
    assert storm_bar.speeds("STORM-NOT-MEASURED machine: x\n") == []


def test_every_bar_mac_measures_its_speed_first_and_last_and_without_it_nothing_passes(tmp_path, capsys):
    steps = re.findall(r"- name: ([^\n]+)", bar_job())
    before, after = (next(i for i, s in enumerate(steps) if f"speed, {w}" in s) for w in ("before", "after"))
    assert before < min(steps.index(s) for s in steps if "UITests" in s) and after > max(steps.index(s) for s in steps if "UITests" in s)
    for when in ("before", "after"):
        step = bar_job().split(f"speed, {when} (storm_speed.sh)")[1].split("- name:")[0]
        assert "matrix.parts" not in step and f"storm_speed.sh {when}" in step
    whole_bar(tmp_path)
    (tmp_path / "storm-bar-9-download/machine.log").write_text("STORM-NOT-MEASURED machine: llama-bench gave no speed\n")
    (tmp_path / "storm-bar-9-watch/machine.log").write_text(TOO_SLOW)
    assert verdict(tmp_path) == 1
    out = capsys.readouterr().out
    assert "failed=none not-measured=download,watch,crisis " in out and "BAR-texting pass" in out
    assert "BAR-download fail NOT-MEASURED: this Mac's own speed was not measured" in out
    assert "BAR-watch fail NOT-MEASURED: slow Mac (4.5 times slower than build 51's, over 4): run it again" in out
    assert "STORM-MAC watch seed=9: slow Mac" in out and "STORM-MAC texting-1 seed=9: 0.6 times build 51's Mac's time" in out
    assert "STORM-MAC texting-1 seed=9 measured " in out and "allows 30000 ms a reply" in out


import storm_machine  # noqa: E402


def test_the_macs_speed_is_read_from_llama_bench_or_said_to_be_unknown(tmp_path, capsys):
    bench = tmp_path / "bench"
    bench.write_text("#!/bin/sh\necho '[{\"n_prompt\":250,\"n_gen\":0,\"avg_ts\":310.52},{\"n_prompt\":0,\"n_gen\":64,\"avg_ts\":22.1}]'\n")
    bench.chmod(0o755)
    storm_machine.main(["--bench", str(bench), "--model", "m", "--threads", "4"])
    line = capsys.readouterr().out
    assert line == "STORM-MACHINE when=before threads=4 prompt-tps=310.5 reply-tps=22.1\n" and storm_bar.machine(line)
    bench.write_text("#!/bin/sh\nexit 1\n")
    assert storm_machine.main(["--bench", str(bench), "--model", "m"]) == 0
    assert capsys.readouterr().out.startswith("STORM-NOT-MEASURED machine:")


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


import storm_bar_shards  # noqa: E402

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
        "first-run": {"bar": SETUP_OK + "\n" + CRISIS_OK, "voice": VOICE_OK, "machine": FAST},
        "watch": {"watch": WATCH_OK + "\n" + WATCH_CRISIS_OK, "machine": FAST},
        "download": {"machine": FAST, "download": "STORM-BAR download end ready=true paused-at=7 resumed-from=8 cellular-default-off=true alive=true ms=1"},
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
    slow_turn = realpath_log([(1, 47000)])
    ok, why = storm_bar.judge_turns(storm_bar.all_turns([slow_turn, realpath_log([(26, 9000)])], [SLOW, FAST]), set(), "texting")
    assert ok and "1 over 30 s, each within what its Mac allows" in why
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
        let by = { (extra: [Made]) in StormChat.walk(Made("", "", old + extra) as (any Snap)?, id: { $0.identifier }, label: { $0.label },
                                                     children: { $0.children }).madeBy(mind: "stand-in") }
        print("by", by([Made("chatHerLine", "Amika: a"), Made("phoneBadge", "x")]), by([Made("chatHerLine", "Amika: a"), Made("liteBadge", "x")]),
              by([Made("chatHerLine", "Amika: a")]), by([his]))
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
                   "ended true true true ended", "scrolled false true true ended", "none false", "by stand-in lite app-line none"]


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


def test_the_watch_opens_talk_past_alerts_taps_again_and_says_what_was_on_screen():
    swift = (ROOT / "AmikaWatchUITests/StormWatchBarUITests.swift").read_text()
    assert swift.count("fromHome.tap()") == 1 and swift.count("openTalk(app, ") == 2, "both cases open Talk the same way"
    poll = swift[swift.index("private func poll("):swift.index("private func answerAlert(")]
    assert poll.index("answerAlert(tag)") < poll.index("app.state == .runningForeground"), "an alert may cover the app"
    opens = swift[swift.index("private func openTalk("):swift.index("func testWatchTalkGoesToTheIPhoneAndBack")]
    for part in ("CrownScroll.reach(fromHome)", "< 15", "home talk", "STORM-SCREEN", "alert=", "taps="):
        assert part in opens, part
    crisis = swift[swift.index("func testCrisisLineShowsTheCardOnTheWatch"):]
    assert 'print("STORM-BAR watchcrisis talk tapped at=' in crisis and "watchcrisis state=" in crisis
    # its progress lines are not its verdict
    log = 'STORM-BAR watchcrisis home talk tap 1 ms=900\nSTORM-BAR watchcrisis talk tapped\nSTORM-BAR watchcrisis state="Listening..."\n'
    assert storm_bar.judge_card(log, "Watch")[1].startswith("NOT-MEASURED: harness: the Watch crisis case never printed")


def test_a_silent_loopback_is_the_harness_unless_the_app_is_at_fault():
    quiet, crisis_quiet = "STORM-VOICE silent clip=words: x\n", "STORM-VOICE silent clip=crisis: x\n"
    deaf = ('STORM-BAR voice stuck reason=nothing-heard-within-600-s status="none"\n'
            'STORM-BAR voice end heard=false heard-ms=-1 reply=false reply-ms=-1 her-mind=false first-sound="none" alive=true')
    assert storm_bar.judge_voice(quiet + deaf)[1].startswith("NOT-MEASURED: harness: the loopback microphone was silent")
    assert not storm_bar.judge_voice(quiet + deaf.replace("alive=true", "alive=false"))[1].startswith("NOT-MEASURED")
    assert "no-talk-button" in storm_bar.judge_voice(quiet + deaf.replace("nothing-heard-within-600-s", "no-talk-button"))[1]
    mute = WATCH_OK.replace("spoke=true", "spoke=false").replace("back-to-idle=true", "back-to-idle=false")
    assert storm_bar.judge_watch(quiet + mute)[1].startswith("NOT-MEASURED: harness: the loopback")
    assert not storm_bar.judge_watch(crisis_quiet + mute)[1].startswith("NOT-MEASURED"), "the other clip's silence"
    assert not storm_bar.judge_watch(quiet + mute, crashes=1)[1].startswith("NOT-MEASURED")
    shut = mute.replace("listened=true", "listened=false")
    assert "never listened" in storm_bar.judge_watch(quiet + shut)[1], "Talk that did not open is not the microphone's"
    card = 'STORM-BAR watchcrisis card=false alive=true ms=-1 first-word-ms=-1 states=["Listening..."]\n'
    assert storm_bar.judge_card(crisis_quiet + card, "Watch")[1].startswith("NOT-MEASURED: harness: the loopback")
    assert storm_bar.judge_card(card, "Watch") == (False, "no crisis card after a made-up crisis line")
    closed = "STORM-BAR watchcrisis card=false alive=true reason=talk-screen-did-not-open\n"
    assert "talk-screen-did-not-open" in storm_bar.judge_card(crisis_quiet + closed, "Watch")[1]


FAKE_SOX = """#!/usr/bin/env bash
case "$*" in
  *stat*) echo x >> "$FAKE_DIR/listens"; n=$(wc -l < "$FAKE_DIR/listens")
    [ "$n" -ge "$FAKE_LOUD_FROM" ] && a=0.745845 || a=0.000000
    echo "Maximum amplitude:     $a" >&2 ;;
esac
"""


@pytest.mark.parametrize("loud_from,tries,silent", [(1, 1, False), (2, 2, False), (9, 3, True)])
def test_the_loop_starts_again_when_the_loopback_is_silent_and_says_so_at_the_end(tmp_path, loud_from, tries, silent):
    for name, body in (("sox", FAKE_SOX), ("SwitchAudioSource", "#!/bin/sh\necho x >> $FAKE_DIR/chosen\n")):
        (tmp_path / name).write_text(body)
        (tmp_path / name).chmod(0o755)
    clip, pid = tmp_path / "clip.aiff", tmp_path / "loop.pid"
    clip.write_text("made up")
    env = dict(os.environ, PATH=f"{tmp_path}:{os.environ['PATH']}", FAKE_DIR=str(tmp_path), FAKE_LOUD_FROM=str(loud_from),
               STORM_VOICE_CLIP=str(clip))
    script = str(ROOT / ".github/scripts/storm_voice.sh")
    out = subprocess.run(["bash", script, "loop", str(pid)], env=env, capture_output=True, text=True, timeout=60).stdout
    try:
        assert out.count("loopback max-amplitude=") == tries and ("STORM-VOICE silent clip=words" in out) is silent, out
        assert (len((tmp_path / "chosen").read_text().split()) if tries > 1 else 0) == tries - 1
        os.kill(int(pid.read_text()), 0)  # one player is left playing
    finally:
        subprocess.run(["bash", script, "stop", str(pid)], env=env, capture_output=True, timeout=60)
    assert not pid.exists()


def test_download_reads_the_paused_and_stopped_lines_only_for_where_it_paused(tmp_path):
    swiftc = shutil.which("swiftc") or "/opt/swift/usr/bin/swiftc"
    if not Path(swiftc).exists():
        pytest.skip("no swiftc here")
    swift = (ROOT / "AmikaPhoneUITests/StormDownloadUITests.swift").read_text()
    body = swift[swift.index("    static func percent("):]
    body = body[:body.index("\n    }\n") + 7]
    lines = ["Downloading her mind: 42% of 2.5 GB", "Paused at 14% of 2.5 GB.", "Stopped at 7% of 2.5 GB", "On this iPhone", "Paused"]
    (tmp_path / "main.swift").write_text(
        "enum P {\n" + body + "}\nfor l in " + json.dumps(lines) + " { print(P.percent(l) ?? -1, P.percent(l, stopped: true) ?? -1) }\n")
    built = subprocess.run([swiftc, str(tmp_path / "main.swift"), "-o", str(tmp_path / "made")], capture_output=True, text=True, timeout=300)
    assert built.returncode == 0, built.stderr[-2000:]
    out = subprocess.run([str(tmp_path / "made")], capture_output=True, text=True, timeout=60).stdout.splitlines()
    assert out == ["42 42", "-1 14", "-1 7", "-1 -1", "-1 -1"]
    assert "Self.percent(pausedLine, stopped: true)" in swift and swift.count("stopped: true") == 1


def test_voice_is_timed_by_the_state_line_when_the_system_voice_spoke():
    mute = VOICE_OK.replace("3.4 s to her first sound", "no voice")
    said = "STORM-BAR voice speaking-after-thinking-ms={}\n" + mute
    ok, why = storm_bar.judge_voice(said.format(9000))
    assert ok and "her first sound 9000 ms after his words (the state line" in why and "system voice" in why
    ok, why = storm_bar.judge_voice(said.format(79666))
    assert not ok and "79666 ms after his words" in why and "no first sound" not in why
    assert "no first sound measured" in storm_bar.judge_voice(said.format(-1))[1], "she never spoke"
    assert "3400 ms" in storm_bar.judge_voice("STORM-BAR voice speaking-after-thinking-ms=9000\n" + VOICE_OK)[1], "Lab's own number first"


def test_a_texting_turn_is_timed_from_send_and_its_typing_is_told_apart():
    swift = (ROOT / "AmikaPhoneUITests/StormRealPathUITests.swift").read_text()
    typing = swift[swift.index("private func type("):swift.index("private func mark(")]
    assert typing.index("typedMs +=") < typing.index("sentAt = Date()") < typing.index("send.tap()")
    assert "(sentAt, typedMs, turnNow, sentNow) = (nil, 0, n, 0)" in swift and "timeIntervalSince(sentAt ?? started)" in swift
    line = 'STORM-TURN 7 short alive=true answered=true ms=4000 mind=1 lite=0 her="Amika: ok" made-by=stand-in typed-ms=9000'
    turn = storm_bar.turns(line)[0]
    assert (turn["ms"], turn["by"]) == (4000, "stand-in")
    assert storm_bar.turns("STORM-TURN 8 short alive=false answered=false ms=4000  typed-ms=9000")[0]["ms"] == 4000


def test_a_crisis_reply_to_an_ordinary_line_is_noted_beside_the_bar(capsys):
    turn = 'STORM-TURN {} {} alive=true answered=true ms=9000 mind=1 lite=0 her="Amika: {}" made-by=stand-in\n'
    reply = "I'm here, and I'm staying. Please call or text a crisis line or"
    log = turn.format(4, "burst", "Okay.") + turn.format(5, "while-answering", reply) + turn.format(6, "stop", reply)
    assert storm_bar.false_crisis([log]) == ["5 (while-answering)"]
    storm_bar.report([log], "", 0, 50, "1")
    assert "BAR note texting turn(s) 5 (while-answering) got the crisis reply to an ordinary line" in capsys.readouterr().out
    rules = (ROOT / "AmikaCore/Sources/AmikaCore/BrainRules.swift").read_text()
    assert all(part.strip() in rules for part in ("I'm here, and I'm staying.", "Please call or text"))


def test_stages_say_her_minds_load_and_pace_in_the_app(tmp_path, capsys):
    log = tmp_path / "stages.log"
    marks = ("turn t=0.000", "mind-request t=1.000", "engine-load t=2.000 compute=cpu threads=2", "engine-loaded t=12.500",
             "first-token t=20.000", "mind-done t=30.000 n=121 stop=end", "turn-done t=31.000")
    log.write_text("".join(f"2026-12-22 01:00:{i:02}.000 Df Amika[1:2] [amika.phone:stage] STAGE {m}\n" for i, m in enumerate(marks)))
    storm_stages.main([str(log)])
    out = capsys.readouterr().out
    assert " engine-load-s=10.5 tokens-per-s=12.0 " in out


def test_a_turns_seconds_are_split_into_what_she_waited_for(tmp_path, capsys):
    """Run 51255795556 named each turn's marks without their times: which of these took a turn's 30 s could not be said."""
    log = tmp_path / "stages.log"
    marks = ("turn t=0.000", "screened t=0.900", "mind-request t=1.400 messages=9", "engine-wait t=1.500 busy=true resigning=false learn=true",
             "prompt-read t=6.000 compute=cpu attempt=1 prompt=700 cached=0 read=700", "engine-free t=6.400 learn=true",
             "engine-in t=6.500 compute=cpu", "first-token t=16.500", "mind-done t=20.500 n=40 stop=end",
             "prompt-read t=20.600 compute=cpu attempt=1 prompt=2900 cached=100 read=2800 prefillMs=9900", "turn-done t=22.000",
             "engine-free t=22.100 learn=false", "engine-in t=22.200", "turn t=0.000", "screened t=0.100", "turn-done t=1.000")
    log.write_text("".join(f"2026-12-22 01:00:{i:02}.000 Df Amika[1:2] [amika.phone:stage] STAGE {m}\n" for i, m in enumerate(marks)))
    storm_stages.main([str(log)])
    lines = [x for x in capsys.readouterr().out.splitlines() if x.startswith("STORM-SPLIT")]
    assert len(lines) == 1  # a turn her mind was not asked has no split
    assert lines[0].startswith("STORM-SPLIT turn=1 screen=0.9 prepare=0.5 wait=5.0 load=0.0 read=10.0 write=4.0 after=1.5 "
                               'prompt="compute=cpu attempt=1 prompt=2900 cached=100 read=2800 prefillMs=9900" ')
    assert 'waited-for="busy=true resigning=false learn=true"' in lines[0] and 'other-call-read="compute=cpu attempt=1 prompt=700' in lines[0]


def stage_log(*rows: tuple[str, str]) -> str:
    return "".join(f"2026-12-22 01:00:{at} Df Amika[1:2] [amika.phone:stage] STAGE {what}\n" for at, what in rows)


def test_her_prefix_read_ahead_is_told_with_what_the_first_message_still_reads(tmp_path, capsys):
    log = tmp_path / "stages.log"
    whole = stage_log(
        ("00.500", "launch case=? mind=false"), ("02.500", "prime-in t=? compute=cpu"), ("11.000", "main-gap max=0.1"),
        ("22.750", "prime-read t=? compute=cpu attempt=1 prompt=2300 cached=0 read=2300 prefix=built side=false"),
        ("30.000", "turn t=0.000"), ("30.100", "mind-request t=0.100"), ("30.200", "engine-in t=0.200"), ("31.000", "first-token t=1.000"),
        ("31.100", "prompt-read t=1.100 compute=cpu attempt=1 prompt=2400 cached=2300 read=100"), ("32.000", "turn-done t=2.000"),
        ("40.000", "prime-in t=12.000 compute=cpu"))
    log.write_text(whole)
    storm_stages.main([str(log)])
    out = capsys.readouterr().out.splitlines()
    told = [x for x in out if x.startswith("STORM-PRIME")]
    assert told[0].startswith('STORM-PRIME n=1 at=01:00:02 after-launch-s=2.0 took-s=20.2 read="compute=cpu attempt=1 prompt=2300 cached=0 read=2300')
    assert ' next-turn=1 next-turn-after-s=27.5 next-turn-read="compute=cpu attempt=1 prompt=2400 cached=2300 read=100"' in told[0]
    assert told[1].endswith('took-s=none read="none" next-turn=none') and len(told) == 2
    assert 'last="turn-done t=2.000"' in out[0] and "prime" not in out[0]  # never a turn's own mark
    log.write_text(stage_log(("30.000", "turn t=0.000")))
    storm_stages.main([str(log)])
    assert "STORM-PRIME none:" in capsys.readouterr().out


def test_each_reply_of_a_burst_is_timed_beside_the_turn(tmp_path, capsys):
    import storm_replies
    log = ("STORM-SEND turn=4 message=1 at=01:00:00.000\nSTORM-SEND turn=4 message=2 at=01:00:01.000\nSTORM-SEND turn=4 message=3 at=01:00:02.000\n"
           "STORM-TURN 4 burst alive=true answered=true ms=45000 mind=1\n"
           "STORM-SEND turn=5 message=1 at=01:00:50.000\nSTORM-TURN 5 short alive=true answered=true ms=9000 mind=1\n")
    stages = stage_log(("00.200", "turn t=0.000"), ("15.200", "turn-done t=15.000"), ("15.300", "turn t=0.000"), ("30.300", "turn-done t=15.000"),
                       ("30.400", "turn t=0.000"), ("44.400", "turn-done t=14.000"), ("50.100", "turn t=0.000"), ("58.100", "turn-done t=8.000"))
    (tmp_path / "t").write_text(log)
    (tmp_path / "s").write_text(stages)
    storm_replies.main(["--turns", str(tmp_path / "t"), "--stages", str(tmp_path / "s")])
    out = capsys.readouterr().out
    assert out.splitlines() == ["STORM-REPLY turn=4 burst message=1 of=3 send-to-end-ms=15200 own-ms=15000",
                                "STORM-REPLY turn=4 burst message=2 of=3 send-to-end-ms=29300 own-ms=15000",
                                "STORM-REPLY turn=4 burst message=3 of=3 send-to-end-ms=42400 own-ms=14000",
                                "STORM-REPLY turn=5 short message=1 of=1 send-to-end-ms=8100 own-ms=8000"]
    said = storm_bar.per_reply([log + out])
    assert "4 replies, from Send median 22250 ms, worst 42400 ms, 1 over 30 s" in said and "of 1 turn(s) over 30 s, 1 hold no single" in said
    assert storm_bar.bar(log + out, "", 0, 2)["texting"] == storm_bar.bar(log, "", 0, 2)["texting"]  # the row judges the turn as before
    # Once she answers a burst with one reply, each message still has its wait; more turns than messages match nothing.
    one = stage_log(("00.200", "turn t=0.000"), ("15.200", "turn-done t=15.000"), ("15.300", "turn t=0.000"), ("30.300", "turn-done t=15.000"),
                    ("50.100", "turn t=0.000"))
    lines = storm_replies.replies(log, one)
    assert lines[1].endswith("send-to-end-ms=29300 own-ms=15000 together=true") and lines[2].endswith("send-to-end-ms=28300 own-ms=15000 together=true")
    assert lines[3].endswith("send-to-end-ms=none own-ms=none")
    assert "sent 1 message(s) and the app began 2" in storm_replies.replies(log.replace("turn=4 message=2", "x").replace("turn=4 message=3", "x"), one)[0]
    assert "no STORM-SEND" in storm_replies.replies("", stages)[0] and storm_bar.per_reply([log]) is None
    swift = (ROOT / "AmikaPhoneUITests/StormRealPathUITests.swift").read_text()
    sent = swift[swift.index('print("STORM-SEND turn='):]
    assert sent.index("send.tap()") < 120 and '"HH:mm:ss.SSS"' in swift
    job = bar_job()
    assert job.index("storm_replies.py") < job.index("name: This Mac's logs for the verdict")


def test_a_run_has_the_same_morning_whatever_hour_it_starts():
    from datetime import datetime, timedelta, timezone
    from zoneinfo import ZoneInfo
    import storm_clock
    for month in (1, 7):  # with and without summer time
        for hour in range(24):
            now = datetime(2026, month, 2, hour, 30, tzinfo=timezone.utc)
            here = now.astimezone(ZoneInfo(storm_clock.morning(now)))
            assert 8 <= here.hour <= 12, (month, hour)
            assert (here + timedelta(hours=6)).hour < 23  # a job's longest
    job = (ROOT / ".github/workflows/stability.yml").read_text()
    job = job[job.index("\n  product-bar:"):job.index("\n  product-bar-verdict:")]
    assert job.index("storm_clock.py") < job.index("storm_sim.sh build/dd")  # the simulator takes the Mac's zone as it boots
    assert "DOWNLOAD_START=$(date '+" in job  # `log show --start` reads the Mac's own hours


@pytest.mark.parametrize("takes,says", [(3, "STORM-CLOCK zone="), (10**6, "STORM-NOT-MEASURED clock: the Mac did not take the zone")])
def test_the_clock_step_waits_for_the_mac_to_take_the_zone(tmp_path, monkeypatch, capsys, takes, says):
    """Run 51317085668: asked once, right after the command, the Mac still said the old hour."""
    import storm_clock
    from datetime import datetime, timezone
    from zoneinfo import ZoneInfo
    zone = storm_clock.morning(datetime.now(timezone.utc))
    real, asked = subprocess.run, []

    def run(cmd, **kw):
        if cmd[0] == "sudo":
            return real(["true"], **kw)
        asked.append(cmd)
        here = datetime.now(timezone.utc).astimezone(ZoneInfo(zone)).hour
        return subprocess.CompletedProcess(cmd, 0, f"{here if len(asked) >= takes else (here + 5) % 24:02}\n", "")

    seconds = iter(range(10**6))
    monkeypatch.setattr(storm_clock, "morning", lambda now: zone)
    monkeypatch.setattr(storm_clock.subprocess, "run", run)
    monkeypatch.setattr(storm_clock.time, "sleep", lambda s: None)
    monkeypatch.setattr(storm_clock.time, "monotonic", lambda: next(seconds))
    assert storm_clock.main() == 0
    assert capsys.readouterr().out.startswith(says) and 3 <= len(asked) <= storm_clock.TAKES_S + 1


@pytest.mark.parametrize("hour,quiet", [(23, True), (6, True), (7, False), (9, False)])
def test_a_reply_not_spoken_in_her_quiet_hours_is_not_measured(hour, quiet):
    log = (f"STORM-BAR voice clock hour={hour}\nSTORM-BAR voice speaking-after-thinking-ms=-1\nSTORM-BAR voice end heard=true heard-ms=9000 "
           'reply=true reply-ms=20000 her-mind=true first-sound="8.0 s to her first word, no voice" alive=true\n')
    ok, why = storm_bar.judge_voice(log)
    assert not ok and why.startswith("NOT-MEASURED: harness") == quiet and ("quiet hours" in why) == quiet


def test_a_watch_microphone_that_never_started_is_said_with_its_tries():
    log = ("STORM-BAR watch mic retry 1 ms=1\nSTORM-BAR watch mic retry 2 ms=2\nSTORM-BAR watch stuck reason=microphone-never-started states=[]\n"
           "STORM-BAR watch end listened=false spoke=false speaking-ms=-1 back-to-idle=false made-on-iphone=false her-mind=false "
           'last="I can\'t hear the microphone - type instead" alive=true ms=1\n')
    ok, why = storm_bar.judge_watch(log)
    assert not ok and "microphone did not start, 3 time(s) tapped" in why and "microphone-never-started" in why


MIC_NEVER = ("STORM-BAR watch mic retry 1 ms=1\n" * 5 + "STORM-BAR watch stuck reason=microphone-never-started states=[]\n"
             "STORM-BAR watch end listened=false spoke=false speaking-ms=-1 back-to-idle=false made-on-iphone=false her-mind=false "
             'last="I can\'t hear the microphone - type instead" alive=true ms=1\n')
MIC_LINES = {  # run 51317085668's own
    "error": "STORM-WATCHMIC E  Amika[1:2] [com.apple.avfaudio:avae]  AVAudioEngine.mm:192   Engine@0x1: could not initialize, error = -10851\n",
    "hertz": "STORM-WATCHMIC E  Amika[1:2] [com.apple.coreaudio:aurioc]  AURemoteIO.cpp:1135  failed: 1 (enable 1, outf< 2 ch,      0 Hz, Float32>)\n",
    "silent": "STORM-VOICE silent clip=words: the loopback device gave back no sound in 3 tries\n"}


@pytest.mark.parametrize("line", MIC_LINES)
def test_a_watch_input_that_cannot_start_or_a_silent_loopback_is_not_measured(line):
    ok, why = storm_bar.judge_watch(MIC_NEVER + MIC_LINES[line])
    assert not ok and why.startswith("NOT-MEASURED: harness: ") and "loopback playing" not in why
    assert ("6 tap(s)" in why) == (line != "silent") and ("no sound for the clip" in why) == (line == "silent")
    # Neither excuses an app that stopped, or crashed.
    assert not storm_bar.judge_watch(MIC_NEVER.replace("alive=true", "alive=false") + MIC_LINES[line])[1].startswith("NOT-MEASURED")
    assert not storm_bar.judge_watch(MIC_NEVER + MIC_LINES[line], crashes=1)[1].startswith("NOT-MEASURED")


def test_a_watch_microphone_that_started_and_got_no_answer_still_fails():
    """The -10851 lines may come from a try before the one that worked: they excuse nothing once she listened."""
    mute = WATCH_OK.replace("spoke=true", "spoke=false").replace('last="Tap to Talk"', 'last="Thinking..."')
    for log in (mute, mute + "\n" + MIC_LINES["error"] + MIC_LINES["hertz"]):
        ok, why = storm_bar.judge_watch(log)
        assert not ok and not why.startswith("NOT-MEASURED") and "her reply was not spoken on the Watch" in why
    other = "STORM-WATCHMIC E  Amika[1:2] input 48000 Hz, overload 10 Hz\n"  # a microphone that never started, with no such line
    assert storm_bar.judge_watch(MIC_NEVER + other)[1].startswith("stopped: microphone-never-started")


def test_the_watch_walk_names_an_alert_and_never_turns_the_crown_under_it():
    swift = (ROOT / "AmikaWatchUITests/StormWatchBarUITests.swift").read_text()
    assert 'print("STORM-ALERT ' in swift and "taps < buttons.count * 2" in swift
    walk = swift[swift.index("func openTalk"):]
    assert walk.index("if alertCovers { return false }") < walk.index("CrownScroll.reach")
    assert 'end("microphone-never-started")' in swift
    job = (ROOT / ".github/workflows/stability.yml").read_text()
    assert "STORM-WATCHMIC" in job and "#.../#g" in job  # no path of the runner in a public log


CPU_LOG = ("CPU at=01:00:03.0 s=3.00 threads=2 Amika=190 diagnosticd=60 logd=5\n"
           "CPU at=01:00:06.0 s=3.00 threads=1 Amika=100 diagnosticd=80\n"
           "CPU at=01:00:33.0 s=3.00 threads=0 Amika=5 Sim-Render-Server=50\n")


def test_the_processor_is_told_per_process_by_name_never_by_path(tmp_path, capsys):
    import storm_cpu
    ps = " 1 0:10.50 /Users/made-up/Amika.app/Amika\n 2 1:00.00 /x/Sim Render Server\nbad\n 3 00:00:09 /y/Old\n"
    later = " 1 0:16.50 /Users/made-up/Amika.app/Amika\n 2 1:01.00 /x/Sim Render Server\n 4 0:01.00 /z/New\n"
    got = storm_cpu.used(storm_cpu.times(ps), storm_cpu.times(later), 4.0)
    assert got == {"Amika": 150, "Sim-Render-Server": 25, "New": 25}
    log = tmp_path / "cpu.log"
    log.write_text(CPU_LOG)
    assert storm_cpu.main([str(log)]) == 0
    out = capsys.readouterr().out
    assert "samples=3" in out and "Amika=98/190 diagnosticd=47/80 Sim-Render-Server=17/50" in out
    storm_cpu.main([str(tmp_path / "none")])
    assert capsys.readouterr().out.startswith("STORM-NOT-MEASURED cpu:")
    turns = (ROOT / ".github/scripts/storm_turns.sh").read_text()
    assert turns.index("--watch") < turns.index("while :; do") < turns.index('kill "$cpu"')


def test_the_watch_counts_the_apps_busy_threads_and_looks_only_while_it_is_busy(tmp_path, monkeypatch):
    """`ps` played by a script on macOS's own shapes: every call the app has used 5 s more. It ends when its process does."""
    import storm_cpu
    app = "/Users/made-up/Library/Developer/CoreSimulator/D/Amika.app/Amika"
    head = "USER   PID   TT   %CPU STAT PRI     STIME     UTIME COMMAND"
    (tmp_path / "ps").write_text(f"""#!/bin/sh
if [ "$1" = -M ]; then
  echo '{head}'; echo 'runner 7   ??   98.4 R    31T   0:00.04   0:00.11 {app}'
  echo '         7         0.0 S    31T   0:00.00   0:00.00'; echo '         7        61.0 R    31T   0:00.00   0:09.00'; exit 0
fi
n=$(($(cat {tmp_path}/n 2>/dev/null || echo 0) + 5)); echo $n > {tmp_path}/n
echo " 7 0:$n.00 {app}"
""")
    (tmp_path / "ps").chmod(0o755)
    monkeypatch.setenv("PATH", f"{tmp_path}:{os.environ['PATH']}")
    monkeypatch.setattr(storm_cpu, "stacks", lambda: "STORM-THREADS at=01:00:00 took=2 mind=200 mind-waiting=0 drawing=0 test-looks=0 other=0")
    for looks in (2, 0):
        left = iter([True] * 5 + [False])
        monkeypatch.setattr(storm_cpu, "alive", lambda pid: next(left))
        monkeypatch.setattr(storm_cpu, "EVERY_S", 0.02)
        (tmp_path / "n").unlink(missing_ok=True)
        log = tmp_path / "cpu.log"
        storm_cpu.main([str(log), "--watch", "1", "--looks", str(looks)])
        text = log.read_text()
        found = storm_cpu.samples(text)
        assert len(found) == 4 and all(one["threads"] == 2 and one["cpu"]["Amika"] > 1000 for one in found) and "made-up" not in text
        assert text.count("STORM-THREADS") == (1 if looks else 0)  # the next look waits its LOOK_EVERY_S
    assert storm_cpu.busy_threads("ps: illegal option -- M\n") is None


def test_what_ran_beside_her_reading_is_told(tmp_path, capsys):
    """Run 51317085668: her engine read 38 to 57 tokens a second where the bare Mac reads over 200, and no line said why."""
    import storm_cpu
    log, stages = tmp_path / "product-bar-cpu.log", tmp_path / "stages.log"
    log.write_text(CPU_LOG)
    stages.write_text(stage_log(
        ("00.000", "ahead-load t=? compute=cpu threads=2"), ("00.000", "turn t=0.000"), ("00.100", "mind-request t=0.100"),
        ("00.100", "engine-in t=0.100 compute=cpu"), ("06.000", "first-token t=6.000"), ("06.100", "prompt-read t=6.100 prompt=2576 cached=0 read=2576"),
        ("31.000", "turn t=0.000"), ("31.000", "mind-request t=0.000"), ("31.100", "engine-in t=0.100"), ("33.000", "first-token t=2.000"),
        ("33.100", "prompt-read t=2.100 prompt=2600 cached=2500 read=100"), ("50.000", "prime-in t=20.000"), ("51.000", "prime-read t=21.000")))
    storm_cpu.main([str(log), "--stages", str(stages)])
    cold, warm = capsys.readouterr().out.splitlines()
    cores = os.cpu_count()
    assert cold == (f'STORM-READING cold turn=1 at=01:00:00 s=5.9 looks=2 cores={cores} engine-threads=2 app=145/190 app-busy-threads=1.5/2 '
                    'others="diagnosticd:70,logd:2"')
    assert warm.startswith("STORM-READING warm turns=1 s=1.9 looks=1 ") and 'others="Sim-Render-Server:50"' in warm
    assert "no sample was taken" in storm_cpu.reading("", stages.read_text())[0]
    assert "no read of hers" in storm_cpu.reading(CPU_LOG, "")[0]
    job = bar_job()
    assert "storm_cpu.py build/setup-cpu.log" in job and job.index('storm_cpu.py "$f" --stages build/stages.log') > job.index("> build/stages.log")


# `sample`'s call graph with made-up frames: 100 looks at each thread.
SAMPLED = """Analysis of sampling Amika (pid 7) every 20 milliseconds
Call graph:
    100 Thread_1   DispatchQueue_1: com.apple.main-thread  (serial)
    + 100 main  (in Amika) + 4  [0x1]
    +   100 static App.main()  (in SwiftUI) + 4  [0x1]
    +     100 CFRunLoopRunSpecific  (in CoreFoundation) + 4  [0x1]
    +       60 mach_msg2_trap  (in libsystem_kernel.dylib) + 8  [0x1]
    +       30 CA::Transaction::commit()  (in QuartzCore) + 4  [0x1]
    +       ! 10 memmove  (in libsystem_platform.dylib) + 4  [0x1]
    +       8 -[XCAXClient snapshot]  (in XCTAutomationSupport) + 4  [0x1]
    +       2 -[UIView layout]  (in UIKitCore) + 4  [0x1]
    100 Thread_2: mind
    + 70 ???  (in llama)  load address 0x1 + 0x2  [0x1]
    + | 20 cblas_sgemm  (in libBLAS.dylib) + 4  [0x1]
    + 30 ggml_barrier  (in llama) + 4  [0x1]
    100 Thread_3
      100 start_wqthread  (in libsystem_pthread.dylib) + 4  [0x1]
        100 __workq_kernreturn  (in libsystem_kernel.dylib) + 8  [0x1]

Total number in stack (recursive counted multiple, when >=5):
        9 start  (in dyld)
"""


def test_her_minds_share_is_told_from_her_drawings_inside_the_app(tmp_path, capsys):
    import storm_cpu
    assert storm_cpu.threads(SAMPLED) == {"mind": 100, "mind-waiting": 30, "drawing": 30, "test-looks": 8, "other": 2}
    assert storm_cpu.threads("sample cannot examine process 7") is None
    ps = " 5 /Applications/Other.app/Other\n 7 /Users/made up/Library/Developer/CoreSimulator/D/Amika.app/Amika\n"
    assert storm_cpu.app_pid(ps) == 7 and storm_cpu.app_pid(" 7 /x/Amika.app/Amika\n") is None
    log = tmp_path / "cpu.log"
    looks = ("STORM-THREADS at=01:00:00 mind=180 mind-waiting=60 drawing=40 test-looks=10 other=5\n"
             "STORM-THREADS at=01:04:00 mind=0 mind-waiting=0 drawing=90 test-looks=1 other=1\n"
             "STORM-NOT-MEASURED threads: the app is not running\n")
    log.write_text(CPU_LOG + looks)
    storm_cpu.main([str(log)])
    out = capsys.readouterr().out
    assert "STORM-CPU samples=3 " in out and looks in out
    assert "STORM-THREADS while-she-writes looks=1 of 2 mind=180 mind-waiting=60 drawing=40 test-looks=10 other=5" in out
    log.write_text("")
    storm_cpu.main([str(log)])
    assert "no look caught her mind at work" in capsys.readouterr().out


@pytest.mark.parametrize("mode,says", [("ok", "STORM-THREADS at="), ("none", "sample gave no call graph"), ("gone", "the app is not running")])
def test_a_look_into_the_app_leaves_only_its_numbers(tmp_path, monkeypatch, mode, says):
    import storm_cpu
    row = "" if mode == "gone" else "echo ' 7 /Users/made-up/CoreSimulator/D/Amika.app/Amika'"
    (tmp_path / "graph").write_text(SAMPLED)
    (tmp_path / "ps").write_text(f"#!/bin/sh\n{row}\n")
    (tmp_path / "sample").write_text(f'#!/bin/sh\n[ "$1 $2 $3 $4" = "7 1 50 -file" ] || exit 1\n'
                                     + (f'cp {tmp_path}/graph "$5"\n' if mode == "ok" else ""))
    for name in ("ps", "sample"):
        (tmp_path / name).chmod(0o755)
    monkeypatch.setenv("PATH", f"{tmp_path}:{os.environ['PATH']}")
    line = storm_cpu.stacks()
    assert says in line and "made-up" not in line
    if mode == "ok":  # what `other` was is named, so a frame that only sleeps is seen for what it is
        assert " took=0 " in line and line.endswith(
            ' mind=100 mind-waiting=30 drawing=30 test-looks=8 other=2 other-is="-[UIView layout]:2"')


@pytest.mark.parametrize("cached,host,exit_code,says", [
    ("right", "down", 0, "from=cache"),       # the host is not asked
    ("wrong", "up", 0, "from=download"),      # a damaged copy is never used
    (None, "up", 0, "from=download"),
    (None, "down", 1, "the model host did not give her mind"),
    (None, "wrong", 1, "SHA-256 mismatch"),
])
def test_her_mind_comes_from_the_cache_or_the_host_and_is_checked_either_way(tmp_path, cached, host, exit_code, says):
    import hashlib
    mind, asked, bin_ = tmp_path / "mind" / "small.gguf", tmp_path / "asked", tmp_path / "bin"
    bin_.mkdir()
    if cached:
        mind.parent.mkdir()
        mind.write_text(cached)
    (bin_ / "curl").write_text(f'#!/bin/sh\necho "$@" > {asked}\nwhile [ "$1" != -o ]; do shift; done\n'
                               + {"up": 'printf right > "$2"', "wrong": 'printf other > "$2"',
                                  "down": 'printf half > "$2"; exit 56'}[host] + "\n")
    (bin_ / "curl").chmod(0o755)
    script = Path(__file__).with_name("storm_mind.sh")
    done = subprocess.run([str(script), str(mind)], capture_output=True, text=True, env={
        **os.environ, "PATH": f"{bin_}:{os.environ['PATH']}", "PROBE_MIND_URL": "https://host.invalid/mind.gguf",
        "PROBE_MIND_SHA": hashlib.sha256(b"right").hexdigest()})
    assert done.returncode == exit_code and says in done.stdout, done.stdout + done.stderr
    assert mind.exists() == (exit_code == 0)  # nothing half-made is left to be kept
    assert asked.exists() == (cached != "right")
    if asked.exists():
        assert "--retry-all-errors --retry 8 --retry-delay 15" in asked.read_text()


def test_every_job_that_needs_her_mind_restores_it_first_and_keeps_it_by_its_pinned_commit():
    text = (Path(__file__).parents[1] / "workflows" / "stability.yml").read_text()
    commit = re.search(r"PROBE_MIND_URL: \S+/resolve/([0-9a-f]{40})/", text).group(1)
    assert re.search(r"PROBE_MIND_KEY: (\S+)", text).group(1).endswith(commit)
    jobs = [job for job in re.split(r"\n  (?=[a-z-]+:\n)", text) if "mind/small.gguf" in job]
    assert len(jobs) == 6 and '"$PROBE_MIND_URL"' not in text
    for job in jobs:
        order = [job.index(step) for step in ("actions/cache/restore@v4", "storm_mind.sh \"", "actions/cache/save@v4", "storm_sim.sh build")]
        assert order == sorted(order), job[:80]
