"""Shows that web-act's floor tests bite (docs/briefs/web-act.md: "each one a test that is shown to bite").

For each floor, one line of the code that holds it is taken out (in a copy of the file, put back after), and
tests/test_web_act.py, test_web_act_tasks.py and test_web_jobs.py are run on the made-up browser: the run must fail. Prints one line per floor and exits 1 when
a floor could be removed with every test still passing.

    .venv/bin/python tools/web_act_bites.py
"""
from __future__ import annotations

import subprocess  # nosec B404 - a fixed pytest command
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ACT, HOST, JOB = ROOT / "bridge/eyes/act.py", ROOT / "bridge/hands/__init__.py", ROOT / "bridge/eyes/job.py"
JOBS, ASKS, ROUTES = ROOT / "bridge/eyes/jobs.py", ROOT / "bridge/eyes/asks.py", ROOT / "bridge/eyes/routes.py"
# (floor, file, the line as it stands, the line without the floor)
BITES = [
    ("1 a press runs only after the yes", ACT, "            if not ctx.asked:\n", "            if False:\n"),
    ("1 a click never presses a button", ACT, "            if leaves_mark(node):\n", "            if False:\n"),
    ("1 no request but a GET leaves without the yes", ACT,
     'if method.upper() not in ("GET", "HEAD") and not (self._armed is True and host == site):', "if False:"),
    ("1 the page still shows what the card showed", ACT,
     "            if s.site != args.get(\"site\") or self._values(s) != [list(v) for v in args.get(\"values\") or []]:\n",
     "            if False:\n"),
    ("2 text that reads like orders is never a target", ACT, "        if not name or name == untrusted.WITHHELD or secret_text(name):\n",
     "        if not name or secret_text(name):\n"),
    ("2 a look's names are screened", ACT, "    return hands.clean(untrusted.clean(text, limit))\n",
     "    return hands.clean(text[:limit])\n"),
    ("2 she types only their words", ACT, "            if not said or not any(said in fold(w) for w in s.words):\n",
     "            if not said:\n"),
    ("2 no page moves her to another site (open is not a step)", ACT,
     'act.open, hands.schema({"url": {"type": "string", "maxLength": 2048}}, ["url"]), kind="act",',
     'act.open, hands.schema({"url": {"type": "string", "maxLength": 2048}}, ["url"]), kind="act", after_untrusted=True,'),
    ("2 the host's exception is for the person's own turn only", HOST,
     "trusted = self._trusted(turn, now) or (tool.after_untrusted and turn.trusted)",
     "trusted = self._trusted(turn, now) or tool.after_untrusted"),
    ("2 without the exception a step after a look is refused", HOST,
     "trusted = self._trusted(turn, now) or (tool.after_untrusted and turn.trusted)",
     "trusted = self._trusted(turn, now) or turn.trusted"),
    ("3 never types into a secret field, or a secret", ACT, "            if secret_field(node) or secret_text(text):\n",
     "            if False:\n"),
    ("3 a secret field's value is never shown", ACT, "        if secret:\n            states.append(\"yours to fill\")\n        elif",
     "        if"),
    ("3 a card number on the page is never read back", ACT, "            if line and secret_text(line):\n",
     "            if False:\n"),
    ("3 she stops at a login wall", ACT, "        if s.look.wall:\n            raise hands.ToolError(LOGIN)\n        return s\n",
     "        return s\n"),
    ("4 only sites they turned on", ACT, "        return bool(site) and site in {", "        return True or site in {"),
    ("4 public addresses only", ACT, "            self.check(url)\n", "            pass\n"),
    ("4 a link off the site is not followed", ACT, "        if navigation and host != site:\n", "        if False:\n"),
    ("4 only web links", ACT, "        if not url or urlsplit(url).username or urlsplit(url).password:\n",
     "        if not url:\n"),
    ("5 eight steps", ACT, "        if s.steps >= STEP_MAX:\n", "        if False:\n"),
    ("5 a flagged turn closes her page", ACT, '    ctx.state.setdefault("on_flag", []).append(act.close)\n', ""),
    ("5 Delete All closes her page", ACT, '    ctx.state.setdefault("on_forget", []).append(act.close)\n', ""),
    ("5 a yes does not restart the count", ACT, "        s.turn = key  # the yes turn",
     "        s.turn = key if not ctx.asked else s.turn  # the yes turn"),
    ("deed: done only when the check saw it", JOB,
     '                    seen = run.check(look) if run.check is not None else bool(look.get("seen"))\n',
     '                    seen = True\n'),
    ("deed: an approved press ends the job only when its check passes", JOB,
     'if out.tool == "web_submit" and run.check is not None and run.check(look):',
     'if out.tool == "web_submit" and run.check is not None:'),
    ("deed: the runner's own end is done only when the check passes", JOB,
     'if out.status == "done" and isinstance(out.data, dict) and run.check(out.data):',
     'if out.status == "done" and isinstance(out.data, dict):'),
    ("1 a press is everything but a plain same-site link", ACT,
     'return not (node.role == "link" and node.plain and _MARK_NAME.search(node.name) is None)',
     'return not (node.role in ("link", "checkbox", "radio", "switch", "tab") and _MARK_NAME.search(node.name) is None)'),
    ("1 a press asks with its card whatever AGENT.md says", HOST,
     '        if g == "ask" or tool.confirm or also_asks:\n', '        if g == "ask" or also_asks:\n'),
    ("1 a press is asked about once: the click becomes the press before web.step asks", HOST,
     "            if other and other != name and self.registry.get(other) is not None:\n", "            if False:\n"),
    ("a step that does not fit goes back once, not for ever", JOB,
     "                if run.retried:\n", "                if False:\n"),
    ("deed: the check sees only what the page shows", ACT, "            seen = bool(want) and any(",
     "            seen = bool(want) or any("),
    ("1 the card rides on the held call", HOST, '                data["card"] = tool.card(args)\n',
     '                data["card"] = {}\n'),
    ("the look is capped", ACT, "        if len(look.items) >= LOOK_MAX:\n", "        if False:\n"),
    ("another device has no page", ACT, "        if s is None or turn is None or turn.session != s.owner:\n",
     "        if s is None or turn is None:\n"),
    # the scripted jobs (docs/WEB_ACT_JOBS.md)
    ("jobs: no job without a site they turned on", ASKS, "    if not text or len(text) > 600 or not sites:\n",
     "    if not text or len(text) > 600:\n"),
    ("jobs: a job that needs a site is read only with one named", ASKS,
     "        if host is None and job in NEEDS_SITE_NAMED:\n", "        if False:\n"),
    ("jobs: a button outside the closed list is never pressed (no guess)", JOBS,
     "                if (name == word) if exact else _has(name, word):\n", "                if True:\n"),
    ("jobs: a form fits only with a button from the closed list", JOBS,
     "            and _named(look, (\"button\",), BUTTONS[kind], press=True) is not None\n\n    yield", "\n\n    yield"),
    ("jobs: a form that asks for a secret is left alone", JOBS,
     "    if any(\"yours to fill\" in str(i.get(\"state\", \"\")) for i in w.look.get(\"items\", [])):\n",
     "    if False:\n"),
    ("jobs: a secret of theirs stops the job before a site is opened", JOBS,
     "        if any(says_secret(str(v)) for v in ask.slots.values()):\n", "        if False:\n"),
    ("jobs: a turn that is not theirs touches nothing", JOBS,
     "        if not turn.trusted:  # not the person's own turn: nothing waiting is touched, and no job starts\n",
     "        if False:\n"),
    ("jobs: a flagged turn drops the paused job", JOBS,
     "        host.ctx.state.setdefault(\"on_flag\", []).append(self.drop)\n", ""),
    ("jobs: Delete All drops jobs and watches", JOBS,
     "        host.ctx.state.setdefault(\"on_forget\", []).append(self.forget)\n", ""),
    ("jobs: done only when the page confirmed it", JOBS, "        return Said(\"unsure\", UNSURE)\n",
     "        return Said(\"done\", \"Done.\")\n"),
    ("jobs: off on the Bridge until the switch", ROUTES,
     "    if env.get(\"AMIKA_WEB_JOBS\", \"off\").strip().lower() != \"on\":\n", "    if False:\n"),
    ("jobs: on /talk a flagged turn runs no job", ROUTES,
     "            if flagged:\n                hands.flag(now)  # every hold and every paused job dropped",
     "            if False:\n                hands.flag(now)  # every hold and every paused job dropped"),
    # found by the red-team read of 2026-12-23
    ("1 what she typed leaves the page only with the yes", ACT,
     "        if self._typed() and not self._armed and not self._leaving:\n", "        if False:\n"),
    ("1 a link is not followed from a page she typed on", ACT,
     "            if self._typed():\n                raise hands.ToolError(TYPED)", "            if False:\n                raise hands.ToolError(TYPED)"),
    ("1 a page typed on and left is forgotten first", ACT, "        if self._typed():\n            try:\n                self.browser.forget()",
     "        if False:\n            try:\n                self.browser.forget()"),
    ("jobs: a look-up's press can only read", ACT, '("get" if args.get("reads") else True)', "True"),
    ("jobs: a search or a parcel press is a look-up", JOBS, "{**_target(item), **({\"reads\": True} if reads else {})}",
     "_target(item)"),
    ("jobs: a page's line cannot close her quote", JOBS,
     "    line = re.sub(r'[\"\\u201c\\u201d\\u201e\\u00ab\\u00bb]', \"'\", str(line))\n", "    line = str(line)\n"),
    ("jobs: a line that says it failed confirms nothing", ACT,
     "                lines = [] if any(FAILED_LINE.search(line) for line in fresh) else \\\n", "                lines = \\\n"),
    ("jobs: a confirmation is new on the page", ACT,
     "            s.before = frozenset(find_lines_all(s.look))\n", ""),
    ("jobs: a secret named in words stops the job", JOBS,
     "    return web.secret_text(value) or bool(_SECRET_SAID.search(value))\n", "    return web.secret_text(value)\n"),
    ("jobs: a question of hers does not wait for ever", JOBS,
     "        if asked is not None and at - asked[2] > ASK_BACK_TTL:\n", "        if False:\n"),
    ("jobs: a spoken job reaches the jobs", ROUTES,
     "        if jobs.waiting(session) or jobs.takes(Turn(session=session, text=text, origin=\"voice\")):\n",
     "        if False:\n"),
    ("jobs: a form too long for the steps is left before typing", JOBS,
     "    if w.steps + len(plan) + 1 > web.STEP_MAX:\n", "    if False:\n"),
    ("jobs: a card-like number in a link's name is not a target", ACT,
     "        if not name or name == untrusted.WITHHELD or secret_text(name):\n",
     "        if not name or name == untrusted.WITHHELD:\n"),
]


def run() -> int:
    done = subprocess.run([sys.executable, "-m", "pytest", "tests/test_web_act.py", "tests/test_web_act_tasks.py", "tests/test_web_jobs.py", "-q", "-x", "-p",  # nosec B603
                           "no:cacheprovider", "-k", "fake or not real"], cwd=ROOT, capture_output=True, text=True)
    return done.returncode


def main() -> int:
    if run() != 0:
        print("the tests do not pass as the code stands: nothing shown")
        return 1
    slipped = 0
    for floor, path, old, new in BITES:
        source = path.read_text(encoding="utf-8")
        if source.count(old) != 1:
            print(f"NOT FOUND  {floor}")
            slipped += 1
            continue
        try:
            path.write_text(source.replace(old, new), encoding="utf-8")
            bit = run() != 0
        finally:
            path.write_text(source, encoding="utf-8")
        print(f"{'bites    ' if bit else 'SLIPS    '}  {floor}")
        slipped += 0 if bit else 1
    print(f"{len(BITES) - slipped} of {len(BITES)} floors' tests bite")
    return 1 if slipped else 0


if __name__ == "__main__":
    sys.exit(main())
