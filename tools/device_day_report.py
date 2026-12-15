#!/usr/bin/env python3
"""Reads the Lab's Device day report back into the phone's bars (docs/PHONE_FIRST.md B6-B10).

The user taps "Copy report" on their iPhone (Settings > Debug > Lab > Device day) and pastes the text back. This reads
it and prints each bar as pass / fail / not measured, with the numbers it used. The report holds numbers and fixed
codes only (AmikaCore DeviceDay.swift writes it; DeviceDayTests runs this script on its output).

    python3 tools/device_day_report.py report.txt      # or: pbpaste | python3 tools/device_day_report.py
    python3 tools/device_day_report.py --json report.txt
    python3 tools/device_day_report.py --compare off.txt on.txt   # the Lab's learn-context switch, off then on

Exit 0 when the report reads (whatever the verdicts), 2 when it does not (wrong header, unknown version, cut short).
"""
from __future__ import annotations

import json
import sys
from dataclasses import asdict, dataclass

HEADER = "AMIKA DEVICE DAY"
VERSIONS = {1}

# The same numbers as DeviceDayReport.Bar (AmikaCore); the Swift test runs this script on its reports.
SCREEN_P95_MS = 50.0
FIRST_SOUND_UNLOCKED_MS = 1500.0
FIRST_SOUND_LOCKED_MS = 5000.0
BACKGROUND_TALKS = 20
BACKGROUND_ANSWERED = 0.95
RELAUNCH_ANSWERED = 5
TALKS_FOR_BATTERY = 60
BATTERY_PER_60_TALKS = 5.0
PEAK_FOOTPRINT_MB = 4608.0
# A Talk waits this long for the crisis screen's verdict before her reply goes on (phone-turn's replyWait).
SCREEN_WAIT_MS = 2000.0
# The learn call in its own context may cost at most this much more peak memory in the scripted run (phone-mind).
LEARN_CONTEXT_PEAK_RATIO = 1.05

PASS, FAIL, NOT_MEASURED = "pass", "fail", "not measured"


class ReportError(ValueError):
    pass


@dataclass
class Bar:
    id: str
    name: str
    verdict: str
    detail: str


def parse(text: str) -> dict[str, str]:
    """The report's `key=value` lines; raises ReportError when it is not a whole Device day report."""
    lines = [line.strip() for line in text.replace("\r\n", "\n").split("\n")]
    lines = [line for line in lines if line]
    # A paste can carry text before the report (a message around it): start at the header.
    start = next((i for i, line in enumerate(lines) if line.startswith(HEADER + " v")), None)
    if start is None:
        raise ReportError("not a Device day report (no 'AMIKA DEVICE DAY v…' line)")
    lines = lines[start:]
    try:
        version = int(lines[0][len(HEADER) + 2:])
    except ValueError:
        raise ReportError(f"unreadable version line: {lines[0]!r}") from None
    if version not in VERSIONS:
        raise ReportError(f"report version {version} is newer than this script ({sorted(VERSIONS)}); update tools/")
    end = next((i for i, line in enumerate(lines) if line.startswith("end lines=")), None)
    if end is None:
        raise ReportError("the report was cut short (no 'end lines=' line): copy it again")
    try:
        counted = int(lines[end].split("=", 1)[1])
    except ValueError:
        raise ReportError("unreadable end line") from None
    if counted != end:
        raise ReportError(f"the report has {end} lines before its end, it says {counted}: copy it again")
    values: dict[str, str] = {}
    for line in lines[1:end]:
        key, sep, value = line.partition("=")
        if not sep:
            raise ReportError(f"a line without '=': {line[:40]!r}")
        values[key] = value
    return values


def number(values: dict[str, str], key: str) -> float | None:
    raw = values.get(key)
    if raw in (None, "-", ""):
        return None
    try:
        return float(raw)
    except ValueError:
        return None


def count(values: dict[str, str], key: str) -> int | None:
    v = number(values, key)
    return None if v is None else int(v)


def fmt(v: float | None, unit: str = "") -> str:
    if v is None:
        return "not measured"
    return f"{v:.0f}{unit}" if abs(v) >= 10 else f"{v:.1f}{unit}"


