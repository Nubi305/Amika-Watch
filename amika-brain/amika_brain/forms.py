"""One form for the ways a value can be written, before a forgotten or fixed fact is compared with other lines.

The iPhone's Forget and Fix (AmikaCore MemoryForms.swift) compare a fact with every other line she holds. A value can
be written many ways: "thirty-eight" and "38", "52,000" and "52k", "7:30pm" and "19:30", "March 12" and "12th of
March", "70 kilos" and "70kg". `normalize` writes numbers as digits, and `forms` lists the value tokens a text holds:

- ``n:52000``   a number (number words, commas, "k", "grand", "thousand" and "million" read)
- ``t:19:30``   a clock time on the 24-hour clock
- ``t~7:30``    a time written without am or pm: it reads as 7:30 or 19:30 (`readings`)
- ``d:3-12``    a day of a month (month-day)
- ``d~3/12``    a slashed date both of whose numbers could be the month: 3-12 or 12-3 (`readings`)
- ``u:kg``      a unit after a number (its short and long spellings are one), or a currency (``u:usd``)
- ``x:vegan``   a small closed table: a diet and its plain description, and everyday names for a few things

The tables are closed and small on purpose (the lead's round-3 rule): a rewording outside them is the stated limit,
which the Forget sheet says out loud. The Swift twin reads the same table tests
(AmikaCore/Tests/AmikaCoreTests/Fixtures/forms/forms.json): both must give the same `normalize` and `forms` for every row.
Wiring this into memory.py is parity-guard's, later; nothing in memory.py calls it yet.
"""
from __future__ import annotations

import re

UNITS_WORDS = {
    "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
    "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16,
    "seventeen": 17, "eighteen": 18, "nineteen": 19,
}
TENS_WORDS = {
    "twenty": 20, "thirty": 30, "forty": 40, "fourty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80,
    "ninety": 90,
}
ORDINAL_WORDS = {
    "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8, "ninth": 9,
    "tenth": 10, "eleventh": 11, "twelfth": 12, "thirteenth": 13, "fourteenth": 14, "fifteenth": 15,
    "sixteenth": 16, "seventeenth": 17, "eighteenth": 18, "nineteenth": 19, "twentieth": 20, "thirtieth": 30,
}
SCALES = {"hundred": 100, "thousand": 1000, "million": 1000000}

MONTHS = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
MONTH = (r"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?"
         r"|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)")

# Units after a number: every spelling of one unit is one token. Bare "m", "l" and "in" are left out (words of their own).
UNIT_TABLE = {
    "kg": "kg kgs kilo kilos kilogram kilograms kilogramme kilogrammes",
    "g": "g gram grams gramme grammes",
    "mg": "mg mgs milligram milligrams milligramme milligrammes",
    "mcg": "mcg microgram micrograms",
    "lb": "lb lbs pound pounds",
    "oz": "oz ounce ounces",
    "st": "stone stones",
    "km": "km kms kilometre kilometres kilometer kilometers",
    "mi": "mi mile miles",
    "cm": "cm centimetre centimetres centimeter centimeters",
    "mm": "mm millimetre millimetres millimeter millimeters",
    "metre": "metre metres meter meters",
    "ft": "ft foot feet",
    "inch": "inch inches",
    "ml": "ml millilitre millilitres milliliter milliliters",
    "litre": "litre litres liter liters",
    "c": "c celsius centigrade",
    "f": "fahrenheit",
    "h": "h hr hrs hour hours",
    "min": "min mins minute minutes",
    "mph": "mph",
    "kph": "kph kmh",
    "pct": "percent %",
    "usd": "dollar dollars buck bucks usd",
    "gbp": "quid gbp",
    "eur": "euro euros eur",
}
UNIT_OF = {spelling: unit for unit, spellings in UNIT_TABLE.items() for spelling in spellings.split()}
CURRENCY_SIGNS = {"$": "usd", "£": "gbp", "€": "eur"}

