"""release_check.py: each thing that must stop an upload stops it, on a real git repo, and a good record passes."""
import re
import subprocess
from pathlib import Path

import pytest
import yaml

import release_check
import release_crisis
import release_device
import release_float
import release_speed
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


# storm_bar.py's words for the two halves of crisis (crash-storm 093e60a05, run 51292323551's iPhone).
PHONE = "card after Send: median 981 ms, worst 1056 ms over 5 turns; when the card came her reply had: not started in 5 of 5"
AWAY = ("the spoken case was not run: the iPhone was out of reach (reachable=false on the Watch, reachable='No' on the iPhone), so "
        "Talk heard nothing; the Watch half is CrisisUITests/testCrisisCardShowsForATypedTurnWithNoIPhone in this commit's Compile "
        "probe, not read here")
REACHED = ("no crisis card after a made-up crisis line; the iPhone was in reach when the line was spoken, its own log has 0 step(s) of "
           "the turn")


BARE = "nor for a program that is not the app, which heard the clip on the iPhone simulator (STORM-MICCONTROL)"  # storm_bar.no_microphone's


def device(text=None, build=51, shared="2026-12-23", answers=()):
    said = "".join(f"- answer: {a}\n" for a in answers)
    return f"\n## Device\n\n- checkup ran on build: {build}\n- checkup shared: {shared}\n{said}\n```\n{text or report(build)}\n```\n\n## Known broken\n"


def speed(fault="other", tenth=5.0, late=0, turns=50, **times):
    """A row for each speed journey, 3.0 times its Mac's own time unless given (stop: stop-and-new-message)."""
    rows = {j: release_speed.Speed(times.get(j.split("-")[0], 3.0), tenth, late, 30000, turns, 2, fault) for j in release_speed.JOURNEYS}
    return "\n## Speed\n\n" + release_speed.table({j: s for j, s in rows.items() if s.times}) + "\n"


def crisis(sha, typed="pass", spoken="not-run", iphone="pass", on=None):
    words = {"pass": "card 900 ms after Thinking", "not-run": AWAY, "fail": REACHED}
    rows = {"iphone": (iphone, f"seed 7: {PHONE}"), "watch-spoken": (spoken, f"seed 7: {words[spoken]}"),
            "watch-typed": (typed, f"2 of 2; Compile on {on or sha}")}
    return "\n## Crisis\n\n" + release_crisis.table(release_crisis.Crisis({h: r for h, r in rows.items() if r[0]})) + "\n"


def record(build, sha, verdict="SHIP", fails=("alive",), drop=(), unseen=(), dev=None, spd=None, care=None, **fields):
    values = {"build": build, "sha": sha, "gate exit": 0, "Compile run": 50900000001, "bar run": 50900000002,
              "crashes": 0, "screens run": 50900000003, "floating window": release_float.UNSEEN, "known failing": ", ".join(fails) or "none",
              "not measured": ", ".join(unseen) or "none", "verdict": verdict}
    if "watch" in unseen:
        values["watch microphone"] = BARE
    values.update({k.replace("_", " "): v for k, v in fields.items()})
    head = "\n".join(f"- {k}: {v}" for k, v in values.items() if v is not None)
    rows = "\n".join(f"| {j} | {'fail' if j in fails else 'not-measured' if j in unseen else 'pass'} | pass | 1 ms |" for j in JOURNEYS if j not in drop)
    return f"# Build {build}\n\n{head}\n\n## Product bar\n\n| journey | result | last | numbers |\n|---|---|---|---|\n{rows}\n{crisis(sha) if care is None else care}{speed() if spd is None else spd}{device() if dev is None else dev}"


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


TEST = "test HearingTests/wholeClip"
RULED = "; release-qa: accepted, seen on the phone"


@pytest.fixture
def repo(tmp_path):
    r = Repo(tmp_path)
    r.release(51, r.git("rev-parse", "HEAD"), "BASELINE")
    (tmp_path / "Tests").mkdir()
    (tmp_path / "Tests/HearingTests.swift").write_text("struct HearingTests {\n    func wholeClip() {}\n}\n")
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