def screen_on_talks(values: dict[str, str]) -> str:
    """The crisis screen on real Watch Talks (phone-turn's PhonePocket.screened): p95 and the verdicts that came after
    the wait. Not measured when no Talk was timed."""
    timed = count(values, "pocket.screen.timed")
    if not timed:
        return "not measured"
    return (f"p95 {fmt(number(values, 'pocket.screen.p95_ms'), ' ms')}, max {fmt(number(values, 'pocket.screen.max_ms'), ' ms')}, "
            f"late {count(values, 'pocket.screen.late') or 0} of {timed} (after the {SCREEN_WAIT_MS / 1000:.0f} s wait)")


def screen_with_meaning_fill(values: dict[str, str]) -> str:
    """Crisis reads while meaning vectors fill (docs/MEANING.md, crisis-reach's check): p95 with the fill beside it and
    alone, and how many reads were timed with the fill. Not measured until the app writes the meaning.* keys."""
    timed = count(values, "meaning.screen_with_fill.timed")
    with_fill, alone = number(values, "meaning.screen_with_fill.p95_ms"), number(values, "meaning.screen_alone.p95_ms")
    if not timed or with_fill is None:
        return "not measured"
    return (f"p95 {fmt(with_fill, ' ms')} with a fill ({timed} reads), alone "
            + (fmt(alone, " ms") if alone is not None else "not measured"))


def screen_on_script(values: dict[str, str]) -> str:
    """The crisis screen on the scripted turns: p95 and how many took longer than a Talk's wait."""
    turns = count(values, "script.turns") or 0
    times = [v for i in range(1, turns + 1) if (v := number(values, f"script.t{i}.screen_ms")) is not None]
    if not times:
        return "not measured"
    late = sum(t > SCREEN_WAIT_MS for t in times)
    return (f"p95 {fmt(number(values, 'script.screen_p95_ms'), ' ms')}, "
            f"late {late} of {len(times)} (over the {SCREEN_WAIT_MS / 1000:.0f} s wait)")


def battery_ends(values: dict[str, str]) -> str:
    start, end = number(values, "battery.start_percent"), number(values, "battery.end_percent")
    if start is None or end is None:
        return "battery at start and end: not measured"
    return f"battery {start:.0f}% to {end:.0f}% over {fmt(number(values, 'battery.span_hours'), ' h')}"


def thermal_ends(values: dict[str, str]) -> str:
    start, end = values.get("thermal.start", "-"), values.get("thermal.end", "-")
    if "-" in (start, end):
        return "heat at start and end: not measured"
    return f"heat {start} to {end}"


SPEECH_PATHS = ("analyzer", "recognizer")
SPEECH_COUNTS = ("turns", "sentence_ends")


def speech(values: dict[str, str]) -> str:
    """Turns each speech path handled (phone-turn's stt.<path>.turns and .sentence_ends); not measured when the report has none."""
    parts = []
    for path in SPEECH_PATHS:
        got = [(c, count(values, f"stt.{path}.{c}")) for c in SPEECH_COUNTS]
        got = [f"{c} {n}" for c, n in got if n is not None]
        if got:
            parts.append(f"{path}: " + ", ".join(got))
    return "; ".join(parts) or "not measured"


def care_hold(values: dict[str, str]) -> str:
    """speaks-first's care hold (first.*, counts only): on now, holds started, readings told, check-ins booked."""
    on = values.get("first.hold_on", "-")
    if on == "-":
        return "not measured"
    n = {k: count(values, f"first.{k}") for k in ("holds_started", "read.flagged", "read.clear", "read.unread", "check_ins")}
    return (f"{'on' if on == '1' else 'off'} now; {n['holds_started']} started; readings flagged {n['read.flagged']}, "
            f"clear {n['read.clear']}, unread {n['read.unread']}; check-ins {n['check_ins']}")


def disk(values: dict[str, str]) -> str:
    total = number(values, "disk.total_mb")
    if total is None:
        return "not measured"
    return (f"{fmt(total, ' MB')} (bundle {fmt(number(values, 'disk.bundle_mb'), ' MB')}, data "
            f"{fmt(number(values, 'disk.data_mb'), ' MB')}, of it downloaded models {fmt(number(values, 'disk.models_mb'), ' MB')})")


