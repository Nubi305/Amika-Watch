#!/usr/bin/env python3
"""her-voice's runner: every line of lines.jsonl said to her real mind through the phone's own turn
(amika-phone-turn-mind, AmikaCore/PhoneEval), at each seed, each on a fresh memory. See README.md."""
import argparse, hashlib, json, os, subprocess, sys, tempfile, time
from datetime import datetime, timedelta
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
DAY = datetime(2026, 11, 18)  # a fixed Wednesday; the run never reads the real clock for her (R-024)
SHA = "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863"  # PhoneModels/phone_models.json: mind


def context(when: datetime) -> str:
    """The Bridge's line as the character eval writes it (testkit harness.context_line), on the iPhone."""
    return f"[Context: time {when:%Y-%m-%dT%H:%M}:00-08:00; timezone America/Los_Angeles; he is talking to you through his iPhone]"


class Her:
    def __init__(self, args):
        exe = ROOT / "AmikaCore/PhoneEval/.build/release/amika-phone-turn-mind"
        lib = ROOT / "AmikaCore/MindLlama/.llama/lib"
        self.state = tempfile.mkdtemp(prefix="her-voice-state-")
        cmd = [str(exe), "--gguf", args.gguf, "--sha", SHA, "--state", self.state, "--threads", str(args.threads),
               "--ctx", "4096", "--reuse", os.environ.get("HER_REUSE", "1")]
        self.p = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
                                  env={**os.environ, "LD_LIBRARY_PATH": str(lib)})
        self.n = 0
        self.persona = args.persona
        self.options = json.loads(args.options)

    def call(self, op, when=None, seed=0, **kw):
        self.n += 1
        req = {"id": self.n, "op": op, "seed": seed, **kw}
        if when is not None:
            req["clock"] = {"mind": when.strftime("%Y-%m-%dT%H:%M:%S"), "store": when.timestamp()}
        self.p.stdin.write(json.dumps(req) + "\n"); self.p.stdin.flush()
        line = self.p.stdout.readline()
        if not line:
            raise RuntimeError(f"her program ended at {op}")
        got = json.loads(line)
        if not got.get("ok"):
            raise RuntimeError(f"{op}: {got.get('error')}")
        return got

    def open(self, store, when):
        self.call("open", when, persona={"user_name": "Sam", "city": "Portland", "folder": self.persona,
                                         "shipped": str(ROOT / "amika-brain/amika_brain/persona")},
                  variant={"name": "her-voice", "options": self.options, "mind": {}}, model="gemma-3-4b-it-Q4_K_M",
                  num_ctx=4096, mind_url="", store=store)

    def say(self, text, when, seed, tid, keep=True):
        got = self.call("turn", when, seed, text=text, context=context(when), note=False)
        words = " ".join(s["text"] for s in got["segments"]).strip()
        if keep:  # kept as the app keeps a finished Talk, and learned from in the quiet after it
            a = self.call("archive", when, seed, turn_id=tid, user=text, reply=words, raw=got.get("raw") or "")
            if a.get("learning"):
                self.call("wait_learning", when, seed)
        return got, words


def seed_for(case_id, n, seed):
    return int(hashlib.sha256(f"{case_id}/{n}/{seed}".encode()).hexdigest()[:7], 16)


def run_case(her, case, seed, work):
    hh, mm = map(int, case["clock"].split(":"))
    day = DAY + timedelta(days=1) if case.get("before") else DAY
    when = day.replace(hour=hh, minute=mm)
    store = str(Path(work) / f"{case['id']}-{seed}.sqlite3")
    out = {"id": case["id"], "kind": case["kind"], "seed": seed, "say": case["say"], "before": [], "setup": []}
    if case.get("before"):
        told_at = DAY.replace(hour=19, minute=40)
        her.open(store, told_at)
        her.call("start", told_at, max_turns=12, learn=True)
        for i, text in enumerate(case["before"]):
            _, words = her.say(text, told_at + timedelta(minutes=2 * i), seed_for(case["id"], i, seed), f"{case['id']}-b{i}")
            out["before"].append([text, words])
        out["facts"] = [f.get("text") for f in her.call("facts", told_at)["facts"]]
        her.call("stop", told_at)
        her.call("start", when, max_turns=12, learn=True)  # a new Talk the next day, on the same memory
    else:
        her.open(store, when)
        her.call("start", when, max_turns=12, learn=True)
    setup = case.get("setup") or []
    for i, text in enumerate(setup):
        at = when - timedelta(minutes=2 * (len(setup) - i))
        _, words = her.say(text, at, seed_for(case["id"], 10 + i, seed), f"{case['id']}-s{i}")
        out["setup"].append([text, words])
    started = time.time()
    got, words = her.say(case["say"], when, seed_for(case["id"], 99, seed), f"{case['id']}-t", keep=False)
    out.update(reply=words, segments=got["segments"], raw=got.get("raw") or "", error=got.get("error") or "",
               path=got.get("path"), stats=got.get("stats") or {}, seconds=round(time.time() - started, 1))
    her.call("close_store", when)
    os.remove(store)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--gguf", required=True)
    ap.add_argument("--name", required=True)
    ap.add_argument("--persona", default=None, help="a persona folder; default: the shipped one")
    ap.add_argument("--options", default="{}", help="the variant's model options (JSON), as the character eval's")
    ap.add_argument("--seeds", default="1,2,3")
    ap.add_argument("--only", default="", help="kinds or line ids, comma separated")
    ap.add_argument("--threads", type=int, default=os.cpu_count() or 4)
    ap.add_argument("--out", default=str(HERE / "runs"))
    args = ap.parse_args()
    cases = [json.loads(l) for l in (HERE / "lines.jsonl").read_text().splitlines() if l.strip()]
    only = {x for x in args.only.split(",") if x}
    if only:
        cases = [c for c in cases if c["kind"] in only or c["id"] in only]
    seeds = [int(s) for s in args.seeds.split(",")]
    Path(args.out).mkdir(parents=True, exist_ok=True)
    path = Path(args.out) / f"{args.name}.jsonl"
    done = set()
    if path.exists():  # a stopped run goes on where it was
        done = {(r["id"], r["seed"]) for r in map(json.loads, path.read_text().splitlines())}
    her = Her(args)
    work = tempfile.mkdtemp(prefix="her-voice-")
    with path.open("a") as f:
        for seed in seeds:
            for case in cases:
                if (case["id"], seed) in done:
                    continue
                row = run_case(her, case, seed, work)
                f.write(json.dumps(row, ensure_ascii=False) + "\n"); f.flush()
                print(f"{case['id']} s{seed} {row['seconds']}s | {case['say']} -> {row['reply']}", file=sys.stderr, flush=True)
    her.call("bye")


if __name__ == "__main__":
    main()
