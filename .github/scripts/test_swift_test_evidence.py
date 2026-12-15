"""swift_test_evidence.py: a failed Swift step keeps the lines that say why (the logs here are made up)."""
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import swift_test_evidence as ev  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
ALL = (ROOT / ".github" / "scripts" / "check_all.sh").read_text(encoding="utf-8")

PASSING_NOISE = [f'◇ Test "row {i}" started.' for i in range(60)]

FAILED_TEST = "\n".join(PASSING_NOISE + [
    '✘ Test "the list keeps its order" recorded an issue at ListTests.swift:41:5: Expectation failed: (a → 1) == (b → 2)',
    '✘ Test "the list keeps its order" failed after 0.012 seconds with 1 issue.',
    "✘ Test run with 3038 tests in 552 suites failed after 61.2 seconds with 1 issue.",
])

CRASH = "\n".join(PASSING_NOISE + [
    "Fatal glibc error: malloc.c:4376 (_int_malloc): assertion failed: (unsigned long) (size) >= (unsigned long) (nb)",
    "",
    "*** Signal 6: Backtracing from 0x7f0000001234... done ***",
    "",
    "*** Program crashed: Aborted at 0x0000000000004e20 ***",
    "",
    "Thread 0:",
    "",
    "0 0x00007f0000000001 futex_wait + 12 in libc.so.6",
    "1 0x000055d000000002 XCTMain + 80 in libXCTest.so",
    "",
    "Thread 3:",
    "",
    "0 0x00007f0000000003 Collection.map + 400 in libswiftCore.so",
    "1 0x000055d000000004 doubled(_:) + 90 in AmikaCorePackageTests.xctest at /w/AmikaCore/Tests/AmikaSimTests/LinkTests.swift:145:20",
    "",
    "Thread 4 crashed:",
    "",
    "0 0x00007f0000000005 pthread_kill + 300 in libc.so.6",
    "1 0x00007f0000000006 abort + 211 in libc.so.6",
    "2 0x00007f0000000007 _int_free + 1600 in libc.so.6",
    "3 0x00007f0000000008 swift::AsyncTask::PrivateStorage::destroy() + 40 in libswift_Concurrency.so",
    "",
    "Thread 5:",
    "",
    "0 0x00007f0000000009 icu::RegexMatcher::find + 20 in libicui18n.so",
    "",
    "Registers:",
    "",
    "rax 0x0000000000000000  0",
    "rbx 0x00007f00000000aa  139637976727722",
    "",
    "Images (45 omitted):",
    "",
    "0x000055d000000000–0x000055d000100000 abc123 AmikaCorePackageTests.xctest /w/AmikaCore/.build/debug/AmikaCorePackageTests.xctest",
    "error: Exited with unexpected signal code 6",
])


def test_a_failed_test_keeps_its_lines_and_the_tail():
    out = ev.evidence(FAILED_TEST)
    assert out[0].startswith('✘ Test "the list keeps its order" recorded an issue at ListTests.swift:41')
    assert any("failed after 61.2 seconds with 1 issue" in line for line in out)
    assert "-- the log's last 40 lines:" in out
    assert not any(line.startswith("-- Thread") for line in out)


def test_a_run_that_dies_names_the_fatal_message_and_the_signal():
    out = ev.evidence(CRASH)
    start = out.index("-- the run died:")
    block = out[start + 1:start + 5]
    assert any("Signal 6: Backtracing" in line for line in block)
    assert any("Program crashed: Aborted" in line for line in block)
    # The fatal message and the signal's line say "failed" and "error:", so the failing list holds them already:
    # each is printed once.
    assert sum(line.startswith("Fatal glibc error: malloc.c:4376") for line in out) == 1
    assert sum("unexpected signal code 6" in line for line in out) == 1


def test_the_crashed_threads_frames_are_printed_and_the_registers_are_not():
    out = ev.evidence(CRASH)
    start = out.index("-- Thread 4 crashed:")
    assert [line.split()[2] for line in out[start + 1:start + 5]] == ["pthread_kill", "abort", "_int_free",
                                                                       "swift::AsyncTask::PrivateStorage::destroy()"]
    assert not any(line.startswith(("rax", "rbx", "0x000055d000000000")) for line in out)
    assert not any("last 40 lines" in line for line in out)


