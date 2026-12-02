"""Prints the UDID of an available simulator from the newest runtime of a platform: pick_simulator.py iOS iPhone
NAME may list alternatives in priority order, "40mm|41mm|42mm|Watch": the first that matches any runtime wins."""
import json
import re
import subprocess
import sys

platform, name_parts = sys.argv[1], sys.argv[2].split("|")
devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]


def version(runtime):
    match = re.search(rf"{platform}-(\d+)-(\d+)", runtime)
    return (int(match.group(1)), int(match.group(2))) if match else (-1, -1)


runtimes = sorted((r for r in devices if f".{platform}-" in r), key=version, reverse=True)
for name_part in name_parts:
    for runtime in runtimes:
        for device in devices[runtime]:
            if name_part in device["name"]:
                print(device["udid"])
                print(f"{device['name']} on {runtime}", file=sys.stderr)
                sys.exit(0)
sys.exit(f"no {'/'.join(name_parts)} simulator for {platform}")