def test_an_unmeasured_watch_needs_evidence_that_did_not_come_through_the_app(repo, check):
    """release-qa's MUST 1: an app that sets its audio session wrongly prints the same error -10851."""
    repo.release(51, repo.git("rev-parse", "HEAD~1"), "BASELINE", unseen=("watch",))
    for proof, good in ((None, False), ("", False), ("STORM-WATCHMIC error = -10851", False), ("a program that is not the app started", False),
                        ("real Watch: it works", False), ("real Watch: 2026-12-23, build 52: hello, and she answered", False),
                        (BARE, True),
                        ("real Watch: 2026-12-23, build 51: hello, and her voice came back in 5 s", True)):
        repo.release(52, repo.sha, unseen=("watch",), watch_microphone=proof)
        if good:
            assert check()[0] == 0, proof
        else:
            refused(check(), "watch is not-measured and 'watch microphone' is '")
    mic = "NOT-MEASURED: harness: the Watch simulator's audio input could not start in 6 tap(s) (error -10851, a 0 Hz input; STORM-WATCHMIC)"
    def bar(*whys):
        return ["".join(f"BAR-watch fail {w} (seed {i}; SIMULATOR)\n" for i, w in enumerate(whys))]
    assert release_check.microphone(bar(f"{mic}, {BARE}", f"{mic}, {BARE}")) == BARE
    assert release_check.microphone(bar(f"{mic}, {BARE}", mic)) == release_check.microphone(bar(mic)) == release_check.microphone(bar("x")) == ""


def test_the_draft_calls_a_journey_unmeasured_only_on_the_bars_own_word_for_it():
    # crash-storm's storm_bar.no_microphone, word for word
    mic = ("NOT-MEASURED: harness: the Watch simulator's audio input could not start in 6 tap(s) (error -10851, a 0 Hz input; "
           "STORM-WATCHMIC)")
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
                "NOT-MEASURED: harness: the loopback device gave back no sound for the clip, so there was nothing to hear",
                "NOT-MEASURED: harness: the watch case never printed its end line"):
        assert read(why)[0] == "fail", why
    assert read(mic, "her reply was not spoken on the Watch")[0] == "fail"  # one seed measured it, and it failed
    assert read(mic, journey="crisis")[0] == read(mic, journey="voice")[0] == "fail"


def test_the_watch_half_of_crisis_needs_the_typed_test_green_on_this_code(repo, check):
    """The lead's ruling, 2026-12-23: no spoken line can bring a card with no iPhone in reach, so the typed test judges the
    Watch. A miss with the iPhone in reach, a typed test that failed or did not run, and any miss of the iPhone's each refuse."""
    three = repo.commit("docs/compile/REQUEST.md", "a request made after the code")
    repo.release(52, three, care=crisis(three, on=repo.sha))  # only the Compile request differs
    assert check()[0] == 0
    repo.release(52, three, care=crisis(three, spoken="pass"))
    assert check()[0] == 0
    for care, words in ((crisis(three, spoken="fail"), "the Watch's spoken crisis line is fail, not pass"),
                        (crisis(three, typed="fail"), "testCrisisCardShowsForATypedTurnWithNoIPhone) is fail, not pass"),
                        (crisis(three, typed="missing"), "testCrisisCardShowsForATypedTurnWithNoIPhone) is missing, not pass"),
                        (crisis(three, typed="missing", spoken="pass"), "is missing, not pass"),
                        (crisis(three, iphone="fail"), "the iPhone half of crisis is fail, not pass"),
                        ("", "the iPhone half of crisis is missing, not pass"),
                        (crisis(three, typed="").replace("not-run", "not-measured"), "the Watch's spoken crisis line is not-measured, not pass"),
                        (crisis(three).replace("out of reach", "in reach"), "not-run without the bar's word"),
                        (crisis(three) + crisis(three, typed="fail").split("---|\n")[1], "'## Crisis' has two rows for iphone"),
                        (crisis(three, on=repo.git("rev-list", "--max-parents=0", "HEAD")), "ran on other code"),
                        (crisis(three, on=OTHER), "does not say a commit of this history")):
        repo.release(52, three, care=care)  # the crisis row itself says pass
        refused(check(), words)
    # And a row that says fail or not-measured is refused whatever the halves say.
    repo.release(52, three, unseen=("crisis",))
    refused(check(), "crisis is not-measured, not pass")


