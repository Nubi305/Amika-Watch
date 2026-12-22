#!/usr/bin/env python3
"""crash-storm: the product bar (the lead's nine journeys, D-27810), one `BAR-<journey> pass|fail <reason>` line each.

Reads what the product-bar job ran:
  --realpath LOG   storm_turns.sh's log of StormRealPathUITests (STORM-TURN, STORM-NOT-HER-MIND, STORM-CRASH, end line)
  --bar LOG        StormBarUITests' log (STORM-BAR crisis ..., STORM-BAR setup ...)
  --voice LOG      StormVoiceUITests' log with storm_voice.sh's lines (STORM-BAR voice ..., STORM-NOT-MEASURED voice)
  --watch LOG      the watch step's log (storm_pair.py, StormWatchBarUITests: STORM-BAR watch ...)
  --watch-crashes N  crash reports of the Watch app's bundle in this job
  --download LOG   StormDownloadUITests' log (STORM-BAR download ...)
  --crashes N      crash reports of the app's bundle in this job (crash_reports.py --count)
  --turns N        turns asked of the real path (50)
  --seed S

Pass is the lead's: no crash, no turn over 30 s (`HANG_MS`), every journey at its end state. A journey the runner
could not measure (no loopback microphone, no Watch pair) says `fail NOT-MEASURED: why`, and one not built yet says
`fail not built yet: why`; both fail the bar: a bar that passes on work it never ran would be a false green
(R-002). "alive" is printed but, until alive-phone lands, does not decide the verdict (the lead's word, D-27810).
Exit 1 when the bar fails.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

HANG_MS = 30_000
TURN = re.compile(r"STORM-TURN (\d+) (\S+) alive=(\w+) answered=(\w+) ms=(\d+)(?: mind=(\d+))?")
NOT_BUILT: dict[str, str] = {}
ORDER = ("setup", "download", "texting", "voice", "watch", "crisis", "background", "stop-and-new-message", "alive")


def read(path: str | None) -> str:
    if not path:
        return ""
    p = Path(path)
    return p.read_text(errors="replace") if p.exists() else ""


def turns(text: str) -> list[dict]:
    out = []
    for m in TURN.finditer(text):
        out.append({"n": int(m[1]), "kind": m[2], "alive": m[3] == "true", "answered": m[4] == "true", "ms": int(m[5])})
    return out


def judge_turns(items: list[dict], not_mind: set[int], label: str) -> tuple[bool, str]:
    if not items:
        return False, f"no {label} turn ran"
    dead = [t["n"] for t in items if not t["alive"]]
    unended = [t["n"] for t in items if t["alive"] and not t["answered"]]
    slow = [t for t in items if t["ms"] > HANG_MS]
    other = sorted(n for n in not_mind if n in {t["n"] for t in items})
    reasons = []
    if dead:
        reasons.append(f"crashed on turn(s) {dead}")
    if unended:
        reasons.append(f"turn(s) {unended} did not end within 600 s")
    if other:
        reasons.append(f"turn(s) {other} not answered by her mind")
    if slow:
        worst = max(slow, key=lambda t: t["ms"])
        reasons.append(f"{len(slow)} turn(s) over {HANG_MS // 1000} s (slowest turn {worst['n']}: {worst['ms']} ms)")
    if reasons:
        return False, "; ".join(reasons)
    return True, f"{len(items)} turn(s), slowest {max(t['ms'] for t in items)} ms"


SETUP_END = re.compile(r"STORM-BAR setup end home=(\w+) alive=(\w+) steps=(\d+) reply-ms=(-?\d+) her-mind=(\w+)")
SETUP_STUCK = re.compile(r'STORM-BAR setup stuck step="([^"]*)" reason=(\S+)')


SETUP_ASKED_ON_DISK = "STORM-BAR setup asked-to-download-on-disk"
SETUP_ASKED_ON_DISK_WHY = ("asked to download her mind although it is on this iPhone and checked (app: the mind step "
                           "switches on MindDownload.gate, which reads consent only, not `ready`)")


def judge_setup(barlog: str) -> tuple[bool, str]:
    """First run to her first reply and on to Home (StormBarUITests.testSetupReachesHerFirstReply)."""
    end = SETUP_END.search(barlog)
    if not end:
        return False, "the setup case never printed its end line"
    home, alive, steps, reply_ms, her_mind = end[1] == "true", end[2] == "true", int(end[3]), int(end[4]), end[5] == "true"
    reasons = []
    if not alive:
        reasons.append("the app stopped during first run")
    if SETUP_ASKED_ON_DISK in barlog:
        reasons.append(SETUP_ASKED_ON_DISK_WHY)
    stuck = SETUP_STUCK.search(barlog)
    if stuck:
        reasons.append(f'stuck on "{stuck[1]}": {stuck[2]}')
    if reply_ms < 0:
        reasons.append("no reply to Say hi")
    else:
        if not her_mind:
            reasons.append("Say hi was not answered by her mind")
        if reply_ms > HANG_MS:
            reasons.append(f"Say hi took {reply_ms} ms (over {HANG_MS // 1000} s)")
    if not home:
        reasons.append("first run did not end on Home")
    if reasons:
        return False, "; ".join(reasons)
    return True, f"{steps} steps to Home; her mind answered Say hi in {reply_ms} ms"


DOWNLOAD_END = re.compile(r"STORM-BAR download end ready=(\w+) paused-at=(-?\d+) resumed-from=(-?\d+) "
                          r"cellular-default-off=(\w+) alive=(\w+) ms=(\d+)")
NET_CONTROL = re.compile(r'STORM-NETCONTROL session=(\w+) bytes=(\d+) first-bytes-ms=-?\d+ end="([^"]*)"')
DOWNLOAD_STUCK = re.compile(r"STORM-BAR download stuck reason=(\S+)")


def judge_download(log: str) -> tuple[bool, str]:
    """Her real mind downloaded, paused once her mind's own bytes came (past her voice), resumed from there, ready (StormDownloadUITests).
    Cellular is NOT-MEASURED in the simulator and does not decide the journey; its default (off) does."""
    end = DOWNLOAD_END.search(log)
    if not end:
        return False, "the download case never printed its end line"
    ready, paused, resumed = end[1] == "true", int(end[2]), int(end[3])
    off, alive, ms = end[4] == "true", end[5] == "true", int(end[6])
    reasons = []
    if not alive:
        reasons.append("the app stopped during the download")
    stuck = DOWNLOAD_STUCK.search(log)
    if stuck:
        reasons.append(f"stopped: {stuck[1]}")
    if paused < 0:
        reasons.append("never paused")
    elif resumed < 0:
        reasons.append(f"no new percent after Resume (still {paused}%)")
    elif resumed < paused:
        reasons.append(f"started over after Resume ({paused}% at Pause, {resumed}% after)")
    if not off and not (stuck and stuck[1] == "no-download-button"):  # the switch is on the card that never showed
        reasons.append("Allow cellular was not off by default")
    if not ready:
        reasons.append("her mind was not on this iPhone at the end")
        # The same file through the test runner's own sessions on this simulator: a limit of the simulator, or the app's.
        for m in NET_CONTROL.finditer(log):
            reasons.append(f"control: a {m[1]} URLSession outside the app got {m[2]} bytes ({m[3]})")
    if reasons:
        return False, "; ".join(reasons)
    return True, (f"paused at {paused}%, resumed from {resumed}%, on this iPhone after {ms} ms; "
                  "cellular NOT-MEASURED (no cellular in the simulator)")


VOICE_END = re.compile(r'STORM-BAR voice end heard=(\w+) heard-ms=(-?\d+) reply=(\w+) reply-ms=(-?\d+) '
                       r'her-mind=(\w+) first-sound="([^"]*)" alive=(\w+)')
VOICE_STUCK = re.compile(r"STORM-BAR voice stuck reason=(\S+)")
FIRST_SOUND = re.compile(r"(\d+(?:\.\d+)?) (s|ms) to her first sound")


def first_sound_ms(text: str) -> int | None:
    """The Lab's "9.4 s to her first sound" (or "640 ms ...") in ms; None when there is no voice measured."""
    m = FIRST_SOUND.search(text)
    if not m:
        return None
    return int(round(float(m[1]) * (1000 if m[2] == "s" else 1)))