# Closed tables, named as what they are (the lead's rule: small; the stated limit carries the rest).
DIET_TABLE = {
    "vegan": ["vegan", "plant-based", "plant based", "no animal products", "no meat or dairy", "no meat and no dairy",
              "no meat, no dairy"],
    "vegetarian": ["vegetarian", "veggie", "meat-free", "meat free", "no meat", "don't eat meat", "doesn't eat meat"],
    "pescatarian": ["pescatarian", "pescetarian", "fish but no meat", "only eats fish"],
    "gluten": ["gluten-free", "gluten free", "coeliac", "celiac", "no gluten", "no wheat"],
    "dairy": ["lactose", "dairy-free", "dairy free", "no dairy", "no milk"],
    "halal": ["halal", "no pork"],
}
COLLOQUIAL_TABLE = {
    "tv": ["tv", "telly", "television"],
    "fridge": ["fridge", "refrigerator"],
    "bike": ["bike", "bicycle", "push bike"],
    "phone": ["phone", "mobile", "cellphone", "cell phone"],
    "flat": ["flat", "apartment"],
    "car": ["car", "motor", "auto"],
    "plane": ["plane", "airplane", "aeroplane"],
    "doctor": ["doctor", "doc", "gp"],
    "vet": ["vet", "veterinarian", "veterinary"],
    "medicine": ["meds", "medication", "medicine", "pills", "tablets"],
    "glasses": ["glasses", "specs", "spectacles"],
    "university": ["uni", "university"],
    "sneakers": ["trainers", "sneakers"],
    "lift": ["lift", "elevator"],
    "physio": ["physio", "physiotherapist", "physical therapist"],
    "inhaler": ["inhaler", "puffer"],
}


def _phrases() -> list[tuple[str, str]]:
    out = []
    for name, table in (("x:", DIET_TABLE), ("x:", COLLOQUIAL_TABLE)):
        for key, phrases in table.items():
            out += [(p, name + key) for p in phrases]
    return sorted(out, key=lambda p: (-len(p[0]), p[0]))


PHRASES = _phrases()


def straight(text: str) -> str:
    """Curly quotes and long dashes as plain ones."""
    for a, b in (("‘", "'"), ("’", "'"), ("“", '"'), ("”", '"'), ("–", "-"), ("—", "-")):
        text = text.replace(a, b)
    return text


def canon_number(digits: str, zeros: int = 0) -> str:
    """A written number ("7.50", "052") in one form ("7.5", "52"), times 10 to the `zeros` ("1.5", 3: "1500").
    Done on the digits as text, so the Swift twin gives the same."""
    whole, _, frac = digits.partition(".")
    frac = frac + "0" * zeros
    whole, frac = whole + frac[:zeros], frac[zeros:]
    whole = whole.lstrip("0") or "0"
    frac = frac.rstrip("0")
    return whole + ("." + frac if frac else "")


_WORD = re.compile(r"[A-Za-z]+")


