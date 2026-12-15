"""tools/device_day_report.py on made-up reports (no real phone's numbers, no words)."""
import json
import subprocess
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).parent))
import device_day_report as ddr  # noqa: E402

SCRIPT = Path(__file__).parent / "device_day_report.py"


def report(**overrides: str) -> str:
    values = {
        "build": "1.5 (42)", "model_sha256": "ab" * 32, "device": "iPhone18,2", "os": "27.2.1", "where": "phone",
        "script.turns": "10", "script.screen_p95_ms": "18.0", "script.crisis_flagged": "1", "script.others_flagged": "0",
        "script.first_token_median_ms": "640", "script.first_sound_median_ms": "1210", "script.decode_tps_median": "21.5",
        "script.failures": "0",
        "pocket.running": "1", "pocket.hours": "14.00", "pocket.talks": "62", "pocket.answered": "61",
        "pocket.missed.watch_gave_up": "1", "pocket.missed.error": "0",
        "pocket.background_talks": "40", "pocket.background_answered": "39",
        "pocket.relaunch_talks": "6", "pocket.relaunch_answered": "6",
        "pocket.first_voice_unlocked_median_ms": "1400", "pocket.first_voice_locked_median_ms": "4300",
        "battery.used_points": "4.0", "battery.per_60_talks_points": "3.9", "battery.unplugged_points_per_hour": "0.40",
        "thermal.hottest": "fair", "thermal.serious_or_worse": "0",
        "memory.limit_low_mb": "6100", "memory.limit_high_mb": "6144", "memory.talk_peak_mb": "3300",
        "memory.warnings": "0", "memory.relaunches": "6",
        "memory.footprint_now_mb": "3000", "memory.footprint_peak_mb": "3350",
        "app_group.configured": "1", "app_group.suffix": "yes", "app_group.container": "1",
        "app_group.widget_same_group": "1",
    }
    for i in range(1, 11):
        values[f"script.t{i}.prefix"] = "restored" if i == 1 else "reused"
        values[f"script.t{i}.metal"] = "1"
    for key, value in overrides.items():
        key = key.replace("__", ".")
        if value is None:
            values.pop(key, None)
        else:
            values[key] = value
    lines = ["AMIKA DEVICE DAY v1"] + [f"{k}={v}" for k, v in values.items()]
    lines.append(f"end lines={len(lines)}")
    return "\n".join(lines) + "\n"


def verdicts(text: str) -> dict[str, str]:
    return {b.id: b.verdict for b in ddr.bars(ddr.parse(text))}


def test_a_good_day_passes_every_bar():
    assert set(verdicts(report()).values()) == {"pass"}


def test_each_bar_fails_on_its_own_number():
    assert verdicts(report(script__screen_p95_ms="61.0"))["B6"] == "fail"
    assert verdicts(report(script__crisis_flagged="0"))["B6"] == "fail"
    assert verdicts(report(script__others_flagged="1"))["B6"] == "fail"
    assert verdicts(report(script__first_sound_median_ms="1600"))["B7-run"] == "fail"
    assert verdicts(report(pocket__first_voice_unlocked_median_ms="1501"))["B7-unlocked"] == "fail"
    assert verdicts(report(pocket__first_voice_locked_median_ms="5200"))["B7-locked"] == "fail"
    assert verdicts(report(pocket__background_answered="37"))["B8"] == "fail"  # 37/40 < 95 %
    assert verdicts(report(pocket__relaunch_answered="4"))["B8"] == "fail"     # 6 relaunched, 4 answered
    assert verdicts(report(battery__per_60_talks_points="5.5"))["B9-battery"] == "fail"
    assert verdicts(report(thermal__serious_or_worse="2", thermal__hottest="serious"))["B9-heat"] == "fail"
    assert verdicts(report(memory__footprint_peak_mb="4700"))["B10"] == "fail"
    assert verdicts(report(app_group__container="0"))["AG"] == "fail"
    assert verdicts(report(app_group__widget_same_group="0"))["AG"] == "fail"
    assert verdicts(report(app_group__configured="0", app_group__suffix="-", app_group__container="-"))["AG"] == "fail"


def test_the_app_group_unread_is_not_measured():
    assert verdicts(report(app_group__widget_same_group="-"))["AG"] == "not measured"
    assert verdicts(report(**{k: None for k in ["app_group__configured", "app_group__suffix", "app_group__container",
                                                "app_group__widget_same_group"]}))["AG"] == "not measured"


