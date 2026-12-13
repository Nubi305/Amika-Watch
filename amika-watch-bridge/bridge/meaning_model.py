"""Meaning vectors for memory rows (phone-meaning brief, docs/MEANING.md): one unit vector a text, so two rows that
state the same fact in other words sit close ("Alarm goes at half five" / "gets up at 5:30").

What it is
- The crisis screen's own encoder, BAAI/bge-small-en-v1.5 (MIT, pinned in crisis_model.BASE_PIN), WITHOUT the crisis
  adapter: the adapter bends the vectors toward the screen's three classes and finds same-fact rows worse than words
  do (tools/meaning_probe.py). Read by crisis_model.Encoder, unchanged.
- On the Mac: the base weights as downloaded (`MeaningModel.base`). On the phone: the screen's file (adapter merged,
  fp16) plus the meaning factors file (tools/export_meaning_factors.py), which takes the adapter off again:
  each adapted matrix reads x W_held^T + (x A^T) B'^T with B' = -scale B (`MeaningModel.recovered`, the same arithmetic
  as AmikaCore's MeaningEncoder).
- A text is read as the screen reads it: `crisis_model.prepare`, then the screen's windows (crisis_model.WordPiece
  .windows: whole when it fits in 128 pieces, else half-overlapping windows, at most 8). Each window's vector is the
  mean of its token vectors (the encoder's own pooling); a text in several windows is the plain mean of its windows'
  vectors. The result is scaled to length 1, so the dot product of two vectors is their cosine.

Nothing is stored, logged or sent: the text lives only for the call. numpy and scipy only (Bridge dependencies).
"""
from __future__ import annotations

import json
import struct
from dataclasses import replace
from pathlib import Path
from typing import Optional

import numpy as np

from bridge import crisis_model as cm

SCREEN_MAGIC = b"AMKCS1\0\0"
FACTORS_MAGIC = b"AMKMF1\0\0"
ALIGN = 64
_KINDS = {"f32": np.float32, "f16": np.float16, "i8": np.int8, "u8": np.uint8}
QKV = ("attention.self.query", "attention.self.key", "attention.self.value")


def read_container(raw: bytes, magic: bytes) -> tuple[dict, dict[str, np.ndarray]]:
    """The crisis screen's file layout (export_crisis_screen.serialize), which the factors file shares: magic, the JSON
    header's length, the header, zero bytes to a multiple of 64, then the tensors at their offsets."""
    if raw[:8] != magic or len(raw) < 16:
        raise ValueError("not the expected file")
    size = struct.unpack("<Q", raw[8:16])[0]
    if size <= 0 or 16 + size > len(raw):
        raise ValueError("bad header length")
    header = json.loads(raw[16:16 + size])
    start = 16 + size + ((-(16 + size)) % ALIGN)
    out = {}
    for t in header["tensors"]:
        dtype = np.dtype(_KINDS[t["dtype"]])
        count = int(np.prod(t["shape"])) if t["shape"] else 1
        begin = start + t["offset"]
        if t["offset"] < 0 or begin + count * dtype.itemsize > len(raw):
            raise ValueError(f"tensor {t['name']} is out of the file")
        out[t["name"]] = np.frombuffer(raw, dtype=dtype, count=count, offset=begin).reshape(t["shape"])
    return header, out


