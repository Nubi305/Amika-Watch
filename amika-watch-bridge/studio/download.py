"""Pinned model downloads (docs/REUSE.md "Fix first" 1: pin every downloaded model by revision and SHA-256).

Files come from `https://huggingface.co/<repo>/resolve/<revision>/<file>` with the revision fixed in pins.py, never a
branch name. Each file is written as `<file>.part` (an interrupted download resumes with an HTTP Range request),
then its size and SHA-256 are checked before it is renamed into place. A file already in place is re-hashed and
kept only if it matches. No Hugging Face account, token or library is used.
"""
from __future__ import annotations

import hashlib
import os
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Optional

from .common import Out, StudioError, sha256_file

HF = "https://huggingface.co"
CHUNK = 1 << 20


@dataclass(frozen=True)
class PinnedFile:
    path: str
    size: int
    sha256: str


@dataclass(frozen=True)
class PinnedRepo:
    repo: str
    revision: str
    license: str
    files: tuple[PinnedFile, ...]

    @property
    def total_bytes(self) -> int:
        return sum(f.size for f in self.files)

    def url(self, f: PinnedFile, base: str = HF) -> str:
        return f"{base}/{self.repo}/resolve/{self.revision}/{f.path}"


Opener = Callable[[urllib.request.Request], "object"]


def _open(req: urllib.request.Request):
    return urllib.request.urlopen(req, timeout=60)


def missing_bytes(pin: PinnedRepo, folder: Path) -> int:
    """Bytes still to download (files absent or of the wrong size; hashes are checked at fetch time)."""
    total = 0
    for f in pin.files:
        p = folder / f.path
        if not (p.is_file() and p.stat().st_size == f.size):
            total += f.size
    return total


def fetch(pin: PinnedRepo, folder: Path, out: Out, *, opener: Opener = _open, base: str = HF, retries: int = 4,
          sleep: Callable[[float], None] = time.sleep) -> Path:
    folder = Path(folder)
    for f in pin.files:
        target = folder / f.path
        if target.is_file() and target.stat().st_size == f.size and sha256_file(target) == f.sha256:
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        part = target.with_name(target.name + ".part")
        attempt = 0
        while True:
            try:
                _fetch_one(pin.url(f, base), part, f, opener)
                break
            except (urllib.error.URLError, OSError, TimeoutError) as exc:
                attempt += 1
                if attempt > retries:
                    raise StudioError(f"Could not download {pin.repo}/{f.path}: {exc}") from exc
                out.say(f"  download interrupted ({exc}); retry {attempt} of {retries}")
                sleep(min(60.0, 2.0 ** attempt))
        digest = sha256_file(part)
        if part.stat().st_size != f.size or digest != f.sha256:
            part.unlink(missing_ok=True)
            raise StudioError(f"{pin.repo}/{f.path} does not match its pinned SHA-256 (got {digest[:12]}..., "
                              f"want {f.sha256[:12]}...). It was deleted; nothing was loaded.")
        os.replace(part, target)
        out.say(f"  {f.path}: {f.size / 1e6:.1f} MB, SHA-256 verified")
    return folder


def _fetch_one(url: str, part: Path, f: PinnedFile, opener: Opener) -> None:
    have = part.stat().st_size if part.is_file() else 0
    if have > f.size:
        part.unlink()
        have = 0
    if have == f.size:
        return
    req = urllib.request.Request(url, headers={"User-Agent": "amika-studio"})
    if have:
        req.add_header("Range", f"bytes={have}-")
    resp = opener(req)
    status = getattr(resp, "status", 200)
    mode = "ab" if have and status == 206 else "wb"  # a server that ignores Range sends the whole file
    with resp, open(part, mode) as dst:
        while True:
            block = resp.read(CHUNK)
            if not block:
                break
            dst.write(block)


def verify(pin: PinnedRepo, folder: Path) -> Optional[str]:
    """None if every pinned file is present with its hash, else the first problem."""
    for f in pin.files:
        p = Path(folder) / f.path
        if not p.is_file():
            return f"missing {f.path}"
        if p.stat().st_size != f.size or sha256_file(p) != f.sha256:
            return f"{f.path} does not match its pin"
    return None


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()
