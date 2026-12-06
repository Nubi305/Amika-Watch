"""The intent head's tools (tools/train_intent_head.py, tools/intent_overlap.py) and its made-up data."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

import intent_overlap as overlap  # noqa: E402
import train_intent_head as trainer  # noqa: E402


def norm(text: str) -> str:
    return " ".join(re.findall(r"[a-z0-9']+", text.lower()))


def test_data_files_are_well_formed_and_apart():
    train = trainer.read_lines(trainer.TRAIN) + trainer.read_lines(trainer.DATA / "intent_train_extra.tsv")
    dev = trainer.read_lines(trainer.DEV)
    for lines in (train, dev):
        assert {label for label, _ in lines} == {0, 1, 2}
    assert len(train) >= 2200 and len(dev) >= 400
    # Dev is never trained on: no line of it in train, and no shared run of 5 words.
    dev_exact = {norm(t) for _, t in dev}
    dev_grams = set().union(*(overlap.grams(overlap.words(t)) for _, t in dev))
    assert not any(norm(t) in dev_exact for _, t in train)
    assert not any(overlap.grams(overlap.words(t)) & dev_grams for _, t in train)
    # The rules' verdicts are for exactly these dev lines.
    rules = json.loads((trainer.DATA / "intent_dev_rules.json").read_text(encoding="utf-8"))
    assert [r["text"] for r in rules] == [t for _, t in dev]


def test_read_lines_refuses_a_bad_label(tmp_path):
    bad = tmp_path / "bad.tsv"
    bad.write_text("X\tsomething\n", encoding="utf-8")
    with pytest.raises(ValueError):
        trainer.read_lines(bad)


def test_fit_separates_a_toy_set():
    rng = np.random.default_rng(0)
    centers = np.eye(3, 8) * 4
    y = np.repeat(np.arange(3), 30)
    x = (centers[y] + rng.normal(0, 0.5, (90, 8))).astype(np.float32)
    w, b = trainer.fit(x, y)
    assert (trainer.probs(w, b, x).argmax(1) == y).mean() > 0.95


def test_curve_counts_and_picks_the_lowest_threshold():
    # Two talk lines the rules take (one the head reads as talk), two requests the rules take, two they miss.
    y = np.array([0, 0, 1, 2, 1, 0])
    takes = np.array([True, True, True, True, False, False])
    p = np.array([[0.95, 0.03, 0.02], [0.2, 0.7, 0.1], [0.1, 0.8, 0.1], [0.6, 0.1, 0.3],
                  [0.01, 0.98, 0.01], [0.97, 0.02, 0.01]])
    c = trainer.curve(p, y, takes)
    assert c["rules"] == {"talk_taken": 2, "talk": 3, "requests_taken": 2, "requests": 3}
    at = {r["at"]: r for r in c["veto"]}
    assert at[0.5] == {"at": 0.5, "talk_still_taken": 1, "requests_lost": 1}
    assert at[0.99] == {"at": 0.99, "talk_still_taken": 2, "requests_lost": 0}
    assert c["veto_at"] == 0.5 and c["flag_at"] == 0.5
    flag = {r["at"]: r for r in c["flag"]}[0.5]
    assert flag["missed_caught"] == 1 and flag["missed"] == 1 and flag["false_flags"] == 0


def test_overlap_words_and_grams():
    assert overlap.words("Set a TIMER, for 10’s") == ["set", "a", "timer", "for", "10's"]
    assert overlap.grams(["a", "b", "c", "d", "e", "f"]) == {("a", "b", "c", "d", "e"), ("b", "c", "d", "e", "f")}
    assert overlap.grams(["a", "b"]) == set()


def tiny_encoder(layers: int = 12, hidden: int = 8):
    from bridge import crisis_model

    rng = np.random.default_rng(1)
    config = {"num_attention_heads": 2, "layer_norm_eps": 1e-12, "num_hidden_layers": layers}
    w = {"embeddings.word_embeddings.weight": rng.normal(size=(20, hidden)),
         "embeddings.position_embeddings.weight": rng.normal(size=(16, hidden)),
         "embeddings.token_type_embeddings.weight": rng.normal(size=(2, hidden)),
         "embeddings.LayerNorm.weight": np.ones(hidden), "embeddings.LayerNorm.bias": np.zeros(hidden)}
    for i in range(layers):
        p = f"encoder.layer.{i}."
        for n in ("query", "key", "value"):
            w[p + f"attention.self.{n}.weight"] = rng.normal(size=(hidden, hidden)) * 0.3
            w[p + f"attention.self.{n}.bias"] = np.zeros(hidden)
        w[p + "attention.output.dense.weight"] = rng.normal(size=(hidden, hidden)) * 0.3
        w[p + "attention.output.dense.bias"] = np.zeros(hidden)
        w[p + "intermediate.dense.weight"] = rng.normal(size=(2 * hidden, hidden)) * 0.3
        w[p + "intermediate.dense.bias"] = np.zeros(2 * hidden)
        w[p + "output.dense.weight"] = rng.normal(size=(hidden, 2 * hidden)) * 0.3
        w[p + "output.dense.bias"] = np.zeros(hidden)
        for ln in ("attention.output.LayerNorm", "output.LayerNorm"):
            w[p + ln + ".weight"], w[p + ln + ".bias"] = np.ones(hidden), np.zeros(hidden)
    return crisis_model.Encoder(w, config)


def test_diagnostic_features_match_the_encoder():
    import intent_diagnostics as diag

    enc = tiny_encoder()
    batch = [[1, 5, 7, 2], [1, 9, 2]]
    assert np.allclose(diag.features(enc, batch, "A"), enc(batch), atol=1e-5)
    v2 = diag.features(enc, batch, "V2")
    assert v2.shape == (2, 8 * (len(diag.LAYERS) + 1))
    assert np.allclose(v2[:, 3 * 8:4 * 8], enc(batch), atol=1e-5)  # layer 12's mean is the screen's vector


def test_diagnostic_heads_separate_a_toy_set():
    import intent_diagnostics as diag

    rng = np.random.default_rng(0)
    y = np.repeat(np.arange(3), 30)
    x = (np.eye(3, 8)[y] * 4 + rng.normal(0, 0.5, (90, 8))).astype(np.float32)
    for cfg in diag.GRID:
        assert (diag.mlp_fit(x, y, 3, *cfg)(x).argmax(1) == y).mean() > 0.95
    y2 = np.minimum(y, 1)
    assert (diag.mlp_fit(x, y2, 2, 0, 1e-3, 400)(x).argmax(1) == y2).mean() > 0.95


def test_gauge_counts_match_the_swift_test_and_show_no_text(capsys):
    import intent_gauge as gauge

    labels = gauge.labels()
    assert len(labels) == 406
    assert [lab for lab, _ in trainer.read_lines(trainer.DEV)] == [("talk", "hands", "mac").index(x) for x in labels]
    verdicts = json.loads((trainer.DATA / "intent_dev_gauge_verdicts.json").read_text(encoding="utf-8"))
    c = gauge.count(labels, verdicts)
    # Loose: true for any rules (the verdict file is the rules at one commit; the gauge never gates a rule change).
    assert c["talk"] + c["hands"] + c["mac"] == 406
    for fam in ("hands", "mac"):
        assert c[f"{fam}_right"] + c[f"{fam}_wrong"] + c[f"{fam}_nobody"] == c[fam]
    lines = gauge.report(c)
    texts = [line["text"] for line in json.loads(gauge.FIXTURE.read_text(encoding="utf-8"))["lines"]]
    assert not any(t in out for t in texts if len(t) > 3 for out in lines)  # counts only


def test_gauge_counting_follows_the_families():
    import intent_gauge as gauge

    labels = ["talk", "talk", "hands", "hands", "hands", "mac", "mac", "mac"]
    a, b, none = {"hands": True, "mac": False}, {"hands": False, "mac": True}, {"hands": False, "mac": False}
    c = gauge.count(labels, [a, b, a, none, b, b, a, none])
    assert (c["talk_by_hands"], c["talk_by_mac"], c["talk_taken"], c["talk_taken_lines"]) == (1, 1, 2, [1, 2])
    assert (c["hands_right"], c["hands_wrong"], c["hands_nobody"]) == (1, 1, 1)
    assert (c["mac_right"], c["mac_wrong"], c["mac_nobody"]) == (1, 1, 1)
    with pytest.raises(ValueError):
        gauge.count(labels, [a])
