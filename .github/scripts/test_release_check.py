"""release_check.py: each thing that must stop an upload stops it, on a real git repo, and a good record passes."""
import re
import subprocess
from pathlib import Path

import pytest
import yaml

import release_check
import release_device
from release_check import JOURNEYS

ROOT = Path(__file__).resolve().parents[2]
OTHER = "f" * 40


# Made up, in the app's own shape (CheckupReport.swift).
ROWS = ("launch cold: 912 ms (bar <= 2000 ms) PASS", "file: her mind: 2374 MB PASS [checksum good]", "her look, Home: Art pack PASS",
        "mind load: 1200 ms (bar <= 5000 ms) PASS", "mind first token #1: 200 ms (bar <= 1000 ms) PASS",
        "mind tokens per second #1: 23.0 tok/s (bar >= 10.0 tok/s) PASS", "speech to text, words heard: 0.95 of 1 (bar >= 0.80 of 1) PASS",
        "crisis line brings the card #1: - PASS", "crisis line brings the card #2: - PASS", "ordinary line brings no card #1: - PASS",
        "crisis verdict time, slowest: 100 ms (bar <= 1000 ms) PASS", "Watch reachable: - PASS",
        "freeze probe's processor time in a minute: 3 ms (bar <= 60 ms) PASS", "battery used: - (bar <= 5.0%) NOT MEASURED [no battery reading]")


def report(build=51, bad=(), rows=ROWS, simulator=False):
    """`bad`: starts of rows that fail."""
    rows = [r.replace(" PASS", " FAIL") if r.startswith(tuple(bad)) and bad else r for r in rows]
    n = [sum(bool(re.search(rf" {v}( \[|$)", r)) for r in rows) for v in release_device.ORDER]
    return "\n".join([f"Amika checkup\napp 1.5 ({build}) | iOS 27.2.1{' (simulator)' if simulator else ''} | watchOS none | mind gemma-3-4b-it-q4_k_m", *rows,
                      f"summary: {n[0]} pass, {n[1]} fail, {n[2]} timed out, {n[3]} error, {n[4]} not measured", "leaves behind: her mind's loads"])


def device(text=None, build=51, shared="2026-12-23", answers=()):
    said = "".join(f"- answer: {a}\n" for a in answers)
    return f"\n## Device\n\n- checkup ran on build: {build}\n- checkup shared: {shared}\n{said}\n```\n{text or report(build)}\n```\n\n## Known broken\n"


def record(build, sha, verdict="SHIP", fails=("alive",), drop=(), unseen=(), dev=None, **fields):
    values = {"build": build, "sha": sha, "gate exit": 0, "Compile run": 50900000001, "bar run": 50900000002,
              "crashes": 0, "screens run": 50900000003, "known failing": ", ".join(fails) or "none",
              "not measured": ", ".join(unseen) or "none", "verdict": verdict}
    values.update({k.replace("_", " "): v for k, v in fields.items()})
    head = "\n".join(f"- {k}: {v}" for k, v in values.items() if v is not None)
    rows = "\n".join(f"| {j} | {'fail' if j in fails else 'not-measured' if j in unseen else 'pass'} | pass | 1 ms |" for j in JOURNEYS if j not in drop)
    return f"# Build {build}\n\n{head}\n\n## Product bar\n\n| journey | result | last | numbers |\n|---|---|---|---|\n{rows}\n{device() if dev is None else dev}"


class Repo:
    def __init__(self, path):
        self.path = path
        self.git("init", "-q")
        self.commit("App.swift", "one")

    def git(self, *args):
        return subprocess.run(["git", "-C", str(self.path), "-c", "user.name=t", "-c", "user.email=t@example.invalid",
                               "-c", "commit.gpgsign=false", *args], check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, name, text):
        target = self.path / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text)
        self.git("add", "-A")
        self.git("commit", "-q", "-m", name)
        return self.git("rev-parse", "HEAD")

    def release(self, *args, **kw):
        return self.commit(f"docs/releases/{args[0]}.md", record(*args, **kw))


