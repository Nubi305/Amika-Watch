"""Unpacks Amika's private art pack (a zip you were given) into a folder the Bridge serves from (bridge/art_pack.py).
Used by setup-mac.sh --art-pack. Standard library only.

    python art_unpack.py PACK.zip DEST_FOLDER

The zip is treated as untrusted: it is refused whole if any entry has an absolute path, a ".." or a backslash, is a
symbolic link or is encrypted, if two entries share a name, or if it holds more than 300 files or 50 MB unpacked.
Only <method>/<target>/<file> is taken out (method: layers or pose; target: phone, watch-40 ... watch-49; file: a
plain lower-case .png, .json or .md name), with or without one folder around it ("pack/"); every other entry is left
in the zip. A .png must start like a PNG and a .json must parse. The new folder is written beside DEST and swapped in
only when all of it is there, owner-only (700 folders, 600 files).

Prints one line: "ok SIZES FILES IGNORED" or "refused: why". It never prints a file name from the pack (D-009: the
art is private), and nothing of it goes anywhere but DEST.
"""
from __future__ import annotations

import json
import os
import re
import shutil
import stat
import sys
import zipfile
from pathlib import Path

TARGETS = ("phone", "watch-40", "watch-41", "watch-42", "watch-44", "watch-45", "watch-46", "watch-49")
METHODS = ("layers", "pose")
MAX_FILES = 300
MAX_BYTES = 50 * 1024 * 1024
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
_NAME = re.compile(r"[a-z0-9][a-z0-9_\-]{0,95}\.(png|json|md)")


class Refused(Exception):
    """Why the pack is not used: a sentence for the person, with no file name in it."""


def _check_entry(info: zipfile.ZipInfo, number: int) -> None:
    name = info.filename
    where = f"entry {number}"
    if info.flag_bits & 0x1:
        raise Refused(f"{where} is encrypted")
    if stat.S_ISLNK(info.external_attr >> 16):
        raise Refused(f"{where} is a symbolic link")
    if not name or name.startswith("/") or "\\" in name or "\x00" in name or re.match(r"[A-Za-z]:", name):
        raise Refused(f"{where} has an absolute or odd path")
    if ".." in name.split("/"):
        raise Refused(f"{where} has '..' in its path")


def _wanted(name: str) -> tuple[str, str, str] | None:
    """(method, target, file) for an entry that belongs to the pack, with or without one folder around it."""
    parts = name.split("/")
    if len(parts) == 4:
        parts = parts[1:]
    if len(parts) != 3:
        return None
    method, target, file = parts
    if method not in METHODS or target not in TARGETS or _NAME.fullmatch(file) is None:
        return None
    return method, target, file


def unpack(zip_path: Path, dest: Path) -> tuple[int, int, int]:
    """Replaces `dest` with the pack's files. Returns (sizes, files written, entries ignored); raises Refused."""
    try:
        archive = zipfile.ZipFile(zip_path)
    except (OSError, zipfile.BadZipFile):
        raise Refused("it is not a zip file that can be read") from None
    with archive:
        entries = [info for info in archive.infolist() if not info.is_dir()]
        if len(entries) > MAX_FILES:
            raise Refused(f"it holds more than {MAX_FILES} files")
        if sum(info.file_size for info in entries) > MAX_BYTES:
            raise Refused(f"it is larger than {MAX_BYTES // (1024 * 1024)} MB unpacked")
        seen: set[str] = set()
        for number, info in enumerate(archive.infolist(), start=1):
            _check_entry(info, number)
            if info.filename in seen:
                raise Refused(f"entry {number} repeats an earlier entry's name")
            seen.add(info.filename)
        keep = [(info, _wanted(info.filename)) for info in entries]
        keep = [(info, parts) for info, parts in keep if parts is not None]
        ignored = len(entries) - len(keep)
        if len({parts for _, parts in keep}) != len(keep):
            raise Refused("two entries would land on the same file")
        sizes = {parts[:2] for _, parts in keep if parts[2] == "manifest.json"}
        if not sizes:
            raise Refused("it holds no layers/<size>/manifest.json: this is not Amika's art pack")

        dest = dest.expanduser()
        dest.parent.mkdir(parents=True, exist_ok=True)
        fresh = dest.with_name(dest.name + f".new.{os.getpid()}")
        old = dest.with_name(dest.name + f".old.{os.getpid()}")
        shutil.rmtree(fresh, ignore_errors=True)
        try:
            written = 0
            total = 0
            for info, (method, target, file) in keep:
                if (method, target) not in sizes:  # a size without its manifest cannot be served: left in the zip
                    ignored += 1
                    continue
                folder = fresh / method / target
                folder.mkdir(parents=True, exist_ok=True)
                with archive.open(info) as source:
                    data = source.read(MAX_BYTES + 1)
                total += len(data)
                if total > MAX_BYTES:
                    raise Refused(f"it is larger than {MAX_BYTES // (1024 * 1024)} MB unpacked")
                if file.endswith(".png") and not data.startswith(PNG_MAGIC):
                    raise Refused("one of its .png files is not a PNG image")
                if file.endswith(".json"):
                    try:
                        json.loads(data.decode("utf-8"))
                    except (ValueError, UnicodeDecodeError):
                        raise Refused("one of its .json files cannot be read") from None
                fd = os.open(folder / file, os.O_WRONLY | os.O_CREAT | os.O_EXCL | getattr(os, "O_NOFOLLOW", 0), 0o600)
                with os.fdopen(fd, "wb") as out:
                    out.write(data)
                written += 1
            for folder in [fresh, *(p for p in fresh.rglob("*") if p.is_dir())]:
                os.chmod(folder, 0o700)
            if dest.is_symlink() or (dest.exists() and not dest.is_dir()):
                raise Refused("the place for her art is not a plain folder")
            if dest.exists():
                dest.rename(old)
            fresh.rename(dest)
            shutil.rmtree(old, ignore_errors=True)
        except (OSError, zipfile.BadZipFile, RuntimeError, EOFError):
            raise Refused("it could not be unpacked (damaged zip, or the folder could not be written)") from None
        finally:
            shutil.rmtree(fresh, ignore_errors=True)
            if old.exists() and not dest.exists():  # the swap stopped half way: what was there comes back
                old.rename(dest)
    return len(sizes), written, ignored


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print("usage: art_unpack.py PACK.zip DEST_FOLDER", file=sys.stderr)
        return 2
    try:
        sizes, written, ignored = unpack(Path(argv[0]), Path(argv[1]))
    except Refused as why:
        print(f"refused: {why}")
        return 1
    print(f"ok {sizes} {written} {ignored}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
