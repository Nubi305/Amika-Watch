"""A vocab-only GGUF from her model's file: the same tokenizer and chat template, no weights (phone-mind's token test).

GGUF keeps every key (the tokenizer, the chat template) ahead of the tensor data, so only the first bytes of the
2.49 GB file are needed: fetched with an HTTP Range request, or read from a local copy. The output keeps every
key's bytes as they are, says it has no tensors, and loads in llama.cpp with `vocab_only`.

    python3 tools/mind/make_vocab_gguf.py --url https://huggingface.co/.../gemma-3-4b-it-Q4_K_M.gguf --out gemma3-vocab.gguf
    python3 tools/mind/make_vocab_gguf.py --file gemma-3-4b-it-Q4_K_M.gguf --out gemma3-vocab.gguf

Standard library only.
"""
from __future__ import annotations

import argparse
import hashlib
import struct
import sys
import urllib.request
from pathlib import Path

# GGUF value types: fixed sizes; 8 string, 9 array.
_FIXED = {0: 1, 1: 1, 2: 2, 3: 2, 4: 4, 5: 4, 6: 4, 7: 1, 10: 8, 11: 8, 12: 8}


class Short(Exception):
    """The bytes end before the keys do: fetch more."""


def _need(buf: bytes, pos: int, n: int) -> None:
    if pos + n > len(buf):
        raise Short


def _skip_value(buf: bytes, pos: int, vtype: int) -> int:
    if vtype in _FIXED:
        _need(buf, pos, _FIXED[vtype])
        return pos + _FIXED[vtype]
    if vtype == 8:
        _need(buf, pos, 8)
        (n,) = struct.unpack_from("<Q", buf, pos)
        _need(buf, pos + 8, n)
        return pos + 8 + n
    if vtype == 9:
        _need(buf, pos, 12)
        itype, count = struct.unpack_from("<IQ", buf, pos)
        pos += 12
        if itype in _FIXED:
            _need(buf, pos, _FIXED[itype] * count)
            return pos + _FIXED[itype] * count
        for _ in range(count):
            pos = _skip_value(buf, pos, itype)
        return pos
    raise ValueError(f"unknown GGUF value type {vtype}")


def keys_end(buf: bytes) -> tuple[int, int, int]:
    """(version, key count, offset where the keys end). Raises Short when `buf` stops inside them."""
    _need(buf, 0, 24)
    if buf[:4] != b"GGUF":
        raise ValueError("not a GGUF file")
    version, _tensors, n_kv = struct.unpack_from("<IQQ", buf, 4)
    if version < 2:
        raise ValueError(f"GGUF version {version} is too old")
    pos = 24
    for _ in range(n_kv):
        _need(buf, pos, 8)
        (klen,) = struct.unpack_from("<Q", buf, pos)
        _need(buf, pos + 8, klen + 4)
        (vtype,) = struct.unpack_from("<I", buf, pos + 8 + klen)
        pos = _skip_value(buf, pos + 12 + klen, vtype)
    return version, n_kv, pos


def vocab_only(buf: bytes) -> bytes:
    version, n_kv, end = keys_end(buf)
    return b"GGUF" + struct.pack("<IQQ", version, 0, n_kv) + buf[24:end]


def _fetch(url: str, size: int) -> bytes:
    req = urllib.request.Request(url, headers={"Range": f"bytes=0-{size - 1}", "User-Agent": "amika-mind-tools"})
    with urllib.request.urlopen(req, timeout=120) as resp:  # noqa: S310 (a pinned https URL from the caller)
        return resp.read(size)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    src = parser.add_mutually_exclusive_group(required=True)
    src.add_argument("--url")
    src.add_argument("--file")
    parser.add_argument("--out", required=True)
    parser.add_argument("--sha256", default="", help="refuse an output whose SHA-256 is not this")
    args = parser.parse_args(argv)
    size = 8 << 20
    while True:
        if args.file:
            with open(args.file, "rb") as fh:
                buf = fh.read(size)
        else:
            buf = _fetch(args.url, size)
        try:
            out = vocab_only(buf)
            break
        except Short:
            if size >= 256 << 20:
                print("the keys do not end in the first 256 MB", file=sys.stderr)
                return 1
            size *= 2
    digest = hashlib.sha256(out).hexdigest()
    if args.sha256 and digest != args.sha256:
        print(f"SHA-256 {digest} is not the pinned {args.sha256}", file=sys.stderr)
        return 1
    Path(args.out).write_bytes(out)
    print(f"{args.out}: {len(out)} bytes, sha256 {digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
