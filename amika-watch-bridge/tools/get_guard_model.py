"""Download the crisis guard model (D-31, docs/CRISIS.md) at its pinned revision, check its SHA-256, and set it up
for Ollama as `amika-guard`.

    python tools/get_guard_model.py                 # download to ./models, verify, write models/Modelfile.amika-guard
    python tools/get_guard_model.py --verify FILE   # only check a file you already have
    python tools/get_guard_model.py --small         # the 2.0 GB Granite Guardian 3.2 3B-a800m, as amika-guard-small
    ollama create amika-guard -f models/Modelfile.amika-guard

The pin (repo, revision, file, size, sha256) is bridge/crisis.py GUARD_MODEL_PIN. A file that doesn't match is
deleted and the script exits 1; nothing is ever loaded unverified. Granite Guardian 4.1 8B is Apache-2.0 (IBM), free.
"""
from __future__ import annotations

import argparse
import hashlib
import shutil
import struct
import sys
from pathlib import Path
from typing import Callable, Iterable, Optional

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from bridge.crisis import DEFAULT_GUARD_MODEL, GUARD_MODEL_PIN, SMALL_GUARD_MODEL, SMALL_GUARD_PIN  # noqa: E402

CHUNK = 1 << 20


def download_url(pin: dict = GUARD_MODEL_PIN) -> str:
    return f"https://huggingface.co/{pin['repo']}/resolve/{pin['revision']}/{pin['file']}"


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(CHUNK), b""):
            digest.update(block)
    return digest.hexdigest()


def verify(path: Path, pin: dict = GUARD_MODEL_PIN) -> Optional[str]:
    """None when the file is the pinned one, else what is wrong."""
    if not path.is_file():
        return f"{path} does not exist"
    size = path.stat().st_size
    if size != pin["size"]:
        return f"size {size} != pinned {pin['size']}"
    actual = sha256_of(path)
    if actual != pin["sha256"]:
        return f"sha256 {actual} != pinned {pin['sha256']}"
    return None


def modelfile(gguf: Path, pin: dict = GUARD_MODEL_PIN) -> str:
    """The Bridge sends raw prompts (the model card's format, built in bridge/crisis.py), so no TEMPLATE is needed.
    Temperature 0: the score is read from log-probabilities, the sampled token doesn't matter."""
    return (f"# Crisis guard for Amika (D-31): {pin['repo']}@{pin['revision']}\n"
            f"# sha256 {pin['sha256']}\n"
            f"FROM {gguf.resolve()}\n"
            "PARAMETER temperature 0\n"
            "PARAMETER num_ctx 4096\n")


def fetch(url: str, dest: Path, chunks: Callable[[str], Iterable[bytes]]) -> None:
    part = dest.with_suffix(dest.suffix + ".part")
    with part.open("wb") as f:
        for block in chunks(url):
            f.write(block)
    part.replace(dest)


def _http_chunks(url: str) -> Iterable[bytes]:
    import httpx

    with httpx.stream("GET", url, follow_redirects=True, timeout=60.0) as r:
        r.raise_for_status()
        yield from r.iter_bytes(CHUNK)


TEMPLATE_KEY = b"tokenizer.chat_template"
PLAIN_TEMPLATE = b"{%- for message in messages -%}{{ message['content'] }}{%- endfor -%}"


def plain_template_bytes(length: int) -> bytes:
    """A template that passes the text through, padded with a Jinja comment to exactly `length` bytes."""
    pad = length - len(PLAIN_TEMPLATE) - 4
    if pad < 0:
        raise ValueError("the template to replace is shorter than the plain one")
    return PLAIN_TEMPLATE + b"{#" + b" " * pad + b"#}"


def with_plain_template(src: Path, dst: Path, patch: dict) -> Optional[str]:
    """Copy the verified GGUF to dst with its chat template overwritten in place (same length, so no offset moves).
    Checks that the key really sits there before writing, and the result's SHA-256 after. None when all is well."""
    offset, length = patch["offset"], patch["length"]
    header = struct.pack("<Q", len(TEMPLATE_KEY)) + TEMPLATE_KEY + struct.pack("<IQ", 8, length)
    with src.open("rb") as f:
        f.seek(offset - len(header))
        if f.read(len(header)) != header:
            return "the chat template is not where the pin says"
    if not (dst.is_file() and sha256_of(dst) == patch["sha256"]):
        part = dst.with_suffix(dst.suffix + ".part")
        shutil.copyfile(src, part)
        with part.open("r+b") as f:
            f.seek(offset)
            f.write(plain_template_bytes(length))
        part.replace(dst)
    actual = sha256_of(dst)
    if actual != patch["sha256"]:
        dst.unlink(missing_ok=True)
        return f"sha256 after the template change {actual} != pinned {patch['sha256']}"
    return None


def main(argv: Optional[list[str]] = None, chunks: Callable[[str], Iterable[bytes]] = _http_chunks,
         pin: dict = GUARD_MODEL_PIN) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--dir", type=Path, default=Path("models"))
    ap.add_argument("--verify", type=Path, help="only verify this file")
    ap.add_argument("--small", action="store_true", help="the small guard (crisis.SMALL_GUARD_PIN) instead")
    args = ap.parse_args(argv)
    name = DEFAULT_GUARD_MODEL
    if args.small:
        pin, name = SMALL_GUARD_PIN, SMALL_GUARD_MODEL
    if args.verify:
        problem = verify(args.verify, pin)
        print(problem or f"OK: {args.verify} is {pin['repo']}@{pin['revision']}")
        return 1 if problem else 0
    args.dir.mkdir(parents=True, exist_ok=True)
    dest = args.dir / pin["file"]
    if verify(dest, pin) is not None:
        print(f"Downloading {download_url(pin)} ({pin['size'] / 1e9:.1f} GB)")
        fetch(download_url(pin), dest, chunks)
    problem = verify(dest, pin)
    if problem:
        dest.unlink(missing_ok=True)
        print(f"REFUSED: {problem}. The file was deleted.")
        return 1
    if "plain_template" in pin:
        plain = dest.with_name(dest.stem + "-plain-template" + dest.suffix)
        problem = with_plain_template(dest, plain, pin["plain_template"])
        if problem:
            print(f"REFUSED: {problem}.")
            return 1
        dest = plain
    mf = args.dir / f"Modelfile.{name}"
    mf.write_text(modelfile(dest, pin), encoding="utf-8")
    print(f"OK: verified {dest}\nNext: ollama create {name} -f {mf}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
