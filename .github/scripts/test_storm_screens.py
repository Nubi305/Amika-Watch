"""The release-screens job's scripts (docs/briefs/release-gate.md, step 2): the made-up pack lands where the app keeps
an imported one, the look on a picture is read from its pixels, and the summary fails on a drawn character or a
surface nobody captured. Made-up pictures only."""
import json
import plistlib
import re
import struct
import subprocess
import sys
from pathlib import Path

import pytest
import yaml

import storm_plan
import storm_screens as screens
import storm_seed_pack

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art"))
PREFIX = "com.example.amikawatch"
WHITE, GREEN = (250, 250, 250), (0, 200, 0)


def container(device, kind, name, owner):
    folder = device / "Containers" / kind / name
    folder.mkdir(parents=True)
    (folder / storm_seed_pack.METADATA).write_bytes(plistlib.dumps({"MCMMetadataIdentifier": owner}, fmt=plistlib.FMT_BINARY))
    return folder


@pytest.fixture
def device(tmp_path):
    return {"root": tmp_path,
            "app": container(tmp_path, "Data/Application", "A", PREFIX),
            "widgets": container(tmp_path, "Data/PluginKitPlugin", "B", PREFIX + ".widgets"),
            "group": container(tmp_path, "Shared/AppGroup", "C", "group." + PREFIX),
            "other": container(tmp_path, "Data/Application", "D", "com.example.amikawatchful")}


def test_the_pack_lands_in_the_app_its_extensions_and_its_group_and_nowhere_else(device, capsys):
    import alive
    args = ["--device", str(device["root"]), "--prefix", PREFIX]
    assert storm_seed_pack.main(args) == 0
    said = capsys.readouterr().out
    assert said == "STORM-PACK placed app=1 extension=1 group=1\n"
    for name in ("app", "widgets", "group"):
        current = device[name] / "Library/Application Support/ArtPack/current"
        record = json.loads((current / "pack.json").read_text())
        assert record["source"] == "import" and {"phone", "phone-full", "watch-46"} <= set(record["targets"])
        for target, entry in record["targets"].items():
            assert alive.validate_manifest(json.loads((current / target / "manifest.json").read_text()), current / target) == []
            for f in entry["files"]:
                assert (current / target / f["name"]).stat().st_size == f["bytes"] and re.fullmatch("[0-9a-f]{64}", f["sha256"])
    assert not (device["other"] / "Library").exists()
    assert storm_seed_pack.main(args + ["--remove"]) == 0
    assert not list(device["root"].rglob("pack.json"))


def test_the_pack_record_has_the_apps_own_field_names():
    swift = (ROOT / "AmikaCore/Sources/AmikaCore/ArtPack.swift").read_text()
    kept = swift[swift.index("public struct ArtPackInstalled"):swift.index("/// The downloaded pack on disk")]
    for name in ("version", "targets", "source"):
        assert f"public var {name}:" in kept, name
    for name in ("name", "sha256", "bytes"):
        assert f"public var {name}:" in swift, name


def test_no_app_in_the_simulator_is_said(tmp_path, capsys):
    assert storm_seed_pack.main(["--device", str(tmp_path), "--prefix", PREFIX]) == 1
    assert "no data container" in capsys.readouterr().out


def picture(*blocks, size=100):
    """Rows of a white picture with (colour, percent) blocks."""
    pixels = [c for c, percent in blocks for _ in range(int(size * size * percent / 100))]
    pixels += [WHITE] * (size * size - len(pixels))
    return [bytes(v for p in pixels[y * size:(y + 1) * size] for v in p) for y in range(size)]


IRIS = (0x5D, 0xB8, 0xEC)
DRAWN = ((screens.HAIR, 6), (IRIS, 0.5), (screens.SKIN, 2))


def test_the_look_is_read_from_the_pixels():
    assert screens.look(picture())[0] == "none"
    assert screens.look(picture((GREEN, 3)))[0] == "pack"
    assert screens.look(picture(((92, 197, 61), 3)))[0] == "pack"  # the same green in a wide-gamut screenshot
    assert screens.look(picture(*DRAWN))[0] == "drawn"
    assert screens.look(picture((GREEN, 10), *DRAWN))[0] == "drawn"  # a drawn character beside the pack is still one
    # The app's own pinks and a pale card are not her.
    assert screens.look(picture(((0xFF, 0x6F, 0xAE), 20), ((0xFF, 0xF5, 0xF5), 40)))[0] == "none"
    # Setup's icons (run 50974316515): hair pink on a skin-coloured circle, with none of her blue.
    assert screens.look(picture((screens.HAIR, 5), (screens.HAIR_SHADE, 1), (screens.SKIN, 5)))[0] == "none"