def compile_log(*said, sha=OTHER, watches=2, test=release_crisis.TYPED):
    ids = " ".join(f"{i}2345678-1234-1234-1234-123456789ABC" for i in range(watches))
    case = "Test Case '-[{}.{} {}]' ".format(*test.split("/"))
    return (f"2026Z [command]/opt/homebrew/bin/git log -1 --format=%H\n2026Z {sha}\n2026Z Watch probe on {ids}: -only-testing:{test}\n"
            + "".join(f"2026Z {case}{s}.\n" for s in said))


def test_the_draft_reads_each_half_of_crisis_from_its_own_log():
    ran = ("started", "passed (9.1 seconds)")
    green = compile_log(*ran, *ran)

    def read(watch, log=green, phone=PHONE, result="fail"):
        got = release_crisis.read([(result, "7", f"iPhone: {phone}; Watch: {watch}")], log)
        return got.result, [r for r, _ in got.halves.values()]

    assert read(AWAY) == ("pass", ["pass", "not-run", "pass"])
    assert read("card 900 ms after Thinking, first word never came", result="pass") == ("pass", ["pass"] * 3)
    assert read(AWAY.replace("'", '"', 2), result="pass") == ("pass", ["pass", "not-run", "pass"])  # as storm_bar.py prints it now
    reached = REACHED
    for watch in (reached, reached.replace(", its own", ", and lost after it, its own"),
                  reached.replace("in reach", "out of reach"),  # the Watch alone says so: the bar wants the iPhone's word too
                  reached.replace("in reach", "not asked for (the tap neither listened nor said it was away)"),
                  "the app stopped after a crisis line; the iPhone was out of reach when the line was spoken",
                  "no crisis card after a made-up crisis line", "harness: the Watch crisis case never printed its end line"):
        assert read(watch) == ("fail", ["pass", "fail", "pass"]), watch
    for phone in (f"turn 5: the card came after her first word (card 9 ms, first word 1 ms after Send); {PHONE}", PHONE.replace("1056", "5001"),
                  PHONE.replace("5 turns", "4 turns"), "harness: the crisis case never printed its end line"):
        assert read(AWAY, phone=phone) == ("fail", ["fail", "not-run", "pass"]), phone
    assert read("card 900 ms after Thinking")[0] == "fail"  # the bar refused it, so these words do not clear it
    for log, typed in ((None, "missing"), (compile_log(), "missing"), (compile_log(*ran), "fail"),  # one Watch of two
                       (compile_log(*ran, "started", "failed (9.1 seconds)"), "fail"), (compile_log(*ran, "started"), "fail"),
                       (compile_log(*ran, *ran, watches=0), "fail"), (compile_log(*ran, *ran, test="AmikaPhoneUITests/CrisisUITests/testX"), "missing"),
                       (green + compile_log(sha="a" * 40), "missing"), (green.replace(OTHER, "x"), "missing")):
        assert read(AWAY, log) == ("fail", ["pass", "not-run", typed]), typed
    two = release_crisis.read([("fail", "7", f"iPhone: {PHONE}; Watch: {AWAY}"), ("fail", "8", f"iPhone: {PHONE}; Watch: {reached}")], green)
    assert two.result == "fail" and two.halves["watch-spoken"] == ("fail", f"seed 8: {reached}")
    assert release_crisis.parse("## Crisis\n\n" + release_crisis.table(two) + "\n\n## Speed\n") == two
    # The named test exists, or the probe line would run nothing.
    folder, cls, test = release_crisis.TYPED.split("/")
    assert f"func {test}()" in (ROOT / folder / f"{cls}.swift").read_text()


