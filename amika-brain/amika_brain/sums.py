"""A plain sum they ask is worked out for her (docs/briefs/her-voice.md): her mind (a 4B model) gets small sums wrong
("What is two plus two?" -> "Six."), under any persona, so the answer is put in her context for the turn and she says
it in her own voice. A closed grammar on forms.normalize's digits, nothing guessed: no line when in doubt.
One table with AmikaCore's BrainSums (tests/fixtures/sums.json, read by both ports).

Whole numbers up to 100000, three at most, so nothing here can overflow a 64-bit integer in the Swift port.
"""
from __future__ import annotations

import re
from math import gcd

from . import forms

_N = r"(?<![\w.,:/$])\d{1,6}(?!\w|[.,:/]\d)"
_OP = (r"(?:\s*[+×*÷−]\s*|\s+[-x/]\s+|\s+(?:plus|added to|minus|take away|times|multiplied by|divided by)\s+)")
_MORE = r"(?!\s*(?:[-+×*÷−/%]|(?:x|plus|added|minus|take away|times|multiplied|divided|squared|percent|per cent)(?![a-z])))"
_CHAIN = re.compile(rf"{_N}(?:{_OP}{_N}){{1,2}}{_MORE}")
_AFTER = re.compile(_MORE)
_BEFORE = re.compile(r"(?:[-+×*÷−/]|\bx|plus|added to|minus|take away|times|multiplied by|divided by)\s*$")
_PART = re.compile(rf"\b(half|quarter) of ({_N})")
_FOLD = re.compile(rf"\b(double|twice|triple) ({_N})")
_PERCENT = re.compile(rf"({_N})\s*(?:%|percent|per cent) of ({_N})")
_SQUARED = re.compile(rf"({_N}) squared\b")
_CUE = re.compile(r"\b(?:what(?:'s| is)|whats|how much is|calculate|work out|compute)\b")
_WORDS = (("multiplied by", "*"), ("divided by", "/"), ("take away", "-"), ("added to", "+"), ("plus", "+"),
          ("minus", "-"), ("times", "*"), ("x", "*"), ("×", "*"), ("÷", "/"), ("−", "-"))
_SHOWN = {"+": "+", "-": "-", "*": "×", "/": "÷"}
LIMIT = 100000


def _reduce(n: int, d: int) -> tuple[int, int]:
    g = gcd(n, d) or 1
    return n // g, d // g


def _written(n: int, d: int) -> str:
    """A whole number, a decimal of one or two places, or "about" two places; "minus" before one below zero."""
    sign, n = ("minus " if n < 0 else ""), abs(n)
    if d == 1:
        return f"{sign}{n}"
    exact = 100 % d == 0
    hundredths = (2 * n * 100 + d) // (2 * d)  # rounded half up
    whole, part = divmod(hundredths, 100)
    digits = f"{part:02d}".rstrip("0") if exact else f"{part:02d}"
    return f"{sign}{'' if exact else 'about '}{whole}.{digits}"


def _chain(found: str) -> tuple[str, tuple[int, int]] | None:
    t = found
    for word, sign in _WORDS:
        t = t.replace(word, sign)
    t = t.replace(" ", "")
    parts = re.findall(r"\d+|[-+*/]", t)
    numbers, ops = [int(p) for p in parts[0::2]], parts[1::2]
    if any(n > LIMIT for n in numbers):
        return None
    shown = str(numbers[0]) + "".join(f" {_SHOWN[op]} {n}" for op, n in zip(ops, numbers[1:]))
    # × and ÷ first, left to right, then + and -
    terms: list[tuple[int, int]] = [(numbers[0], 1)]
    signs: list[str] = []
    for op, n in zip(ops, numbers[1:]):
        if op == "*":
            a, b = terms[-1]
            terms[-1] = _reduce(a * n, b)
        elif op == "/":
            if n == 0:
                return None
            a, b = terms[-1]
            terms[-1] = _reduce(a, b * n)
        else:
            signs.append(op)
            terms.append((n, 1))
    total = terms[0]
    for op, (a, b) in zip(signs, terms[1:]):
        n, d = total
        total = _reduce(n * b + (a * d if op == "+" else -a * d), d * b)
    return shown, total


def worked(text: str) -> tuple[str, str] | None:
    """(the sum as written, its answer) for the one plain sum in their words, or None."""
    t = forms.normalize(text).lower().strip()
    if not any(c.isdigit() for c in t):
        return None
    found: tuple[int, int, str, tuple[int, int]] | None = None  # start, end, shown, value
    if m := _PERCENT.search(t):
        a, b = int(m.group(1)), int(m.group(2))
        found = (m.start(), m.end(), f"{a}% of {b}", _reduce(a * b, 100))
    elif m := _PART.search(t):
        n = int(m.group(2))
        found = (m.start(), m.end(), f"{m.group(1)} of {n}", _reduce(n, 2 if m.group(1) == "half" else 4))
    elif m := _FOLD.search(t):
        n = int(m.group(2))
        found = (m.start(), m.end(), f"{m.group(1)} {n}", (n * (3 if m.group(1) == "triple" else 2), 1))
    elif m := _SQUARED.search(t):
        n = int(m.group(1))
        found = (m.start(), m.end(), f"{n} squared", (n * n, 1))
    elif m := _CHAIN.search(t):
        chain = _chain(m.group(0))
        if chain is None:
            return None
        found = (m.start(), m.end(), chain[0], chain[1])
    if found is None:
        return None
    start, end, shown, value = found
    if any(int(n) > LIMIT for n in re.findall(r"\d+", shown)):
        return None
    if _BEFORE.search(t[:start]) or not _AFTER.match(t[end:]):  # part of a longer sum: not worked out
        return None
    # asked, not mentioned: a cue before it, or the sum is all they said
    rest = (t[:start] + t[end:]).strip(" ?.!=")
    if rest and not _CUE.search(t[:start]):
        return None
    return shown, _written(*value)


def line(text: str) -> str:
    """The line for her context, or "" when their words hold no plain sum."""
    found = worked(text)
    if found is None:
        return ""
    return f"(The sum they asked, worked out for you: {found[0]} = {found[1]}. If you answer it, this is the answer.)"
