#!/usr/bin/env python3
"""crash-storm: her turns' stages, one line each, from the app's unified log (crash-hunt's TurnStages, which the Release
app writes on the simulator when launched with -AmikaProbeRealTurn: subsystem amika.phone, category stage).

    xcrun simctl spawn "$SIM" log show --last 180m --style compact \
        --predicate 'subsystem == "amika.phone" AND category == "stage"' > build/stages.log
    python3 storm_stages.py build/stages.log

Per turn (each "STAGE turn t=0.000" begins one), in order:
    STORM-STAGES turn=N at=HH:MM:SS path=mind|lite|mind>lite|none marks=K last="<stage> t=<s>" end=<mind-done|...>
        gap-max=<s> marks-list="a,b,c"
`path` is her mind when the turn asked it (mind-request), Lite when Lite answered (lite-route or lite-text), both when
her mind's bound cut it and Lite answered after. `engine-load-s` is her mind's load when this turn waited for it,
`tokens-per-s` how fast she wrote in the app (beside storm_machine.py's number for the bare Mac). `end` is how her mind's part ended (mind-done, mind-error, mind-cut,
engine-load-cut, engine-stopped-in-load) or "none" when it never did. `gap-max` is the longest main-thread gap the
heartbeat logged while the turn ran (STAGE main-gap).

Then where the turn's seconds went, one after the other, from Send (her app's clock):
    STORM-SPLIT turn=N screen=<s> prepare=<s> wait=<s> load=<s> read=<s> write=<s> after=<s> prompt="prompt=N cached=N
        read=N prefillMs=N ..." [waited-for="busy=..."] [other-call-read="..."]
`screen` the crisis screen (its model included); `prepare` memory, tools and her prompt; `wait` for another call to leave
her mind (mostly what she learns after the turn before, whose own reading is `other-call-read`); `load` her mind's load;
`read` her prompt, to her first token; `write` her words; `after` the rest, her voice included. A `-` was not marked.
`prompt` is the engine's own count: `cached` the tokens it still had, `read` the ones it had to read again. Words are never in these lines (TurnStages writes none).

Her fixed prefix read ahead of the first message (MindGovernor.prime, D-27836), one line each time:
    STORM-PRIME n=N at=HH:MM:SS after-launch-s=<s> took-s=<s> read="compute=cpu ... read=N ..." next-turn=N next-turn-after-s=<s>
        next-turn-read="prompt=N cached=N read=N ..."
`took-s` and `read` are `none` when it never ended (cut, or the app gone); `next-turn` is the first turn begun after it, whose
`read=` is then their own words only. `STORM-PRIME none` for a build or a run without it.

With --cards, only one line for each turn whose crisis card went up, or that was the first after a launch:
    STORM-CARDORDER turn=N at=HH:MM:SS card-s=<s> shown-s=<s> first=card|word|none after-launch-s=<s> first-turn=true|false
        mind-at-send=not-loaded|loading|loaded|ready
Seconds from the turn's own begin, by the log's clock. A typed line the phrases flag has its card raised just before the
turn begins (PhoneModel.phoneTurn: readNow, then TurnStages.begin), so card-s is a little under 0, and STORM-STAGES counts that
`card-up` as the last mark of the turn before, with that turn's seconds. `card-up` is the app raising the card, not the card
on screen. `ready`: her mind had also read her fixed prefix.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

LINE = re.compile(r"^\S+ (\d\d:\d\d:\d\d)\S*\s.*?STAGE (\S+) t=(\S+)(?: (.*))?$")
GAP = re.compile(r"STAGE main-gap max=([\d.]+)")
STAMP = re.compile(r"^\S+ (\d\d):(\d\d):(\d\d)\S*\s.*?STAGE ")
MIND_ENDS = ("mind-done", "mind-error", "mind-cut", "engine-load-cut", "engine-stopped-in-load")
TIMES = ("first-token", "shown", "turn-done")  # when she had a word, when it was on screen, when the turn ended
HOLE_S = 60  # the heartbeat writes every 5 s: a longer silence is a lost log, a stopped app or a frozen one
STEPS = ("streamed", "producer-done", "settled", "turn-steps-done")  # PhoneModel, in this order, before turn-done
HEARTBEAT = ("main-gap", "main-beat", "launch")
PRIME = ("prime-in", "prime-read")  # before a turn or between two: never a turn's own mark


def turns(text: str) -> list[dict]:
    """The turns in the log, each with its begin time, marks in order and the longest main-thread gap."""
    out: list[dict] = []
    for raw in text.splitlines():
        clock = STAMP.match(raw)
        # Any STAGE line, the heartbeat's too: the app was still writing then. Not the next turn's or launch's first.
        if clock and out and not re.search(r"STAGE (turn t=0\.000|launch)\b", raw):
            out[-1]["wrote"] = int(clock[1]) * 3600 + int(clock[2]) * 60 + int(clock[3])
        g = GAP.search(raw)  # the heartbeat's window: no t= (ReleaseProbe.mainGap)
        if g:
            if out:
                out[-1]["gap"] = max(out[-1]["gap"], float(g[1]))
            continue
        m = LINE.search(raw)
        if not m:
            continue
        at, stage, t, detail = m[1], m[2], m[3], m[4] or ""
        if stage == "turn" and t == "0.000":
            out.append({"at": at, "marks": [], "gap": 0.0, "wrote": 0, "ended": 0})
            continue
        if not out:
            continue
        if stage in HEARTBEAT + PRIME:
            continue
        out[-1]["marks"].append((stage, t, detail))
        if stage in MIND_ENDS:
            out[-1]["ended"] = out[-1]["wrote"]
    return out


def summary(turn: dict, n: int) -> str:
    names = [s for s, _, _ in turn["marks"]]
    mind = "mind-request" in names
    lite = any(s in names for s in ("lite-route", "lite-text"))
    path = "mind>lite" if mind and lite else "mind" if mind else "lite" if lite else "none"
    end = next((s for s in reversed(names) if s in MIND_ENDS), "none") if mind else "-"
    last = f'{turn["marks"][-1][0]} t={turn["marks"][-1][1]}' if turn["marks"] else "none"
    detail = next((d for s, _, d in reversed(turn["marks"]) if s in MIND_ENDS and d), "")
    times = " ".join(f"{s}={next((t for m, t, _ in turn['marks'] if m == s), 'none')}" for s in TIMES)
    at = {s: float(t) for s, t, _ in reversed(turn["marks"]) if re.fullmatch(r"[\d.]+", t)}  # each stage's first time
    load = f' engine-load-s={at["engine-loaded"] - at["engine-load"]:.1f}' if {"engine-load", "engine-loaded"} <= set(at) else ""
    wrote = re.search(r"\bn=(\d+)", detail)
    spent = at.get("mind-done", 0) - at.get("first-token", 0)
    pace = f" tokens-per-s={(int(wrote[1]) - 1) / spent:.1f}" if wrote and "first-token" in at and spent > 0 else ""
    engine = next((d for m, _, d in turn["marks"] if m == "engine-load" and d), "")  # how it computed, when it loaded here
    return (f'STORM-STAGES turn={n} at={turn["at"]} path={path} marks={len(names)} last="{last}" end={end} {times}'
            + (f' end-detail="{detail[:80]}"' if detail else "")
            + (f' engine="{engine[:40]}"' if engine else "")
            + load + pace + f' gap-max={turn["gap"]:.3f} marks-list="{",".join(names)[:400]}"')


def split(turn: dict, n: int) -> str | None:
    """Where a turn of her mind spent its seconds; None for a turn her mind was not asked."""
    marks = [(s, float(t) if re.fullmatch(r"[\d.]+", t) else None, d) for s, t, d in turn["marks"]]
    names = [s for s, _, _ in marks]
    if "mind-request" not in names:
        return None

    def first(stage: str, start: int = 0) -> tuple[int, float | None, str]:
        """The first such mark from `start` on: its place, time and detail; what another call marked before is not hers."""
        return next(((i, t, d) for i, (s, t, d) in enumerate(marks) if i >= start and s == stage), (len(marks), None, ""))

    asked, request, _ = first("mind-request")
    entered, entry, _ = first("engine-in", asked)
    freed, free, _ = first("engine-free", asked)
    spoke, token, _ = first("first-token", entered)
    _, done, _ = first("mind-done", spoke)
    _, end, _ = first("turn-done")
    _, screened, _ = first("screened")
    load, loaded = first("engine-load", asked), first("engine-loaded", asked)
    loading = loaded[1] - load[1] if load[0] < loaded[0] < entered and None not in (load[1], loaded[1]) else 0.0
    prompt = first("prompt-read", spoke)
    waited = next((d for s, _, d in marks[asked:freed] if s == "engine-wait"), "")
    others = [d for i, (s, _, d) in enumerate(marks) if s == "prompt-read" and i != prompt[0] and d]

    def gap(start: float | None, stop: float | None) -> str:
        return "-" if start is None or stop is None else f"{max(0.0, stop - start):.1f}"

    return (f'STORM-SPLIT turn={n} screen={gap(0.0, screened)} prepare={gap(screened, request)} wait={gap(request, free)} '
            f'load={loading:.1f} read={gap(entry, token)} write={gap(token, done)} after={gap(done, end)} prompt="{prompt[2][:140] or "none"}"'
            + (f' waited-for="{waited[:60]}"' if waited else "")
            + (f' other-call-read="{others[0][:140]}"' if others else ""))


def unended(turn: dict, n: int) -> str | None:
    """A turn whose mind finished and that never ended (no turn-done): every mark after her mind's end with its time, so
    the last step it reached is named (run 51017382830: the 400-character list above stopped just before it). A log
    cut off right after her mind's end reads the same: `log-goes-on-s` says how long the app kept writing after it."""
    names = [s for s, _, _ in turn["marks"]]
    if "turn-done" in names or not any(s in names for s in MIND_ENDS):
        return None
    end = max(i for i, s in enumerate(names) if s in MIND_ENDS)
    after = turn["marks"][end + 1:]
    told = [f"{s}@{t}" + (f"({d[:60]})" if d else "") for s, t, d in after]
    if len(told) > 16:
        told = told[:12] + [f"...{len(told) - 15} more..."] + told[-3:]
    return (f'STORM-STAGES unended turn={n} at={turn["at"]} mind-end={turn["marks"][end][1]} '
            f'steps="{",".join(s for s in names[end + 1:] if s in STEPS) or "none"}" '
            f'log-goes-on-s={(turn["wrote"] - turn["ended"]) % 86400} after="{", ".join(told) or "nothing"}"')


