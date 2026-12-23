"""The made-up art packs the app's tests draw (Shared/HerLookTestPack.swift) must be packs the app takes in.

Linux never compiles that file. Compile 51180570696 lost six tests to one number in it: a clip frame held 48 ticks, where
BodyClip.problem allows 1 to 6, so the manifest was refused, no whole body was taken in and nothing of the pack was drawn.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACK = (ROOT / "Shared/HerLookTestPack.swift").read_text()
CLIP = (ROOT / "AmikaCore/Sources/AmikaCore/BodyClip.swift").read_text()


def holds(text: str) -> list[int]:
    return [int(n) for n in re.findall(r'"hold":\s*(\d+)', text)]


def allowed() -> tuple[int, int]:
    found = re.search(r"\((\d+)\.\.\.(\d+)\)\.contains\(f\.hold\)", CLIP)
    assert found, "BodyClip.problem no longer bounds a frame's hold where this test reads it"
    return int(found.group(1)), int(found.group(2))


def test_every_made_up_frame_holds_what_a_pack_may():
    low, high = allowed()
    found = holds(PACK)
    assert found, "no frame found: has the made-up pack's text moved?"
    assert all(low <= n <= high for n in found), found


def test_the_check_bites_on_the_number_that_was_refused():
    low, high = allowed()
    assert not all(low <= n <= high for n in holds(PACK.replace('"hold": 6', '"hold": 48')))
