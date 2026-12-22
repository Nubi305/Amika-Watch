"""The numbers in a search and in what the person said, however they are written (docs/MAC_HANDS.md, "after outside text"):
a PIN goes out as well in words, in roman numerals or a part at a time as in digits. So a search that has any number the
person did not say in this turn asks; nothing is counted over a search or a conversation.

A number: digits of any script; the number words from zero to a million (ordinals too) of the languages bridge/orders.py
covers, alone, joined ("fourfour", "vierundvierzig") or backwards; a roman numeral of two letters or more; a Chinese or
Japanese numeral anywhere in a word. "44", "forty four", "four four" and "double four" are the same number. Some ordinary words are
number words somewhere ("once", "due", "mix", "DC"): they count, and ask when the person didn't say them.

Not seen as numbers: words that only sound like one ("for tea for won"), Japanese or Chinese in Latin letters, and inflected
forms that are not in the lists."""
from __future__ import annotations

import re
import unicodedata
from functools import lru_cache

from ..orders import fold

_UNITS = ("zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen "
          "eighteen nineteen").split()
_TENS = "twenty thirty forty fifty sixty seventy eighty ninety".split()
# value -> its words, "/" between forms
_LISTS: tuple[dict[int, str], ...] = (
    {**dict(enumerate(_UNITS)), **{20 + 10 * i: w for i, w in enumerate(_TENS)}},
    {0: "oh/nil/nought/naught/zeroth", 1: "first", 2: "second/twice", 3: "third/thrice", 4: "fourth", 5: "fifth", 6: "sixth", 7: "seventh",
     8: "eighth", 9: "ninth", 10: "tenth", 11: "eleventh", 12: "twelfth/dozen", 13: "thirteenth", 14: "fourteenth", 15: "fifteenth",
     16: "sixteenth", 17: "seventeenth", 18: "eighteenth", 19: "nineteenth", 20: "twentieth", 30: "thirtieth", 40: "fortieth/fourty",
     50: "fiftieth", 60: "sixtieth", 70: "seventieth", 80: "eightieth", 90: "ninetieth", 100: "hundred/hundredth",
     1000: "thousand/thousandth", 1000000: "million/millionth", 1000000000: "billion"},
    # Spanish
    {0: "cero", 1: "uno/una/un/primero/primera/primer", 2: "dos/segundo/segunda", 3: "tres/tercero/tercera/tercer", 4: "cuatro/cuarto/cuarta",
     5: "cinco/quinto/quinta", 6: "seis/sexto/sexta", 7: "siete/septimo/septima", 8: "ocho/octavo/octava", 9: "nueve/noveno/novena",
     10: "diez/decimo/decima", 11: "once", 12: "doce", 13: "trece", 14: "catorce", 15: "quince", 16: "dieciseis", 17: "diecisiete",
     18: "dieciocho", 19: "diecinueve", 20: "veinte/veinti", 30: "treinta", 40: "cuarenta", 50: "cincuenta", 60: "sesenta", 70: "setenta",
     80: "ochenta", 90: "noventa", 100: "cien/ciento/cientos/cientas", 500: "quinientos/quinientas", 700: "setecientos", 900: "novecientos",
     1000: "mil", 1000000: "millon/millones"},
    # French
    {0: "zero", 1: "un/une/premiere", 2: "deux/deuxieme/seconde", 3: "trois/troisieme", 4: "quatre/quatrieme", 5: "cinq/cinquieme",
     6: "six/sixieme", 7: "sept/septieme", 8: "huit/huitieme", 9: "neuf/neuvieme", 10: "dix/dixieme", 11: "onze", 12: "douze", 13: "treize",
     14: "quatorze", 15: "quinze", 16: "seize", 20: "vingt/vingts", 30: "trente", 40: "quarante", 50: "cinquante", 60: "soixante",
     70: "septante", 80: "huitante/octante", 90: "nonante", 100: "cent/cents", 1000: "mille", 1000000: "million/millions"},
    # German
    {0: "null", 1: "eins/ein/eine/einen/einem/einer/erste/ersten/erster", 2: "zwei/zwo/zweite/zweiten", 3: "drei/dritte/dritten",
     4: "vier/vierte/vierten", 5: "funf/fuenf/funfte", 6: "sechs/sechste", 7: "sieben/siebte", 8: "acht/achte", 9: "neun/neunte",
     10: "zehn/zehnte", 11: "elf/elfte", 12: "zwolf/zwoelf/zwolfte", 13: "dreizehn", 14: "vierzehn", 15: "funfzehn/fuenfzehn",
     16: "sechzehn", 17: "siebzehn", 18: "achtzehn", 19: "neunzehn", 20: "zwanzig", 30: "dreissig/dreißig", 40: "vierzig",
     50: "funfzig/fuenfzig", 60: "sechzig", 70: "siebzig", 80: "achtzig", 90: "neunzig", 100: "hundert", 1000: "tausend",
     1000000: "million/millionen"},
    # Portuguese
    {0: "zero", 1: "um/uma/primeiro/primeira", 2: "dois/duas/segundo/segunda", 3: "tres/terceiro/terceira", 4: "quatro/quarto/quarta",
     5: "cinco/quinto/quinta", 6: "seis/meia/sexto/sexta", 7: "sete/setimo", 8: "oito/oitavo", 9: "nove/nono", 10: "dez/decimo", 11: "onze",
     12: "doze", 13: "treze", 14: "catorze/quatorze", 15: "quinze", 16: "dezesseis/dezasseis", 17: "dezessete/dezassete", 18: "dezoito",
     19: "dezenove/dezanove", 20: "vinte", 30: "trinta", 40: "quarenta", 50: "cinquenta", 60: "sessenta", 70: "setenta", 80: "oitenta",
     90: "noventa", 100: "cem/cento", 200: "duzentos", 300: "trezentos", 500: "quinhentos", 1000: "mil", 1000000: "milhao/milhoes"},
    # Italian
    {0: "zero", 1: "uno/una/un/primo/prima", 2: "due/secondo/seconda", 3: "tre/terzo/terza", 4: "quattro/quarto/quarta", 5: "cinque/quinto",
     6: "sei/sesto", 7: "sette/settimo", 8: "otto/ottavo", 9: "nove/nono", 10: "dieci/decimo", 11: "undici", 12: "dodici", 13: "tredici",
     14: "quattordici", 15: "quindici", 16: "sedici", 17: "diciassette", 18: "diciotto", 19: "diciannove", 20: "venti/vent", 30: "trenta/trent",
     40: "quaranta/quarant", 50: "cinquanta/cinquant", 60: "sessanta/sessant", 70: "settanta/settant", 80: "ottanta/ottant",
     90: "novanta/novant", 100: "cento", 1000: "mille/mila", 1000000: "milione/milioni"},
    # Russian
    {0: "ноль/нуль/ноля", 1: "один/одна/одно/раз/первый/первая/первое", 2: "два/две/двух/второй/вторая", 3: "три/трех/третий/третья",
     4: "четыре/четырех/четвертый/четвертая", 5: "пять/пяти/пятый", 6: "шесть/шести/шестой", 7: "семь/семи/седьмой", 8: "восемь/восьми/восьмой",
     9: "девять/девяти/девятый", 10: "десять/десяти/десятый", 11: "одиннадцать", 12: "двенадцать", 13: "тринадцать", 14: "четырнадцать",
     15: "пятнадцать", 16: "шестнадцать", 17: "семнадцать", 18: "восемнадцать", 19: "девятнадцать", 20: "двадцать", 30: "тридцать", 40: "сорок",
     50: "пятьдесят", 60: "шестьдесят", 70: "семьдесят", 80: "восемьдесят", 90: "девяносто", 100: "сто/ста", 200: "двести", 300: "триста",
     400: "четыреста", 500: "пятьсот", 600: "шестьсот", 700: "семьсот", 800: "восемьсот", 900: "девятьсот", 1000: "тысяча/тысячи/тысяч",
     1000000: "миллион/миллиона/миллионов"},
    # Arabic
    {0: "صفر", 1: "واحد/واحدة/الأول", 2: "اثنان/اثنين/اثنتان/الثاني", 3: "ثلاثة/ثلاث/الثالث", 4: "أربعة/أربع/الرابع", 5: "خمسة/خمس/الخامس",
     6: "ستة/ست/السادس", 7: "سبعة/سبع/السابع", 8: "ثمانية/ثماني/ثمان/الثامن", 9: "تسعة/تسع/التاسع", 10: "عشرة/عشر/العاشر",
     20: "عشرون/عشرين", 30: "ثلاثون/ثلاثين", 40: "أربعون/أربعين", 50: "خمسون/خمسين", 60: "ستون/ستين", 70: "سبعون/سبعين",
     80: "ثمانون/ثمانين", 90: "تسعون/تسعين", 100: "مئة/مائة", 200: "مئتان/مائتان", 1000: "ألف/آلاف", 2000: "ألفان", 1000000: "مليون"},
    # Hindi (one word for each number to a hundred)
    dict(enumerate(("शून्य एक दो तीन चार पांच/पाँच छह/छः/छे सात आठ नौ दस ग्यारह बारह तेरह चौदह पंद्रह/पन्द्रह सोलह सत्रह अठारह उन्नीस बीस इक्कीस बाईस "
                    "तेईस चौबीस पच्चीस छब्बीस सत्ताईस अट्ठाईस उनतीस तीस इकतीस बत्तीस तैंतीस चौंतीस पैंतीस छत्तीस सैंतीस अड़तीस उनतालीस चालीस "
                    "इकतालीस बयालीस तैंतालीस चौवालीस/चवालीस पैंतालीस छियालीस सैंतालीस अड़तालीस उनचास पचास इक्यावन बावन तिरपन चौवन पचपन छप्पन "
                    "सत्तावन अट्ठावन उनसठ साठ इकसठ बासठ तिरसठ चौंसठ पैंसठ छियासठ सड़सठ अड़सठ उनहत्तर सत्तर इकहत्तर बहत्तर तिहत्तर चौहत्तर "
                    "पचहत्तर छिहत्तर सतहत्तर अठहत्तर उनासी/उन्यासी अस्सी इक्यासी बयासी तिरासी चौरासी पचासी छियासी सत्तासी अट्ठासी नवासी नब्बे "
                    "इक्यानवे बानवे तिरानवे चौरानवे पचानवे छियानवे सत्तानवे अट्ठानवे निन्यानवे सौ").split())),
    {1000: "हजार/हज़ार", 100000: "लाख", 1000000: "मिलियन"},
    # Japanese in kana
    {0: "ゼロ/ぜろ/れい", 1: "いち/ひとつ/イチ", 2: "に/ふたつ/ニ", 3: "さん/みっつ/サン", 4: "よん/し/よっつ/ヨン", 5: "ご/いつつ/ゴ", 6: "ろく/むっつ/ロク",
     7: "なな/しち/ななつ/ナナ", 8: "はち/やっつ/ハチ", 9: "きゅう/く/ここのつ/キュウ", 10: "じゅう/とお/ジュウ", 100: "ひゃく", 1000: "せん", 10000: "まん"},
    # Korean
    {0: "영/공/제로", 1: "일/하나/한/첫", 2: "이/둘/두", 3: "삼/셋/세", 4: "사/넷/네", 5: "오/다섯", 6: "육/여섯", 7: "칠/일곱", 8: "팔/여덟", 9: "구/아홉",
     10: "십/열", 20: "스물/스무", 30: "서른", 40: "마흔", 50: "쉰", 60: "예순", 70: "일흔", 80: "여든", 90: "아흔", 100: "백", 1000: "천", 10000: "만"},
)
WORDS: dict[str, int] = {}
for _list in _LISTS:
    for _value, _forms in _list.items():
        for _form in _forms.split("/"):
            WORDS.setdefault(fold(_form).strip(), _value)