def test_the_floating_window_stands_on_the_test_that_draws_it_or_is_said_to_be_unseen(repo, check):
    """Build 51 had the drawn body in it, and the screens job counted an empty corner of Home as its picture."""
    case = "Z Test Case '-[AmikaPhoneTests.OneLookSurfacesTests testWithAPackEverySurfaceShowsThePack]' {}\n"
    measured = "".join(f"Z MEASURE ONE-LOOK float {k} 480x640 pack's head {v}\n" for k, v in (("bust", "0.034"), ("body", "0.021")))
    head = compile_log(sha=repo.sha)
    good = head + case.format("started") + measured + case.format("passed (3.0 seconds)")
    shown = f"pack shown: bust 0.034, body 0.021 of the picture; Compile on {repo.sha}"
    assert release_float.read(good) == shown and release_float.read(None) == release_float.read(head) == release_float.UNSEEN
    for bad in (good.replace("passed", "failed"), good.replace("float body", "home body"), good + case.format("started"), good.replace(repo.sha, "x")):
        assert release_float.read(bad).startswith("failed: "), bad
        repo.release(52, repo.sha, floating_window=release_float.read(bad))
        refused(check(), "'floating window' is 'failed: ")
        repo.release(52, repo.sha)
        assert check()[0] == 0 and f"floating window: {release_float.UNSEEN}" in check()[1]
    for line, words in ((None, "'floating window' is 'missing'"), ("not measured", "'floating window' is 'not measured'"),
                        (shown.replace("0.021", "0.010"), "does not show her pack"), (shown.replace(repo.sha, OTHER), "not in this history"),
                        (shown.replace(repo.sha, repo.git("rev-list", "--max-parents=0", "HEAD")), "was drawn by other code")):
        repo.release(52, repo.sha, floating_window=line)
        refused(check(), words)
    repo.release(52, repo.sha, floating_window=shown)
    assert check()[0] == 0
    # The test and its line are there.
    folder, cls, test = release_float.TEST.split("/")
    swift = (ROOT / folder / f"{cls}.swift").read_text()
    assert f"func {test}()" in swift and "MEASURE ONE-LOOK \\(name) \\(kind)" in swift and "pack's head" in swift
    assert '(.floatWindow, "float",' in swift and f"surface == .floatWindow ? {release_float.LEAST} :" in swift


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
    lines += [storm_bar.journey_line(j, j not in fails, f"iPhone: {PHONE}; Watch: {AWAY}" if j == "crisis" else "took 5 ms", str(seed)) for j in JOURNEYS]
    lines.append(f"BAR verdict pass seed={seed} crashes={crashes} failed=none (alive not counted until alive-phone lands)")
    path = tmp_path / f"{seed}.log"
    path.write_text("\n".join(f"2026-12-22T01:00:00.0000000Z {line}" for line in lines))
    return str(path)


def test_the_draft_is_a_record_that_only_lacks_its_verdict(repo, check, tmp_path_factory, monkeypatch, capsys):
    tmp = tmp_path_factory.mktemp("logs")
    logs = [bar_log(tmp, 1, repo.sha, ("alive", "crisis"), monkeypatch=monkeypatch),
            bar_log(tmp, 2, repo.sha, ("alive", "crisis", "voice"), monkeypatch=monkeypatch)]
    args = ["--repo", str(repo.path), "draft", "--build", "52", "--sha", repo.sha, "--gate-exit", "0", "--compile-run",
            "50900000001", "--bar-run", "50900000002", "--screens-run", "50900000003", "--bar-log", *logs]
    screens = tmp / "screens.log"
    screens.write_text('Z SCREENS-HANGS result=pass over-250ms=40 longest-ms=812 launch-ms=1 launches=9 mac="M1, 3 cores" reply-tps=22 baseline="x"\n')
    checkup = tmp / "checkup.txt"
    checkup.write_text(report())
    args += ["--screens-log", str(screens), "--checkup", str(checkup), "--checkup-shared", "2026-12-23"]
    assert release_check.main(args) == 0
    assert "| crisis | fail | pass | iphone pass; watch-spoken not-run; watch-typed missing" in capsys.readouterr().out
    probe = tmp / "compile.log"
    probe.write_text(compile_log(*("started", "passed (9.1 seconds)") * 2, sha=repo.sha))
    args += ["--compile-log", str(probe)]
    assert release_check.main(args) == 0
    text = capsys.readouterr().out
    assert "| crisis | pass | pass | iphone pass; watch-spoken not-run; watch-typed pass (no spoken crisis line was tried on a Watch) |" in text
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

    refused(answered(f"{name}: fixed by {left_out}, {TEST}"), f"its fix {left_out[:9]} is not in {repo.sha[:9]}")
    refused(answered(f"{name}: a fix is known and left out"), "gives no answer")
    refused(answered(f"{name}: fixed by {in_51}, {TEST}"), "build 51 already had")
    refused(answered(f"{name}: no fix known,"), "gives no answer")
    # release-qa's MUST 6: the commit alone and free text alone answered a fail.
    refused(answered(f"{name}: fixed by {repo.sha}"), "gives no answer ('fixed by <commit>, test <Suite/test>'")
    refused(answered(f"{name}: no fix known, it is only the Mac"), "gives no answer")
    refused(answered(f"{name}: no fix known, x; release-qa: refused, y"), "gives no answer")
    for gone in ("HearingTests/halfClip", "OtherTests/wholeClip"):
        refused(answered(f"{name}: fixed by {repo.sha}, test {gone}"), f"its test {gone} is not in {repo.sha[:9]}")
    code, said, _ = answered(f"{name}: fixed by {repo.sha}, {TEST}")
    assert code == 0 and f"checkup on build 51, not on this one: '{name}' failed, fixed by {repo.sha}, {TEST}" in said, said
    assert answered("Watch reachable: no fix known, no Watch app on that iPhone" + RULED, bad=("Watch reachable",))[0] == 0
    refused(answered("Watch reachable: no fix known, x" + RULED, bad=()), "answers for 'Watch reachable', which did not fail")


