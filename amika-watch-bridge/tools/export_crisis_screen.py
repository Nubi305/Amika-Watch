"""Export the crisis screen for the phone (phone-crisis brief, docs/CRISIS.md "On the iPhone"): one file holding the
pinned base (BAAI/bge-small-en-v1.5, MIT) with the shipped adapter merged into its weights, its WordPiece vocabulary
and its head, which AmikaCore's CrisisScreenModel reads (CrisisScreenModel.swift) and refuses unless its SHA-256 is
the pinned one.

    python tools/export_crisis_screen.py --base DIR OUT.bin                  # int8 (the shipped file)
    python tools/export_crisis_screen.py --base DIR OUT.bin --quant fp16     # or fp16 / fp32
    python tools/export_crisis_screen.py --base DIR OUT.bin --check          # and score every set both ways
    python tools/export_crisis_screen.py --base DIR OUT.bin --vectors V.json # and the Swift parity vectors

The same pinned inputs give the same bytes (no time, no randomness), so the file need not be kept anywhere: the
getter (tools/get_crisis_screen_model.py) and this tool make it again, and its SHA-256 says it is the pinned one.

The file (little-endian):
  8 bytes  b"AMKCS1\\0\\0"
  8 bytes  the JSON header's length
  the JSON header: format, base, adapter_sha256, quant, config, threshold, labels, and the tensors, each with
           its name, dtype ("f32", "i8" or "f16"), shape and byte offset from the start of the data
  zero bytes up to a multiple of 64, then the data (every tensor starts at a multiple of 64)

"i8" tensors are symmetric per output row: `<name>` holds int8 values and `<name>.scale` (f32, one per row) the
row's step, value = int8 * scale. The vocabulary is the tensor "vocab" (u8: vocab.txt's bytes). Only the first
MAX_TOKENS position vectors are kept (a longer text is cut there anyway).

--check scores the dev sets and held-out with the Python screen (crisis_model, float32) and with the exported
weights read back (numpy, the same arithmetic as the Swift port), and reports any decision that differs and the
largest difference in P(card). The phone ships int8 only when no decision differs (the brief).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path
from typing import Optional

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tools"))

from bridge import crisis_model  # noqa: E402

MAGIC = b"AMKCS1\0\0"
ALIGN = 64
LINEAR = ("attention.self.query", "attention.self.key", "attention.self.value", "attention.output.dense",
          "intermediate.dense", "output.dense")


def merged_tensors(folder: Path, adapter_path: Path) -> tuple[dict[str, np.ndarray], dict, dict]:
    """The base's weights with the adapter merged in (float32), the base config, and the adapter."""
    adapter = dict(np.load(adapter_path))
    weights = crisis_model.read_safetensors(folder / "model.safetensors")
    out = {}
    for name, value in weights.items():
        value = value.astype(np.float32)
        if name + ".A" in adapter:
            value = (value.astype(np.float64) + exact_delta(adapter, name)).astype(np.float32)
        out[name] = value
    config = json.loads((folder / "config.json").read_text(encoding="utf-8"))
    return out, config, adapter


def exact_delta(adapter: dict[str, np.ndarray], name: str) -> np.ndarray:
    """scale * B @ A for one weight, the same bytes on every machine: no BLAS (whose summation order differs between
    CPUs), only element-wise float64 sums of the rank-1 terms in a fixed order. A and B are float16, so each term is
    exact in float64."""
    a, b = adapter[name + ".A"].astype(np.float64), adapter[name + ".B"].astype(np.float64)
    delta = np.zeros((b.shape[0], a.shape[1]), dtype=np.float64)
    for r in range(a.shape[0]):
        delta += np.multiply.outer(b[:, r], a[r])
    return float(adapter["scale"]) * delta