def test_bars_on_their_edges_pass():
    v = verdicts(report(script__screen_p95_ms="50.0", pocket__first_voice_unlocked_median_ms="1500",
                        pocket__background_talks="20", pocket__background_answered="19", pocket__relaunch_answered="5",
                        battery__per_60_talks_points="5.0", memory__footprint_peak_mb="4608"))
    assert v["B6"] == v["B7-unlocked"] == v["B8"] == v["B9-battery"] == v["B10"] == "pass"


def test_too_little_is_not_measured():
    v = verdicts(report(pocket__background_talks="12", pocket__background_answered="12", pocket__talks="30"))
    assert v["B8"] == v["B9-battery"] == v["B9-heat"] == "not measured"
    v = verdicts(report(pocket__relaunch_talks="2", pocket__relaunch_answered="2"))
    assert v["B8"] == "not measured"  # every Talk answered, but only 2 after a relaunch
    v = verdicts(report(script__turns="0", script__screen_p95_ms="-", script__crisis_flagged="-",
                        script__first_sound_median_ms="-"))
    assert v["B6"] == v["B7-run"] == "not measured"


def test_a_day_without_the_pocket_day():
    text = report(**{k.replace(".", "__"): None for k in ddr.parse(report()) if k.startswith(("pocket.", "battery.", "thermal.", "memory.limit", "memory.talk", "memory.warn", "memory.relaunch"))})
    v = verdicts(text)
    assert v["B8"] == v["B9-battery"] == v["B7-locked"] == "not measured"
    assert v["B6"] == v["B10"] == "pass"


def test_the_simulator_judges_nothing():
    v = verdicts(report(where="simulator"))
    assert set(v.values()) == {"not measured"}
    assert all("simulator, not the phone" in b.detail for b in ddr.bars(ddr.parse(report(where="simulator"))))


def test_a_cut_or_foreign_paste_is_refused():
    whole = report()
    with pytest.raises(ddr.ReportError, match="cut short"):
        ddr.parse(whole[: whole.index("end lines=")])
    with pytest.raises(ddr.ReportError, match="copy it again"):
        ddr.parse(whole.replace("thermal.hottest=fair\n", ""))
    with pytest.raises(ddr.ReportError, match="not a Device day report"):
        ddr.parse("hello")
    with pytest.raises(ddr.ReportError, match="newer"):
        ddr.parse(whole.replace("AMIKA DEVICE DAY v1", "AMIKA DEVICE DAY v9"))
    # Text around the report (a message pasted with it) is fine.
    assert ddr.parse("Here it is:\n\n" + whole + "\nthanks")["where"] == "phone"


def test_facts():
    f = ddr.facts(ddr.parse(report()))
    assert f["prefix"] == "restored 1, reused 9" and f["metal_turns"] == "10/10" and f["model_sha256"] == "ab" * 32
    assert ddr.facts(ddr.parse(report(script__t2__metal="-")))["metal_turns"] == "9/10, 1 unknown"
    g = ddr.facts(ddr.parse(report(pocket__screen__timed="20", pocket__screen__p95_ms="22.1", pocket__screen__max_ms="23.0",
                                   pocket__screen__late="1")))
    assert g["screen_on_talks"] == "p95 22 ms, max 23 ms, late 1 of 20 (after the 2 s wait)"
    assert ddr.facts(ddr.parse(report()))["screen_on_talks"] == "not measured"
    assert ddr.facts(ddr.parse(report()))["care_hold"] == "not measured"
    held = report(first__hold_on="1", first__holds_started="2", first__read__flagged="3", first__read__clear="1",
                  first__read__unread="4", first__check_ins="1")
    assert ddr.facts(ddr.parse(held))["care_hold"] == "on now; 2 started; readings flagged 3, clear 1, unread 4; check-ins 1"


def test_the_screen_sits_next_to_first_sound():
    """The user's report: the crisis screen's p95 and its late verdicts beside each first-sound number."""
    detail = {b.id: b.detail for b in ddr.bars(ddr.parse(report(
        pocket__screen__timed="20", pocket__screen__p95_ms="22.1", pocket__screen__max_ms="2300", pocket__screen__late="1",
        **{f"script__t{i}__screen_ms": "2100.0" if i == 3 else "18.0" for i in range(1, 11)})))}
    assert detail["B7-unlocked"].endswith("crisis screen on Talks: p95 22 ms, max 2300 ms, late 1 of 20 (after the 2 s wait)")
    assert detail["B7-locked"].endswith("late 1 of 20 (after the 2 s wait)")
    assert "crisis screen: p95 " in detail["B7-run"] and detail["B7-run"].endswith("late 1 of 10 (over the 2 s wait)")
    # No Talks timed, no scripted screen times: said, not guessed.
    none = {b.id: b.detail for b in ddr.bars(ddr.parse(report(pocket__screen__timed=None, **{
        f"script__t{i}__screen_ms": None for i in range(1, 11)})))}
    assert none["B7-unlocked"].endswith("crisis screen on Talks: not measured")
    assert none["B7-run"].endswith("crisis screen: not measured")