_BACKWARDS = {w[::-1]: v for w, v in WORDS.items() if w.isascii() and len(w) > 3}
_LONGEST = max(map(len, WORDS))
_JOINS = tuple(fold(j).strip() for j in ("und", "and", "y", "i", "e", "et", "و"))
_SHORTENED = re.compile(r"(?<=\w)['\u2019](?:ll|d|m|s|t|re|ve)\b")  # "I'll" is no 100
_TIMES = {"double": 2, "triple": 3, "treble": 3, "doble": 2, "triplo": 3, "doppio": 2, "doppel": 2}
_HAN = {fold(ch): v for chars, v in (("零〇", 0), ("一壹弌", 1), ("二两兩貳贰弐", 2), ("三叁參参", 3), ("四肆", 4), ("五伍", 5), ("六陸陆", 6), ("七柒漆", 7),
                                     ("八捌", 8), ("九玖", 9), ("十拾", 10), ("廿", 20), ("卅", 30), ("百佰", 100), ("千仟", 1000), ("万萬", 10000),
                                     ("亿億", 100000000)) for ch in chars}
_ROMAN = re.compile(r"(?=[mdclxvi]{2})m{0,4}(?:cm|cd|d?c{0,4})(?:xc|xl|l?x{0,4})(?:ix|iv|v?i{0,4})|([mdclxvi])\1+")
_ROMAN_OF = {"i": 1, "v": 5, "x": 10, "l": 50, "c": 100, "d": 500, "m": 1000}


