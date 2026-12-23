"""The made-up pack of the art-pack proof (art/proofpack.py): it is a valid amika-alive/1 set for all 8 targets by the
art tools' own validator, its states have the colours the UI tests look for, and the UI tests' copy of those colours
(Amika*UITests/ArtProofCheck.swift) is the same. Nothing here is an image of anyone: flat rectangles drawn in code."""
import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
import proofpack  # noqa: E402

REPO = Path(__file__).resolve().parent.parent


@pytest.fixture(scope="module")
def pack(tmp_path_factory) -> Path:
    out = tmp_path_factory.mktemp("proofpack")
    proofpack.write_pack(out)
    return out


def test_all_targets_are_valid_by_the_art_tools_validator(pack):
    assert proofpack.TARGETS == alive.TARGETS
    for target in alive.TARGETS:
        folder = pack / "layers" / target
        manifest = json.loads((folder / "manifest.json").read_text())
        assert alive.validate_manifest(manifest, folder) == []
        assert manifest["schema"] == "amika-alive/1" and manifest["target"] == target
        on_disk = sum(f.stat().st_size for f in folder.glob("*.png"))
        assert manifest["bytes_total"] == on_disk
        if target.startswith("watch"):
            assert on_disk < 200_000


def test_the_cli_writes_the_same_pack(tmp_path):
    done = subprocess.run([sys.executable, str(REPO / "art" / "proofpack.py"), str(tmp_path)], capture_output=True, text=True)
    assert done.returncode == 0 and done.stdout.startswith("ok 8 targets")
    assert sorted(p.name for p in (tmp_path / "layers").iterdir()) == sorted(alive.TARGETS)
    assert subprocess.run([sys.executable, str(REPO / "art" / "proofpack.py")], capture_output=True).returncode == 2


def _share(image: np.ndarray, colour) -> float:
    return float(np.all(image[:, :, :3] == np.array(colour), axis=2).mean())


@pytest.mark.parametrize("target", ["phone", "watch-40"])
def test_every_state_shows_its_own_colour_and_no_other(pack, target):
    """What the runtime composites (alive.render_state) for each state: the UI tests' thresholds hold."""
    folder = pack / "layers" / target
    for eyes in proofpack.EYES:
        for mouth in proofpack.MOUTHS:
            frame = alive.render_state(folder, {"eyes": eyes, "mouth": mouth})
            assert _share(frame, proofpack.HEAD) >= 0.5
            for state, colour in proofpack.EYES.items():
                assert (_share(frame, colour) >= 0.01) == (state == eyes), (eyes, mouth, state)
            for state, colour in proofpack.MOUTHS.items():
                if state == "closed":
                    continue
                assert (_share(frame, colour) >= 0.008) == (state == mouth), (eyes, mouth, state)


def test_a_blink_changes_pixels_only_inside_the_blink_judges_eye_region(pack):
    """AliveBlinkCheck.eyes (x 0.24-0.76, y 0.44-0.76): the UI tests' judge works on this art."""
    folder = pack / "layers" / "phone"
    a = alive.render_state(folder, {"eyes": "open", "mouth": "closed"})
    b = alive.render_state(folder, {"eyes": "closed", "mouth": "closed"})
    ys, xs = np.nonzero(np.any(a != b, axis=2))
    side = a.shape[0]
    assert len(xs) > 0
    assert xs.min() >= 0.24 * side and xs.max() <= 0.76 * side
    assert ys.min() >= 0.44 * side and ys.max() <= 0.76 * side


def test_colours_are_far_apart_and_far_from_her_accents(pack):
    colours = {"head": proofpack.HEAD, **{f"eyes.{k}": v for k, v in proofpack.EYES.items()},
               **{f"mouth.{k}": v for k, v in proofpack.MOUTHS.items()}}
    names = list(colours)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            assert max(abs(x - y) for x, y in zip(colours[a], colours[b])) > 2 * 36 + 20, (a, b)
    # Her accents (AmikaCore PetPalette, the placeholder's glow): none is within the UI tests' tolerance.
    text = (REPO / "AmikaCore/Sources/AmikaCore/Pet.swift").read_text(encoding="utf-8")
    body = text[text.index("public enum PetPalette"):]
    hexes = {int(h, 16) for h in re.findall(r'"#([0-9A-Fa-f]{6})"', body[:body.index("\n}")])}
    assert hexes, "PetPalette not found"
    for value in hexes:
        rgb = (value >> 16, (value >> 8) & 255, value & 255)
        for name, colour in colours.items():
            if name == "mouth.closed":
                continue  # a dark bar; the UI tests do not look for it
            assert max(abs(x - y) for x, y in zip(rgb, colour)) > 36, (hex(value), name)


