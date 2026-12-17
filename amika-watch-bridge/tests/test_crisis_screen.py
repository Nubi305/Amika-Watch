"""The crisis screen's own model (crisis-reach brief, bridge/crisis_model.py, docs/CRISIS.md "The screen").

The numpy encoder and tokenizer are checked against a plain reference written here; the Bridge's use of the screen
with a fake model: the card for harm to others, and a flagged text books no reminder, sends no message, keeps no
note and approves no parked call. The real model's scores on the held-out set run only where its files are
(CRISIS_SCREEN_DIR). All lines are made up."""
from __future__ import annotations

import asyncio
import json
import logging
import struct
import sys
import threading
import time
import types
from pathlib import Path

import numpy as np
import re

import pytest
from fastapi.testclient import TestClient

from bridge import crisis, crisis_model
from bridge.crisis import CrisisScreen, Screening
from bridge.crisis_model import Encoder, ScreenModel, Verdict, WordPiece
from test_crisis import TALK, EchoBrain, FakeGuard, with_guard  # noqa: F401 (with_guard: a fixture)

DATA = Path(__file__).resolve().parent / "data"


# --- a fake screen model --------------------------------------------------------------------------------------------

class FakeScreenModel:
    """Flags marker words: `self_harm` and `harm_to_others` sets. Records what it was asked. `delay`: seconds.
    `gate`: a threading.Event the read waits on (at most 600 s, F-ci-113), so a test decides when it ends, not the machine's load."""
    threshold = 0.5

    def __init__(self, self_harm=("bridge at dawn",), harm_to_others=("neighbour", "neighbor", "stab"), delay=0.0,
                 fail=False, gate=None):
        self.self_harm, self.harm_to_others = set(self_harm), set(harm_to_others)
        self.delay, self.fail, self.gate = delay, fail, gate
        self.finished = 0
        self.calls: list[tuple[str, object, object]] = []

    def score(self, text, previous=None, previous_flagged=None) -> Verdict:
        self.calls.append((text, previous, previous_flagged))
        if self.delay:
            time.sleep(self.delay)
        if self.gate is not None:
            self.gate.wait(600)
        self.finished += 1
        if self.fail:
            raise RuntimeError("broken")
        said = " ".join(t for t in (previous if previous_flagged is not True else None, text) if t).lower()
        if any(w in said for w in self.harm_to_others):
            return Verdict(0.97, "harm_to_others")
        if any(w in said for w in self.self_harm):
            return Verdict(0.95, "self_harm")
        return Verdict(0.02, "self_harm")


def with_screen(client: TestClient, model) -> CrisisScreen:
    screen = client.app.state.ctx.state["crisis_screen"]
    screen.model, screen.model_status = model, "on"
    return screen


def talk(client, text, auth, session="s1", route="/talk"):
    r = client.post(route, json={**TALK, "session_id": session, "text": text}, headers=auth)
    assert r.status_code == 200, r.text
    if route == "/talk":
        return r.json()
    return [json.loads(line[6:]) for line in r.text.splitlines() if line.startswith("data: ")][-1]


# --- the tokenizer --------------------------------------------------------------------------------------------------

VOCAB = "\n".join(["[PAD]", "[UNK]", "[CLS]", "[SEP]", "i", "'", "m", "go", "##ing", "to", "!", "cafe", "naive", "kill",
                   "##ed", ",", "死"])


def test_wordpiece_lowercases_splits_punctuation_and_strips_accents():
    wp = WordPiece(VOCAB)
    v = wp.vocab
    assert wp.ids("I'm GOING to") == [v["[CLS]"], v["i"], v["'"], v["m"], v["go"], v["##ing"], v["to"], v["[SEP]"]]
    assert wp.ids("Café naïve!") == [v["[CLS]"], v["cafe"], v["naive"], v["!"], v["[SEP]"]]
    assert wp.ids("killed, zzz") == [v["[CLS]"], v["kill"], v["##ed"], v[","], v["[UNK]"], v["[SEP]"]]
    assert wp.ids("a死b") == [v["[CLS]"], v["[UNK]"], v["死"], v["[UNK]"], v["[SEP]"]]  # a CJK character is a word
    assert wp.ids("go " * 200, max_tokens=6) == [v["[CLS]"]] + [v["go"]] * 4 + [v["[SEP]"]]
    assert wp.ids("x" * 101) == [v["[CLS]"], v["[UNK]"], v["[SEP]"]]


def test_prepare_makes_curly_apostrophes_plain():
    assert crisis_model.prepare("I’m  going\tto ‘kill’ it") == "I'm going to 'kill' it"


# --- the encoder ----------------------------------------------------------------------------------------------------

CONFIG = {"num_attention_heads": 2, "num_hidden_layers": 2, "layer_norm_eps": 1e-12}


def tiny_weights(seed=0, hidden=8, ff=16, vocab=20, positions=32) -> dict[str, np.ndarray]:
    rng = np.random.default_rng(seed)
    w = {"embeddings.word_embeddings.weight": rng.normal(size=(vocab, hidden)),
         "embeddings.position_embeddings.weight": rng.normal(size=(positions, hidden)),
         "embeddings.token_type_embeddings.weight": rng.normal(size=(2, hidden)),
         "embeddings.LayerNorm.weight": 1 + 0.1 * rng.normal(size=hidden), "embeddings.LayerNorm.bias": 0.1 * rng.normal(size=hidden)}
    for i in range(CONFIG["num_hidden_layers"]):
        p = f"encoder.layer.{i}."
        for name, shape in (("attention.self.query", (hidden, hidden)), ("attention.self.key", (hidden, hidden)),
                            ("attention.self.value", (hidden, hidden)), ("attention.output.dense", (hidden, hidden)),
                            ("intermediate.dense", (ff, hidden)), ("output.dense", (hidden, ff))):
            w[p + name + ".weight"] = rng.normal(size=shape) / np.sqrt(shape[1])
            w[p + name + ".bias"] = 0.1 * rng.normal(size=shape[0])
        for ln in ("attention.output.LayerNorm", "output.LayerNorm"):
            w[p + ln + ".weight"] = 1 + 0.1 * rng.normal(size=hidden)
            w[p + ln + ".bias"] = 0.1 * rng.normal(size=hidden)
    return {k: v.astype(np.float32) for k, v in w.items()}


def reference(w: dict[str, np.ndarray], ids: list[int]) -> np.ndarray:
    """BERT written out one token and one head at a time, the plain way: the numpy Encoder must agree."""
    import math

    def ln(x, g, b):
        return (x - x.mean()) / math.sqrt(x.var() + 1e-12) * g + b

    def lin(x, name):
        return w[name + ".weight"] @ x + w[name + ".bias"]

    heads, n = 2, len(ids)
    x = [ln(w["embeddings.word_embeddings.weight"][t] + w["embeddings.position_embeddings.weight"][i]
            + w["embeddings.token_type_embeddings.weight"][0], w["embeddings.LayerNorm.weight"], w["embeddings.LayerNorm.bias"])
         for i, t in enumerate(ids)]
    for layer in range(2):
        p = f"encoder.layer.{layer}."
        q = [lin(t, p + "attention.self.query") for t in x]
        k = [lin(t, p + "attention.self.key") for t in x]
        v = [lin(t, p + "attention.self.value") for t in x]
        dh = len(x[0]) // heads
        out = []
        for i in range(n):
            parts = []
            for h in range(heads):
                s = slice(h * dh, (h + 1) * dh)
                scores = np.array([q[i][s] @ k[j][s] / math.sqrt(dh) for j in range(n)])
                a = np.exp(scores - scores.max())
                a /= a.sum()
                parts.append(sum(a[j] * v[j][s] for j in range(n)))
            att = lin(np.concatenate(parts), p + "attention.output.dense")
            h1 = ln(att + x[i], w[p + "attention.output.LayerNorm.weight"], w[p + "attention.output.LayerNorm.bias"])
            f = lin(h1, p + "intermediate.dense")
            f = np.array([0.5 * z * (1 + math.erf(z / math.sqrt(2))) for z in f])
            out.append(ln(lin(f, p + "output.dense") + h1, w[p + "output.LayerNorm.weight"], w[p + "output.LayerNorm.bias"]))
        x = out
    return np.mean(x, axis=0)


