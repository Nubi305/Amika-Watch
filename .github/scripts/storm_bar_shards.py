#!/usr/bin/env python3
"""crash-storm: the product bar from the logs its Macs left, one folder a Mac (stability.yml, job product-bar-verdict).

    storm_bar_shards.py --logs DIR --seed 27800 --shards JSON [--control]

JSON is storm_plan.py's `shards`; a Mac's folder is DIR/storm-bar-<seed>-<shard>, with product-bar.log, bar.log, voice.log,
watch.log, download.log and machine.log as far as it ran them, and `crashes` and `watch-crashes` (crash_reports.py --count).
A Mac that left nothing is said in each of its cases (NOT-MEASURED: its Mac left no log), never read as clean; so is a
crash count that could not be read. Prints the app commit (STORM-APP), storm_bar.py's lines and its exit code.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import storm_bar  # noqa: E402
import storm_plan  # noqa: E402

LOGS = {"setup": "bar", "crisis": "bar", "voice": "voice", "watch": "watch", "download": "download"}
NAMES = {"setup": ("setup",), "crisis": ("crisis", "coldcrisis"), "voice": ("voice",), "watch": ("watch", "watchcrisis"), "download": ("download",)}
JOURNEYS = {"texting": ("texting", "background", "stop-and-new-message"), "crisis": ("crisis", storm_bar.COLD)}
NO_LOG = "its Mac left no log"


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--logs", type=Path, required=True)
    ap.add_argument("--seed", required=True)
    ap.add_argument("--shards", required=True)
    ap.add_argument("--control", action="store_true")
    a = ap.parse_args(argv)
    shards = [s for s in json.loads(a.shards) if str(s["seed"]) == a.seed]
    if not shards:
        print(f"BAR no shard has the seed {a.seed}")
        return 1
    if all(s["parts"].strip(",") == storm_plan.ARMS for s in shards):
        found = [line for s in shards for line in storm_bar.read(str(a.logs / f"storm-bar-{a.seed}-{s['shard']}" / "cold-arms.log")).splitlines()
                 if line.startswith("STORM-COLDARM")]
        print("\n".join(found or [f"STORM-COLDARM NOT-MEASURED: {NO_LOG}"]))
        print("BAR no row was asked for: the cold arms are a measurement, neither pass nor fail")
        return 0 if found else 1
    texts = {"bar": "", "voice": "", "watch": "", "download": ""}
    realpath: list[str] = []
    speeds: list[str] = []
    macs: dict[str, list] = {}
    crashes = watch_crashes = asked = 0
    parts: list[str] = []
    apps: set[str] = set()
    unread: list[str] = []
    for shard in shards:
        folder = a.logs / f"storm-bar-{a.seed}-{shard['shard']}"
        mine = shard["parts"].strip(",").split(",")
        parts += mine
        there = (folder / "crashes").exists()
        for kind in ("crashes", "watch-crashes"):
            count = storm_bar.read(str(folder / kind)).strip()
            if not there:
                continue
            if not count.isdigit():
                unread.append(f"{shard['shard']} ({kind})")
            elif kind == "crashes":
                crashes += int(count)
            else:
                watch_crashes += int(count)
        apps |= set(re.findall(r"[0-9a-f]{40}", storm_bar.read(str(folder / "app"))))
        if there:
            mac = storm_bar.machine(storm_bar.read(str(folder / "machine.log")))
            print(f"STORM-MAC {shard['shard']} seed={a.seed}: " + (storm_bar.slow_mac(mac) or
                  f"{mac[0] / storm_bar.REFERENCE_MS:.1f} times build 51's Mac's time; {mac[1]}"))
            for said in storm_bar.speeds(storm_bar.read(str(folder / "machine.log"))):
                print(f"STORM-MAC {shard['shard']} seed={a.seed} measured {said}")
            for part in mine:
                # The crisis row is the iPhone's lines and the Watch's: both Macs count.
                for journey in JOURNEYS.get(part, (part,)) + (("crisis",) if part == "watch" else ()):
                    macs.setdefault(journey, []).append(mac)
        if "texting" in mine:
            asked += shard["last"] - shard["first"] + 1
            log = storm_bar.read(str(folder / "product-bar.log"))
            realpath.append(log or f"STORM-STOPPED {shard['shard']} turn {shard['first']}: {NO_LOG}\n")
            speeds.append(storm_bar.read(str(folder / "machine.log")))
        for log in dict.fromkeys(LOGS[p] for p in mine if p in LOGS):
            texts[log] += storm_bar.read(str(folder / f"{log}.log")) + "\n"
        if not there:
            print(f"STORM-SHARD {shard['shard']} seed={a.seed}: {NO_LOG}")
            for part in mine:
                for name in NAMES.get(part, ()):
                    texts[LOGS[part]] += f"STORM-STOPPED {name}: {NO_LOG}\n"
    for app in sorted(apps):
        print(f"STORM-APP {app} harness logs of {len(shards)} Mac(s)")
    if len(apps) > 1:
        print("BAR the Macs tested different app commits")
        return 1
    if unread:
        print(f"BAR the crash reports could not be read: {', '.join(unread)}")
        return 1
    if "crisis" in parts and "watch" not in parts:
        texts["watch"] += "STORM-STOPPED watchcrisis: not asked in this run\n"
    only = "" if set(parts) >= {"texting", *LOGS} else ",".join(j for p in parts for j in JOURNEYS.get(p, (p,)))
    return storm_bar.report(realpath, texts["bar"], crashes, asked or 50, a.seed, texts["download"], texts["voice"], texts["watch"],
                            watch_crashes, speeds, only, control=a.control, macs=macs, app=next(iter(apps), ""))


if __name__ == "__main__":
    sys.exit(main())
