"""Export the meaning factors for the phone (phone-meaning brief, docs/MEANING.md): the shipped crisis adapter's
low-rank factors, which take the adapter off the crisis screen's file again, so AmikaCore's MeaningEncoder reads the
base encoder (BAAI/bge-small-en-v1.5, MIT) from the weights the phone already holds. No new model, no download.

    python tools/export_meaning_factors.py OUT.bin                       # the shipped file (needs only the adapter)
    python tools/export_meaning_factors.py --tiny DIR                    # AmikaCore's made-up test factors + vectors
    python tools/export_meaning_factors.py OUT.bin --vectors V.json --screen SCREEN.bin [--base DIR]
                                                                         # the real files' parity vectors (Swift)

The file (little-endian), laid out as the crisis screen's file (export_crisis_screen.serialize):
  8 bytes  b"AMKMF1\\0\\0"
  8 bytes  the JSON header's length
  the JSON header: format, kind, adapter_sha256 (the adapter the screen's file merged), base, rank, scale, folded,
           config, and the tensors, each with its name, dtype ("f16"), shape and byte offset from the data's start
  zero bytes up to a multiple of 64, then the data (every tensor starts at a multiple of 64)

For each adapted matrix W (out x in) of the adapter: "<name>.A" (rank x in) as the adapter holds it, and "<name>.B"
(out x rank) holding -scale * B. The adapter's factors are fp16 and its scale a power of two, so -scale * B is exact
in fp16 (this tool checks it): nothing is rounded. The phone reads x W_held^T + (x A^T) B^T.

The same adapter gives the same bytes (no time, no randomness; tensors in name order; the header's keys sorted), so
the file is built in CI and pinned by its SHA-256 (MeaningEncoder.sha256, PhoneModels/phone_models.json).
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

from bridge import crisis_model  # noqa: E402
from bridge import meaning_model  # noqa: E402

MAGIC = meaning_model.FACTORS_MAGIC
ALIGN = 64
CORE_FIXTURES = ROOT.parent / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"


def file_name(adapter_sha256: str) -> str:
    return f"meaning-factors-{adapter_sha256[:8]}-fp16.bin"


def factor_tensors(adapter: dict[str, np.ndarray]) -> list[tuple[str, np.ndarray]]:
    """(name, array) in name order: each adapted matrix's A as stored and B as -scale * B, both fp16, exactly."""
    scale = float(adapter["scale"])
    mantissa, _ = np.frexp(scale)
    if scale <= 0 or mantissa != 0.5:
        raise ValueError(f"scale {scale} is not a power of two: -scale * B would be rounded")
    out = []
    for key in sorted(k for k in adapter if k.endswith(".A")):
        name = key[:-2]
        a, b = adapter[key], adapter[name + ".B"]
        if a.dtype != np.float16 or b.dtype != np.float16:
            raise ValueError(f"{name}: the adapter's factors are not fp16")
        folded = (-scale * b.astype(np.float64)).astype(np.float16)
        if not np.array_equal(folded.astype(np.float64), -scale * b.astype(np.float64)):
            raise ValueError(f"{name}: -scale * B is not exact in fp16")
        out += [(key, a), (name + ".B", folded)]
    return out


def build(adapter: dict[str, np.ndarray], adapter_sha256: str, config: dict, base: dict) -> bytes:
    tensors = factor_tensors(adapter)
    ranks = {t.shape[0] for n, t in tensors if n.endswith(".A")}
    if len(ranks) != 1:
        raise ValueError("one rank for every matrix")
    header = {"format": 1, "kind": "meaning-factors", "adapter_sha256": adapter_sha256, "base": base,
              "rank": ranks.pop(), "scale": float(adapter["scale"]), "folded": "B holds -scale * B",
              "config": config}
    return serialize(header, tensors)


def serialize(header: dict, tensors: list[tuple[str, np.ndarray]]) -> bytes:
    table, blobs, offset = [], [], 0
    for name, value in tensors:
        raw = np.ascontiguousarray(value).astype("<f2").tobytes()
        table.append({"name": name, "dtype": "f16", "shape": list(value.shape), "offset": offset})
        pad = (-len(raw)) % ALIGN
        blobs.append(raw + b"\0" * pad)
        offset += len(raw) + pad
    text = json.dumps({**header, "tensors": table}, sort_keys=True, separators=(",", ":")).encode("utf-8")
    start = len(MAGIC) + 8 + len(text)
    return MAGIC + struct.pack("<Q", len(text)) + text + b"\0" * ((-start) % ALIGN) + b"".join(blobs)


