"""app_icon_looks.py: the iPhone icon's dark and tinted looks are made from the light icon (store-ready step 4)."""
import io
import shutil
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

import app_icon_looks as looks

ROOT = Path(__file__).resolve().parents[2]


def test_the_repository_looks_match_the_light_icon():
    assert looks.problems(ROOT) == []


@pytest.fixture
def iconset(tmp_path):
    folder = tmp_path / looks.ICONSET
    shutil.copytree(ROOT / looks.ICONSET, folder)
    return tmp_path, folder


def test_a_missing_look_fails_and_writing_makes_it(iconset):
    root, folder = iconset
    (folder / looks.DARK).unlink()
    assert looks.main(["--root", str(root), "--check"]) == 1
    assert looks.main(["--root", str(root)]) == 0
    assert looks.main(["--root", str(root), "--check"]) == 0


def test_a_new_light_icon_without_new_looks_fails(iconset):
    """Turn the fix off: change the light icon and keep the old looks; the check names both."""
    root, folder = iconset
    light = np.asarray(Image.open(folder / looks.LIGHT)).copy()
    light[:, :, 0] = 255 - light[:, :, 0]
    Image.fromarray(light, "RGB").save(folder / looks.LIGHT)
    found = looks.problems(root)
    assert any(looks.DARK in p and "not made from" in p for p in found), found
    assert any(looks.TINTED in p and "not made from" in p for p in found), found


def test_the_looks_keep_the_foreground_and_change_only_what_they_should():
    light_png = (ROOT / looks.ICONSET / looks.LIGHT).read_bytes()
    light = np.asarray(Image.open(io.BytesIO(light_png)).convert("RGB")).astype(int)
    dark, tinted = looks.looks(light_png)
    centre_of_bubble, corner = (600, 600), (1000, 1000)  # inside the bubble, below the heart; the background
    assert abs(dark[centre_of_bubble].astype(int) - light[centre_of_bubble]).max() <= 1  # the bubble is kept
    assert dark[corner].max() < light[corner].max() * 0.3  # the background darkened to about a quarter
    assert tinted[corner].max() == 0  # tinted: black around the shape
    assert tinted[centre_of_bubble].min() > 240 and len(set(tinted[centre_of_bubble])) == 1  # grey, near white
    for image in (dark, tinted):
        assert image.shape == (1024, 1024, 3) and image.dtype == np.uint8  # RGB, no alpha, as the light one
