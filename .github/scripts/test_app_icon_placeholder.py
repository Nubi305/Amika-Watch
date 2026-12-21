"""The placeholder app icon (app_icon_placeholder.py): one flat colour, opaque, 1024 px; the repo holds exactly it."""
import json
import struct
import zlib

import app_icon_placeholder as placeholder


def pixels(data: bytes) -> tuple[int, int, int, bytes]:
    width, height, depth, colour = struct.unpack(">IIBB", data[16:26])
    idat, pos = b"", 8
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        if data[pos + 4:pos + 8] == b"IDAT":
            idat += data[pos + 8:pos + 8 + length]
        pos += 12 + length
    return width, height, colour, zlib.decompress(idat)


def test_the_placeholder_is_one_opaque_colour_at_1024():
    width, height, colour, raw = pixels(placeholder.png())
    assert (width, height, colour) == (1024, 1024, 2)  # colour type 2: RGB, no alpha channel
    row = b"\x00" + bytes(placeholder.COLOUR) * 1024
    assert raw == row * 1024  # every pixel the same: no text, no likeness


def test_each_app_gets_a_single_1024_source_for_its_platform():
    files = placeholder.files()
    images = json.loads(files["AmikaWatch/Assets.xcassets/AppIcon.appiconset/Contents.json"])["images"]
    assert images == [{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "watchos", "size": "1024x1024"}]


def test_the_iphone_set_has_a_dark_and_a_tinted_look():
    """store-ready step 4 (HIG 11): light, then dark and tinted by their luminosity appearance (Xcode 16's format)."""
    images = json.loads(placeholder.files()["AmikaPhone/Assets.xcassets/AppIcon.appiconset/Contents.json"])["images"]
    assert images[0] == {"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}
    looks = {i["appearances"][0]["value"]: i["filename"] for i in images[1:]}
    assert looks == {"dark": "AppIcon-1024-dark.png", "tinted": "AppIcon-1024-tinted.png"}
    assert all(i["appearances"] == [{"appearance": "luminosity", "value": v}] for i, v in zip(images[1:], looks))


def test_the_repo_has_a_valid_icon_in_each_set():
    assert placeholder.main(["--check"]) == 0


WATCH_ICON = "AmikaWatch/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"


def test_check_names_a_broken_icon_and_writing_fixes_it(tmp_path, capsys):
    assert placeholder.main(["--root", str(tmp_path), "--check"]) == 1
    assert placeholder.main(["--root", str(tmp_path)]) == 0
    assert placeholder.main(["--root", str(tmp_path), "--check"]) == 0
    (tmp_path / WATCH_ICON).write_bytes(b"x")
    capsys.readouterr()
    assert placeholder.main(["--root", str(tmp_path), "--check"]) == 1
    assert f"{WATCH_ICON}: not a PNG" in capsys.readouterr().out
    assert placeholder.main(["--root", str(tmp_path)]) == 0
    assert (tmp_path / WATCH_ICON).read_bytes() == placeholder.png()


def test_any_opaque_1024_png_is_accepted_and_never_overwritten(tmp_path):
    # The real art drops in: a different PNG (another colour stands in for it here) passes --check and stays.
    assert placeholder.main(["--root", str(tmp_path)]) == 0
    art = placeholder.png(colour=(0x20, 0x30, 0x40))
    (tmp_path / WATCH_ICON).write_bytes(art)
    assert placeholder.main(["--root", str(tmp_path), "--check"]) == 0
    assert placeholder.main(["--root", str(tmp_path)]) == 0
    assert (tmp_path / WATCH_ICON).read_bytes() == art


def with_trns(data: bytes) -> bytes:
    chunk = struct.pack(">I", 6) + b"tRNS" + b"\x00" * 6
    chunk += struct.pack(">I", zlib.crc32(b"tRNS" + b"\x00" * 6) & 0xFFFFFFFF)
    return data[:33] + chunk + data[33:]  # after the 8-byte signature and the 25-byte IHDR chunk


def test_wrong_size_alpha_or_transparency_is_refused(tmp_path):
    path = tmp_path / "icon.png"
    path.write_bytes(placeholder.png(512))
    assert placeholder.icon_problem(path) == "512x512, not 1024x1024"
    rgba = bytearray(placeholder.png())
    rgba[25] = 6
    path.write_bytes(bytes(rgba))
    assert placeholder.icon_problem(path) == "has an alpha channel"
    path.write_bytes(with_trns(placeholder.png()))
    assert placeholder.icon_problem(path) == "has transparency (tRNS)"
    assert placeholder.icon_problem(tmp_path / "none.png") == "missing"