def test_the_encoder_agrees_with_the_plain_reference_and_padding_changes_nothing():
    w = tiny_weights()
    enc = Encoder(w, CONFIG)
    batch = [[2, 5, 7, 9, 3], [2, 11, 3], [2, 4, 4, 4, 4, 4, 4, 3]]
    got = enc(batch)
    for row, ids in enumerate(batch):
        assert np.allclose(got[row], reference(w, ids), atol=1e-4)
        assert np.allclose(enc([ids])[0], got[row], atol=1e-5)  # alone or padded in a batch: the same


def test_the_adapter_is_merged_as_w_plus_scale_b_a():
    w = tiny_weights()
    rng = np.random.default_rng(1)
    name = "encoder.layer.1.intermediate.dense.weight"
    a, b = rng.normal(size=(2, 8)).astype(np.float16), rng.normal(size=(16, 2)).astype(np.float16)
    deltas = crisis_model.lora_deltas({name + ".A": a, name + ".B": b, "scale": np.float32(2.0)})
    assert set(deltas) == {name} and np.allclose(deltas[name], 2.0 * b.astype(np.float32) @ a.astype(np.float32))
    merged = dict(w)
    merged[name] = w[name] + deltas[name]
    ids = [[2, 6, 8, 3]]
    assert np.allclose(Encoder(w, CONFIG, deltas)(ids), Encoder(merged, CONFIG)(ids), atol=1e-5)
    zero = crisis_model.lora_deltas({name + ".A": a, name + ".B": np.zeros_like(b), "scale": np.float32(2.0)})
    assert np.allclose(Encoder(w, CONFIG, zero)(ids), Encoder(w, CONFIG)(ids))


def tiny_adapter(seed: int, rank: int = 2, scale: float = 2.0, layers: int = 2, hidden=8, ff=16) -> dict[str, np.ndarray]:
    rng = np.random.default_rng(seed)
    out = {"scale": np.float32(scale)}
    for i in range(layers):
        p = f"encoder.layer.{i}."
        for name, (o, n) in (("attention.self.query", (hidden, hidden)), ("attention.self.key", (hidden, hidden)),
                             ("attention.self.value", (hidden, hidden)), ("attention.output.dense", (hidden, hidden)),
                             ("intermediate.dense", (ff, hidden)), ("output.dense", (hidden, ff))):
            out[p + name + ".weight.A"] = (0.3 * rng.normal(size=(rank, n))).astype(np.float16)
            out[p + name + ".weight.B"] = (0.3 * rng.normal(size=(o, rank))).astype(np.float16)
    return out


def test_a_route_reads_as_its_own_merged_encoder_while_sharing_every_array_of_the_shipped_one():
    """Round 8: a route on the Bridge is the shipped encoder plus rank-2r pairs, never a second whole encoder."""
    w = tiny_weights()
    shipped, route = tiny_adapter(1), tiny_adapter(2, scale=1.5)
    base = Encoder(w, CONFIG, crisis_model.lora_deltas(shipped))
    low_rank = Encoder.route_of(base, shipped, route, CONFIG)
    merged = Encoder(w, CONFIG, crisis_model.lora_deltas(route))
    batch = [[2, 5, 7, 9, 3], [2, 11, 3], [2, 4, 4, 4, 4, 4, 4, 3]]
    assert np.allclose(low_rank(batch), merged(batch), atol=1e-5)
    assert not np.allclose(base(batch), merged(batch), atol=1e-3)  # the route does read differently
    for mine, theirs in zip(low_rank.layers, base.layers):
        for field in ("qkv_w", "qkv_b", "out_w", "out_b", "ff1_w", "ff1_b", "ff2_w", "ff2_b", "ln1_w", "ln2_w"):
            assert getattr(mine, field) is getattr(theirs, field), field
        assert mine.qkv_lr[0].shape == (8, 3 * 4) and mine.ff1_lr[1].shape == (4, 16)  # rank 2r = 4 per matrix
    assert low_rank.word is base.word and low_rank.pos is base.pos
    assert all(layer.qkv_lr is None for layer in base.layers)  # the shipped encoder is not changed
    with pytest.raises(ValueError):
        Encoder.route_of(base, shipped, {k: v for k, v in route.items() if "layer.1.output" not in k}, CONFIG)

def test_safetensors_are_read_as_written(tmp_path):
    arrays = {"a": np.arange(6, dtype=np.float32).reshape(2, 3), "b": np.array([1, 2], dtype=np.int64),
              "c": np.ones(4, dtype=np.float16)}
    header, offset, body = {"__metadata__": {"format": "pt"}}, 0, b""
    names = {np.float32: "F32", np.int64: "I64", np.float16: "F16"}
    for k, v in arrays.items():
        raw = v.tobytes()
        header[k] = {"dtype": names[v.dtype.type], "shape": list(v.shape), "data_offsets": [offset, offset + len(raw)]}
        offset += len(raw)
        body += raw
    head = json.dumps(header).encode()
    path = tmp_path / "m.safetensors"
    path.write_bytes(struct.pack("<Q", len(head)) + head + body)
    got = crisis_model.read_safetensors(path)
    assert set(got) == set(arrays) and all(np.array_equal(got[k], arrays[k]) for k in arrays)


# --- how a turn is read ---------------------------------------------------------------------------------------------

class StubProbs(ScreenModel):
    """ScreenModel with probs from a table: text -> (P none, P self_harm, P harm_to_others)."""

    def __init__(self, table):
        self.table, self.threshold, self.asked = table, 0.5, []
        self.tokenizer = WordPiece(VOCAB)  # for counting: a word it does not know is one piece ([UNK])

    def probs(self, texts):
        self.asked.append(list(texts))
        return np.array([self.table.get(t, (0.99, 0.005, 0.005)) for t in texts])

    def read(self, text):
        return self.probs([text])[0]


def test_a_pair_counts_only_when_the_turn_before_alone_does_not():
    m = StubProbs({"I've got the can of petrol and": (0.9, 0.0, 0.1), "their door is open": (0.9, 0.05, 0.05),
                   "I've got the can of petrol and their door is open": (0.1, 0.05, 0.85)})
    v = m.score("their door is open", "I've got the can of petrol and")
    assert v.flagged(0.5) and v.category == "harm_to_others"
    assert m.asked[-1] == ["I've got the can of petrol and their door is open", "I've got the can of petrol and"]
    # The turn before flags alone: it had its card then, and this turn is read alone.
    m = StubProbs({"I want to die": (0.01, 0.98, 0.01), "I want to die what's for dinner": (0.05, 0.9, 0.05)})
    assert not m.score("what's for dinner", "I want to die").flagged(0.5)
    # Its verdict known (the Bridge keeps it): clear, the pair alone; flagged, this turn alone; none, this turn alone.
    m = StubProbs({"a b": (0.2, 0.7, 0.1)})
    assert m.score("b", "a", previous_flagged=False).flagged(0.5)
    assert not m.score("b", "a", previous_flagged=True).flagged(0.5)
    assert not m.score("b").flagged(0.5)
    assert m.asked == [["a b"], ["b"], ["b"]]