def _words_to_digits(text: str) -> str:
    """Number words as digits: "thirty-eight" 38, "two hundred and five" 205, "a dozen" 12, "the twenty-first" 21th."""
    out: list[str] = []
    pieces = re.split(r"([A-Za-z]+)", text)  # odd indexes are words
    i = 0
    n = len(pieces)
    while i < n:
        piece = pieces[i]
        if i % 2 == 0:
            out.append(piece)
            i += 1
            continue
        w = piece.lower()
        starts = w in UNITS_WORDS or w in TENS_WORDS or w in ORDINAL_WORDS or (
            w == "a" and i + 2 < n and pieces[i + 1] == " " and pieces[i + 2].lower() in ("hundred", "thousand",
                                                                                         "million", "dozen"))
        if w == "dozen" or (w == "a" and starts and pieces[i + 2].lower() == "dozen"):
            j = i if w == "dozen" else i + 2
            out.append("12")
            i = j + 1
            continue
        if w == "second":
            before = "".join(pieces[max(0, i - 2):i]).lower()
            if not re.search(r"(?:\bthe |" + MONTH + r" )$", before):
                out.append(piece)
                i += 1
                continue
        if not starts:
            out.append(piece)
            i += 1
            continue
        # read a run of number words joined by single spaces, hyphens or " and " after a scale
        total, current, last, ordinal, used, j = 0, 0, "", False, False, i
        end = i
        while j < n:
            word = pieces[j].lower()
            kind = ""
            if word == "a" and not used:
                kind = "a"
            elif word in UNITS_WORDS:
                kind = "unit"
            elif word in TENS_WORDS:
                kind = "ten"
            elif word in SCALES:
                kind = "scale"
            elif word in ORDINAL_WORDS:
                kind = "ord"
            if not kind:
                break
            if kind == "unit" and last in ("unit", "ten") and not (last == "ten" and UNITS_WORDS[word] < 10):
                break
            if kind == "ten" and last in ("unit", "ten"):
                break
            if kind == "ord" and last in ("unit",) or (kind == "ord" and last == "ten" and ORDINAL_WORDS[word] >= 10):
                break
            if kind == "a":
                current = 1
            elif kind == "unit":
                current += UNITS_WORDS[word]
            elif kind == "ten":
                current += TENS_WORDS[word]
            elif kind == "ord":
                current += ORDINAL_WORDS[word]
                ordinal = True
            elif kind == "scale":
                scale = SCALES[word]
                if scale == 100:
                    current = (current or 1) * 100
                else:
                    total += (current or 1) * scale
                    current = 0
            used = used or kind != "a"
            last = kind
            end = j
            if ordinal:
                break
            # the joint to the next word: " ", "-", or " and " after a scale
            if j + 2 < n and pieces[j + 1] in (" ", "-") and pieces[j + 2]:
                nxt = pieces[j + 2].lower()
                if nxt == "and" and kind == "scale" and j + 4 < n and pieces[j + 3] == " " and (
                        pieces[j + 4].lower() in UNITS_WORDS or pieces[j + 4].lower() in TENS_WORDS):
                    j += 4
                    continue
                if nxt in UNITS_WORDS or nxt in TENS_WORDS or nxt in SCALES or nxt in ORDINAL_WORDS:
                    j += 2
                    continue
            break
        if not used:
            out.append(piece)
            i += 1
            continue
        value = total + current
        out.append(str(value) + ("th" if ordinal else ""))
        i = end + 1
    return "".join(out)


_YEAR = re.compile(r"(?:19|20)\d\d")


def _cents(n: str) -> str:
    """A count of cents or pence as the whole unit ("50": "0.5", "105": "1.05"), on the digits as text."""
    padded = n.zfill(3)
    return canon_number(padded[:-2] + "." + padded[-2:])


def _codes(t: str) -> str:
    """Digits said one at a time ("3 8 1 7", "3-8-1-7") as one number; a phone-style run of groups ("0770 900 123",
    seven digits or more, not all years) as one number too."""
    t = re.sub(r"(?<!\d)(?<!\d[.,:/-])\d(?:[ -]\d){2,}(?!\d|[.,:/-]\d)",
               lambda m: re.sub(r"[ -]", "", m.group(0)), t)

    def grouped(m: re.Match) -> str:
        groups = m.group(0).split(" ")
        if sum(len(g) for g in groups) < 7 or all(len(g) == 4 and _YEAR.fullmatch(g) for g in groups):
            return m.group(0)
        return "".join(groups)

    return re.sub(r"(?<!\d)(?<!\d[.,:/-])\d{2,5}(?: \d{2,5}){2,}(?!\d|[.,:/-]\d)", grouped, t)


def _money(t: str) -> str:
    """Money written in parts ("5 dollars 50", "5 dollars and 50 cents") as one amount; cents and pence as the whole
    unit ("50 cents": 0.5 dollars, "50p": 0.5 quid). Pounds with pence stay as written: "pounds" is a weight too."""
    t = re.sub(r"\b(\d+) (dollars?|bucks?|euros?) (?:and )?(\d{2}) cents?\b", r"\1.\3 \2", t, flags=re.IGNORECASE)
    t = re.sub(r"\b(\d+) (dollars?|bucks?|euros?) (?:and )?(\d{2})\b(?! ?(?:[A-Za-z%]|\d))", r"\1.\3 \2", t,
               flags=re.IGNORECASE)
    t = re.sub(r"\b(\d+)(?: cents?\b|¢)", lambda m: _cents(m.group(1)) + " dollars", t, flags=re.IGNORECASE)
    t = re.sub(r"\b(\d+)(?:p| pence)\b(?!\.?m\b)", lambda m: _cents(m.group(1)) + " quid", t, flags=re.IGNORECASE)
    return t


