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


def test_each_case_gets_a_line_split_by_her_mind_running():
    out = bar.verdicts(LOG.splitlines())
    assert out[0] == "MAIN-GAP-BAR case=no-mind mind=idle windows=2 max=0.830 over=0 PASS"
    assert out[1] == "MAIN-GAP-BAR case=mind mind=idle windows=2 max=0.834 over=0 PASS"
    assert out[2] == "MAIN-GAP-BAR case=mind mind=running windows=2 max=29.219 over=2 FAIL"
    assert out[-1] == "MAIN-GAP-BAR run bar=1s FAIL (1 of 3)"


def test_all_under_the_bar_passes_and_no_lines_is_not_measured():
    good = "\n".join(l for l in LOG.splitlines() if "max=1.011" not in l and "max=29.219" not in l)
    out = bar.verdicts(good.splitlines())
    assert out[-1] == "MAIN-GAP-BAR run bar=1s PASS"
    assert bar.verdicts(["STAGE launch case=x"]) == ["MAIN-GAP-BAR no main-gap lines: not measured"]


def test_a_cut_ends_her_mind_running():
    lines = ["STAGE launch case=mind", "STAGE mind-request t=0", "STAGE mind-cut no first token n=0", "STAGE main-gap max=2.0"]
    assert bar.verdicts(lines)[0] == "MAIN-GAP-BAR case=mind mind=idle windows=1 max=2.000 over=1 FAIL"