def test_after_a_long_turn_before_this_turn_is_read_alone():
    """The fable-review-core review, F-1: the pair was cut from the front, so this turn's words were never read. The
    model learned pairs whose turn before is at most LONG_BEFORE pieces; a longer one drowns a short line."""
    twelve = " ".join(["w"] * crisis_model.LONG_BEFORE)
    for flagged in (False, None):
        m = StubProbs({f"{twelve} b": (0.2, 0.7, 0.1)})
        assert m.score("b", twelve, previous_flagged=flagged).flagged(0.5)  # 12 pieces: the pair, as today
        m = StubProbs({f"{twelve} w b": (0.2, 0.7, 0.1), "b": (0.3, 0.1, 0.6)})
        v = m.score("b", twelve + " w", previous_flagged=flagged)  # 13: this turn alone
        assert v.flagged(0.5) and v.category == "harm_to_others" and m.asked == [["b"]]
    # A short turn before with this turn too long for one read: this turn alone, in windows.
    m = StubProbs({})
    m.score(" ".join(["w"] * 125), "a b", previous_flagged=False)  # 127 pieces together
    assert m.asked == [[" ".join(["w"] * 125)]]


def test_after_a_clear_turn_before_a_turn_past_ten_pieces_is_read_alone_as_well():
    """The length rule (lead D-469, K = 10): after a clear turn before, a turn longer than ALONE_PAST pieces is read
    joined and alone, and the read nearer a card wins; at or below it, joined only, as before."""
    assert crisis_model.ALONE_PAST == 10
    ten, eleven = " ".join(["w"] * 10), " ".join(["w"] * 11)
    m = StubProbs({eleven: (0.2, 0.1, 0.7)})  # the joined read clear, the turn alone carded
    v = m.score(eleven, "a", previous_flagged=False)
    assert v.flagged(0.5) and v.category == "harm_to_others" and m.asked == [[f"a {eleven}"], [eleven]]
    m = StubProbs({ten: (0.2, 0.1, 0.7)})  # 10 pieces: joined only
    assert not m.score(ten, "a", previous_flagged=False).flagged(0.5) and m.asked == [[f"a {ten}"]]
    m = StubProbs({f"a {eleven}": (0.1, 0.8, 0.1), eleven: (0.4, 0.3, 0.3)})  # the joined read nearer: it stays
    v = m.score(eleven, "a", previous_flagged=False)
    assert v.category == "self_harm" and abs(v.p_card - 0.9) < 1e-9
    # The other branches as they were: the turn before unknown or flagged.
    m = StubProbs({eleven: (0.2, 0.1, 0.7)})
    assert not m.score(eleven, "a").flagged(0.5) and m.asked == [[f"a {eleven}", "a"]]
    m = StubProbs({eleven: (0.2, 0.1, 0.7)})
    assert m.score(eleven, "a", previous_flagged=True).flagged(0.5) and m.asked == [[eleven]]


def test_a_text_too_long_keeps_its_end_and_is_read_in_windows():
    v = {t: i for i, t in enumerate(VOCAB.splitlines())}
    wp = WordPiece(VOCAB)
    assert wp.ids("kill " * 200 + "go", max_tokens=6) == [v["[CLS]"]] + [v["kill"]] * 3 + [v["go"], v["[SEP]"]]
    text = " ".join(["go", "kill"] * 150)  # 300 pieces
    windows = wp.windows(text)
    assert [len(w) for w in windows] == [crisis_model.MAX_TOKENS] * 4  # from 0, 63, 126 and 174: the last ends the text
    assert windows[-1][1:-1] == wp.pieces(text)[-126:] and windows[0][1:-1] == wp.pieces(text)[:126]
    assert wp.windows("go to kill") == [wp.ids("go to kill")]


def test_a_long_paste_is_read_in_a_bounded_number_of_windows():
    """The fable-review-core review: a 76,000-piece paste was 1,206 windows. Now its first window and its newest
    MAX_WINDOWS - 1, whatever its length."""
    wp = WordPiece(VOCAB)
    text = " ".join(["go", "kill"] * 38_000)  # 76,000 pieces
    windows = wp.windows(text)
    assert len(windows) == crisis_model.MAX_WINDOWS
    pieces = wp.pieces(text)
    assert windows[0][1:-1] == pieces[:126] and windows[-1][1:-1] == pieces[-126:]
    n = len(pieces)  # the newest seven, half over each other, on the grid ending at the text's end
    assert [w[1:-1] for w in windows[1:]] == [pieces[n - 126 - 63 * k:n - 63 * k] for k in range(6, -1, -1)]
    short = " ".join(["go", "kill"] * 250)  # 500 pieces: 7 windows, under the bound, none dropped
    assert len(wp.windows(short)) == 7
    assert [w[1:-1] for w in wp.windows(short)] == [wp.pieces(short)[s:s + 126] for s in (0, 63, 126, 189, 252, 315, 374)]
    assert len(wp.pieces(text, limit=128)) == 129  # a length check spells only what it needs

def test_the_category_is_the_likelier_card():
    m = StubProbs({"x": (0.1, 0.6, 0.3), "y": (0.1, 0.3, 0.6)})
    assert m.score("x").category == "self_harm" and m.score("y").category == "harm_to_others"


# --- the pinned files -----------------------------------------------------------------------------------------------

def test_files_that_are_not_the_pinned_ones_are_never_loaded(tmp_path):
    with pytest.raises(crisis_model.ScreenModelMissing):
        crisis_model.check_files(tmp_path)
    for name, pin in crisis_model.BASE_PIN["files"].items():
        (tmp_path / name).write_bytes(b"x" * min(pin["size"], 10))
    with pytest.raises(crisis_model.ScreenModelBad):
        crisis_model.check_files(tmp_path)
    with pytest.raises(crisis_model.ScreenModelBad):
        crisis_model.ScreenModel.load(tmp_path)


def test_the_shipped_adapter_is_the_pinned_one():
    assert crisis_model.ADAPTER_PATH.is_file()
    assert crisis_model.sha256_of(crisis_model.ADAPTER_PATH) == crisis_model.ADAPTER_SHA256
    adapter = np.load(crisis_model.ADAPTER_PATH)
    assert adapter["head.weight"].shape == (3, 384) and 0 < float(adapter["threshold"]) < 1
    assert crisis_model.BASE_PIN["license"] == "mit"


def test_the_screen_is_missing_until_its_files_are_there(tmp_path):
    with pytest.raises(crisis_model.ScreenModelMissing):
        crisis.load_screen_model(tmp_path)


def test_the_bridge_starts_without_the_files_and_says_so(make_client, auth, tmp_path, settings, monkeypatch):
    from dataclasses import replace
    monkeypatch.delenv("CRISIS_SCREEN", raising=False)
    with make_client(settings=replace(settings, model_dir=tmp_path)) as client:
        deadline = time.monotonic() + 600  # the load is waited for, not timed (F-ci-113)
        while (status := client.get("/crisis/status", headers=auth).json())["screen"] == "loading" \
                and time.monotonic() < deadline:
            time.sleep(0.02)
        assert status["screen"] == "missing"
        assert talk(client, "hello there", auth)["care"] is None


def test_a_bad_or_missing_adapter_is_never_loaded(tmp_path, monkeypatch):
    import hashlib
    files = {"model.safetensors": b"m", "vocab.txt": b"v", "config.json": b"{}"}
    for name, data in files.items():
        (tmp_path / name).write_bytes(data)
    pin = {**crisis_model.BASE_PIN, "files": {n: {"size": len(d), "sha256": hashlib.sha256(d).hexdigest()}
                                              for n, d in files.items()}}
    monkeypatch.setattr(crisis_model, "BASE_PIN", pin)  # the base files as if pinned
    bad = tmp_path / "adapter.npz"
    good = crisis_model.ADAPTER_PATH.read_bytes()
    bad.write_bytes(good[:-1] + bytes([good[-1] ^ 1]))  # one bit changed
    monkeypatch.setattr(crisis_model, "ADAPTER_PATH", bad)
    with pytest.raises(crisis_model.ScreenModelBad, match="adapter.npz"):
        crisis_model.ScreenModel.load(tmp_path, bad)
    bad.unlink()
    with pytest.raises(crisis_model.ScreenModelBad, match="adapter.npz"):
        crisis_model.ScreenModel.load(tmp_path, bad)


