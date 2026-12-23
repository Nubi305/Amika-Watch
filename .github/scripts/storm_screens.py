#!/usr/bin/env python3
"""release-gate (docs/briefs/release-gate.md, step 2): prints the release-screens job's screenshots into the log and
says, per surface, which look of hers is on it.

    storm_screens.py follow --folder DIR --device iphone|watch --pass none|pack|pack-dark-large [--whole FILE]
                                             reads xcodebuild's output, passes its telling lines on, and prints each
                                             picture right after the test says it took it (the test writes it to DIR)
    storm_screens.py print --folder DIR --device ... --pass ... [--log LOG]
                                             the pictures of a folder, but not those LOG has already
    storm_screens.py summary --log LOG       (every pass's output, joined) exit 1 on a drawn character, a surface not
                                             captured, a checkup line that failed and is not in CHECKUP_EXCUSED,
                                             a first run that did not
                                             reach Home, words beside the crisis card that are not the app's care lines
                                             (storm_care_lines.py), a Watch Talk that needed a second tap, or a main-thread stop (storm_hangs.py)

DIR holds PNGs named screen-<surface>.png (StormScreensUITests, StormWatchScreensUITests; name_screens.py gives them
their names). For each: the picture between SCREENSHOT-BEGIN/END, 420 px (decode with screens_from_log.py), then one line

    SCREENS-LOOK surface=home device=iphone pass=none seen=pack|drawn|none pack=0.00% hair=1.20% skin=2.10%

`seen` is read from the pixels, not from what the app says of itself: "pack" is the made-up pack's green
(art/proofpack.py HEAD), "drawn" is patches of the drawn character's own hair with her blue (eyes, ribbons) and her
skin right beside them (AmikaCore Pet.swift). Shares of the whole picture are printed but decide nothing for
"drawn": run 50974316515 read setup's pink icons as her and could have missed a face as small as the Live Activity's. R-27806: the drawn character is on no surface, in any pass. A look in other colours reads "none": the
pictures are there to be looked at (docs/briefs/release-qa.md), and this line does not replace that.
"""
from __future__ import annotations

import argparse
import base64
import contextlib
import hashlib
import re
import struct
import subprocess
import sys
import tempfile
from collections.abc import Iterable
from pathlib import Path
from typing import IO

sys.path.insert(0, str(Path(__file__).resolve().parent))

import storm_care_lines  # noqa: E402

RGB = tuple[int, int, int]
HAIR: RGB = (0xF7, 0xA8, 0xC4)
HAIR_SHADE: RGB = (0xE0, 0x7B, 0xA3)
SKIN: RGB = (0xFF, 0xE9, 0xDF)
NEAR = 26          # per channel: a screenshot is in the display's colours, and JPEG and scaling shift them a little
PACK_MIN = 0.4     # percent of the picture
PATCH = 4          # a patch of hair is PATCH x PATCH pixels, four in five of them hair
BESIDE = 2         # cells of 8 pixels: how near her blue and her skin have to be
DRAWN_PATCHES = 5  # run 50974316515: 13 on the Live Activity's face (the smallest), 0 on every picture without her

# What a release must show, per device. The passes with larger text and dark mode cover the app's own screens.
IPHONE = ("home", "float-layer", "widget", "live-activity", "crisis-card", "crisis-reply", "setup", "checkup", "settings-art")
# Her figure is large on these: with the pack imported, the pack must be what is read there.
HERS = ("home", "setup-01")
SMALLEST_FACE = 22  # pixels across in a 420 px picture: a smaller drawn figure is not read (test_storm_screens.py)
IPHONE_APP = ("home", "crisis-card", "crisis-reply", "checkup", "settings-art")
WATCH = ("watch-home", "watch-talk")
# No simulator can show these: named in every summary so a reviewer knows nobody saw them, never counted as captured.
# iOS offers no Picture in Picture in CI's simulator (claude/v15-float; run 50974316515 saw no window in either pass), so
# her window itself is for a real iPhone; "float-layer" is the picture the system would float, as Home holds it.
# Nothing puts her complication on a simulator's face: a picture of that face was the system's clock with nothing of
# Amika's on it, and it counted as captured (run 51317083583). Her complication is for a real Watch.
NOT_IN_A_SIMULATOR = ("float", "watch-complication")
WANTED = {"none": IPHONE + WATCH, "pack": tuple(s for s in IPHONE if not s.startswith("crisis-")) + WATCH, "pack-dark-large": IPHONE_APP}