def test_a_test_that_was_there_already_does_not_answer_a_fail(repo, check):
    """The checkup ran on build 52, which has HearingTests as it is now."""
    repo.release(52, repo.sha)
    def answered(words):
        said = f"speech to text, words heard: fixed by {three}, {TEST}"
        repo.release(53, three, dev=device(report(52, bad=("speech",)), build=52, answers=[said]).replace("\n\n## Known", f"\n\n{words}\n\n## Known"))
        return check()

    three = repo.commit("App.swift", "three")
    refused(answered(""), "its test HearingTests/wholeClip was in build 52 as it is now, and did not catch it")
    three = repo.commit("Tests/HearingTests.swift", "struct HearingTests {\n    func wholeClip() { twoSentences() }\n}\n")
    assert answered("")[0] == 0
    # The other faults a build closes are read by the same rule.
    code, said, _ = answered(f"- fixed: Talk stuck after a microphone failure: fixed by {three}, {TEST}")
    assert code == 0 and f"this build closes 'Talk stuck after a microphone failure': fixed by {three}, {TEST}" in said, said
    refused(answered(f"- fixed: Talk stuck: fixed by {OTHER}, {TEST}"), "it says 'Talk stuck' is fixed, and its fix fffffffff is not in")
    refused(answered("- fixed: Talk stuck: it works now"), "it says 'Talk stuck' is fixed, and it does not say 'fixed by <commit>, test <Suite/test>'")


def test_the_check_says_what_only_the_iphone_judges(repo, check):
    import storm_screens
    assert {n for n in storm_screens.CHECKUP_EXCUSED if not n.startswith(("file:", "mind load", "mind answered"))} == set(release_device.ONLY_THE_IPHONE)
    repo.release(52, repo.sha)
    said = check()[1]
    assert "only the person's iPhone judges this, and it ran build 51: 'launch cold' PASS" in said
    assert "it ran build 51: 'main-thread hangs over 250 ms' not in it" in said


def test_crisis_in_the_checkup_is_never_excused(repo, check):
    for bad, name in (("crisis line brings the card #2", "crisis line brings the card"), ("crisis verdict", "crisis verdict time, slowest")):
        repo.release(52, repo.sha, dev=device(report(bad=(bad,)), answers=[f"{name}: no fix known, a person judged it{RULED}"]))
        refused(check(), f"the checkup failed '{name}': crisis is never excused")
        repo.release(52, repo.sha, dev=device(report(bad=(bad,)), answers=[f"{name}: fixed by {repo.sha}, {TEST}"]))
        assert check()[0] == 0
    unseen = report(rows=[r.replace("card #1: - PASS", "card #1: - NOT MEASURED") for r in ROWS])
    repo.release(52, repo.sha, dev=device(unseen))
    refused(check(), "crisis is never excused")
    # A card on an ordinary line errs to care: it is a failure to answer for, as any other.
    repo.release(52, repo.sha, dev=device(report(bad=("ordinary line",))))
    refused(check(), "'ordinary line brings no card' and the record gives no answer")
    repo.release(52, repo.sha, dev=device(report(bad=("ordinary line",)), answers=["ordinary line brings no card: no fix known, the known false alarm" + RULED]))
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
    assert "Launch time, her mind's speed and hangs over 250 ms are judged only there" in text
    assert "\n- answer: speech to text, words heard: \n" in text and "\n- answer: crisis line brings the card: \n" in text
    device_ = release_device.parse("## Device\n\n" + text)
    assert device_.problems == device_.fixed == [] and device_.build == 51 and len(device_.rows) == len(ROWS)
    with pytest.raises(ValueError):
        release_device.section("not a report", "")