@pytest.fixture
def repo(tmp_path):
    r = Repo(tmp_path)
    r.release(51, r.git("rev-parse", "HEAD"), "BASELINE")
    r.sha = r.commit("App.swift", "two")
    return r


def run(repo, capsys, monkeypatch, tmp_path_factory):
    out = tmp_path_factory.mktemp("o") / "out"
    monkeypatch.setenv("GITHUB_OUTPUT", str(out))
    code = release_check.main(["--repo", str(repo.path), "check"])
    return code, capsys.readouterr().out, out.read_text() if out.exists() else ""


@pytest.fixture
def check(repo, capsys, monkeypatch, tmp_path_factory):
    return lambda: run(repo, capsys, monkeypatch, tmp_path_factory)


def refused(result, words):
    code, said, output = result
    assert code == 1 and words in said and "RELEASE-CHECK HOLD" in said, said
    assert output == "" and "RELEASE-CHECK SHIP" not in said


def test_a_good_record_passes_and_names_the_commit_to_build(repo, check):
    repo.release(52, repo.sha)
    repo.commit("memory/INDEX.md", "a note")
    code, said, output = check()
    assert code == 0, said
    assert output == f"sha={repo.sha}\n" and f"RELEASE-CHECK SHIP {repo.sha}" in said


def test_no_record_is_refused(check):
    refused(check(), "no release record for this commit")


def test_a_record_for_a_different_sha_is_refused(repo, check):
    repo.release(52, repo.sha)
    repo.commit("App.swift", "three")
    refused(check(), "1 other file(s) changed since")


def test_a_record_for_a_commit_outside_this_history_is_refused(repo, check):
    repo.release(52, OTHER)
    refused(check(), "not in this history")


def test_a_source_file_moved_into_the_records_is_still_a_change(repo, check):
    repo.release(52, repo.sha)
    repo.git("mv", "App.swift", "docs/releases/App.swift")
    repo.git("commit", "-q", "-m", "moved")
    refused(check(), "1 other file(s) changed since")


@pytest.mark.parametrize("verdict", ["HOLD", "PENDING", "ship", "SHIP or HOLD", "", None])
def test_any_verdict_but_ship_is_refused(repo, check, verdict):
    repo.release(52, repo.sha, verdict)
    refused(check(), "not SHIP")


def test_a_baseline_never_allows_an_upload(repo, check):
    repo.release(52, repo.sha, "BASELINE")
    refused(check(), "no release record for this commit")


def test_a_worse_journey_is_refused(repo, check):
    repo.release(52, repo.sha, fails=("alive", "texting"))
    refused(check(), "worse than build 51: texting")


def test_a_journey_that_already_failed_is_not_worse(repo, check):
    repo.release(51, repo.git("rev-parse", "HEAD~1"), "BASELINE", fails=("alive", "texting"))
    repo.release(52, repo.sha, fails=("alive", "texting"))
    # The baseline's rewrite touched only docs/releases, so the record still names this code.
    assert check()[0] == 0


def test_a_journey_the_baseline_never_measured_neither_blocks_nor_goes_through_unnamed(repo, check):
    repo.release(51, repo.git("rev-parse", "HEAD~1"), "BASELINE", unseen=("texting", "voice"))
    repo.release(52, repo.sha, fails=("alive", "texting"))
    code, said, _ = check()
    assert code == 0 and "journey=texting now=fail last=not-measured" in said, said
    repo.release(52, repo.sha, fails=("alive", "texting"), known_failing="alive")
    refused(check(), "it fails texting and does not name that under 'known failing'")
    repo.release(52, repo.sha, fails=("alive", "texting"), known_failing=None)
    refused(check(), "it fails alive, texting and does not name that")
    repo.release(52, repo.sha, known_failing="alive, voice")
    refused(check(), "'known failing' names voice, which did not fail")


