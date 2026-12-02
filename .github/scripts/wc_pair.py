"""Pairs an iPhone and a Watch simulator for the WatchConnectivity check: prints "<iphone udid> <watch udid>".

Uses an existing active pair from the newest runtimes if there is one; otherwise creates a new Watch simulator of
the newest watchOS runtime and pairs it with the newest iPhone (a Watch can be in only one pair).
Tested by amika-watch-bridge/tests/test_wc_pair.py (simctl faked).
"""
import json
import re
import subprocess
import sys


def simctl(*args):
    return subprocess.check_output(["xcrun", "simctl", *args], text=True)


def activate(pair_id, pair=None, run=subprocess.run):
    """pair_activate, unless the pair is already active (simctl then fails with code 37, "already active").

    GitHub's macos-26 image ships with active pairs, so this is the usual case on CI.
    """
    if pair and "(active" in pair.get("state", ""):
        return
    result = run(["xcrun", "simctl", "pair_activate", pair_id], text=True, capture_output=True)
    if result.returncode != 0 and "already active" not in (result.stderr or "") + (result.stdout or ""):
        sys.exit(f"pair_activate {pair_id} failed: {(result.stderr or '').strip()}")


def version(runtime, platform):
    m = re.search(rf"{platform}-(\d+)-(\d+)", runtime)
    return (int(m.group(1)), int(m.group(2))) if m else (-1, -1)


def main(simctl=simctl, run=subprocess.run, out=sys.stdout, err=sys.stderr):
    devices = json.loads(simctl("list", "devices", "available", "-j"))["devices"]
    by_udid = {d["udid"]: (rt, d) for rt, ds in devices.items() for d in ds}
    newest_ios = max((r for r in devices if ".iOS-" in r and devices[r]), key=lambda r: version(r, "iOS"))
    newest_watch = max((r for r in devices if ".watchOS-" in r and devices[r]), key=lambda r: version(r, "watchOS"))

    pairs = json.loads(simctl("list", "pairs", "-j"))["pairs"]
    for pair_id, pair in pairs.items():
        phone, watch = pair["phone"]["udid"], pair["watch"]["udid"]
        if by_udid.get(phone, (None,))[0] == newest_ios and by_udid.get(watch, (None,))[0] == newest_watch:
            activate(pair_id, pair, run)
            print(phone, watch, file=out)
            print(f"existing pair {pair_id}: {pair['phone']['name']} + {pair['watch']['name']}", file=err)
            return phone, watch

    iphone = next(d for d in devices[newest_ios] if "iPhone" in d["name"])
    template = devices[newest_watch][0]
    watch = simctl("create", "Amika Lab Watch", template["deviceTypeIdentifier"], newest_watch).strip()
    pair_id = simctl("pair", watch, iphone["udid"]).strip()
    activate(pair_id, None, run)
    print(iphone["udid"], watch, file=out)
    print(f"new pair {pair_id}: {iphone['name']} + {template['name']} on {newest_watch}", file=err)
    return iphone["udid"], watch


if __name__ == "__main__":
    main()