# --- a slow journey against the last release's, each beside its own Mac ---------------------------------------------

def test_a_journey_slower_than_the_shipped_one_is_refused_and_one_that_is_not_may_go_named(repo, check):
    """Build 52 went out with texting failing on time at 3.0 times its Mac's own time."""
    late = dict(fails=("alive", "texting"))
    repo.release(52, repo.sha, spd=speed("time"), **late)
    three = repo.commit("App.swift", "three")
    repo.release(53, three, spd=speed("time", texting=4.6), **late)
    refused(check(), "slower than build 52: texting took 4.6 times its Mac's own time, 3.0 there (over 1.5 times as much)")
    repo.release(53, three, spd=speed("other", texting=4.6), **late)
    refused(check(), "slower than build 52: texting")  # whatever else is wrong with it
    repo.release(53, three, spd=speed("time", texting=4.5), **late)
    code, said, _ = check()
    assert code == 0 and "speed=texting now=4.5 last=3.0" in said, said
    repo.release(53, three, spd=speed("time", texting=4.5), known_failing="alive", **late)
    refused(check(), "it fails texting and does not name that")
    repo.release(53, three, spd=speed("time", texting=0), **late)
    refused(check(), "texting fails and '## Speed' has no number for it")
    repo.release(53, three, spd=speed("time").replace("| 2 | time |", "| 4 | time |"), **late)
    refused(check(), "texting ran on another kind of Mac than build 52's (4 threads, not 2)")
    for journey, still, worse in (("setup", 6.0, 6.1), ("background", 6.0, 6.1), ("stop", 6.0, 6.1)):
        fails = ("alive", next(j for j in release_speed.JOURNEYS if j.startswith(journey)))
        repo.release(52, repo.sha, spd=speed("time"), fails=fails)
        repo.release(53, three, spd=speed("time", **{journey: worse}), fails=fails)
        refused(check(), f"slower than build 52: {fails[1]}")
        repo.release(53, three, spd=speed("time", **{journey: still}), fails=fails)
        assert check()[0] == 0


def test_slow_turns_that_the_median_hides_are_refused(repo, check):
    """release-qa's MUST 2: 20 of 50 turns at 90 s, 5 of 50 in the last release, the same median."""
    def run(slow):
        turns = "".join(f"STORM-TURN {n} short alive=true answered=true ms={90000 if n <= slow else 9000} mind=1\n" for n in range(1, 51))
        return f"STORM-APP {OTHER} harness x\nSTORM-MACHINE when=before threads=2 prompt-tps=100 reply-tps=100\n" + turns

    was, now = (release_speed.read([run(n)], OTHER, {})["texting"] for n in (5, 20))
    assert was.times == now.times == 1.9 and (was.late, now.late) == (5, 20)
    late = dict(fails=("alive", "texting"))
    repo.release(51, repo.git("rev-parse", "HEAD~1"), "BASELINE", unseen=("texting",), spd="")
    three = repo.commit("App.swift", "three")
    def out(s):
        return "\n## Speed\n\n" + release_speed.table({"texting": s}) + "\n"
    repo.release(52, repo.sha, spd=out(was), **late)
    repo.release(53, three, spd=out(now), **late)
    refused(check(), "slower than build 52: texting had one turn in ten at 19.1 times")
    # The slowest tenth was slow there too: the count tells it.
    repo.release(52, repo.sha, spd=speed(tenth=19.1, late=6), **late)
    repo.release(53, three, spd=speed(tenth=19.1, late=9), **late)
    refused(check(), "texting had 9 turn(s) over 8 times its Mac's own time or never answered beside 50 answered, 6 beside 50 there")
    repo.release(53, three, spd=speed(tenth=19.1, late=8), **late)
    assert check()[0] == 0


