"""Prints the UDID of an available simulator from the newest runtime of a platform: pick_simulator.py iOS iPhone
NAME may list alternatives in priority order, "40mm|41mm|42mm|Watch". The newest runtime always wins; within it,
the first alternative that matches. An older runtime is used only when the newest has no matching device."""
import json
import re
import subprocess
import sys


def version(platform, runtime):
    match = re.search(rf"{platform}-(\d+)-(\d+)", runtime)
    return (int(match.group(1)), int(match.group(2))) if match else (-1, -1)


def pick(devices, platform, name_parts):
    """(device, runtime) from `simctl list devices available -j`'s "devices" map, or None."""
    runtimes = sorted((r for r in devices if f".{platform}-" in r), key=lambda r: version(platform, r), reverse=True)
    for runtime in runtimes:
        for name_part in name_parts:
            for device in devices[runtime]:
                if name_part in device["name"]:
                    return device, runtime
    return None


def main(argv):
    platform, name_parts = argv[1], argv[2].split("|")
    devices = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"]))["devices"]
    found = pick(devices, platform, name_parts)
    if not found:
        sys.exit(f"no {'/'.join(name_parts)} simulator for {platform}")
    device, runtime = found
    print(device["udid"])
    print(f"{device['name']} on {runtime}", file=sys.stderr)


if __name__ == "__main__":
    main(sys.argv)
