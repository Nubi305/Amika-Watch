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
    for target, platform in (("AmikaPhone", "ios"), ("AmikaWatch", "watchos")):
        images = json.loads(files[f"{target}/Assets.xcassets/AppIcon.appiconset/Contents.json"])["images"]
        assert images == [{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": platform,
                           "size": "1024x1024"}]


def test_the_repo_holds_what_the_script_writes():
    assert placeholder.main(["--check"]) == 0


def test_check_names_a_changed_file_and_writing_fixes_it(tmp_path, capsys):
    assert placeholder.main(["--root", str(tmp_path), "--check"]) == 1
    assert placeholder.main(["--root", str(tmp_path)]) == 0
    assert placeholder.main(["--root", str(tmp_path), "--check"]) == 0
    (tmp_path / "AmikaWatch/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png").write_bytes(b"x")
    capsys.readouterr()
    assert placeholder.main(["--root", str(tmp_path), "--check"]) == 1
    assert "AmikaWatch/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" in capsys.readouterr().out
