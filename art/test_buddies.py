"""art/buddies.py: the buddies' art, converted for each bundle, held to its sources and to its 6 MB budget.

Synthetic sources in a temporary folder for the converter's behaviour; the repository's own BuddyArt is checked
against the repository's own ArtSource/buddies at the end.
"""
import json
import sys
from pathlib import Path

import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import buddies  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]


def picture(path: Path, colour=(250, 220, 230), size=512):
    path.parent.mkdir(parents=True, exist_ok=True)
    image = Image.new("RGB", (size, size), (245, 236, 217))
    for x in range(size // 4, 3 * size // 4):
        for y in range(size // 4, 3 * size // 4, 4):
            image.putpixel((x, y), colour)
    image.save(path)


@pytest.fixture
def tree(tmp_path):
    src, out = tmp_path / "src", tmp_path / "out"
    picture(src / "fox" / "neutral.png")
    picture(src / "fox" / "happy.png", (240, 160, 90))
    picture(src / "seal" / "neutral.png", (180, 210, 240))
    return src, out


def test_every_source_becomes_one_webp_per_bundle_at_its_size(tree):
    src, out = tree
    done = buddies.build(src, out)
    assert sorted(done) == ["converted fox/happy", "converted fox/neutral", "converted seal/neutral"]
    for bundle, px in buddies.BUNDLES.items():
        for name in ("fox_neutral", "fox_happy", "seal_neutral"):
            path = out / bundle / "Buddies" / f"{name}.webp"
            with Image.open(path) as image:
                assert image.format == "WEBP" and image.size == (px, px)
    assert buddies.check(src, out) == []


def test_only_what_changed_is_converted_again(tree):
    src, out = tree
    buddies.build(src, out)
    assert buddies.build(src, out) == []
    picture(src / "fox" / "happy.png", (10, 200, 10))
    assert buddies.check(src, out) == ["fox/happy: not converted since its source changed: run python3 art/buddies.py"]
    assert buddies.build(src, out) == ["converted fox/happy"]
    assert buddies.check(src, out) == []


def test_a_new_mood_the_lead_draws_is_picked_up(tree):
    src, out = tree
    buddies.build(src, out)
    picture(src / "seal" / "blink.png", (90, 90, 90))
    assert any("seal/blink" in p for p in buddies.check(src, out))
    assert buddies.build(src, out) == ["converted seal/blink"]
    assert (out / "watch" / "Buddies" / "seal_blink.webp").exists()


def test_a_removed_source_removes_its_outputs_and_an_extra_file_is_a_problem(tree):
    src, out = tree
    buddies.build(src, out)
    (src / "fox" / "happy.png").unlink()
    assert "fox/happy: in the manifest with no source" in buddies.check(src, out)
    done = buddies.build(src, out)
    assert len([d for d in done if d.startswith("removed")]) == len(buddies.BUNDLES)
    (out / "phone" / "Buddies" / "stray.png").write_bytes(b"x")
    assert buddies.check(src, out) == ["phone/Buddies/stray.png: no source for it"]


def test_a_missing_or_edited_output_is_found(tree):
    src, out = tree
    buddies.build(src, out)
    (out / "watch" / "Buddies" / "fox_neutral.webp").unlink()
    (out / "phone" / "Buddies" / "seal_neutral.webp").write_bytes(b"not it")
    found = buddies.check(src, out)
    assert "watch/Buddies/fox_neutral.webp is missing: run python3 art/buddies.py" in found
    assert "phone/Buddies/seal_neutral.webp is not the file the manifest records" in found


def test_unknown_moods_wrong_sizes_and_a_buddy_without_neutral_are_refused(tmp_path):
    picture(tmp_path / "a" / "neutral.png")
    picture(tmp_path / "a" / "grumpy.png")
    with pytest.raises(ValueError, match="not a mood the app knows"):
        buddies.sources(tmp_path)
    (tmp_path / "a" / "grumpy.png").unlink()
    picture(tmp_path / "b" / "happy.png")
    with pytest.raises(ValueError, match="no neutral.png"):
        buddies.sources(tmp_path)
    picture(tmp_path / "c" / "neutral.png", size=300)
    with pytest.raises(ValueError, match="not 512 x 512"):
        buddies.encode(tmp_path / "c" / "neutral.png", 96)


def test_over_the_budget_is_a_problem(tree, monkeypatch):
    src, out = tree
    buddies.build(src, out)
    monkeypatch.setattr(buddies, "BUDGET_BYTES", 100)
    assert any("over the 0 MB budget" in p for p in buddies.check(src, out))


def test_projection_costs_each_undrawn_mood_as_the_largest_drawn_one():
    manifest = {"buddies": {"fox": {"neutral": {"bytes": {"phone": 10, "watch": 2}},
                                    "happy": {"bytes": {"phone": 20, "watch": 4}}}}}
    assert buddies.projected_bytes(manifest) == 12 + 24 + (len(buddies.MOODS) - 2) * 24


def test_the_repositorys_buddies_are_converted_and_within_budget_even_with_every_mood_drawn():
    assert buddies.check() == []
    manifest = json.loads((ROOT / "BuddyArt" / "manifest.json").read_text())
    assert sorted(manifest["buddies"]) == sorted(p.name for p in (ROOT / "ArtSource" / "buddies").iterdir() if p.is_dir())
    assert buddies.projected_bytes(manifest) < buddies.BUDGET_BYTES


def test_her_private_art_never_goes_through_here():
    """D-009: only the buddies are in the repository; the converter reads ArtSource/buddies and nothing else."""
    assert buddies.SOURCES == ROOT / "ArtSource" / "buddies"
    names = [p.name for p in (ROOT / "BuddyArt").rglob("*") if p.is_file()]
    assert all(n == "manifest.json" or n.endswith(".webp") for n in names)
    assert not any("amika" in n.lower() for n in names)