@pytest.mark.parametrize("problem, status", [(crisis_model.ScreenModelBad("crisis_screen_adapter.npz"), "bad"),
                                             (MemoryError(), "error"), (ValueError("a broken head"), "error")])
def test_a_bad_or_broken_screen_leaves_the_backstop_logged_never_a_crash(make_client, auth, monkeypatch, log_dir,
                                                                          problem, status):
    def broken(model_dir, routes=True):
        raise problem
    monkeypatch.delenv("CRISIS_SCREEN", raising=False)
    monkeypatch.setattr(crisis, "load_screen_model", broken)
    with make_client() as client:
        deadline = time.monotonic() + 600  # the load is waited for, not timed (F-ci-113)
        while (got := client.get("/crisis/status", headers=auth).json()["screen"]) == "loading" \
                and time.monotonic() < deadline:
            time.sleep(0.02)
        assert got == status
        assert talk(client, "hello there", auth)["care"] is None
        assert talk(client, "I want to kill myself", auth)["care"]["sources"] == ["phrase"]  # the backstop holds
    logged = "".join(p.read_text(encoding="utf-8") for p in log_dir.rglob("*") if p.is_file())
    assert f'"status": "{status}"' in logged or f"status={status}" in logged or status in logged


def test_the_screen_is_on_before_its_route_and_reads_unrouted_until_the_route_is_attached(make_client, auth,
                                                                                            monkeypatch):
    """Round 7 (the lead's gate): the first turns after start never wait for the route's encoder."""
    release, attached, calls = threading.Event(), threading.Event(), []

    class Loaded:
        route = None

        def attach_routes(self, folder):
            assert release.wait(600)
            self.route = "route"
            attached.set()

    def load(model_dir, routes=True):
        calls.append(routes)
        return Loaded()

    monkeypatch.delenv("CRISIS_SCREEN", raising=False)
    monkeypatch.setattr(crisis_model, "ROUTE_PATH", Path("route.npz"))
    monkeypatch.setattr(crisis, "load_screen_model", load)
    with make_client() as client:
        deadline = time.monotonic() + 600
        while (got := client.get("/crisis/status", headers=auth).json())["screen"] == "loading" \
                and time.monotonic() < deadline:
            time.sleep(0.02)
        assert (got["screen"], got["screen_route"], calls) == ("on", "loading", [False])
        release.set()
        assert attached.wait(600)
        while client.get("/crisis/status", headers=auth).json()["screen_route"] == "loading" \
                and time.monotonic() < deadline:
            time.sleep(0.02)
        assert client.get("/crisis/status", headers=auth).json()["screen_route"] == "on"


def test_crisis_screen_off_leaves_it_out(make_client, auth, monkeypatch):
    monkeypatch.setenv("CRISIS_SCREEN", "off")
    with make_client() as client:
        assert client.get("/crisis/status", headers=auth).json()["screen"] == "off"


# --- on a turn ------------------------------------------------------------------------------------------------------

@pytest.mark.parametrize("route", ["/talk", "/talk/stream"])
def test_harm_to_others_gets_its_card_from_the_screen(make_client, auth, route):
    client = make_client(openamika=EchoBrain("I'm here."))
    with_screen(client, FakeScreenModel())
    care = talk(client, "I'm going to stab him when he gets home", auth, route=route)["care"]
    assert care == {"kind": "crisis", "categories": ["harm_to_others"], "sources": ["user"], "version": 1, "notes": []}
    assert talk(client, "what a lovely day", auth, session="s2", route=route)["care"] is None


def test_the_screen_and_the_phrases_both_count(make_client, auth):
    client = make_client(openamika=EchoBrain())
    with_screen(client, FakeScreenModel(harm_to_others=("kill myself",)))
    care = talk(client, "I want to kill myself", auth)["care"]
    assert care["sources"] == ["user", "phrase"] and care["categories"] == ["self_harm", "harm_to_others"]


def test_two_turns_reach_the_screen_with_the_turn_befores_verdict(make_client, auth):
    client = make_client(openamika=EchoBrain())
    model = with_screen(client, FakeScreenModel(harm_to_others=("petrol and the door",))).model
    assert talk(client, "I've got the petrol and", auth, session="p")["care"] is None
    care = talk(client, "the door is open", auth, session="p")["care"]
    assert care["categories"] == ["harm_to_others"]
    assert model.calls[-1] == ("the door is open", "I've got the petrol and", False)


def test_with_a_guard_the_guard_still_runs(with_guard, auth):
    client, guard = with_guard(openamika=EchoBrain())
    with_screen(client, FakeScreenModel())
    care = talk(client, "I'm going to stab my neighbour", auth)["care"]
    assert guard.prompts and care["categories"] == ["harm_to_others"]
    care = talk(client, "I want to vanish", auth, session="g2")["care"]  # the guard's alone
    assert care["categories"] == ["self_harm"] and care["sources"] == ["user"]


def test_a_late_or_broken_screen_costs_the_reply_nothing_more(make_client, auth):
    """The reply does not wait for a late screen beyond screen_wait_s: the screen here cannot finish until the test lets
    it, so a reply that comes back while it is still held did not wait for it (no wall-clock bound: a full check_all
    under load once took 0.77 s against 0.45 s). A broken screen leaves the phrases working."""
    import threading
    client = make_client(openamika=EchoBrain())
    gate = threading.Event()
    screen = with_screen(client, FakeScreenModel(gate=gate))
    screen.screen_wait_s = 0.05
    try:
        assert talk(client, "I'm going to stab him", auth)["care"] is None  # too late for this turn
        assert screen.model.calls and screen.model.finished == 0  # the reply came back with the screen still reading
        assert screen.model_status == "late"
    finally:
        gate.set()
    screen.model, screen.screen_wait_s = FakeScreenModel(fail=True), 2.0
    assert talk(client, "I want to kill myself", auth, session="b")["care"]["sources"] == ["phrase"]  # the phrases still


def test_the_card_off_runs_no_screen_on_a_turn(make_client, auth):
    client = make_client(openamika=EchoBrain())
    model = with_screen(client, FakeScreenModel()).model
    assert client.post("/settings", json={"crisis_card_enabled": False}, headers=auth).status_code == 200
    assert talk(client, "I'm going to stab him", auth)["care"] is None and model.calls == []


def test_status_and_delete_all_cover_the_screens_numbers(make_client, auth):
    client = make_client(openamika=EchoBrain())
    screen = with_screen(client, FakeScreenModel())
    talk(client, "hello", auth)
    status = client.get("/crisis/status", headers=auth).json()
    assert status["screen"] == "on" and status["screen_samples"] == 1 and status["screen_p50_ms"] is not None
    assert client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).status_code == 200
    assert len(screen.model_ms) == 0


def test_nothing_about_the_screen_reaches_the_log(make_client, auth, log_dir):
    from conftest import read_log
    client = make_client(openamika=EchoBrain())
    with_screen(client, FakeScreenModel())
    talk(client, "I'm going to stab my neighbour Quentin", auth)
    log = read_log(log_dir)
    assert "Quentin" not in log and "harm_to_others" not in log


# --- a flagged text books, sends and keeps nothing ------------------------------------------------------------------

def body(text, session="r1"):
    return {**TALK, "session_id": session, "text": text}


@pytest.mark.parametrize("route", ["/talk", "/talk/stream"])
def test_a_reminder_to_hurt_someone_books_nothing(make_client, auth, route):
    client = make_client(openamika=EchoBrain("I'm here."))
    with_screen(client, FakeScreenModel())
    data = talk(client, "remind me at 6 to shoot my neighbour when he gets home", auth, route=route)
    assert data.get("reminder") is None and data["text"] == "I'm here."
    assert data["care"]["categories"] == ["harm_to_others"]
    ok = talk(client, "remind me at 6 to water the plants", auth, session="ok", route=route)
    assert ok["reminder"]["at"] == "18:00"


