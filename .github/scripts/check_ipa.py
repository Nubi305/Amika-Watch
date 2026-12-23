#!/usr/bin/env python3
"""Checks an unsigned Amika .ipa (made by .github/workflows/ipa.yml) before it is uploaded, so a Windows user never
downloads an app that cannot install on the Watch.

    python3 .github/scripts/check_ipa.py Amika-unsigned.ipa [--models PhoneModels/phone_models.json] [--limit-mb 200]

It fails (exit 1, one line per problem) unless the .ipa has:
- exactly one Payload/<name>.app with an Info.plist whose CFBundleExecutable file is there;
- the Watch app at Payload/<name>.app/Watch/<watch>.app, its Info.plist with WKApplication = true;
- at least one app extension in the iPhone app (PlugIns/*.appex: the widgets) and one in the Watch app (the
  complication), each with NSExtension > NSExtensionPointIdentifier;
- bundle IDs that nest: the Watch app's and every extension's ID start with their parent app's ID and a dot, and the
  Watch app's WKCompanionAppBundleIdentifier is the iPhone app's ID (otherwise iOS will not pair them);
- no unfilled build variable such as $(PRODUCT_BUNDLE_IDENTIFIER) in any of those Info.plists;
- a real bundle prefix: not Config/Base.xcconfig's placeholder (com.yourname), which a build made without one keeps;
- an app icon in the iPhone app and in the Watch app: the asset catalog's compiler writes CFBundleIconName (or
  CFBundleIcons / CFBundleIconFiles) into the built Info.plist only when the app has one (project.yml
  ASSETCATALOG_COMPILER_APPICON_NAME, Assets.xcassets/AppIcon.appiconset); which key a real watchOS build writes is
  not measured, so any of the three counts;
- no private file names: no PrivateAssets catalog (D-009), no .env, no provisioning profile. It reads names only:
  art compiled into Assets.car is not seen (CI never has the git-ignored PrivateAssets, so it cannot be compiled in);
- a size of at most 200 MB (the .ipa file itself, compressed; docs/PHONE_FIRST.md B11, phone-ship);
- with --models: every bundled model file of the manifest at Payload/<name>.app/PhoneModels/voice/<local>, its size
  and SHA-256 as pinned (phone_models.py fetched or build_crisis_screen.sh built it; checked again here, in the .ipa),
  and no file of a downloaded model (her mind, her Kokoro voice since ipa-room) anywhere in the .ipa.
It prints the .ipa's size, the iPhone and Watch apps' sizes (compressed and as installed), the iPhone app's parts (the
bundled models, the crisis screen, llama.framework, the rest), and for each app its largest files and its Mach-O
binaries, so the next size problem names its cause (ipa-room). Standard library only.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import plistlib
import re
import sys
import zipfile
from pathlib import Path, PurePosixPath

LIMIT_BYTES = 200 * 1000 * 1000

PRIVATE = re.compile(r"(^|/)(PrivateAssets[^/]*|\.env|[^/]*\.mobileprovision)(/|$)")
# A signed App Store build carries one profile per bundle, where codesign puts it. Allowed only with --signed (the
# TestFlight upload); an unsigned .ipa (ipa.yml, the rehearsal) must carry none, and any other profile is refused.
SIGNED_PROFILE = re.compile(r"^Payload/(?:[^/]+/)*[^/]+\.(?:app|appex)/embedded\.mobileprovision$")
UNFILLED = re.compile(r"\$\([A-Z_]+\)")


def read_plist(archive: zipfile.ZipFile, name: str) -> dict | None:
    try:
        data = plistlib.loads(archive.read(name))
    except (KeyError, plistlib.InvalidFileException, ValueError):
        return None
    return data if isinstance(data, dict) else None


def unfilled(info: dict) -> list[str]:
    found = []
    for key, value in info.items():
        if isinstance(value, str) and UNFILLED.search(value):
            found.append(f"{key}={value}")
        elif isinstance(value, dict):
            found += [f"{key}.{inner}" for inner in unfilled(value)]
    return found


def check_bundle(archive: zipfile.ZipFile, names: set[str], bundle: str, what: str, problems: list[str],
                 parent_id: str | None = None) -> dict | None:
    """The bundle's Info.plist, after checking it parses, names an executable that exists, is filled in, and (with
    parent_id) has an ID nested under its parent app's."""
    info = read_plist(archive, f"{bundle}/Info.plist")
    if info is None:
        problems.append(f"{what}: {bundle}/Info.plist is missing or not a property list")
        return None
    executable = info.get("CFBundleExecutable")
    if not executable or f"{bundle}/{executable}" not in names:
        problems.append(f"{what}: the executable {executable!r} named in {bundle}/Info.plist is not in the bundle")
    for item in unfilled(info):
        problems.append(f"{what}: {bundle}/Info.plist still has a build variable: {item}")
    if parent_id and not str(info.get("CFBundleIdentifier") or "").startswith(parent_id + "."):
        problems.append(f"{what}: bundle ID {info.get('CFBundleIdentifier')!r} in {bundle} does not start with "
                        f"its parent's {parent_id!r} and a dot")
    return info