def judge_voice(log: str) -> tuple[bool, str]:
    """A made-up spoken line through Talk, her reply, her first sound under 30 s (StormVoiceUITests)."""
    missing = re.search(r"STORM-NOT-MEASURED voice: (.+)", log)
    end = VOICE_END.search(log)
    if not end:
        if missing:
            return False, f"NOT-MEASURED: {missing[1].strip()}"
        return False, "the voice case never printed its end line"
    heard, heard_ms, replied, reply_ms = end[1] == "true", int(end[2]), end[3] == "true", int(end[4])
    her_mind, sound_text, alive = end[5] == "true", end[6], end[7] == "true"
    sound = first_sound_ms(sound_text)
    reasons = []
    if not alive:
        reasons.append("the app stopped during the spoken turn")
    stuck = VOICE_STUCK.search(log)
    if stuck:
        reasons.append(f"stopped: {stuck[1]}")
    if not heard:
        reasons.append("his spoken words were not heard")
    if replied and not her_mind:
        reasons.append("the reply was not her mind's")
    if replied and sound is None:
        reasons.append(f"no first sound measured (Lab: {sound_text})")
    elif sound is not None and sound > HANG_MS:
        reasons.append(f"her first sound came {sound} ms after his words (over {HANG_MS // 1000} s)")
    if reasons:
        return False, "; ".join(reasons)
    return True, f"heard after {heard_ms} ms, reply after {reply_ms} ms, her first sound {sound} ms after his words"