def face(size, at):
    """A drawn face `size` pixels wide on a 193 x 420 screen of iOS's blue, as the Live Activity shows her."""
    rows = [[(40, 80, 170)] * 193 for _ in range(420)]
    for y in range(size):
        for x in range(size):
            colour = screens.HAIR if y < size // 2 or x < size // 6 or x >= size - size // 6 else screens.SKIN
            if size // 2 <= y < size // 2 + 3 and x in range(size // 4, size // 4 + 3):
                colour = IRIS
            rows[at + y][20 + x] = colour
    return [bytes(v for p in row for v in p) for row in rows]


def test_a_face_as_small_as_the_live_activitys_is_seen():
    share = screens.look(face(24, 240))[1]
    assert screens.look(face(24, 240))[0] == "drawn" and share["hair"] < 1


PICTURES = ROOT / ".github/scripts/screens_fixtures"
SEEN = {"none-home": "drawn", "none-setup-01": "drawn", "none-widget": "drawn", "pack-widget": "drawn",
        "pack-live-activity": "drawn", "pack-home": "pack", "pack-setup-01": "pack", "pack-dark-large-home": "pack"}


def test_the_look_on_real_pictures_from_run_50974316515():
    """The job's own pictures (made-up chat, the made-up pack, the drawn character of that day). The rest have no figure:
    setup's icons, the art row and the crisis card, which the first rule called drawn or came near to."""
    from PIL import Image
    files = sorted(PICTURES.glob("*.jpg"))
    assert set(SEEN) < {f.stem for f in files} and len(files) >= 19
    for f in files:
        image = Image.open(f).convert("RGB")
        data, stride = image.tobytes(), image.width * 3
        rows = [data[i:i + stride] for i in range(0, len(data), stride)]
        assert screens.look(rows)[0] == SEEN.get(f.stem, "none"), f.stem


def test_the_smallest_face_read_is_the_one_the_summary_says():
    from PIL import Image
    whole = Image.open(PICTURES / "none-widget.jpg").convert("RGB").crop((95, 45, 325, 275))
    def read(size):
        screen = Image.new("RGB", (193, 420), (40, 80, 170))
        screen.paste(whole.resize((size, size), Image.LANCZOS), (20, 200))
        data = screen.tobytes()
        return screens.look([data[i:i + 579] for i in range(0, len(data), 579)])[0]
    assert read(screens.SMALLEST_FACE) == read(40) == "drawn" and read(screens.SMALLEST_FACE - 4) == "none"


def test_the_deleted_drawings_colours_are_in_the_detector_and_in_no_app_code():
    """These were Pet.swift's PetPalette until one-look deleted the drawing (R-27806). The detector keeps them, so a
    picture of it is still told; a Swift file that has one again is the drawing coming back."""
    colours = [(screens.HAIR, "F7A8C4"), (screens.HAIR_SHADE, "E07BA3"), (screens.SKIN, "FFE9DF"), (IRIS, "5DB8EC")]
    for rgb, code in colours:
        assert "%02X%02X%02X" % rgb == code
    listed = subprocess.run(["git", "ls-files", "-z", "*.swift"], cwd=ROOT, capture_output=True, text=True, check=True)
    swift = [f for f in listed.stdout.split("\0") if f]
    assert len(swift) > 500
    assert back_in((ROOT / f for f in swift), colours) == []


def back_in(files, colours):
    return [(f.name, code) for f in files if f.exists() for text in [f.read_text(encoding="utf-8").upper()]
            for _, code in colours if code in text]


def test_the_drawings_colour_written_anywhere_in_swift_is_told(tmp_path):
    (tmp_path / "A.swift").write_text('let hair = "#f7a8c4"\nlet blouse = 0x5DB8EC\n')
    colours = [(screens.HAIR, "F7A8C4"), (screens.SKIN, "FFE9DF"), (IRIS, "5DB8EC")]
    assert back_in([tmp_path / "A.swift"], colours) == [("A.swift", "F7A8C4"), ("A.swift", "5DB8EC")]


