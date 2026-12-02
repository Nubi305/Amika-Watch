"""Small reply rules (spec 16.4-h): v1 speaks English. When her brain answers in another script (Japanese, Chinese,
Korean, Cyrillic, ...), one short English line goes before her reply, so the user knows why. A cheap script check, no
model: letters outside the Latin script against all letters. Not caught: a reply in another Latin-script language
(Spanish, French, ...), which reads as English here."""
from __future__ import annotations

import unicodedata

ENGLISH_ONLY_LINE = "I only speak English for now."
NON_LATIN_SHARE = 0.3  # more than this share of letters outside Latin = not English


def non_latin_share(text: str) -> float:
    letters = [c for c in text or "" if c.isalpha()]
    if not letters:
        return 0.0
    other = sum(1 for c in letters if not unicodedata.name(c, "").startswith("LATIN"))
    return other / len(letters)


def is_english_script(text: str) -> bool:
    return non_latin_share(text) <= NON_LATIN_SHARE


def with_english_note(reply_text: str) -> str:
    """`reply_text`, with ENGLISH_ONLY_LINE first when it is not in the Latin script (and the line is not there yet)."""
    if not reply_text or is_english_script(reply_text) or reply_text.startswith(ENGLISH_ONLY_LINE):
        return reply_text
    return f"{ENGLISH_ONLY_LINE} {reply_text}"