def _roman(word: str) -> int:
    of = [_ROMAN_OF[ch] for ch in word]
    return sum(-v if any(later > v for later in of[i + 1:i + 2]) else v for i, v in enumerate(of))


@lru_cache(maxsize=4096)
def _joined(word: str) -> tuple[int, ...]:
    """The number words a word is made of, end to end ("fourfour", "vierundvierzig"); () when it is not."""
    if not word:
        return ()
    best: dict[int, tuple[int, ...]] = {0: ()}
    for end in range(1, len(word) + 1):
        for start in range(max(0, end - _LONGEST), end):
            if start in best and end not in best:
                part = word[start:end]
                if part in WORDS:
                    best[end] = (*best[start], WORDS[part])
                elif start and end < len(word) and part in _JOINS:
                    best[end] = best[start]
    found = best.get(len(word), ())
    if "und" in word and len(found) > 1 and found[-2] < 10 <= found[-1] < 100:  # vierundvierzig: 4 and 40
        return (*found[:-2], found[-1], found[-2])
    return found


def _hidden(word: str) -> tuple[int, ...]:
    """Two number words or more side by side inside a longer one ("trainsfourfour")."""
    if len(word) > 40:  # no word of a search: counts as a number, and is not looked through
        return (-1,)
    least = 3 if word.isascii() else 2  # letters to a number word, on average: "undue" and the like are not two numbers
    for start in range(len(word)):
        for end in range(len(word), start + 2 * least - 1, -1):
            found = _joined(word[start:end])
            if len(found) > 1 and end - start >= least * len(found):
                return found
    return ()