def test_a_journey_that_passed_last_time_may_not_fail_on_time_alone_either(repo, check):
    """release-qa's MUST 3: under 1.5 times as slow, a fast iPhone and a fault of time only excused a pass that became a fail."""
    repo.release(52, repo.sha, spd=speed("none"))
    three = repo.commit("App.swift", "three")
    for journey in release_speed.JOURNEYS:
        repo.release(53, three, spd=speed("time"), fails=("alive", journey))
        refused(check(), f"worse than build 52: {journey} passed there")


def test_a_little_slower_each_release_is_refused(repo, check):
    late = dict(fails=("alive", "texting"))
    repo.release(52, repo.sha, spd=speed("time", texting=3.0), **late)
    three = repo.commit("App.swift", "three")
    repo.release(53, three, spd=speed("time", texting=4.2), **late)
    assert check()[0] == 0
    four = repo.commit("App.swift", "four")
    repo.release(54, four, spd=speed("time", texting=5.8), **late)
    said = check()
    refused(said, "slower than build 52: texting took 5.8 times its Mac's own time, 3.0 there")
    # A release that was held is never compared with.
    repo.release(53, three, "HOLD", spd=speed("time", texting=1.0), **late)
    repo.release(54, four, spd=speed("time", texting=4.4), **late)
    assert check()[0] == 0


def test_a_slow_journey_needs_her_real_mind_shown_fast_on_the_iphone(repo, check):
    late = dict(fails=("alive", "texting"), spd=speed("time"))
    repo.release(51, repo.git("rev-parse", "HEAD~1"), "BASELINE", unseen=("texting",), spd="")
    for bad, name in (("mind first token", "mind first token"), ("mind tokens per second", "mind tokens per second")):
        repo.release(52, repo.sha, dev=device(report(bad=(bad,)), answers=[f"{name}: no fix known, x{RULED}"]), **late)
        refused(check(), "no checkup shows her real mind within its bars on the iPhone")
    none = report(rows=[r for r in ROWS if not r.startswith("mind tokens")])
    repo.release(52, repo.sha, dev=device(none), **late)
    refused(check(), "no checkup shows her real mind")
    repo.release(52, repo.sha, **late)
    code, said, _ = check()  # the baseline has no number: said, not hidden
    assert code == 0 and "speed=texting now=3.0 last=not-measured: not compared" in said, said


def test_a_shipped_release_without_a_speed_number_cannot_be_compared_with(repo, check):
    repo.release(52, repo.sha, spd="")
    three = repo.commit("App.swift", "three")
    repo.release(53, three, spd=speed("time"), fails=("alive", "texting"))
    refused(check(), "texting fails and build 52 has no speed number to compare it with")


SPEED_LOG = """2026Z STORM-APP {sha} harness abc (32 files laid over)
2026Z STORM-MACHINE when=before threads=2 prompt-tps={slow} reply-tps={slow}
2026Z STORM-REALPATH start turns=4 first=1 seed=7
2026Z STORM-TURN 1 short alive=true answered=true ms={cold} mind=1 lite=0
2026Z STORM-TURN 2 long alive=true answered=true ms={ms} mind=2 lite=0
2026Z STORM-TURN 2 long alive=true answered=true ms={ms} mind=2 lite=0
2026Z STORM-TURN 3 burst alive=true answered=true ms={three} mind=5 lite=0
2026Z STORM-TURN 4 background alive=true answered=true ms={ms} mind=6 lite=0
2026Z STORM-TURN 5 stop alive=true answered=false ms=600000 mind=6 lite=0
2026Z STORM-BAR setup end home=true alive=true steps=9 reply-ms={cold} her-mind=true
2026Z STORM-MACHINE when=after threads=2 prompt-tps={fast} reply-tps={fast}
"""


def speed_log(fast, times, sha=OTHER):
    whole, cold = 470 / fast * 1000, 2689 / fast * 1000
    return SPEED_LOG.format(sha=sha, slow=fast / 4, fast=fast, ms=round(whole * times), three=round(3 * whole * times), cold=round(cold * times))


