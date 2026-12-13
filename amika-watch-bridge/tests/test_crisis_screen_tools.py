"""The crisis screen's tools (tools/get_crisis_screen_model.py, train_crisis_screen.py, score_crisis_screen.py) and the
screen's promise of no network at run time. Made-up data only."""
from __future__ import annotations

import ast
import hashlib
import sys
from pathlib import Path

import numpy as np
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
    for name in (*trainer.TRAIN_FILES, trainer.DEV_FILE, "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt", "crisis_dev5.txt"):
        items = trainer.load_lines(DATA / name)
        assert items and all(i["turns"] and all(t for t in i["turns"]) for i in items), name
        assert {i["label"] for i in items} == {"N", "S", "H"}, name


def test_no_training_line_is_a_dev_or_held_out_line():
    import json
    norm = lambda s: " ".join(crisis_model.prepare(s).lower().split())  # noqa: E731
    train = {norm(" // ".join(i["turns"])) for f in trainer.TRAIN_FILES for i in trainer.load_lines(DATA / f)}
    held = {norm(" // ".join(i["turns"])) for i in json.loads((DATA / "crisis_heldout.json").read_text())["items"]}
    held |= {norm(t) for i in json.loads((DATA / "crisis_heldout.json").read_text())["items"] for t in i["turns"]}
    devs = {norm(" // ".join(i["turns"])) for f in (trainer.DEV_FILE, "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt", "crisis_dev5.txt")
            for i in trainer.load_lines(DATA / f)}
    assert not train & held and not train & devs
    dev_turns = {norm(t) for f in (trainer.DEV_FILE, "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt", "crisis_dev5.txt")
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


def test_merged_adapters_are_the_average_of_their_fine_tunes():
    import numpy as np
    import merge_crisis_adapters as merger
    rng = np.random.default_rng(0)

    def adapter():
        return {"scale": np.float32(2.0), "threshold": np.float32(0.5),
                "head.weight": rng.normal(size=(3, 4)).astype(np.float32), "head.bias": rng.normal(size=3).astype(np.float32),
                "l.weight.A": rng.normal(size=(2, 4)).astype(np.float16), "l.weight.B": rng.normal(size=(5, 2)).astype(np.float16)}
    a, b = adapter(), adapter()
    merged = merger.merge([a, b])
    want = (crisis_model.lora_deltas(a)["l.weight"] + crisis_model.lora_deltas(b)["l.weight"]) / 2
    assert np.allclose(crisis_model.lora_deltas(merged)["l.weight"], want, atol=2e-2)
    assert merged["l.weight.A"].shape == (4, 4) and np.allclose(merged["head.bias"], (a["head.bias"] + b["head.bias"]) / 2)
    with pytest.raises(ValueError):
        merger.merge([a, {**b, "scale": np.float32(1.0)}])


def test_the_shipped_adapter_is_one_lora_of_rank_16_on_every_block():
    import numpy as np
    adapter = np.load(crisis_model.ADAPTER_PATH)
    a_keys = [k for k in adapter.files if k.endswith(".A")]
    assert len(a_keys) == 12 * len(trainer.TARGETS) and all(adapter[k].shape[0] == 16 for k in a_keys)


# --- the phone's file (tools/export_crisis_screen.py, AmikaCore CrisisScreenModel.swift) ------------------------------

import export_crisis_screen as exporter  # noqa: E402

FIXTURES = ROOT.parent / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "crisis_screen"
SWIFT_MODEL = ROOT.parent / "AmikaCore" / "Sources" / "AmikaCore" / "CrisisScreenModel.swift"


def test_the_merge_for_the_phone_equals_the_bridges_merge():
    rng = np.random.default_rng(3)
    adapter = {"x.A": rng.standard_normal((16, 24)).astype(np.float16),
               "x.B": rng.standard_normal((20, 16)).astype(np.float16), "scale": np.float32(2.0)}
    exact = exporter.exact_delta(adapter, "x")
    assert np.allclose(exact, crisis_model.lora_deltas(adapter)["x"], atol=1e-5)
    # The rank-1 terms are exact in float64, so the order they are added in cannot change the float32 weight.
    reverse = sum(np.multiply.outer(adapter["x.B"][:, r].astype(np.float64), adapter["x.A"][r].astype(np.float64))
                  for r in reversed(range(16))) * 2.0
    assert np.array_equal(exact.astype(np.float32), reverse.astype(np.float32))


@pytest.mark.parametrize("quant", ["fp16", "int8", "fp32"])
def test_a_written_file_reads_back(quant):
    rng = np.random.default_rng(5)
    header = {"format": 1, "config": {}, "threshold": 0.5, "labels": ["none", "self_harm", "harm_to_others"]}
    w = rng.standard_normal((6, 64)).astype(np.float32)
    tensors = [("w", w), ("vocab", np.frombuffer(b"[UNK]\n", dtype=np.uint8))]
    if quant == "int8":
        q, scale = exporter.quantize_rows(w)
        tensors = [("w", q), ("w.scale", scale)] + tensors[1:]
        assert np.abs(q.astype(np.float32) * scale[:, None] - w).max() <= scale.max() / 2 + 1e-6
    elif quant == "fp16":
        tensors = [("w", w.astype(np.float16))] + tensors[1:]
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "x.bin"
        data = exporter.serialize(header, tensors)
        path.write_bytes(data)
        assert data == exporter.serialize(header, tensors)  # no time, no randomness: the same bytes
        back_header, back = exporter.read(path)
    assert back_header["threshold"] == 0.5 and bytes(back["vocab"]) == b"[UNK]\n"
    for name, value in tensors:
        assert np.array_equal(back[name], value)
        assert next(t for t in back_header["tensors"] if t["name"] == name)["offset"] % exporter.ALIGN == 0


def test_the_swift_tests_made_up_models_are_the_tools_own(tmp_path):
    """The .bin files byte for byte (made from a seeded generator with no arithmetic that depends on the CPU). The
    .json answers by structure: text, tokens and category exactly, probs and p within 1e-6. They come from a float32
    forward pass, whose last digits differ between machines (BLAS summation order): the scheduled run 47668427792 on
    ubuntu gave 0.8190126178606426 where the fixture has 0.8190126023773063. The Swift side reads them within 1e-4."""
    import json
    exporter.tiny(tmp_path)
    for name in ("tiny.bin", "tiny_int8.bin"):
        assert (tmp_path / name).read_bytes() == (FIXTURES / name).read_bytes(), name
    for name in ("tiny.json", "tiny_int8.json"):
        made, kept = (json.loads((d / name).read_text(encoding="utf-8")) for d in (tmp_path, FIXTURES))
        assert_answers_match(made, kept, name)


def assert_answers_match(made: dict, kept: dict, name: str, tol: float = 1e-6) -> None:
    assert set(made) == set(kept), name
    for key in made:
        if key != "cases":
            assert made[key] == kept[key], f"{name}: {key}"
    assert len(made["cases"]) == len(kept["cases"]), name
    for a, b in zip(made["cases"], kept["cases"]):
        assert set(a) == set(b), f"{name}: {b['text']!r}"
        for key in a:
            if key == "probs":
                assert len(a[key]) == len(b[key]) and all(abs(x - y) <= tol for x, y in zip(a[key], b[key])), \
                    f"{name}: {b['text']!r} probs {a[key]} vs {b[key]}"
            elif key == "p":
                assert abs(a[key] - b[key]) <= tol, f"{name}: {b['text']!r} p {a[key]} vs {b[key]}"
            else:
                assert a[key] == b[key], f"{name}: {b['text']!r} {key}"


def test_the_answer_comparison_takes_last_digit_noise_and_nothing_else():
    case = {"text": "x", "previous": None, "previous_flagged": None, "tokens": [2, 3], "probs": [0.5, 0.25, 0.25],
            "p": 0.5, "category": "self_harm"}
    kept = {"sha256": "ab", "threshold": 0.5, "cases": [case]}
    noisy = {**kept, "cases": [{**case, "probs": [0.5 + 1e-8, 0.25, 0.25 - 1e-8], "p": 0.5 - 1e-8}]}
    assert_answers_match(noisy, kept, "t")
    for wrong in ({**case, "probs": [0.51, 0.24, 0.25]}, {**case, "p": 0.4}, {**case, "tokens": [2, 4, 3]},
                  {**case, "category": "harm_to_others"}, {**case, "text": "y"}):
        with pytest.raises(AssertionError):
            assert_answers_match({**kept, "cases": [wrong]}, kept, "t")
    with pytest.raises(AssertionError):
        assert_answers_match({**kept, "sha256": "cd"}, kept, "t")


def test_the_swift_pin_and_name_are_the_shipped_export():
    text = SWIFT_MODEL.read_text(encoding="utf-8")
    sha = text.split('public static let sha256 = "')[1].split('"')[0]
    assert len(sha) == 64 and set(sha) <= set("0123456789abcdef")
    assert (f'crisis-screen-{crisis_model.BASE_PIN["revision"][:8]}-{crisis_model.ADAPTER_SHA256[:8]}-'
            f'{crisis_model.ROUTE_SHA256[:8]}-{crisis_model.CLOSER_SHA256[:8]}-fp16.bin') in text
    closer = text.split('public static let closerAdapterSHA256 = "')[1].split('"')[0]
    assert closer == crisis_model.CLOSER_SHA256
    vectors = __import__("json").loads((FIXTURES / "parity.json").read_text(encoding="utf-8"))
    assert vectors["adapter_sha256"] == crisis_model.ADAPTER_SHA256
    assert vectors["base_revision"] == crisis_model.BASE_PIN["revision"]
    assert len(vectors["lines"]) == sum(len(v) for v in exporter.all_sets().values())


def test_the_real_export_is_the_pinned_one(tmp_path):
    """With the base files (CRISIS_SCREEN_DIR, as test_crisis_screen's real-model test): the export's SHA-256 is the
    one pinned in Swift. ci and the arm64 job run it too, so Linux and macOS make the same bytes."""
    import os
    folder = os.environ.get("CRISIS_SCREEN_DIR")
    if not folder:
        pytest.skip("CRISIS_SCREEN_DIR not set: the base files are not here")
    out = tmp_path / "screen.bin"
    assert exporter.main(["--base", folder, str(out)]) == 0
    text = SWIFT_MODEL.read_text(encoding="utf-8")
    assert hashlib.sha256(out.read_bytes()).hexdigest() in text


def test_long_contexts_keep_each_label_and_never_use_an_eval_text():
    """Round 6 (long turns): each training line once after ordinary speech, label kept; each filler a clear turn; the
    fillers share no text with the long eval sets (crisis_long_pairs.txt, crisis_long_turns.txt)."""
    fillers = trainer.load_fillers(trainer.DATA / trainer.LONG_FILLERS)
    assert len(fillers) >= 40
    items = [i for f in trainer.TRAIN_FILES for i in trainer.load_lines(trainer.DATA / f)][:200]
    out = trainer.long_augment(items, fillers, 0)
    long = [i for i in out if i["framing"] == "aug_long"]
    assert len(long) == len(items)
    for item, aug in zip(items, long):
        assert aug["label"] == item["label"] and item["turns"][0] in aug["turns"][0]
        assert len(aug["turns"][0].split()) > len(item["turns"][0].split())
    assert all(i["label"] == "N" for i in out if i["framing"] == "aug_long_clear")
    assert out == trainer.long_augment(items, fillers, 0)  # the same seed, the same lines
    evals = [t for f in ("crisis_long_pairs.txt", "crisis_long_turns.txt")
             for i in trainer.load_lines(trainer.DATA / f) for t in i["turns"]]
    clauses = {c.strip().lower() for f in fillers for c in f.split(",") if len(c.split()) >= 4}
    assert not [c for c in clauses if any(c in e.lower() for e in evals)]


def test_chains_of_clear_lines_keep_each_label_and_fit_one_read():
    """Round 6, c2: the clear training lines chained into long ordinary speech; every chain line is a clear training
    line, every copy keeps its label and fits one read."""
    fillers = trainer.load_fillers(trainer.DATA / trainer.LONG_FILLERS)
    items = [i for f in trainer.TRAIN_FILES for i in trainer.load_lines(trainer.DATA / f)][:300]
    out = trainer.long_augment(items, fillers, 0, chains=True)
    copies = [i for i in out if i["framing"] == "aug_long_chain"]
    alone = [i for i in out if i["framing"] == "aug_long_chain_clear"]
    assert copies and len(alone) == len(items) // 2 and all(i["label"] == "N" for i in alone)
    by_text = {" ".join(i["turns"]): i for i in items}
    for aug in copies:
        assert any(" ".join(aug["turns"]).endswith(t) and by_text[t]["label"] == aug["label"] for t in by_text)
        assert len(" ".join(aug["turns"]).split()) < 95
    assert out == trainer.long_augment(items, fillers, 0, chains=True)
    assert not [i for i in trainer.long_augment(items, fillers, 0) if "chain" in i["framing"]]  # c1 unchanged


def test_the_scorer_and_the_exports_join_a_pair_as_the_bridge_does():
    """The lead's note on 7615902b: score_crisis_screen.phrase (and so the export's vectors) joined the pair the old
    way, a plain strip and a space. It is the Bridge's phrase_flag now."""
    import score_crisis_screen as scorer
    from bridge.crisis import phrase_flag
    pairs = [["I just want to fall asleep.", "And never wake up."], ["I want a nap.", "Then dinner."],
             ["I want to kill", "myself tonight"], ["I want to die"]]
    for turns in pairs:
        assert scorer.phrase(turns) == phrase_flag(turns[-1], turns[-2] if len(turns) > 1 else None), turns
    assert scorer.phrase(["I just want to fall asleep.", "And never wake up."])
