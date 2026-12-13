"""bridge/meaning_model.py and tools/export_meaning_factors.py (phone-meaning brief, docs/MEANING.md). All text is made
up (D-32). The real-file tests need the pinned base files (tools/get_crisis_screen_model.py) and are skipped without."""
from __future__ import annotations

import ast
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

import export_crisis_screen as screen_exporter  # noqa: E402
import export_meaning_factors as exporter  # noqa: E402
from bridge import crisis_model, meaning_model  # noqa: E402

FIXTURES = exporter.CORE_FIXTURES
TINY_SCREEN = FIXTURES / "crisis_screen" / "tiny.bin"
TINY_FACTORS = FIXTURES / "meaning" / "tiny_factors.bin"
SWIFT = ROOT.parent / "AmikaCore" / "Sources" / "AmikaCore" / "MeaningEncoder.swift"
BASE = crisis_model.base_dir(None)
HAS_BASE = (BASE / "model.safetensors").is_file()


def test_the_meaning_model_imports_nothing_that_reaches_the_network():
    tree = ast.parse((ROOT / "bridge" / "meaning_model.py").read_text(encoding="utf-8"))
    names = {a.name.split(".")[0] for n in ast.walk(tree) if isinstance(n, ast.Import) for a in n.names}
    names |= {n.module.split(".")[0] for n in ast.walk(tree) if isinstance(n, ast.ImportFrom) and n.module}
    assert names <= {"__future__", "json", "struct", "dataclasses", "pathlib", "typing", "numpy", "bridge"}


def test_the_shipped_file_is_deterministic_small_and_amikacores_pin():
    data = exporter.shipped()
    assert data == exporter.shipped()
    assert len(data) <= 3_000_000
    header, tensors = meaning_model.read_container(data, meaning_model.FACTORS_MAGIC)
    assert header["adapter_sha256"] == crisis_model.ADAPTER_SHA256 and header["rank"] == 16 and header["scale"] == 2.0
    assert len([n for n in tensors if n.endswith(".A")]) == 72  # 6 matrices in each of 12 layers
    assert sum(t.nbytes for t in tensors.values()) == 2_654_208
    swift = SWIFT.read_text(encoding="utf-8")
    assert f'static let sha256 = "{hashlib.sha256(data).hexdigest()}"' in swift
    assert f"static let byteCount = {len(data):_}" in swift
    assert f'static let fileName = "{exporter.file_name(crisis_model.ADAPTER_SHA256)}"' in swift


def test_b_holds_minus_scale_b_exactly():
    adapter = dict(np.load(crisis_model.ADAPTER_PATH))
    tensors = dict(exporter.factor_tensors(adapter))
    for key in (k for k in adapter if k.endswith(".B")):
        assert np.array_equal(tensors[key].astype(np.float64), -2.0 * adapter[key].astype(np.float64))
        assert np.array_equal(tensors[key[:-2] + ".A"], adapter[key[:-2] + ".A"])


def test_a_scale_that_is_not_a_power_of_two_is_refused():
    adapter = {"scale": np.array(3.0, np.float32), "x.A": np.ones((2, 4), np.float16), "x.B": np.ones((4, 2), np.float16)}
    with pytest.raises(ValueError, match="power of two"):
        exporter.factor_tensors(adapter)


def test_amikacores_made_up_factors_and_vectors_are_the_tools_own(tmp_path):
    exporter.tiny(tmp_path, TINY_SCREEN)
    assert (tmp_path / "tiny_factors.bin").read_bytes() == TINY_FACTORS.read_bytes()
    mine = json.loads((tmp_path / "tiny_vectors.json").read_text(encoding="utf-8"))
    kept = json.loads((FIXTURES / "meaning" / "tiny_vectors.json").read_text(encoding="utf-8"))
    assert [t["text"] for t in mine["texts"]] == [t["text"] for t in kept["texts"]]
    a = np.array([t["vector"] for t in mine["texts"]])
    b = np.array([t["vector"] for t in kept["texts"]])
    assert (a * b).sum(1).min() >= 0.99999