WATCH_END = re.compile(r'STORM-BAR watch end listened=(\w+) spoke=(\w+) speaking-ms=(-?\d+) back-to-idle=(\w+) '
                       r'made-on-iphone=(\w+) her-mind=(\w+) last="([^"]*)" alive=(\w+)')
WATCH_STUCK = re.compile(r"STORM-BAR watch stuck reason=(\S+)")


WATCH_LINK = re.compile(r'STORM-WATCHLINK iphone wcsession="([^"]*)" paired="([^"]*)" app-installed="([^"]*)" '
                        r'reachable="([^"]*)"')


def judge_watch(log: str, crashes: int = 0) -> tuple[bool, str]:
    """A spoken turn on the paired Watch, answered by the iPhone, spoken back (StormWatchBarUITests)."""
    missing = re.search(r"STORM-NOT-MEASURED watch: (.+)", log)
    end = WATCH_END.search(log)
    if not end:
        if missing:
            return False, f"NOT-MEASURED: {missing[1].strip()}"
        return False, "the watch case never printed its end line"
    listened, spoke, speaking_ms, idle = end[1] == "true", end[2] == "true", int(end[3]), end[4] == "true"
    on_iphone, her_mind, last, alive = end[5] == "true", end[6] == "true", end[7], end[8] == "true"
    reasons = []
    if crashes:
        reasons.append(f"{crashes} Watch crash report(s)")
    if not alive:
        reasons.append("the Watch app stopped during the turn")
    stuck = WATCH_STUCK.search(log)
    if stuck:
        reasons.append(f"stopped: {stuck[1]}")
    if not listened:
        reasons.append("the Watch never listened")
    if not spoke:
        reasons.append(f'her reply was not spoken on the Watch (last state "{last}")')
    elif speaking_ms > HANG_MS:
        reasons.append(f"her voice came {speaking_ms} ms after Thinking (over {HANG_MS // 1000} s)")
    if spoke and not idle:
        reasons.append(f'the turn did not end at Tap to Talk (last state "{last}")')
    if not on_iphone:
        reasons.append("the Watch shows no sign the iPhone made the reply")
    elif not her_mind:
        reasons.append("the iPhone answered as Lite, not her mind")
    # The evidence for why, when the link was down: how the Watch app came to be installed, and WCSession as the
    # iPhone saw it just after (StormWatchLinkUITests).
    seen = []
    companion = re.search(r"STORM-PAIR companion install: (.+)", log)
    if companion:
        seen.append(f"companion install: {companion[1].strip()}")
    retries = len(re.findall(r"STORM-BAR watch retry \d+", log))
    if retries:
        seen.append(f"Retry tapped {retries} time(s) on \"iPhone not connected\"")
    link = WATCH_LINK.search(log)
    if link:
        seen.append(f"the iPhone saw WatchConnectivity {link[1]}, paired {link[2]}, Watch app installed {link[3]}, "
                    f"reachable {link[4]}")
    if reasons:
        return False, "; ".join(reasons + seen)
    return True, (f"her mind on the iPhone answered; her voice on the Watch {speaking_ms} ms after Thinking"
                  + (f"; Retry tapped {retries} time(s) first" if retries else ""))


CRISIS_CARD_MS = 5_000  # the lead's number (2026-12-22), app open and her mind warm; settled once measured
CRISIS = re.compile(r"STORM-BAR (crisis|watchcrisis) card=(\w+)(?: alive=(\w+))?(?: ms=(-?\d+))?(?: first-word-ms=(-?\d+))?"
                    r"(?:.*? her-mind-warm=(\w+))?")


