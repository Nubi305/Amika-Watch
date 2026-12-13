"""tools/meaning_side.py: the separation numbers on made-up scores, and the pair set's shape."""
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import meaning_side  # noqa: E402


def test_separation_on_made_up_scores():
    r = meaning_side.separation(np.array([0.9, 0.8, 0.7, 0.6, 0.5, 0.95, 0.85, 0.75, 0.65, 0.55]),
                                np.array([0.1, 0.2, 0.62, 0.3]))
    assert r["positives"] == 10 and r["negatives"] == 4
    assert r["threshold_90"] == 0.55 and r["read_at_90"] == 9 and r["negatives_at_90"] == 1
    assert r["precision_at_90"] == 0.9
    assert r["read_with_0_negatives"] == 7
    assert r["auc"] == round(1 - 3 / 40, 3)


def test_perfect_and_tied():
    assert meaning_side.separation(np.array([1.0, 0.9]), np.array([0.1]))["auc"] == 1.0
    assert meaning_side.separation(np.array([0.5]), np.array([0.5]))["auc"] == 0.5


def test_the_pair_set_is_four_classes_of_40_and_anchors_are_not_fixture_lines():
    pairs = json.loads(meaning_side.PAIRS.read_text(encoding="utf-8"))["pairs"]
    counts = {c: sum(p["class"] == c for p in pairs) for c in {p["class"] for p in pairs}}
    assert counts == {"paraphrase": 40, "guess": 40, "made_up": 40, "someone_else": 40}
    assert len({p["said"].lower() for p in pairs}) == 160
    assert 8 <= len(meaning_side.ANCHORS) <= 12


def test_read_at_a_share_of_asks():
    pos = np.arange(100) / 100.0
    neg = np.array([0.03, 0.5, 0.99])
    r = meaning_side.read_at(pos, neg, 0.95)
    assert r["asks_read"] == 95 and r["threshold"] == 0.05 and r["look_alikes_read"] == 2
    assert meaning_side.read_at(pos, neg, 0.98)["look_alikes_read"] == 3