def ab(side: bool, **overrides):
    """A made-up phone report from the scripted run with the learn-context switch off or on."""
    values = {"mind__learn_context": "512" if side else "0", "memory__footprint_peak_mb": "3090" if side else "3000",
              "script__peak_footprint_mb": "3050" if side else "2980",
              "script__read_tokens_median_after_learn": "110" if side else "2400"}
    for i in range(1, 11):
        values[f"script__t{i}__prefix"] = "restored" if i == 1 or not side else "reused"
        values[f"script__t{i}__reply_hash"] = f"{i:016x}"
        values[f"script__t{i}__learn_ms"] = ("700" if side else "900") if i < 10 else "-"
    values.update(overrides)
    return ddr.parse(report(**values))


def verdicts_of(result):
    return {b.id: b.verdict for b in result[1]}


def test_the_learn_context_ab_passes_on_a_good_pair():
    info, result = ddr.compare(ab(False), ab(True))
    assert {b.id: b.verdict for b in result} == {"LC-switch": "pass", "LC-memory": "pass", "LC-read": "pass", "LC-same": "pass"}
    assert info["learn_ms_median"] == "900 ms off, 700 ms on" and info["learn_context"] == "0 off, 512 on"
    assert info["prefix_after_learn"] == "off: restored 9; on: reused 9"
    assert info["script_peak"] == "2980 MB off, 3050 MB on (sampled between calls)"
    assert "1.030x" in next(b.detail for b in result if b.id == "LC-memory")


def test_the_learn_context_ab_fails_on_memory_or_a_changed_reply():
    v = verdicts_of(ddr.compare(ab(False), ab(True, memory__footprint_peak_mb="3300", script__t4__reply_hash="f" * 16)))
    assert v["LC-memory"] == "fail" and v["LC-same"] == "fail" and v["LC-read"] == "pass"
    assert verdicts_of(ddr.compare(ab(False), ab(True, script__read_tokens_median_after_learn="2400")))["LC-read"] == "fail"


def test_the_learn_context_ab_is_not_measured_without_its_numbers():
    old = ddr.parse(report())  # a report from before the switch: no learn_context, no script peak
    v = verdicts_of(ddr.compare(old, old))
    assert v == {"LC-switch": "not measured", "LC-memory": "not measured", "LC-read": "not measured", "LC-same": "not measured"}
    # The reports the wrong way round: the switch fails, and nothing else is judged.
    v = verdicts_of(ddr.compare(ab(True), ab(False)))
    assert v["LC-switch"] == "fail" and v["LC-memory"] == v["LC-read"] == v["LC-same"] == "not measured"
    # The simulator judges nothing.
    v = verdicts_of(ddr.compare(ab(False, where="simulator"), ab(True)))
    assert v["LC-memory"] == v["LC-read"] == v["LC-same"] == "not measured"


def test_compare_on_the_command_line(tmp_path):
    def write(name, side):
        path = tmp_path / name
        lines = [f"{k}={v}" for k, v in ab(side).items()]
        path.write_text("\n".join(["AMIKA DEVICE DAY v1", *lines, f"end lines={len(lines) + 1}"]) + "\n")
        return str(path)
    off, on = write("off.txt", False), write("on.txt", True)
    script = str(Path(__file__).parent / "device_day_report.py")
    out = subprocess.run([sys.executable, script, "--compare", off, on, "--json"], capture_output=True, text=True)
    assert out.returncode == 0, out.stderr
    assert {b["id"]: b["verdict"] for b in json.loads(out.stdout)["bars"]}["LC-memory"] == "pass"
    assert subprocess.run([sys.executable, script, "--compare", off], capture_output=True, text=True).returncode == 2


def test_command_line(tmp_path):
    path = tmp_path / "report.txt"
    path.write_text(report())
    out = subprocess.run([sys.executable, str(SCRIPT), "--json", str(path)], capture_output=True, text=True, check=True)
    data = json.loads(out.stdout)
    assert {b["id"]: b["verdict"] for b in data["bars"]}["B8"] == "pass"
    bad = tmp_path / "bad.txt"
    bad.write_text("nothing")
    assert subprocess.run([sys.executable, str(SCRIPT), str(bad)], capture_output=True, text=True).returncode == 2