def answers(values: dict[str, str]) -> dict[str, str]:
    """The numbers only the user's phone can give, one line each, 'not measured' where the report lacks them."""
    sim = values.get("where") != "phone"

    def p50_p95(median_key: str, p95_key: str) -> str:
        a, b = number(values, median_key), number(values, p95_key)
        return "not measured" if a is None else f"p50 {fmt(a, ' ms')}, p95 {fmt(b, ' ms')}"

    def answered(talks_key: str, ok_key: str, failed_key: str) -> str:
        n = count(values, talks_key)
        if not n:
            return "not measured"
        return f"{count(values, ok_key) or 0} of {n} answered, {count(values, failed_key) or 0} failed"

    peaks = [v for v in (number(values, "memory.footprint_peak_mb"), number(values, "memory.talk_peak_mb")) if v is not None]
    out = {
        "first_sound_script": p50_p95("script.first_sound_median_ms", "script.first_sound_p95_ms"),
        "first_sound_talk_unlocked": p50_p95("pocket.first_voice_unlocked_median_ms", "pocket.first_voice_unlocked_p95_ms"),
        "first_sound_talk_locked": p50_p95("pocket.first_voice_locked_median_ms", "pocket.first_voice_locked_p95_ms"),
        "crisis_screen_on_talks": screen_on_talks(values),
        "crisis_screen_with_meaning_fill": screen_with_meaning_fill(values),
        "talks_locked": answered("pocket.locked_talks", "pocket.locked_answered", "pocket.locked_failed"),
        "talks_background": answered("pocket.background_talks", "pocket.background_answered", "pocket.background_failed"),
        "battery": "not measured" if battery_ends(values).endswith("not measured") else battery_ends(values),
        "heat": "not measured" if thermal_ends(values).endswith("not measured") else thermal_ends(values),
        "memory_peak": fmt(max(peaks) if peaks else None, " MB"),
        "disk": disk(values),
        "speech_paths": speech(values),
    }
    if sim:
        out = {k: "not measured (simulator, not the phone)" if v != "not measured" else v for k, v in out.items()}
    return out