def test_the_parity_texts_cover_the_briefs_cases():
    texts = exporter.parity_texts()
    assert len(texts) >= 200 and len(set(texts)) == len(texts)
    model = meaning_model.MeaningModel.recovered(TINY_SCREEN, TINY_FACTORS)
    windows = [len(model.windows(t)) for t in texts]
    assert "" in texts and max(windows) == crisis_model.MAX_WINDOWS and 2 in windows
    assert any("’" in t for t in texts) and any("\u0000" in t for t in texts)
    assert any(any(0x1F300 <= ord(c) <= 0x1FAFF for c in t) for t in texts)
    assert any(any(0x0400 <= ord(c) <= 0x04FF for c in t) for t in texts)


def test_vectors_are_unit_length_and_a_long_text_is_the_mean_of_its_windows():
    model = meaning_model.MeaningModel.recovered(TINY_SCREEN, TINY_FACTORS)
    texts = ["", "x", "the cafe at home", " ".join(["the cafe remind me at home"] * 60)]
    vs = model.vectors(texts)
    assert np.allclose(np.linalg.norm(vs, axis=1), 1, atol=1e-6)
    windows = model.windows(texts[3])
    assert 1 < len(windows) <= crisis_model.MAX_WINDOWS
    mean = model.encoder(windows).mean(0)
    assert np.allclose(vs[3], mean / np.linalg.norm(mean), atol=1e-6)
    # One text alone reads as it does in a batch.
    assert np.allclose(model.vector(texts[2]), vs[2], atol=1e-6)


def test_the_factors_are_refused_for_another_adapter(tmp_path):
    header, tensors = meaning_model.read_container(TINY_FACTORS.read_bytes(), meaning_model.FACTORS_MAGIC)
    other = exporter.serialize({**{k: v for k, v in header.items() if k != "tensors"}, "adapter_sha256": "3ad3fbaa"},
                               [(t["name"], tensors[t["name"]]) for t in header["tensors"]])
    (tmp_path / "f.bin").write_bytes(other)
    with pytest.raises(ValueError, match="another adapter"):
        meaning_model.MeaningModel.recovered(TINY_SCREEN, tmp_path / "f.bin")
    with pytest.raises(ValueError):
        meaning_model.read_container(TINY_SCREEN.read_bytes(), meaning_model.FACTORS_MAGIC)


def test_rank_is_closest_first_with_ties_by_key_a_floor_and_a_skip():
    rows = np.array([[0, 1], [1, 0], [1, 0], [0.6, 0.8]], np.float32)
    keys = ["c", "b", "a", "d"]
    assert meaning_model.rank(np.array([1, 0], np.float32), rows, keys, 10) == [
        ("a", 1.0), ("b", 1.0), ("d", pytest.approx(0.6)), ("c", 0.0)]
    assert [k for k, _ in meaning_model.rank(np.array([1, 0], np.float32), rows, keys, 2, skip="a")] == ["b", "d"]
    assert [k for k, _ in meaning_model.rank(np.array([1, 0], np.float32), rows, keys, 9, floor=0.65)] == ["a", "b"]
    assert meaning_model.rank(np.array([1, 0], np.float32), rows[:0], [], 3) == []


@pytest.mark.skipif(not HAS_BASE, reason="not measured: the base files are not here (tools/get_crisis_screen_model.py)")
def test_the_phones_files_give_the_base_back(tmp_path):
    screen = tmp_path / "screen.bin"
    screen.write_bytes(screen_exporter.serialize(*screen_exporter.build(
        BASE, crisis_model.ADAPTER_PATH, "fp16", crisis_model.ROUTE_PATH, crisis_model.CLOSER_PATH)))
    factors = tmp_path / "factors.bin"
    factors.write_bytes(exporter.shipped())
    texts = exporter.parity_texts()
    recovered = meaning_model.MeaningModel.recovered(screen, factors).vectors(texts)
    base = meaning_model.MeaningModel.base(BASE).vectors(texts)
    assert (recovered * base).sum(1).min() >= 0.9999
    # The shipped adapter left in (what the screen's file holds) is not the base: the factors are needed.
    merged = crisis_model.Encoder(crisis_model.read_safetensors(BASE / "model.safetensors"),
                                  json.loads((BASE / "config.json").read_text(encoding="utf-8")),
                                  crisis_model.lora_deltas(dict(np.load(crisis_model.ADAPTER_PATH))))
    bent = meaning_model.MeaningModel(meaning_model.MeaningModel.base(BASE).tokenizer, merged).vectors(texts[:40])
    assert (bent * base[:40]).sum(1).min() < 0.99
