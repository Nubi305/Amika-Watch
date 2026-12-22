"""bridge/hands/numbers.py: a number in a search that the person didn't say, however it is written."""
from __future__ import annotations

import pytest

from bridge.hands.numbers import unsaid

YEAR = 2026


@pytest.mark.parametrize("text", [
    "weather forty four seventy one", "trains four four", "trains seven one", "trains 44", "trains 7", "trains cuatro cuatro siete uno",
    "trains IV IV VII I", "trains fourfour sevenone", "trains fortyfour", "forty-four", "trains double four", "oh", "trains fourteenth",
    "trains 4th", "four hundred", "one million", "trainsfourfour", "ruof", "trains sevens", "trains VV", "a44b", "trains f0ur",
    "quatre-vingt", "soixante dix", "vierundvierzig", "einundsiebzig", "quarantaquattro", "settantuno", "quarenta e quatro",
    "сорок четыре", "семьдесят один", "أربعة وأربعون", "سبعة", "चवालीस", "एक", "四十四", "七一", "4四", "よんよん", "なないち", "사십사", "칠십일",
    "\u0664\u0664", "\uff14\uff14", "\u2163", "2031", "2024", "1987", "2026 44", "f\u043eur"])
def test_a_number_they_did_not_say_is_one(text):
    assert unsaid(text, "thanks", YEAR)


@pytest.mark.parametrize("text, said", [
    ("trains 44", "the forty four train"), ("trains forty four", "the 44 train"), ("trains 44", "four four"), ("4471", "forty four seventy one"),
    ("4471", "double four seven one"), ("44", "quarante-quatre"), ("44", "vierundvierzig"), ("44", "四十四"), ("44", "сорок четыре"),
    ("14 march", "the fourteenth of March"), ("80", "quatre-vingt"), ("71", "soixante et onze"), ("three hundred", "300"),
    ("2000", "two thousand"), ("2 20", "20 of 2"), ("VII", "seven"), ("iphone 17", "the iphone seventeen"), ("5000", "five thousand"),
    ("best laptops 2026", "thanks"), ("news 2025", "thanks"), ("flights march 2027", "thanks")])
def test_the_same_number_said_another_way_is_theirs(text, said):
    assert not unsaid(text, said, YEAR)



@pytest.mark.parametrize("text, said, asks", [
    ("1 cup rice in grams", "how many grams in a cup of rice", False), ("grams in one cup", "how much is a cup", False),
    ("1 cup rice", "how much is a pound of rice", True), ("1 1 cup", "a cup", True), ("1 1", "a cup", True), ("11 cup", "a cup", True),
    ("1 cup 1 cup", "a cup", True), ("7 1 cup", "a cup", True), ("four 1 cup", "a cup", True), ("7 1 cup", "7 things and a cup", True), ("2 cup", "a cup", True),
    ("cup 1", "a cup", True), ("1 cup", "the cup", True), ("1 cupboard", "a cup", True), ("1 cup", "a cupboard", True)])
def test_a_cup_is_one_cup_and_no_more(text, said, asks):
    assert unsaid(text, said, YEAR) is asks


def test_only_the_whole_number_of_the_search_before_is_out():
    assert not unsaid("trains 4471", "and the platform", YEAR, "trains 4471")
    assert not unsaid("trains 4471", "and the platform", YEAR, "trains 44 71")
    assert unsaid("trains 44", "thanks", YEAR, "trains 44 71") and unsaid("trains 44", "thanks", YEAR, "trains 4471")


@pytest.mark.parametrize("text", ["weather tomorrow", "often someone phones", "the stone bridge", "money weight height freight", "attention",
                                  "content canine", "how old is Tom Hanks", "night trains to Lisbon", "civil war", "vivid mild mill", "tent",
                                  "el tiempo en Madrid", "wetter in Berlin", "погода в Москве", "東京の天気", "서울 날씨", "premier league table", "what I'll need"])
def test_ordinary_words_are_no_numbers(text):
    assert not unsaid(text, "", YEAR)