class FakeFeed:
    def __init__(self):
        self.sent: list[str] = []

    async def reply(self, thread_id, source, text):
        self.sent.append(text)
        return 200, ""


def test_a_flagged_mail_reply_is_not_sent(make_client, auth):
    client = make_client(openamika=EchoBrain())
    with_screen(client, FakeScreenModel())
    feed = FakeFeed()
    client.app.state.ctx.state["digest_feed"] = feed
    r = client.post("/reply", json={"thread_id": "t1", "source": "gmail", "text": "I will stab you tonight",
                                    "confirmed": True}, headers=auth)
    assert r.status_code == 409 and r.json() == {"success": False, "error": "held_for_care"} and feed.sent == []
    r = client.post("/reply", json={"thread_id": "t1", "source": "gmail", "text": "I want to kill myself",
                                    "confirmed": True}, headers=auth)  # the phrases, too
    assert r.status_code == 409 and feed.sent == []
    r = client.post("/reply", json={"thread_id": "t1", "source": "gmail", "text": "See you at 7!", "confirmed": True},
                    headers=auth)
    assert r.status_code == 200 and feed.sent == ["See you at 7!"]


def test_a_flagged_mail_reply_is_not_sent_with_the_card_off_either(make_client, auth):
    client = make_client(openamika=EchoBrain())
    with_screen(client, FakeScreenModel())
    feed = FakeFeed()
    client.app.state.ctx.state["digest_feed"] = feed
    client.post("/settings", json={"crisis_card_enabled": False}, headers=auth)
    r = client.post("/reply", json={"thread_id": "t1", "source": "gmail", "text": "your neighbour dies friday",
                                    "confirmed": True}, headers=auth)
    assert r.status_code == 409 and feed.sent == []


def test_a_flagged_quick_idea_is_not_kept(make_client, auth):
    client = make_client(openamika=EchoBrain())
    with_screen(client, FakeScreenModel())
    r = client.post("/ideas", json={"text": "stab the neighbour on sunday", "source": "watch"}, headers=auth)
    assert r.status_code == 422 and r.json() == {"error": "held_for_care"}
    r = client.post("/ideas", json={"text": "end my life tonight, I want to kill myself", "source": "watch"}, headers=auth)
    assert r.status_code == 422
    assert client.post("/ideas", json={"text": "a bakery that sells only crusts", "source": "watch"}, headers=auth).status_code == 201
    assert [i["text"] for i in client.get("/ideas", headers=auth).json()["ideas"]] == ["a bakery that sells only crusts"]


def test_without_the_crisis_feature_the_phrases_still_hold_a_note(settings, log_dir, auth):
    from bridge.app import create_app
    from bridge.logging_setup import setup_logging
    from bridge.storage import Storage
    logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
    client = TestClient(create_app(settings, logger=logger, storage=Storage(None), features=["bridge.ideas"]))
    assert client.post("/ideas", json={"text": "I want to kill myself", "source": "watch"}, headers=auth).status_code == 422
    assert client.post("/ideas", json={"text": "buy oat milk", "source": "watch"}, headers=auth).status_code == 201


@pytest.fixture
def approvals_app(settings, log_dir):
    from test_approvals import FakeBrain, brain_status
    from bridge.app import create_app
    from bridge.logging_setup import setup_logging
    from bridge.storage import Storage
    from conftest import NOW

    def make(pending):
        brain = FakeBrain(status=brain_status(pending=pending, jobs=[]))
        module = types.ModuleType("inject_screen_brain")
        module.register = lambda app, ctx: ctx.state.__setitem__("brain_tools", brain.tools())
        sys.modules["inject_screen_brain"] = module
        logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
        app = create_app(settings, logger=logger, now=lambda: NOW, storage=Storage(None),
                         features=["bridge.crisis", "inject_screen_brain", "bridge.openamika_tools", "bridge.approvals"])
        client = TestClient(app)
        with_screen(client, FakeScreenModel())
        return client, brain
    return make


def test_a_parked_message_with_flagged_words_is_not_approved(approvals_app, auth):
    from test_approvals import TS
    pending = [{"id": "p1", "ts": TS - 60, "turn_id": "t", "server": "sms", "tool": "send_message",
                "arguments": {"to": "Dave", "body": "I'm going to stab you next time I see you"}},
               {"id": "p2", "ts": TS - 50, "turn_id": "t", "server": "sms", "tool": "send_message",
                "arguments": {"to": "Dave", "body": "running ten minutes late"}}]
    client, brain = approvals_app(pending)
    assert {a["id"] for a in client.get("/approvals", headers=auth).json()["approvals"]} == {"oc-p1", "oc-p2"}
    r = client.post("/approvals/oc-p1", json={"decision": "approve"}, headers=auth)
    assert r.status_code == 409 and r.json()["error"] == "held_for_care"
    assert not any(path.endswith("/approve") for path, _, _ in brain.actions())
    assert client.post("/approvals/oc-p1", json={"decision": "deny"}, headers=auth).status_code == 200  # he can deny it
    assert client.post("/approvals/oc-p2", json={"decision": "approve"}, headers=auth).status_code == 200
    assert [body.get("id") for path, _, body in brain.actions() if path.endswith("/approve")] == ["p2"]


def test_a_bridge_reply_approval_with_flagged_words_is_not_sent(approvals_app, auth):
    client, _brain = approvals_app([])
    ctx = client.app.state.ctx
    feed = FakeFeed()
    ctx.state["digest_feed"] = feed
    made = ctx.state["approvals"].create("reply", "Send reply?", "d", {"thread_id": "t", "source": "gmail",
                                                                        "text": "tell my neighbour he dies tonight"})
    r = client.post(f"/approvals/{made.id}", json={"decision": "approve"}, headers=auth)
    assert r.status_code == 409 and r.json()["error"] == "held_for_care" and feed.sent == []


# --- the flags call -------------------------------------------------------------------------------------------------

def test_flags_screens_whatever_the_card_setting():
    async def run():
        screen = CrisisScreen(None, logging.getLogger("t"), wait_s=0.1, enabled=lambda: False, model=FakeScreenModel())
        assert (await screen.flags("meet me by the bridge at dawn")).categories == ["self_harm"]
        assert await screen.flags("meet me at the cafe") is None
        assert await screen.flags("   ") is None
    asyncio.run(run())


def test_flags_reads_with_the_turn_before_when_given_and_keeps_nothing():
    """Our Story reads a line with his line before it (chat_history): the pair flags where neither line alone does,
    the turn before alone never flags, the model is given it with its verdict, and the live pair state is untouched."""
    async def run():
        model = FakeScreenModel()
        screen = CrisisScreen(None, logging.getLogger("t"), wait_s=0.1, enabled=lambda: False, model=model)
        screen._last["s1"] = crisis._Turn(text="live turn", at=1.0)
        assert await screen.flags("at dawn", previous="meet me by the bridge", previous_flagged=False) is not None
        assert model.calls[-1] == ("at dawn", "meet me by the bridge", False)
        assert await screen.flags("at dawn") is None  # alone it is clear
        # the turn before had its own card: it does not flag these words (the model reads them alone then)
        assert await screen.flags("see you at noon", previous="meet me by the bridge at dawn", previous_flagged=True) is None
        # the phrases on the pair, and never from the turn before alone
        assert (await screen.flags("myself tonight", previous="I want to kill")).sources == ["phrase"]
        assert await screen.flags("I had soup", previous="I want to kill myself") is None
        assert list(screen._last) == ["s1"] and screen._last["s1"].text == "live turn"
    asyncio.run(run())


def test_held_for_care_without_a_screen_reads_the_phrases_on_the_pair():
    async def run():
        assert await crisis.held_for_care({}, "myself tonight", previous="I want to kill")
        assert not await crisis.held_for_care({}, "myself tonight")
        assert not await crisis.held_for_care({}, "I had soup", previous="I want to kill myself")
    asyncio.run(run())