def test_the_ui_tests_hold_the_same_colours_in_both_targets():
    phone = (REPO / "AmikaPhoneUITests/ArtProofCheck.swift").read_text(encoding="utf-8")
    watch = (REPO / "AmikaWatchUITests/ArtProofCheck.swift").read_text(encoding="utf-8")
    assert phone == watch
    assert phone == (REPO / "AmikaMacUITests/ArtProofCheck.swift").read_text(encoding="utf-8")

    def block(name: str) -> dict:
        body = re.search(rf"static let {name} = \[(.*?)\n    \]", phone, re.S).group(1)
        return {k: (int(r), int(g), int(b)) for k, r, g, b in re.findall(r'"(\w+)": \((\d+), (\d+), (\d+)\)', body)}

    head = tuple(int(v) for v in re.search(r"static let head = \((\d+), (\d+), (\d+)\)", phone).groups())
    assert head == proofpack.HEAD
    assert block("eyeColours") == proofpack.EYES
    assert block("mouthColours") == {k: v for k, v in proofpack.MOUTHS.items() if k != "closed"}
    assert int(re.search(r"static let tolerance = (\d+)", phone).group(1)) == 36


@pytest.fixture(scope="module")
def feeling_pack(tmp_path_factory) -> Path:
    out = tmp_path_factory.mktemp("feelings")
    proofpack.write_pack(out, feelings=True)
    return out


def test_the_feelings_are_the_art_tools_own_and_the_pack_is_valid(feeling_pack):
    assert proofpack.FEELINGS == alive.FEELINGS and set(proofpack.FEELING_COLOURS) == set(alive.FEELINGS)
    for target in alive.TARGETS:
        folder = feeling_pack / "layers" / target
        manifest = json.loads((folder / "manifest.json").read_text())
        assert alive.validate_manifest(manifest, folder) == []
        assert manifest["feelings"] == alive.FEELINGS == alive.feelings_of(manifest["layers"])


@pytest.mark.parametrize("target", ["phone", "watch-40"])
def test_each_feeling_is_told_from_every_other_in_a_still(feeling_pack, target):
    folder = feeling_pack / "layers" / target
    for name, row in proofpack.FEELINGS.items():
        still = alive.render_state(folder, row)
        for other, colour in proofpack.FEELING_COLOURS.items():
            assert (_share(still, colour) >= 0.008) == (other == name), (name, other)


def test_a_feeling_that_names_what_is_not_there_is_reported(feeling_pack):
    folder = feeling_pack / "layers" / "phone"
    manifest = json.loads((folder / "manifest.json").read_text())
    manifest["feelings"]["laugh"]["mouth"] = "laughing"
    manifest["feelings"]["bored"] = {}
    found = alive.validate_manifest(manifest)
    assert "feeling laugh: mouth='laughing' is not in the manifest" in found
    assert "unknown feeling 'bored'" in found and "feeling bored: needs a state for at least one layer" in found


def test_a_pack_like_version_12_gets_the_one_feeling_it_draws():
    states = {"eyes": alive.EYE_STATES, "mouth": alive.MOUTH_STATES, "brows": alive.BROW_STATES, "blush": alive.BLUSH_STATES}
    layers = {layer: {"states": {s: {} for s in names}} for layer, names in states.items()}
    assert alive.feelings_of(layers) == {"sad": {"brows": "sad", "mouth": "frown"}}


def test_the_swift_tests_read_the_manifest_this_writes(feeling_pack):
    kept = REPO / "AmikaCore/Tests/AmikaCoreTests/Fixtures/alive/proof-feelings.json"
    assert json.loads(kept.read_text()) == json.loads((feeling_pack / "layers/phone/manifest.json").read_text())
