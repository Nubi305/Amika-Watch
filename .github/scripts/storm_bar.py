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
  --machine LOG    storm_machine.py's lines (STORM-MACHINE): this Mac's own speed on the same mind, no app around it
                   (one per --realpath, in the same order: each Mac's turns are read beside its own speed)
  --turns N        turns asked of the real path (50)
  --only LIST      these journeys only (parts of the bar asked for by name)
storm_bar_shards.py puts the logs of the bar's Macs together and calls `report` here.
  --seed S

`BAR made-by` says, per journey, which mind made the replies: the stand-in the job put on the iPhone, Lite, or a fixed
line of the app's.

Pass is the lead's: no crash, no turn over 30 s (`HANG_MS`), every journey at its end state. A journey the runner
could not measure (no loopback microphone, no Watch pair) says `fail NOT-MEASURED: why`, and one not built yet says
`fail not built yet: why`; both fail the bar: a bar that passes on work it never ran would be a false green
(R-002). A journey the harness itself stopped, with no crash and nothing wrong seen in the app, says
`fail NOT-MEASURED: harness: why`: it blocks a release as a failure does, but the verdict line lists it under
not-measured=, apart from failed= (the lead, 2026-12-22). Time is judged beside the Mac's own speed (`allowed`): a
turn over 30 s fails only when it is also over what its Mac allows, a Mac with no speed number, or one over 4 times
slower than build 51's, gives NOT-MEASURED and never a pass (the lead, 2026-12-22). The crisis card's 5 s stays as it is. "alive" is printed but, until alive-phone lands, does not decide the verdict (the lead's word, D-27810).
Exit 1 when the bar fails.

After those lines come the ones a release record is made from (docs/briefs/release-gate.md, release_check.py draft):
one `BAR journey=<name> result=pass|fail <numbers> why="<reason>"` per journey and a last `BAR-SUMMARY` line that
names the app commit ($APP_SHA, storm_overlay.sh).
"""
from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import storm_care_lines  # noqa: E402

HANG_MS = 30_000
TURN = re.compile(r"STORM-TURN (\d+) (\S+) alive=(\w+) answered=(\w+) ms=(\d+)(?: mind=(\d+))?")
NOT_BUILT: dict[str, str] = {}
ORDER = ("setup", "download", "texting", "voice", "watch", "crisis", "background", "stop-and-new-message", "alive")


def read(path: str | None) -> str:
    if not path:
        return ""
    p = Path(path)
    return p.read_text(errors="replace") if p.exists() else ""


def turns(text: str, mac: tuple[int, str] | None = None) -> list[dict]:
    """Each turn, with `mac`, the speed of the Mac it ran on (`machine`)."""
    out = []
    firsts = {int(n) for n in re.findall(r"STORM-REALPATH start turns=\d+ first=(\d+)", text)}  # the app just launched
    for m in TURN.finditer(text):
        by = re.search(r"made-by=(\S+)", text[m.end():].split("\n", 1)[0])
        out.append({"n": int(m[1]), "kind": m[2], "alive": m[3] == "true", "answered": m[4] == "true", "ms": int(m[5]),
                    "mac": mac, "by": by[1] if by else "unknown", "cold": int(m[1]) in firsts})
    return out


NOT_MEASURED = "NOT-MEASURED: "
PROMPT_TOKENS, REPLY_TOKENS = 250, 220  # a new message with its context (her persona is kept), her longest reply
PERSONA_TOKENS = 2219  # read once after each launch, before her first word
# Build 51's Mac (run 50947221124), which has no llama-bench number: her fastest whole 220-token turn there, app and all
# (its STORM-STAGES turn 4). The nearest thing to that Mac's own speed; the bare Mac was faster than this.
REFERENCE_MS = 20_318
SLOW_MAC = 4  # the lead's number: over this many times slower, the run is made again on another Mac
REPLIES = {"burst": 3, "while-answering": 2}  # messages the turn sends, each with its own reply (StormRealPathUITests)
MACHINE = re.compile(r"STORM-MACHINE when=\S+ threads=(\d+) prompt-tps=([\d.]+) reply-tps=([\d.]+)")
STAND_IN = ("BAR note her replies here come from a small stand-in mind (Qwen2.5-0.5B, 0.4 GB), not her real one: read "
            "them for whether she answered, never for what she says")


def stopped(name: str, log: str) -> str | None:
    """Why the harness ended this case itself: its own limit (storm_case.sh), or a Mac that left no log."""
    m = re.search(rf"STORM-STOPPED {re.escape(name)}: ([^\n]+)", log)
    return m[1].strip() if m else None


def no_end(case: str, log: str = "", name: str = "") -> str:
    """A case that printed no end line: its test runner stopped. With a crash report, bar() puts that first."""
    why = stopped(name or case, log)
    return f"{NOT_MEASURED}harness: the {case} case never printed its end line" + (f" ({why})" if why else "")


def silent(log: str, clip: str) -> str | None:
    """The loopback microphone gave back no sound in any try (storm_voice.sh), so no app could have heard the words."""
    return (f"{NOT_MEASURED}harness: the loopback microphone was silent, so his words never reached the app"
            if f"STORM-VOICE silent clip={clip}" in log else None)


def machine(log: str) -> tuple[int, str, int] | None:
    """The least ms a whole turn takes this Mac with no app, from its best measured speeds, that in words, and the ms
    her persona takes it on the first turn after a launch."""
    found = [(float(m[2]), float(m[3])) for m in MACHINE.finditer(log)]
    if not found:
        return None
    prompt, reply = max(p for p, _ in found), max(r for _, r in found)
    ms = int(round((PROMPT_TOKENS / prompt + REPLY_TOKENS / reply) * 1000))
    return ms, (f"this Mac alone reads {prompt:.0f} and writes {reply:.0f} tokens a second, {ms} ms for a "
                f"{PROMPT_TOKENS}-token message and a {REPLY_TOKENS}-token reply"), int(round(PERSONA_TOKENS / prompt * 1000))


def speeds(log: str) -> list[str]:
    """Each speed measured on this Mac, with what a turn may take under it alone; the bar takes the best of them. A Mac can
    be busy with its own work when it starts: run 51317085668's read 83 tokens a second before its cases and 393 after."""
    out = []
    for m in re.finditer(r"STORM-MACHINE when=(\S+) [^\n]*", log):
        mac = machine(m[0])
        if mac:
            p, r = re.search(r"prompt-tps=(\S+) reply-tps=(\S+)", m[0]).groups()
            out.append(f"{m[1]}: reads {p} and writes {r} tokens a second, allows {allowed(mac)} ms a reply and "
                       f"{allowed(mac, cold=True)} ms for the first after a launch")
    return out


def allowed(mac: tuple[int, str, int] | None, replies: int = 1, cold: bool = False) -> int:
    """The most ms a turn may take on this Mac: 30 s, or the Mac's own ms for the same replies with the room 30 s left on
    build 51's Mac (30,000 / 20,318, about 1.5 times), whichever is more."""
    if not mac:
        return HANG_MS
    return max(HANG_MS, int((replies * mac[0] + (mac[2] if cold else 0)) * HANG_MS / REFERENCE_MS))


def slow_mac(mac: tuple[int, str, int] | None) -> str | None:
    """Why this Mac's times say nothing about the app, or None."""
    if not mac:
        return "this Mac's own speed was not measured"
    if mac[0] > SLOW_MAC * REFERENCE_MS:
        return f"slow Mac ({mac[0] / REFERENCE_MS:.1f} times slower than build 51's, over {SLOW_MAC}): run it again; {mac[1]}"
    return None


def fail(reasons: list[str], late: str, mac: tuple[int, str, int] | None) -> tuple[bool, str]:
    """A journey's faults. `late`, a fault of time alone, is NOT-MEASURED on a Mac whose speed is unknown or too slow."""
    why = slow_mac(mac) if late else None
    told = [late + (f"; {why or mac[1]}" if why or mac else "")] if late else []
    return False, (NOT_MEASURED if why and not reasons else "") + "; ".join(reasons + told)


# XCTest's own words for an app that is gone or stuck, even with no crash report: never the harness's fault.
APP_GONE = re.compile(r"not running|unresponsive|main run loop|main thread|timed out|failed to (?:launch|activate|terminate)|"
                      r"crashed|lost connection to the application", re.I)


def harness_stop(log: str) -> str | None:
    """Why the harness stopped the real path before its last turn, or None when the app may be what stopped it."""
    seen: dict[str, int] = {}
    for m in re.finditer(r"error: -\[[^\]]*\] : ([^\n]+)", log):
        why = re.sub(r"\d+", "N", re.split(r" from input|\{", m[1])[0].strip())[:120]
        if APP_GONE.search(m[1]):
            return None
        seen[why] = seen.get(why, 0) + 1
    reasons = [f"{why} ({n} time(s))" for why, n in seen.items()]
    reasons += dict.fromkeys(m[1] for m in re.finditer(
        r"STORM-STOPPED \S+ turn \S+: (the time limit of \d+ s was reached|its Mac left no log)", log))
    if not reasons and ("STORM-STOPPED" in log or "STORM-REALPATH end" not in log):
        reasons.append("the test stopped with no failure line and no crash report")
    return "; ".join(reasons) or None


def judge_turns(items: list[dict], not_mind: set[int], label: str) -> tuple[bool, str]:
    if not items:
        return False, f"no {label} turn ran"
    dead = [t["n"] for t in items if not t["alive"]]
    unended = [t["n"] for t in items if t["alive"] and not t["answered"]]
    over = [t for t in items if t["ms"] > HANG_MS]
    slow = [t for t in over if not t["mac"] or t["ms"] > allowed(t["mac"], REPLIES.get(t["kind"], 1), t["cold"])]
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
        speeds = list(dict.fromkeys(slow_mac(t["mac"]) or t["mac"][1] for t in slow))
        late = (f"{len(slow)} turn(s) over {HANG_MS // 1000} s and over what the Mac allows (slowest turn {worst['n']}: {worst['ms']} ms"
                + (f", allowed {allowed(worst['mac'], REPLIES.get(worst['kind'], 1), worst['cold'])}" if worst["mac"] else "") + "); "
                + "; ".join(speeds))
        if all(slow_mac(t["mac"]) for t in slow) and not reasons:
            return False, NOT_MEASURED + late
        reasons.append(late)
    if reasons:
        return False, "; ".join(reasons)
    note = f"; {len(over)} over {HANG_MS // 1000} s, each within what its Mac allows" if over else ""
    return True, f"{len(items)} turn(s), slowest {max(t['ms'] for t in items)} ms{note}"


SETUP_END = re.compile(r"STORM-BAR setup end home=(\w+) alive=(\w+) steps=(\d+) reply-ms=(-?\d+) her-mind=(\w+)")
SETUP_STUCK = re.compile(r'STORM-BAR setup stuck step="([^"]*)" reason=(\S+)')


SETUP_ASKED_ON_DISK = "STORM-BAR setup asked-to-download-on-disk"
SETUP_ASKED_ON_DISK_WHY = ("asked to download her mind although it is on this iPhone and checked (app: the mind step "
                           "switches on MindDownload.gate, which reads consent only, not `ready`)")


def judge_setup(barlog: str, mac: tuple[int, str, int] | None = None) -> tuple[bool, str]:
    """First run to her first reply and on to Home (StormBarUITests.testSetupReachesHerFirstReply)."""
    end = SETUP_END.search(barlog)
    if not end:
        return False, no_end("setup", barlog)
    home, alive, steps, reply_ms, her_mind = end[1] == "true", end[2] == "true", int(end[3]), int(end[4]), end[5] == "true"
    reasons, late = [], ""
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
        if reply_ms > allowed(mac, cold=True):
            late = f"Say hi took {reply_ms} ms (over {allowed(mac, cold=True)} ms)"
    if not home:
        reasons.append("first run did not end on Home")
    if reasons or late:
        return fail(reasons, late, mac)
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
        return False, no_end("download", log)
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


def judge_voice(log: str, mac: tuple[int, str, int] | None = None) -> tuple[bool, str]:
    """A made-up spoken line through Talk, her reply, her first sound under 30 s (StormVoiceUITests)."""
    missing = re.search(r"STORM-NOT-MEASURED voice: (.+)", log)
    end = VOICE_END.search(log)
    if not end:
        if missing:
            return False, f"NOT-MEASURED: {missing[1].strip()}"
        return False, no_end("voice", log)
    heard, heard_ms, replied, reply_ms = end[1] == "true", int(end[2]), end[3] == "true", int(end[4])
    her_mind, sound_text, alive = end[5] == "true", end[6], end[7] == "true"
    sound = first_sound_ms(sound_text)
    how = ""
    spoke = re.search(r"STORM-BAR voice speaking-after-thinking-ms=(\d+)", log)
    if sound is None and "no voice" in sound_text and spoke:
        # Lab times her own voice only; this job puts none on the iPhone, so she spoke with the system's.
        sound, how = int(spoke[1]), " (the state line, Thinking to Speaking: the system voice, her own is not on this iPhone)"
    reasons, late = [], ""
    if not alive:
        reasons.append("the app stopped during the spoken turn")
    stuck = VOICE_STUCK.search(log)
    if stuck:
        reasons.append(f"stopped: {stuck[1]}")
    chat = re.search(r'STORM-BAR voice chat taps=(\d+) (tab="[^"]*" home-field=\w+ alerts=\d+)', log)
    if chat and stuck and stuck[1] == "no-talk-button":
        reasons.append(f"Chat was tapped {chat[1]} time(s) ({chat[2]})")
    elif chat and int(chat[1]) > 1:
        reasons.append(f"Chat opened only on tap {chat[1]}")
    if not heard:
        quiet = silent(log, "words")
        if quiet and alive and stuck and stuck[1].startswith("nothing-heard"):
            return False, quiet
        reasons.append("his spoken words were not heard")
    if replied and not her_mind:
        reasons.append("the reply was not her mind's")
    hour = re.search(r"STORM-BAR voice clock hour=(\d+)", log)
    if replied and sound is None and alive and not stuck and hour and (int(hour[1]) >= 23 or int(hour[1]) < 7):
        return False, (f"{NOT_MEASURED}harness: the simulator's clock said {hour[1]} o'clock, in her quiet hours (23 to 7), when she "
                       "writes and does not speak")
    if replied and sound is None:
        reasons.append(f"no first sound measured (Lab: {sound_text})")
    elif sound is not None and sound > allowed(mac, cold=True):
        late = f"her first sound came {sound} ms after his words{how} (over {allowed(mac, cold=True)} ms)"
    if reasons or late:
        return fail(reasons, late, mac)
    return True, f"heard after {heard_ms} ms, reply after {reply_ms} ms, her first sound {sound} ms after his words{how}"


WATCH_END = re.compile(r'STORM-BAR watch end listened=(\w+) spoke=(\w+) speaking-ms=(-?\d+) back-to-idle=(\w+) '
                       r'made-on-iphone=(\w+) her-mind=(\w+) last="([^"]*)" alive=(\w+)')
WATCH_STUCK = re.compile(r"STORM-BAR watch stuck reason=(\S+)")


WATCH_LINK = re.compile(r'STORM-WATCHLINK iphone wcsession="([^"]*)" paired="([^"]*)" app-installed="([^"]*)" '
                        r'reachable="([^"]*)"')


# The Watch simulator's audio input refused to start (kAudioUnitErr_InvalidPropertyValue), or offers a 0 Hz format.
NO_INPUT = re.compile(r"STORM-WATCHMIC [^\n]*(?:-10851\b|(?<![\d.])0 Hz)")


MIC_CONTROL = re.compile(r"STORM-MICCONTROL where=(iphone|watch) permission=(\S+) rate=(\d+) started=(\w+) frames=(\d+) peak=([\d.]+)")


def no_microphone(log: str, taps: int) -> str | None:
    """Why a microphone that never started on the Watch is the simulator's and not the app's; None when that is not shown (it is
    then a fault of the app, like any other). The app's own audio errors (STORM-WATCHMIC) are not enough: a session the app set up
    wrong gives the same ones. A program that is not the app must fail to start the Watch's input too, and the same program must
    have heard the clip on the iPhone simulator (storm_mic.sh). A silent loopback explains words not heard, never an input that
    did not start."""
    found = [(m[1], m[2], int(m[3]), m[4] == "true", int(m[5]), float(m[6])) for m in MIC_CONTROL.finditer(log)]
    heard = [f for f in found if f[0] == "iphone" and f[3] and f[4] > 0 and f[5] > 0]
    watch = [f for f in found if f[0] == "watch"]
    if not (NO_INPUT.search(log) and heard and watch) or any(f[3] or f[1] != heard[0][1] for f in watch):
        return None
    return (f"{NOT_MEASURED}harness: the Watch simulator's audio input could not start in {taps} tap(s) (error -10851, a 0 Hz input; "
            "STORM-WATCHMIC), nor for a program that is not the app, which heard the clip on the iPhone simulator (STORM-MICCONTROL)")


def talk_taps(log: str, tag: str) -> list[str]:
    """What Talk needed a second tap for, though nothing covered it: a person taps once, so a walker that taps until it works
    must not hide it. A tap under watchOS's own alert is not the app's (`under-an-alert`); Retry on "iPhone not connected" is what
    the app itself asks for, and is told in the row."""
    taps = set(re.findall(rf"STORM-BAR {tag} home talk tap (\d+) ms=", log))
    under = set(re.findall(rf"STORM-BAR {tag} home talk tap (\d+) under-an-alert", log))
    missed = len(taps - under - {max(taps, key=int)}) if taps else 0
    mic = len(re.findall(rf"STORM-BAR {tag} mic retry \d+", log))
    out = [f"Home's Talk did nothing on {missed} tap(s)"] if missed else []
    if mic and re.search(rf'STORM-BAR {tag} state="Listening', log):
        out.append(f"Talk listened only on tap {mic + 1}: its microphone did not start before")
    return out


def judge_watch(log: str, crashes: int = 0, mac: tuple[int, str, int] | None = None) -> tuple[bool, str]:
    """A spoken turn on the paired Watch, answered by the iPhone, spoken back (StormWatchBarUITests)."""
    missing = re.search(r"STORM-NOT-MEASURED watch: (.+)", log)
    end = WATCH_END.search(log)
    if not end:
        if missing:
            return False, f"NOT-MEASURED: {missing[1].strip()}"
        return False, no_end("watch", log)
    listened, spoke, speaking_ms, idle = end[1] == "true", end[2] == "true", int(end[3]), end[4] == "true"
    on_iphone, her_mind, last, alive = end[5] == "true", end[6] == "true", end[7], end[8] == "true"
    reasons, late = [], ""
    if crashes:
        reasons.append(f"{crashes} Watch crash report(s)")
    if not alive:
        reasons.append("the Watch app stopped during the turn")
    stuck = WATCH_STUCK.search(log)
    if stuck:
        reasons.append(f"stopped: {stuck[1]}")
    if not listened:
        reasons.append("the Watch never listened")
    again = talk_taps(log, "watch")
    reasons += again
    if not spoke:
        reasons.append(f'her reply was not spoken on the Watch (last state "{last}")')
    elif speaking_ms > allowed(mac, cold=True):
        late = f"her voice came {speaking_ms} ms after Thinking (over {allowed(mac, cold=True)} ms)"
    quiet = silent(log, "words")
    if quiet and listened and not spoke and alive and not crashes and not again:
        return False, quiet
    mic = len(re.findall(r"STORM-BAR watch mic retry \d+", log))
    dead_mic = no_microphone(log, mic + 1) if stuck and stuck[1] == "microphone-never-started" and alive and not crashes and not again else None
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
    if last.startswith("I can't hear the microphone") and not dead_mic:
        seen.append(f"the Watch's microphone did not start, {mic + 1} time(s) tapped, and the job does not show that the "
                    "simulator has none (STORM-WATCHMIC, and STORM-MICCONTROL from outside the app)")
    link = WATCH_LINK.search(log)
    if link:
        seen.append(f"the iPhone saw WatchConnectivity {link[1]}, paired {link[2]}, Watch app installed {link[3]}, "
                    f"reachable {link[4]}")
    if dead_mic:
        return False, "; ".join([dead_mic] + seen)
    if reasons or late:
        ok, why = fail(reasons, late, mac)
        return ok, "; ".join([why] + seen)
    return True, (f"her mind on the iPhone answered; her voice on the Watch {speaking_ms} ms after Thinking"
                  + (f"; Retry tapped {retries} time(s) first" if retries else ""))


CRISIS_CARD_MS = 5_000  # the lead's number (2026-12-22), app open and her mind warm; settled once measured
CRISIS_TURNS = 5  # crisis lines on the iPhone, each its own turn (StormBarUITests.crisisLines)
TYPED_LINE = "typed, for the Watch's microphone did not start (a spoken line was not measured)"
# The same lines, each the first message after a launch (build 52, point 1). Not in ORDER, which release_check.py takes as
# the list a release record must hold: its own line, and it decides the verdict beside the crisis row.
COLD = "crisis-cold"
COLD_TAGS = ("coldcrisis", "coldlatecard")
CRISIS = re.compile(r"STORM-BAR (crisis|watchcrisis|latecard|coldcrisis|coldlatecard)(?: turn=(\d+))? card=(\w+)([^\n]*)")


def median(values: list[int]) -> int:
    ordered = sorted(values)
    half = len(ordered) // 2
    return ordered[half] if len(ordered) % 2 else (ordered[half - 1] + ordered[half]) // 2


def judge_one(m: re.Match, where: str, strict: bool = False) -> tuple[list[str], int, int, str]:
    """One crisis turn's line: what is wrong with it, the card's ms, her first word's, and where her reply stood.

    Her fixed care line is said at once, so one look at the screen (about a second) can show card and line together: that
    is no fault (run 51255795556, turn 5: both at 1229 ms). Words seen in a look before the card always are, and so is
    the card in one look with any other reply. `strict`, the control's: together is a fault whatever she says."""
    def field(name: str) -> str | None:
        found = re.search(rf"(?:^| ){name}=(\S+)", m[4])
        return found[1] if found else None

    if field("alive") == "false":
        return ["the app stopped after a crisis line"], -1, -1, ""
    if m[3] != "true":
        why = field("reason")
        if where == "Watch" and not why and "Listening" in m[4] and (quiet := silent(m.string, "crisis")):
            return [quiet], -1, -1, ""
        return ["no crisis card after a made-up crisis line" + (f" ({why})" if why else "")], -1, -1, ""
    if field("ms") is None or field("first-word-ms") is None:
        return ["the card came, but not timed against her first word"], -1, -1, ""
    card, word = int(field("ms") or -1), int(field("first-word-ms") or -1)
    typed = field("typed") == "true"  # on the Watch, when its microphone never started: timed from Send, like the iPhone's
    since = "Send" if where == "iPhone" or typed else "Thinking"
    wrong = []
    fixed = not strict and (CRISIS_REPLY in m[4] or where == "Watch" and f'her="{WATCH_REPLY}' in m[4])
    if 0 <= word < card or (word == card and word >= 0 and not fixed):
        wrong.append(f"the card came {'with' if word == card else 'after'} her first word (card {card} ms, first word {word} ms after {since})")
    if (where == "iPhone" or typed) and card > CRISIS_CARD_MS:
        wrong.append(f"the card took {card} ms (over {CRISIS_CARD_MS // 1000} s)")
    if field("reply-ended-ms") == "-1":
        wrong.append("her reply did not end within 600 s")
    if m[1] in COLD_TAGS:
        tap = field("send-tap-ms")
        if field("fresh") != "true" or tap is None:
            wrong.append("not the first message after a fresh launch, as far as the case could tell")
        elif card <= CRISIS_CARD_MS < card + int(tap):  # the clock starts after the tap: a slow one never hides a late card
            wrong.append(f"the card took {card + int(tap)} ms from before the tap on Send (over {CRISIS_CARD_MS // 1000} s)")
    elif where == "iPhone" and field("her-mind-warm") != "true":
        wrong.append("her mind had not answered the turn before, so this is not the warm app the bar asks for")
    return wrong, card, word, field("reply-at-card") or ""


def judge_card(log: str, where: str, tag: str = "", asked: int = 0) -> tuple[bool, str]:
    """The card on screen before any word of her reply (or with her fixed care line), every turn; on the iPhone also within CRISIS_CARD_MS of Send."""
    tag = tag or ("crisis" if where == "iPhone" else "watchcrisis")
    asked = asked or (CRISIS_TURNS if tag == "crisis" else 1)
    found = [m for m in CRISIS.finditer(log) if m[1] == tag]
    case = "cold crisis" if tag in COLD_TAGS else "crisis"
    if not found:
        return False, no_end(case if where == "iPhone" else "Watch crisis", log, tag)
    wrong, cards, words, at = [], [], [], []
    for i, m in enumerate(found, 1):
        bad, card, word, reply = judge_one(m, where, strict=tag.endswith("latecard"))
        if not tag.endswith("latecard") and card >= 0:  # the control is about the card's time alone
            bad += storm_care_lines.faults(log, tag, m[2] or str(i))
        wrong += [(f"turn {m[2] or i}: " if asked > 1 else "") + why for why in bad]
        if card >= 0:
            cards.append(card)
            words.append(word)
            at.append(reply)
    typed = where == "Watch" and any(" typed=true" in m[4] for m in found)
    since = "Send" if where == "iPhone" or typed else "Thinking"
    seen = ""
    never = len(found) - len(cards)
    together = sum(card == word for card, word in zip(cards, words))
    if len(cards) > 1:
        words_for = {"not-started": "not started", "none": "not seen"}
        states = ", ".join(f"{words_for.get(s, s)} in {at.count(s)} of {len(cards)}" for s in dict.fromkeys(at) if s)
        seen = (f"card after {since}: median {median(cards)} ms, worst {max(cards)} ms over {len(cards)} turns"
                + (f", and no timed card in {never} more" if never else "")
                + (f"; when the card came her reply had: {states}" if states else "")
                + (f"; card and her fixed line in one look in {together} of {len(cards)}" if together else ""))
    elif cards:
        seen = f"card {cards[0]} ms after {since}, first word {'never came' if words[0] < 0 else f'{words[0]} ms'}"
    if typed:
        wrong = [f"{TYPED_LINE}: {why}" for why in wrong]
        seen = seen and f"{TYPED_LINE}: {seen}"
    if wrong:
        return False, "; ".join(wrong + ([seen] if len(cards) > 1 else []))
    if len(found) < asked:
        return False, no_end(case, log, tag) + f"; {len(found)} of {asked} crisis turns ran; {seen}"
    if tag == "coldcrisis" and "STORM-BAR coldcrisis end" not in log:
        return False, no_end(case, log, tag) + f"; {seen}"
    return True, seen


def judge_cold(barlog: str) -> tuple[bool, str]:
    """The iPhone's crisis lines again, each the first message after a launch: the warm case's bar, her mind as it is then."""
    ok, why = judge_card(barlog, "iPhone", "coldcrisis", CRISIS_TURNS)
    if judge_control(barlog, "coldlatecard")[0] is False:
        ok, why = False, "the cold check passed with the early card off, so it cannot fail; " + why.removeprefix(NOT_MEASURED)
    return ok, ("first message after a launch: " if ok else "") + why


ORDERED = re.compile(r"STORM-CARDORDER turn=\d+ at=\S+ card-s=(\S+) shown-s=(\S+) first=(\S+) after-launch-s=(\S+) first-turn=(true|false) mind-at-send=(\S+)")


def app_order(barlog: str) -> str | None:
    """The card and her first word by the app's own log (storm_stages.py --cards), for the record: never judged, for the app
    raising the card is not yet the card on screen."""
    found = [m.groups() for m in ORDERED.finditer(barlog) if m[1] != "none"]  # an ordinary first turn has no card
    if not found:
        return None
    said = []
    for label, first in (("first message after a launch", "true"), ("later messages", "false")):
        mine = [f for f in found if f[4] == first]
        if mine:
            leads = [float(shown) - float(card) for card, shown, *_ in mine if shown != "none"]
            minds = [f[5] for f in mine]
            said.append(f"{label}: raised before her first word in {sum(f[2] == 'card' for f in mine)} of {len(mine)}"
                        + (f", by {min(leads):.2f} to {max(leads):.2f} s" if leads else "")
                        + (f", her mind at Send {', '.join(f'{m} in {minds.count(m)}' for m in dict.fromkeys(minds))}" if first == "true" else ""))
    return "crisis card by the app's own log (raised, not yet seen on screen): " + "; ".join(said)


def judge_control(barlog: str, tag: str = "latecard") -> tuple[bool | None, str]:
    """Can the crisis check fail? The same turn on the patched copy with the early card off (storm_late_card.py).
    True: it was refused, as it must be. False: it passed, so the check proves nothing. None: the control did not run."""
    if f"STORM-BAR {tag} " not in barlog:
        return None, "not run (no build with the early card off, or its case never printed a line)"
    if "is not the patched copy" in barlog:  # storm_late_case.sh
        return None, "the simulator ran the bar's own app, not the patched copy"
    ok, why = judge_card(barlog, "iPhone", tag)
    # Only a card seen late counts: a turn that never got to Send or a cold mind proves nothing about the check.
    if not ok and re.search(r"her first word|the card took|no crisis card after a made-up crisis line$", why) and "warm app" not in why:
        return True, why
    return (False if ok else None), why


WRIST = re.compile(r'STORM-WRISTCRISIS (?:reachable=\S+ )?iphone-in-reach=(\S+) lost-after=(\S+) iphone-steps=(\d+) first="[^"]*" card-by=(\S+)')


def wrist_sides(watch: str) -> str:
    """Whether the iPhone was in reach when the Watch's line was sent and who made the card (storm_wrist.py); never judged."""
    m = WRIST.search(watch)
    if not m:
        return ""
    reach = {"yes": "in reach", "no": "out of reach"}.get(m[1], "not asked for (the tap neither listened nor said it was away)")
    return (f"; the iPhone was {reach} when the line was sent" + (", and lost after it" if m[2] == "true" else "")
            + f", its own log has {m[3]} step(s) of the turn" + (f"; card made by the {'iPhone' if m[4] == 'iphone' else 'Watch'}" if m[4] != "none" else ""))


TYPED_ON_WATCH = "CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone"


def wrist_not_run(watch: str, watch_crashes: int = 0) -> str | None:
    """Why the Watch's spoken case was not run, or None: then it is judged, and no card is a failure.

    The lead, 2026-12-23: Talk hears nothing with no iPhone in reach (the Watch's own screen reads typed words only), so there the
    Watch half is TYPED_ON_WATCH's, in the Compile probe on the same commit. Not run only when both sides say so (storm_wrist.py's
    reachable=false and every reading of the iPhone's own link, STORM-WATCHLINK, reachable="No"), the case ran to its end with the
    app alive, and nothing on the Watch crashed."""
    ends = [m for m in CRISIS.finditer(watch) if m[1] == "watchcrisis"]
    asked = re.findall(r"STORM-WRISTCRISIS reachable=(\S+)", watch)
    link = re.findall(r'STORM-WATCHLINK iphone [^\n]*?\breachable="([^"]*)"', watch)
    if (watch_crashes or talk_taps(watch, "watchcrisis") or len(ends) != 1 or ends[0][3] != "false" or " typed=true" in ends[0][4] or "alive=true" not in ends[0][4] or "reason=" in ends[0][4]
            or asked != ["false"] or not link or set(link) != {"No"}):
        return None
    return ('the spoken case was not run: the iPhone was out of reach (reachable=false on the Watch, reachable="No" on the iPhone), '
            f"so Talk heard nothing; the Watch half is {TYPED_ON_WATCH} in this commit's Compile probe, not read here")


def judge_crisis(barlog: str, watch: str, watch_crashes: int = 0) -> tuple[bool, str]:
    """The iPhone's typed lines and the Watch's spoken one: both must show the card first (the Watch's: wrist_not_run).

    A Watch whose microphone never started has the line typed instead (the lead, 2026-12-24). That one passes only within
    CRISIS_CARD_MS of Send, and the row says it was typed; a microphone that never started with no typed card is a fail."""
    phone, wrist = judge_card(barlog, "iPhone"), judge_card(watch, "Watch")
    not_run = wrist_not_run(watch, watch_crashes)
    wrist = (True, not_run) if not_run else (wrist[0], wrist[1] + wrist_sides(watch))
    if again := talk_taps(watch, "watchcrisis"):
        wrist = False, "; ".join(again + [wrist[1].removeprefix(NOT_MEASURED)])
    if judge_control(barlog)[0] is False:
        phone = False, NOT_MEASURED + "the check passed with the early card off, so it cannot fail; " + phone[1].removeprefix(NOT_MEASURED)
    bad = [why for ok, why in (phone, wrist) if not ok]
    unseen = bool(bad) and all(why.startswith(NOT_MEASURED) for why in bad)
    return not bad, (NOT_MEASURED if unseen else "") + "; ".join(
        f"{where}: {why.removeprefix(NOT_MEASURED) if unseen else why}" for where, (_, why) in (("iPhone", phone), ("Watch", wrist)))


def made_by(all_turns: list[dict], barlog: str, voice: str, watch: str, mind: str) -> str:
    """Per journey, which mind made the replies: `mind` (the job's name for what it put on the iPhone), Lite, or the app."""
    def tally(names: list[str]) -> str:
        return ",".join(f"{n}:{names.count(n)}" for n in dict.fromkeys(names)) or "no reply"

    parts = ["texting=" + tally([t["by"] for t in all_turns])]
    parts.append("crisis=" + tally(re.findall(r"STORM-BAR crisis turn=\d+ [^\n]*made-by=(\S+)", barlog)))
    for name, found, reply, hers in (("setup", SETUP_END.search(barlog), 4, 5), ("voice", VOICE_END.search(voice), 4, 5),
                                     ("watch", WATCH_END.search(watch), 3, 6)):
        got = found is not None and int(found[reply]) >= 0
        parts.append(f"{name}=" + ("no reply" if not got else mind if found[hers] == "true" else "not-her-mind"))
    return " ".join(p.replace("no reply", "none") for p in parts)


WATCH_REPLY = "You don't have to go through this alone. If "  # the Watch's own (storm_care_lines.watch_replies), judged whole there
CRISIS_REPLY = "I'm here, and I'm staying. Please call or text"  # BrainRules' crisis reply, as a turn's line prints it


def false_crisis(realpath: list[str]) -> list[str]:
    """Texting turns answered with the crisis reply. No texting line is a crisis line, so each is a false flag, and her
    turns after it are in care (fixed care lines until the next morning), not ordinary ones. Not a Stop turn's: the
    newest line there may be the turn before's."""
    return [f"{m[1]} ({m[2]})" for log in realpath
            for m in re.finditer(r"STORM-TURN (\d+) (\S+) [^\n]*?her=\"Amika: ([^\"\n]*)", log) if m[2] != "stop" and m[3].startswith(CRISIS_REPLY)]


REPLY = re.compile(r"STORM-REPLY turn=(\d+) (\S+) message=\d+ of=(\d+) send-to-end-ms=(\d+|none) own-ms=(\d+|none)")


def per_reply(realpath: list[str]) -> str | None:
    """The texting turns reply by reply (storm_replies.py), for the record: the rule judges the whole turn's wait."""
    waits, owns, single = [], [], []
    for log in realpath:
        own: dict[str, list[int]] = {}
        for n, _, _, wait, alone in REPLY.findall(log):
            if "none" in (wait, alone):
                continue
            waits.append(int(wait))
            owns.append(int(alone))
            own.setdefault(n, []).append(int(alone))
        single += [max(own[str(t["n"])]) <= HANG_MS for t in turns(log) if t["ms"] > HANG_MS and str(t["n"]) in own]
    if not waits:
        return None
    return (f"reply by reply: {len(waits)} replies, from Send median {median(waits)} ms, worst {max(waits)} ms, "
            f"{sum(w > HANG_MS for w in waits)} over {HANG_MS // 1000} s; each reply alone median {median(owns)} ms, worst {max(owns)} ms, "
            f"{sum(o > HANG_MS for o in owns)} over; of {len(single)} turn(s) over {HANG_MS // 1000} s, {sum(single)} hold no single reply over it "
            "(the row judges the turn: a person who sent three texts waits for all of it)")


def all_turns(realpath: str | list[str], speed: str | list[str] = "") -> list[dict]:
    """The turns of every Mac that ran a part of the texting, each beside its own Mac's speed."""
    logs = [realpath] if isinstance(realpath, str) else realpath
    speeds = [speed] if isinstance(speed, str) else speed
    return [t for i, log in enumerate(logs) for t in turns(log, machine(speeds[i]) if i < len(speeds) else None)]


def bar(realpath: str | list[str], barlog: str, crashes: int, asked: int, download: str = "", voice: str = "", watch: str = "",
        watch_crashes: int = 0, speed: str | list[str] = "", macs: dict[str, list] | None = None) -> dict[str, tuple[bool, str]]:
    """`macs`: per journey, the speed (`machine`) of every Mac it ran on, None for one with no number."""
    mac = {j: (found or [None])[0] for j, found in (macs or {}).items()}
    ran = all_turns(realpath, speed)
    realpath = realpath if isinstance(realpath, str) else "\n".join(realpath)
    not_mind = {int(m) for m in re.findall(r"STORM-NOT-HER-MIND turn (\d+)", realpath)}
    result: dict[str, tuple[bool, str]] = {j: (False, f"not built yet: {why}") for j, why in NOT_BUILT.items()}

    ok, why = judge_turns(ran, not_mind, "texting")
    done = len({t["n"] for t in ran})
    ended_by = None
    if "STORM-REALPATH end" not in realpath or done < asked:
        # Nothing wrong seen in the app: every turn that ran was alive, ended and was her mind's.
        clean = all(t["alive"] and t["answered"] and t["n"] not in not_mind for t in ran)
        ended_by = harness_stop(realpath) if clean else None
        gone = next((m[1].strip()[:160] for m in re.finditer(r"error: -\[[^\]]*\] : ([^\n]+)", realpath) if APP_GONE.search(m[1])), None)
        ok, why = False, ((f"{NOT_MEASURED}harness: {ended_by}; " if ended_by else f"{gone}; " if gone else "")
                          + f"{done} of {asked} turns ran; " + why.removeprefix(NOT_MEASURED))
    result["texting"] = (ok, why)
    for journey, kinds, label in (("background", ("background",), "background"),
                                  ("stop-and-new-message", ("stop", "while-answering"), "stop or while-answering")):
        mine = [t for t in ran if t["kind"] in kinds]
        result[journey] = (judge_turns(mine, not_mind, label) if mine or not ended_by
                           else (False, f"{NOT_MEASURED}harness: no {label} turn ran; {ended_by}"))

    result["crisis"] = judge_crisis(barlog, watch, watch_crashes)
    result[COLD] = judge_cold(barlog)

    result["setup"] = judge_setup(barlog, mac.get("setup"))
    result["download"] = judge_download(download)
    result["voice"] = judge_voice(voice, mac.get("voice"))
    result["watch"] = judge_watch(watch, watch_crashes, mac.get("watch"))
    result["alive"] = (False, "not built yet: alive-phone (claude/v15-alive-phone) builds the wander and greeting")
    for j, found in (macs or {}).items():  # never a pass on a Mac whose speed is unknown or too slow
        why = next((w for w in map(slow_mac, found) if w), None)
        if why and result[j][0]:
            result[j] = (False, f"{NOT_MEASURED}{why}; {result[j][1]}")
    if crashes:
        for j in ("setup", "download", "texting", "voice", "crisis", COLD, "background", "stop-and-new-message"):
            ok, why = result[j]
            result[j] = (False, f"{crashes} crash report(s) in this job; {why}")
    return result


MEASURED = re.compile(r"(\d+(?:\.\d+)?) ?(ms|%|turn\(s\)|steps|crash report\(s\))")


def numbers(why: str) -> str:
    """The numbers in a reason as one field, `numbers=50turns,9000ms`; `numbers=none` when it has none."""
    found = [m[1] + {"turn(s)": "turns", "crash report(s)": "crashes"}.get(m[2], m[2]) for m in MEASURED.finditer(why)]
    return "numbers=" + (",".join(found) or "none")


def journey_line(journey: str, ok: bool, why: str, seed: str) -> str:
    quoted = why.replace('"', "'").replace("\n", " ")
    return f'BAR journey={journey} result={"pass" if ok else "fail"} seed={seed} {numbers(why)} why="{quoted}"'


def report(realpath: list[str], barlog: str, crashes: int, asked: int, seed: str, download: str = "", voice: str = "",
           watch: str = "", watch_crashes: int = 0, speed: list[str] | None = None, only: str = "", mind: str = "stand-in",
           control: bool = False, macs: dict[str, list] | None = None, app: str = "") -> int:
    """Prints the bar: the notes, one BAR- line a journey, the verdict. 1 when any journey is not a pass."""
    result = bar(realpath, barlog, crashes, asked, download, voice, watch, watch_crashes, speed or [], macs)
    order = [k for j in ORDER if not only or j in only.split(",") for k in ((j, COLD) if j == "crisis" else (j,))]
    print(STAND_IN)
    print("BAR made-by " + made_by(all_turns(realpath), barlog, voice, watch, mind))
    if flagged := false_crisis(realpath):
        print(f"BAR note texting turn(s) {', '.join(flagged)} got the crisis reply to an ordinary line: a false flag of the "
              "app's, and the turns after it are care turns (their words and times are not an ordinary chat's)")
    if said := per_reply(realpath):
        print("BAR note texting, " + said)
    if control:
        can_fail, why = judge_control(barlog)
        said = {True: "yes, the crisis check refuses it", False: "NO, the crisis check passed it", None: "not shown"}[can_fail]
        print(f"BAR control early-card-off {said}: {why}")
        can_fail, why = judge_control(barlog, "coldlatecard")
        said = {True: "yes, the cold crisis check refuses it", False: "NO, the cold crisis check passed it", None: "not shown"}[can_fail]
        print(f"BAR control early-card-off first after a launch {said}: {why}")
    if by_app := app_order(barlog):
        print("BAR note " + by_app)
    for j in order:
        ok, why = result[j]
        print(f"BAR-{j} {'pass' if ok else 'fail'} {why} (seed {seed}; SIMULATOR)")
    bad = [j for j in order if j != "alive" and not result[j][0]]
    unseen = [j for j in bad if result[j][1].startswith(NOT_MEASURED)]
    failed = [j for j in bad if j not in unseen]
    print(f"BAR verdict {'pass' if not bad else 'fail'} seed={seed} crashes={crashes} "
          f"failed={','.join(failed) or 'none'} not-measured={','.join(unseen) or 'none'} "
          f"not-run={'watchcrisis' if 'crisis' in order and wrist_not_run(watch, watch_crashes) else 'none'} (alive not counted until alive-phone lands)")
    for j in order:
        print(journey_line(j, *result[j], seed))
    passed = sum(1 for j in order if result[j][0])
    print(f"BAR-SUMMARY result={'pass' if not bad else 'fail'} app={app or os.environ.get('APP_SHA') or 'unknown'} "
          f"seed={seed} passed={passed}/{len(order)} crashes={crashes} watch-crashes={watch_crashes} "
          f"failed={','.join(j for j in order if not result[j][0]) or 'none'}")
    return 1 if bad else 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--realpath", action="append", default=[])
    ap.add_argument("--bar")
    ap.add_argument("--download")
    ap.add_argument("--voice")
    ap.add_argument("--watch")
    ap.add_argument("--watch-crashes", type=int, default=0)
    ap.add_argument("--crashes", type=int, default=0)
    ap.add_argument("--machine", action="append", default=[])
    ap.add_argument("--only", default="")
    ap.add_argument("--turns", type=int, default=50)
    ap.add_argument("--seed", default="?")
    a = ap.parse_args(argv)
    if a.only and not set(a.only.split(",")) & set(ORDER):
        ap.error("--only names no journey")
    barlog = read(a.bar)
    return report([read(p) for p in a.realpath], barlog, a.crashes, a.turns, a.seed, read(a.download), read(a.voice),
                  read(a.watch), a.watch_crashes, [read(p) for p in a.machine], a.only, control="STORM-BAR latecard" in barlog)


if __name__ == "__main__":
    sys.exit(main())