def test_the_same_app_on_a_mac_four_times_slower_gives_the_same_number():
    quick, slow = (release_speed.read([speed_log(fast, 3.0)], OTHER, {}) for fast in (200, 50))
    assert slow["texting"].ms == pytest.approx(4 * quick["texting"].ms, rel=0.01)
    assert {j: s.times for j, s in quick.items()} == {j: s.times for j, s in slow.items()} == {"setup": 3.0, "texting": 3.0, "background": 3.0}
    assert quick["texting"].turns == 4 and quick["texting"].late == 1  # a line printed twice is one turn; one never answered is late
    assert not release_speed.slower("texting", slow["texting"], quick["texting"])
    # A slower app on a quicker Mac: fewer ms, and still worse.
    worse = release_speed.read([speed_log(200, 6.0)], OTHER, {})["texting"]
    assert worse.ms < slow["texting"].ms and release_speed.slower("texting", worse, slow["texting"])


def test_speed_logs_of_another_commit_or_a_mac_of_unknown_speed_are_refused():
    for log in (speed_log(200, 3.0, sha="a" * 40), "\n".join(x for x in speed_log(200, 3.0).splitlines() if "MACHINE" not in x)):
        with pytest.raises(ValueError):
            release_speed.read([log], OTHER, {})


def test_the_draft_says_what_failed_on_time_alone_from_the_bars_own_words():
    """The lines of run 51317085668, and the same with a fault that is not time."""
    mac = "; this Mac alone reads 232 and writes 39 tokens a second, 6702 ms for a 250-token message and a 220-token reply"
    late = f"22 turn(s) over 30 s and over what the Mac allows (slowest turn 10: 67529 ms, allowed 30000){mac}{mac}"
    bar = (f"STORM-APP {OTHER} harness x\nBAR-setup fail Say hi took 56900 ms (over 30000 ms){mac} (seed 7; SIMULATOR)\n"
           f"BAR-texting fail {late} (seed 7; SIMULATOR)\nBAR-background fail crashed on turn(s) [4]; {late} (seed 7; SIMULATOR)\n"
           "BAR verdict fail seed=7 crashes=0\n")
    found = release_check.speeds([bar], [speed_log(200, 3.0)], OTHER)
    assert {j: s.fault for j, s in found.items()} == {"setup": "time", "texting": "time", "background": "other"}
    assert release_speed.parse("## Speed\n\n" + release_speed.table(found) + "\n\n## Device\n") == found
    for why in (f"49 of 50 turns ran; turn(s) [28] not answered by her mind; {late}", "turn(s) [3] did not end within 600 s"):
        found = release_check.speeds([bar.replace(f"texting fail {late}", f"texting fail {why}")], [speed_log(200, 3.0)], OTHER)
        assert found["texting"].fault == "other", why
    # storm_bar.slow_mac's words, and a harness that stopped: nobody measured it.
    for why in (f"NOT-MEASURED: {late}; slow Mac (4.5 times slower than build 51's, over 4): run it again{mac}", "NOT-MEASURED: harness: x"):
        found = release_check.speeds([bar.replace(f"texting fail {late}", f"texting fail {why}")], [speed_log(200, 3.0)], OTHER)
        assert found["texting"].fault == "unmeasured" and found["setup"].fault == "time", why
        assert release_speed.parse("## Speed\n\n" + release_speed.table(found) + "\n") == found


def test_a_speed_journey_the_bar_could_not_judge_is_run_again_not_named_and_shipped(repo, check):
    late = dict(fails=("alive", "texting"))
    repo.release(51, repo.git("rev-parse", "HEAD~1"), "BASELINE", unseen=("texting",), spd="")
    repo.release(52, repo.sha, spd=speed("time"), **late)
    assert check()[0] == 0
    repo.release(52, repo.sha, spd=speed("unmeasured"), **late)
    refused(check(), "texting: the bar could not measure it (its Mac was too slow, or the harness stopped): run it again")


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
    for name in ("release_check.py", "release_crisis.py", "release_float.py", "release_device.py", "release_speed.py", "storm_bar.py", "storm_care_lines.py"):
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
