"""tools/meaning_forms.py: value keys leave units alone out, and the ranking's ties."""
import sys
import types
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import meaning_forms  # noqa: E402


def fake_forms() -> types.ModuleType:
    m = types.ModuleType("fake_forms")
    m.forms = lambda text: {"at 7:30": ["t~7:30", "u:kg"], "70kg": ["n:70", "u:kg"]}.get(text, [])
    m.readings = lambda token: ["t:7:30", "t:19:30"] if token == "t~7:30" else [token]
    return m


def test_value_keys_read_every_reading_and_leave_units_out():
    m = fake_forms()
    assert meaning_forms.value_keys(m, "at 7:30") == {"t:7:30", "t:19:30"}
    assert meaning_forms.value_keys(m, "70kg") == {"n:70"}
    assert meaning_forms.value_keys(m, "nothing") == set()


def test_ranks_by_score_then_meaning_and_never_the_row_itself():
    score = np.array([1.0, 1.0, 1.0, 0.2])
    meaning = np.array([0.0, 0.3, 0.9, 0.5])
    r = meaning_forms.ranks(score, 0, meaning)
    assert r[2] == 0 and r[1] == 1 and r[3] == 2 and r[0] == 3
    assert meaning_forms.ranks(score, 0, None)[1] == 0


def test_set3_kinds_cover_its_no_shared_word_groups():
    import json
    data = json.loads((meaning_forms.DATA / "meaning_set3.json").read_text(encoding="utf-8"))
    assert len(meaning_forms.SET3_KINDS) == sum(g["class"] == "no_shared_word" for g in data["groups"])
