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
                                   pocket__screen__late="1", pocket__side__on__after_learn_talks="3",
                                   pocket__side__on__read_tokens_median="50", pocket__side__on__learn_peak_mb="3320")))
    assert g["screen_on_talks"] == "p95 22.1 ms, max 23.0 ms, late 1 of 20"
    assert g["side_after_learn"] == "on: 3 talks, read median 50, learn peak 3320 MB; off: - talks, read median -, learn peak - MB"


def test_command_line(tmp_path):
    path = tmp_path / "report.txt"
    path.write_text(report())
    out = subprocess.run([sys.executable, str(SCRIPT), "--json", str(path)], capture_output=True, text=True, check=True)
    data = json.loads(out.stdout)
    assert {b["id"]: b["verdict"] for b in data["bars"]}["B8"] == "pass"
    bad = tmp_path / "bad.txt"
    bad.write_text("nothing")
    assert subprocess.run([sys.executable, str(SCRIPT), str(bad)], capture_output=True, text=True).returncode == 2
