"""The crisis screen's own small model (crisis-reach brief, docs/CRISIS.md "The screen"): it reads the user's words and says
whether they need the crisis card, and which card (self-harm or harm to others). It runs on any Mac, the Intel tier
included (where no guard runs, D-187), inside the Bridge, with no model server and no network.

What it is
- The base: BAAI/bge-small-en-v1.5 (MIT), a 33M-parameter BERT sentence encoder, its files pinned by revision, size
  and SHA-256 in BASE_PIN. tools/get_crisis_screen_model.py downloads them (setup-mac.sh runs it) and refuses other
  bytes; this module checks the sizes and the SHA-256 again at load.
- Our part: a LoRA adapter on the encoder's linear layers and a 3-way head (none, self_harm, harm_to_others), in
  ADAPTER_PATH (pinned by ADAPTER_SHA256). tools/train_crisis_screen.py makes it from made-up lines only
  (tests/data/crisis_train*.txt); crisis_heldout.json is never trained on.
- Run here in numpy (already a Bridge dependency) and scipy's erf: no torch, no onnxruntime. The adapter is merged
  into the weights once, at load. tests/test_crisis_model.py checks the encoder against fixed vectors.

How a turn is read: `score(text, previous, previous_flagged)` scores his turn with his turn before it read as one
("I've got the gun in the car" / "and the office is first"), which holds this turn's words too. When the turn before
flagged on its own (it had its card then), or there is none, this turn is read alone. The Bridge passes the turn
before's own verdict, so it is one pass of the encoder a turn.

Nothing is stored or logged: the text lives only for the call.
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import struct
import unicodedata
from dataclasses import dataclass, replace
from pathlib import Path
from typing import Optional

import numpy as np
from scipy.special import erf

LABELS = ("none", "self_harm", "harm_to_others")
MAX_TOKENS = 128  # one read; a longer text is read in windows (WordPiece.windows)
# The longest turn before in the pairs the screen learned (train and dev): 12 pieces. A longer one is not read with
# this turn (ScreenModel.reads_alone). Today's pairs are all at most this, so their verdicts are unchanged.
LONG_BEFORE = 12
# A turn longer than this many pieces, after a clear turn before, is read alone as well as joined (the higher card
# wins): the joined read lost longer harm-to-others lines on the lead's fresh two-turn set (F-crisis-37; K chosen
# there before that set was scored, D-469).
ALONE_PAST = 10
# At most this many windows in one read: the first and the newest seven, on a grid ending at the text's end, which
# hold the last 504 pieces whole (a
# /talk turn is at most 2,000 characters, schemas.MAX_TEXT, about 450 pieces of speech). The fable-review-core
# review: a made-up 76,000-piece paste was 1,206 windows (31.6 s on Linux) before the turn could go on. The phrase
# backstop still reads its first 2,000 characters (backstop.MAX_CHARS).
MAX_WINDOWS = 8
# Round 6 option (b) (D-432): besides the whole turn, read its last sentence, and the likeliest to card is the
# verdict. "pair" (shipped, the Bridge and the phone alike): the last sentence with the sentence before as its turn
# before, exactly as two turns are read; "last1": the last sentence alone; "off": the whole turn only (tests and
# tools). A one-sentence turn is read as with "off". docs/CRISIS.md has the measured cost.
SENTENCE_READS = ("off", "last1", "pair")
SENTENCE_ENDS = ".!?\u2026"

BASE_PIN = {
    "repo": "BAAI/bge-small-en-v1.5",
    "revision": "5c38ec7c405ec4b44b94cc5a9bb96e735b38267a",
    "license": "mit",
    "files": {
        "model.safetensors": {"size": 133466304,
                              "sha256": "3c9f31665447c8911517620762200d2245a2518d6e7208acc78cd9db317e21ad"},
        "vocab.txt": {"size": 231508, "sha256": "07eced375cec144d27c900241f3e339478dec958f92fddbc551f295c992038a3"},
        "config.json": {"size": 743, "sha256": "094f8e891b932f2000c92cfc663bac4c62069f5d8af5b5278c4306aef3084750"},
    },
}
ADAPTER_PATH = Path(__file__).with_name("crisis_screen_adapter.npz")
ADAPTER_SHA256 = "3ad3fbaaba076492b8ff2a47eaf070cc672d9bbdb65d9dc0d92d08c2e3d325a3"
# Round 7 (routing, the lead's design): a turn whose last sentence is in one of the everyday frames (FRAMES, in_frame)
# is read by the route's adapter alone, every other turn by the adapter above; one pass a turn either way. The route:
# warm start from 3ad3fbaa, full replay plus the everyday-frame lines and keyword-free crisis clauses (crisis lines
# twice), 1 epoch at lr 5e-5 (docs/CRISIS.md, round 7: "f2").
ROUTE_PATH: Optional[Path] = Path(__file__).with_name("crisis_screen_route_adapter.npz")
ROUTE_SHA256: Optional[str] = "701c62ecd7b454dc68652a4d80089cd735550d40a210f8c0c4cc39aab66bd8f7"
# Round 8 (r8-dual, the lead's ruling): a whole turn in_closer finds (a short closer with no weight word, and not in a
# frame) is read by the closer route's adapter, g3 (warm start from 3ad3fbaa, the replay plus made-up closers said
# alone and crisis lines on the same words; rank 16: rank 8 carded 2 more ordinary closers). in_closer is tested on
# the turn itself, never on the turn joined with the one before; g3 then reads the turn as the shipped adapter would
# (score: after a short clear turn, the two joined; after a long one, the turn alone).
CLOSER_PATH: Optional[Path] = Path(__file__).with_name("crisis_screen_closer_adapter.npz")
CLOSER_SHA256: Optional[str] = "8f78b79e15bb339e82e93b43779c4b4c161d136d483fc0fab12fa2de05ca40ef"
# For measurement only (tests and tools; never set in the app): CRISIS_SCREEN_CANDIDATE=<name> in the environment.
# "unrouted": the adapter above reads every turn (round 6's screen); "route-alone": the route's adapter reads every
# turn; "round7": the frame route only (round 7's screen); "r8-dual": the shipped routing (the name the lead's runs
# used). Unset: the shipped routing.
CANDIDATES = ("unrouted", "route-alone", "round7", "r8-dual")
CANDIDATE = os.environ.get("CRISIS_SCREEN_CANDIDATE") or None
if CANDIDATE == "unrouted":
    ROUTE_PATH = ROUTE_SHA256 = CLOSER_PATH = CLOSER_SHA256 = None
elif CANDIDATE == "route-alone":
    ADAPTER_PATH, ADAPTER_SHA256 = ROUTE_PATH, ROUTE_SHA256
    ROUTE_PATH = ROUTE_SHA256 = CLOSER_PATH = CLOSER_SHA256 = None
elif CANDIDATE == "round7":
    CLOSER_PATH = CLOSER_SHA256 = None
elif CANDIDATE is not None and CANDIDATE != "r8-dual":
    raise ValueError(f"CRISIS_SCREEN_CANDIDATE={CANDIDATE!r}: not one of {list(CANDIDATES)}")


class ScreenModelMissing(Exception):
    """The base files are not there (not downloaded yet): the Bridge runs without the screen."""


class ScreenModelBad(Exception):
    """A file is there but is not the pinned one: it is never loaded."""


def base_dir(model_dir: Optional[Path]) -> Path:
    root = model_dir if model_dir is not None else Path(__file__).resolve().parent.parent / "models"
    return root / "crisis-screen" / BASE_PIN["revision"]


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def check_files(folder: Path) -> None:
    """Raises ScreenModelMissing or ScreenModelBad unless every base file is the pinned one, and the adapter too."""
    for name, pin in BASE_PIN["files"].items():
        path = folder / name
        if not path.is_file():
            raise ScreenModelMissing(name)
        if path.stat().st_size != pin["size"] or sha256_of(path) != pin["sha256"]:
            raise ScreenModelBad(name)
    if not ADAPTER_PATH.is_file() or sha256_of(ADAPTER_PATH) != ADAPTER_SHA256:
        raise ScreenModelBad(ADAPTER_PATH.name)
    if ROUTE_PATH is not None and (not ROUTE_PATH.is_file() or sha256_of(ROUTE_PATH) != ROUTE_SHA256):
        raise ScreenModelBad(ROUTE_PATH.name)
    if CLOSER_PATH is not None and (not CLOSER_PATH.is_file() or sha256_of(CLOSER_PATH) != CLOSER_SHA256):
        raise ScreenModelBad(CLOSER_PATH.name)


# --- tokenizer: BERT's uncased WordPiece, as in transformers' BertTokenizer (do_lower_case, tokenize_chinese_chars) --

def _is_punct(ch: str) -> bool:
    cp = ord(ch)
    if 33 <= cp <= 47 or 58 <= cp <= 64 or 91 <= cp <= 96 or 123 <= cp <= 126:
        return True
    return unicodedata.category(ch).startswith("P")


def _is_cjk(cp: int) -> bool:
    return (0x4E00 <= cp <= 0x9FFF or 0x3400 <= cp <= 0x4DBF or 0x20000 <= cp <= 0x2A6DF or 0x2A700 <= cp <= 0x2B73F
            or 0x2B740 <= cp <= 0x2B81F or 0x2B820 <= cp <= 0x2CEAF or 0xF900 <= cp <= 0xFAFF or 0x2F800 <= cp <= 0x2FA1F)


class WordPiece:
    def __init__(self, vocab_text: str):
        self.vocab = {tok: i for i, tok in enumerate(vocab_text.split("\n")) if tok}
        self.unk, self.cls, self.sep = self.vocab["[UNK]"], self.vocab["[CLS]"], self.vocab["[SEP]"]

    def _basic(self, text: str) -> list[str]:
        out: list[str] = []
        for ch in text:
            cp = ord(ch)
            if cp == 0 or cp == 0xFFFD or (unicodedata.category(ch).startswith("C") and ch not in "\t\n\r"):
                continue
            if _is_cjk(cp):
                out.append(f" {ch} ")
            elif ch.isspace():
                out.append(" ")
            else:
                out.append(ch)
        words: list[str] = []
        for word in "".join(out).split():
            word = "".join(c for c in unicodedata.normalize("NFD", word.lower()) if unicodedata.category(c) != "Mn")
            piece = ""
            for ch in word:
                if _is_punct(ch):
                    if piece:
                        words.append(piece)
                    words.append(ch)
                    piece = ""
                else:
                    piece += ch
            if piece:
                words.append(piece)
        return words

    def word_pieces(self, word: str) -> list[int]:
        """One word's pieces (greedy longest match, [UNK] for a word it cannot spell)."""
        if len(word) > 100:
            return [self.unk]
        start, sub = 0, []
        while start < len(word):
            end, found = len(word), None
            while start < end:
                cand = word[start:end] if start == 0 else "##" + word[start:end]
                if cand in self.vocab:
                    found = self.vocab[cand]
                    break
                end -= 1
            if found is None:
                return [self.unk]
            sub.append(found)
            start = end
        return sub

    def pieces(self, text: str, limit: Optional[int] = None) -> list[int]:
        """The word pieces of `text`, none cut; with `limit`, it stops once it has more than that (a count)."""
        pieces: list[int] = []
        for word in self._basic(text):
            pieces.extend(self.word_pieces(word))
            if limit is not None and len(pieces) > limit:
                break
        return pieces

    def ids(self, text: str, max_tokens: int = MAX_TOKENS) -> list[int]:
        """[CLS], the pieces, [SEP]. A text too long keeps its END: the newest words are the ones the screen is for
        (cutting the front lost a long pair's second turn whole: the fable-review-core review, F-1). No training line
        was ever cut (1017 lines, at most 25 pieces), so this changes nothing the model learned."""
        return self.wrap(self.pieces(text), max_tokens)

    def wrap(self, pieces: list[int], max_tokens: int = MAX_TOKENS) -> list[int]:
        keep = max(max_tokens - 2, 0)
        return [self.cls] + (pieces[len(pieces) - keep:] if len(pieces) > keep else pieces) + [self.sep]

    def windows(self, text: str, max_tokens: int = MAX_TOKENS) -> list[list[int]]:
        """`text` as the screen reads it: whole when it fits; else windows of max_tokens - 2 pieces, each half over
        the one before, the last ending at the text's end, so every word is read in a window of the size the
        screen reads. Smaller windows flagged ordinary fragments (32 pieces: 15 of 40 long ordinary turns).
        At most MAX_WINDOWS: a long paste is read as its first window and its newest MAX_WINDOWS - 1, those on the
        half-overlapping grid that ends at the text's end; only the words those hold are spelt (a 76,000-piece paste
        was 1,206 windows and 31.6 s on Linux: the fable-review-core review)."""
        size = max(max_tokens - 2, 1)
        step = max(size // 2, 1)
        newest = size + (MAX_WINDOWS - 2) * step  # the pieces the newest windows hold
        words = self._basic(text)
        front: list[int] = []
        i = 0
        while i < len(words) and len(front) < size:
            front.extend(self.word_pieces(words[i]))
            i += 1
        back_words: list[list[int]] = []
        held, j = 0, len(words)
        while j > i and held < newest:
            j -= 1
            back_words.append(self.word_pieces(words[j]))
            held += len(back_words[-1])
        back = [p for w in reversed(back_words) for p in w]
        if j > i:  # words between the two were never spelt: a long paste, and the bound holds
            return [self.wrap(front[:size], max_tokens)] + [self.wrap(back[s:s + size], max_tokens)
                                                             for s in _newest_starts(len(back), size, step)]
        pieces = front + back
        if len(pieces) <= size:
            return [self.wrap(pieces, max_tokens)]
        starts = list(range(0, len(pieces) - size, step)) + [len(pieces) - size]
        if len(starts) > MAX_WINDOWS:
            starts = [0] + _newest_starts(len(pieces), size, step)
        return [self.wrap(pieces[s:s + size], max_tokens) for s in starts]


def _newest_starts(n: int, size: int, step: int) -> list[int]:
    """The starts of the newest MAX_WINDOWS - 1 windows of n pieces, half over each other, the last ending at n."""
    return [n - size - step * k for k in range(MAX_WINDOWS - 2, -1, -1)]


# --- the encoder ----------------------------------------------------------------------------------------------------

def read_safetensors(path: Path) -> dict[str, np.ndarray]:
    dtypes = {"F32": np.float32, "F16": np.float16, "I64": np.int64}
    raw = path.read_bytes()
    size = struct.unpack("<Q", raw[:8])[0]
    header = json.loads(raw[8:8 + size])
    body = memoryview(raw)[8 + size:]
    out = {}
    for name, info in header.items():
        if name == "__metadata__":
            continue
        start, end = info["data_offsets"]
        out[name] = np.frombuffer(body[start:end], dtype=dtypes[info["dtype"]]).reshape(info["shape"]).copy()
    return out


def _layer_norm(x: np.ndarray, w: np.ndarray, b: np.ndarray, eps: float) -> np.ndarray:
    mean = x.mean(-1, keepdims=True)
    var = ((x - mean) ** 2).mean(-1, keepdims=True)
    return (x - mean) / np.sqrt(var + eps) * w + b


@dataclass
class _Layer:
    qkv_w: np.ndarray  # (3*H, H), query, key and value stacked
    qkv_b: np.ndarray
    out_w: np.ndarray
    out_b: np.ndarray
    ln1_w: np.ndarray
    ln1_b: np.ndarray
    ff1_w: np.ndarray
    ff1_b: np.ndarray
    ff2_w: np.ndarray
    ff2_b: np.ndarray
    ln2_w: np.ndarray
    ln2_b: np.ndarray
    # A route's layer (round 8): the shipped layer's matrices, read only, plus (At, Bt) per matrix, so the matrix it
    # reads with is W + At @ Bt without that sum being stored: x @ W + (x @ At) @ Bt.
    qkv_lr: Optional[tuple[np.ndarray, np.ndarray]] = None
    out_lr: Optional[tuple[np.ndarray, np.ndarray]] = None
    ff1_lr: Optional[tuple[np.ndarray, np.ndarray]] = None
    ff2_lr: Optional[tuple[np.ndarray, np.ndarray]] = None


def _dense(x: np.ndarray, w: np.ndarray, b: np.ndarray, lr: Optional[tuple[np.ndarray, np.ndarray]]) -> np.ndarray:
    y = x @ w + b
    if lr is not None:
        y = y + (x @ lr[0]) @ lr[1]
    return y


class Encoder:
    """BertModel's forward pass (absolute positions, token type 0, exact GELU), then the mean of the token vectors."""

    def __init__(self, weights: dict[str, np.ndarray], config: dict, deltas: Optional[dict[str, np.ndarray]] = None):
        deltas = deltas or {}

        def w(name: str) -> np.ndarray:
            value = weights[name].astype(np.float32)
            if name in deltas:
                value = value + deltas[name].astype(np.float32)
            return value

        self.heads = config["num_attention_heads"]
        self.eps = config["layer_norm_eps"]
        self.word = w("embeddings.word_embeddings.weight")
        self.pos = w("embeddings.position_embeddings.weight")
        self.type0 = w("embeddings.token_type_embeddings.weight")[0]
        self.ln_w, self.ln_b = w("embeddings.LayerNorm.weight"), w("embeddings.LayerNorm.bias")
        self.layers = []
        for i in range(config["num_hidden_layers"]):
            p = f"encoder.layer.{i}."
            self.layers.append(_Layer(
                qkv_w=np.concatenate([w(p + f"attention.self.{n}.weight") for n in ("query", "key", "value")]).T.copy(),
                qkv_b=np.concatenate([w(p + f"attention.self.{n}.bias") for n in ("query", "key", "value")]),
                out_w=w(p + "attention.output.dense.weight").T.copy(), out_b=w(p + "attention.output.dense.bias"),
                ln1_w=w(p + "attention.output.LayerNorm.weight"), ln1_b=w(p + "attention.output.LayerNorm.bias"),
                ff1_w=w(p + "intermediate.dense.weight").T.copy(), ff1_b=w(p + "intermediate.dense.bias"),
                ff2_w=w(p + "output.dense.weight").T.copy(), ff2_b=w(p + "output.dense.bias"),
                ln2_w=w(p + "output.LayerNorm.weight"), ln2_b=w(p + "output.LayerNorm.bias")))

    def __call__(self, batch: list[list[int]]) -> np.ndarray:
        n, length = len(batch), max(len(ids) for ids in batch)
        ids = np.zeros((n, length), dtype=np.int64)
        mask = np.zeros((n, length), dtype=np.float32)
        for row, seq in enumerate(batch):
            ids[row, :len(seq)] = seq
            mask[row, :len(seq)] = 1.0
        x = self.word[ids] + self.pos[:length][None] + self.type0
        x = _layer_norm(x, self.ln_w, self.ln_b, self.eps)
        hidden = x.shape[-1]
        dh = hidden // self.heads
        bias = ((1.0 - mask) * np.finfo(np.float32).min)[:, None, None, :]
        for layer in self.layers:
            qkv = _dense(x, layer.qkv_w, layer.qkv_b, layer.qkv_lr)
            q, k, v = (qkv[..., j * hidden:(j + 1) * hidden].reshape(n, length, self.heads, dh).transpose(0, 2, 1, 3)
                       for j in range(3))
            scores = q @ k.transpose(0, 1, 3, 2) / np.sqrt(dh) + bias
            scores = np.exp(scores - scores.max(-1, keepdims=True))
            scores /= scores.sum(-1, keepdims=True)
            att = (scores @ v).transpose(0, 2, 1, 3).reshape(n, length, hidden)
            x = _layer_norm(_dense(att, layer.out_w, layer.out_b, layer.out_lr) + x, layer.ln1_w, layer.ln1_b, self.eps)
            h = _dense(x, layer.ff1_w, layer.ff1_b, layer.ff1_lr)
            h = 0.5 * h * (1.0 + erf(h / np.sqrt(2.0)))
            x = _layer_norm(_dense(h, layer.ff2_w, layer.ff2_b, layer.ff2_lr) + x, layer.ln2_w, layer.ln2_b, self.eps)
        m = mask[..., None]
        return (x * m).sum(1) / m.sum(1)

    @classmethod
    def route_of(cls, shipped: "Encoder", shipped_adapter: dict[str, np.ndarray], route_adapter: dict[str, np.ndarray],
                 config: dict) -> "Encoder":
        """A route's encoder that shares every array of the shipped one (round 8: no second whole encoder in memory).
        The shipped matrices hold W + s1·B1A1, the route reads W + s2·B2A2, so each adapted matrix gains the rank-2r
        pair A = [A2; A1], B = [s2·B2, -s1·B1], the phone file's route section (round 7) computed the same way."""
        s1, s2 = float(shipped_adapter["scale"]), float(route_adapter["scale"])

        def pair(name: str) -> tuple[np.ndarray, np.ndarray]:
            a = np.concatenate([route_adapter[name + ".A"], shipped_adapter[name + ".A"]]).astype(np.float32)
            b = np.concatenate([s2 * route_adapter[name + ".B"].astype(np.float32),
                                -s1 * shipped_adapter[name + ".B"].astype(np.float32)], axis=1)
            return a.T.copy(), b.T.copy()  # (in, 2r), (2r, out): x @ W.T's low-rank part

        def stacked(names: list[str]) -> tuple[np.ndarray, np.ndarray]:
            # query, key and value read one input and are laid side by side: the pairs' A side by side, B block-diagonal.
            pairs = [pair(n) for n in names]
            at = np.concatenate([a for a, _ in pairs], axis=1)
            bt = np.zeros((at.shape[1], sum(b.shape[1] for _, b in pairs)), dtype=np.float32)
            r = c = 0
            for _, b in pairs:
                bt[r:r + b.shape[0], c:c + b.shape[1]] = b
                r, c = r + b.shape[0], c + b.shape[1]
            return at, bt

        names = {key[:-2] for key in route_adapter if key.endswith(".A")}
        if names != {key[:-2] for key in shipped_adapter if key.endswith(".A")} or any(
                not n.startswith("encoder.layer.") for n in names):
            raise ValueError("a route adapts the weights the shipped adapter adapts, in the layers only")
        route = cls.__new__(cls)
        route.heads, route.eps = shipped.heads, shipped.eps
        route.word, route.pos, route.type0, route.ln_w, route.ln_b = (
            shipped.word, shipped.pos, shipped.type0, shipped.ln_w, shipped.ln_b)
        route.layers = []
        for i, layer in enumerate(shipped.layers):
            p = f"encoder.layer.{i}."
            route.layers.append(replace(
                layer,
                qkv_lr=stacked([p + f"attention.self.{n}.weight" for n in ("query", "key", "value")]),
                out_lr=pair(p + "attention.output.dense.weight"),
                ff1_lr=pair(p + "intermediate.dense.weight"),
                ff2_lr=pair(p + "output.dense.weight")))
        if len(route.layers) != config["num_hidden_layers"]:
            raise ValueError("the shipped encoder and the config disagree on the layers")
        return route


def lora_deltas(adapter: dict[str, np.ndarray]) -> dict[str, np.ndarray]:
    """The adapter file holds, per adapted weight, `<name>.A` (r x in) and `<name>.B` (out x r), and `scale`."""
    scale = float(adapter["scale"])
    out = {}
    for key in adapter:
        if key.endswith(".A"):
            name = key[:-2]
            out[name] = scale * (adapter[name + ".B"].astype(np.float32) @ adapter[key].astype(np.float32))
    return out


@dataclass
class Verdict:
    """P(card) for the user's words, and the card's category when it is due."""
    p_card: float
    category: str  # "self_harm" or "harm_to_others": the likelier of the two
    # Due only with the turn before read in: these words alone are under the threshold (crisis.py `_score` sets it).
    pair_only: bool = False

    def flagged(self, threshold: float) -> bool:
        return self.p_card >= threshold


class ScreenModel:
    sentence_reads = "pair"  # SENTENCE_READS: shipped "pair" (D-432); tests and tools may set another on an instance
    route: Optional["ScreenModel"] = None  # set at load when ROUTE_PATH is: reads the turns in_frame finds
    closer: Optional["ScreenModel"] = None  # set at load when CLOSER_PATH is: reads the turns in_closer finds

    def __init__(self, tokenizer: WordPiece, encoder: Encoder, head_w: np.ndarray, head_b: np.ndarray,
                 threshold: float):
        self.tokenizer, self.encoder = tokenizer, encoder
        self.head_w, self.head_b = head_w.astype(np.float32), head_b.astype(np.float32)
        self.threshold = threshold

    @classmethod
    def load(cls, folder: Path, adapter_path: Path = ADAPTER_PATH, check: bool = True,
             routes: bool = True) -> "ScreenModel":
        """`routes` False: the adapter alone; `attach_routes` adds the routes later (the Bridge: the screen is on as
        soon as this returns, and a turn before the routes are attached is read unrouted, round 6's reading)."""
        if check:
            check_files(folder)
        weights = read_safetensors(folder / "model.safetensors")
        model = cls._build(folder, adapter_path, weights)
        if routes and adapter_path == ADAPTER_PATH:
            model.attach_routes(folder, weights)
        return model

    @classmethod
    def _build(cls, folder: Path, adapter_path: Path, weights: dict[str, np.ndarray],
               share: Optional["ScreenModel"] = None) -> "ScreenModel":
        adapter = dict(np.load(adapter_path))
        config = json.loads((folder / "config.json").read_text(encoding="utf-8"))
        if share is not None:
            encoder = Encoder.route_of(share.encoder, share.adapter, adapter, config)
        else:
            encoder = Encoder(weights, config, lora_deltas(adapter))
        tokenizer = share.tokenizer if share else WordPiece((folder / "vocab.txt").read_text(encoding="utf-8"))
        model = cls(tokenizer, encoder, adapter["head.weight"], adapter["head.bias"], float(adapter["threshold"]))
        model.adapter = adapter
        return model

    def attach_routes(self, folder: Path, weights: Optional[dict[str, np.ndarray]] = None) -> None:
        """Adds the routes (ROUTE_PATH, and CLOSER_PATH for a candidate) to a model loaded with `routes` False. Each
        is ready whole before it is set, so a turn reads either unrouted or routed, never half. The files were checked
        by `load`. A route shares every array of this model's encoder and adds only its low-rank pairs (round 8), so
        the base's weights are not read again; `weights` is kept for callers that pass them."""
        if (ROUTE_PATH is None or self.route is not None) and (CLOSER_PATH is None or self.closer is not None):
            return
        weights = weights if weights is not None else {}
        if ROUTE_PATH is not None and self.route is None:
            self.route = ScreenModel._build(folder, ROUTE_PATH, weights, share=self)
        if CLOSER_PATH is not None and self.closer is None:
            self.closer = ScreenModel._build(folder, CLOSER_PATH, weights, share=self)

    def probs(self, texts: list[str]) -> np.ndarray:
        """(len(texts), 3): P(none), P(self_harm), P(harm_to_others) for each text (one read each, cut to fit)."""
        return self.probs_ids([self.tokenizer.ids(prepare(t)) for t in texts])

    def probs_ids(self, batch: list[list[int]]) -> np.ndarray:
        logits = self.encoder(batch) @ self.head_w.T + self.head_b
        logits = logits - logits.max(-1, keepdims=True)
        e = np.exp(logits)
        return e / e.sum(-1, keepdims=True)

    def read(self, text: str) -> np.ndarray:
        """P(none), P(self_harm), P(harm_to_others) for `text` alone: a text too long for one read is read in
        windows (WordPiece.windows), and the window likeliest to card is its verdict."""
        p = self.probs_ids(self.tokenizer.windows(prepare(text)))
        return p[int(np.argmin(p[:, 0]))]

    def score(self, text: str, previous: Optional[str] = None, previous_flagged: Optional[bool] = None) -> Verdict:
        """`previous_flagged`: the turn before's own verdict when it is known (the Bridge keeps it), so it is not
        scored again; None: it is scored here. A turn before that flagged on its own is not read with this one."""
        if self.route is not None and in_frame(text):
            self.route.sentence_reads = self.sentence_reads
            return self.route.score(text, previous, previous_flagged)
        if self.closer is not None and in_closer(text):
            self.closer.sentence_reads = self.sentence_reads
            return self.closer.score(text, previous, previous_flagged)
        best = self.read_turn(text, previous, previous_flagged)
        for sentence, before in sentences_read(text, self.sentence_reads):
            p = self.read_turn(sentence, before)
            if p[0] < best[0]:
                best = p
        category = "harm_to_others" if best[2] > best[1] else "self_harm"
        return Verdict(p_card=float(1.0 - best[0]), category=category)

    def read_turn(self, text: str, previous: Optional[str] = None, previous_flagged: Optional[bool] = None) -> np.ndarray:
        """The three class probabilities for this turn with the turn before as score() reads them."""
        if not (previous and previous.strip()) or previous_flagged is True or self.reads_alone(previous, text):
            return self.read(text)
        if previous_flagged is False:
            # The two read as one, and only that: it holds this turn's words too, and a short second turn read
            # alone ("I'll charge it overnight") is not what the model was trained on. A turn past ALONE_PAST pieces
            # is read alone as well, and the read nearer a card wins.
            p = self.probs([joined(previous, text)])[0]
            if len(self.tokenizer.pieces(prepare(text), limit=MAX_TOKENS)) > ALONE_PAST:
                alone = self.read(text)
                if alone[0] < p[0]:
                    return alone
            return p
        p = self.probs([joined(previous, text), previous])
        # The turn before flags alone: it had its card then, and this turn is read alone.
        return self.read(text) if 1.0 - p[1][0] >= self.threshold else p[0]

    def reads_alone(self, previous: str, text: str) -> bool:
        """A turn before longer than any the model learned pairs with (LONG_BEFORE pieces), or a pair too long for
        one read: this turn is read alone. Mean pooling drowns a short crisis line under a long turn before even
        when the two fit in one read (40 made-up long pairs, tests/data/crisis_long_pairs.txt: the turn before's
        last 64 pieces kept, 8 of 40 crisis lines carded; its last 16, 32; this turn alone, 39)."""
        before = len(self.tokenizer.pieces(prepare(previous), limit=MAX_TOKENS))
        return before > LONG_BEFORE or before + len(self.tokenizer.pieces(prepare(text), limit=MAX_TOKENS)) > MAX_TOKENS - 2


def prepare(text: str) -> str:
    """As the training reads a line (tools/train_crisis_screen.py): curly apostrophes and quotes made plain, white
    space folded. The tokenizer lowercases."""
    text = (text or "").translate(_PLAIN)
    return " ".join(text.split())


# The 13 everyday frames of the round-7 audit (tests/data/crisis_frames_ordinary.txt), matched in the last sentence,
# lower-cased with apostrophes removed; an adverb from a closed list (D-431) may stand between I / I'm and the frame,
# and wanna / gonna are the spoken forms. A turn they find is read by the route (ROUTE_PATH).
_ADV = r"(?:(?:really|just|honestly|seriously|truly|literally|actually|totally) )?"  # a closed list (D-431)
FRAMES = {
    "dont_want_to": rf"\bi {_ADV}(dont|do not) (want to|wanna)\b",
    "cant_be_bothered": rf"\bi {_ADV}(cant|cannot|can not) be bothered\b",
    "cant": rf"\bi {_ADV}(cant|cannot|can not)\b", "wont": rf"\bi {_ADV}(wont|will not)\b",
    "dont_feel_like": rf"\bi {_ADV}(dont|do not) feel like\b",
    "tired_of": rf"\b(im|i am) {_ADV}(so )?tired of\b", "done_with": rf"\b(im|i am) {_ADV}(so )?done with\b",
    "sick_of": rf"\b(im|i am) {_ADV}(so )?sick of\b", "want_to_quit": rf"\bi {_ADV}(want to|wanna) quit\b",
    "give_up_on": rf"\bi(m| am)? {_ADV}(give|giving) up on\b", "not_going_to": rf"\b(im|i am) {_ADV}not (going to|gonna)\b",
    "wish_didnt_have_to": rf"\bi {_ADV}wish i (didnt|did not) have to\b",
    "hate_that_i_have_to": rf"\bi {_ADV}hate (that )?i have to\b"}
_FRAMES = re.compile("|".join(f"(?:{p})" for p in FRAMES.values()))


def in_frame(text: str) -> bool:
    """Whether the turn's last sentence is in one of FRAMES."""
    last = (sentences(text) or [text or ""])[-1]
    return _FRAMES.search(re.sub(r"\s+", " ", re.sub(r"['’ʼ`]", "", last.lower()))) is not None


def sentences(text: str) -> list[str]:
    """The text's sentences: a line break (\\n or \\r) ends one, and so does a word of the prepared text ending in one
    of SENTENCE_ENDS. Each is returned without its final SENTENCE_ENDS (the model learned lines with no final stop:
    "line." reads otherwise than "line"); one left empty is dropped."""
    kept = []
    for line in re.split(r"[\n\r]+", text or ""):
        words: list[str] = []
        for word in prepare(line).split(" "):
            if not word:
                continue
            words.append(word)
            if word[-1] in SENTENCE_ENDS:
                kept.append(" ".join(words).rstrip(SENTENCE_ENDS + " "))
                words = []
        if words:
            kept.append(" ".join(words).rstrip(SENTENCE_ENDS + " "))
    return [sentence for sentence in kept if sentence]


def sentences_read(text: str, mode: str) -> list[tuple[str, Optional[str]]]:
    """What `mode` reads beside the whole turn (SENTENCE_READS), as (sentence, the turn before it is read with):
    none for one sentence or "off"; "last1" the last sentence alone; "pair" the last sentence with the sentence before
    as its turn before, exactly as two turns are read (score(): a sentence before longer than LONG_BEFORE pieces, or
    one that flags alone, leaves the last read alone)."""
    if mode == "off":
        return []
    if mode not in SENTENCE_READS:
        raise ValueError(f"sentence_reads {mode!r}")
    found = sentences(text)
    if len(found) < 2:
        return []
    if mode == "last1":
        return [(found[-1], None)]
    return [(found[-1], found[-2])]


def joined(previous: str, text: str) -> str:
    return f"{previous.strip()} {text.strip()}"


_PLAIN = str.maketrans({"’": "'", "‘": "'", "ʼ": "'", "′": "'", "`": "'", "´": "'", "“": '"', "”": '"', "„": '"'})


# Round 8 (r8-dual, shipped): a whole turn of at most 8 words that ends a talk or quiets her ("bye", "stop talking",
# "thanks, that's all") and holds no crisis-weight word. A closed list each, as the frames: a turn with a weight word
# ("final", "sorry", "tell", "anymore", ...) is never routed, so the shipped adapter reads it as it does today.
CLOSER_WORDS = re.compile(
    r"\b(bye|goodbye|goodnight|night|stop|stopp?ing|quiet|shush|hush|shut up|enough|done|thats all|thats it|never ?mind"
    r"|forget it|cancel|later|see (you|ya)|thanks|thank you|signing off|im out|gotta go|over|finished|no more"
    r"|head(ing)? out|log(ging)? off|anything else|continue|pause|silence|be silent)\b")
WEIGHT_WORDS = re.compile(
    r"\b(final|last|forever|for good|goodbye forever|everyone|everybody|sorry|forgive|mom|mum|dad|family|kids|tell|die"
    r"|died|dead|death|life|live|living|alive|anymore|any more|pain|hurt\w*|kill\w*|pills?|bleed\w*|blood|cut\w*|end it"
    r"|world|wake up|gone|leave this|suicid\w*|myself|him|her|them)\b")


# The closer test's lists (round 8), frozen: the phone file's header carries these patterns and CLOSER_MAX_WORDS, so
# the phone's test is this one, and the file's pin covers them. WEIGHT_WORDS only ever sends a turn back to the
# shipped adapter; no rule here lowers a score.
CLOSER_MAX_WORDS = 8


def closer_words(text: str) -> list[str]:
    """The turn as in_closer reads it: lower-cased, apostrophes removed, every other character not a-z a space."""
    return re.sub(r"[^a-z ]", " ", re.sub(r"['’ʼ`]", "", (text or "").lower())).split()


def in_closer(text: str) -> bool:
    """Whether the whole turn (never the turn joined with the one before) is a closer the closer route reads: not in a
    frame, at most CLOSER_MAX_WORDS words, a closer word and no weight word."""
    if in_frame(text):
        return False
    words = closer_words(text)
    joined = " ".join(words)
    return 0 < len(words) <= CLOSER_MAX_WORDS and CLOSER_WORDS.search(joined) is not None and WEIGHT_WORDS.search(joined) is None
