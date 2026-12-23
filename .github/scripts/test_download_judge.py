"""The download's judge fails on what run 50983076882 logged (its test had passed) and passes a clean pause."""
import importlib.util
import pathlib

spec = importlib.util.spec_from_file_location("download_judge", pathlib.Path(__file__).with_name("download_judge.py"))
judge = importlib.util.module_from_spec(spec)
spec.loader.exec_module(judge)

APP = "BARPROBE app 2026-01-01 06:35:39.924 I  Amika[1:2] [amika.phone:models] "
ROW = 'STORM-BAR download progress status="Downloading her mind: {}% of 2.6 GB{}" ms=1'
SIZE = 2489757856


def text(events, rows):
    return "\n".join([APP + e for e in events] + [r if isinstance(r, str) else ROW.format(r, "") for r in rows])


BEFORE = text([f'started(model: "mind", bytes: {SIZE})', 'interrupted(model: "mind", bytes: 0)', 'resumed(model: "mind", from: 0)',
               f'started(model: "mind", bytes: {SIZE})', 'ready(model: "mind")'], [0, 1, 3, 8, 50, 100, 53, 100])
CLEAN = [f'started(model: "mind", bytes: {SIZE})', 'interrupted(model: "mind", bytes: 1200000000)',
         'resumed(model: "mind", from: 1200000000)', 'carriedOn(model: "mind", at: 1200000000)', 'ready(model: "mind")']


def test_the_build_before_the_fix_fails_on_every_count():
    problems = "\n".join(judge.judge(BEFORE)[2])
    for words in ("2 starts", "bytes kept at the pause: 0", "resumed from 0", "the row fell from 100% to 53%"):
        assert words in problems


def test_a_clean_pause_and_resume_passes():
    assert judge.judge(text(CLEAN, [0, 8, 49, 50, 100]))[2] == []


def test_each_rule_alone():
    rows = [0, 49, 100]
    for i, line, words in [
        (3, 'carriedOn(model: "mind", at: 40000)', "carried on at 40000"),
        (2, 'resumed(model: "mind", from: 1100000000)', "resumed from 1100000000"),
        (4, 'failed(model: "mind", reason: AmikaCore.ModelFetchFailure.disk)', "0 readies"),
    ]:
        events = CLEAN[:i] + [line] + CLEAN[i + 1:]
        assert words in "\n".join(judge.judge(text(events, rows))[2])
    over = CLEAN[:4] + ['startedOver(model: "mind", why: AmikaCore.ModelRestart.checksum, from: 0)', CLEAN[4]]
    assert any("startedOver" in p for p in judge.judge(text(over, rows))[2])
    assert judge.judge(text(CLEAN, []))[2] == ["no row was read"]


def test_a_fall_that_says_why_is_not_a_silent_one():
    said = ROW.format(0, ". The download didn't match its checksum, so it's starting over.")
    assert judge.judge(text(CLEAN, [0, 100, said, 100]))[2] == []


def test_the_command_exits_by_its_verdict(tmp_path, capsys):
    log = tmp_path / "log"
    log.write_text(BEFORE)
    assert judge.main(["", str(log)]) == 1
    log.write_text(text(CLEAN, [0, 100]))
    assert judge.main(["", str(log)]) == 0
    assert capsys.readouterr().out.rstrip().endswith("DOWNLOAD-JUDGE PASS")