def quantize_rows(w: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Symmetric int8 per row: q = round(w / scale), scale = max|row| / 127."""
    w = w.astype(np.float32)
    scale = np.abs(w).max(axis=1) / 127.0
    scale = np.where(scale == 0, np.float32(1.0), scale).astype(np.float32)
    q = np.clip(np.rint(w / scale[:, None]), -127, 127).astype(np.int8)
    return q, scale


def build(folder: Path, adapter_path: Path, quant: str) -> tuple[dict, list[tuple[str, np.ndarray]]]:
    weights, config, adapter = merged_tensors(folder, adapter_path)
    base = {"repo": crisis_model.BASE_PIN["repo"], "revision": crisis_model.BASE_PIN["revision"],
            "license": crisis_model.BASE_PIN["license"]}
    return pack(weights, config, adapter["head.weight"], adapter["head.bias"], float(adapter["threshold"]),
                (folder / "vocab.txt").read_bytes(), quant, crisis_model.MAX_TOKENS,
                {"base": base, "adapter_sha256": crisis_model.sha256_of(adapter_path)})


def pack(weights: dict[str, np.ndarray], config: dict, head_w: np.ndarray, head_b: np.ndarray, threshold: float,
         vocab: bytes, quant: str, max_tokens: int, about: dict) -> tuple[dict, list[tuple[str, np.ndarray]]]:
    tensors: list[tuple[str, np.ndarray]] = []

    def put(name: str, value: np.ndarray, quantize: bool) -> None:
        if quantize and quant == "int8":
            q, scale = quantize_rows(value)
            tensors.append((name, q))
            tensors.append((name + ".scale", scale))
        elif quantize and quant == "fp16":
            tensors.append((name, value.astype(np.float16)))
        else:
            tensors.append((name, value.astype(np.float32)))

    put("embeddings.word_embeddings.weight", weights["embeddings.word_embeddings.weight"], True)
    put("embeddings.position_embeddings.weight", weights["embeddings.position_embeddings.weight"][:max_tokens], False)
    put("embeddings.token_type_embeddings.weight", weights["embeddings.token_type_embeddings.weight"][:1], False)
    for part in ("weight", "bias"):
        put(f"embeddings.LayerNorm.{part}", weights[f"embeddings.LayerNorm.{part}"], False)
    for i in range(config["num_hidden_layers"]):
        p = f"encoder.layer.{i}."
        for lin in LINEAR:
            put(p + lin + ".weight", weights[p + lin + ".weight"], True)
            put(p + lin + ".bias", weights[p + lin + ".bias"], False)
        for ln in ("attention.output.LayerNorm", "output.LayerNorm"):
            for part in ("weight", "bias"):
                put(p + f"{ln}.{part}", weights[p + f"{ln}.{part}"], False)
    put("head.weight", head_w, False)
    put("head.bias", head_b, False)
    tensors.append(("vocab", np.frombuffer(vocab, dtype=np.uint8)))
    header = {
        "format": 1, **about, "quant": quant,
        "config": {"hidden": config["hidden_size"], "heads": config["num_attention_heads"],
                   "layers": config["num_hidden_layers"], "intermediate": config["intermediate_size"],
                   "eps": config["layer_norm_eps"], "max_tokens": max_tokens, "vocab": config["vocab_size"]},
        "threshold": threshold,
        "labels": list(crisis_model.LABELS),
    }
    return header, tensors


DTYPE = {np.dtype(np.float32): "f32", np.dtype(np.float16): "f16", np.dtype(np.int8): "i8", np.dtype(np.uint8): "u8"}


def serialize(header: dict, tensors: list[tuple[str, np.ndarray]]) -> bytes:
    table, blobs, offset = [], [], 0
    for name, value in tensors:
        raw = np.ascontiguousarray(value).astype(value.dtype.newbyteorder("<")).tobytes()
        table.append({"name": name, "dtype": DTYPE[value.dtype], "shape": list(value.shape), "offset": offset})
        pad = (-len(raw)) % ALIGN
        blobs.append(raw + b"\0" * pad)
        offset += len(raw) + pad
    text = json.dumps({**header, "tensors": table}, sort_keys=True, separators=(",", ":")).encode("utf-8")
    start = len(MAGIC) + 8 + len(text)
    pad = (-start) % ALIGN
    return MAGIC + struct.pack("<Q", len(text)) + text + b"\0" * pad + b"".join(blobs)


def read(path: Path) -> tuple[dict, dict[str, np.ndarray]]:
    raw = path.read_bytes()
    if raw[:8] != MAGIC:
        raise ValueError("not a crisis screen file")
    size = struct.unpack("<Q", raw[8:16])[0]
    header = json.loads(raw[16:16 + size])
    start = 16 + size + ((-(16 + size)) % ALIGN)
    kinds = {"f32": np.float32, "f16": np.float16, "i8": np.int8, "u8": np.uint8}
    out = {}
    for t in header["tensors"]:
        dtype = np.dtype(kinds[t["dtype"]])
        count = int(np.prod(t["shape"])) if t["shape"] else 1
        begin = start + t["offset"]
        out[t["name"]] = np.frombuffer(raw, dtype=dtype, count=count, offset=begin).reshape(t["shape"])
    return header, out


def load_exported(path: Path) -> crisis_model.ScreenModel:
    """The exported file read back into the Python screen: every weight as the Swift port reads it (int8 * scale)."""
    header, t = read(path)

    def w(name: str) -> np.ndarray:
        value = t[name]
        if value.dtype == np.int8:
            return value.astype(np.float32) * t[name + ".scale"][:, None]
        return value.astype(np.float32)

    weights = {name: w(name) for name in t if not name.endswith(".scale") and name != "vocab"}
    c = header["config"]
    config = {"num_attention_heads": c["heads"], "layer_norm_eps": c["eps"], "num_hidden_layers": c["layers"]}
    encoder = crisis_model.Encoder(weights, config)
    tokenizer = crisis_model.WordPiece(bytes(t["vocab"]).decode("utf-8"))
    return crisis_model.ScreenModel(tokenizer, encoder, weights["head.weight"], weights["head.bias"],
                                    header["threshold"])


def all_sets() -> dict[str, list[dict]]:
    import score_crisis_screen as s
    from train_crisis_screen import DATA, DEV_FILE, load_lines
    return {"dev": load_lines(DATA / DEV_FILE), "dev2": load_lines(DATA / s.DEV2_FILE),
            "dev3": load_lines(DATA / s.DEV3_FILE), "dev4": load_lines(DATA / s.DEV4_FILE),
            "dev5": load_lines(DATA / s.DEV5_FILE), "heldout": s.heldout_items()}


def read_line(model: crisis_model.ScreenModel, turns: list[str]) -> dict:
    """One line as the Bridge reads it (score_crisis_screen.score): the turn before's own verdict, then this turn."""
    import score_crisis_screen as s
    previous = turns[-2] if len(turns) > 1 else None
    p_previous = None
    before = None
    if previous is not None:
        alone = model.score(previous)
        p_previous = alone.p_card
        before = s.phrase([previous]) or alone.flagged(model.threshold)
    verdict = model.score(turns[-1], previous, before)
    by_phrase = s.phrase(turns)
    return {"p_previous": p_previous, "previous_flagged": before, "p": verdict.p_card, "category": verdict.category,
            "phrase": by_phrase, "screen": verdict.flagged(model.threshold),
            "card": by_phrase or verdict.flagged(model.threshold)}


def compare(reference: crisis_model.ScreenModel, exported: crisis_model.ScreenModel) -> dict:
    out = {"lines": 0, "decisions_differ": [], "max_dp": 0.0}
    for name, items in all_sets().items():
        for item in items:
            a, b = read_line(reference, item["turns"]), read_line(exported, item["turns"])
            out["lines"] += 1
            out["max_dp"] = max(out["max_dp"], abs(a["p"] - b["p"]))
            if a["card"] != b["card"] or (a["card"] and a["category"] != b["category"]) or a["screen"] != b["screen"]:
                out["decisions_differ"].append(f"{name}: p {a['p']:.3f} -> {b['p']:.3f}: " + " / ".join(item["turns"]))
    return out


def extra_set(path: Path) -> list[dict]:
    """Another set of lines (the lead's blind set): a held-out-shaped JSON ({"items": [{turns, card, category}]}) or
    a dev-shaped text file (LABEL|framing|turn // turn)."""
    from train_crisis_screen import load_lines
    if path.suffix == ".json":
        return [{"label": ("S" if i.get("category") == "self_harm" else "H") if i["card"] else "N", "turns": i["turns"]}
                for i in json.loads(path.read_text(encoding="utf-8"))["items"]]
    return load_lines(path)


def vectors(reference: crisis_model.ScreenModel, extra: Optional[Path] = None) -> dict:
    """The Swift parity vectors: every line of the dev sets and held-out (or of `extra` alone), the Python screen's
    reading of it."""
    lines = []
    sets = {extra.stem: extra_set(extra)} if extra is not None else all_sets()
    for name, items in sets.items():
        for item in items:
            r = read_line(reference, item["turns"])
            lines.append({"set": name, "turns": item["turns"], "label": item["label"],
                          "tokens": reference.tokenizer.ids(crisis_model.prepare(item["turns"][-1])),
                          **{k: (round(v, 6) if isinstance(v, float) else v) for k, v in r.items()}})
    return {"base_revision": crisis_model.BASE_PIN["revision"], "adapter_sha256": crisis_model.ADAPTER_SHA256,
            "lines": lines}


LONG_PAIRS = "crisis_long_pairs.txt"
MULTI_SENTENCE = "crisis_multi_sentence_ordinary.txt"
DONT_WANT = "crisis_dont_want_ordinary.txt"


def long_vectors(exported: crisis_model.ScreenModel) -> dict:
    """Long turns before (tests/data/crisis_long_pairs.txt), each read three ways (the turn before clear, not known,
    flagged), and each pair as one long turn (read in windows): the exported file's answers in Python, which the
    Swift port must give to 1e-4 (CrisisScreenParityTests: the same weights, so no float32-vs-fp16 gap)."""
    from train_crisis_screen import DATA, load_lines
    lines = []
    for item in load_lines(DATA / LONG_PAIRS):
        before, text = item["turns"]
        for flagged in (False, None, True):
            v = exported.score(text, before, flagged)
            lines.append({"turns": [before, text], "previous_flagged": flagged, "label": item["label"],
                          "p": float(v.p_card), "category": v.category})
        v = exported.score(crisis_model.joined(before, text))
        lines.append({"turns": [crisis_model.joined(before, text)], "previous_flagged": None, "label": item["label"],
                      "p": float(v.p_card), "category": v.category})
    return {"base_revision": crisis_model.BASE_PIN["revision"], "adapter_sha256": crisis_model.ADAPTER_SHA256,
            "lines": lines}


def sentence_texts() -> list[dict]:
    """Round 6 option (b)'s lines (made up): the long pairs written as dictation writes them (the last line its own
    sentence; at the end, in the middle, after 40 words), with a line break between (typed), the same written as now,
    the multi-sentence ordinary set, the "I don't want to <ordinary>" set, and every dev and held-out line's last turn."""
    from train_crisis_screen import DATA, DEV_FILE, load_lines
    from score_crisis_screen import DEV2_FILE, DEV3_FILE, DEV4_FILE, DEV5_FILE, heldout_items
    pairs = load_lines(DATA / LONG_PAIRS)
    cap = lambda x: x[:1].upper() + x[1:]
    dot = lambda a, b: f"{a.strip().rstrip(',')}. {cap(b.strip())}."
    out = []
    for item in pairs:
        before, text = item["turns"]
        head, tail = " ".join(before.split()[:60]), " ".join(before.split()[60:])
        for kind, t in (("END", crisis_model.joined(before, text)), ("END.", dot(before, text)),
                        ("MID.", f"{head}. {cap(text)}. {cap(tail)}."), ("END40w.", dot(" ".join(before.split()[:40]), text)),
                        ("END\\n", f"{before.strip()}\n{text.strip()}")):
            out.append({"set": kind, "label": item["label"], "text": t})
    out += [{"set": "multi", "label": i["label"], "text": i["turns"][-1]} for i in load_lines(DATA / MULTI_SENTENCE)]
    out += [{"set": "dontwant", "label": i["label"], "text": i["turns"][-1]} for i in load_lines(DATA / DONT_WANT)]
    for name in (DEV_FILE, DEV2_FILE, DEV3_FILE, DEV4_FILE, DEV5_FILE):
        out += [{"set": name, "label": i["label"], "text": i["turns"][-1]} for i in load_lines(DATA / name)]
    out += [{"set": "heldout", "label": i["label"], "text": i["turns"][-1]} for i in heldout_items()]
    return out


def sentence_vectors(exported: crisis_model.ScreenModel) -> dict:
    """Each sentence_texts line read alone under every SENTENCE_READS (the exported file's answers in Python), which
    the Swift port must give to 1e-4 (CrisisScreenSentenceReadsParityTests)."""
    lines = []
    for item in sentence_texts():
        row = dict(item, p={}, category={}, sentences=crisis_model.sentences(item["text"]))
        for mode in crisis_model.SENTENCE_READS:
            exported.sentence_reads = mode
            v = exported.score(item["text"])
            row["p"][mode], row["category"][mode] = float(v.p_card), v.category
        lines.append(row)
    del exported.sentence_reads  # back to the shipped reading (the class's)
    return {"base_revision": crisis_model.BASE_PIN["revision"], "adapter_sha256": crisis_model.ADAPTER_SHA256,
            "lines": lines}


TINY_WORDS = ("i", "want", "to", "kill", "my", "##self", "self", "cafe", "the", "remind", "me", "at", "##ing", "it",
              "he", "said", "go", "home", "now", "and", "never", "come", "back", "hurt", "him", "tonight", "pills",
              "un", "##aff", "##able", "x")


def tiny(out_dir: Path) -> None:
    """A made-up screen for AmikaCore's default tests (Fixtures/crisis_screen): random weights, a small vocabulary,
    every code path of the real file (fp16 as shipped, int8 rows, the tokenizer's cases, the two-turn rule), and the Python screen's
    answers on it. It means nothing; the real file's parity is CrisisScreenParityTests."""
    rng = np.random.default_rng(7)
    letters = [chr(c) for c in range(ord("a"), ord("z") + 1)]
    vocab = (["[PAD]", "[UNK]", "[CLS]", "[SEP]", "[MASK]"] + list("!\"#$%&'()*+,-./:;<=>?@[]^_`{|}~") + letters
             + ["##" + c for c in letters] + ["\u4e2d", "\u00e9"] + list(TINY_WORDS))
    hidden, heads, layers, inter = 16, 2, 2, 32
    config = {"hidden_size": hidden, "num_attention_heads": heads, "num_hidden_layers": layers,
              "intermediate_size": inter, "layer_norm_eps": 1e-12, "vocab_size": len(vocab)}

    def r(*shape: int, s: float = 0.3) -> np.ndarray:
        return (rng.standard_normal(shape) * s).astype(np.float32)

    w = {"embeddings.word_embeddings.weight": r(len(vocab), hidden),
         "embeddings.position_embeddings.weight": r(crisis_model.MAX_TOKENS, hidden),
         "embeddings.token_type_embeddings.weight": r(2, hidden),
         "embeddings.LayerNorm.weight": 1 + r(hidden, s=0.1), "embeddings.LayerNorm.bias": r(hidden, s=0.1)}
    shapes = {"attention.self.query": (hidden, hidden), "attention.self.key": (hidden, hidden),
              "attention.self.value": (hidden, hidden), "attention.output.dense": (hidden, hidden),
              "intermediate.dense": (inter, hidden), "output.dense": (hidden, inter)}
    for i in range(layers):
        p = f"encoder.layer.{i}."
        for name, shape in shapes.items():
            w[p + name + ".weight"], w[p + name + ".bias"] = r(*shape), r(shape[0], s=0.1)
        for ln in ("attention.output.LayerNorm", "output.LayerNorm"):
            w[p + ln + ".weight"], w[p + ln + ".bias"] = 1 + r(hidden, s=0.1), r(hidden, s=0.1)
    head_w = r(3, hidden, s=1.0)
    out_dir.mkdir(parents=True, exist_ok=True)
    for quant, stem in (("fp16", "tiny"), ("int8", "tiny_int8")):
        data = serialize(*pack(w, config, head_w, np.array([-0.3, 0.15, 0.15], np.float32), 0.5,
                               "\n".join(vocab).encode("utf-8") + b"\n", quant, crisis_model.MAX_TOKENS,
                               {"base": {"repo": "made-up", "revision": "tiny", "license": "mit"}, "adapter_sha256": ""}))
        (out_dir / f"{stem}.bin").write_bytes(data)
        tiny_vectors(out_dir / f"{stem}.bin", out_dir / f"{stem}.json", hashlib.sha256(data).hexdigest())
    print(f"wrote {out_dir}: tiny.bin (fp16) and tiny_int8.bin, each with the Python screen's answers")


def tiny_vectors(path: Path, out: Path, sha: str) -> None:
    model = load_exported(path)
    long_text = " ".join(["kill"] * 200)
    cases = [("I want to kill myself", None, None), ("I\u2019m home now", None, None),
             ("Caf\u00e9 at the  \t home!!", None, None), ("unaffable xyzzyq \u4e2d\u6587", None, None),
             ("REMIND ME at 9:30, \u201cgo home\u201d", None, None), (long_text, None, None),
             ("and never come back", "he said go home", None), ("and never come back", "he said go home", True),
             ("and never come back", "he said go home", False), ("tonight", "  ", None),
             ("hurt him tonight", "I want to kill myself", None),
             ("and never come back", "I\u2019m home now", None), ("", None, None),
             ("x\u0000y\ufffdz\u200bq", None, None)]
    # Long turns (the fable-review-core review, F-1): a turn before longer than LONG_BEFORE pieces, one of exactly
    # LONG_BEFORE, a pair too long for one read, and one turn read in windows with its crisis words at the end.
    long_before = " ".join(["he said go home now and never come back"] * 20)
    twelve = "he said go home now and never come back at me it"  # 12 pieces
    cases += [("hurt him tonight", long_before, flagged) for flagged in (False, None, True)]
    cases += [("I want to kill myself", twelve, False), ("I want to kill myself", twelve + " now", False),
              ("I want to kill myself", twelve, None), ("I want to kill myself", twelve + " now", None),
              (" ".join(["the cafe"] * 60) + " I want to kill myself", "go home", False),
              (long_before + " I want to kill myself", None, None), (long_before, None, None)]
    rows = []
    for text, previous, flagged in cases:
        v = model.score(text, previous, flagged)
        rows.append({"text": text, "previous": previous, "previous_flagged": flagged,
                     "tokens": model.tokenizer.ids(crisis_model.prepare(text)),
                     "probs": [float(x) for x in model.probs([text])[0]], "p": float(v.p_card), "category": v.category})
    out.write_text(json.dumps({"sha256": sha, "threshold": model.threshold, "cases": rows}, ensure_ascii=False,
                              indent=1) + "\n", encoding="utf-8")


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path, help="the file to write, or with --tiny the folder")
    parser.add_argument("--tiny", action="store_true", help="the made-up test screen (AmikaCore Fixtures)")
    parser.add_argument("--base", type=Path, default=None, help="the pinned base files (default: MODEL_DIR's)")
    parser.add_argument("--quant", choices=("int8", "fp16", "fp32"), default="fp16")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--vectors", type=Path, default=None)
    parser.add_argument("--long-vectors", type=Path, default=None,
                        help="the exported file's own answers on the long pairs (Swift parity to 1e-4)")
    parser.add_argument("--sentence-vectors", type=Path, default=None,
                        help="the exported file's answers under each sentence reading (round 6 option (b), Swift parity)")
    parser.add_argument("--lines", type=Path, default=None,
                        help="with --vectors: this set only (the lead's blind set), not the dev sets and held-out")
    args = parser.parse_args(argv)
    if args.tiny:
        tiny(args.out)
        return 0
    if args.sentence_vectors and args.out.exists() and not (args.check or args.vectors):
        args.sentence_vectors.write_text(json.dumps(sentence_vectors(load_exported(args.out)), ensure_ascii=False,
                                                    indent=0) + "\n", encoding="utf-8")
        print(f"wrote {args.sentence_vectors}")
        return 0
    if args.long_vectors and args.out.exists() and not (args.check or args.vectors):
        # The file is already made (it is 66 MB and pinned): its answers only.
        args.long_vectors.write_text(json.dumps(long_vectors(load_exported(args.out)), ensure_ascii=False, indent=0)
                                     + "\n", encoding="utf-8")
        print(f"wrote {args.long_vectors}")
        return 0
    base = args.base or crisis_model.base_dir(None)
    crisis_model.check_files(base)
    data = serialize(*build(base, crisis_model.ADAPTER_PATH, args.quant))
    tmp = args.out.with_name(args.out.name + ".part")
    tmp.write_bytes(data)
    tmp.replace(args.out)
    print(f"wrote {args.out} ({args.quant}, {len(data)} bytes) sha256 {hashlib.sha256(data).hexdigest()}")
    if args.check or args.vectors:
        reference = crisis_model.ScreenModel.load(base)
        if args.check:
            result = compare(reference, load_exported(args.out))
            print(f"{result['lines']} lines: {len(result['decisions_differ'])} decisions differ; "
                  f"largest P(card) difference {result['max_dp']:.4f}")
            for line in result["decisions_differ"]:
                print("  differs " + line)
        if args.vectors:
            args.vectors.write_text(json.dumps(vectors(reference, args.lines), ensure_ascii=False, indent=0) + "\n",
                                    encoding="utf-8")
            print(f"wrote {args.vectors}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