# Her checkup's lines (AmikaCore CheckupReport.swift) that this job's simulator cannot pass, and why. Any other line that
# ends FAIL, TIMED OUT or ERROR fails the release.
CHECKUP_EXCUSED = {
    "launch cold": "a shared Mac's simulator starts any app slowly; measured on a real iPhone only",
    "file: her mind": "the job puts a small stand-in model where her mind goes, so its checksum is not hers",
    "mind load": "the stand-in on the Mac's processor, not her mind on an iPhone",
    "mind answered in": "the stand-in on the Mac's processor, not her mind on an iPhone",
    "mind first token": "the stand-in on the Mac's processor, not her mind on an iPhone",
    "mind tokens per second": "the stand-in on the Mac's processor, not her mind on an iPhone",
    "main-thread hangs over 250 ms": "a busy shared Mac makes them; SCREENS-HANGS judges the longest one here, and the "
                                     "person's own phone decides this line",
}


def read_bmp(data: bytes) -> tuple[int, int, list[bytes]]:
    """Width, height and rows of BGR(A) bytes joined as RGB triples, from an uncompressed 24- or 32-bit BMP."""
    if data[:2] != b"BM":
        raise ValueError("not a BMP")
    start, = struct.unpack_from("<I", data, 10)
    width, height, _, bits = struct.unpack_from("<iiHH", data, 18)
    if bits not in (24, 32):
        raise ValueError(f"{bits}-bit BMP")
    step, stride, height = bits // 8, (width * bits // 8 + 3) // 4 * 4, abs(height)
    rows = []
    for y in range(height):
        row = data[start + y * stride:start + y * stride + width * step]
        rows.append(bytes(b for x in range(0, len(row), step) for b in (row[x + 2], row[x + 1], row[x])))
    return width, height, rows


def near(p: RGB, q: RGB) -> bool:
    return all(abs(a - b) <= NEAR for a, b in zip(p, q))


def blue(p: RGB) -> bool:
    """Her eyes' and ribbons' blue."""
    r, g, b = p
    return b > 170 and b - r > 70 and 0 < b - g < 110 and g > r + 30


