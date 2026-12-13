"""tools/meaning_lead_words.py: the lead's word ranking (her recall's score) on made-up rows."""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import meaning_lead_words as lw  # noqa: E402


def test_the_query_is_his_words_then_their_synonyms_at_six_tenths():
    q = lw.query("my mum")
    assert q["mum"] == 1.0 and q["mother"] == 0.6


def test_a_shared_rare_word_scores_and_a_row_sharing_none_scores_zero():
    rows = ["Priya keeps bees on the allotment", "the bees at the allotment swarmed", "he likes jazz on Sundays",
            "his car is blue"]
    s, threshold = lw.scores(rows, 0)
    assert s[0] == -math.inf
    assert s[1] > 0 and s[1] >= threshold
    assert s[3] == 0
    assert s[1] > s[2]


def test_measure_counts_same_fact_rows_in_the_nearest_eight_by_class_and_kind():
    data = {"groups": [{"class": "plain", "anchor": "Priya keeps bees on the allotment",
                        "same": ["the allotment bees are Priya's"]},
                       {"class": "no_shared_word", "anchor": "his mother is a nurse",
                        "same": ["Ma works on a hospital ward"]}],
            "unrelated": [f"made-up row {n} about trains" for n in range(20)]}
    out = lw.measure(data, ["synonym kind"])
    assert out["of"] == 2
    assert out["by_class_8_12"]["plain"] == "1/1 of 1"
    # "mother" reaches "ma" through her synonyms: a no-shared-word row the word ranking still finds
    assert out["by_class_8_12"]["no_shared_word"] == "1/1 of 1"
    assert out["no_shared_word_by_kind_in_8"] == {"synonym kind": "1 of 1"}
