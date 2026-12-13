"""What an iOS or watchOS binary is built for and which outside names it uses, read from its Mach-O bytes with the
standard library only (appstore_check.py; no otool or nm on Linux).

- slices(data): one (cpu, platform) per architecture slice of a thin or fat (universal) file. cpu is "arm64",
  "arm64e", "arm64_32", "x86_64", "i386" or "armv7"; platform is LC_BUILD_VERSION's (or the older LC_VERSION_MIN_*)
  as a name: "ios", "ios-simulator", "watchos", "watchos-simulator", "macos", ... or None when the slice says nothing.
- imports(data): the undefined symbols of every slice (the C functions and Objective-C classes it calls from the
  system), from LC_SYMTAB; a stripped app still keeps these, since dyld binds them by name.
- has_text(data, word): the word anywhere in the file (Objective-C selector names such as systemUptime live in
  __objc_methname as plain C strings, not as symbols).
"""
from __future__ import annotations

import struct

FAT_MAGIC = 0xCAFEBABE
FAT_MAGIC_64 = 0xCAFEBABF
MH_MAGIC = 0xFEEDFACE
MH_MAGIC_64 = 0xFEEDFACF

CPU = {(7, 3): "i386", (0x01000007, 3): "x86_64", (12, 9): "armv7", (0x0100000C, 0): "arm64",
       (0x0100000C, 1): "arm64", (0x0100000C, 2): "arm64e", (0x0200000C, 1): "arm64_32", (0x0200000C, 0): "arm64_32"}

PLATFORMS = {1: "macos", 2: "ios", 3: "tvos", 4: "watchos", 5: "bridgeos", 6: "mac-catalyst", 7: "ios-simulator",
             8: "tvos-simulator", 9: "watchos-simulator", 11: "visionos", 12: "visionos-simulator"}
SIMULATORS = {"ios-simulator", "watchos-simulator", "tvos-simulator", "visionos-simulator"}

LC_SYMTAB = 0x2
LC_VERSION_MIN_MACOSX = 0x24
LC_VERSION_MIN_IPHONEOS = 0x25
LC_VERSION_MIN_WATCHOS = 0x30
LC_BUILD_VERSION = 0x32
VERSION_MIN = {LC_VERSION_MIN_MACOSX: "macos", LC_VERSION_MIN_IPHONEOS: "ios", LC_VERSION_MIN_WATCHOS: "watchos"}

N_TYPE = 0x0E
N_UNDF = 0x0
N_EXT = 0x01
N_STAB = 0xE0


class NotMachO(ValueError):
    pass


def _thin_offsets(data: bytes) -> list[tuple[int, int]]:
    """(offset, size) of each thin Mach-O in the file."""
    if len(data) < 8:
        raise NotMachO("too short")
    magic = struct.unpack(">I", data[:4])[0]
    if magic in (FAT_MAGIC, FAT_MAGIC_64):
        count = struct.unpack(">I", data[4:8])[0]
        if count > 64:
            raise NotMachO("not a fat header")  # Java class files share 0xCAFEBABE
        out, pos = [], 8
        for _ in range(count):
            if magic == FAT_MAGIC:
                _, _, offset, size, _ = struct.unpack(">iiIII", data[pos:pos + 20])
                pos += 20
            else:
                _, _, offset, size, _, _ = struct.unpack(">iiQQII", data[pos:pos + 32])
                pos += 32
            out.append((offset, size))
        return out
    if struct.unpack("<I", data[:4])[0] in (MH_MAGIC, MH_MAGIC_64):
        return [(0, len(data))]
    raise NotMachO("not a Mach-O file")


def _header(data: bytes, base: int) -> tuple[bool, int, int, int, int]:
    """(is 64-bit, cputype, cpusubtype, ncmds, first load command's offset)."""
    magic = struct.unpack("<I", data[base:base + 4])[0]
    if magic not in (MH_MAGIC, MH_MAGIC_64):
        raise NotMachO("a fat slice that is not Mach-O")
    is64 = magic == MH_MAGIC_64
    cputype, cpusubtype, _, ncmds = struct.unpack("<iIII", data[base + 4:base + 20])
    return is64, cputype, cpusubtype & 0x00FFFFFF, ncmds, base + (32 if is64 else 28)


def _commands(data: bytes, base: int):
    is64, _, _, ncmds, pos = _header(data, base)
    for _ in range(ncmds):
        cmd, size = struct.unpack("<II", data[pos:pos + 8])
        if size < 8:
            raise NotMachO("a load command of size < 8")
        yield cmd, pos, is64
        pos += size


