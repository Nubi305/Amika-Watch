"""main_gap_bar.py: PASS or FAIL per release-probe case on the main thread's 1 s bar."""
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


def test_each_case_gets_a_line_and_only_her_mind_running_is_judged():
    out = bar.verdicts(LOG.splitlines())
    assert out[0] == "MAIN-GAP-BAR case=no-mind mind=idle windows=2 max=0.830 over1=0 over3=0 ref"
    assert out[1] == "MAIN-GAP-BAR case=mind mind=idle windows=1 max=0.400 over1=0 over3=0 ref"
    assert out[2] == "MAIN-GAP-BAR case=mind mind=running windows=3 max=29.219 over1=2 over3=1 FAIL"
    assert out[-1] == "MAIN-GAP-BAR run bar=3s-while-running idle-max=0.830 FAIL (1 of 1)"


def test_running_passes_under_3_s_and_no_worse_than_idle():
    lines = ["STAGE launch case=no-mind", "STAGE main-gap max=2.5", "STAGE launch case=mind",
             "STAGE mind-request t=0", "STAGE main-gap max=2.4", "STAGE mind-done t=9"]
    out = bar.verdicts(lines)
    assert out[1] == "MAIN-GAP-BAR case=mind mind=running windows=1 max=2.400 over1=1 over3=0 PASS"
    assert out[-1] == "MAIN-GAP-BAR run bar=3s-while-running idle-max=2.500 PASS"
    # under 3 s but worse than the same run's idle main thread: her running mind made it worse
    worse = [l.replace("max=2.4", "max=2.9") for l in lines]
    assert bar.verdicts(worse)[-1] == "MAIN-GAP-BAR run bar=3s-while-running idle-max=2.500 FAIL (1 of 1)"
    # 3 s or more fails even when idle was worse (the runner alone)
    over = [l.replace("max=2.5", "max=9.0").replace("max=2.4", "max=3.0") for l in lines]
    assert bar.verdicts(over)[1].endswith("FAIL")


def test_no_lines_is_not_measured_and_no_mind_judges_nothing():
    assert bar.verdicts(["STAGE launch case=x"]) == ["MAIN-GAP-BAR no main-gap lines: not measured"]
    out = bar.verdicts(["STAGE launch case=no-mind", "STAGE main-gap max=4.0 beats=3 cpu=0.1 body=0"])
    assert out[-1] == "MAIN-GAP-BAR run bar=3s-while-running idle-max=4.000 not measured (her mind never ran)"


def test_a_cut_ends_her_mind_running():
    lines = ["STAGE launch case=mind", "STAGE mind-request t=0", "STAGE mind-cut no first token n=0",
             "STAGE main-gap max=0.5", "STAGE main-gap max=2.0"]
    assert bar.verdicts(lines)[1] == "MAIN-GAP-BAR case=mind mind=idle windows=1 max=2.000 over1=1 over3=0 ref"


def test_a_stall_while_she_answers_is_not_idle_when_its_line_comes_after_mind_done():
    """Compile 50960220952, case mind-novoice, 04:03:15-04:03:43: the stall's line came 1 s after mind-done."""
    lines = ["STAGE launch case=mind", "STAGE main-gap max=0.9", "STAGE mind-request t=0.450 messages=42",
             "STAGE main-gap max=1.589", "STAGE mind-done t=21.545 n=220 stop=length", "STAGE main-gap max=17.221",
             "STAGE main-gap max=0.2"]
    out = bar.verdicts(lines)
    assert out[1] == "MAIN-GAP-BAR case=mind mind=running windows=2 max=17.221 over1=2 over3=1 FAIL"
    assert out[-1] == "MAIN-GAP-BAR run bar=3s-while-running idle-max=0.900 FAIL (1 of 1)"


def test_her_learner_running_is_shown_and_is_never_the_idle_reference():
    lines = ["STAGE launch case=mind", "STAGE main-gap max=0.9", "STAGE engine-in t=58 compute=cpu attempt=1",
             "STAGE main-gap max=11.948", "STAGE prompt-read t=60 compute=cpu", "STAGE main-gap max=10.297",
             "STAGE mind-request t=0", "STAGE engine-in t=1 compute=cpu attempt=1", "STAGE main-gap max=2.0",
             "STAGE prompt-read t=9 compute=cpu", "STAGE mind-done t=9"]
    out = bar.verdicts(lines)
    assert "MAIN-GAP-BAR case=mind mind=learning windows=2 max=11.948 over1=2 over3=2 shown" in out
    assert "MAIN-GAP-BAR case=mind mind=running windows=1 max=2.000 over1=1 over3=0 FAIL" in out  # worse than idle 0.9
    assert out[-1] == "MAIN-GAP-BAR run bar=3s-while-running idle-max=0.900 FAIL (1 of 1)"