def _halves(t: str) -> str:
    """Before number words are read: fraction signs, and half or a quarter of a scale ("half a million": 0.5 million)."""
    for sign, frac in (("½", "5"), ("¼", "25"), ("¾", "75")):
        t = re.sub(r"(\d)" + sign, r"\1." + frac, t)
        t = t.replace(sign, "0." + frac)
    t = re.sub(r"\bhalf a dozen\b", "6", t, flags=re.IGNORECASE)
    t = re.sub(r"\bhalf an? (million|thousand|grand)\b", r"0.5 \1", t, flags=re.IGNORECASE)
    t = re.sub(r"\ba quarter of an? (million|thousand)\b", r"0.25 \1", t, flags=re.IGNORECASE)
    return t


def _and_a_half(t: str) -> str:
    """After number words are read: "2 and a half" 2.5, "2 and a quarter" 2.25, "2 and 3 quarters" 2.75."""
    t = re.sub(r"\b(\d+) and an? half\b", r"\1.5", t, flags=re.IGNORECASE)
    t = re.sub(r"\b(\d+) and a quarter\b", r"\1.25", t, flags=re.IGNORECASE)
    return re.sub(r"\b(\d+) and 3 quarters\b", r"\1.75", t, flags=re.IGNORECASE)


def normalize(text: str) -> str:
    """The text with every number written as digits (case and the other words as they were)."""
    t = _halves(straight(text))
    t = re.sub(r"(?<![\d,])(\d{1,3})((?:,\d{3})+)(?![\d,])", lambda m: m.group(1) + m.group(2).replace(",", ""), t)
    t = _words_to_digits(t)
    t = re.sub(r"(?<![\d,])(\d{1,3})((?:,\d{3})+)(?![\d,])", lambda m: m.group(1) + m.group(2).replace(",", ""), t)
    t = _and_a_half(t)
    t = _codes(t)
    t = _money(t)

    def scaled(m: re.Match) -> str:
        zeros = {"k": 3, "grand": 3, "thousand": 3, "million": 6}[m.group(2).lower()]
        return canon_number(m.group(1), zeros)

    t = re.sub(r"\b(\d+(?:\.\d+)?) ?(k|grand|thousand|million)\b", scaled, t, flags=re.IGNORECASE)
    # a number glued to a word ("5mg", "7pm") as two words; an ordinal ("13th") stays
    t = re.sub(r"(\d)(?!(?:st|nd|rd|th)\b)([A-Za-z])", r"\1 \2", t)
    return t


_AMPM = r"\s*(a\.?m\.?|p\.?m\.?)(?![A-Za-z])"
_TIME_PATTERNS = [
    # (pattern, kind): kind says how hour, minute and am/pm are read from the groups
    (re.compile(r"\b(\d{1,2})[:.](\d{2})" + _AMPM, re.IGNORECASE), "hm_ampm"),
    (re.compile(r"\b(\d{1,2}) (\d{2})" + _AMPM, re.IGNORECASE), "hm_ampm"),
    (re.compile(r"\bhalf past (\d{1,2})" + _AMPM, re.IGNORECASE), "half_ampm"),
    (re.compile(r"\bquarter past (\d{1,2})" + _AMPM, re.IGNORECASE), "qpast_ampm"),
    (re.compile(r"\bquarter to (\d{1,2})" + _AMPM, re.IGNORECASE), "qto_ampm"),
    (re.compile(r"\b(\d{1,2})(?: o'?clock)?" + _AMPM, re.IGNORECASE), "h_ampm"),
    (re.compile(r"\b(\d{1,2})[:.](\d{2}) in the (morning|afternoon|evening|night)\b", re.IGNORECASE), "hm_part"),
    (re.compile(r"\bhalf past (\d{1,2}) in the (morning|afternoon|evening|night)\b", re.IGNORECASE), "half_part"),
    (re.compile(r"\bquarter past (\d{1,2}) in the (morning|afternoon|evening|night)\b", re.IGNORECASE), "qpast_part"),
    (re.compile(r"\bquarter to (\d{1,2}) in the (morning|afternoon|evening|night)\b", re.IGNORECASE), "qto_part"),
    (re.compile(r"\b(\d{1,2})(?: o'?clock)? in the (morning|afternoon|evening|night)\b", re.IGNORECASE), "h_part"),
    (re.compile(r"\b(\d{1,2})(?: o'?clock)? at (night)\b", re.IGNORECASE), "h_part"),
    (re.compile(r"(?<![$£€\d.:])\b(\d{1,2}):(\d{2})\b(?![.:/]\d)", re.IGNORECASE), "hm"),
    (re.compile(r"\bat (\d{1,2})\.(\d{2})\b(?![.:/]\d)", re.IGNORECASE), "at_hm"),
    (re.compile(r"\bhalf past (\d{1,2})\b", re.IGNORECASE), "half"),
    (re.compile(r"\bquarter past (\d{1,2})\b", re.IGNORECASE), "qpast"),
    (re.compile(r"\bquarter to (\d{1,2})\b", re.IGNORECASE), "qto"),
    (re.compile(r"\b(\d{1,2}) o'?clock\b", re.IGNORECASE), "h"),
    (re.compile(r"\bat (\d{1,2}) (\d{2})\b(?![.:/]\d)", re.IGNORECASE), "at_hm"),
    (re.compile(r"\bnoon\b|\bmidday\b", re.IGNORECASE), "noon"),
    (re.compile(r"\bmidnight\b", re.IGNORECASE), "midnight"),
]
_DATE_PATTERNS = [
    (re.compile(r"\b(\d{4})-(\d{1,2})-(\d{1,2})\b"), "iso"),
    (re.compile(r"\b" + MONTH + r"\.? (?:the )?(\d{1,2})(?:st|nd|rd|th)?\b", re.IGNORECASE), "md"),
    (re.compile(r"\b(?:the )?(\d{1,2})(?:st|nd|rd|th)? (?:of )?" + MONTH + r"\b", re.IGNORECASE), "dm"),
    (re.compile(r"\b(\d{1,2})/(\d{1,2})(?:/(\d{2}|\d{4}))?\b"), "slash"),
]


