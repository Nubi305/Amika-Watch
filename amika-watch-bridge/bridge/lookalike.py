"""Web and mail addresses as the plain letters they are, for a question or a card the person answers
(docs/briefs/inject-guard.md): a Cyrillic "a" in "example.com" reads the same and is another site. A host with any letter
outside plain ASCII is shown in its ASCII form ("xn--..."), which is also what a browser connects to, and named in a
warning. A host that is plain ASCII and only spelled like another ("examp1e.com") can't be told apart here: it is shown
as it is."""
from __future__ import annotations

import re
from urllib.parse import unquote

import idna

_HOST = r"[^\s/?#@\\\"'\u201c\u201d<>()\[\],]+"
_IN_ADDRESS = re.compile(rf"(?P<before>://(?:[^\s/?#@]*@)?|(?<=[^\s@])@)(?P<host>{_HOST})")
_BARE = re.compile(rf"(?P<before>)(?P<host>(?=[^\s]*\.){_HOST})(?=$|[/?#])")


def ascii_host(host: str) -> str:
    name, colon, port = host.partition(":")
    name = unquote(name)
    try:
        return idna.encode(name, uts46=True).decode("ascii") + colon + port
    except idna.IDNAError:
        return name.encode("ascii", "backslashreplace").decode("ascii") + colon + port


def plain(text: str) -> tuple[str, list[str]]:
    """`text` with every host in it that has other letters written in ASCII, and those hosts."""
    found: list[str] = []

    def swap(match: re.Match) -> str:
        host = match["host"]
        if host.isascii() and "%" not in host:
            return match[0]
        tail = re.search(r"[.:;!\u2026]*$", host)[0]  # the sentence's own full stop is not the host's
        shown = ascii_host(host[: len(host) - len(tail)])
        found.append(shown)
        return match["before"] + shown + tail
    out = _IN_ADDRESS.sub(swap, text)
    if not found and "@" not in text and "://" not in text and (bare := _BARE.match(text.strip())):
        out = swap(bare) + text.strip()[bare.end():]
    return out, found


def warning(hosts: list[str]) -> str:
    """What to say beside them, or ""."""
    if not hosts:
        return ""
    names = ", ".join(dict.fromkeys(hosts))
    return f"Careful: that address has letters that can pass for others. In plain letters it is {names}."


__all__ = ["ascii_host", "plain", "warning"]