def _of_letters(word: str) -> tuple[int, ...]:
    if word in WORDS:
        return (WORDS[word],)
    if len(word) > 3 and word.endswith("s") and word[:-1] in WORDS:
        return (WORDS[word[:-1]],)
    if word in _BACKWARDS:
        return (_BACKWARDS[word],)
    if any(ch in _HAN for ch in word):
        return tuple(_HAN[ch] for ch in word if ch in _HAN)
    if _ROMAN.fullmatch(word):
        return (_roman(word),)
    return _joined(word) or _hidden(word)


def _words(text: str) -> list[str]:
    """Runs of letters with their marks (Hindi's vowels are marks), and runs of digits."""
    out, kind = [], ""
    for ch in text:
        now = "digit" if ch.isdigit() else "letter" if ch.isalnum() or kind == "letter" and unicodedata.category(ch)[0] == "M" else ""
        if now and now == kind:
            out[-1] += ch
        elif now:
            out.append(ch)
        kind = now
    return out


def _runs(text: str) -> list[list[str]]:
    """The numbers that stand side by side in `text`, each in digits."""
    folded = _SHORTENED.sub("", fold(unicodedata.normalize("NFKC", text)))
    runs: list[list] = [[]]
    times = 1
    for word in _words(folded):
        if word in _TIMES:
            times = _TIMES[word]
            continue
        if word[0].isdigit():
            found: tuple = ("".join(str(unicodedata.digit(ch)) for ch in word),)
        elif word in _JOINS and word not in WORDS or word == "o" and runs[-1]:
            found = (0,) if word == "o" else ()
            if not found:
                continue
        else:
            found = _of_letters(word)
        if found:
            runs[-1] += found * times
        elif runs[-1]:
            runs.append([])
        times = 1
    return [_together(run) for run in runs if run]


def _together(values: list) -> list[str]:
    """Words that make one number made one: 40 4 -> 44, 2 1000 20 6 -> 2026. Digits as written, and
    words said one after the other (4 4 7 1), stay apart."""
    out: list = []
    for value in values:
        last = out[-1] if out else None
        if isinstance(value, str) or not isinstance(last, int) or last == 0 or value == 0:
            out.append(value)
        elif value in (10, 100, 1000, 10000, 1000000, 100000000, 1000000000) and last % value and last < value and (value > 10 or last < 10):
            out[-1] = last * value
        elif value > 10 and last % 1000 and value >= 1000 and last < value:
            out[-1] = last * value
        elif last >= 20 and value < 10 ** (len(str(last)) - len(str(last).rstrip("0"))) or \
                last in (60, 80) and value < 20:
            out[-1] = last + value
        elif last == 4 and value == 20:  # quatre-vingt
            out[-1] = 80
        else:
            out.append(value)
    return [str(v) for v in out]


_ONE = re.compile(r"(?<!\w)(?:1|one) ([^\W\d_]+)(?!\w)")


def _a_cup(text: str, said: str) -> str:
    """`text` without the 1 of "1 cup", when they said "a cup" and it is the only number beside it, once."""
    folded = fold(unicodedata.normalize("NFKC", text))
    for found in _ONE.finditer(folded):
        before = _words(folded[:found.start()])
        if not (before and _runs(before[-1])) and re.search(rf"(?<!\w)an? {found[1]}(?!\w)", fold(said)):
            return folded[:found.start()] + folded[found.start(1):]
    return text


def unsaid(text: str, said: str, year: int, before: str = "") -> bool:
    """Whether `text` has a number that is not in `said`. This year, last year and the next say nothing. `before`: the
    search that went out just before this one, whose whole numbers are out already."""
    text = _a_cup(text, said)
    theirs = {n for run in _runs(said) for n in (*run, "".join(run))} | {"".join(run) for run in _runs(before)}
    excused = theirs | {str(y) for y in (year - 1, year, year + 1)}
    return any("".join(run) not in excused and any(n not in excused for n in run) for run in _runs(text))


__all__ = ["WORDS", "unsaid"]
