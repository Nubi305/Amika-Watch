#!/usr/bin/env python3
"""Checks an unsigned Amika .ipa (made by .github/workflows/ipa.yml) before it is uploaded, so a Windows user never
downloads an app that cannot install on the Watch.

    python3 .github/scripts/check_ipa.py Amika-unsigned.ipa

It fails (exit 1, one line per problem) unless the .ipa has:
- exactly one Payload/<name>.app with an Info.plist whose CFBundleExecutable file is there;
- the Watch app at Payload/<name>.app/Watch/<watch>.app, its Info.plist with WKApplication = true;
- at least one app extension in the iPhone app (PlugIns/*.appex: the widgets) and one in the Watch app (the
  complication), each with NSExtension > NSExtensionPointIdentifier;
- bundle IDs that nest: the Watch app's and every extension's ID start with their parent app's ID and a dot, and the
  Watch app's WKCompanionAppBundleIdentifier is the iPhone app's ID (otherwise iOS will not pair them);
- no unfilled build variable such as $(PRODUCT_BUNDLE_IDENTIFIER) in any of those Info.plists;
- no private file names: no PrivateAssets catalog (D-009), no .env, no provisioning profile. It reads names only:
  art compiled into Assets.car is not seen (CI never has the git-ignored PrivateAssets, so it cannot be compiled in).
Standard library only.
"""
from __future__ import annotations

import plistlib
import re
import sys
import zipfile
from pathlib import PurePosixPath

PRIVATE = re.compile(r"(^|/)(PrivateAssets[^/]*|\.env|[^/]*\.mobileprovision)(/|$)")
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


def check_ipa(path: str) -> tuple[list[str], list[str]]:
    """(problems, summary lines)."""
    problems: list[str] = []
    summary: list[str] = []
    try:
        archive = zipfile.ZipFile(path)
    except (OSError, zipfile.BadZipFile) as error:
        return [f"not a readable .ipa (zip): {error}"], summary
    with archive:
        names = {n.rstrip("/") for n in archive.namelist()}
        for name in sorted(names):
            if PRIVATE.search(name):
                problems.append(f"private file in the .ipa: {name}")
        apps = bundles(names, "Payload", ".app")
        if len(apps) != 1:
            problems.append(f"expected exactly one Payload/*.app, found {len(apps)}: {apps}")
            return problems, summary
        app = apps[0]
        info = check_bundle(archive, names, app, "iPhone app", problems)
        phone_id = str(info.get("CFBundleIdentifier") or "") if info is not None else None
        if info is not None:
            summary.append(f"iPhone app  {app}  {phone_id}")
        for appex in check_extensions(archive, names, app, "iPhone app", problems, phone_id):
            summary.append(f"  extension {appex}")
        watches = bundles(names, f"{app}/Watch", ".app")
        if not watches:
            problems.append(f"no Watch app: nothing at {app}/Watch/*.app")
        for watch in watches:
            winfo = check_bundle(archive, names, watch, "Watch app", problems, phone_id)
            if winfo is not None and winfo.get("WKApplication") is not True:
                problems.append(f"Watch app: {watch}/Info.plist does not say WKApplication = true")
            if winfo is not None and phone_id and winfo.get("WKCompanionAppBundleIdentifier") != phone_id:
                problems.append(f"Watch app: WKCompanionAppBundleIdentifier is "
                                f"{winfo.get('WKCompanionAppBundleIdentifier')!r}, not the iPhone app's {phone_id!r}")
            if winfo is not None:
                summary.append(f"Watch app   {watch}  {winfo.get('CFBundleIdentifier')}")
            watch_id = str(winfo.get("CFBundleIdentifier") or "") if winfo is not None else None
            for appex in check_extensions(archive, names, watch, "Watch app", problems, watch_id):
                summary.append(f"  extension {appex}")
    return problems, summary


def main(argv: list[str]) -> int:
    if len(argv) != 1:
        print(__doc__, file=sys.stderr)
        return 2
    problems, summary = check_ipa(argv[0])
    for line in summary:
        print(line)
    for problem in problems:
        print(f"PROBLEM  {problem}", file=sys.stderr)
    if problems:
        print(f"{PurePosixPath(argv[0]).name}: {len(problems)} problem(s); not uploaded.", file=sys.stderr)
        return 1
    print(f"{PurePosixPath(argv[0]).name}: ok (iPhone app, Watch app, extensions, nested IDs; no private file names)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