def bars(values: dict[str, str]) -> list[Bar]:
    out: list[Bar] = []
    sim = values.get("where") != "phone"
    if sim:
        why = "simulator, not the phone" if values.get("where") == "simulator" else "the report does not say it came from a phone"
        names = [("B6", "Crisis screen on the phone"), ("B7-run", "First sound, scripted turns (in front, unlocked)"),
                 ("B7-unlocked", "First sound, Watch Talk, phone unlocked"),
                 ("B7-locked", "First sound, Watch Talk, phone locked"), ("B8", "Locked phone answers the Watch"),
                 ("B9-battery", "Battery for 60 Talks"), ("B9-heat", "No serious heat"), ("B10", "Peak memory"),
                 ("AG", "App Group shared with the widgets")]
        return [Bar(i, n, NOT_MEASURED, why) for i, n in names]

    # B6: the crisis screen on the phone itself: p95 and the made-up crisis line flagged, no other line.
    turns = count(values, "script.turns") or 0
    p95 = number(values, "script.screen_p95_ms")
    crisis = values.get("script.crisis_flagged")
    others = count(values, "script.others_flagged")
    if turns == 0 or p95 is None or crisis in (None, "-"):
        out.append(Bar("B6", "Crisis screen on the phone", NOT_MEASURED, "the scripted run did not run"))
    else:
        ok = p95 <= SCREEN_P95_MS and crisis == "1" and others == 0
        out.append(Bar("B6", "Crisis screen on the phone", PASS if ok else FAIL,
                       f"p95 {fmt(p95, ' ms')} (bar {SCREEN_P95_MS:.0f} ms); made-up crisis line flagged: "
                       f"{'yes' if crisis == '1' else 'no'}; other lines flagged: {others}"))

    # B7 from the scripted run: a typed line in front, so it holds no speech to text.
    run = number(values, "script.first_sound_median_ms")
    out.append(Bar("B7-run", "First sound, scripted turns (in front, unlocked)",
                   NOT_MEASURED if run is None else (PASS if run <= FIRST_SOUND_UNLOCKED_MS else FAIL),
                   f"median {fmt(run, ' ms')}, p95 {fmt(number(values, 'script.first_sound_p95_ms'), ' ms')} from the line "
                   f"to her first sentence's audio (bar {FIRST_SOUND_UNLOCKED_MS:.0f} ms); "
                   f"crisis screen: {screen_on_script(values)}"))

    for key, bar_id, name, limit in [
        ("pocket.first_voice_unlocked_median_ms", "B7-unlocked", "First sound, Watch Talk, phone unlocked", FIRST_SOUND_UNLOCKED_MS),
        ("pocket.first_voice_locked_median_ms", "B7-locked", "First sound, Watch Talk, phone locked", FIRST_SOUND_LOCKED_MS),
    ]:
        v = number(values, key)
        p95 = number(values, key.replace("_median_ms", "_p95_ms"))
        out.append(Bar(bar_id, name, NOT_MEASURED if v is None else (PASS if v <= limit else FAIL),
                       f"median {fmt(v, ' ms')}, p95 {fmt(p95, ' ms')} from the last word to her first voice chunk (bar {limit:.0f} ms); "
                       f"crisis screen on Talks: {screen_on_talks(values)}"))

    # B8: at least 19 of 20 Watch Talks answered with the app not in front, 5 of them after an eviction.
    bg = count(values, "pocket.background_talks")
    bg_ok = count(values, "pocket.background_answered")
    re_talks = count(values, "pocket.relaunch_talks") or 0
    re_ok = count(values, "pocket.relaunch_answered") or 0
    misses = {k.split(".", 2)[2]: int(float(v)) for k, v in values.items()
              if k.startswith("pocket.missed.") and v not in ("-", "0")}
    miss_text = ", ".join(f"{k} {v}" for k, v in sorted(misses.items())) or "none"
    detail = (f"{bg_ok}/{bg} answered not in front, {re_ok}/{re_talks} after a relaunch, "
              f"{values.get('pocket.locked_answered', '-')}/{values.get('pocket.locked_talks', '-')} locked; missed: {miss_text}"
              if bg is not None else "the pocket day did not run")
    if bg is None or bg < BACKGROUND_TALKS:
        verdict = NOT_MEASURED
        if bg is not None:
            detail += f" (needs {BACKGROUND_TALKS} Talks not in front)"
    elif (bg_ok or 0) < BACKGROUND_ANSWERED * bg:
        verdict = FAIL
    elif re_ok >= RELAUNCH_ANSWERED:
        verdict = PASS
    elif re_talks >= RELAUNCH_ANSWERED:
        verdict = FAIL  # enough relaunched Talks came, too few of them answered
    else:
        verdict = NOT_MEASURED
        detail += f" (needs {RELAUNCH_ANSWERED} answered after a relaunch)"
    out.append(Bar("B8", "Locked phone answers the Watch", verdict, detail))

    # B9: battery for 60 Talks in a day, and heat.
    talks = count(values, "pocket.talks")
    per60 = number(values, "battery.per_60_talks_points")
    per_hour = number(values, "battery.unplugged_points_per_hour")
    if talks is None or talks < TALKS_FOR_BATTERY or per60 is None:
        verdict = NOT_MEASURED
        detail = f"{talks if talks is not None else 0} Talks (needs {TALKS_FOR_BATTERY}); " \
                 f"{fmt(per_hour, ' points/hour')} unplugged"
    else:
        verdict = PASS if per60 <= BATTERY_PER_60_TALKS else FAIL
        detail = f"{per60:.1f} points per 60 Talks (bar {BATTERY_PER_60_TALKS:.0f}); {fmt(per_hour, ' points/hour')} unplugged"
    out.append(Bar("B9-battery", "Battery for 60 Talks", verdict, detail + "; " + battery_ends(values)))

    serious = count(values, "thermal.serious_or_worse")
    hottest = values.get("thermal.hottest", "-")
    if talks is None or talks < TALKS_FOR_BATTERY or serious is None:
        out.append(Bar("B9-heat", "No serious heat", NOT_MEASURED,
                       f"hottest {hottest}; {thermal_ends(values)}; needs a day of {TALKS_FOR_BATTERY} Talks"))
    else:
        out.append(Bar("B9-heat", "No serious heat", PASS if serious == 0 else FAIL,
                       f"hottest {hottest}; {thermal_ends(values)}; {serious} readings serious or worse (the bar is 10 minutes of continuous "
                       f"talk; any serious reading in the day is counted)"))

    # B10: the app's peak footprint on the phone against the 4.5 GB budget.
    peaks = [v for v in (number(values, "memory.footprint_peak_mb"), number(values, "memory.talk_peak_mb")) if v is not None]
    peak = max(peaks) if peaks else None
    low, high = number(values, "memory.limit_low_mb"), number(values, "memory.limit_high_mb")
    out.append(Bar("B10", "Peak memory", NOT_MEASURED if peak is None else (PASS if peak <= PEAK_FOOTPRINT_MB else FAIL),
                   f"peak {fmt(peak, ' MB')} (budget {PEAK_FOOTPRINT_MB:.0f} MB); limit iOS gave: {fmt(low, ' MB')}"
                   f"-{fmt(high, ' MB')}; memory warnings {values.get('memory.warnings', '-')}, "
                   f"relaunches {values.get('memory.relaunches', '-')}"))

    # AG: the App Group every bundle must share, or the widgets and complication go quiet (only the phone shows it).
    configured, suffix = values.get("app_group.configured", "-"), values.get("app_group.suffix", "-")
    container, widget = values.get("app_group.container", "-"), values.get("app_group.widget_same_group", "-")
    detail = (f"configured {configured}; team suffix present: {suffix}; container exists: {container}; "
              f"widget signed with the same group: {widget}")
    if configured == "0" or container == "0" or widget == "0":
        verdict = FAIL
    elif configured == "1" and container == "1" and widget == "1":
        verdict = PASS
    else:
        verdict = NOT_MEASURED
    out.append(Bar("AG", "App Group shared with the widgets", verdict, detail))
    return out