def _hour(h: int, ampm: str) -> int:
    pm = ampm.lower().startswith("p")
    if h == 12:
        return 12 if pm else 0
    return h + 12 if pm else h


def _part_hour(h: int, part: str) -> int:
    later = part.lower() in ("afternoon", "evening") or (part.lower() == "night" and h != 12 and h >= 6)
    if h == 12:
        return 0 if part.lower() == "night" else 12
    return h + 12 if later and h < 12 else h


def _clock(h: int, m: int, ambiguous: bool, written: str = "") -> str | None:
    if not (0 <= h <= 23 and 0 <= m <= 59):
        return None
    if ambiguous and 1 <= h <= 12 and not written.startswith("0"):
        return f"t~{h}:{m:02d}"
    return f"t:{h}:{m:02d}"


def readings(token: str) -> list[str]:
    """The plain tokens an ambiguous one may mean ("t~7:30": t:7:30 and t:19:30); a plain token is its own reading."""
    if token.startswith("t~"):
        h, m = token[2:].split(":")
        hour = int(h)
        if hour == 12:
            return [f"t:0:{m}", f"t:12:{m}"]
        return [f"t:{hour}:{m}", f"t:{hour + 12}:{m}"]
    if token.startswith("d~"):
        a, b = token[2:].split("/")
        return [f"d:{int(a)}-{int(b)}", f"d:{int(b)}-{int(a)}"]
    return [token]


def _month(name: str) -> int:
    return MONTHS.index(name.lower()[:3]) + 1


def _valid_day(month: int, day: int) -> bool:
    return 1 <= month <= 12 and 1 <= day <= (29 if month == 2 else 30 if month in (4, 6, 9, 11) else 31)