def test_another_thread_is_named_by_its_first_frame_in_this_package():
    out = ev.evidence(CRASH)
    named = [line for line in out if line.startswith("-- Thread 3: was in:")]
    assert len(named) == 1 and "LinkTests.swift:145" in named[0]
    # A thread with no frame of ours (the main thread waiting, the matcher's own thread) adds no line.
    assert not any(line.startswith(("-- Thread 0", "-- Thread 5")) for line in out)


def test_a_long_crashed_thread_is_cut_at_forty_frames():
    frames = [f"{i} 0x00007f00000{i:05d} frame{i} + 1 in libc.so.6" for i in range(55)]
    out = ev.evidence("\n".join(["Thread 2 crashed:", ""] + frames + ["", "Registers:", "rax 0"]))
    start = out.index("-- Thread 2 crashed:")
    assert out[start + 40].split()[2] == "frame39"
    assert out[start + 41] == "   (15 more frames in the log)"


def test_a_short_log_and_an_empty_log_do_not_fail():
    assert ev.evidence("") == ["-- the log's last 0 lines:"]
    assert ev.evidence("error: no such module 'Nope'") == ["error: no such module 'Nope'", "-- the log's last 1 lines:",
                                                         "error: no such module 'Nope'"]


def test_the_command_reads_a_file_and_a_missing_file_is_not_an_error(tmp_path):
    log = tmp_path / "swift.log"
    log.write_text(CRASH, encoding="utf-8")
    script = str(ROOT / ".github" / "scripts" / "swift_test_evidence.py")
    run = subprocess.run([sys.executable, script, str(log)], capture_output=True, text=True)
    assert run.returncode == 0 and "-- Thread 4 crashed:" in run.stdout
    gone = subprocess.run([sys.executable, script, str(tmp_path / "gone.log")], capture_output=True, text=True)
    assert gone.returncode == 0 and "cannot read" in gone.stdout


def _swift_step(tmp_path, log_text: str, swift_exit: int) -> subprocess.CompletedProcess:
    """check_all's Swift step with a fake `swift` that prints log_text and exits with swift_exit."""
    step = re.search(r'step "AmikaCore swift test" bash -c "(.*)"\n', ALL).group(1)
    step = step.replace('\\"', '"').replace("\\$", "$")
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    (tmp_path / "log.txt").write_text(log_text, encoding="utf-8")
    (bin_dir / "swift").write_text(f"#!/bin/sh\ncat {tmp_path}/log.txt\nexit {swift_exit}\n")
    (bin_dir / "swift").chmod(0o755)
    (tmp_path / "AmikaCore").mkdir()
    scripts = tmp_path / ".github" / "scripts"
    scripts.mkdir(parents=True)
    (scripts / "swift_test_evidence.py").write_text(
        (ROOT / ".github" / "scripts" / "swift_test_evidence.py").read_text(encoding="utf-8"), encoding="utf-8")
    script = step.replace("PATH=$SWIFT:$PATH", f"PATH={bin_dir}:$PATH")
    return subprocess.run(["bash", "-c", script], cwd=tmp_path, capture_output=True, text=True,
                          env={"PATH": "/usr/local/bin:/usr/bin:/bin", "TMPDIR": str(tmp_path)})


def test_the_step_passes_a_passing_run_and_keeps_no_log(tmp_path):
    run = _swift_step(tmp_path, "✔ Test run with 3038 tests in 552 suites passed after 60.1 seconds.\n", 0)
    assert run.returncode == 0, run.stdout + run.stderr
    assert "the whole log" not in run.stdout
    assert not list(tmp_path.glob("tmp.*"))


def test_the_step_fails_a_run_that_died_and_prints_the_crashed_thread_and_the_logs_path(tmp_path):
    run = _swift_step(tmp_path, CRASH + "\n", 1)
    assert run.returncode == 1
    assert "-- Thread 4 crashed:" in run.stdout and "_int_free" in run.stdout
    kept = re.search(r"the whole log: (\S+)", run.stdout)
    assert kept and Path(kept.group(1)).read_text(encoding="utf-8").startswith('◇ Test "row 0" started.')


def test_the_step_still_fails_a_run_whose_tail_passed_after_a_failure(tmp_path):
    # F-ci-21: swift's exit code 0 with a failing summary in the log is a failure.
    run = _swift_step(tmp_path, FAILED_TEST + "\n✔ Suite Late passed after 0.1 seconds.\n", 0)
    assert run.returncode == 1
    assert "recorded an issue at ListTests.swift:41" in run.stdout