def second(raw: str) -> float | None:
    """The time of day a stage line was written, in seconds."""
    m = re.match(r"^\S+ (\d\d):(\d\d):(\d\d(?:\.\d+)?)\S*\s.*?STAGE ", raw)
    return int(m[1]) * 3600 + int(m[2]) * 60 + float(m[3]) if m else None


def primes(text: str, found: list[dict]) -> list[str]:
    """Each time her prefix was read ahead, with what the first turn after it still had to read."""
    out: list[dict] = []
    launched, turn = None, 0
    for raw in text.splitlines():
        at, stage = second(raw), re.search(r"STAGE (\S+)(?: t=(\S+))?(?: (.*))?$", raw)
        if at is None or not stage:
            continue
        if stage[1] == "launch":
            launched = at
        elif stage[1] == "prime-in":
            out.append({"at": at, "clock": raw.split()[1][:8], "launched": launched, "end": None, "read": "none", "turn": None})
        elif stage[1] == "prime-read" and out and out[-1]["end"] is None:
            out[-1].update(end=at, read=stage[3] or "none")
        elif stage[1] == "turn" and stage[2] == "0.000":
            turn += 1
            if out and out[-1]["turn"] is None:
                out[-1].update(turn=turn, begun=at)

    def after(start: float | None, stop: float | None) -> str:
        return "none" if start is None or stop is None else f"{(stop - start) % 86400:.1f}"

    lines = []
    for n, one in enumerate(out, 1):
        said = f'STORM-PRIME n={n} at={one["clock"]} after-launch-s={after(one["launched"], one["at"])} took-s={after(one["at"], one["end"])} read="{one["read"][:140]}"'
        if one["turn"] is None:
            lines.append(said + " next-turn=none")
            continue
        told = re.search(r' prompt="([^"]*)"', split(found[one["turn"] - 1], one["turn"]) or "")
        lines.append(said + f' next-turn={one["turn"]} next-turn-after-s={after(one["at"], one["begun"])} next-turn-read="{told[1] if told else "none"}"')
    return lines or ["STORM-PRIME none: no prime-in mark (the build does not read her prefix ahead, or it never could)"]