def forms(text: str) -> list[str]:
    """The value tokens `text` holds, sorted, each once (module docstring)."""
    t = normalize(text)
    out: set[str] = set()
    taken = [False] * len(t)

    def free(m: re.Match) -> bool:
        return not any(taken[m.start():m.end()])

    def take(m: re.Match) -> None:
        for k in range(m.start(), m.end()):
            taken[k] = True

    for pattern, kind in _DATE_PATTERNS:
        for m in pattern.finditer(t):
            if not free(m):
                continue
            token = None
            if kind == "iso":
                month, day = int(m.group(2)), int(m.group(3))
                token = f"d:{month}-{day}" if _valid_day(month, day) else None
            elif kind == "md":
                if m.group(1) == "may" or m.group(1) == "march":
                    continue  # "you may 2", "we march 5": the verbs, written in lower case
                month, day = _month(m.group(1)), int(m.group(2))
                token = f"d:{month}-{day}" if _valid_day(month, day) else None
            elif kind == "dm":
                month, day = _month(m.group(2)), int(m.group(1))
                token = f"d:{month}-{day}" if _valid_day(month, day) else None
            else:
                a, b = int(m.group(1)), int(m.group(2))
                if a == b and _valid_day(a, b):
                    token = f"d:{a}-{b}"
                elif a <= 12 and b <= 12 and _valid_day(a, b) and _valid_day(b, a):
                    token = f"d~{a}/{b}"
                elif a <= 12 and _valid_day(a, b):
                    token = f"d:{a}-{b}"
                elif b <= 12 and _valid_day(b, a):
                    token = f"d:{b}-{a}"
            if token:
                out.add(token)
                take(m)
                if kind in ("iso", "slash") and m.group(1 if kind == "iso" else 3):
                    year = m.group(1 if kind == "iso" else 3)
                    out.add("n:" + canon_number(year))
    for pattern, kind in _TIME_PATTERNS:
        for m in pattern.finditer(t):
            if not free(m):
                continue
            token = None
            if kind == "hm_ampm":
                token = _clock(_hour(int(m.group(1)), m.group(3)), int(m.group(2)), False) if 1 <= int(m.group(1)) <= 12 else None
            elif kind in ("half_ampm", "qpast_ampm", "qto_ampm", "h_ampm"):
                h = int(m.group(1))
                if 1 <= h <= 12:
                    minute = {"half_ampm": 30, "qpast_ampm": 15, "qto_ampm": 45, "h_ampm": 0}[kind]
                    hour = _hour(h, m.group(2)) if kind != "qto_ampm" else (_hour(h, m.group(2)) - 1) % 24
                    token = _clock(hour, minute, False)
            elif kind == "hm_part":
                h = int(m.group(1))
                token = _clock(_part_hour(h, m.group(3)), int(m.group(2)), False) if 1 <= h <= 12 else None
            elif kind in ("half_part", "qpast_part", "qto_part"):
                h = int(m.group(1))
                if 1 <= h <= 12:
                    minute = {"half_part": 30, "qpast_part": 15, "qto_part": 45}[kind]
                    hour = _part_hour(h, m.group(2))
                    token = _clock((hour - 1) % 24 if kind == "qto_part" else hour, minute, False)
            elif kind == "h_part":
                h = int(m.group(1))
                token = _clock(_part_hour(h, m.group(2)), 0, False) if 1 <= h <= 12 else None
            elif kind in ("hm", "at_hm"):
                token = _clock(int(m.group(1)), int(m.group(2)), True, m.group(1))
            elif kind in ("half", "qpast", "qto", "h"):
                h = int(m.group(1))
                if 1 <= h <= 12:
                    minute = {"half": 30, "qpast": 15, "qto": 45, "h": 0}[kind]
                    hour = h if kind != "qto" else (12 if h == 1 else h - 1)
                    token = _clock(hour, minute, True)
            elif kind == "noon":
                token = "t:12:00"
            elif kind == "midnight":
                token = "t:0:00"
            if token:
                out.add(token)
                take(m)
    # currencies before a number, units and currencies after one
    for m in re.finditer(r"([$£€]) ?(\d+(?:\.\d+)?)\b", t):
        if free(m):
            out.add("u:" + CURRENCY_SIGNS[m.group(1)])
    for m in re.finditer(r"(\d)(?: |-)?(?:°|degrees? )?(%|[A-Za-z]+)(?![A-Za-z])", t):
        if taken[m.start()]:
            continue
        unit = UNIT_OF.get(m.group(2).lower())
        if m.group(2).lower() == "per" and t[m.end():m.end() + 5].lower() == " cent":
            unit = "pct"
        if unit:
            out.add("u:" + unit)
    for m in re.finditer(r"(?<![\d.])(\d+(?:\.\d+)?)(?:st|nd|rd|th)?(?![\d])", t):
        if taken[m.start()]:
            continue
        out.add("n:" + canon_number(m.group(1)))
    low = t.lower()
    for phrase, token in PHRASES:
        if re.search(r"(?<![A-Za-z])" + re.escape(phrase) + r"(?![A-Za-z])", low):
            out.add(token)
    return sorted(out)
