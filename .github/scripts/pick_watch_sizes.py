"""Prints "<udid> <udid>": the smallest Apple Watch and an Ultra from the newest watchOS runtime (pet screenshots, spec 19.5)."""
import json
import re
import subprocess
import sys

devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]


def version(runtime):
    match = re.search(r"watchOS-(\d+)-(\d+)", runtime)
    return (int(match.group(1)), int(match.group(2))) if match else (-1, -1)


def mm(name):
    match = re.search(r"(\d+)\s*mm", name)
    return int(match.group(1)) if match else 999


for runtime in sorted((r for r in devices if ".watchOS-" in r), key=version, reverse=True):
    watches = devices[runtime]
    if not watches:
        continue
    smallest = min(watches, key=lambda d: mm(d["name"]))
    ultra = next((d for d in watches if "Ultra" in d["name"]), None)
    picks = [smallest] + ([ultra] if ultra and ultra is not smallest else [])
    for d in picks:
        print(f"{d['name']} on {runtime}", file=sys.stderr)
    print(" ".join(d["udid"] for d in picks))
    sys.exit(0)
sys.exit("no watchOS simulator")