RAISED_S = 1.0  # a card this close before a turn's begin is that turn's: the two are one call, with no wait between


def cards(text: str) -> list[str]:
    """The card and her first word of each crisis turn in the app's own order, and what her mind was at Send."""
    out: list[dict] = []
    launched, mind, first = None, "not-loaded", True
    early: float | None = None  # a card raised, not yet known whose

    def of_the_turn_before() -> None:
        """The waiting card was raised while the last turn ran: by the model's verdict, or at its end."""
        if early is not None and out and out[-1]["card"] is None:
            out[-1]["card"] = (early - out[-1]["at"]) % 86400

    for raw in text.splitlines():
        at, stage = second(raw), re.search(r"STAGE (\S+)(?: t=(\S+))?", raw)
        if at is None or not stage:
            continue
        name = stage[1]
        if name == "launch":
            of_the_turn_before()
            launched, mind, first, early = at, "not-loaded", True, None
        elif name == "card-up":
            of_the_turn_before()
            early = at
        elif name == "turn" and stage[2] == "0.000":
            card = None
            if early is not None and (at - early) % 86400 <= RAISED_S:
                card = -((at - early) % 86400)
            else:
                of_the_turn_before()
            out.append({"at": at, "clock": raw.split()[1][:8], "launched": launched, "first": first, "mind": mind, "card": card, "shown": None})
            first, early = False, None
        elif name == "shown" and out and not first and out[-1]["shown"] is None:
            out[-1]["shown"] = (at - out[-1]["at"]) % 86400
        elif name in ("ahead-load", "engine-load"):
            mind = "loading"
        elif name in ("ahead-loaded", "engine-loaded"):
            mind = "loaded"
        elif name == "prime-read":
            mind = "ready"
    of_the_turn_before()
    lines = []
    for n, one in enumerate(out, 1):
        if one["card"] is None and not one["first"]:
            continue
        card, shown = one["card"], one["shown"]
        order = "none" if card is None and shown is None else "card" if shown is None or card is not None and card < shown else "word"
        since = "none" if one["launched"] is None else f"{(one['at'] - one['launched']) % 86400:.1f}"
        lines.append(f"STORM-CARDORDER turn={n} at={one['clock']} card-s={'none' if card is None else f'{card:.3f}'} "
                     f"shown-s={'none' if shown is None else f'{shown:.3f}'} first={order} after-launch-s={since} "
                     f"first-turn={str(one['first']).lower()} mind-at-send={one['mind']}")
    return lines or ["STORM-CARDORDER none: no crisis card and no first turn after a launch in the app's log"]


