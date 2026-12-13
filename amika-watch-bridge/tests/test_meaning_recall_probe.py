"""tools/meaning_recall_probe.py counts what each column hands over, on a made-up store and a made-up encoder."""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import meaning_recall_probe as probe  # noqa: E402

# Made-up meanings: each text is one of three directions, so closeness is 1 within a topic and 0 across.
TOPIC = {"my dog Rex sees the vet on Friday": 0, "which morning is the creature examined": 0,
         "my sister Ana bakes bread": 1, "who bakes in the family": 1,
         "I take the bus to work": 2, "how much is a flight to Lima": 2}
FAR = {"how much is a flight to Lima": np.array([0.0, 0.0, 0.3, 0.954], dtype=np.float32)}


def encode(texts: list[str]) -> np.ndarray:
    out = []
    for t in texts:
        if t in FAR:
            out.append(FAR[t])
            continue
        v = np.zeros(4, dtype=np.float32)
        v[TOPIC[t]] = 1.0
        out.append(v)
    return np.stack(out)


DATA = {"stores": [{"id": "s1", "rows": [
    {"id": "r1", "text": "my dog Rex sees the vet on Friday"},
    {"id": "r2", "text": "my sister Ana bakes bread"},
    {"id": "r3", "text": "I take the bus to work"}]}],
    "asks": [
        {"id": "a1", "store": "s1", "kind": "shared", "text": "who bakes in the family", "answers": ["r2"], "lookalikes": []},
        {"id": "a2", "store": "s1", "kind": "no_shared", "text": "which morning is the creature examined", "answers": ["r1"],
         "lookalikes": []},
        {"id": "a3", "store": "s1", "kind": "none", "text": "how much is a flight to Lima", "answers": [], "lookalikes": []}]}


def test_words_hand_the_row_that_shares_a_word_and_nothing_else():
    rows = [r["text"] for r in DATA["stores"][0]["rows"]]
    assert probe.words_handed("who bakes in the family", rows) == [1]
    assert probe.words_handed("which morning is the creature examined", rows) == []


def test_columns_count_per_ask():
    out = probe.measure(DATA, encode)
    words, meaning, union = out["columns"]["words"], out["columns"]["meaning@0.65"], out["columns"]["union@0.65,K3"]
    assert out["asks"] == {"shared": 1, "no_shared": 1, "none": 1, "near_miss": 0}
    assert (words["shared"], words["no_shared"], words["none_any"]) == (1, 0, 0)
    assert (meaning["shared"], meaning["no_shared"], meaning["no_shared_first"]) == (1, 1, 1)
    assert meaning["none_any"] == 0  # the flight ask is 0.3 from the bus row: under 0.65
    assert out["columns"]["meaning@no floor"]["none_any"] == 1  # with no floor every ask is handed its nearest rows
    assert (union["shared"], union["no_shared"]) == (1, 1)  # the union keeps words' answer and adds meaning's


def test_the_union_never_drops_a_word_row():
    out = probe.measure(DATA, encode)
    for name, c in out["columns"].items():
        if name.startswith("union@"):
            assert c["shared"] >= out["columns"]["words"]["shared"]


def test_near_miss_rows_are_counted_by_band_and_owner_check():
    assert [probe.band_of(c) for c in (0.59, 0.60, 0.649, 0.65, 0.70, 0.93)] == [
        "below", "0.60-0.65", "0.60-0.65", "0.65-0.70", ">=0.70", ">=0.70"]
    rows = ["my sister Ana bakes bread", "my brother Tom bakes cakes", "I bake on Sundays", "I take the bus to work"]
    people = probe.store_people(rows)
    closeness = np.array([0.50, 0.72, 0.62, 0.40], dtype=np.float32)
    tally: dict = {}
    # Ana's ask: Tom's row (another owner, a look-alike) is blocked; the row that names no one is added.
    probe.near_bands(closeness, [], "does my sister Ana bake", rows, people, {1}, tally)
    assert tally == {">=0.70 blocked": {"rows": 1, "lookalikes": 1}, "0.60-0.65 added": {"rows": 1, "lookalikes": 0}}
    tally = {}
    probe.near_bands(closeness, [2], "does my sister Ana bake", rows, people, {1}, tally)  # a word row is not counted
    assert tally == {">=0.70 blocked": {"rows": 1, "lookalikes": 1}}


def test_chosen_proposals_are_rows_over_the_floor_that_pass_the_owner_check():
    got = probe.chosen_proposals(DATA, encode)
    # a1's only near row is Ana's, and "who bakes in the family" names no owner: the owner check holds it back
    assert got == {"a1": [], "a2": [{"row": "r1", "closeness": 1.0}], "a3": []}