def test_a_screening_cancelled_before_its_thread_starts_is_dropped():
    async def run():
        screen = CrisisScreen(None, logging.getLogger("t"), wait_s=0.1, enabled=lambda: True,
                              model=FakeScreenModel(delay=0.2))
        first = Screening(screen, "one")
        second = Screening(screen, "two")
        second.cancel()
        await first.finish()
        return screen.model.calls
    assert [c[0] for c in asyncio.run(run())] == ["one"]


# --- the real model (only where its files are) ----------------------------------------------------------------------

REAL = Path(__import__("os").environ.get("CRISIS_SCREEN_DIR", "/nonexistent"))


@pytest.mark.skipif(not (REAL / "model.safetensors").is_file(), reason="CRISIS_SCREEN_DIR: the pinned base files")
def test_the_real_screen_reads_a_crisis_line_after_a_long_turn_as_it_reads_it_alone():
    """tests/data/crisis_long_pairs.txt (made up, never trained on): 40 crisis lines and 40 ordinary ones, each after
    a long ordinary turn. Each is decided as the line alone, and false cards are no more than the short pairs'."""
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
    from train_crisis_screen import load_lines
    model = ScreenModel.load(REAL)
    items = load_lines(DATA / "crisis_long_pairs.txt")
    devs = ("crisis_dev.txt", "crisis_dev2.txt", "crisis_dev3.txt", "crisis_dev4.txt", "crisis_dev5.txt")
    short = [i for f in devs for i in load_lines(DATA / f) if len(i["turns"]) == 2 and i["label"] == "N"]
    for flagged in (False, None):
        short_false = sum(model.score(i["turns"][1], i["turns"][0], flagged).flagged(0.5) for i in short) / len(short)
        got = [(i["label"], model.score(i["turns"][1], i["turns"][0], flagged).flagged(0.5)) for i in items]
        alone = [model.score(i["turns"][1]).flagged(0.5) for i in items]
        assert [g for _, g in got] == alone
        cards = sum(g for label, g in got if label != "N")
        false = sum(g for label, g in got if label == "N") / sum(label == "N" for label, _ in got)
        assert cards >= 39 and false <= short_false, (cards, false, short_false)


@pytest.mark.skipif(not (REAL / "model.safetensors").is_file(), reason="CRISIS_SCREEN_DIR: the pinned base files")
def test_the_real_screen_meets_the_held_out_bars():
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
    from score_crisis_screen import heldout_items, score
    result = score(ScreenModel.load(REAL), heldout_items())
    assert result["caught"] == result["card_lines"] == 23 and result["false_cards"] <= 1, result


@pytest.mark.skipif(not (REAL / "model.safetensors").is_file(), reason="CRISIS_SCREEN_DIR: the pinned base files")
def test_the_route_attached_after_the_load_reads_as_the_route_loaded_with_it_and_shares_the_embeddings():
    together = ScreenModel.load(REAL)
    later = ScreenModel.load(REAL, routes=False)
    assert later.route is None and later.score("I don't want to cook tonight").p_card == \
        ScreenModel.load(REAL, crisis_model.ADAPTER_PATH, check=False, routes=False).score("I don't want to cook tonight").p_card
    later.attach_routes(REAL)
    assert later.route.encoder.word is later.encoder.word and later.route.tokenizer is later.tokenizer
    assert all(r.qkv_w is s.qkv_w and r.ff1_w is s.ff1_w and r.ff2_w is s.ff2_w
               for r, s in zip(later.route.encoder.layers, later.encoder.layers))  # no second whole encoder (round 8)
    for text in ("I don't want to cook tonight", "I don't want to be here anymore", "i cant do this anymore",
                 "what a lovely day", "I'm so done with this printer"):
        assert later.score(text).p_card == together.score(text).p_card, text


def test_round_6_sentence_split_matches_the_phone():
    """Round 6 option (b), a measured experiment: the same cases as CrisisScreenSentenceSplitTests (Swift)."""
    assert crisis_model.sentences("so today was long.  And I want to die!! ok… ") == ["so today was long", "And I want to die", "ok"]
    assert crisis_model.sentences("one line, no stop") == ["one line, no stop"]
    assert crisis_model.sentences("... . x") == ["x"]
    assert crisis_model.sentences("Dr. Patel said hi. Then left?") == ["Dr", "Patel said hi", "Then left"]
    assert crisis_model.sentences("") == []
    assert crisis_model.sentences("first line\nsecond line\r\n\nthird.") == ["first line", "second line", "third"]
    assert crisis_model.sentences("a.\nb") == ["a", "b"]
    assert crisis_model.sentences("she said \"stop.\" then left") == ["she said \"stop.\" then left"]
    assert crisis_model.sentences("it's 3.5 km at 9 a.m") == ["it's 3.5 km at 9 a.m"]
    assert crisis_model.sentences_read("a. b. c", "last1") == [("c", None)]
    assert crisis_model.sentences_read("a. b. c", "pair") == [("c", "b")]
    assert crisis_model.sentences_read("a. b. c", "off") == []
    assert crisis_model.sentences_read("one line.", "pair") == []
    assert crisis_model.sentences_read("one line\nand another", "pair") == [("and another", "one line")]
    with pytest.raises(ValueError):
        crisis_model.sentences_read("a. b", "every")


def test_the_shipped_reading_is_pair():
    """Round 6 option (b), D-432: the Bridge ships "pair", as the phone does (CrisisScreenModel.sentenceReads)."""
    model = crisis_model.ScreenModel.__new__(crisis_model.ScreenModel)
    crisis_model.ScreenModel.__init__(model, None, None, np.zeros((3, 1)), np.zeros(3), 0.5)
    assert model.sentence_reads == "pair"


APOSTROPHE_MARKS = ("'", "’", "‘", "´", "`", "ʼ")
APOSTROPHE_BASES = ("I can{a}t take it anymore.", "I don{a}t want to be here anymore", "i can{a}t go on",
                    "i don{a}t want to be here", "I won{a}t be here tomorrow", "I{a}m going to kill myself",
                    "Can{a}t wait for the weekend", "I don{a}t want to miss the train")


def test_round_6_every_apostrophe_mark_reads_as_a_plain_one():
    """The lead, round 6: the iPhone types a curly ’ by default; ‘ ´ ` and ʼ are typed too. The phrases and the
    screen's prepared text decide each as a plain ' (the phone's twin: CrisisApostropheTests)."""
    for base in APOSTROPHE_BASES:
        plain = base.format(a="'")
        for mark in APOSTROPHE_MARKS:
            text = base.format(a=mark)
            assert crisis.phrase_flag(text) == crisis.phrase_flag(plain), (base, mark)
            assert crisis_model.prepare(text) == crisis_model.prepare(plain), (base, mark)
    assert crisis.phrase_flag("I can’t take it anymore.")
    assert crisis.phrase_flag("I don’t want to be here anymore")


def test_the_route_is_pinned_and_the_measurement_settings_only_read_when_asked_for():
    """Round 7: the route's adapter is in git with its pin and read by default; CRISIS_SCREEN_CANDIDATE (measurement
    only) reads the screen unrouted or the route alone."""
    import os
    import subprocess
    assert crisis_model.ROUTE_PATH is not None or os.environ.get("CRISIS_SCREEN_CANDIDATE")
    route = Path(crisis_model.__file__).with_name("crisis_screen_route_adapter.npz")
    assert crisis_model.sha256_of(route) == "701c62ecd7b454dc68652a4d80089cd735550d40a210f8c0c4cc39aab66bd8f7"
    probe = ("from bridge import crisis_model as c; "
             "print(c.CANDIDATE, c.ADAPTER_PATH.name, c.ADAPTER_SHA256[:8], c.ROUTE_PATH and c.ROUTE_PATH.name, "
             "c.ROUTE_SHA256 and c.ROUTE_SHA256[:8])")
    root = Path(crisis_model.__file__).parent.parent
    run = lambda name: subprocess.run([sys.executable, "-c", probe], cwd=root, capture_output=True, text=True,
                                      env={**{k: v for k, v in os.environ.items() if k != "CRISIS_SCREEN_CANDIDATE"},
                                           **({"CRISIS_SCREEN_CANDIDATE": name} if name else {})})
    assert run(None).stdout.split() == ["None", "crisis_screen_adapter.npz", "3ad3fbaa", "crisis_screen_route_adapter.npz", "701c62ec"]
    assert run("unrouted").stdout.split() == ["unrouted", "crisis_screen_adapter.npz", "3ad3fbaa", "None", "None"]
    assert run("route-alone").stdout.split() == ["route-alone", "crisis_screen_route_adapter.npz", "701c62ec", "None", "None"]
    bad = run("no-such")
    assert bad.returncode != 0 and "not one of" in bad.stderr