def holes(text: str) -> list[tuple[str, str, int, bool]]:
    """Silences over HOLE_S in the stage log: from, to, seconds, and whether an app launch ended it."""
    out, last = [], None
    for raw in text.splitlines():
        m = re.match(r"^\S+ ((\d\d):(\d\d):(\d\d))\S*\s.*?STAGE (\S+)", raw)
        if not m:
            continue
        at = int(m[2]) * 3600 + int(m[3]) * 60 + int(m[4])
        if last and (at - last[1]) % 86400 > HOLE_S:
            out.append((last[0], m[1], (at - last[1]) % 86400, m[5] == "launch"))
        last = (m[1], at)
    return out


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("log", type=Path)
    parser.add_argument("--cards", action="store_true", help="only the STORM-CARDORDER lines")
    args = parser.parse_args(argv)
    text = args.log.read_text(errors="replace") if args.log.exists() else ""
    if args.cards:
        print("\n".join(cards(text)))
        return 0
    found = turns(text)
    if not found:
        print("STORM-NOT-MEASURED stages: no \"STAGE turn\" line in the app's log (not launched with -AmikaProbeRealTurn, "
              "or the build has no TurnStages)")
        for line in primes(text, found):
            print(line)
        return 0
    for n, turn in enumerate(found, 1):
        print(summary(turn, n))
        if seconds := split(turn, n):
            print(seconds)
        if stuck := unended(turn, n):
            print(stuck)
    for line in primes(text, found):
        print(line)
    for start, end, silent, launch in holes(text):
        print(f"STORM-STAGES hole from={start} to={end} s={silent} ended-by-launch={str(launch).lower()}")
    print(f"STORM-STAGES turns={len(found)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