def _guarded(function):
    """A truncated or damaged file is NotMachO, never a struct.error."""
    def call(data: bytes):
        try:
            return function(data)
        except (struct.error, IndexError) as error:
            raise NotMachO(f"damaged: {error}") from None
    call.__doc__ = function.__doc__
    return call


@_guarded
def slices(data: bytes) -> list[tuple[str, str | None]]:
    out = []
    for base, _ in _thin_offsets(data):
        _, cputype, cpusubtype, _, _ = _header(data, base)
        cpu = CPU.get((cputype, cpusubtype)) or CPU.get((cputype, 0)) or f"cpu {cputype:#x}"
        platform = None
        for cmd, pos, _ in _commands(data, base):
            if cmd == LC_BUILD_VERSION:
                number = struct.unpack("<I", data[pos + 8:pos + 12])[0]
                platform = PLATFORMS.get(number, f"platform {number}")
            elif cmd in VERSION_MIN and platform is None:
                platform = VERSION_MIN[cmd]
        out.append((cpu, platform))
    return out


@_guarded
def imports(data: bytes) -> set[str]:
    found: set[str] = set()
    for base, _ in _thin_offsets(data):
        for cmd, pos, is64 in _commands(data, base):
            if cmd != LC_SYMTAB:
                continue
            symoff, nsyms, stroff, strsize = struct.unpack("<IIII", data[pos + 8:pos + 24])
            entry = 16 if is64 else 12
            for i in range(nsyms):
                at = base + symoff + i * entry
                strx, ntype = struct.unpack("<IB", data[at:at + 5])
                if ntype & N_STAB or (ntype & N_TYPE) != N_UNDF or not ntype & N_EXT:
                    continue
                start = base + stroff + strx
                end = data.find(b"\0", start, base + stroff + strsize)
                if end > start:
                    found.add(data[start:end].decode("latin-1"))
    return found


def has_text(data: bytes, word: str) -> bool:
    return word.encode() in data


# --- made-up binaries for the tests (no real Apple binary is ever committed) -------------------------------------

def make_thin(cpu: str = "arm64", platform: str | None = "ios", undefined: tuple[str, ...] = (),
              text: tuple[str, ...] = ()) -> bytes:
    """A minimal 64-bit (or arm64_32) Mach-O: a header, LC_BUILD_VERSION when platform is given, LC_SYMTAB with
    the undefined symbols, and the text words appended as C strings (as __objc_methname would hold them)."""
    cputype, cpusubtype = next(k for k, v in CPU.items() if v == cpu)
    is64 = cpu not in ("arm64_32", "i386", "armv7")
    header_size = 32 if is64 else 28
    commands = b""
    ncmds = 0
    if platform is not None:
        number = next(k for k, v in PLATFORMS.items() if v == platform)
        commands += struct.pack("<IIIIII", LC_BUILD_VERSION, 24, number, 0x1A0000, 0x1A0000, 0)
        ncmds += 1
    strings = b"\0"
    offsets = []
    for name in undefined:
        offsets.append(len(strings))
        strings += name.encode() + b"\0"
    entry = 16 if is64 else 12
    symtab_at = header_size + len(commands) + 24
    symbols = b""
    for strx in offsets:
        symbols += struct.pack("<IBBH", strx, N_EXT | N_UNDF, 0, 0) + (b"\0" * 8 if is64 else b"\0" * 4)
    stroff = symtab_at + len(symbols)
    commands += struct.pack("<IIIIII", LC_SYMTAB, 24, symtab_at, len(offsets), stroff, len(strings))
    ncmds += 1
    magic = MH_MAGIC_64 if is64 else MH_MAGIC
    header = struct.pack("<IiIIIII", magic, cputype, cpusubtype, 6, ncmds, len(commands), 0)
    if is64:
        header += b"\0" * 4
    body = header + commands + symbols + strings
    for word in text:
        body += word.encode() + b"\0"
    return body


def make_fat(*thin: bytes) -> bytes:
    """A universal file of the given thin files (32-bit fat header, each slice 16-byte aligned)."""
    head = struct.pack(">II", FAT_MAGIC, len(thin))
    pos = 8 + 20 * len(thin)
    entries, bodies = b"", b""
    for one in thin:
        pad = (-pos) % 16
        bodies += b"\0" * pad
        pos += pad
        cputype, cpusubtype = struct.unpack("<iI", one[4:12])
        entries += struct.pack(">iiIII", cputype, cpusubtype, pos, len(one), 4)
        bodies += one
        pos += len(one)
    return head + entries + bodies