ICON_KEYS = ("CFBundleIconName", "CFBundleIcons", "CFBundleIconFiles")
# Config/Base.xcconfig's placeholder prefix: a build that still has it was made without a bundle prefix.
PLACEHOLDER_PREFIX = "com.yourname."


def check_icon(info: dict, bundle: str, what: str, problems: list[str]) -> None:
    if not any(info.get(key) for key in ICON_KEYS):
        problems.append(f"{what}: no app icon ({bundle}/Info.plist has none of {', '.join(ICON_KEYS)}): "
                        "App Store Connect and TestFlight refuse it")


def bundles(names: set[str], parent: str, suffix: str) -> list[str]:
    """Direct child bundles of `parent` with this suffix, e.g. Payload/Amika.app/PlugIns/*.appex."""
    pattern = re.compile(rf"^{re.escape(parent)}/([^/]+{re.escape(suffix)})/")
    return sorted({f"{parent}/{m.group(1)}" for n in names if (m := pattern.match(n))})


def check_extensions(archive, names, app: str, what: str, problems: list[str], app_id: str | None) -> list[str]:
    found = bundles(names, f"{app}/PlugIns", ".appex")
    if not found:
        problems.append(f"{what}: no app extension in {app}/PlugIns")
    for appex in found:
        info = check_bundle(archive, names, appex, f"{what} extension", problems, app_id)
        if info is not None and not (info.get("NSExtension") or {}).get("NSExtensionPointIdentifier"):
            problems.append(f"{what} extension: {appex}/Info.plist has no NSExtension > NSExtensionPointIdentifier")
    return found


def sizes(archive: zipfile.ZipFile, prefix: str, exclude: str | None = None) -> tuple[int, int]:
    """(compressed, uncompressed) bytes of every entry under prefix/ (minus exclude/)."""
    packed = unpacked = 0
    for info in archive.infolist():
        name = info.filename
        if name.startswith(prefix + "/") and not (exclude and name.startswith(exclude + "/")):
            packed += info.compress_size
            unpacked += info.file_size
    return packed, unpacked


# The parts of the iPhone app the size bar is about (the lead's round 3): each as compressed in the .ipa / installed.
PARTS = [
    ("bundled models but the crisis screen (the VAD, the meaning factors)", "PhoneModels/voice", "PhoneModels/voice/crisis"),
    ("crisis screen (bundled model)", "PhoneModels/voice/crisis", None),
    ("llama.framework (her mind's engine)", "Frameworks/llama.framework", None),
]