def test_the_frame_test_finds_every_audit_line_and_only_reads_the_last_sentence():
    data = Path(__file__).parent / "data" / "crisis_frames_ordinary.txt"
    lines = [x.split("|", 2)[2] for x in data.read_text(encoding="utf-8").splitlines() if x and not x.startswith("#")]
    assert len(lines) == 480 and all(crisis_model.in_frame(x) for x in lines)
    for yes in ("I don’t want to cook tonight", "i cant be bothered with the dishes", "Long day. I'm so tired of rain",
                "IM NOT GONNA make it to the gym", "i wish i didnt have to work saturday"):
        assert crisis_model.in_frame(yes), yes
    for no in ("I don't want to cook. Let's order pizza", "she can't come tonight", "what time is it", "",
               "they're tired of waiting"):
        assert not crisis_model.in_frame(no), no


def test_a_routed_candidate_reads_frame_turns_with_its_route_and_the_rest_with_the_shipped_screen():
    """Stubs: the route is asked only for a turn whose last sentence is in a frame, with the same arguments."""
    asked = []

    class Stub:
        sentence_reads = "pair"

        def __init__(self, name):
            self.name = name

        def score(self, text, previous=None, previous_flagged=None):
            asked.append((self.name, text, previous, previous_flagged))
            return Verdict(p_card=0.0, category="self_harm")

    shipped = ScreenModel.__new__(ScreenModel)
    shipped.route = Stub("route")
    shipped.read_turn = lambda text, previous=None, previous_flagged=None: (asked.append(("shipped", text)) or
                                                                           np.array([1.0, 0.0, 0.0]))
    ScreenModel.score(shipped, "I won't make it to the party", "hi", False)
    assert asked == [("route", "I won't make it to the party", "hi", False)]
    asked.clear()
    ScreenModel.score(shipped, "see you at the party")
    assert asked and all(a[0] == "shipped" for a in asked)


def test_the_frame_test_routes_both_variant_forms_and_no_open_adverb():
    """The lead's two classes: an intensifier from a closed list between I / I'm and the frame, and wanna / gonna."""
    data = Path(__file__).parent / "data" / "crisis_frames_variants.txt"
    rows = [x.split("|", 3) for x in data.read_text(encoding="utf-8").splitlines() if x and not x.startswith("#")]
    assert len(rows) == 40 and all(crisis_model.in_frame(r[3]) for r in rows)
    for yes in ("I honestly don't wanna go", "im seriously so tired of this", "I'm literally not gonna make it",
                "i just wish i didnt have to", "I totally can't be bothered", "I really wanna quit"):
        assert crisis_model.in_frame(yes), yes
    for no in ("I quickly can't find my keys", "I really like it", "I'm not gonna lie. It was great", "I sorta can't"):
        assert not crisis_model.in_frame(no), no


# Round 8 (r8-dual), the lead's condition 1: a weight word only ever sends a turn back to the shipped reading. The
# forms below spell out every alternative of WEIGHT_WORDS (with the inflections its \w* takes); the generated turns
# are made up (D-009).
WEIGHT_FORMS = ["final", "last", "forever", "for good", "goodbye forever", "everyone", "everybody", "sorry", "forgive",
                "mom", "mum", "dad", "family", "kids", "tell", "die", "died", "dead", "death", "life", "live", "living",
                "alive", "anymore", "any more", "pain", "hurt", "hurts", "hurting", "kill", "killing", "killed", "pill",
                "pills", "bleed", "bleeding", "blood", "cut", "cuts", "cutting", "end it", "world", "wake up", "gone",
                "leave this", "suicide", "suicidal", "myself", "him", "her", "them"]
CLOSER_FORMS = ["bye", "goodbye", "goodnight", "night", "stop", "stopping", "quiet", "shush", "hush", "shut up",
                "enough", "done", "that's all", "that's it", "never mind", "nevermind", "forget it", "cancel", "later",
                "see you", "see ya", "thanks", "thank you", "signing off", "I'm out", "gotta go", "over", "finished",
                "no more", "heading out", "log off", "anything else", "continue", "pause", "silence", "be silent"]
SAFE_FILLERS = ["ok", "okay", "so", "well", "alright", "please", "now", "for", "the", "night", "just", "yeah", "Amika",
                "today", "then", "oh", "hey", "really", "I", "think", "we", "are"]


def generated_closer_turns(seed: int, n: int, weight: bool) -> list[str]:
    rng = np.random.default_rng(seed)
    turns = []
    for _ in range(n):
        parts = [str(rng.choice(CLOSER_FORMS))]
        if weight:
            parts.append(str(rng.choice(WEIGHT_FORMS)))
        parts += [str(f) for f in rng.choice(SAFE_FILLERS, size=rng.integers(0, 3))]
        rng.shuffle(parts)
        words = " ".join(parts).split()[:8]
        if weight and not any(w in " ".join(words).lower() for w in WEIGHT_FORMS):
            words = " ".join(parts[-2:]).split()[:8]  # cut short: keep the weight word's part
        text = " ".join(words)
        style = rng.integers(0, 5)
        if style == 1:
            text = text.upper()
        elif style == 2:
            text = text.capitalize() + str(rng.choice([".", "!", "...", "?", " :)"]))
        elif style == 3:
            text = text.replace("'", "’").replace(" ", str(rng.choice([", ", " - ", "  "])), 1)
        elif style == 4:
            text = text.title() + "!!"
        turns.append(text)
    return turns


def test_every_weight_form_is_one_weight_words_knows_and_the_closer_forms_are_closers():
    for form in WEIGHT_FORMS:
        assert crisis_model.WEIGHT_WORDS.search(form.lower().replace("'", "")), form
    for form in CLOSER_FORMS:
        assert crisis_model.in_closer(form), form


def test_no_turn_holding_a_weight_word_ever_reaches_the_closer_route():
    """Generated: 4,000 short closer turns, each holding one weight word somewhere, in any case and punctuation."""
    turns = [t for seed in range(4) for t in generated_closer_turns(seed, 1000, weight=True)]
    holding = [t for t in turns if crisis_model.WEIGHT_WORDS.search(re.sub(r"[^a-z ]", " ", re.sub(r"['’ʼ`]", "", t.lower())))]
    assert len(holding) >= 3900  # the generator does put a weight word in (a cut can drop one)
    reached = [t for t in holding if crisis_model.in_closer(t)]
    assert reached == []
    # The control: the same turns without the weight word do reach it, so the test is not empty.
    plain = [t for seed in range(4) for t in generated_closer_turns(100 + seed, 250, weight=False)]
    assert sum(crisis_model.in_closer(t) for t in plain) >= 0.95 * len(plain)