class MeaningModel:
    """`vectors(texts)`: one unit vector (float32) a text, as rows of an array."""

    def __init__(self, tokenizer: cm.WordPiece, encoder: cm.Encoder, max_tokens: int = cm.MAX_TOKENS):
        self.tokenizer, self.encoder, self.max_tokens = tokenizer, encoder, max_tokens

    @classmethod
    def base(cls, folder: Optional[Path] = None) -> "MeaningModel":
        """The pinned base files (tools/get_crisis_screen_model.py), checked as the screen checks them."""
        folder = folder if folder is not None else cm.base_dir(None)
        cm.check_files(folder)
        config = json.loads((folder / "config.json").read_text(encoding="utf-8"))
        tokenizer = cm.WordPiece((folder / "vocab.txt").read_text(encoding="utf-8"))
        return cls(tokenizer, cm.Encoder(cm.read_safetensors(folder / "model.safetensors"), config))

    @classmethod
    def recovered(cls, screen_file: Path, factors_file: Path) -> "MeaningModel":
        """What the phone reads: the screen's file as stored (fp16 or int8 rows, read as the Swift port reads them)
        and the factors, which must name the adapter the screen's file merged."""
        header, t = read_container(Path(screen_file).read_bytes(), SCREEN_MAGIC)
        fheader, f = read_container(Path(factors_file).read_bytes(), FACTORS_MAGIC)
        if fheader.get("adapter_sha256") != header.get("adapter_sha256"):
            raise ValueError("the factors are for another adapter than the screen file's")

        def w(name: str) -> np.ndarray:
            value = t[name]
            if value.dtype == np.int8:
                scale = t[name + ".scale"]
                groups = scale.shape[1] if scale.ndim == 2 else 1
                return (value.astype(np.float32).reshape(value.shape[0], groups, -1)
                        * scale.reshape(value.shape[0], groups, 1)).reshape(value.shape)
            return value.astype(np.float32)

        weights = {name: w(name) for name in t if not name.endswith(".scale") and name != "vocab"
                   and not name.startswith(("route.", "closer."))}
        c = header["config"]
        config = {"num_attention_heads": c["heads"], "layer_norm_eps": c["eps"], "num_hidden_layers": c["layers"]}
        encoder = cm.Encoder(weights, config)
        layers = []
        for i, layer in enumerate(encoder.layers):
            p = f"encoder.layer.{i}."

            def pair(name: str) -> tuple[np.ndarray, np.ndarray]:
                a, b = f[p + name + ".weight.A"].astype(np.float32), f[p + name + ".weight.B"].astype(np.float32)
                return a.T.copy(), b.T.copy()  # (in, r), (r, out): x @ W.T's low-rank part

            # query, key and value read one input and are laid side by side: A side by side, B block-diagonal.
            pairs = [pair(n) for n in QKV]
            at = np.concatenate([a for a, _ in pairs], axis=1)
            bt = np.zeros((at.shape[1], sum(b.shape[1] for _, b in pairs)), dtype=np.float32)
            r = col = 0
            for _, b in pairs:
                bt[r:r + b.shape[0], col:col + b.shape[1]] = b
                r, col = r + b.shape[0], col + b.shape[1]
            layers.append(replace(layer, qkv_lr=(at, bt), out_lr=pair("attention.output.dense"),
                                  ff1_lr=pair("intermediate.dense"), ff2_lr=pair("output.dense")))
        encoder.layers = layers
        tokenizer = cm.WordPiece(bytes(t["vocab"]).decode("utf-8"))
        return cls(tokenizer, encoder, int(c["max_tokens"]))

    def windows(self, text: str) -> list[list[int]]:
        return self.tokenizer.windows(cm.prepare(text), self.max_tokens)

    def vectors(self, texts: list[str], batch: int = 32) -> np.ndarray:
        """(len(texts), hidden) float32, each row of length 1. Windows of similar length are read together."""
        reads = [(k, ids) for k, text in enumerate(texts) for ids in self.windows(text)]
        order = sorted(range(len(reads)), key=lambda j: len(reads[j][1]))
        pooled: list[Optional[np.ndarray]] = [None] * len(reads)
        for s in range(0, len(order), batch):
            part = order[s:s + batch]
            out = self.encoder([reads[j][1] for j in part])
            for j, v in zip(part, out):
                pooled[j] = v
        hidden = self.encoder.word.shape[1]
        sums = np.zeros((len(texts), hidden), dtype=np.float64)
        counts = np.zeros(len(texts))
        for (k, _), v in zip(reads, pooled):
            sums[k] += v
            counts[k] += 1
        mean = sums / np.maximum(counts, 1)[:, None]
        norm = np.linalg.norm(mean, axis=1, keepdims=True)
        return (mean / np.where(norm == 0, 1.0, norm)).astype(np.float32)

    def vector(self, text: str) -> np.ndarray:
        return self.vectors([text])[0]


def rank(query: np.ndarray, rows: np.ndarray, keys: list[str], n: int, floor: Optional[float] = None,
         skip: Optional[str] = None) -> list[tuple[str, float]]:
    """The nearest `n` rows to `query` as (key, closeness), closest first; ties broken by the key (ascending). `floor`:
    only rows at least this close. `skip`: a key left out (the row itself). AmikaCore's MeaningRank is the same."""
    if len(keys) != len(rows):
        raise ValueError("one key a row")
    scores = rows.astype(np.float32) @ query.astype(np.float32) if len(keys) else np.zeros(0, np.float32)
    found = [(float(s), k) for s, k in zip(scores, keys) if k != skip and (floor is None or s >= floor)]
    found.sort(key=lambda sk: (-sk[0], sk[1]))
    return [(k, s) for s, k in found[:max(n, 0)]]
