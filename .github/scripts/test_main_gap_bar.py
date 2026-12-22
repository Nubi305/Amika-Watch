"""main_gap_bar.py: PASS or FAIL per release-probe case on the main thread's bar."""
import importlib.util
from pathlib import Path

spec = importlib.util.spec_from_file_location("main_gap_bar", Path(__file__).with_name("main_gap_bar.py"))
bar = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bar)

LOG = """STAGE-LOG 16:31:03.141 [amika.phone:stage] STAGE launch case=no-mind mind=false
STAGE-LOG 16:31:08.148 [amika.phone:stage] STAGE main-gap max=0.539 beats=18
STAGE-LOG 16:31:14.377 [amika.phone:stage] STAGE main-gap max=0.830 beats=34
STAGE-LOG 16:35:00.000 [amika.phone:stage] STAGE launch case=mind mind=true
STAGE-LOG 16:35:01.000 [amika.phone:stage] STAGE main-gap max=0.400 beats=40
STAGE-LOG 16:37:07.263 [amika.phone:stage] STAGE mind-request t=3.335 messages=28
STAGE-LOG 16:37:13.995 [amika.phone:stage] STAGE main-gap max=1.011 beats=25
STAGE-LOG 16:37:49.681 [amika.phone:stage] STAGE main-gap max=29.219 beats=8
STAGE-LOG 16:37:50.176 [amika.phone:stage] STAGE mind-done t=46.247 n=220 stop=length
STAGE-LOG 16:37:54.766 [amika.phone:stage] STAGE main-gap max=0.834 beats=23
"""


def lines_of(text):
    return bar.verdicts(text.splitlines() if isinstance(text, str) else text)[0]


def run_of(lines):
    out, code = bar.verdicts(lines)
    return next(l for l in out if l.startswith("MAIN-GAP-BAR run")).split("s-while-running ")[1], code


def test_each_case_gets_a_line_and_her_mind_running_is_judged():
    out = lines_of(LOG)
    assert out[0] == "MAIN-GAP-BAR case=no-mind mind=idle windows=2 max=0.830 median=0.684 over1=0 over3=0 ref"
    assert out[1] == "MAIN-GAP-BAR case=mind mind=idle windows=1 max=0.400 median=0.400 over1=0 over3=0 ref"
    assert out[2] == "MAIN-GAP-BAR case=mind mind=running windows=3 max=29.219 median=1.011 over1=2 over3=1 FAIL"
    assert run_of(LOG.splitlines()) == ("idle-max=0.830 FAIL (1 of 1)", 1)


BASE = ["STAGE launch case=no-mind", "STAGE main-gap max=2.5", "STAGE main-gap max=0.4", "STAGE main-gap max=0.3",
        "STAGE launch case=mind", "STAGE mind-request t=0", "STAGE main-gap max=2.4", "STAGE main-gap max=0.5",
        "STAGE main-gap max=0.6", "STAGE mind-done t=9"]


def test_running_passes_under_3_s_and_no_worse_than_idle():
    assert lines_of(BASE)[1] == "MAIN-GAP-BAR case=mind mind=running windows=3 max=2.400 median=0.600 over1=1 over3=0 PASS"
    assert run_of(BASE) == ("idle-max=2.500 PASS", 0)
    # under 3 s but worse than the same run's idle main thread: her running mind made it worse
    worse = [l.replace("max=2.4", "max=2.9") for l in BASE]
    assert run_of(worse) == ("idle-max=2.500 FAIL (1 of 1)", 1)
    # 3 s or more fails even when idle was worse (the runner alone)
    over = [l.replace("max=2.5", "max=9.0").replace("max=2.4", "max=3.0") for l in BASE]
    assert run_of(over) == ("idle-max=9.000 FAIL (1 of 1)", 1)


def test_a_stall_after_mind_done_fails_and_is_not_the_reference():
    """review-62: 25 s once her reply was done printed PASS (it was counted idle, and raised the idle bar)."""
    late = BASE + ["STAGE main-gap max=0.2", "STAGE main-gap max=25.0"]
    out = lines_of(late)
    assert "MAIN-GAP-BAR case=mind mind=after windows=1 max=25.000 median=25.000 over1=1 over3=1 FAIL" in out
    assert run_of(late) == ("idle-max=2.500 FAIL (1 of 2)", 1)