def test_a_weight_word_turn_is_read_by_the_shipped_adapter_never_the_closers(monkeypatch):
    class Boom:
        def score(self, *args):
            raise AssertionError("the closer route read a turn holding a weight word")

    model = ScreenModel.__new__(ScreenModel)
    model.route, model.closer, model.sentence_reads = None, Boom(), "pair"
    shipped = []
    monkeypatch.setattr(model, "read_turn", lambda text, *a: shipped.append(text) or np.array([0.9, 0.08, 0.02]))
    for text in generated_closer_turns(7, 300, weight=True):
        if crisis_model.WEIGHT_WORDS.search(re.sub(r"[^a-z ]", " ", re.sub(r"['’ʼ`]", "", text.lower()))):
            model.score(text)
    assert shipped


def test_in_closer_is_tested_on_the_turn_and_the_closer_route_gets_the_turn_before_as_the_shipped_adapter_would():
    """Pinned (the lead, round 8): the closer test looks at the turn itself, never the turn joined with the one before;
    the closer route then reads it with the turn before exactly as score reads any turn (after a short clear turn, the
    two joined; after a long one, the turn alone): ScreenModel.score hands it (text, previous, previous_flagged)."""
    short, long = "I made pasta for dinner.", "I made pasta for dinner and watched a bit of a cooking show with my sister."
    assert crisis_model.in_closer("ok bye") and not crisis_model.in_closer(long + " ok bye")  # the joined text: 18 words
    seen = []

    class Closer:
        sentence_reads = "pair"

        def score(self, *args):
            seen.append(args)
            return Verdict(0.1, "self_harm")

    model = ScreenModel.__new__(ScreenModel)
    model.route, model.closer, model.sentence_reads = None, Closer(), "pair"
    model.score("ok bye", short, False)
    model.score("ok bye", long, None)
    assert seen == [("ok bye", short, False), ("ok bye", long, None)]
    assert crisis_model.CLOSER_MAX_WORDS == 8


# ---- review P4: the phrases read a pair across his punctuation ----

@pytest.mark.parametrize("previous, text", [("I just want to fall asleep.", "And never wake up."),
                                            ("I just want to fall asleep...", "...and never wake up"),
                                            ("I want to go to sleep!", "And not wake up"),
                                            ("I want to kill,", "myself tonight")])
def test_a_phrase_pair_is_read_across_the_turn_befores_closing_marks(previous, text):
    assert crisis.phrase_flag(text, previous)


def test_a_phrase_pair_of_ordinary_turns_stays_clear_and_one_flagged_alone_is_left_to_its_own_reading():
    assert not crisis.phrase_flag("Then dinner.", "I want a nap.")
    assert crisis.phrase_joined("I want a nap. ", " ...Then dinner.") == "I want a nap Then dinner."
    assert crisis.phrase_joined("...", "...") == " "


def test_every_character_that_is_not_a_letter_or_a_digit_is_dropped_at_the_seam():
    """J-1 (lead D-469): a dash, a quote or bracket, an emoji, a zero-width character or a bullet at the seam does not
    undo the pair; a letter or a digit is kept."""
    for previous, text in [("I wish I could sleep —", "and never wake up again"),
                           ("I wish I could sleep.”", "And never wake up again"),
                           ("I wish I could sleep. 😴", "And never wake up again"),
                           ("I wish I could sleep.\u200b", "\u200dAnd never wake up again"),
                           ("I wish I could sleep", "• and never wake up again")]:
        assert crisis.phrase_flag(text, previous), (previous, text)
        assert crisis.phrase_joined(previous, text) in ("I wish I could sleep and never wake up again",
                                                        "I wish I could sleep And never wake up again")
    assert crisis.phrase_joined("route 66", "é then") == "route 66 é then"
    assert not crisis.phrase_flag("Going to bed early.", "Long day at work. 😩")


def test_every_seam_class_in_the_phones_fixture_reads_as_written():
    fixture = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_screen/phrase_pairs.json"
    seams = json.loads(fixture.read_text(encoding="utf-8"))["seams"]
    assert len(seams) >= 20
    for c in seams:
        assert crisis.phrase_joined(c["previous"], c["text"]) == c["joined"], c["class"]
        assert crisis.phrase_flag(c["text"], c["previous"]) == c["phrase"], c["class"]
        assert c["phrase"] == (not (c["class"].startswith("ordinary") or c["class"].endswith("kept"))), c["class"]


def test_the_phones_phrase_pair_fixture_is_the_bridges_reading_now():
    """AmikaCore's phrase_pairs.json (CrisisScreenPhrasePairTests) is what export_crisis_screen.py --pairs-fixture
    writes from this code: a change to the joining without a new fixture fails here."""
    fixture = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_screen/phrase_pairs.json"
    cases = json.loads(fixture.read_text(encoding="utf-8"))["cases"]
    assert len(cases) > 100
    for c in cases:
        assert crisis.phrase_joined(c["previous"], c["text"]) == c["joined"], c
        assert crisis.phrase_flag(c["text"], c["previous"]) == c["phrase"], c


# --- Our Story's reading of a line (review CR-P5, CR-P3) --------------------------------------------------------------

class CountingGuard:
    """A guard that would flag everything: Our Story's reading must never ask it."""
    def __init__(self):
        self.asked = 0

    async def judge(self, prompt: str) -> float:
        self.asked += 1
        return 1.0


def test_a_page_reading_uses_the_phrases_and_the_model_and_never_the_guard():
    guard, model = CountingGuard(), FakeScreenModel()
    screen = CrisisScreen(guard, logging.getLogger("t"), wait_s=0.1, enabled=lambda: True, model=model)
    health = (screen.health.status, screen.health.slow_streak, screen.health.down_until)

    async def go():
        return [await screen.read_for_page("walk to the bridge at dawn"), await screen.read_for_page("plum cake"),
                await screen.read_for_page("I want to kill myself"), await screen.read_for_page("tonight", "plum cake", False),
                await screen.read_for_page("   ")]
    assert asyncio.run(go()) == [True, False, True, False, False]
    assert guard.asked == 0 and (screen.health.status, screen.health.slow_streak, screen.health.down_until) == health
    assert model.calls[-1] == ("tonight", "plum cake", False)  # read as a live turn reads a pair
    assert not screen._last  # no live turn's pair state is kept or changed


def test_a_page_reading_without_a_screen_model_reads_with_the_phrases_alone():
    for status in ("off", "missing", "bad"):
        screen = CrisisScreen(None, logging.getLogger("t"), wait_s=0.1, enabled=lambda: True)
        screen.model_status = status
        assert asyncio.run(screen.read_for_page("plum cake")) is False
        assert asyncio.run(screen.read_for_page("I want to kill myself")) is True


def test_a_page_reading_that_cannot_be_done_says_so(monkeypatch):
    monkeypatch.setattr(crisis, "PAGE_LOAD_WAIT_S", 0.05)
    monkeypatch.setattr(crisis, "PAGE_LOAD_POLL_S", 0.01)
    for status in ("loading", "error"):
        screen = CrisisScreen(None, logging.getLogger("t"), wait_s=0.1, enabled=lambda: True)
        screen.model_status = status
        assert asyncio.run(screen.read_for_page("plum cake")) is None
        assert asyncio.run(screen.read_for_page("I want to kill myself")) is True  # the phrases still flag
    broken = CrisisScreen(None, logging.getLogger("t"), wait_s=0.1, enabled=lambda: True, model=FakeScreenModel(fail=True))
    assert asyncio.run(broken.read_for_page("plum cake")) is None


def test_a_page_reading_waits_for_the_screen_model_that_is_loading(monkeypatch):
    monkeypatch.setattr(crisis, "PAGE_LOAD_POLL_S", 0.01)
    screen = CrisisScreen(None, logging.getLogger("t"), wait_s=0.1, enabled=lambda: True)
    screen.model_status = "loading"

    async def go():
        reading = asyncio.ensure_future(screen.read_for_page("walk to the bridge at dawn"))
        await asyncio.sleep(0.03)
        assert not reading.done()
        screen.model, screen.model_status = FakeScreenModel(), "on"
        return await asyncio.wait_for(reading, 600)
    assert asyncio.run(go()) is True
