#!/usr/bin/env python3
"""crash-storm: what a Stability run (.github/workflows/stability.yml) runs, on which app commit, with which seed.

- schedule (nightly): every job, on the commit the run is for, seed = the run's number.
- workflow_dispatch: the inputs `jobs` (comma list or "all"), `app_ref` (empty: the run's own commit), `seed`.
- push of docs/stability/REQUEST.md: its last line that starts with "run:", e.g.
      run: real-path app: 0123abcd seed: 27800
  `app:` and `seed:` are optional; `seeds: 1` runs the product bar on that one seed (default three).
- `product-bar` is split over BAR_SHARDS, one Mac each. Parts of it can be asked for by name (PARTS), e.g.
      run: crisis,texting app: 0123abcd seed: 27800
  (or alone `run: cold-arms`, a measurement and no row of the bar: storm_cold_arms.sh)
  and run together on ONE Mac, one seed; "all" and `product-bar` already hold them.

The harness (the Storm tests and scripts) always comes from the run's own commit; `app_ref` names the app code it is
laid over, so the same harness runs on the lead before a fix and on the fix's commit after it.

Writes `jobs`, `app_ref`, `seed`, `shards` (the bar's Macs) and `seeds` (its seeds), the last two as JSON, to $GITHUB_OUTPUT (stdout when unset) and prints one STORM-PLAN line.
"""
from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
JOBS = ("sanitizers", "core-sanitizers", "real-path", "product-bar", "release-screens", "monkey", "watch-monkey", "lifecycle",
        "soak")
# Only the Release build, iPhone and Watch, with its UI tests: whether new Swift compiles, and products a later run of the
# same code can use (storm_products.py). Never part of "all", which builds anyway.
BUILD_ONLY = "release-build"
# The bar's cases, in the order one Mac runs them: a crisis line changes how she answers after it, so it comes late.
PARTS = ("texting", "setup", "voice", "crisis", "watch", "download")
# The cold crisis case without her mind and with it, on one Mac: a measurement, asked for by name alone, never in "all".
ARMS = "cold-arms"
TURNS = 50
# The whole bar over five Macs at once. Longest first: a runner that comes free late takes a short one. Texting is two
# halves (a turn replays from its seed and number alone, StormRandom); 50 turns in one app session are the soak's.
BAR_SHARDS = (
    {"shard": "texting-1", "parts": ",texting,", "first": 1, "last": 25},
    {"shard": "texting-2", "parts": ",texting,", "first": 26, "last": TURNS},
    {"shard": "watch", "parts": ",watch,"},
    {"shard": "first-run", "parts": ",setup,voice,crisis,"},
    {"shard": "download", "parts": ",download,"},
)
REF = re.compile(r"^[A-Za-z0-9._/-]{1,200}$")


def parse_jobs(text: str) -> list[str]:
    words = [w.strip() for w in text.replace(" ", ",").split(",") if w.strip()]
    if not words or "all" in words:
        return list(JOBS)
    if ARMS in words:
        if words != [ARMS]:
            raise ValueError(f"{ARMS} is asked for alone")
        return [ARMS]
    unknown = [w for w in words if w not in JOBS + PARTS + (BUILD_ONLY,)]
    if unknown:
        raise ValueError(f"unknown job(s): {', '.join(unknown)} (known: {', '.join(JOBS + PARTS + (BUILD_ONLY,))})")
    parts = [] if "product-bar" in words else [j for j in PARTS if j in words]
    return [j for j in JOBS if j in words] + parts + ([BUILD_ONLY] if BUILD_ONLY in words else [])


def bar_shards(jobs: list[str], seeds: list[int]) -> list[dict]:
    """One entry per Mac of the bar: its name, the cases it runs, its turns and its seed. Empty: no bar asked."""
    parts = [p for p in PARTS + (ARMS,) if p in jobs]
    if "product-bar" in jobs:
        shards = list(BAR_SHARDS)
    elif parts:
        shards = [{"shard": "-".join(parts), "parts": "," + ",".join(parts) + ",", "first": 1, "last": TURNS}]
    else:
        return []
    return [{"first": 0, "last": 0, **s, "seed": seed} for seed in seeds for s in shards]


def from_request(text: str) -> dict[str, str]:
    lines = [line.strip() for line in text.splitlines() if line.strip().startswith("run:")]
    if not lines:
        raise ValueError("no line starting with 'run:' in the request")
    fields = dict(re.findall(r"(run|app|seeds|seed):\s*(\S+)", lines[-1]))
    return {"jobs": fields.get("run", ""), "app_ref": fields.get("app", ""), "seed": fields.get("seed", ""),
            "seeds": fields.get("seeds", "")}


def plan(event: str, env: dict[str, str], request: str = "") -> dict[str, str]:
    sha = env.get("GITHUB_SHA", "")
    if event == "workflow_dispatch":
        asked = {"jobs": env.get("INPUT_JOBS", "all"), "app_ref": env.get("INPUT_APP_REF", ""),
                 "seed": env.get("INPUT_SEED", "")}
    elif event == "push":
        asked = from_request(request)
    else:
        asked = {"jobs": "all", "app_ref": "", "seed": ""}
    app_ref = asked["app_ref"] or sha
    if not REF.match(app_ref) or app_ref.startswith("-"):
        raise ValueError("app_ref must be a commit or branch name")
    seed = asked["seed"] or env.get("GITHUB_RUN_NUMBER", "1")
    if not seed.isdigit():
        raise ValueError("seed must be a whole number")
    jobs = parse_jobs(asked["jobs"])
    seeds = asked.get("seeds") or ("3" if "product-bar" in jobs else "1")
    if seeds not in ("1", "2", "3"):
        raise ValueError("seeds must be 1, 2 or 3")
    bar_seeds = [int(seed) + n for n in range(int(seeds))]
    shards = bar_shards(jobs, bar_seeds)
    return {"jobs": "," + ",".join(jobs) + ",", "app_ref": app_ref, "seed": seed, "shards": json.dumps(shards),
            "seeds": json.dumps(bar_seeds if shards else [])}


def main() -> int:
    env = dict(os.environ)
    event = env.get("GITHUB_EVENT_NAME", "schedule")
    request_file = ROOT / "docs" / "stability" / "REQUEST.md"
    request = request_file.read_text() if event == "push" and request_file.exists() else ""
    try:
        result = plan(event, env, request)
    except ValueError as error:
        print(f"STORM-PLAN error: {error}")
        return 1
    out = env.get("GITHUB_OUTPUT")
    text = "".join(f"{k}={v}\n" for k, v in result.items())
    if out:
        with open(out, "a") as f:
            f.write(text)
    else:
        sys.stdout.write(text)
    print(f"STORM-PLAN jobs={result['jobs'].strip(',')} app={result['app_ref']} seed={result['seed']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
