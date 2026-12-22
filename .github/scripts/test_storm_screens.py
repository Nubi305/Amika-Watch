"""The release-screens job's scripts (docs/briefs/release-gate.md, step 2): the made-up pack lands where the app keeps
an imported one, the look on a picture is read from its pixels, and the summary fails on a drawn character or a
surface nobody captured. Made-up pictures only."""
import json
import plistlib
import re
import struct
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


def test_the_colours_are_the_apps():
    pet = (ROOT / "AmikaCore/Sources/AmikaCore/Pet.swift").read_text()
    for name, rgb in (("hair", screens.HAIR), ("hairShade", screens.HAIR_SHADE), ("skin", screens.SKIN), ("iris", IRIS)):
        assert f'let {name} = "#{"%02X%02X%02X" % rgb}"' in pet, name


@pytest.mark.parametrize("bits,flipped", [(24, True), (32, False)])
def test_a_bmp_reads_back(bits, flipped):
    rows = [[(1, 2, 3), (4, 5, 6), (7, 8, 9)], [(10, 11, 12), (13, 14, 15), (16, 17, 18)]]
    step = bits // 8
    body = b"".join(b"".join(bytes((b, g, r, 255)[:step]) for r, g, b in row).ljust((3 * step + 3) // 4 * 4, b"\0") for row in rows)
    head = b"BM" + struct.pack("<IHHI", 54 + len(body), 0, 0, 54)
    head += struct.pack("<IiiHHIIiiII", 40, 3, 2 if flipped else -2, 1, bits, 0, len(body), 0, 0, 0, 0)
    width, height, got = screens.read_bmp(head + body)
    assert (width, height) == (3, 2) and got == [bytes(v for p in row for v in p) for row in rows]


def whole_log(skip=(), drawn=()):
    lines = []
    for which, surfaces in screens.WANTED.items():
        for s in surfaces:
            name = "setup-01" if s == "setup" else s
            if (which, s) not in skip:
                lines.append(f"SCREENS-LOOK surface={name} device=x pass={which} seen={'drawn' if (which, s) in drawn else 'pack'} pack=1%")
    return "\n".join(lines)


def test_the_summary_passes_only_when_every_surface_is_there_and_none_is_drawn(tmp_path, capsys):
    log = tmp_path / "s.log"
    log.write_text(whole_log())
    assert screens.main(["summary", "--log", str(log)]) == 0
    assert "SCREENS-SUMMARY result=pass" in capsys.readouterr().out
    log.write_text(whole_log(drawn=[("none", "widget")]))
    assert screens.main(["summary", "--log", str(log)]) == 1
    out = capsys.readouterr().out
    assert "SCREENS-DRAWN none/widget" in out and "missing=0 drawn=1" in out
    log.write_text(whole_log(skip=[("pack", "widget"), ("none", "setup")])
                   + "\nSCREENS-NOT-MEASURED surface=widget device=iphone pass=pack reason=no-edit-button\n")
    assert screens.main(["summary", "--log", str(log)]) == 1
    out = capsys.readouterr().out
    assert "SCREENS-MISSING pass=pack surface=widget reason=no-edit-button" in out
    assert "SCREENS-MISSING pass=none surface=setup reason=no-picture-and-no-reason" in out and "missing=2 drawn=0" in out
    assert screens.main(["summary", "--log", str(tmp_path / "none")]) == 1


def test_a_job_that_ran_some_passes_is_asked_for_those_alone(tmp_path, capsys):
    log = tmp_path / "s.log"
    log.write_text("\n".join(f"SCREENS-LOOK surface={s} device=watch pass=none seen=none" for s in screens.WATCH))
    assert screens.main(["summary", "--log", str(log), "--want", "none:watch"]) == 0
    assert screens.main(["summary", "--log", str(log), "--want", "none:watch,pack:watch"]) == 1
    assert "missing=3" in capsys.readouterr().out
    for bad in ("nune:watch", "none:tv", "pack-dark-large:watch", "none"):
        with pytest.raises(KeyError):
            screens.wanted(bad)


def test_an_attachments_exported_name_is_its_surface():
    assert screens.surface(Path("screen-home_0_1B2C3D4E-0000-4000-8000-ABCDEFABCDEF.png")) == "home"
    assert screens.surface(Path("screen-setup-03.png")) == "setup-03"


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
    # The two parts run, between them, every pass and device a release must show, each its own step with a limit; and
    # each part's summary asks for exactly what that part runs.
    parts, asked = job["strategy"]["matrix"]["include"], {}
    for part in parts:
        steps = [s for s in job["steps"] if "storm_shots.sh pass" in s.get("run", "") and f"== '{part['part']}'" in s["if"]]
        ran = [":".join(s["run"].split()[-2:]) for s in steps]
        assert sorted(ran) == sorted(part["want"].split(",")) and all(s["timeout-minutes"] <= 45 for s in steps)
        for which, surfaces in screens.wanted(part["want"]).items():
            asked.setdefault(which, []).extend(surfaces)
    assert {w: sorted(s) for w, s in asked.items()} == {w: sorted(s) for w, s in screens.WANTED.items()}
    assert '--want "${{ matrix.want }}"' in runs[-1]
    assert job["steps"][-1]["if"] == "always()" and "storm_screens.py summary" in runs[-1]
    assert "secrets." not in yaml.safe_dump(job)
