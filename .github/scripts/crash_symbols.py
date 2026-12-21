#!/usr/bin/env python3
"""Symbolicate a TestFlight crash's own frames with the build's dSYMs (crash_watch.py).

A dSYM's DWARF file is a Mach-O file (thin or fat). Its LC_UUID must equal the crashed image's UUID from the crash log;
when it does, a frame's file address is the dSYM's __TEXT vmaddr plus the frame's offset into the image (its address
minus the image's load address), and the symbolizer names it with file and line. When no dSYM has the image's UUID the
frame keeps the crash log's own text and is marked so: a guessed symbol is never shown as exact.

The symbolizer is `atos` on a Mac, else `llvm-symbolizer` (any version on PATH); Swift names from llvm-symbolizer are
demangled with `swift demangle` when Swift is installed, else kept mangled and marked so. Standard library only.
"""
from __future__ import annotations

import glob
import os
import shutil
import struct
import subprocess
from dataclasses import dataclass
from pathlib import Path

MH_MAGIC_64, MH_CIGAM_64 = 0xFEEDFACF, 0xCFFAEDFE
FAT_MAGIC, FAT_MAGIC_64 = 0xCAFEBABE, 0xCAFEBABF
LC_SEGMENT_64, LC_UUID = 0x19, 0x1B
CPU_TYPE_ARM64 = 0x0100000C


@dataclass
class Slice:
    uuid: str          # lower-case hex, no dashes
    text_vmaddr: int
    cputype: int


@dataclass
class Dsym:
    path: Path         # the DWARF file inside the .dSYM
    slices: list[Slice]


def _thin(data: bytes, offset: int = 0) -> Slice | None:
    if len(data) < offset + 32:
        return None
    magic = struct.unpack_from("<I", data, offset)[0]
    if magic != MH_MAGIC_64:
        return None
    cputype, _, _, ncmds, _, _, _ = struct.unpack_from("<iiIIIII", data, offset + 4)
    pos, uuid, vmaddr = offset + 32, "", None
    for _ in range(ncmds):
        if pos + 8 > len(data):
            break
        cmd, size = struct.unpack_from("<II", data, pos)
        if cmd == LC_UUID and pos + 24 <= len(data):
            uuid = data[pos + 8:pos + 24].hex()
        elif cmd == LC_SEGMENT_64 and pos + 32 <= len(data):
            name = data[pos + 8:pos + 24].rstrip(b"\0")
            if name == b"__TEXT":
                vmaddr = struct.unpack_from("<Q", data, pos + 24)[0]
        if size <= 0:
            break
        pos += size
    if not uuid:
        return None
    return Slice(uuid, vmaddr or 0, cputype & 0xFFFFFFFF)


def macho_slices(path: Path) -> list[Slice]:
    """Each architecture's UUID and __TEXT vmaddr in a Mach-O file (thin or fat); [] for anything else."""
    try:
        data = path.read_bytes()
    except OSError:
        return []
    if len(data) < 8:
        return []
    magic = struct.unpack_from(">I", data, 0)[0]
    if magic in (FAT_MAGIC, FAT_MAGIC_64):
        count = struct.unpack_from(">I", data, 4)[0]
        out, pos = [], 8
        for _ in range(min(count, 32)):
            if magic == FAT_MAGIC:
                _, _, off, _, _ = struct.unpack_from(">iiIII", data, pos); pos += 20
            else:
                _, _, off, _, _, _ = struct.unpack_from(">iiQQII", data, pos); pos += 32
            s = _thin(data, off)
            if s:
                out.append(s)
        return out
    s = _thin(data)
    return [s] if s else []


def find_dsyms(folder: Path) -> list[Dsym]:
    """Every .dSYM's DWARF file under a folder (an artifact unzipped), with its slices."""
    found = []
    for dwarf in sorted(glob.glob(str(folder / "**" / "*.dSYM" / "Contents" / "Resources" / "DWARF" / "*"), recursive=True)):
        slices = macho_slices(Path(dwarf))
        if slices:
            found.append(Dsym(Path(dwarf), slices))
    return found


def match(dsyms: list[Dsym], uuid: str) -> tuple[Dsym, Slice] | None:
    for d in dsyms:
        for s in d.slices:
            if uuid and s.uuid == uuid:
                return d, s
    return None


# ---- the symbolizer ------------------------------------------------------------------------------------------------

def _which(names: list[str]) -> str | None:
    for name in names:
        found = shutil.which(name)
        if found:
            return found
    for pattern in ("/usr/bin/llvm-symbolizer-*", "/usr/lib/llvm-*/bin/llvm-symbolizer"):
        hits = sorted(glob.glob(pattern))
        if hits and "llvm-symbolizer" in names:
            return hits[-1]
    return None


def symbolizer() -> tuple[str, str] | None:
    """('atos'|'llvm', path) for the first symbolizer found."""
    atos = shutil.which("atos")
    if atos:
        return "atos", atos
    llvm = _which(["llvm-symbolizer"])
    return ("llvm", llvm) if llvm else None


def demangle(names: list[str]) -> tuple[list[str], bool]:
    """Swift names demangled when `swift demangle` is here; (names, True) when it was."""
    swift = shutil.which("swift-demangle")
    cmd = [swift, "--simplified"] if swift else (["swift", "demangle", "--simplified"] if shutil.which("swift") else None)
    if not cmd or not names:
        return names, False
    try:
        out = subprocess.run(cmd, input="\n".join(names) + "\n", capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.SubprocessError):
        return names, False
    lines = out.stdout.splitlines()
    return (lines[:len(names)], True) if out.returncode == 0 and len(lines) >= len(names) else (names, False)


def symbolize(tool: tuple[str, str], dsym: Dsym, sl: Slice, load: int, addresses: list[int]) -> list[str | None]:
    """One name (with file:line when known) per address, None where the symbolizer had none."""
    kind, path = tool
    if not addresses:
        return []
    if kind == "atos":
        arch = "arm64" if sl.cputype == CPU_TYPE_ARM64 else "arm64e"
        cmd = [path, "-arch", arch, "-o", str(dsym.path), "-l", hex(load)] + [hex(a) for a in addresses]
    else:
        cmd = [path, "--obj", str(dsym.path), "--functions=linkage", "--no-inlines"]
        cmd +=[hex(sl.text_vmaddr + (a - load)) for a in addresses]
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    except (OSError, subprocess.SubprocessError):
        return [None] * len(addresses)
    if out.returncode != 0:
        return [None] * len(addresses)
    if kind == "atos":
        names = [l.strip() for l in out.stdout.splitlines()]
        names = [None if (not n or n.startswith("0x")) else n for n in names]
        return (names + [None] * len(addresses))[:len(addresses)]
    # llvm-symbolizer: per address "name\nfile:line:col\n\n"
    blocks = [b.splitlines() for b in out.stdout.strip("\n").split("\n\n")]
    funcs = [b[0] if b and b[0] != "??" else None for b in blocks]
    places = [b[1] if len(b) > 1 else "" for b in blocks]
    readable, _ = demangle([f or "" for f in funcs])
    result: list[str | None] = []
    for f, name, place in zip(funcs, readable, places):
        if f is None:
            result.append(None)
            continue
        where = place.rsplit(":", 1)[0] if place and not place.startswith("??") else ""
        if where:
            file, _, line = where.rpartition(":")
            where = f"{os.path.basename(file)}:{line}" if file else os.path.basename(where)
        result.append(f"{name} ({where})" if where else name)
    return (result + [None] * len(addresses))[:len(addresses)]