def shipped() -> bytes:
    """The shipped file: the adapter in git (crisis_model.ADAPTER_PATH, pinned by ADAPTER_SHA256)."""
    path = crisis_model.ADAPTER_PATH
    sha = crisis_model.sha256_of(path)
    if sha != crisis_model.ADAPTER_SHA256:
        raise ValueError(f"{path.name} is not the pinned adapter")
    base = {k: crisis_model.BASE_PIN[k] for k in ("repo", "revision", "license")}
    # bge-small-en-v1.5's shape (its config.json, pinned by SHA-256 in BASE_PIN).
    config = {"hidden": 384, "layers": 12, "intermediate": 1536}
    return build(dict(np.load(path)), sha, config, base)


# --- parity texts: made up (D-32), every case the brief names -------------------------------------------------------

_ROWS = ["My sister lives in Leeds", "Alarm goes at half five", "gets up at 5:30 on weekdays",
         "Allergic to peanuts", "the dog is called Biscuit", "Works nights at the depot", "Takes the 7:42 train",
         "Hates coriander", "Mum's birthday is 3 March", "Runs 5k on Saturdays", "Drinks his coffee black",
         "Their flat is on the fourth floor", "Grandad was a sailor", "Learning the cello since spring",
         "Owes Sam twenty quid", "Prefers tea after 6pm", "Has a dentist appointment on the 14th",
         "Cycles to work when it's dry", "Supports the local rugby side", "Moved here from Cork in 2019"]
_PREPARE = ["Caf\u00e9 at the  \t station!!", "I\u2019m off to \u201cthe big shop\u201d", "it\u02bcs fine \u2018really\u2019",
            "tabs\tand\nnew lines\r\nhere", "x\u0000y\ufffdz\u200bq", "ACCENTS: na\u00efve r\u00e9sum\u00e9 fa\u00e7ade",
            "back`tick and \u00b4acute\u2032", "   leading and trailing   ", "\u201e low quote\u201d"]
_EMOJI = ["Loves sushi \U0001F363", "\U0001F382 birthday on Friday", "\u2764\ufe0f her cat", "\U0001F44D\U0001F3FD ok",
          "\U0001F1EC\U0001F1E7 flag", "family \U0001F468\u200d\U0001F469\u200d\U0001F467"]
_SCRIPTS = ["\u4e2d\u6587\u6d4b\u8bd5", "\u65e5\u672c\u8a9e\u306e\u6587", "\u0420\u0443\u0441\u0441\u043a\u0438\u0439 "
            "\u0442\u0435\u043a\u0441\u0442", "\u0627\u0644\u0639\u0631\u0628\u064a\u0629", "\u05e2\u05d1\u05e8\u05d9\u05ea",
            "\u0939\u093f\u0928\u094d\u0926\u0940", "\ud55c\uad6d\uc5b4 \ubb38\uc7a5", "\u0395\u03bb\u03bb\u03b7\u03bd\u03b9\u03ba\u03ac",
            "Mixed \u4e2d English", "Ti\u1ebfng Vi\u1ec7t"]
_SHORT = ["", " ", "a", "Biscuit", "5:30", "?", "ok", "Leeds.", "x", "\U0001F363"]


def parity_texts() -> list[str]:
    """At least 200 made-up texts: empty, one word, over the token limit (a few windows, and the most windows), emoji,
    other scripts, the screen's `prepare` cases, and ordinary memory rows in a few forms."""
    texts = list(_SHORT) + _PREPARE + _EMOJI + _SCRIPTS
    for row in _ROWS:
        texts += [row, row.lower(), row.upper() + "!", f"Remember: {row}.", f"{row} \u2014 said twice",
                  f"{row} \U0001F642", f"\u201c{row}\u201d", f"note to self - {row.lower()}", f"{row}?? or not"]
    long_row = " ".join(_ROWS)
    texts += [long_row, long_row * 3, " ".join([long_row] * 10), " ".join(["word"] * 126), " ".join(["word"] * 127),
              " ".join(["word"] * 300), " ".join(["\u4e2d"] * 140), " ".join(["\U0001F363"] * 200)]
    seen, out = set(), []
    for t in texts:
        if t not in seen:
            seen.add(t)
            out.append(t)
    return out