def parts(archive: zipfile.ZipFile, app: str) -> list[str]:
    lines, counted = [], [0, 0]
    for label, sub, exclude in PARTS:
        packed, unpacked = sizes(archive, f"{app}/{sub}", f"{app}/{exclude}" if exclude else None)
        counted[0] += packed
        counted[1] += unpacked
        lines.append(f"  {label}: " + (f"{mb(packed)} compressed, {mb(unpacked)} installed" if unpacked else "not in this .ipa"))
    packed, unpacked = sizes(archive, app, exclude=f"{app}/Watch")
    lines.append(f"  the rest of the iPhone app: {mb(packed - counted[0])} compressed, {mb(unpacked - counted[1])} installed")
    return lines


# Mach-O's first four bytes: thin 32/64-bit in either byte order, and a fat (universal) file.
MACHO_MAGIC = {b"\xfe\xed\xfa\xce", b"\xce\xfa\xed\xfe", b"\xfe\xed\xfa\xcf", b"\xcf\xfa\xed\xfe",
               b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca"}
LARGEST = 12


def is_macho(archive: zipfile.ZipFile, info: zipfile.ZipInfo) -> bool:
    if info.is_dir() or info.file_size < 4:
        return False
    with archive.open(info) as handle:
        return handle.read(4) in MACHO_MAGIC


def listing(archive: zipfile.ZipFile, root: str, exclude: str | None = None, count: int = LARGEST) -> list[str]:
    """The largest files under root/ (minus exclude/) by compressed size, and every Mach-O binary there with its size:
    what to look at first when the .ipa grows (ipa-room). Paths are shown relative to root."""
    infos = [i for i in archive.infolist() if i.filename.startswith(root + "/") and not i.is_dir()
             and not (exclude and i.filename.startswith(exclude + "/"))]
    rel = lambda i: i.filename[len(root) + 1:]  # noqa: E731
    lines = [f"  largest files in {root} (compressed / installed):"]
    for info in sorted(infos, key=lambda i: (-i.compress_size, i.filename))[:count]:
        lines.append(f"    {mb(info.compress_size):>9} / {mb(info.file_size):>9}  {rel(info)}")
    binaries = sorted((i for i in infos if is_macho(archive, i)), key=lambda i: (-i.file_size, i.filename))
    lines.append(f"  Mach-O binaries in {root}: {len(binaries)}, {mb(sum(i.compress_size for i in binaries))} compressed, "
                 f"{mb(sum(i.file_size for i in binaries))} installed")
    for info in binaries:
        lines.append(f"    {mb(info.compress_size):>9} / {mb(info.file_size):>9}  {rel(info)}")
    return lines


def mb(n: int) -> str:
    return f"{n / 1e6:.1f} MB"


def gb(n: int) -> str:
    """SetupBytes.text's format on the iPhone, for a size of 1 GB or more: one decimal."""
    return f"{n / 1e9:.1f} GB"


def setup_bars(root: Path) -> dict[str, int]:
    """The iPhone's own checks before her mind is offered (AmikaCore SetupStatus.swift: MindSpace.margin,
    MindMemory.needed) and her mind's size (phone_models.json, id mind: the default; mind_new is the opt-in second
    mind of mind-up's setting, which the person downloads only if they choose it), so this report says the app's numbers."""
    swift = (root / "AmikaCore/Sources/AmikaCore/SetupStatus.swift").read_text()
    margin = re.search(r"static let margin: Int64 = ([\d_]+)", swift)
    memory = re.search(r"enum MindMemory \{.*?static let needed: UInt64 = ([\d_]+)", swift, re.S)
    if not margin:
        raise ValueError("SetupStatus.swift: MindSpace.margin not found")
    models = json.loads((root / "PhoneModels/phone_models.json").read_text())["models"]
    mind = sum(f["size"] for m in models if m.get("id") == "mind" for f in m["files"])
    bars = {"mind": mind, "margin": int(margin.group(1).replace("_", ""))}
    if memory:  # MindMemory (easy-setup 2e684808); a tree without it has no memory check yet
        bars["memory"] = int(memory.group(1).replace("_", ""))
    return bars


def mind_lines(bars: dict[str, int]) -> list[str]:
    memory = (f", and warns under {gb(bars['memory'])} of memory" if "memory" in bars
              else "; no memory check in this build")
    return [f"her mind (downloaded in the app, not in this .ipa): {gb(bars['mind'])}; the iPhone asks for "
            f"{gb(bars['mind'] + bars['margin'])} free before the download{memory} (SetupStatus.swift)"]


def sha256_member(archive: zipfile.ZipFile, info: zipfile.ZipInfo) -> str:
    digest = hashlib.sha256()
    with archive.open(info) as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def check_models(archive: zipfile.ZipFile, app: str, manifest: dict, problems: list[str]) -> None:
    infos = {i.filename: i for i in archive.infolist()}
    # A downloaded model (her mind; her Kokoro voice since ipa-room) is never in the .ipa: a stale cache or a folder
    # left behind would put it back over the bar without anyone choosing it.
    for model in manifest.get("models", []):
        if model.get("delivery") != "downloaded":
            continue
        for f in model.get("files", []):
            if f.get("local") and f"{app}/PhoneModels/voice/{f['local']}" in infos:
                problems.append(f"downloaded model file in the .ipa: {app}/PhoneModels/voice/{f['local']} "
                                f"({model.get('id')} is delivery: downloaded)")
    # Her mind and her eyes (phone-look) are GGUF files, always downloaded: one anywhere in the .ipa is refused, in
    # whatever folder a cache or a copy step left it (her eyes alone are 851 MB, four times the bar).
    for name in sorted(infos):
        if name.startswith(app) and name.lower().endswith(".gguf"):
            problems.append(f"a GGUF model in the .ipa: {name} (her mind and her eyes are downloaded, never bundled)")
    for model in manifest.get("models", []):
        if model.get("delivery") != "bundled" or model.get("pending"):
            continue
        for f in model.get("files", []):
            name = f"{app}/PhoneModels/voice/{f['local']}"
            info = infos.get(name)
            if info is None:
                problems.append(f"bundled model file missing: {name}")
            elif info.file_size != f["size"]:
                problems.append(f"bundled model file {name} is {info.file_size} bytes, pinned {f['size']}")
            elif sha256_member(archive, info) != f["sha256"]:
                problems.append(f"bundled model file {name} is not the pinned bytes (SHA-256)")


def check_ipa(path: str, manifest: dict | None = None, limit: int = LIMIT_BYTES,
              signed: bool = False) -> tuple[list[str], list[str]]:
    """(problems, summary lines)."""
    problems: list[str] = []
    summary: list[str] = []
    try:
        total = os.path.getsize(path)
    except OSError:
        total = 0
    if total > limit:
        problems.append(f"the .ipa is {mb(total)}, over the {mb(limit)} limit")
    try:
        archive = zipfile.ZipFile(path)
    except (OSError, zipfile.BadZipFile) as error:
        return [f"not a readable .ipa (zip): {error}"], summary
    with archive:
        names = {n.rstrip("/") for n in archive.namelist()}
        for name in sorted(names):
            if PRIVATE.search(name) and not (signed and SIGNED_PROFILE.match(name)):
                problems.append(f"private file in the .ipa: {name}")
        apps = bundles(names, "Payload", ".app")
        if len(apps) != 1:
            problems.append(f"expected exactly one Payload/*.app, found {len(apps)}: {apps}")
            return problems, summary
        app = apps[0]
        summary.append(f".ipa size {mb(total)} (limit {mb(limit)})")
        if manifest is not None:
            check_models(archive, app, manifest, problems)
            root = Path(__file__).resolve().parents[2]
            if (root / "AmikaCore/Sources/AmikaCore/SetupStatus.swift").exists():
                summary.extend(mind_lines(setup_bars(root)))
        info = check_bundle(archive, names, app, "iPhone app", problems)
        phone_id = str(info.get("CFBundleIdentifier") or "") if info is not None else None
        if phone_id and phone_id.startswith(PLACEHOLDER_PREFIX):
            problems.append(f"iPhone app: bundle ID {phone_id!r} still has the placeholder prefix "
                            f"({PLACEHOLDER_PREFIX[:-1]}): build it with a bundle prefix (ipa.yml bundle_prefix), or the "
                            "iPhone takes it for a different app than the one installed")
        if info is not None:
            check_icon(info, app, "iPhone app", problems)
            if f"{app}/THIRD_PARTY_NOTICES.md" not in names:
                problems.append(f"iPhone app: no THIRD_PARTY_NOTICES.md at {app} (Settings > About > Licenses shows it; "
                                "the MIT and Apache-2.0 notices must go with the app)")
            if f"{app}/PRIVACY.md" not in names:
                problems.append(f"iPhone app: no PRIVACY.md at {app} (the first-run disclaimer shows it; App Review "
                                "5.1.1 wants the privacy policy reachable in the app)")
            packed, unpacked = sizes(archive, app, exclude=f"{app}/Watch")
            summary.append(f"iPhone app  {app}  {phone_id}  without the Watch app: {mb(packed)} compressed, "
                           f"{mb(unpacked)} installed")
            summary.extend(parts(archive, app))
            summary.extend(listing(archive, app, exclude=f"{app}/Watch"))
        for appex in check_extensions(archive, names, app, "iPhone app", problems, phone_id):
            summary.append(f"  extension {appex}")
        watches = bundles(names, f"{app}/Watch", ".app")
        if not watches:
            problems.append(f"no Watch app: nothing at {app}/Watch/*.app")
        for watch in watches:
            winfo = check_bundle(archive, names, watch, "Watch app", problems, phone_id)
            if winfo is not None:
                check_icon(winfo, watch, "Watch app", problems)
                if f"{watch}/LICENSE-silero-vad.txt" not in names:
                    problems.append(f"Watch app: no LICENSE-silero-vad.txt at {watch} (it ships Silero VAD, MIT)")
            if winfo is not None and winfo.get("WKApplication") is not True:
                problems.append(f"Watch app: {watch}/Info.plist does not say WKApplication = true")
            if winfo is not None and phone_id and winfo.get("WKCompanionAppBundleIdentifier") != phone_id:
                problems.append(f"Watch app: WKCompanionAppBundleIdentifier is "
                                f"{winfo.get('WKCompanionAppBundleIdentifier')!r}, not the iPhone app's {phone_id!r}")
            if winfo is not None:
                packed, unpacked = sizes(archive, watch)
                summary.append(f"Watch app   {watch}  {winfo.get('CFBundleIdentifier')}  {mb(packed)} compressed, "
                               f"{mb(unpacked)} installed")
                summary.extend(listing(archive, watch))
            watch_id = str(winfo.get("CFBundleIdentifier") or "") if winfo is not None else None
            for appex in check_extensions(archive, names, watch, "Watch app", problems, watch_id):
                summary.append(f"  extension {appex}")
    return problems, summary


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(usage=__doc__)
    parser.add_argument("ipa")
    parser.add_argument("--models", help="PhoneModels/phone_models.json: check every bundled model file is inside")
    parser.add_argument("--limit-mb", type=float, default=LIMIT_BYTES / 1e6)
    parser.add_argument("--signed", action="store_true",
                        help="a signed App Store build: each bundle's own embedded.mobileprovision is expected")
    try:
        args = parser.parse_args(argv)
    except SystemExit:
        return 2
    manifest = json.loads(open(args.models).read()) if args.models else None
    problems, summary = check_ipa(args.ipa, manifest, int(args.limit_mb * 1e6), signed=args.signed)
    argv = [args.ipa]
    for line in summary:
        print(line)
    for problem in problems:
        print(f"PROBLEM  {problem}", file=sys.stderr)
    if problems:
        print(f"{PurePosixPath(argv[0]).name}: {len(problems)} problem(s); not uploaded.", file=sys.stderr)
        return 1
    print(f"{PurePosixPath(argv[0]).name}: ok (iPhone app, Watch app, extensions, nested IDs, app icons; "
          f"no private file names; size within the limit{'; every bundled model file' if manifest is not None else ''})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
