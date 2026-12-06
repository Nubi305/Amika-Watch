"""The lead's context note (D-437 ask 2): on a turn her mind answers and nothing acted, her context line says so, so she
never says she set, sent, checked or saw something nothing did. Behind a switch, off by default (her mind's
`nothing_done_note`); one wording with AmikaCore's NothingDone.note (tests/test_nothing_done.py reads the Swift).
It is in his newest message's context line only: her system prompt and history, the cached prefix, do not change.
"""
from __future__ import annotations

NOTE = ("nothing was set, sent, changed or looked up this turn: unless this context shows it, you can't set, book or "
        "message anything, check mail, the weather or opening hours, or see through the camera, so never say you did "
        "or will")


def with_note(context: str, note: str = NOTE) -> str:
    """The note inside his context line's [Context: ...], after what is in it (AmikaPhoneTurnKit RouteMirror.context)."""
    end = context.find("]")
    if not context.startswith("[Context: ") or end < 0:
        return f"[Context: {note}]" if not context else f"{context} [Context: {note}]"
    return context[:end] + "; " + note + context[end:]
