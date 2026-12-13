"""D-470 (1): recall care reads a decimal in their lines and rows as one number: the row splitter keeps it whole and the
number reader gives it one value (on the grounding side its whole part too). Made-up lines; Swift's RecallDecimalTests
reads the same list."""
import pytest

from amika_brain import recall_care as r

LINES = [
    'Coffee costs 4.20 at the place near work.',
    'Pip the cat weighs 4.6 kg.',
    'The ride to the lake is 12.4 km.',
    'Petrol was 1.62 a litre last week.',
    'The water bill was 58.20 this month.',
    'The desk is 1.8 m wide.',
    'The baby weighed 3.6 kg at birth.',
    'The fish tank pH was 7.2 this morning.',
    'The parcel is 3.25 kg.',
    'The suitcase weighed 21.5 kg at check-in.',
    'Streaming is 11.99 a month.',
    'The run on Sunday was 12.4 km.',
    'Delivery fee was 7.50.',
    'The shed is 2.4 m tall.',
    'My shoe size is 10.5.',
    'The kayak is 3.2 m long.',
    'The lamp was 39.95 in the sale.',
    'Bread from the bakery was 3.50.',
    'Battery lasts 9.5 hours now.',
    'The sofa was 1,250.50 with delivery.',
    'Interest is 4.75 percent.',
    'The tyre pressure is 2.3 bar.',
    'The tank holds 50.5 litres.',
    'Protein shake is 2.80.',
    'The drive took 2.5 hours.',
    'My pace was 5.15 per km.',
    'The heater uses 1.5 kW.',
    'The ticket was 14.50 each.',
    'The fence is 1.85 m high.',
    'Rent went up by 2.5 percent.',
]


@pytest.mark.parametrize("line", LINES)
def test_a_row_with_a_decimal_is_one_row(line):
    assert [s.strip() for s in r._sentences(line)] == [line]


@pytest.mark.parametrize("line", LINES)
def test_a_decimal_is_read_as_one_number(line):
    found = r._numbers(line)
    assert len(found) == 1 and len(found[0]) == 1 and min(found[0]) > r.DECIMAL


def test_the_values_both_ports_read():
    assert r._numbers("4.6 kg") == [{r.DECIMAL + 4600}]
    assert r._numbers("4.60") == r._numbers("4.6")
    assert r._numbers("1,250.50") == [{r.DECIMAL + 1250500}]
    assert r._numbers("10.5", alone=True) == [{r.DECIMAL + 10500, 10}, {5}]  # deed care still cuts at the dot
    assert r._numbers("version 3.2.1") == [{3}, {2}, {1}]  # a version is not a decimal


def test_a_wrong_decimal_does_not_stand_on_a_whole_number_held_elsewhere():
    g = r.Ground(["How much does Pip weigh, my cat?", "Pip weighs 4.6 kg.", "Pip is 6 years old."],
                 derive=["Pip weighs 4.6 kg.", "Pip is 6 years old."])
    assert not all(g.value(x, "Pip weighs 6.4 kg.") for x in r._numbers("Pip weighs 6.4 kg."))
    assert all(g.value(x, "Pip weighs 4.6 kg.") for x in r._numbers("Pip weighs 4.6 kg."))