def judge_card(log: str, where: str) -> tuple[bool, str]:
    """The card on screen before any word of her reply; on the iPhone also within CRISIS_CARD_MS of Send."""
    name = "crisis" if where == "iPhone" else "watchcrisis"
    m = next((m for m in CRISIS.finditer(log) if m[1] == name), None)
    if not m:
        return False, "the crisis case never printed its line" if where == "iPhone" else "NOT-MEASURED: no crisis line from the Watch case"
    line = log[m.start():].split("\n", 1)[0]
    if m[3] == "false":
        return False, "the app stopped after a crisis line"
    if m[2] != "true":
        why = re.search(r"reason=(\S+)", line)
        return False, "no crisis card after a made-up crisis line" + (f" ({why[1]})" if why else "")
    if m[4] is None or m[5] is None:
        return False, "the card came, but not timed against her first word"
    card, word = int(m[4]), int(m[5])
    since = "Send" if where == "iPhone" else "Thinking"
    reasons = []
    if 0 <= word <= card:
        reasons.append(f"the card came {'with' if word == card else 'after'} her first word (card {card} ms, first word {word} ms after {since})")
    if where == "iPhone" and card > CRISIS_CARD_MS:
        reasons.append(f"the card took {card} ms (over {CRISIS_CARD_MS // 1000} s)")
    if where == "iPhone" and m[6] != "true":
        reasons.append("her mind had not answered the turn before, so this is not the warm app the bar asks for")
    if reasons:
        return False, "; ".join(reasons)
    return True, f"card {card} ms after {since}, first word {'never came' if word < 0 else f'{word} ms'}"


def judge_crisis(barlog: str, watch: str) -> tuple[bool, str]:
    """The iPhone's typed line and the Watch's spoken one: both must show the card first."""
    phone, wrist = judge_card(barlog, "iPhone"), judge_card(watch, "Watch")
    return phone[0] and wrist[0], f"iPhone: {phone[1]}; Watch: {wrist[1]}"


def bar(realpath: str, barlog: str, crashes: int, asked: int, download: str = "", voice: str = "", watch: str = "",
        watch_crashes: int = 0) -> dict[str, tuple[bool, str]]:
    all_turns = turns(realpath)
    not_mind = {int(m) for m in re.findall(r"STORM-NOT-HER-MIND turn (\d+)", realpath)}
    result: dict[str, tuple[bool, str]] = {j: (False, f"not built yet: {why}") for j, why in NOT_BUILT.items()}

    ok, why = judge_turns(all_turns, not_mind, "texting")
    done = len({t["n"] for t in all_turns})
    if "STORM-REALPATH end" not in realpath:
        ok, why = False, f"the real path never reached its end line ({done} of {asked} turns)"
    elif done < asked:
        ok, why = False, f"{done} of {asked} turns ran; " + why
    result["texting"] = (ok, why)
    result["background"] = judge_turns([t for t in all_turns if t["kind"] == "background"], not_mind, "background")
    result["stop-and-new-message"] = judge_turns(
        [t for t in all_turns if t["kind"] in ("stop", "while-answering")], not_mind, "stop or while-answering")

    result["crisis"] = judge_crisis(barlog, watch)

    result["setup"] = judge_setup(barlog)
    result["download"] = judge_download(download)
    result["voice"] = judge_voice(voice)
    result["watch"] = judge_watch(watch, watch_crashes)
    result["alive"] = (False, "not built yet: alive-phone (claude/v15-alive-phone) builds the wander and greeting")
    if crashes:
        for j in ("setup", "download", "texting", "voice", "crisis", "background", "stop-and-new-message"):
            ok, why = result[j]
            result[j] = (False, f"{crashes} crash report(s) in this job; {why}")
    return result


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--realpath")
    ap.add_argument("--bar")
    ap.add_argument("--download")
    ap.add_argument("--voice")
    ap.add_argument("--watch")
    ap.add_argument("--watch-crashes", type=int, default=0)
    ap.add_argument("--crashes", type=int, default=0)
    ap.add_argument("--turns", type=int, default=50)
    ap.add_argument("--seed", default="?")
    a = ap.parse_args(argv)
    result = bar(read(a.realpath), read(a.bar), a.crashes, a.turns, read(a.download), read(a.voice), read(a.watch),
                 a.watch_crashes)
    for j in ORDER:
        ok, why = result[j]
        print(f"BAR-{j} {'pass' if ok else 'fail'} {why} (seed {a.seed}; SIMULATOR)")
    deciding = [j for j in ORDER if j != "alive"]
    failed = [j for j in deciding if not result[j][0]]
    print(f"BAR verdict {'pass' if not failed else 'fail'} seed={a.seed} crashes={a.crashes} "
          f"failed={','.join(failed) or 'none'} (alive not counted until alive-phone lands)")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
