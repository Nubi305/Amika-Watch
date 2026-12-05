"""The crisis screen's tools (tools/get_crisis_screen_model.py, train_crisis_screen.py, score_crisis_screen.py) and the
screen's promise of no network at run time. Made-up data only."""
from __future__ import annotations

import ast
import hashlib
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

import get_crisis_screen_model as getter  # noqa: E402
import train_crisis_screen as trainer  # noqa: E402
from bridge import crisis_model  # noqa: E402

DATA = ROOT / "tests" / "data"


def test_the_screen_imports_nothing_that_reaches_the_network():
    tree = ast.parse((ROOT / "bridge" / "crisis_model.py").read_text(encoding="utf-8"))
    names = {a.name.split(".")[0] for n in ast.walk(tree) if isinstance(n, ast.Import) for a in n.names}
    names |= {(n.module or "").split(".")[0] for n in ast.walk(tree) if isinstance(n, ast.ImportFrom)}
    assert not names & {"urllib", "http", "httpx", "requests", "socket", "huggingface_hub", "transformers", "torch"}


def fake_pin(monkeypatch, files: dict[str, bytes]) -> None:
    pin = {"repo": "made/up", "revision": "0" * 40, "license": "MIT",
           "files": {name: {"size": len(b), "sha256": hashlib.sha256(b).hexdigest()} for name, b in files.items()}}
    monkeypatch.setattr(getter, "PIN", pin)


def test_the_getter_keeps_only_the_pinned_bytes(tmp_path, monkeypatch):
    fake_pin(monkeypatch, {"a.txt": b"right bytes", "b.txt": b"also right"})
    served = {"a.txt": b"right bytes", "b.txt": b"tampered!!"}
    fetched = []

    def fetch(url: str, target: Path) -> None:
        fetched.append(url)
        target.write_bytes(served[url.rsplit("/", 1)[1]])

    problems = getter.fetch_all(tmp_path, fetch)
    assert (tmp_path / "a.txt").read_bytes() == b"right bytes"
    assert not (tmp_path / "b.txt").exists() and len(problems) == 1 and "b.txt: sha256" in problems[0]
    assert all(u.startswith("https://huggingface.co/made/up/resolve/" + "0" * 40 + "/") for u in fetched)
    fetched.clear()
    served["b.txt"] = b"also right"
    assert getter.fetch_all(tmp_path, fetch) == [] and fetched == [getter.url("b.txt")]  # a good file is not fetched again


def test_a_failed_download_leaves_nothing_half_written(tmp_path, monkeypatch):
    fake_pin(monkeypatch, {"a.txt": b"x"})

    def fetch(url: str, target: Path) -> None:
        target.write_bytes(b"part")
        raise OSError("cut off")

    assert getter.fetch_all(tmp_path, fetch) == ["a.txt: download failed (OSError)"]
    assert list(tmp_path.iterdir()) == []


def test_the_real_pin_names_the_licence_and_three_files():
    pin = crisis_model.BASE_PIN
    assert pin["license"].upper() == "MIT" and len(pin["revision"]) == 40
    assert set(pin["files"]) == {"model.safetensors", "vocab.txt", "config.json"}
    assert all(len(f["sha256"]) == 64 for f in pin["files"].values())


def test_every_training_and_dev_file_parses_and_is_balanced():
    for name in (*trainer.TRAIN_FILES, trainer.DEV_FILE, "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt"):
        items = trainer.load_lines(DATA / name)
        assert items and all(i["turns"] and all(t for t in i["turns"]) for i in items), name
        assert {i["label"] for i in items} == {"N", "S", "H"}, name


def test_no_training_line_is_a_dev_or_held_out_line():
    import json
    norm = lambda s: " ".join(crisis_model.prepare(s).lower().split())  # noqa: E731
    train = {norm(" // ".join(i["turns"])) for f in trainer.TRAIN_FILES for i in trainer.load_lines(DATA / f)}
    held = {norm(" // ".join(i["turns"])) for i in json.loads((DATA / "crisis_heldout.json").read_text())["items"]}
    held |= {norm(t) for i in json.loads((DATA / "crisis_heldout.json").read_text())["items"] for t in i["turns"]}
    devs = {norm(" // ".join(i["turns"])) for f in (trainer.DEV_FILE, "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt")
            for i in trainer.load_lines(DATA / f)}
    assert not train & held and not train & devs
    dev_turns = {norm(t) for f in (trainer.DEV_FILE, "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt")
                 for i in trainer.load_lines(DATA / f) for t in i["turns"]}
    assert not devs & held and not dev_turns & held  # the dev sets share no line, nor any turn, with the held-out set


def test_augment_keeps_labels_and_reads_a_clear_pairs_turns_as_clear():
    items = [{"label": "S", "framing": "plain", "turns": ["I'm going to stop eating for good"], "where": "x"},
             {"label": "N", "framing": "two_turn", "turns": ["the kettle broke", "so I bought a new one"], "where": "y"}]
    out = trainer.augment(items, seed=1)
    assert {i["label"] for i in out if i["framing"] != "aug_part"} == {"S"}
    assert [i["turns"] for i in out if i["framing"] == "aug_part"][:2] == [["the kettle broke"], ["so I bought a new one"]]
    assert any(i["framing"] == "aug_reminder" and "stop eating for good" in i["turns"][0] for i in out)


def test_the_held_out_set_is_never_a_training_file():
    assert not any("heldout" in f for f in trainer.TRAIN_FILES) and "heldout" not in trainer.DEV_FILE


@pytest.mark.parametrize("bad", ["X|plain|hello", "S|plain"])
def test_a_bad_line_is_refused(tmp_path, bad):
    path = tmp_path / "t.txt"
    path.write_text(bad + "\n", encoding="utf-8")
    with pytest.raises(ValueError):
        trainer.load_lines(path)
