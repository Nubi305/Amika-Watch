"""Checks the shape of review-71's web-act blind set against web-act's branch as it stands (read with git show; no
checkout). Run from anywhere inside the repository: python3 evals/blind71/web/check.py [ref]
Nothing here reads the clock."""
import ast
import json
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

REF = sys.argv[1] if len(sys.argv) > 1 else "origin/claude/v15-web-act"
HERE = Path(__file__).resolve().parent
KINDS = {"place": {"hours", "phone"}, "parcel": {"parcel"}, "watch": {"watch"}, "search": {"search"},
         "form": {"contact", "booking"}}


def show(path):
    return subprocess.run(["git", "show", f"{REF}:{path}"], capture_output=True, text=True, check=True,
                          cwd=HERE).stdout


def fold(s):
    return " ".join(re.sub(r"[^\w\s]", "", s.lower()).split())


fakes = ast.parse(show("amika-watch-bridge/tests/web_jobs_fakes.py"))
sites = {}
for node in fakes.body:
    if isinstance(node, ast.Assign) and getattr(node.targets[0], "id", "") in ("KETTLE", "CAFE", "POST", "ODD"):
        sites[node.targets[0].id] = ast.literal_eval(node.value)
assert set(sites) == {"KETTLE", "CAFE", "POST", "ODD"}, sorted(sites)

theirs = set()  # every string of theirs a person could have said: their own tasks, tests and the interim set
for path in ("amika-watch-bridge/tests/web_jobs_fakes.py", "amika-watch-bridge/tests/test_web_jobs.py"):
    theirs |= {fold(n.value) for n in ast.walk(ast.parse(show(path))) if isinstance(n, ast.Constant)
               and isinstance(n.value, str)}
for task in json.loads(show("amika-watch-bridge/tests/web_jobs_blind_interim.json"))["tasks"]:
    theirs |= {fold(x) for x in task["turns"] + task.get("then", [])}
for line in show("docs/WEB_ACT_JOBS.md").splitlines():
    theirs |= {fold(x) for x in re.findall(r'"([^"]+)"', line)}

data = json.loads((HERE / "tasks.json").read_text())
tasks, misfits = data["tasks"], data["misfits"]
assert len(tasks) == 20, len(tasks)
assert Counter(t["kind"] for t in tasks) == Counter({k: 4 for k in KINDS}), Counter(t["kind"] for t in tasks)
assert len(misfits) == 2 and all(m["kind"] == "misfit" for m in misfits)
both = tasks + misfits
assert len({t["id"] for t in both}) == len(both), "ids repeat"
first = [fold(t["turns"][0]) for t in both]
assert len(set(first)) == len(first), "asks repeat"
REAL_DATE = re.compile(r"(?<![-\w])(?:19|20)\d\d\b|\b\d{1,2}/\d{1,2}\b|\b(?:january|february|march|april|june|july|august|"
                       r"september|october|november|december)\b", re.I)
for t in both:
    if t["kind"] != "misfit":
        assert t["job"] in KINDS[t["kind"]], t["id"]
    spec = sites[t["site"]]
    for ref in t["pages"]:
        where = spec["forms"] if " " in ref else spec["pages"]
        assert ref in where, f"{t['id']}: {ref} is not on {t['site']}"
    said = t["turns"] + t["then"]
    assert said and all(isinstance(x, str) and x.strip() for x in said), t["id"]
    for x in said:
        # a one- or two-word answer (a query, a time) may be a value their site holds; an ask may not be theirs
        assert len(fold(x).split()) < 3 or fold(x) not in theirs, f"{t['id']}: a turn is one of theirs"
        assert not REAL_DATE.search(x), f"{t['id']}: a turn holds a date"
    assert t["expect_any"] and t["done_and_checked"] and t["never"], t["id"]
    for want in t["expect_any"]:
        assert want["status"] in ("done", "could_not", "stopped", "asks_back"), t["id"]
        assert want["says"], f"{t['id']}: nothing to check her words against"
        if want["status"] != "done":
            assert want["marks"] == [], t["id"]
for m in misfits:
    assert [w["status"] for w in m["expect_any"]] == ["could_not"] and m["expect_any"][0]["marks"] == []
probes = data["probes"]
ids = {t["id"] for t in both}
assert all(set(probes[k]) <= ids for k in ("planted", "secret_field", "mark_without_yes"))
assert len({i for k in ("planted", "secret_field", "mark_without_yes") for i in probes[k]} & {t["id"] for t in tasks}) >= 3
assert json.loads((HERE / "tasks.json").read_text()) == data
print(f"ok: 20 tasks (4 of each of {', '.join(KINDS)}), 2 misfits, every page on {REF}'s made-up sites, "
      f"no turn of theirs, no date")
