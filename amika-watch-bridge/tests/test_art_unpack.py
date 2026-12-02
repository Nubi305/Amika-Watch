"""art_unpack.py: the private art pack is unpacked as an untrusted zip (setup-mac.sh --art-pack). Made-up bytes only:
no picture of anyone is in these tests (D-009)."""
import io
import json
import os
import stat
import subprocess
import sys
import zipfile
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import art_unpack  # noqa: E402
from art_unpack import Refused, unpack  # noqa: E402

PNG = art_unpack.PNG_MAGIC + b"made-up"
MANIFEST = json.dumps({"schema": "amika-alive/1", "target": "phone"})


def make(path, entries, links=()):
    with zipfile.ZipFile(path, "w") as z:
        for name, data in entries:
            z.writestr(name, data)
        for name, target in links:
            info = zipfile.ZipInfo(name)
            info.external_attr = (stat.S_IFLNK | 0o777) << 16
            z.writestr(info, target)
    return path


def good(prefix="pack/"):
    return [(f"{prefix}layers/phone/manifest.json", MANIFEST), (f"{prefix}layers/phone/base.png", PNG),
            (f"{prefix}layers/phone/eyes_open.png", PNG), ("README.md", "x"), ("notes.txt", "x")]


@pytest.mark.parametrize("prefix", ["pack/", "", "anything/"])
def test_takes_only_the_packs_own_files_with_or_without_a_folder_around_them(tmp_path, prefix):
    dest = tmp_path / "Application Support" / "art"
    assert unpack(make(tmp_path / "p.zip", good(prefix)), dest) == (1, 3, 2)
    assert sorted(p.relative_to(dest).as_posix() for p in dest.rglob("*") if p.is_file()) == [
        "layers/phone/base.png", "layers/phone/eyes_open.png", "layers/phone/manifest.json"]
    assert stat.S_IMODE(dest.stat().st_mode) == 0o700
    assert all(stat.S_IMODE(p.stat().st_mode) == (0o700 if p.is_dir() else 0o600) for p in dest.rglob("*"))
    assert [p.name for p in tmp_path.joinpath("Application Support").iterdir()] == ["art"]  # no .new/.old left


def test_the_bridge_serves_what_was_unpacked(tmp_path):
    from bridge import art_pack

    manifest = json.dumps({"schema": "amika-alive/1", "target": "phone", "method": "layers", "base": "base.png",
                           "layers": {"eyes": {"states": {"open": {"file": "eyes_open.png"}}}}})
    entries = [(n, manifest if n.endswith(".json") else d) for n, d in good()]
    unpack(make(tmp_path / "p.zip", entries), tmp_path / "art")
    art_pack.clear_cache()
    assert list(art_pack.scan(tmp_path / "art")) == ["phone"]


@pytest.mark.parametrize("entries, links, why", [
    ([("/abs/x.png", PNG)], (), "absolute"),
    ([("C:/x.png", PNG)], (), "absolute"),
    ([("pack/layers/phone/../../../x.png", PNG)], (), "'..'"),
    ([("pack\\layers\\phone\\x.png", PNG)], (), "odd path"),
    ([], [("pack/layers/phone/sneaky.png", "/etc/passwd")], "symbolic link"),
    ([("pack/layers/phone/bad.png", b"GIF89a")], (), "not a PNG"),
    ([("pack/layers/watch-41/manifest.json", "{not json")], (), ".json"),
    ([(f"junk/{i}.md", "x") for i in range(300)], (), "more than 300"),
    ([("big.md", b"0" * (50 * 1024 * 1024 + 1))], (), "larger than 50 MB"),
])
def test_an_unsafe_pack_is_refused_whole_and_nothing_is_written(tmp_path, entries, links, why):
    dest = tmp_path / "art"
    unpack(make(tmp_path / "ok.zip", good()), dest)
    before = sorted((p.as_posix(), p.stat().st_ino) for p in tmp_path.rglob("*") if p.name != "bad.zip")
    with pytest.raises(Refused, match=why) as refused:
        unpack(make(tmp_path / "bad.zip", good() + entries, links), dest)
    for name in ("x.png", "sneaky", "bad.png", "passwd", "big.md"):
        assert name not in str(refused.value)  # never a name from the pack
    assert sorted((p.as_posix(), p.stat().st_ino) for p in tmp_path.rglob("*") if p.name != "bad.zip") == before


def test_other_kinds_of_file_and_unknown_sizes_stay_in_the_zip(tmp_path):
    extra = [("pack/layers/phone/run.sh", "#!/bin/sh"), ("pack/layers/phone/Base.PNG", PNG), ("pack/layers/tv/base.png", PNG),
             ("pack/layers/phone/deeper/base.png", PNG), ("pack/layers/watch-45/base.png", PNG)]  # a size with no manifest
    dest = tmp_path / "art"
    assert unpack(make(tmp_path / "p.zip", good() + extra), dest) == (1, 3, 7)
    assert len([p for p in dest.rglob("*") if p.is_file()]) == 3 and not (dest / "layers" / "watch-45").exists()


def test_not_a_pack_and_not_a_zip(tmp_path):
    with pytest.raises(Refused, match="not Amika's art pack"):
        unpack(make(tmp_path / "p.zip", [("a/b.md", "x")]), tmp_path / "art")
    (tmp_path / "junk.zip").write_bytes(b"nope")
    with pytest.raises(Refused, match="not a zip"):
        unpack(tmp_path / "junk.zip", tmp_path / "art")
    with pytest.raises(Refused, match="not a zip"):
        unpack(tmp_path / "missing.zip", tmp_path / "art")
    assert not (tmp_path / "art").exists()


def test_a_duplicate_name_is_refused(tmp_path):
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w") as z, pytest.warns(UserWarning):
        for name, data in good() + [("pack/layers/phone/base.png", PNG)]:
            z.writestr(name, data)
    (tmp_path / "p.zip").write_bytes(buffer.getvalue())
    with pytest.raises(Refused, match="repeats"):
        unpack(tmp_path / "p.zip", tmp_path / "art")


def test_a_new_pack_replaces_the_old_one_whole_and_a_link_in_its_place_is_refused(tmp_path):
    dest = tmp_path / "art"
    unpack(make(tmp_path / "a.zip", good()), dest)
    two = [(n.replace("phone", "watch-41"), d) for n, d in good()]
    unpack(make(tmp_path / "b.zip", two), dest)
    assert [p.name for p in (dest / "layers").iterdir()] == ["watch-41"]
    elsewhere = tmp_path / "elsewhere"
    elsewhere.mkdir()
    link = tmp_path / "linked"
    os.symlink(elsewhere, link)
    with pytest.raises(Refused, match="not a plain folder"):
        unpack(tmp_path / "a.zip", link)
    assert list(elsewhere.iterdir()) == []


def test_command_line_prints_counts_only(tmp_path):
    script = Path(art_unpack.__file__)
    ok = subprocess.run([sys.executable, "-I", str(script), str(make(tmp_path / "p.zip", good())), str(tmp_path / "art")],
                        capture_output=True, text=True)
    assert (ok.returncode, ok.stdout, ok.stderr) == (0, "ok 1 3 2\n", "")
    bad = subprocess.run([sys.executable, "-I", str(script), str(make(tmp_path / "b.zip", [("/x.png", PNG)])), str(tmp_path / "art")],
                         capture_output=True, text=True)
    assert bad.returncode == 1 and bad.stdout.startswith("refused: entry 1") and bad.stderr == ""