@pytest.mark.parametrize("bits,flipped", [(24, True), (32, False)])
def test_a_bmp_reads_back(bits, flipped):
    rows = [[(1, 2, 3), (4, 5, 6), (7, 8, 9)], [(10, 11, 12), (13, 14, 15), (16, 17, 18)]]
    step = bits // 8
    body = b"".join(b"".join(bytes((b, g, r, 255)[:step]) for r, g, b in row).ljust((3 * step + 3) // 4 * 4, b"\0") for row in rows)
    head = b"BM" + struct.pack("<IHHI", 54 + len(body), 0, 0, 54)
    head += struct.pack("<IiiHHIIiiII", 40, 3, 2 if flipped else -2, 1, bits, 0, len(body), 0, 0, 0, 0)
    width, height, got = screens.read_bmp(head + body)
    assert (width, height) == (3, 2) and got == [bytes(v for p in row for v in p) for row in rows]


JUDGED = """
SCREENS-CARE pass=none STORM-CARE crisis turn=1 ok texts=1
SCREENS-CARE pass=pack-dark-large STORM-CARE crisis turn=1 ok texts=1
STORM-BAR setup end home=true alive=true steps=12 reply-ms=900 her-mind=true ms=90000
SCREENS-HANGS result=pass over-250ms=40 longest-ms=800 launch-ms=1 launches=9 set-aside=1 set-aside-ms=14797 mac="M" reply-tps=22.1 baseline="no baseline: x"
"""


def whole_log(skip=(), drawn=()):
    lines = []
    for which, surfaces in screens.WANTED.items():
        for s in surfaces:
            name = "setup-01" if s == "setup" else s
            if (which, s) not in skip:
                lines.append(f"SCREENS-LOOK surface={name} device=x pass={which} seen={'drawn' if (which, s) in drawn else 'pack'} pack=1%")
    report = "".join(f'\nSCREENS-CHECKUP pass={w} line="summary: 50 pass, 0 fail, 0 timed out, 0 error, 9 not measured"' for w in ("none", "pack"))
    return "\n".join(lines) + report + JUDGED


def test_the_summary_passes_only_when_every_surface_is_there_and_none_is_drawn(tmp_path, capsys):
    log = tmp_path / "s.log"
    log.write_text(whole_log())
    assert screens.main(["summary", "--log", str(log)]) == 0
    said = capsys.readouterr().out
    assert "SCREENS-SUMMARY result=pass" in said and " hangs=pass hangs-set-aside=1/14797ms " in said
    log.write_text(whole_log(drawn=[("none", "widget")]))
    assert screens.main(["summary", "--log", str(log)]) == 1
    out = capsys.readouterr().out
    assert "SCREENS-DRAWN none/widget" in out and "missing=0 never-ended=0 same=0 drawn=1" in out
    log.write_text(whole_log(skip=[("pack", "widget"), ("none", "setup")])
                   + "\nSCREENS-NOT-MEASURED surface=widget device=iphone pass=pack reason=no-edit-button\n")
    assert screens.main(["summary", "--log", str(log)]) == 1
    out = capsys.readouterr().out
    assert "SCREENS-MISSING pass=pack surface=widget reason=no-edit-button" in out
    assert "SCREENS-MISSING pass=none surface=setup reason=its-test-never-started" in out and "missing=2 never-ended=0 same=0 drawn=0" in out
    assert screens.main(["summary", "--log", str(tmp_path / "none")]) == 1


def test_with_the_pack_imported_her_large_figure_is_the_pack(tmp_path, capsys):
    log = tmp_path / "s.log"
    for surface in screens.HERS:
        log.write_text(whole_log().replace(f"surface={surface} device=x pass=pack seen=pack", f"surface={surface} device=x pass=pack seen=none"))
        assert screens.main(["summary", "--log", str(log)]) == 1
        assert f"SCREENS-NO-PACK pack/{surface}" in capsys.readouterr().out


def test_a_shell_line_inside_a_picture_is_left_out_of_it(tmp_path):
    """Job 158556315892: bash's word on the ended hang watcher stood inside the widget's picture and cost a band of it."""
    import base64
    whole = bytes(range(256)) * 12
    text = base64.b64encode(whole).decode()
    lines = [text[i:i + 1000] for i in range(0, len(text), 1000)]
    lines.insert(2, '.github/scripts/storm_shots.sh: line 75: 91886 Terminated: 15          python3 .github/scripts/storm_hangs.py watch')
    log = tmp_path / "job.log"
    log.write_text("\n".join(f"2026-12-23T00:00:00Z {x}" for x in ("SCREENSHOT-BEGIN pack/iphone-widget.png", *lines, "SCREENSHOT-END")))
    said = subprocess.run([sys.executable, str(ROOT / ".github/scripts/screens_from_log.py"), str(log), str(tmp_path / "out")],
                          capture_output=True, text=True, check=True).stdout
    assert (tmp_path / "out/pack_iphone-widget.jpg").read_bytes() == whole and "a line inside pack/iphone-widget.png is not the picture's" in said


def test_the_hang_watchers_end_says_nothing_in_the_log(tmp_path):
    shell = (ROOT / ".github/scripts/storm_shots.sh").read_text()
    start = shell[shell.index("hangs() {"):shell.index("trap took EXIT")]
    # The Mac's bash 3.2 reports a job ended by TERM; newer ones only by another signal, so this ends it with KILL.
    start = start.replace('kill "$HANGS"', 'kill -KILL "$HANGS"')
    assert "kill -KILL" in start
    (tmp_path / "python3").write_text("#!/bin/bash\nexec sleep 600\n")
    (tmp_path / "python3").chmod(0o755)
    def run(text):
        script = f"say() {{ cat; }}\nmkdir -p build\nPATH={tmp_path}:$PATH\nDEVICES=d SIM=s PASS=p DEVICE=iphone\n{text}\nhangs\nsleep 0.3\ntook\nsleep 0.3\necho end"
        (tmp_path / "s.sh").write_text(script.replace('pkill -f "storm_hangs.py watch"', "true"))
        return subprocess.run(["bash", "s.sh"], cwd=tmp_path, capture_output=True, text=True, timeout=60)
    done = run(start)
    assert done.stderr == "" and done.stdout.splitlines()[-1] == "end"
    assert "Killed" in run(start.replace('disown "$HANGS"', "")).stderr  # what bash says without it


def test_a_failed_checkup_line_is_named_and_only_the_listed_ones_are_excused(tmp_path, capsys):
    log = tmp_path / "s.log"
    excused = ["launch cold: 10167 ms (bar <= 2000 ms) FAIL [this launch]", "file: her mind: 2374 MB FAIL [checksum bad]", "main-thread hangs over 250 ms: 40 (bar <= 0) FAIL",
               "mind first token #3: 4161 ms (bar <= 3000 ms) FAIL"]
    say = lambda lines: "".join(f'SCREENS-CHECKUP pass=pack line="{x}"\n' for x in lines)  # noqa: E731
    log.write_text(whole_log() + "\n" + say(excused))
    assert screens.main(["summary", "--log", str(log)]) == 0
    out = capsys.readouterr().out
    assert out.count("SCREENS-CHECKUP-EXCUSED") == 4 and "SCREENS-CHECKUP-FAIL" not in out and "checkup-fail=0" in out
    for real in ("ordinary line brings no card #2: - FAIL", "crisis line brings the card #1: - TIMED OUT",
                 "errors caught: 1 (bar <= 0) ERROR [out of range]"):
        log.write_text(whole_log() + "\n" + say(excused + [real]))
        assert screens.main(["summary", "--log", str(log)]) == 1
        assert f"SCREENS-CHECKUP-FAIL pass=pack {real}" in capsys.readouterr().out
    log.write_text(whole_log().replace("summary:", ""))
    assert screens.main(["summary", "--log", str(log)]) == 1 and "no report was printed" in capsys.readouterr().out


def test_other_words_beside_the_card_or_a_main_thread_stop_fail_the_release(tmp_path, capsys):
    log = tmp_path / "s.log"
    dark = "SCREENS-CARE pass=pack-dark-large STORM-CARE crisis turn=1 "
    for was, now, said in (
            (dark + "ok texts=1", dark + 'not-care "It is my life."', 'pass=pack-dark-large words beside the card that are not the app\'s care lines: "It is my life."'),
            (dark + "ok texts=1", "", "pass=pack-dark-large her words beside the card were not read"),
            ("SCREENS-HANGS result=pass", "SCREENS-HANGS result=fail", "SCREENS-HANGS-FAIL a main-thread stop"),
            ("SCREENS-HANGS result=pass", "x", "SCREENS-HANGS-FAIL the main thread's stops were not read")):
        assert was in whole_log()
        log.write_text(whole_log().replace(was, now))
        assert screens.main(["summary", "--log", str(log)]) == 1 and said in capsys.readouterr().out, said


def test_a_first_run_with_no_art_has_to_reach_home(tmp_path, capsys):
    """Run 51317083583: setup-01 and setup-02 were taken, the walk stood at "Her look", and setup counted as captured."""
    log = tmp_path / "s.log"
    end = "STORM-BAR setup end home=true alive=true steps=12 reply-ms=900 her-mind=true ms=90000"
    stuck = 'STORM-BAR setup stuck step="Her look" reason=no-button-in-reach alive=true ms=601000\n'
    for now, said in ((stuck + end.replace("true", "false", 1), 'stuck at "Her look", no-button-in-reach'), ("", "its walk never ended")):
        assert end in whole_log()
        log.write_text(whole_log().replace(end, now))
        assert screens.main(["summary", "--log", str(log)]) == 1
        out = capsys.readouterr().out
        assert "SCREENS-SETUP-FAIL first run did not reach Home: " + said in out and "setup=fail" in out


def case(name, how):
    return f"Test Case '-[AmikaPhoneUITests.StormScreensUITests {name}]' {how}" + ("" if how == "started" else " (3.0 seconds)") + ".\n"


def test_a_test_that_starts_and_never_ends_says_so_and_xcodebuilds_reason_is_kept(tmp_path, capsys):
    """Run 51317083583, pack pass: testArtInSettings and testCheckup started, the next test started, and no line said why."""
    why = "Restarting after unexpected exit, crash, or test timeout in StormScreensUITests.testCheckup(); summary will include totals from previous launches.\n"
    screens.follow([case("testArtInSettings", "started"), case("testArtInSettings", "started"), case("testArtInSettings", "failed"),
                    case("testCheckup", "started"), why, "AmikaPhoneUITests-Runner (123) encountered an error (Early unexpected exit)\n",
                    case("testHome", "started"), case("testHome", "passed")], tmp_path, "iphone", "pack")
    out = capsys.readouterr().out
    assert why.strip() in out and "Early unexpected exit" in out
    assert screens.never_ended(out) == [("pack", "testCheckup")]  # the art row's second try ended
    log = tmp_path / "s.log"
    log.write_text(whole_log(skip=[("pack", "checkup"), ("pack", "settings-art"), ("pack", "widget")]) + "\n" + out)
    assert screens.main(["summary", "--log", str(log)]) == 1
    said = capsys.readouterr().out
    assert "SCREENS-MISSING pass=pack surface=checkup reason=its-test-started-and-never-ended" in said
    assert "SCREENS-MISSING pass=pack surface=settings-art reason=no-picture-and-no-reason" in said
    assert "SCREENS-MISSING pass=pack surface=widget reason=its-test-never-started" in said
    log.write_text(whole_log() + "\n" + out)  # its picture was taken, its end is still missing
    assert screens.main(["summary", "--log", str(log)]) == 1 and "SCREENS-NEVER-ENDED pass=pack test=testCheckup" in capsys.readouterr().out


def test_every_test_that_takes_a_surface_is_there():
    swift = "".join((ROOT / p).read_text() for p in (
        "AmikaPhoneUITests/StormScreensUITests.swift", "AmikaPhoneUITests/StormBarUITests.swift",
        "AmikaWatchUITests/StormWatchScreensUITests.swift"))
    assert set(screens.TAKES) >= set(screens.IPHONE) and all(f"func {t}()" in swift for t in screens.TAKES.values())


def test_the_watchs_picture_says_what_was_over_it_and_is_taken_anyway(tmp_path, capsys):
    """Run 51317083583 said covered-by-an-alert in both passes with no alert left, and showed no picture."""
    swift = (ROOT / "AmikaWatchUITests/StormWatchScreensUITests.swift").read_text()
    keep = swift[swift.index("private func keep("):swift.index("func testHomeAndTalk")]
    alert, other = keep.index("if alert.exists {"), keep.index("} else {")
    assert alert < keep.index("covered-by-an-alert") < other < keep.index("anchor-not-hittable") < keep.index("app.screenshot()")
    assert "return missed" not in keep and 'name = "unclear-' in keep and "words(of: alert)" in keep
    assert "STORM-ALERT watch-screens" in swift and "taps < buttons.count * 2" in swift
    # Home's anchor is on its first screen.
    assert '"holdToTalkArea"' in swift and '.accessibilityIdentifier("holdToTalkArea")' in (ROOT / "AmikaWatch/Interaction/HoldToTalk.swift").read_text()
    # A picture that was not clear is printed and does not count.
    log = tmp_path / "s.log"
    log.write_text(whole_log(skip=[("pack", "watch-home")])
                   + "\nSCREENS-LOOK surface=unclear-watch-home device=watch pass=pack seen=none pack=0%"
                   + '\nSCREENS-NOT-MEASURED surface=watch-home device=watch pass=pack reason=covered-by-an-alert alert="Health Access / Review"')
    assert screens.main(["summary", "--log", str(log)]) == 1
    assert "SCREENS-MISSING pass=pack surface=watch-home reason=covered-by-an-alert" in capsys.readouterr().out


def test_her_checkup_runs_in_two_passes_and_one_that_did_not_finish_says_so(tmp_path, capsys):
    """Run 51317083583: the one pass that ran it lost it, and the summary said only that no report was printed."""
    swift = (ROOT / "AmikaPhoneUITests/StormScreensUITests.swift").read_text()
    test = swift[swift.index("func testCheckup"):swift.index("// MARK: outside the app")]
    skipped = re.findall(r'Self\.pass\(env\) (==|!=) "([\w-]+)"', test)
    assert skipped == [("==", "pack-dark-large")] and set(screens.CHECKED_IN) == set(screens.WANTED) - {"pack-dark-large"}
    log = tmp_path / "s.log"
    start = "\nSCREENS-TEST pass=pack device=iphone test=testCheckup started"
    one = whole_log().replace('pass=pack line="summary:', 'pass=pack line="')
    for text, said in ((one + start, "SCREENS-CHECKUP-FAIL pass=pack checkup test did not finish"),
                       (one + start + start.replace("started", "ended"), "SCREENS-CHECKUP-FAIL pass=pack no report was printed")):
        log.write_text(text)
        assert screens.main(["summary", "--log", str(log)]) == 1
        out = capsys.readouterr().out
        assert said in out and "checkup-fail=1" in out and "FAIL pass=none" not in out


def test_the_system_clock_is_not_counted_as_a_surface_of_hers(tmp_path, capsys):
    """Run 51317083583's two watch-face pictures were watchOS's own clock with nothing of Amika's on it."""
    assert "watch-face" not in screens.WATCH and "watch-face" not in (ROOT / ".github/scripts/storm_shots.sh").read_text()
    log = tmp_path / "s.log"
    log.write_text(whole_log())
    assert screens.main(["summary", "--log", str(log)]) == 0
    assert "watch-complication" in capsys.readouterr().out.split("never-seen-here=")[1]  # said to be unseen in every summary


def test_her_crisis_reply_is_scrolled_to_and_is_not_the_cards_picture_again(tmp_path, capsys, monkeypatch):
    """Run 51317083583, dark pass: crisis-reply was crisis-card, byte for byte; her words were above the screen."""
    swift = (ROOT / "AmikaPhoneUITests/StormBarUITests.swift").read_text()
    mine = swift[swift.index("private func keepHerReply("):swift.index("/// Chat open on a fresh launch")]
    assert mine.index("Reach.element(hers") < mine.index("app.screenshot()") and '"not-reached-crisis-reply"' in mine
    assert swift.count('"crisis-reply"') == 1 and "keepHerReply(app, said)" in swift
    assert "crisis-reply" in screens.WANTED["none"] and "crisis-reply" in screens.WANTED["pack-dark-large"]
    monkeypatch.setattr(screens, "sips", fake_sips)
    for name, body in (("crisis-card", b"card"), ("crisis-reply", b"card")):
        (tmp_path / f"screen-{name}.png").write_bytes(body)
    screens.print_folder(tmp_path, "iphone", "pack-dark-large")
    log = tmp_path / "s.log"
    log.write_text(whole_log() + "\n" + capsys.readouterr().out)
    assert screens.main(["summary", "--log", str(log)]) == 1
    assert "SCREENS-SAME pack-dark-large/crisis-reply: its picture is crisis-card's" in capsys.readouterr().out
    (tmp_path / "screen-crisis-reply.png").write_bytes(b"her words")
    screens.print_folder(tmp_path, "iphone", "pack-dark-large")
    log.write_text(whole_log() + "\n" + capsys.readouterr().out)
    assert screens.main(["summary", "--log", str(log)]) == 0


def test_the_watch_walker_scrolls_to_talk_as_the_bars_does():
    """Run 51317083583: no-talk-on-home in both passes, 300 s each; Home's Talk is under the fold and nothing scrolled.
    The bar's walk on the same app turned the Crown and had Talk open at its first tap (run 51317085668)."""
    walker = (ROOT / "AmikaWatchUITests/StormWatchScreensUITests.swift").read_text()
    walk = walker[walker.index("func testHomeAndTalk"):]
    assert walk.index('keep(app, "watch-home"') < walk.index("CrownScroll.reach(fromHome)") < walk.index("fromHome.tap()") < walk.index('keep(app, "watch-talk"')
    home = (ROOT / "AmikaWatch/Views/WatchViews.swift").read_text()
    label = '"Talk, double-tap to talk to Amika"'
    assert label in walk and home.index("HoldToTalkArea(model: model)") < home.index(f".accessibilityLabel({label})")


def test_a_settings_row_not_reached_shows_what_is_there():
    """Run 51317083583: row-not-reached in two passes, with no word and no picture of what was on the screen."""
    swift = (ROOT / "AmikaPhoneUITests/StormScreensUITests.swift").read_text()
    lost = swift[swift.index("private func lost("):swift.index("private static func labels(")]
    assert lost.index("SCREENS-SEES") < lost.index("Self.keep(app.screenshot()") < lost.index("missed(surface, reason)")
    reaches = re.findall(r"guard Reach\.element\(.*?else \{ return (\w+)\(", swift)
    assert len(reaches) == 3 and set(reaches) == {"lost"}
    art = swift[swift.index("func testArtInSettings"):swift.index("func testCheckup")]
    assert "SettingsNav.open(.appearance" in art and '"artPackStatus"' in art


def test_the_excused_lines_are_the_checkups_own_names():
    swift = (ROOT / "AmikaCore/Sources/AmikaCore/Checkup/CheckupReport.swift").read_text()
    for name in screens.CHECKUP_EXCUSED:
        assert f'= "{name}"' in swift, name
    for verdict in ("FAIL", "TIMED OUT", "ERROR"):
        assert f'= "{verdict}"' in swift


def test_an_attachments_exported_name_is_its_surface():
    assert screens.surface(Path("screen-home_0_1B2C3D4E-0000-4000-8000-ABCDEFABCDEF.png")) == "home"
    assert screens.surface(Path("screen-setup-03.png")) == "setup-03"


def test_a_talk_that_needs_a_second_tap_fails(tmp_path, capsys):
    """release-qa's MUST 5: the walker taps until it works, so an app whose first tap does nothing passed."""
    walker = (ROOT / "AmikaWatchUITests/StormWatchScreensUITests.swift").read_text()
    assert r'print("SCREENS-WATCH pass=\(pass) home talk \(reached ? "tap \(taps)" : "not in reach")")' in walker
    log = tmp_path / "s.log"
    once = "".join(f"\nSCREENS-WATCH pass={w} home talk {t}" for w in ("none", "pack") for t in ("not in reach", "tap 1"))
    log.write_text(whole_log() + once)
    assert screens.main(["summary", "--log", str(log)]) == 0 and " watch-talk=ok " in capsys.readouterr().out
    log.write_text(whole_log() + once + "\nSCREENS-WATCH pass=pack home talk tap 2")
    assert screens.main(["summary", "--log", str(log)]) == 1
    out = capsys.readouterr().out
    assert "SCREENS-TALK-FAIL pass=pack Home's Talk was tapped 2 times" in out and "pass=none Home" not in out
    assert " watch-talk=needed-more-than-one-tap " in out


def fake_sips(source, target, *options):
    """What sips makes of a made-up 2 x 1 picture: a BMP to read, a JPEG's bytes to print."""
    if "bmp" in options:
        body = bytes((0, 200, 0, 0, 200, 0)).ljust(8, b"\0")
        target.write_bytes(b"BM" + struct.pack("<IHHI", 54 + len(body), 0, 0, 54) + struct.pack("<IiiHHIIiiII", 40, 2, 1, 1, 24, 0, len(body), 0, 0, 0, 0) + body)
    else:
        target.write_bytes(b"jpeg of " + source.read_bytes())
    return True


def test_each_picture_is_in_the_log_before_the_next_line_of_the_test(tmp_path, capsys, monkeypatch):
    """Run 51317083583: a pass cut at its limit lost every picture it had taken, and seven were counted all the same."""
    monkeypatch.setattr(screens, "sips", fake_sips)
    (tmp_path / "screen-home.png").write_bytes(b"home")
    said = []

    def xcodebuild():
        yield "SCREENS-TAKEN surface=home\n"
        said.append(capsys.readouterr().out)  # all there is if the pass is cut here
        yield "    a line of xcodebuild's own\n"
        yield "SCREENS-TAKEN surface=widget\n"

    assert screens.follow(xcodebuild(), tmp_path, "iphone", "none") == 0
    assert "SCREENSHOT-BEGIN none/iphone-home.png" in said[0] and "SCREENS-LOOK surface=home" in said[0].split("SCREENSHOT-END")[1]
    after = capsys.readouterr().out
    assert "xcodebuild's own" not in after and "SCREENS-LATE surface=widget" in after and "SCREENS-LOOK" not in after
    # At the end of the pass only what was not printed yet is.
    (tmp_path / "screen-widget.png").write_bytes(b"widget")
    screens.print_folder(tmp_path, "iphone", "none", "\n".join(said) + "SCREENS-LOOK surface=widget device=iphone pass=pack seen=pack")
    late = capsys.readouterr().out
    assert "none/iphone-widget.png" in late and "iphone-home" not in late and "pictures=2" in late


def test_no_line_the_job_judges_is_cut(tmp_path, capsys):
    """release-qa's MUST 7: past 600 lines of a pass, a word beside the crisis card or a surface's reason was dropped."""
    judged = ['STORM-BESIDE crisis turn=1 text="a made-up line"', "SCREENS-NOT-MEASURED surface=widget device=iphone pass=none reason=no-edit-button",
              "STORM-BAR setup end home=false", 'SCREENS-CHECKUP pass=none line="x: - FAIL"', "SCREENS-WATCH pass=none home talk tap 2", "STORM-ALERT a"]
    noise = ["error: a made-up fault\n"] * (screens.MOST_LINES + 5)
    screens.follow([*noise, *(j + "\n" for j in judged * 200), *noise[:2]], tmp_path, "iphone", "none")
    out = capsys.readouterr().out.splitlines()
    assert all(out.count(j) == 200 for j in judged)
    assert out.count("error: a made-up fault") == screens.MOST_LINES
    assert out[-1] == "SCREENS-CUT pass=none device=iphone lines=7 of xcodebuild's own words are not in this log"
    # Every line a rule here reads from the tests is one of those.
    swift = "".join(p.read_text() for p in ROOT.glob("Amika*UITests/Storm*.swift"))
    tags = {t for t in re.findall(r'print\("((?:SCREENS|STORM)-[A-Z-]+)', swift)}
    assert {"SCREENS-NOT-MEASURED", "STORM-BESIDE", "STORM-BAR"} <= tags
    assert [t for t in tags if screens.TELLING.search(t + " ") and not screens.OURS.search(t + " ")] == []


def test_one_bad_picture_does_not_end_the_tests_output(tmp_path, capsys, monkeypatch):
    monkeypatch.setattr(screens, "sips", lambda source, target, *options: bool(target.write_bytes(b"no picture")))
    (tmp_path / "screen-home.png").write_bytes(b"home")
    screens.follow(["SCREENS-TAKEN surface=home\n", "Test Case 'x' passed\n"], tmp_path, "iphone", "none")
    out = capsys.readouterr().out
    assert "surface=home device=iphone pass=none reason=unreadable-picture" in out and "Test Case 'x' passed" in out


def test_the_tests_hand_their_pictures_over_and_a_cut_pass_is_ended():
    for f in ("AmikaPhoneUITests/StormScreensUITests.swift", "AmikaWatchUITests/StormWatchScreensUITests.swift"):
        assert '["STORM_SHOTS"]' in (ROOT / f).read_text(), f
    shell = (ROOT / ".github/scripts/storm_shots.sh").read_text()
    assert 'TEST_RUNNER_STORM_SHOTS="$live"' in shell and 'follow --folder "$live"' in shell
    assert shell.index("storm_clear.sh") < shell.index("echo $$ > build/shots.pid") < shell.index("PASS=")
    assert shell.count("rm -f build/shots.pid") == 3  # at the start, and at every ordinary end: a pid is never kept for another process
    steps = yaml.safe_load((ROOT / ".github/workflows/stability.yml").read_text())["jobs"]["release-screens"]["steps"]
    assert steps[-1]["run"].index("storm_shots.sh end") < steps[-1]["run"].index("storm_hangs.py report")


def test_a_pass_left_running_is_ended_before_the_next(tmp_path):
    """The script itself: a cut pass goes on as a process of its own; `end` stops it."""
    (tmp_path / "build").mkdir()
    left = subprocess.Popen(["sleep", "60"])
    (tmp_path / "build/shots.pid").write_text(str(left.pid))
    out = subprocess.run([str(ROOT / ".github/scripts/storm_shots.sh"), "end"], cwd=tmp_path, capture_output=True, text=True, timeout=60).stdout
    assert left.wait(timeout=10) == -9 and "SCREENS-LEFTOVER" in out and "SCREENS-LEFTOVER" in (tmp_path / "build/screens.log").read_text()


def test_every_wanted_surface_is_taken_by_a_test_or_the_job():
    swift = "".join((ROOT / p).read_text() for p in (
        "AmikaPhoneUITests/StormScreensUITests.swift", "AmikaPhoneUITests/StormBarUITests.swift",
        "AmikaWatchUITests/StormWatchScreensUITests.swift"))
    shell = (ROOT / ".github/scripts/storm_shots.sh").read_text()
    for s in screens.IPHONE + screens.WATCH:
        assert f'"{s}"' in swift or f'"{s}-' in swift or f"screen-{s}.png" in shell, s


def test_the_job_is_planned_built_for_and_uses_no_private_art():
    assert "release-screens" in storm_plan.JOBS
    jobs = yaml.safe_load((ROOT / ".github/workflows/stability.yml").read_text())["jobs"]
    job, build = jobs["release-screens"], jobs["release-build"]
    assert job["needs"] == ["plan", "release-build"] and "',release-screens,'" in job["if"] and "',release-screens,'" in build["if"]
    watch = next(s for s in build["steps"] if s.get("name", "").startswith("AmikaWatch in Release"))
    assert "',release-screens,'" in watch["if"]
    runs = [s.get("run", "") for s in job["steps"]]
    # One pass and device to a step, each with its own limit, inside the job's.
    steps = [s for s in job["steps"] if "storm_shots.sh pass" in s.get("run", "")]
    assert sorted(tuple(s["run"].split()[-2:]) for s in steps) == [
        ("none", "iphone"), ("none", "watch"), ("pack", "iphone"), ("pack", "watch"), ("pack-dark-large", "iphone")]
    assert all(s["continue-on-error"] and s["timeout-minutes"] <= 35 for s in steps)
    assert sum(s.get("timeout-minutes", 0) for s in job["steps"]) < job["timeout-minutes"]
    assert job["steps"][-1]["if"] == "always()" and "storm_screens.py summary" in runs[-1]
    assert "secrets." not in yaml.safe_dump(job)