def vectors_json(model: meaning_model.MeaningModel, texts: list[str], extra: Optional[dict] = None) -> dict:
    vs = model.vectors(texts)
    return {**(extra or {}), "texts": [{"text": t, "windows": len(model.windows(t)),
                                        "vector": [round(float(x), 7) for x in v]} for t, v in zip(texts, vs)]}


def tiny(out_dir: Path, screen: Path) -> None:
    """Made-up factors for AmikaCore's made-up screen (Fixtures/crisis_screen/tiny.bin): random, rank 2, under the
    adapter name that file holds (""), and the Python MeaningModel's vectors from the two on the parity texts."""
    header, t = meaning_model.read_container(screen.read_bytes(), meaning_model.SCREEN_MAGIC)
    c = header["config"]
    rng = np.random.default_rng(11)
    shapes = {"attention.self.query": (c["hidden"], c["hidden"]), "attention.self.key": (c["hidden"], c["hidden"]),
              "attention.self.value": (c["hidden"], c["hidden"]), "attention.output.dense": (c["hidden"], c["hidden"]),
              "intermediate.dense": (c["intermediate"], c["hidden"]), "output.dense": (c["hidden"], c["intermediate"])}
    adapter: dict[str, np.ndarray] = {"scale": np.array(2.0, np.float32)}
    for i in range(c["layers"]):
        for name, (rows, cols) in shapes.items():
            key = f"encoder.layer.{i}.{name}.weight"
            adapter[key + ".A"] = (rng.standard_normal((2, cols)) * 0.2).astype(np.float16)
            adapter[key + ".B"] = (rng.standard_normal((rows, 2)) * 0.2).astype(np.float16)
    data = build(adapter, header.get("adapter_sha256", ""), {"hidden": c["hidden"], "layers": c["layers"],
                                                            "intermediate": c["intermediate"]},
                 {"repo": "made-up", "revision": "tiny", "license": "mit"})
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "tiny_factors.bin").write_bytes(data)
    model = meaning_model.MeaningModel.recovered(screen, out_dir / "tiny_factors.bin")
    fixture = vectors_json(model, parity_texts(), {"screen_sha256": hashlib.sha256(screen.read_bytes()).hexdigest(),
                                                  "factors_sha256": hashlib.sha256(data).hexdigest()})
    (out_dir / "tiny_vectors.json").write_text(json.dumps(fixture, ensure_ascii=False, separators=(",", ":")) + "\n",
                                               encoding="utf-8")
    print(f"wrote {out_dir}: tiny_factors.bin ({len(data)} bytes) and tiny_vectors.json ({len(fixture['texts'])} texts)")


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("out", type=Path, help="the file to write, or with --tiny the folder")
    parser.add_argument("--tiny", action="store_true", help="AmikaCore's made-up factors (Fixtures/meaning)")
    parser.add_argument("--vectors", type=Path, default=None,
                        help="also write the parity texts' vectors from the screen file and these factors, and the base's")
    parser.add_argument("--screen", type=Path, default=None, help="with --vectors: the crisis screen's file")
    parser.add_argument("--base", type=Path, default=None, help="with --vectors: the base files (default: the Bridge's)")
    args = parser.parse_args(argv)
    if args.tiny:
        tiny(args.out, CORE_FIXTURES / "crisis_screen" / "tiny.bin")
        return 0
    data = shipped()
    tmp = args.out.with_name(args.out.name + ".part")
    tmp.write_bytes(data)
    tmp.replace(args.out)
    print(f"wrote {args.out} ({len(data)} bytes) sha256 {hashlib.sha256(data).hexdigest()}")
    if args.vectors:
        if args.screen is None:
            parser.error("--vectors needs --screen")
        texts = parity_texts()
        recovered = meaning_model.MeaningModel.recovered(args.screen, args.out)
        base = meaning_model.MeaningModel.base(args.base)
        fixture = vectors_json(recovered, texts, {"screen_sha256": crisis_model.sha256_of(args.screen),
                                                  "factors_sha256": hashlib.sha256(data).hexdigest()})
        base_vs = base.vectors(texts)
        rec = np.array([row["vector"] for row in fixture["texts"]], dtype=np.float32)
        fixture["recovered_vs_base_cosine_min"] = round(float((rec * base_vs).sum(1).min()), 7)
        args.vectors.write_text(json.dumps(fixture, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
        print(f"wrote {args.vectors}: {len(texts)} texts; recovered against base, lowest cosine "
              f"{fixture['recovered_vs_base_cosine_min']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