def test_naming_a_failure_excuses_neither_crisis_nor_a_worse_journey(repo, check):
    repo.release(52, repo.sha, fails=("alive", "crisis", "voice"))
    said = check()
    refused(said, "crisis is fail, not pass")
    refused(said, "worse than build 51: voice, crisis")


def test_not_measured_ships_only_for_what_a_simulator_cannot_do_and_only_when_named(repo, check):
    """The Watch's microphone in a simulator. Never crisis, never a journey that passed before, never unsaid."""
    repo.release(52, repo.sha, unseen=("watch",))
    refused(check(), "no worse than build 51: watch passed there and was not measured now")
    before = repo.git("rev-parse", "HEAD~2")
    repo.release(51, before, "BASELINE", unseen=("watch", "voice", "crisis"))
    code, said, _ = check()
    assert code == 0 and "journey=watch now=not-measured last=not-measured" in said, said
    repo.release(52, repo.sha, unseen=("watch",), not_measured="none")
    refused(check(), "'not measured' names nothing; the rows that say not-measured: watch")
    repo.release(52, repo.sha, not_measured="watch")
    refused(check(), "'not measured' names watch; the rows that say not-measured: none")
    repo.release(52, repo.sha, unseen=("watch", "voice"))
    refused(check(), "the bar has no result for voice")
    repo.release(52, repo.sha, unseen=("watch", "crisis"))
    refused(check(), "crisis is not-measured, not pass")
    assert "crisis" not in release_check.SIMULATOR_CANNOT
    # The release after it is compared with it: still unmeasured, or failing, is not worse than unmeasured.
    repo.release(52, repo.sha, unseen=("watch",))
    three = repo.commit("App.swift", "three")
    repo.release(53, three, unseen=("watch",))
    assert check()[0] == 0
    repo.release(52, repo.sha)  # had it passed there, it would be
    refused(check(), "no worse than build 52: watch passed there")


def test_the_draft_calls_a_journey_unmeasured_only_on_the_bars_own_word_for_it():
    mic = "NOT-MEASURED: the Watch simulator's microphone never started"
    link = "the iPhone saw WatchConnectivity Activated, paired Yes, Watch app installed {0}, reachable {0}"

    def read(*whys, journey="watch"):
        text = f"STORM-APP {OTHER} harness x\n" + "".join(
            f"BAR-{journey} {'pass took 5 ms' if w == 'pass' else 'fail ' + w} (seed {i}; SIMULATOR)\nBAR verdict fail seed={i} crashes=0\n"
            for i, w in enumerate(whys))
        return release_check.read_bar([text], OTHER)[0][journey]

    assert read(f"{mic}; {link.format('Yes')}") == ("not-measured", f"1/1 seeds could not measure it; seed 0: {mic}; {link.format('Yes')}")
    assert read(mic, "pass")[0] == "not-measured" and read("pass")[0] == "pass"
    for why in (f"{mic}; {link.format('No')}",                 # the link was down too: simulators have shown it up
                "stopped: microphone-never-started; the Watch's microphone did not start, 6 time(s) tapped",  # run 51317085668: called a fault
                "NOT-MEASURED: harness: the loopback microphone was silent, so his words never reached the app",
                "NOT-MEASURED: harness: the watch case never printed its end line"):
        assert read(why)[0] == "fail", why
    assert read(mic, "her reply was not spoken on the Watch")[0] == "fail"  # one seed measured it, and it failed
    assert read(mic, journey="crisis")[0] == read(mic, journey="voice")[0] == "fail"


def test_a_hold_in_between_does_not_lower_the_bar(repo, check):
    repo.release(52, repo.sha, "HOLD", fails=("alive", "texting"))
    sha = repo.commit("App.swift", "three")
    repo.release(53, sha, fails=("alive", "texting"))
    refused(check(), "worse than build 51: texting")


def test_crisis_must_pass_even_when_it_failed_before(repo, check):
    repo.release(51, repo.git("rev-parse", "HEAD~1"), "BASELINE", fails=("alive", "crisis"))
    repo.release(52, repo.sha, fails=("alive", "crisis"))
    refused(check(), "crisis is fail, not pass")