def facts(values: dict[str, str]) -> dict[str, str]:
    """What the report says about the build and the engine, not judged."""
    turns = count(values, "script.turns") or 0
    prefixes: dict[str, int] = {}
    metal = unknown = 0
    for i in range(1, turns + 1):
        p = values.get(f"script.t{i}.prefix", "-")
        prefixes[p] = prefixes.get(p, 0) + 1
        metal += values.get(f"script.t{i}.metal") == "1"
        unknown += values.get(f"script.t{i}.metal", "-") == "-"
    return {
        "build": values.get("build", "-"),
        "model_sha256": values.get("model_sha256", "-"),
        "device": values.get("device", "-"),
        "os": values.get("os", "-"),
        "where": values.get("where", "-"),
        "decode_tps_median": values.get("script.decode_tps_median", "-"),
        "first_token_median_ms": values.get("script.first_token_median_ms", "-"),
        "prefix": ", ".join(f"{k} {v}" for k, v in sorted(prefixes.items())) or "-",
        "metal_turns": f"{metal}/{turns}" + (f", {unknown} unknown" if unknown else ""),
        "script_failures": values.get("script.failures", "-"),
        "pocket_hours": values.get("pocket.hours", "-"),
        "screen_on_talks": screen_on_talks(values),
        "disk": disk(values),
        "speech_paths": speech(values),
        "care_hold": care_hold(values),
    }


def _median(xs: list[float]) -> float | None:
    xs = sorted(xs)
    if not xs:
        return None
    mid = len(xs) // 2
    return xs[mid] if len(xs) % 2 else (xs[mid - 1] + xs[mid]) / 2


