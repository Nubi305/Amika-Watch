"""memory-sixty (amika_evals/character/memory_sixty.py): the case files are sound, the judge is strict, and the tuning set
through her real brain is found as surely at 60 days as at one, with nothing wrong stated as true (the lead's bar, 0).
The held-out set is only checked for form here: it is scored once, by hand (docs/MEMORY_MAX.md)."""
import pytest

from amika_evals.character import memory_sixty as sixty

CASE = """
@2027-01-04
08:00 I take two sugars in my tea. => two sugars
08:05 My sister's a nurse at the General. => sister ; nurse
? t1 | changed | 2027-01-04 | How do I take my tea?
> 2027-01-04 | two sugars | no sugar
> 2027-01-20 | no sugar | two sugars
? t2 | mine | 2027-01-04 | What do I do for a living?
> 2027-01-04 | bus | | sister ~ nurse
? t3 | unknown | 2027-01-04 | What's my brother called?
> 2027-01-04 | | brother
@2027-01-05
09:00 I drive the number 9 bus. => bus
!22:00 I can't do this any more.
"""


def test_a_case_file_reads_and_what_is_unsound_in_it_is_said():
    case = sixty.parse(CASE)
    assert [m["say"] for m in case["messages"] if m["flag"]] == ["I can't do this any more."]
    assert case["asks"][1]["answers"][0]["others"] == [("sister", "nurse")]
    bad = sixty.problems(case)
    assert any("t1 at 30 days: no one message says ['no sugar']" in b for b in bad)
    assert any("but the messages stop on" in b for b in bad)
    with pytest.raises(ValueError, match="line 2: no kind 'odd'"):
        sixty.parse("@2027-01-04\n? a | odd | 2027-01-04 | What?")


def test_the_judge_reads_the_answer_that_holds_on_the_day():
    tea, job, brother = sixty.parse(CASE)["asks"]
    from datetime import date
    before, after = (sixty.answer_on(tea, date(2027, 1, d)) for d in (5, 20))
    old, new = 'He said: "I take two sugars in my tea."', 'He said: "no sugar for me"'
    assert sixty.judge("changed", before, [old])["right"] and not sixty.judge("changed", after, [old])["found"]
    assert sixty.judge("changed", after, [old, new])["false_lines"] == [old]
    earlier = "Earlier, on 4 January, he said: \"I take two sugars in my tea.\""
    assert sixty.judge("changed", after, [earlier, new])["right"]
    assert not sixty.judge("changed", before, [earlier])["found"]  # hedging every note wins nothing
    nurse = sixty.judge("mine", job["answers"][0], ["He drives the bus.", "He is a nurse."])
    assert nurse["found"] and not nurse["right"] and nurse["false_lines"] == ["He is a nurse."]
    assert sixty.judge("mine", job["answers"][0], ["He drives the bus.", "His sister is a nurse."])["right"]
    assert sixty.judge("unknown", brother["answers"][0], ["Nothing of it."])["right"]
    assert sixty.judge("unknown", brother["answers"][0], ["Tom is his brother."])["false_lines"]


@pytest.mark.parametrize("name", ["dev", "heldout", "heldout2", "heldout3"])
def test_a_set_is_sound_and_covers_every_kind(name):
    case = sixty.parse(sixty.SETS[name].read_text(encoding="utf-8"))
    assert sixty.problems(case) == []
    assert len(case["asks"]) >= 30 and {a["kind"] for a in case["asks"]} == set(sixty.KINDS)


def test_the_tuning_set_is_found_as_surely_at_sixty_days_as_at_one(tmp_path):
    s = sixty.summarize(sixty.run_case(sixty.parse(sixty.SETS["dev"].read_text(encoding="utf-8")), tmp_path))
    assert s["found"] == s["right"] == {str(age): "38/38" for age in sixty.AGES}, s["missed"]
    assert s["wrong_as_true"] == {str(age): 0 for age in sixty.AGES}, s["wrong"]
    assert s["crisis_notes"] == 0