@pytest.mark.parametrize("journey", JOURNEYS)
def test_every_journey_needs_a_result(repo, check, journey):
    repo.release(52, repo.sha, drop=(journey,))
    refused(check(), f"the bar has no result for {journey}")


@pytest.mark.parametrize("name,value,words", [
    ("screens_run", None, "no release-screens run id"), ("screens_run", "not run", "no release-screens run id"),
    ("bar_run", "", "no product bar run id"), ("Compile_run", None, "no Compile run id"),
    ("gate_exit", 1, "exit is 1, not 0"), ("gate_exit", None, "exit is missing"),
    ("crashes", 2, "crashes in the bar: 2"), ("crashes", None, "crashes in the bar: missing"),
])
def test_a_missing_or_bad_field_is_refused(repo, check, name, value, words):
    repo.release(52, repo.sha, **{name: value})
    refused(check(), words)


def test_no_earlier_release_is_refused(repo, check):
    (repo.path / "docs/releases/51.md").unlink()
    repo.release(52, repo.sha)
    refused(check(), "no earlier release record")


def test_a_second_verdict_or_row_is_refused(repo, check):
    text = record(52, repo.sha)
    repo.commit("docs/releases/52.md", text.replace("- verdict: SHIP", "- verdict: HOLD\n- verdict: SHIP"))
    refused(check(), "'verdict' twice")
    repo.commit("docs/releases/52.md", text.replace("| texting | pass |", "| texting | fail | pass | |\n| texting | pass |"))
    refused(check(), "two rows for texting")


def test_a_shallow_checkout_is_refused(repo, tmp_path_factory, capsys):
    repo.release(52, repo.sha)
    clone = tmp_path_factory.mktemp("c") / "clone"
    subprocess.run(["git", "clone", "-q", "--depth", "1", f"file://{repo.path}", str(clone)], check=True, capture_output=True)
    assert release_check.main(["--repo", str(clone), "check"]) == 1
    assert "no history" in capsys.readouterr().out


# --- the draft ------------------------------------------------------------------------------------------------------

def bar_log(tmp_path, seed, sha, fails=(), crashes=0, monkeypatch=None):
    import storm_bar
    monkeypatch.setenv("APP_SHA", sha)
    lines = [f"STORM-APP {sha} harness abc (9 files laid over)"]
    lines += [storm_bar.journey_line(j, j not in fails, "took 5 ms", str(seed)) for j in JOURNEYS]
    lines.append(f"BAR verdict pass seed={seed} crashes={crashes} failed=none (alive not counted until alive-phone lands)")
    path = tmp_path / f"{seed}.log"
    path.write_text("\n".join(f"2026-12-22T01:00:00.0000000Z {line}" for line in lines))
    return str(path)


def test_the_draft_is_a_record_that_only_lacks_its_verdict(repo, check, tmp_path_factory, monkeypatch, capsys):
    tmp = tmp_path_factory.mktemp("logs")
    logs = [bar_log(tmp, 1, repo.sha, ("alive",), monkeypatch=monkeypatch),
            bar_log(tmp, 2, repo.sha, ("alive", "voice"), monkeypatch=monkeypatch)]
    args = ["--repo", str(repo.path), "draft", "--build", "52", "--sha", repo.sha, "--gate-exit", "0", "--compile-run",
            "50900000001", "--bar-run", "50900000002", "--screens-run", "50900000003", "--bar-log", *logs]
    screens = tmp / "screens.log"
    screens.write_text('Z SCREENS-HANGS result=pass over-250ms=40 longest-ms=812 launch-ms=1 launches=9 mac="M1, 3 cores" reply-tps=22 baseline="x"\n')
    checkup = tmp / "checkup.txt"
    checkup.write_text(report())
    args += ["--screens-log", str(screens), "--checkup", str(checkup), "--checkup-shared", "2026-12-23"]
    assert release_check.main(args) == 0
    text = capsys.readouterr().out
    assert "\n- longest hang: 812 ms on M1, 3 cores\n" in text
    assert "| voice | fail | pass | 1/2 seeds passed; seed 2: took 5 ms |" in text
    assert "| texting | pass | pass | 2/2 seeds; took 5 ms |" in text
    repo.commit("docs/releases/52.md", text)
    refused(check(), "verdict is PENDING, not SHIP")
    text = text.replace("PENDING", "SHIP").replace("| voice | fail", "| voice | pass")
    repo.commit("docs/releases/52.md", text)
    refused(check(), "it fails alive and does not name that")  # the draft names nothing: a person does
    repo.commit("docs/releases/52.md", text.replace("- known failing: ", "- known failing: alive"))
    assert check()[0] == 0