def drawn_patches(rows: list[bytes]) -> int:
    """How many patches of her hair have both her blue and her skin beside them."""
    width, height = len(rows[0]) // 3 if rows else 0, len(rows)
    hair = [bytearray(width) for _ in range(height)]
    blues, skins = set(), set()
    for y, row in enumerate(rows):
        for x in range(width):
            p = (row[3 * x], row[3 * x + 1], row[3 * x + 2])
            if near(p, HAIR):
                hair[y][x] = 1
            elif near(p, SKIN) and p[0] - p[2] > 12:
                skins.add((x // 8, y // 8))
            elif blue(p):
                blues.add((x // 8, y // 8))

    def beside(x: int, y: int, cells: set[tuple[int, int]]) -> bool:
        near_by = range(-BESIDE, BESIDE + 1)
        return any((x // 8 + i, y // 8 + j) in cells for i in near_by for j in near_by)

    return sum(1 for y in range(0, height - PATCH + 1, 2) for x in range(0, width - PATCH + 1, 2)
               if sum(sum(hair[y + j][x:x + PATCH]) for j in range(PATCH)) >= 0.8 * PATCH * PATCH
               and beside(x, y, blues) and beside(x, y, skins))


def look(rows: list[bytes]) -> tuple[str, dict[str, float]]:
    """("pack" | "drawn" | "none", the percentages it was decided on)."""
    count = {"pack": 0, "hair": 0, "shade": 0, "skin": 0}
    total = 0
    for row in rows:
        for i in range(0, len(row), 3):
            r, g, b = p = (row[i], row[i + 1], row[i + 2])
            total += 1
            if g > 150 and g - r > 80 and g - b > 80:
                count["pack"] += 1
            elif near(p, HAIR):
                count["hair"] += 1
            elif near(p, HAIR_SHADE):
                count["shade"] += 1
            elif near(p, SKIN) and r - b > 12:  # not a white or grey card
                count["skin"] += 1
    share = {k: 100 * v / max(1, total) for k, v in count.items()}
    if drawn_patches(rows) >= DRAWN_PATCHES:
        return "drawn", share  # before the pack: a drawn character beside the pack is still one
    return ("pack" if share["pack"] >= PACK_MIN else "none"), share


def sips(source: Path, target: Path, *options: str) -> bool:
    return subprocess.run(["sips", *options, str(source), "--out", str(target)], capture_output=True).returncode == 0


def surface(path: Path) -> str:
    return re.sub(r"(_\d+_[0-9A-Fa-f-]{36})?\.png$", "", path.name).removeprefix("screen-")


def print_shot(shot: Path, device: str, which: str) -> bool:
    """One picture: what is on it, then the picture itself."""
    name = surface(shot)
    with tempfile.TemporaryDirectory() as tmp:
        bmp, jpg = Path(tmp) / "s.bmp", Path(tmp) / "s.jpg"
        if not sips(shot, bmp, "-Z", "420", "-s", "format", "bmp"):
            print(f"SCREENS-NOT-MEASURED surface={name} device={device} pass={which} reason=unreadable-picture", flush=True)
            return False
        seen, share = look(read_bmp(bmp.read_bytes())[2])
        if not sips(shot, jpg, "-Z", "420", "-s", "format", "jpeg", "-s", "formatOptions", "60"):
            print(f"SCREENS-NOT-MEASURED surface={name} device={device} pass={which} reason=picture-not-printed", flush=True)
            return False
        text = base64.b64encode(jpg.read_bytes()).decode()
        print(f"SCREENSHOT-BEGIN {which}/{device}-{name}.png")
        print("\n".join(text[i:i + 1000] for i in range(0, len(text), 1000)))
        print("SCREENSHOT-END")
        # After the picture: a surface counts as captured only when its picture is in the log.
        print(f"SCREENS-LOOK surface={name} device={device} pass={which} seen={seen} "
              + " ".join(f"{k}={share[k]:.2f}%" for k in ("pack", "hair", "shade", "skin"))
              + f" picture={hashlib.sha256(jpg.read_bytes()).hexdigest()[:12]}", flush=True)
    return True


def print_folder(folder: Path, device: str, which: str, log: str = "") -> int:
    had = {s for s, d, w in PRINTED.findall(log) if (d, w) == (device, which)}
    shots = sorted(folder.rglob("screen-*.png")) if folder.is_dir() else []
    printed = [print_shot(shot, device, which) for shot in shots if surface(shot) not in had]
    print(f"SCREENS-PRINTED device={device} pass={which} pictures={len(had) + sum(printed)}")
    return 0


PRINTED = re.compile(r"SCREENS-LOOK surface=(\S+) device=(\S+) pass=(\S+) seen=")
TAKEN = re.compile(r"SCREENS-TAKEN surface=([A-Za-z0-9_-]+)")
TELLING = re.compile(r"SCREENS-|STORM-(BAR|BESIDE|SCREEN|ALERT)\b|error:|Test Case|exceeded execution time|\*\* TEST"
                     # why a test that started has no end: the runner or the app went, and xcodebuild says so in its own words
                     r"|Restarting after|encountered an error|[Uu]nexpected(ly)? exit|[Cc]rashed\b|Lost connection|test runner")
CASE = re.compile(r"Test Case '-\[\w+\.(\w+) (\w+)\]' (started|passed|failed|skipped)")
OURS = re.compile(r"SCREENS-|STORM-(BAR|BESIDE|SCREEN|ALERT)\b")  # the tests' own lines, which the job judges: never cut
MOST_LINES = 600  # of xcodebuild's own words; ours and the pictures do not count


def follow(lines: Iterable[str], folder: Path, device: str, which: str, whole: IO[str] | None = None) -> int:
    """Run 51317083583's first pass was cut at its limit and every picture it had taken was lost: they were printed when
    a pass had ended. Now a picture is in the log before the next line of the test is read."""
    said = 0
    for line in lines:
        if whole:
            whole.write(line)
        if not TELLING.search(line):
            continue
        ours = bool(OURS.search(line))
        said += not ours
        if ours or said <= MOST_LINES:
            print(line.rstrip("\n"), flush=True)
        case = CASE.search(line)
        if case:
            print(f"SCREENS-TEST pass={which} device={device} test={case[2]} {'started' if case[3] == 'started' else 'ended'}", flush=True)
        for name in TAKEN.findall(line):
            shot = folder / f"screen-{name}.png"
            if not shot.exists():
                print(f"SCREENS-LATE surface={name} device={device} pass={which}: its picture comes from the result bundle", flush=True)
                continue
            try:
                print_shot(shot, device, which)
            except (OSError, ValueError, struct.error) as error:  # the tests go on whatever one picture is
                print(f"SCREENS-NOT-MEASURED surface={name} device={device} pass={which} reason=unreadable-picture ({type(error).__name__})", flush=True)
    if said > MOST_LINES:
        print(f"SCREENS-CUT pass={which} device={device} lines={said - MOST_LINES} of xcodebuild's own words are not in this log", flush=True)
    return 0


CARE = re.compile(r"SCREENS-CARE pass=(\S+) (STORM-CARE .*)")
HANGS = re.compile(r"SCREENS-HANGS result=(pass|fail)")
ASIDE = re.compile(r"SCREENS-HANGS result=.* set-aside=(\d+) set-aside-ms=(\d+) ")


def care(log: str) -> list[str]:
    """Each pass that shows the crisis card: whatever stood beside it that is not one of the app's own care lines."""
    said = CARE.findall(log)
    return [f"SCREENS-CARE-FAIL pass={which} {why}" for which, surfaces in WANTED.items() if "crisis-card" in surfaces
            for why in storm_care_lines.faults("\n".join(line for w, line in said if w == which), "crisis", "1")]


SETUP_END = re.compile(r"STORM-BAR setup end home=(\w+)")
SETUP_STUCK = re.compile(r'STORM-BAR setup stuck step="([^"]*)" reason=(\S+)')


def setup(log: str) -> list[str]:
    """First run with no art, walked to Home: its first picture alone counted as setup in run 51317083583, which stood at
    "Her look" for ten minutes. (With the pack imported the walk ends after its first step and prints no end.)"""
    ends = SETUP_END.findall(log)
    if ends and set(ends) == {"true"}:
        return []
    stuck = SETUP_STUCK.search(log)
    return ["SCREENS-SETUP-FAIL first run did not reach Home: "
            + (f'stuck at "{stuck[1]}", {stuck[2]}' if stuck else "its walk ended elsewhere" if ends else "its walk never ended")]


TALK_TAP = re.compile(r"SCREENS-WATCH pass=(\S+) home talk tap (\d+)")


def talk(log: str) -> list[str]:
    """The Watch's walker taps Home's Talk again every 15 s until Talk is open: a Talk that needs a second tap is a Talk
    that did nothing for the person's first one (release-qa, MUST 5)."""
    taps = {which: max(int(n) for w, n in TALK_TAP.findall(log) if w == which) for which, _ in TALK_TAP.findall(log)}
    return [f"SCREENS-TALK-FAIL pass={which} Home's Talk was tapped {n} times: the first tap opened nothing in 15 s"
            for which, n in taps.items() if n > 1]


LOOK = re.compile(r"SCREENS-LOOK surface=(\S+) device=\S+ pass=(\S+) seen=(\w+)")
MISSED = re.compile(r"SCREENS-NOT-MEASURED surface=(\S+) device=\S+ pass=(\S+) reason=(\S+)")


CHECKUP = re.compile(r'SCREENS-CHECKUP pass=(\S+) line="(.*)"')
CHECKUP_BAD = re.compile(r"^(?P<name>.+?)(?: #\d+)?: (?:-|[\d.]+)(?= ).*\b(?P<verdict>FAIL|TIMED OUT|ERROR)(?: \[.*\])?$")


CHECKED_IN = ("none", "pack")  # the passes that run her checkup (StormScreensUITests.testCheckup)


def checkup(log: str) -> tuple[list[str], int]:
    """A line for each of her checkup's lines that did not pass, by name, and how many of them no excuse covers."""
    lines, bad = [], 0
    for which, said in CHECKUP.findall(log):
        m = CHECKUP_BAD.match(said)
        if not m:
            continue
        why = CHECKUP_EXCUSED.get(m["name"])
        bad += why is None
        lines.append(f"SCREENS-CHECKUP-{'EXCUSED' if why else 'FAIL'} pass={which} {said}" + (f" ({why})" if why else ""))
    whole = {which for which, said in CHECKUP.findall(log) if "summary:" in said}
    hung = [w for w, t in never_ended(log) if t == "testCheckup"]
    for which in CHECKED_IN:
        if which not in whole:
            lines.append(f"SCREENS-CHECKUP-FAIL pass={which} "
                         + ("checkup test did not finish" if which in hung else "no report was printed"))
            bad += 1
    return lines, bad


TEST = re.compile(r"SCREENS-TEST pass=(\S+) device=\S+ test=(\w+) (started|ended)")
# The test that takes each surface.
TAKES = {"home": "testHome", "settings-art": "testArtInSettings", "checkup": "testCheckup", "float-layer": "testFloat",
         "live-activity": "testLiveActivity", "widget": "testWidget", "setup": "testSetupReachesHerFirstReply",
         "crisis-card": "testCrisisLineShowsTheCard",
         "crisis-reply": "testCrisisLineShowsTheCard", "watch-home": "testHomeAndTalk", "watch-talk": "testHomeAndTalk"}


def never_ended(log: str) -> list[tuple[str, str]]:
    """(pass, test) of every test that started and never ended, in any of its tries. xcodebuild starts the next one
    without a word when the runner goes: run 51317083583's checkup and art row had no result and no reason."""
    said = TEST.findall(log)
    ended = {(w, t) for w, t, how in said if how == "ended"}
    return sorted({(w, t) for w, t, _ in said} - ended)


PICTURE = re.compile(r"SCREENS-LOOK surface=(\S+) device=(\S+) pass=(\S+) seen=\w+ .*\bpicture=([0-9a-f]+)")


def same(log: str) -> list[str]:
    """Two surfaces of one pass with one and the same picture: one of them was not shown."""
    first: dict[tuple[str, str, str], str] = {}
    lines = []
    for name, device, which, picture in PICTURE.findall(log):
        other = first.setdefault((device, which, picture), name)
        if other != name:
            lines.append(f"SCREENS-SAME {which}/{name}: its picture is {other}'s, byte for byte")
    return lines


def summary(log: str) -> tuple[list[str], bool]:
    """The closing lines, and whether every surface was captured with no drawn character on any."""
    seen = {(w, s): k for s, w, k in LOOK.findall(log)}
    reasons = {(w, s): r for s, w, r in MISSED.findall(log)}
    hung, tried = never_ended(log), {(w, t) for w, t, _ in TEST.findall(log)}

    def why(which: str, want: str) -> str:
        test = (which, TAKES.get(want, ""))
        if (which, want) in reasons:
            return reasons[which, want]
        return ("its-test-started-and-never-ended" if test in hung else "no-picture-and-no-reason" if test in tried or not test[1]
                else "its-test-never-started")

    lines = [f"SCREENS-NEVER-ENDED pass={w} test={t}: it started and never ended (why, if xcodebuild said it, stands after its start above)"
             for w, t in hung]
    missing = []
    for which, surfaces in WANTED.items():
        for want in surfaces:
            if not any(w == which and (s == want or s.startswith(want + "-")) for w, s in seen):
                missing.append(f"{which}/{want}")
                lines.append(f"SCREENS-MISSING pass={which} surface={want} "
                             f"reason={why(which, want)}")
    drawn = sorted(f"{w}/{s}" for (w, s), k in seen.items() if k == "drawn")
    lines += [f"SCREENS-DRAWN {d}: the drawn character is on it (R-27806)" for d in drawn]
    no_pack = sorted(f"pack/{s}" for s in HERS if seen.get(("pack", s)) not in (None, "pack", "drawn"))
    lines += [f"SCREENS-NO-PACK {s}: the imported pack is not what it shows" for s in no_pack]
    if seen.get(("pack", "float-layer")) not in (None, "pack"):
        lines.append("SCREENS-NOTE pack/float-layer: the pack is not read on it; look at the picture")
    checked, failed = checkup(log)
    lines += checked
    twice = same(log)
    lines += twice
    beside = care(log)
    lines += beside
    walk = setup(log)
    lines += walk
    tapped = talk(log)
    lines += tapped
    hangs = HANGS.findall(log)
    if hangs != ["pass"]:
        lines.append("SCREENS-HANGS-FAIL " + ("a main-thread stop fails this release" if hangs else "the main thread's stops were not read"))
    ok = not missing and not drawn and not no_pack and not failed and not beside and not walk and not hung and not twice and not tapped and hangs == ["pass"]
    aside = ASIDE.findall(log)
    lines.append(f"SCREENS-SUMMARY result={'pass' if ok else 'fail'} captured={len(seen)} missing={len(missing)} "
                 f"never-ended={len(hung)} same={len(twice)} drawn={len(drawn)} no-pack={len(no_pack)} checkup-fail={failed} care-fail={len(beside)} setup={'fail' if walk else 'home'} watch-talk={'needed-more-than-one-tap' if tapped else 'ok'} hangs={hangs[-1] if hangs else 'not-read'} "
                 f"hangs-set-aside={f'{aside[-1][0]}/{aside[-1][1]}ms' if aside else 'not-read'} "
                 f"not-read=drawn-faces-under-{SMALLEST_FACE}px never-seen-here={','.join(NOT_IN_A_SIMULATOR)}")
    return lines, ok


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="command", required=True)
    for name in ("print", "follow"):
        p = sub.add_parser(name)
        p.add_argument("--folder", type=Path, required=True)
        p.add_argument("--device", choices=("iphone", "watch"), required=True)
        p.add_argument("--pass", dest="which", choices=tuple(WANTED), required=True)
        p.add_argument("--log", type=Path)
        p.add_argument("--whole", type=Path)
    s = sub.add_parser("summary")
    s.add_argument("--log", type=Path, required=True)
    a = ap.parse_args(argv)
    if a.command == "print":
        return print_folder(a.folder, a.device, a.which, a.log.read_text(errors="replace") if a.log and a.log.exists() else "")
    if a.command == "follow":
        sys.stdin.reconfigure(errors="replace")
        with a.whole.open("a") if a.whole else contextlib.nullcontext() as whole:
            return follow(sys.stdin, a.folder, a.device, a.which, whole)
    lines, ok = summary(a.log.read_text(errors="replace") if a.log.exists() else "")
    print("\n".join(lines))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
