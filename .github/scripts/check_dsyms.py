"""Fails unless an archive keeps the iPhone app's own dSYM (arm64); warns when the Watch's (arm64_32) is not beside it.

Why (crash-hunt, lead's symbolication of build 23): the iPhone and Watch apps are both `Amika.app`, so both dSYMs were
`Amika.app.dSYM` and the archive kept one, the Watch's. Every iPhone crash from TestFlight then could not be read, by
App Store Connect or by us. project.yml names the Watch's dSYM `AmikaWatch.app.dSYM`; this checks the archive got both.

    python3 .github/scripts/check_dsyms.py build/Amika.xcarchive

Reads each dSYM's DWARF file's Mach-O header (thin or fat), so it runs anywhere; prints one line per dSYM.
"""
import struct
import sys
from pathlib import Path

CPU_ARM64 = 0x0100000C
CPU_ARM64_32 = 0x0200000C
NAMES = {CPU_ARM64: "arm64", CPU_ARM64_32: "arm64_32", 0x01000007: "x86_64"}


def archs(binary: bytes) -> set[str]:
    """The architectures of a Mach-O file, thin or fat (empty: not Mach-O)."""
    if len(binary) < 8:
        return set()
    magic_be = struct.unpack(">I", binary[:4])[0]
    if magic_be in (0xCAFEBABE, 0xCAFEBABF):  # fat: big-endian header, 20 or 32 bytes per arch
        count = struct.unpack(">I", binary[4:8])[0]
        step = 20 if magic_be == 0xCAFEBABE else 32
        found = set()
        for i in range(min(count, 16)):
            at = 8 + i * step
            if len(binary) < at + 4:
                break
            cpu = struct.unpack(">I", binary[at:at + 4])[0]
            found.add(NAMES.get(cpu, hex(cpu)))
        return found
    magic = struct.unpack("<I", binary[:4])[0]
    if magic in (0xFEEDFACE, 0xFEEDFACF):
        cpu = struct.unpack("<I", binary[4:8])[0]
        return {NAMES.get(cpu, hex(cpu))}
    return set()


def dsyms(archive: Path) -> dict[str, set[str]]:
    """Each dSYM in the archive (its folder name) with the architectures of its DWARF files."""
    found = {}
    for dsym in sorted((archive / "dSYMs").glob("*.dSYM")):
        kinds: set[str] = set()
        for dwarf in (dsym / "Contents/Resources/DWARF").glob("*"):
            if dwarf.is_file():
                with dwarf.open("rb") as handle:
                    kinds |= archs(handle.read(8 + 16 * 32))
        found[dsym.name] = kinds
    return found


def check(archive: Path) -> list[str]:
    found = dsyms(archive)
    problems = []
    phone = [name for name, kinds in found.items() if name.startswith("Amika.app") and "arm64" in kinds]
    if not phone:
        problems.append("no arm64 Amika.app.dSYM: the iPhone app's crashes could not be symbolicated")
    return problems


def warnings(archive: Path) -> list[str]:
    """The Watch's dSYM under its own name: warned, not failed, until an archive has shown the name took (not yet seen
    on a Mac); a missing iPhone dSYM is the failure (build 23)."""
    found = dsyms(archive)
    if any(name.startswith("AmikaWatch.app") and "arm64_32" in kinds for name, kinds in found.items()):
        return []
    return ["no arm64_32 AmikaWatch.app.dSYM: the Watch app's crashes could not be symbolicated"]


def main(argv: list[str]) -> int:
    archive = Path(argv[1] if len(argv) > 1 else "build/Amika.xcarchive")
    for name, kinds in dsyms(archive).items():
        print(f"dSYM {name}: {', '.join(sorted(kinds)) or 'no Mach-O'}")
    problems = check(archive)
    for problem in problems:
        print(f"DSYM-MISSING {problem}")
    for warning in warnings(archive):
        print(f"DSYM-WARNING {warning}")
    if not problems:
        print("dSYMs: the iPhone's own (arm64) is kept")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