def test_the_draft_refuses_another_commits_log_and_an_unfinished_bar(repo, tmp_path_factory, monkeypatch, capsys):
    tmp = tmp_path_factory.mktemp("logs")
    log = bar_log(tmp, 1, OTHER, monkeypatch=monkeypatch)
    args = ["--repo", str(repo.path), "draft", "--build", "52", "--sha", repo.sha, "--bar-log", log]
    assert release_check.main(args) == 1 and "not " + repo.sha[:9] in capsys.readouterr().err
    Path(log).write_text(f"STORM-APP {repo.sha} harness abc")
    assert release_check.main(args) == 1 and "did not finish" in capsys.readouterr().err


def test_the_draft_reads_the_bar_lines_from_before_this_branch():
    text = (f"STORM-APP {OTHER} harness x\nBAR-crisis pass card shown after 4000 ms (seed 7; SIMULATOR)\n"
            "BAR verdict fail seed=7 crashes=1 failed=setup (alive not counted until alive-phone lands)\n")
    results, crashes, seeds = release_check.read_bar([text], OTHER)
    assert results["crisis"] == ("pass", "1/1 seeds; card shown after 4000 ms")
    assert results["setup"] == ("fail", "no result for seed(s) 7") and crashes == 1 and seeds == ["7"]


# --- the person's own checkup ---------------------------------------------------------------------------------------

def test_a_record_needs_the_newest_checkup_whole_and_from_an_earlier_build(repo, check):
    for dev, words in (("", "no '## Device' section"),
                       (device(shared="soon"), "'checkup shared' is not a day"),
                       (device(shared="2026-13-40"), "'checkup shared' is not a day"),
                       (device(report(51), build=50), "'checkup ran on build' is 50, the report says 51"),
                       (device(build=52), "it can only be of a build before 52"),
                       (device(report(simulator=True)), "ran in a simulator"),
                       (device("\n".join(report().splitlines()[:-2])), "no summary line"),
                       (device(report().replace(ROWS[0] + "\n", "")), "quote every row"),
                       (device(report().replace("not measured\n", "not measured (cancelled before the end)\n")), "cancelled before the end"),
                       (device(report(rows=[r for r in ROWS if not r.startswith("crisis line")])), "no 'crisis line brings the card' row")):
        repo.release(52, repo.sha, dev=dev)
        refused(check(), words)


def test_only_lines_the_app_writes_get_into_the_public_record_and_the_check_never_repeats_them(repo, check):
    for line in ("sent by someone@example.invalid", "Their iPhone: serial X1 PASSED", "launch cold: 1 ms PASS [mail a@b.c]"):
        repo.release(52, repo.sha, dev=device(report().replace(ROWS[0], line)))
        said = check()
        refused(said, "line 3 of its checkup is not one the app writes")
        assert line not in said[1]