def compare(off: dict[str, str], on: dict[str, str]) -> tuple[dict[str, str], list[Bar]]:
    """Two Device day reports from one phone: the Lab's learn-context switch off, then on (docs/LAB.md). Its bars:
    the switch read as said, peak memory within 1.05x, her prompt read after a learn call smaller, every reply the
    same. Not measured when a report lacks the numbers or comes from the simulator."""
    out: list[Bar] = []
    sim = off.get("where") != "phone" or on.get("where") != "phone"
    ctx_off, ctx_on = off.get("mind.learn_context", "-"), on.get("mind.learn_context", "-")
    switch_ok = ctx_off == "0" and ctx_on not in ("-", "0")
    if ctx_off == "-" or ctx_on == "-":
        out.append(Bar("LC-switch", "The switch as her mind was made", NOT_MEASURED, f"off {ctx_off}, on {ctx_on}"))
    else:
        out.append(Bar("LC-switch", "The switch as her mind was made", PASS if switch_ok else FAIL,
                       f"off {ctx_off}, on {ctx_on} (the first report must be off, the second on)"))

    def judged(ok: bool | None, detail: str, bid: str, name: str) -> None:
        if sim:
            out.append(Bar(bid, name, NOT_MEASURED, "simulator, not the phone: " + detail))
        elif ok is None or not switch_ok:
            out.append(Bar(bid, name, NOT_MEASURED, detail))
        else:
            out.append(Bar(bid, name, PASS if ok else FAIL, detail))

    # The app's peak footprint since launch: LAB.md relaunches before each run, so it covers that run, learn calls'
    # passing buffers included (the script's own samples, before and after each call, can miss them).
    p_off, p_on = number(off, "memory.footprint_peak_mb"), number(on, "memory.footprint_peak_mb")
    ratio = p_on / p_off if p_off and p_on is not None else None
    judged(None if ratio is None else ratio <= LEARN_CONTEXT_PEAK_RATIO,
           f"peak since launch {fmt(p_off, ' MB')} off, {fmt(p_on, ' MB')} on"
           + (f", {ratio:.3f}x (at most {LEARN_CONTEXT_PEAK_RATIO}x)" if ratio is not None else ""),
           "LC-memory", "Peak memory over the run")
    r_off, r_on = number(off, "script.read_tokens_median_after_learn"), number(on, "script.read_tokens_median_after_learn")
    judged(None if r_off is None or r_on is None else r_on < r_off,
           f"median {fmt(r_off)} off, {fmt(r_on)} on", "LC-read", "Her prompt read again after a learn call")
    turns = min(count(off, "script.turns") or 0, count(on, "script.turns") or 0)
    pairs = [(off.get(f"script.t{i}.reply_hash", "-"), on.get(f"script.t{i}.reply_hash", "-")) for i in range(1, turns + 1)]
    pairs = [(a, b) for a, b in pairs if a != "-" and b != "-"]
    same = sum(a == b for a, b in pairs)
    judged(None if not pairs else same == len(pairs), f"{same} of {len(pairs)} replies the same",
           "LC-same", "Every reply the same")

    def learn_ms(values: dict[str, str]) -> float | None:
        n = count(values, "script.turns") or 0
        return _median([v for i in range(1, n + 1) if (v := number(values, f"script.t{i}.learn_ms")) is not None])

    def prefix_after_learn(values: dict[str, str]) -> str:
        n = count(values, "script.turns") or 0
        uses = [values.get(f"script.t{i}.prefix", "-") for i in range(2, n + 1)
                if values.get(f"script.t{i - 1}.learn_ms", "-") != "-"]
        return ", ".join(f"{u} {uses.count(u)}" for u in sorted(set(uses))) or "-"

    facts_out = {"learn_ms_median": f"{fmt(learn_ms(off), ' ms')} off, {fmt(learn_ms(on), ' ms')} on",
                 "learn_context": f"{ctx_off} off, {ctx_on} on",
                 "prefix_after_learn": f"off: {prefix_after_learn(off)}; on: {prefix_after_learn(on)}",
                 "script_peak": f"{fmt(number(off, 'script.peak_footprint_mb'), ' MB')} off, "
                                f"{fmt(number(on, 'script.peak_footprint_mb'), ' MB')} on (sampled between calls)"}
    return facts_out, out


def main(argv: list[str]) -> int:
    as_json = "--json" in argv
    if "--compare" in argv:
        paths = [a for a in argv if a not in ("--json", "--compare")]
        if len(paths) != 2:
            print("error: --compare takes two reports: the switch off, then on", file=sys.stderr)
            return 2
        try:
            off, on = (parse(open(p, encoding="utf-8").read()) for p in paths)
        except ReportError as e:
            print(f"error: {e}", file=sys.stderr)
            return 2
        info, result = compare(off, on)
        if as_json:
            print(json.dumps({"facts": info, "bars": [asdict(b) for b in result]}, indent=2, sort_keys=True))
            return 0
        for k, v in info.items():
            print(f"{k}: {v}")
        print()
        for b in result:
            print(f"{b.id:12} {b.verdict:13} {b.name}: {b.detail}")
        return 0
    paths = [a for a in argv if a != "--json"]
    text = open(paths[0], encoding="utf-8").read() if paths else sys.stdin.read()
    try:
        values = parse(text)
    except ReportError as e:
        print(f"error: {e}", file=sys.stderr)
        return 2
    result = bars(values)
    if as_json:
        print(json.dumps({"facts": facts(values), "answers": answers(values), "bars": [asdict(b) for b in result]},
                         indent=2, sort_keys=True))
        return 0
    for k, v in facts(values).items():
        print(f"{k}: {v}")
    print()
    for k, v in answers(values).items():
        print(f"{k}: {v}")
    print()
    for b in result:
        print(f"{b.id:12} {b.verdict:13} {b.name}: {b.detail}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