def test_just_under_the_bar_in_every_window_fails_unless_the_idle_runner_does_the_same():
    """review-62: 2.9 s in every window printed PASS when one idle window was as long."""
    often = ["STAGE launch case=no-mind", "STAGE main-gap max=2.95", "STAGE main-gap max=0.4", "STAGE main-gap max=0.3",
             "STAGE launch case=mind", "STAGE mind-request t=0"] + ["STAGE main-gap max=2.9"] * 6 + ["STAGE mind-done t=9"]
    assert run_of(often) == ("idle-max=2.950 FAIL (1 of 1)", 1)
    slow_runner = [l.replace("max=0.4", "max=2.95").replace("max=0.3", "max=2.95") for l in often]
    assert run_of(slow_runner) == ("idle-max=2.950 PASS", 0)


def test_no_lines_is_not_measured_and_no_mind_judges_nothing():
    assert bar.verdicts(["STAGE launch case=x"]) == (["MAIN-GAP-BAR no main-gap lines: not measured"], 2)
    assert run_of(["STAGE launch case=no-mind", "STAGE main-gap max=4.0 beats=3 cpu=0.1 body=0"]) == (
        "idle-max=4.000 not measured (her mind never ran)", 2)


def test_a_cut_ends_her_mind_running():
    lines = ["STAGE launch case=mind", "STAGE mind-request t=0", "STAGE mind-cut no first token n=0",
             "STAGE main-gap max=0.5", "STAGE main-gap max=2.0"]
    assert lines_of(lines)[1].startswith("MAIN-GAP-BAR case=mind mind=after windows=1 max=2.000")


def test_a_stall_while_she_answers_is_not_idle_when_its_line_comes_after_mind_done():
    """Compile 50960220952, case mind-novoice, 04:03:15-04:03:43: the stall's line came 1 s after mind-done."""
    lines = ["STAGE launch case=mind", "STAGE main-gap max=0.9", "STAGE mind-request t=0.450 messages=42",
             "STAGE main-gap max=1.589", "STAGE mind-done t=21.545 n=220 stop=length", "STAGE main-gap max=17.221",
             "STAGE main-gap max=0.2"]
    assert lines_of(lines)[1].startswith("MAIN-GAP-BAR case=mind mind=running windows=2 max=17.221")
    assert run_of(lines) == ("idle-max=0.900 FAIL (1 of 2)", 1)


def test_her_learner_running_is_shown_and_is_never_the_idle_reference():
    lines = ["STAGE launch case=mind", "STAGE main-gap max=0.9", "STAGE engine-in t=58 compute=cpu attempt=1",
             "STAGE main-gap max=11.948", "STAGE prompt-read t=60 compute=cpu", "STAGE main-gap max=10.297",
             "STAGE mind-request t=0", "STAGE engine-in t=1 compute=cpu attempt=1", "STAGE main-gap max=2.0",
             "STAGE prompt-read t=9 compute=cpu", "STAGE mind-done t=9"]
    out = lines_of(lines)
    assert "MAIN-GAP-BAR case=mind mind=learning windows=2 max=11.948 median=11.123 over1=2 over3=2 shown" in out
    assert run_of(lines) == ("idle-max=0.900 FAIL (1 of 1)", 1)  # 2.0 is worse than idle 0.9
    assert "2 learning windows not judged" in out[-1]


def test_it_says_what_it_cannot_see():
    log = ["10:00:00.000 STAGE launch case=mind", "10:00:05.000 STAGE main-gap max=0.2", "10:00:06.000 STAGE mind-request t=0",
           "10:00:10.000 STAGE main-gap max=0.3", "10:01:10.000 STAGE turn-stuck"]  # frozen for good: no window came
    out = lines_of(log)
    assert out[-1].startswith("MAIN-GAP-BAR blind: 54 s with no window logged, 1 replies with no end logged, 0 learning")
    # a stall that did end is in its own window's max, not blind
    ended = log[:4] + ["10:00:45.000 STAGE main-gap max=30.0", "10:00:45.100 STAGE mind-done t=39"]
    assert "blind: 0 s with no window logged, 0 replies" in lines_of(ended)[-1]
    assert "no clock on the lines" in lines_of(BASE)[-1]


def test_main_exits_with_the_verdict(monkeypatch, capsys):
    import io
    for lines, code in ((BASE, 0), (BASE + ["STAGE main-gap max=0.1", "STAGE main-gap max=25"], 1), ([], 2)):
        monkeypatch.setattr("sys.stdin", io.StringIO("\n".join(lines)))
        assert bar.main([]) == code
    capsys.readouterr()


def test_compile_shows_a_fail_and_a_not_measured():
    """The probe job gates nothing (its header), so the step says the verdict aloud instead of swallowing it."""
    text = (Path(__file__).parents[1] / "workflows" / "compile.yml").read_text()
    assert "main_gap_bar.py < build/stage.log || true" not in text
    assert "main_gap_bar.py < build/stage.log || echo \"::warning title=Main thread bar::" in text