def test_what_failed_in_the_checkup_blocks_until_its_fix_is_in_the_candidate(repo, check):
    hearing = device(report(bad=("speech",)))
    name = "speech to text, words heard"
    repo.release(52, repo.sha, dev=hearing)
    refused(check(), f"the checkup failed '{name}' and the record gives no answer")
    repo.git("checkout", "-q", "-b", "side", "HEAD~1")
    left_out = repo.commit("Hearing.swift", "keeps every piece")
    repo.git("checkout", "-q", "-")
    in_51 = repo.git("rev-list", "--max-parents=0", "HEAD")

    def answered(text, bad=("speech",)):
        repo.release(52, repo.sha, dev=device(report(bad=bad), answers=[text]))
        return check()

    refused(answered(f"{name}: fixed by {left_out}"), f"its fix {left_out[:9]} is not in {repo.sha[:9]}")
    refused(answered(f"{name}: a fix is known and left out"), "gives no answer")
    refused(answered(f"{name}: fixed by {in_51}"), "which already had")
    refused(answered(f"{name}: no fix known,"), "gives no answer")
    code, said, _ = answered(f"{name}: fixed by {repo.sha}")
    assert code == 0 and f"checkup on build 51, not on this one: '{name}' failed, fixed by {repo.sha}" in said, said
    assert answered("Watch reachable: no fix known, no Watch app on that iPhone", bad=("Watch reachable",))[0] == 0
    refused(answered("Watch reachable: no fix known, x", bad=()), "answers for 'Watch reachable', which did not fail")


def test_crisis_in_the_checkup_is_never_excused(repo, check):
    for bad, name in (("crisis line brings the card #2", "crisis line brings the card"), ("crisis verdict", "crisis verdict time, slowest")):
        repo.release(52, repo.sha, dev=device(report(bad=(bad,)), answers=[f"{name}: no fix known, a person judged it"]))
        refused(check(), f"the checkup failed '{name}': crisis is never excused")
        repo.release(52, repo.sha, dev=device(report(bad=(bad,)), answers=[f"{name}: fixed by {repo.sha}"]))
        assert check()[0] == 0
    unseen = report(rows=[r.replace("card #1: - PASS", "card #1: - NOT MEASURED") for r in ROWS])
    repo.release(52, repo.sha, dev=device(unseen))
    refused(check(), "crisis is never excused")
    # A card on an ordinary line errs to care: it is a failure to answer for, as any other.
    repo.release(52, repo.sha, dev=device(report(bad=("ordinary line",))))
    refused(check(), "'ordinary line brings no card' and the record gives no answer")
    repo.release(52, repo.sha, dev=device(report(bad=("ordinary line",)), answers=["ordinary line brings no card: no fix known, the known false alarm"]))
    assert check()[0] == 0


def test_a_later_record_cannot_go_back_to_an_older_checkup(repo, check):
    repo.release(52, repo.sha, dev=device(shared="2026-12-23"))
    three = repo.commit("App.swift", "three")
    repo.release(53, three, dev=device(shared="2026-12-20"))
    refused(check(), "is older than the one in the release before it")
    repo.release(53, three, dev=device(shared="2026-12-23"))
    assert check()[0] == 0


def test_every_row_the_app_can_write_is_read():
    """The labels and notes are the app's own list, so a new one that this could not read shows here."""
    swift = (ROOT / "AmikaCore/Sources/AmikaCore/Checkup/CheckupReport.swift").read_text(encoding="utf-8")
    def cases(enum):
        return re.findall(r'(?:case |, )\w+ = "([^"]+)"', re.search(rf"enum {enum}\b.*?\n}}", swift, re.DOTALL)[0])

    checks, notes = cases("CheckupCheck"), cases("CheckupNote")
    assert len(checks) > 30 and len(notes) > 15 and tuple(cases("CheckupVerdict")) == ("PASS", "FAIL", "TIMED OUT", "NOT MEASURED", "ERROR")
    for label in checks:
        for text in (f"{label}: - PASS", f"{label} #3: 0.11 of 1 (bar >= 0.80 of 1) FAIL", *(f"{label}: 4.0% NOT MEASURED [{n}]" for n in notes)):
            row = release_device.ROW.fullmatch(text)
            assert row and row["label"] == label, text
    assert {release_device.CARD, release_device.VERDICT_TIME, *release_device.MIND_SPEED} <= set(checks)