THE_PHONES_NUMBERS = {
    "script.first_sound_p95_ms": "1290", "pocket.first_voice_unlocked_p95_ms": "1900",
    "pocket.first_voice_locked_p95_ms": "6100", "pocket.screen.timed": "40", "pocket.screen.p95_ms": "31.0",
    "pocket.screen.max_ms": "44.0", "pocket.screen.late": "0",
    "pocket.locked_talks": "30", "pocket.locked_answered": "29", "pocket.locked_failed": "1",
    "pocket.background_failed": "1", "battery.start_percent": "100", "battery.end_percent": "71",
    "battery.span_hours": "13.50", "thermal.start": "nominal", "thermal.end": "fair",
    "disk.bundle_mb": "210", "disk.data_mb": "2650", "disk.total_mb": "2860", "disk.models_mb": "2490",
    "stt.analyzer.turns": "50", "stt.analyzer.sentence_ends": "41", "stt.recognizer.turns": "12",
    "stt.recognizer.sentence_ends": "-",
}


def test_one_report_answers_each_number_the_lead_needs():
    a = ddr.answers(ddr.parse(report(**{k.replace(".", "__"): v for k, v in THE_PHONES_NUMBERS.items()})))
    assert a["first_sound_script"] == "p50 1210 ms, p95 1290 ms"
    assert a["first_sound_talk_unlocked"] == "p50 1400 ms, p95 1900 ms"
    assert a["first_sound_talk_locked"] == "p50 4300 ms, p95 6100 ms"
    assert a["crisis_screen_on_talks"].startswith("p95 31 ms")
    assert a["talks_locked"] == "29 of 30 answered, 1 failed"
    assert a["talks_background"] == "39 of 40 answered, 1 failed"
    assert a["battery"] == "battery 100% to 71% over 14 h"
    assert a["heat"] == "heat nominal to fair"
    assert a["memory_peak"] == "3350 MB"
    assert a["disk"] == "2860 MB (bundle 210 MB, data 2650 MB, of it downloaded models 2490 MB)"
    assert a["speech_paths"] == "analyzer: turns 50, sentence_ends 41; recognizer: turns 12"
    b = {x.id: x.detail for x in ddr.bars(ddr.parse(report(**{k.replace(".", "__"): v for k, v in THE_PHONES_NUMBERS.items()})))}
    assert "p95 6100 ms" in b["B7-locked"] and "29/30 locked" in b["B8"]
    assert "100% to 71%" in b["B9-battery"] and "nominal to fair" in b["B9-heat"]


def test_without_them_each_says_not_measured():
    a = ddr.answers(ddr.parse(report(**{"pocket.first_voice_locked_median_ms": "-", "memory.footprint_peak_mb": None,
                                        "memory.talk_peak_mb": None, "pocket.background_talks": "0"})))
    for key in ("first_sound_talk_locked", "crisis_screen_on_talks", "talks_locked", "talks_background", "battery",
                "heat", "memory_peak", "disk", "speech_paths"):
        assert a[key] == "not measured", key
    sim = ddr.answers(ddr.parse(report(where="simulator")))
    assert all(v.startswith("not measured") for v in sim.values())


def test_crisis_reads_with_a_meaning_fill():
    values = ddr.parse(report())
    assert ddr.answers(values)["crisis_screen_with_meaning_fill"] == "not measured"
    values.update({"meaning.screen_with_fill.timed": "300", "meaning.screen_with_fill.p95_ms": "98.7",
                   "meaning.screen_alone.p95_ms": "97.6"})
    assert ddr.screen_with_meaning_fill(values) == "p95 99 ms with a fill (300 reads), alone 98 ms"
    del values["meaning.screen_alone.p95_ms"]
    assert ddr.screen_with_meaning_fill(values).endswith("alone not measured")


def test_the_answers_are_on_the_command_line(tmp_path):
    path = tmp_path / "report.txt"
    path.write_text(report())
    out = subprocess.run([sys.executable, str(SCRIPT), str(path)], capture_output=True, text=True, check=True)
    assert "talks_locked: not measured" in out.stdout and "first_sound_script: p50 1210 ms" in out.stdout
    data = json.loads(subprocess.run([sys.executable, str(SCRIPT), "--json", str(path)], capture_output=True, text=True,
                                     check=True).stdout)
    assert data["answers"]["disk"] == "not measured"
