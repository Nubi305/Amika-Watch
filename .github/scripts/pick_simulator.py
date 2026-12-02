"""Prints the UDID of an available simulator from the newest runtime of a platform: pick_simulator.py iOS iPhone"""
import json
import re
import subprocess
import sys

platform, name_part = sys.argv[1], sys.argv[2]
devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]


def version(runtime):
    match = re.search(rf"{platform}-(\d+)-(\d+)", runtime)
    return (int(match.group(1)), int(match.group(2))) if match else (-1, -1)


for runtime in sorted((r for r in devices if f".{platform}-" in r), key=version, reverse=True):
    for device in devices[runtime]:
        if name_part in device["name"]:
            print(device["udid"])
            print(f"{device['name']} on {runtime}", file=sys.stderr)
            sys.exit(0)
sys.exit(f"no {name_part} simulator for {platform}")
