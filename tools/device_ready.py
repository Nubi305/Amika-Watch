#!/usr/bin/env python3
"""Reads what `xcrun devicectl` said about the iPhone and its Watch and prints one plain verdict: whether this Mac's
Xcode has developer services for the iPhone's iOS (way 1, Xcode installs directly) or not (way 1b or 3,
docs/INSTALL.md). Used by resideload.sh and setup-mac.sh --check. Standard library only; it never raises on odd input.

    device_ready.py --xcode 26.3 --devices list.json [--device UDID]
                    [--ddi-services ddi.json --ddi-status N --ddi-stderr ddi.txt]
                    [--preferred-ddi preferred.json --preferred-text preferred.txt]

Output, one item per line, tab-separated:
    iphone  <udid>  <model>  <iOS version or ->
    watch   <udid>  <model>  <watchOS version or ->
    verdict <works|no-services|unknown>  <one plain sentence>
The devicectl JSON shapes are read defensively: none of this was run against the user's devices (not measured).
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

# What devicectl and Xcode print when this Xcode cannot give the device developer services (its developer disk image,
# DDI). Strings as Apple's forums show them: threads 812754 (Jan 2026, Xcode 26.2) and 847600 (Sep 2026, Xcode 26.2).
NO_SERVICES = re.compile(
    r"No usable DDI found for the iOS platform|No DDI was found for the iOS platform|"
    r"Failed to find a DDI|Unable to find a valid DDI|Unable to find a developer disk image|"
    r"developer disk image could not be mounted|connected \(no DDI\)|\b120(?:40|07)\b|ddi_unsupported",
    re.IGNORECASE)


def table(value):
    return value if isinstance(value, dict) else {}


def load(path: str | None):
    if not path:
        return None
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def text_of(value) -> str:
    """All strings inside a JSON value, joined: error messages sit at different depths in devicectl's output."""
    if isinstance(value, str):
        return value
    if isinstance(value, dict):
        return " ".join(f"{k} {text_of(v)}" for k, v in value.items())
    if isinstance(value, list):
        return " ".join(text_of(v) for v in value)
    return str(value) if value is not None else ""


def devices(data) -> list[dict]:
    items = table(table(data).get("result")).get("devices")
    out = []
    for d in items if isinstance(items, list) else []:
        hw, props, conn = (table(table(d).get(k)) for k in ("hardwareProperties", "deviceProperties", "connectionProperties"))
        platform = hw.get("platform")
        if platform == "watchOS":
            kind = "watch"
        elif platform == "iOS" and hw.get("deviceType", "iPhone") == "iPhone":
            kind = "iphone"
        else:
            continue
        out.append({"kind": kind, "udid": str(hw.get("udid") or table(d).get("identifier") or ""),
                    "model": str(hw.get("marketingName") or ("Apple Watch" if kind == "watch" else "iPhone")),
                    "version": str(props.get("osVersionNumber") or "-"),
                    "paired": conn.get("pairingState", "paired") == "paired",
                    "unsupported": conn.get("pairingState") == "unsupported",
                    "ddi": props.get("ddiServicesAvailable") if isinstance(props.get("ddiServicesAvailable"), bool) else None})
    return out


def ios_ddi_usable(preferred) -> bool | None:
    """`devicectl list preferredDDI --json-output`: is the Mac's iOS disk image usable? None when not said. Its JSON
    shape was not found in any source: the field names are those its Terminal text shows (ddiMetadata, platform,
    isUsable, contentIsCompatible; forums thread 812754, Jan 2026), searched for at any depth."""
    verdicts = []

    def walk(value):
        if isinstance(value, dict):
            if str(value.get("platform", "")).lower() == "ios":
                for key in ("isUsable", "contentIsCompatible"):
                    if isinstance(value.get(key), bool):
                        verdicts.append(value[key])
            for v in value.values():
                walk(v)
        elif isinstance(value, list):
            for v in value:
                walk(v)

    walk(preferred)
    return all(verdicts) if verdicts else None


def verdict(xcode: str, phone: dict | None, services, status: int | None, said: str, preferred) -> tuple[str, str]:
    """said: everything devicectl printed (preferredDDI's and ddiServices' Terminal text)."""
    xcode_text = f"Xcode {xcode or '(version not read)'}"
    if phone is None:
        return "unknown", "no iPhone seen: connect it by cable, unlock it and tap Trust, then run this again"
    where = f"{xcode_text}, iPhone on iOS {phone['version']}"
    if phone.get("unsupported"):  # devicectl's pairingState when this Xcode cannot serve the iPhone's iOS
        return "no-services", f"this Xcode has no developer services for this iOS ({where}; Xcode lists it as unsupported)"
    if NO_SERVICES.search(f"{said} {text_of(services)}") or ios_ddi_usable(preferred) is False \
            or phone.get("ddi") is False:
        return "no-services", f"this Xcode has no developer services for this iOS ({where})"
    if status == 0 or phone.get("ddi") is True:
        return "works", f"way 1 should work ({where}: devicectl reads its developer services)"
    if ios_ddi_usable(preferred) is True and status is None:
        return "works", f"way 1 should work ({where}: this Xcode has a usable iOS disk image)"
    return "unknown", f"not read whether this Xcode has developer services for this iOS ({where}): try way 1"


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--xcode", default="")
    parser.add_argument("--devices", required=True)
    parser.add_argument("--device", default="")
    parser.add_argument("--ddi-services")
    parser.add_argument("--ddi-status", type=int)
    parser.add_argument("--ddi-stderr")
    parser.add_argument("--preferred-ddi")
    parser.add_argument("--preferred-text")
    args = parser.parse_args(argv)
    found = devices(load(args.devices))
    phones = [d for d in found if d["kind"] == "iphone" and (not args.device or d["udid"] == args.device)]
    phone = phones[0] if len(phones) == 1 else None
    for d in phones:
        print(f"iphone\t{d['udid']}\t{d['model']}\t{d['version']}")
    for d in found:
        if d["kind"] == "watch":
            print(f"watch\t{d['udid']}\t{d['model']}\t{d['version']}")
    said = ""
    for path in (args.ddi_stderr, args.preferred_text):
        try:
            said += Path(path).read_text(encoding="utf-8", errors="replace") + "\n" if path else ""
        except OSError:
            pass
    if len(phones) > 1:
        kind, line = "unknown", "more than one iPhone: name one with AMIKA_DEVICE_ID"
    else:
        kind, line = verdict(args.xcode, phone, load(args.ddi_services), args.ddi_status, said, load(args.preferred_ddi))
    print(f"verdict\t{kind}\t{line}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