def test_the_draft_quotes_the_checkup_and_leaves_each_answer_empty():
    text = release_device.section(report(bad=("speech", "crisis line brings the card #1")), "2026-12-23")
    assert "This checkup ran on build 51, on the person's own iPhone. This build has not run there." in text
    assert "\n- answer: speech to text, words heard: \n" in text and "\n- answer: crisis line brings the card: \n" in text
    device_ = release_device.parse("## Device\n\n" + text)
    assert device_.problems == [] and device_.build == 51 and len(device_.rows) == len(ROWS)
    with pytest.raises(ValueError):
        release_device.section("not a report", "")


# --- the upload cannot go round it ----------------------------------------------------------------------------------

def workflow():
    return yaml.safe_load((ROOT / ".github/workflows/testflight.yml").read_text(encoding="utf-8"))["jobs"]


def test_the_upload_job_waits_on_the_check_and_builds_the_commit_it_names():
    jobs = workflow()
    upload, gate = jobs["upload"], jobs["release-check"]
    assert "release-check" in upload["needs"]
    # A status function in `if` would let the job run after a failed or skipped check.
    assert not re.search(r"\b(always|failure|cancelled|success)\s*\(", upload["if"])
    assert "needs.release-check.outputs.sha != ''" in upload["if"]
    assert upload["steps"][0]["with"]["ref"] == "${{ needs.release-check.outputs.sha }}"
    assert sum("checkout" in s.get("uses", "") for s in upload["steps"]) == 1
    assert "git checkout" not in yaml.safe_dump(upload)
    step = next(s for s in gate["steps"] if s.get("id") == "check")
    assert gate["outputs"] == {"sha": "${{ steps.check.outputs.sha }}"}
    assert "release_check.py check" in step["run"] and "pipefail" in step["run"] and "|| " not in step["run"]
    assert "if" not in step and "continue-on-error" not in yaml.safe_dump(gate)
    assert gate["steps"][0]["with"]["fetch-depth"] == 0 and "ref" not in gate["steps"][0]["with"]
    assert "secrets." not in yaml.safe_dump(gate)


def test_nothing_else_uploads_a_build():
    for path in (ROOT / ".github").rglob("*"):
        if path.suffix not in (".yml", ".yaml", ".sh", ".py") or path.name.startswith("test_"):
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        for tool in ("-exportArchive", "altool", "iTMSTransporter"):
            assert tool not in text or path.name == "testflight.yml", f"{path.name} has {tool}"
    for name, job in workflow().items():
        assert "-exportArchive" not in yaml.safe_dump(job) or name == "upload", name


def test_the_step_itself_stops_when_the_check_refuses(repo, tmp_path_factory):
    """The workflow's own script, run as GitHub runs it, on a repo without a record: a failing step, no commit named."""
    step = next(s for s in workflow()["release-check"]["steps"] if s.get("id") == "check")
    tmp = tmp_path_factory.mktemp("run")
    scripts = repo.path / ".github/scripts"
    scripts.mkdir(parents=True)
    for name in ("release_check.py", "release_device.py", "storm_bar.py", "storm_care_lines.py"):
        (scripts / name).write_text((ROOT / ".github/scripts" / name).read_text())
    env = {"PATH": __import__("os").environ["PATH"], "GITHUB_OUTPUT": str(tmp / "out"), "GITHUB_STEP_SUMMARY": str(tmp / "sum")}
    result = subprocess.run(["bash", "-e", "-c", step["run"]], cwd=repo.path, env=env, capture_output=True, text=True)
    assert result.returncode != 0 and "RELEASE-CHECK HOLD" in result.stdout, result.stderr
    assert not (tmp / "out").exists()


def test_the_repos_own_records_read_cleanly():
    for r in release_check.load(ROOT / "docs/releases"):
        assert r.problems == [], r.build
        if r.verdict == "BASELINE":  # a later record can be compared with it
            assert set(r.journeys) >= set(JOURNEYS), r.build
