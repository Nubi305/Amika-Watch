"""What crash-watch lets out in public (the job log, its summary, an issue), against made-up crash logs (R-001):
free text planted in every field a crash log has never gets out, a crash's mark in an issue holds no time, a run opens
at most MAX_OPENS issues, an issue is read as crash-watch's only when the bot wrote it and its state is checked on
read, a log no reader expects is skipped and counted, every shape the scrub blanks is tested, and each guard is shown
to matter (a test here fails with it turned off: the round-6 report lists them)."""
import http.server
import json
import threading

import pytest

import asc_crashes
import crash_watch
from crash_watch import Group, Report
from test_asc_crashes import BUNDLE
from test_crash_watch import NOW, TOOL, Asc, GitHub, apple_text_log, no_dsym

# Made-up free text: a sentence, a device's name and a clock time, planted in every free-text field.
SENTENCE, DEVICE, CLOCK = "Purple otters sing on Tuesday", "Quill's Lantern", "07:53"
PLANT = f"{SENTENCE} at {CLOCK} near {DEVICE}"
WORDS = ("Purple", "otters", "Tuesday", "Quill", "Lantern", CLOCK)


def assert_no_plant(text: str, where: str):
    for word in WORDS:
        assert word not in text, f"{word!r} reached {where}"


def planted_ips():
    header = {"app_name": "Amika", "app_version": PLANT, "build_version": PLANT, "timestamp": PLANT,
              "bug_type": "309", "os_version": PLANT}
    path = "/private/var/containers/Bundle/Application/X/Amika.app/"
    body = {"procName": "Amika", "captureTime": PLANT,
            "exception": {"type": PLANT, "signal": PLANT, "codes": PLANT, "subtype": PLANT},
            "termination": {"namespace": PLANT, "code": PLANT, "indicator": PLANT, "reasons": [PLANT]},
            "asi": {"libswiftCore.dylib": [PLANT], PLANT: PLANT},
            "faultingThread": 0,
            "threads": [{"queue": PLANT, "frames": [
                {"imageIndex": 1, "symbol": PLANT, "imageOffset": 8},
                {"imageIndex": 0, "symbol": PLANT, "imageOffset": 40},
                {"imageIndex": 0, "symbol": f"PhoneHerMind.prepareIfReady() {SENTENCE}", "imageOffset": 80},
                {"imageIndex": 0, "imageOffset": 120}]}],
            "usedImages": [{"name": "Amika", "path": path + "Amika", "base": 0x104F54000},
                           {"name": PLANT, "path": path + PLANT, "base": 0x1AF400000}]}
    return json.dumps(header) + "\n" + json.dumps(body)


def planted_text():
    return f"""Process:             Amika [4242]
Version:             {PLANT}
OS Version:          {PLANT}
Date/Time:           {PLANT}

Exception Type:  {PLANT}
Exception Codes: {PLANT}
Exception Subtype: {PLANT}
Exception Reason: {PLANT}
Termination Reason: {PLANT}
Termination Description: {PLANT}

Thread 0 Crashed:: Dispatch queue: {PLANT}
0   Quill's_Lantern               0x0000000104f58008 {PLANT}
1   Amika                         0x0000000104f58028 {PLANT}
2   Amika                         0x0000000104f58048 main + 4 (Amika.c:3)

Binary Images:
       0x104f54000 -        0x10591ffff Amika arm64  <4c4c444055553144a110fb87782ff5c8> /private/var/x/Amika.app/Amika
"""


def planted_metrickit():
    frame = {"binaryName": PLANT, "binaryUUID": PLANT, "address": 0x104F58008, "offsetIntoBinaryTextSegment": 0x4008,
             "subFrames": [{"binaryName": "Amika", "binaryUUID": "4C4C4440-5555-3144-A110-FB87782FF5C8",
                            "address": 0x104F58028, "offsetIntoBinaryTextSegment": 0x4028, "subFrames": []}]}
    return json.dumps({"crashDiagnostics": [{
        "diagnosticMetaData": {"appBuildVersion": PLANT, "appVersion": PLANT, "osVersion": PLANT, "exceptionType": 6,
                               "exceptionCode": PLANT, "signal": 5, "terminationReason": PLANT,
                               "exceptionReason": {"exceptionName": PLANT, "className": PLANT,
                                                   "composedMessage": PLANT}},
        "callStackTree": {"callStacks": [{"threadAttributed": True, "callStackRootFrames": [frame]}]}}]})


def planted_kscrash():
    return json.dumps({
        "report": {"timestamp": PLANT},
        "system": {"CFBundleVersion": PLANT, "CFBundleShortVersionString": PLANT, "CFBundleExecutable": "Amika",
                   "system_name": PLANT, "system_version": PLANT},
        "binary_images": [{"name": "/x/Amika.app/Amika", "image_addr": 0x104F54000, "uuid": PLANT},
                          {"name": f"/x/{PLANT}", "image_addr": 0x1AF400000, "uuid": PLANT}],
        "crash": {"error": {"type": "nsexception", "reason": PLANT, "mach": {"exception_name": PLANT, "code": PLANT},
                            "signal": {"name": PLANT}, "nsexception": {"name": PLANT, "reason": PLANT}},
                  "threads": [{"crashed": True, "index": PLANT, "backtrace": {"contents": [
                      {"instruction_addr": 0x104F58008, "object_name": "Amika", "symbol_name": PLANT,
                       "symbol_addr": 0x104F58000},
                      {"instruction_addr": 0x1AF400010, "object_name": PLANT, "symbol_name": PLANT}]}}]}})


def planted_jetsam():
    return json.dumps({"bug_type": "298", "os_version": PLANT}) + "\n" + json.dumps(
        {"largestProcess": PLANT, "processes": [{"name": "Amika", "rpages": 1000, "reason": PLANT}]})


PLANTED = [planted_ips, planted_text, planted_metrickit, planted_kscrash, planted_jetsam]


class PlantedAsc(Asc):
    """App Store Connect's own fields planted too: the date, the device family, the OS version, the comment."""
    def __call__(self, path):
        out = super().__call__(path)
        if "/betaFeedbackCrashSubmissions?" in path:
            for d in out["data"]:
                d["attributes"].update({"createdDate": PLANT, "deviceFamily": PLANT, "osVersion": PLANT,
                                        "comment": PLANT, "appPlatform": PLANT})
            for b in out["included"]:
                b["attributes"]["version"] = PLANT
        return out


def test_every_planted_field_parses_and_is_read():
    for make in PLANTED:
        crash = asc_crashes.parse_crash(make())
        assert crash is not None and (crash.frames or crash.form == "jetsam"), make.__name__


def test_no_free_text_from_a_crash_log_reaches_the_log_the_summary_or_an_issue(tmp_path):
    asc = PlantedAsc([(str(23 + i), make()) for i, make in enumerate(PLANTED)])
    gh = GitHub()
    code, log = crash_watch.run(BUNDLE, asc, gh, no_dsym, TOOL, NOW, mode="apply")
    assert code == 0 and "TFCRASH-COUNT 5" in log[0]
    assert gh.issues, "the planted crashes open issues"
    # the job's log is also its summary (the workflow tees it into $GITHUB_STEP_SUMMARY)
    assert_no_plant("\n".join(log), "the log and summary")
    for issue in gh.issues:
        assert_no_plant(issue["title"] + "\n" + issue["body"], "an issue")
    for _, _, body in gh.writes:
        assert_no_plant(json.dumps(body), "a write to GitHub")
    code, dry = crash_watch.run(BUNDLE, asc, GitHub(), no_dsym, TOOL, NOW, mode="dry-run")
    assert_no_plant("\n".join(dry), "the dry run")
    # the plain reader and a folder of pulled reports
    code, lines = asc_crashes.run(BUNDLE, asc)
    assert_no_plant("\n".join(lines), "asc_crashes.run")
    for i, make in enumerate(PLANTED):
        (tmp_path / f"r{i}.ips").write_text(make())
    code, lines = crash_watch.run_dir(tmp_path, None, TOOL)
    assert "TFCRASH-COUNT" in lines[0]
    assert_no_plant("\n".join(lines), "run_dir")


def test_the_allow_shapes_keep_what_a_crash_needs():
    assert asc_crashes.pub_exception("EXC_BREAKPOINT (SIGTRAP)") == "EXC_BREAKPOINT (SIGTRAP)"
    assert asc_crashes.pub_exception("EXC_BAD_ACCESS") == "EXC_BAD_ACCESS"
    assert asc_crashes.pub_signal("SIGABRT") == "SIGABRT" and asc_crashes.pub_signal(PLANT) == ""
    assert asc_crashes.pub_codes("KERN_INVALID_ADDRESS at 0x0000000000000010") == "KERN_INVALID_ADDRESS 0x0000000000000010"
    assert asc_crashes.pub_os("iPhone OS 27.2.1 (24C55)") == "iPhone OS 27.2.1 (24C55)"
    assert asc_crashes.pub_image("libswift_Concurrency.dylib") == "libswift_Concurrency.dylib"
    for symbol in ("closure #1 in PhoneHerMind.prepareIfReady() + 40 (PhoneHerMind.swift:158)", "main + 4 (Amika.c:3)",
                   "-[NSObject(NSObject) doesNotRecognizeSelector:] + 120", "std::terminate() + 16",
                   "specialized Array.subscript.getter + 8", "0x104f54000 + 16392 (not symbolicated)"):
        assert asc_crashes.pub_symbol(symbol) == symbol
    for free in (PLANT, SENTENCE, "Fatal error: Quill's note", "`rm -rf`", "<!-- x -->"):
        assert asc_crashes.pub_symbol(free) == asc_crashes.SYMBOL_HIDDEN


# ---- M2: a crash's mark holds no time ---------------------------------------------------------------------------------

def test_a_crashs_mark_does_not_depend_on_its_time():
    a = Report(1, "2026-12-19T09:41:27Z", "23", "IPHONE", "27.2.1", False, None, sid="sub-1")
    b = Report(1, "2026-12-19T09:41:28Z", "23", "IPHONE", "27.2.1", False, None, sid="sub-1")
    assert crash_watch._crash_id(a) == crash_watch._crash_id(b)
    assert crash_watch._crash_id(a) != crash_watch._crash_id(Report(1, a.created, "23", "", "", False, None, sid="sub-2"))
    # no second of the day gives the stored mark back
    import hashlib
    marks = {hashlib.sha256(f"23@2026-12-19T{h:02d}:{m:02d}:{s:02d}Z".encode()).hexdigest()[:16]
             for h in range(24) for m in range(60) for s in (27,)}
    assert crash_watch._crash_id(a) not in marks


# ---- M3: at most MAX_OPENS new issues a run --------------------------------------------------------------------------

def _groups(n):
    out = []
    for i in range(n):
        crash = asc_crashes.Crash(exception="EXC_BAD_ACCESS", frames=[asc_crashes.Frame(0, "Amika", f"Thing{i}.run()", None, True)])
        r = Report(1, "2026-12-19T10:00:00Z", "23", "IPHONE", "27.2.1", False, crash, sid=f"s{i}")
        out += crash_watch.group([r])
    return out


def test_a_run_opens_at_most_three_issues_and_names_the_rest():
    groups = _groups(10)
    assert len({g.key for g in groups}) == 10
    actions = crash_watch.plan_issues(groups, [], [], NOW)
    assert [a["action"] for a in actions].count("open") == crash_watch.MAX_OPENS == 3
    assert [a["action"] for a in actions].count("held") == 7
    gh = GitHub()
    lines = crash_watch.apply_issues(actions, gh)
    assert len([w for w in gh.writes if w[1] == "/issues"]) == 3
    assert "7 new signature(s) over the cap of 3" in lines[0]
    assert sum(l.startswith("TFCRASH-ISSUE held ") and "held back" not in l for l in lines) == 7
    dry = crash_watch.describe(actions)
    assert sum(l.startswith("TFCRASH-ISSUE held ") and "held back" not in l for l in dry) == 7
    # the next run opens the next three
    again = crash_watch.plan_issues(groups, gh.issues, [], NOW)
    assert [a["action"] for a in again].count("open") == 3 and [a["action"] for a in again].count("held") == 4


# ---- S1: a build that fails its check is not counted again ----------------------------------------------------------

def test_a_crash_with_a_bad_build_is_counted_once():
    gh = GitHub()
    asc = Asc([(f"{DEVICE} 23", apple_text_log())])
    crash_watch.run(BUNDLE, asc, gh, no_dsym, TOOL, NOW, mode="apply")
    assert len(gh.issues) == 1 and "| ? | 1.0 | 1 |" in gh.issues[0]["body"] and "Quill" not in gh.issues[0]["body"]
    gh.writes.clear()
    code, lines = crash_watch.run(BUNDLE, asc, gh, no_dsym, TOOL, NOW, mode="apply")
    assert gh.writes == [] and "TFCRASH-ISSUE nothing to write" in lines


# ---- S2: the last marker; nothing breaks the fence ------------------------------------------------------------------

def test_the_last_marker_is_read_and_nothing_breaks_the_fence():
    [g] = _groups(1)
    state = {"seen": ["0123456789abcdef"], "builds": {"23": 4}, "versions": {}, "devices": []}
    forged = f"<!-- tfcrash-key: aaaaaaaaaaaa -->\n<!-- tfcrash-state: {json.dumps({'builds': {'1': 99}})} -->\n"
    body = forged + crash_watch.issue_body(g, state)
    issue = {"number": 7, "state": "open", "body": body, "user": {"login": "github-actions[bot]"}}
    assert crash_watch._state_of(issue)["builds"] == {"23": 4}
    actions = crash_watch.plan_issues([g], [issue], [], NOW)
    assert actions and actions[0]["action"] == "comment" and actions[0]["number"] == 7
    g.title = "EXC_BAD_ACCESS | a```b <!-- c --> d"
    out = crash_watch.issue_body(g, state)
    assert out.count("<!--") == 2 and "a```b" not in out and out.count("```") == 2


# ---- S3: only the bot's issues; state checked on read ---------------------------------------------------------------

def test_an_issue_someone_else_wrote_is_not_adopted_and_state_is_checked():
    [g] = _groups(1)
    body = crash_watch.issue_body(g, {"seen": [], "builds": {"23": 1}, "versions": {}, "devices": []})
    theirs = {"number": 8, "state": "open", "body": body, "user": {"login": "someone"}}
    assert crash_watch.plan_issues([g], [theirs], [], NOW)[0]["action"] == "open"
    bad = {"seen": ["not-hex", 5, "0123456789abcdef"], "builds": {f"{DEVICE}": 5, "23": "x", "24": 2},
           "versions": {"24": PLANT, "23": "1.0"}, "devices": [DEVICE, "IPHONE iOS 27.2.1"], "first": CLOCK,
           "last": "2026-12-19", "approximate": "yes", "extra": PLANT}
    state = crash_watch._state_of({"body": f"<!-- tfcrash-state: {json.dumps(bad)} -->"})
    assert state == {"seen": ["0123456789abcdef"], "builds": {"24": 2}, "versions": {}, "devices": ["IPHONE iOS 27.2.1"],
                     "last": "2026-12-19"}
    assert crash_watch._state_of({"body": "<!-- tfcrash-state: {\"builds\": [1]} -->"})["builds"] == {}


# ---- S4: every shape the scrub blanks -------------------------------------------------------------------------------

@pytest.mark.parametrize("text, secret", [
    ("team z9y8x7w6v5", "z9y8x7w6v5"),                       # a team id in lower case
    ("serial ZYXWVUTSRQ", "ZYXWVUTSRQ"),                     # all letters
    ("serial C02X-K9L8-MQ7P", "C02X-K9L8-MQ7P"),             # with dashes
    ("build_Z9Y8X7W6V5", "Z9Y8X7W6V5"),                      # next to '_'
    ("id_4C4C4440_5555_3144_A110_FB87782FF5C8", "FB87782FF5C8"),   # a UUID with underscores
    ("id 4C4C4440-5555-3144-\nA110-FB87782FF5C8", "4C4C4440"),     # split across lines
    ("cohort 123456789012", "123456789012"),                 # all-digit
    ("cohort abcdefabcdef", "abcdefabcdef"),                 # all-letter hex
    ("at 09:41", "09:41"), ("at 9:41 AM", "9:41"), ("at 09.41.27", "09.41.27"), ("at 09:41:27", "09:41:27"),
    ("epoch 1797670887", "1797670887"), ("epoch 1797670887.25", "1797670887"),
    ("at 20261219T094127Z", "T094127"),
    ("/Users/quill/Library/x", "quill"), ("/home/quill/x", "quill"),
    ("call +1 555 010 0199", "010 0199"), ("call (555) 010-0199", "010-0199"), ("call 555-010-0199", "555-010"),
    ("from fe80::1", "fe80::1"), ("from 2001:db8::2", "db8::2"), ("from ::1 ok", "::1"),
])
def test_the_scrub_blanks_each_shape(text, secret):
    assert secret not in crash_watch.issue_scrub(text)


def test_the_scrub_keeps_what_is_not_personal():
    kept = ("EXC_BREAKPOINT (SIGTRAP) termination namespace=SPRINGBOARD code=2343432205 day 2026-12-19 "
            "Amika 0x104f54000 + 16392 PhoneHerMind.swift:158 iPhone OS 27.2.1 (24C55) std::terminate() "
            "KERN_INVALID_ADDRESS 0x0000000000000010 TFCRASH-1 build=23")
    assert crash_watch.issue_scrub(kept) == kept
    assert crash_watch.issue_scrub("20261219T094127Z") == "2026-12-19"


def test_the_readers_scrub_blanks_long_hex_and_mac_addresses():
    assert "0123456789abcdef0123456789abcdef01" not in asc_crashes.scrub("key 0123456789abcdef0123456789abcdef01")
    assert "a4:83:e7:12:34:56" not in asc_crashes.scrub("mac a4:83:e7:12:34:56")
    assert "fe80:0:0:0:0:0:0:1" not in asc_crashes.scrub("ip fe80:0:0:0:0:0:0:1")


# ---- S5: one bad log does not stop the run --------------------------------------------------------------------------

ODD = ['{"x": 1}\n{"threads": "x", "faultingThread": 0}',
       '{"x": 1}\n{"usedImages": [1, 2], "threads": [{"frames": [{"imageIndex": 0}]}], "faultingThread": 0}',
       '{"x": 1}\n{"exception": "EXC", "threads": []}',
       '{"x": 1}\n{"threads": [{"frames": ["a", "b"]}], "faultingThread": 0}',
       '{"x": 1}\n{"termination": "x", "asi": "y"}',
       '{"callStackTree": {"callStacks": ["x"]}}',
       '{"crash": [1], "system": {}}',
       '{"crash": {"threads": [{"crashed": true, "backtrace": {"contents": ["x"]}}]}, "binary_images": ["x"]}']


def _raises(text):
    try:
        asc_crashes.parse_crash(text)
        return False
    except Exception:
        return True


def test_a_log_no_reader_expects_is_skipped_counted_and_the_rest_read(tmp_path):
    bad = sum(_raises(t) for t in ODD)
    assert bad >= 1, "the odd shapes include ones a parser cannot read"
    asc = Asc([(str(30 + i), t) for i, t in enumerate(ODD)] + [("23", apple_text_log())])
    code, lines = crash_watch.run(BUNDLE, asc, GitHub(), no_dsym, TOOL, NOW, mode="dry-run")
    assert code == 0 and f"TFCRASH-SKIPPED {bad} crash log(s)" in "\n".join(lines)
    assert any("EXC_BREAKPOINT (SIGTRAP)" in l for l in lines)
    code, lines = asc_crashes.run(BUNDLE, asc)
    assert code == 0 and sum("crash log unreadable" in l for l in lines) == bad
    for i, t in enumerate(ODD):
        (tmp_path / f"odd{i}.ips").write_text(t)
    (tmp_path / "good.crash").write_text(apple_text_log())
    code, lines = crash_watch.run_dir(tmp_path, None, TOOL)
    assert code == 0 and f"({bad} unreadable, skipped)" in lines[0]


# ---- the guards the review asked to see bite --------------------------------------------------------------------------

def test_the_device_line_keeps_the_family_and_os_version_only():
    r = Report(1, "2026-12-19", "23", "IPHONE", "27.2.1", False, None)
    assert crash_watch._device(r) == "IPHONE iOS 27.2.1"
    assert crash_watch._device(Report(1, "", "23", DEVICE, "27.2.1", False, None)) == ""
    assert crash_watch._device(Report(1, "", "23", "IPHONE", f"27.2.1 {DEVICE}", False, None)) == "IPHONE"


def test_a_build_or_version_that_fails_its_shape_is_not_kept():
    crash = asc_crashes.parse_crash(apple_text_log())
    crash.version = f"1.0 {DEVICE}"
    r = Report(1, "2026-12-19T10:00:00Z", f"{DEVICE}", "IPHONE", "27.2.1", False, crash, sid="s1")
    [g] = crash_watch.group([r])
    [action] = crash_watch.plan_issues([g], [], [], NOW)
    assert "Quill" not in action["body"] and "| ? | ? | 1 |" in action["body"]
    assert crash_watch._build(DEVICE) == "?" and crash_watch._build("23") == "23"


def test_the_folder_log_keeps_the_day_only(tmp_path):
    (tmp_path / "a.crash").write_text(apple_text_log().replace("Version:             1.0 (23)",
                                                                "Version:             1.0 (23)\nDate/Time:           2026-12-19 09:41:27.00 +0000"))
    code, lines = crash_watch.run_dir(tmp_path, None, TOOL)
    text = "\n".join(lines)
    assert "TFCRASH-1 build=23 when=2026-12-19 form=text" in text and "09:41" not in text


def test_the_signature_keys_survive_the_logs_scrub(tmp_path):
    code, lines = crash_watch.run(BUNDLE, Asc([("23", apple_text_log())]), GitHub(), no_dsym, TOOL, NOW, mode="dry-run")
    sig = next(l for l in lines if l.startswith("TFCRASH-SIG "))
    key = sig.split()[1]
    assert len(key) == 12 and key != "<id>" and f"<!-- tfcrash-key: {key} -->" in "\n".join(lines)


def test_an_artifacts_zip_is_fetched_from_storage_without_the_token(monkeypatch):
    seen = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            seen[self.path] = self.headers.get("Authorization")
            if self.path.endswith("/zip"):
                self.send_response(302)
                self.send_header("Location", f"http://127.0.0.1:{server.server_port}/storage/blob")
                self.end_headers()
            else:
                self.send_response(200)
                self.send_header("Content-Type", "application/zip")
                self.end_headers()
                self.wfile.write(b"PK-bytes")

        def log_message(self, *a):
            pass

    server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        for name in ("NO_PROXY", "no_proxy"):
            monkeypatch.setenv(name, "127.0.0.1,localhost")
        for name in ("HTTP_PROXY", "http_proxy", "HTTPS_PROXY", "https_proxy"):
            monkeypatch.delenv(name, raising=False)
        monkeypatch.setattr(crash_watch, "API_BASE", f"http://127.0.0.1:{server.server_port}")
        gh = crash_watch.github("owner/repo", "made-up-token")
        assert gh("GET", "/actions/artifacts/1/zip", None) == b"PK-bytes"
    finally:
        server.shutdown()
    assert seen["/repos/owner/repo/actions/artifacts/1/zip"] == "Bearer made-up-token"
    assert seen["/storage/blob"] is None  # the storage URL never gets the token


# ---- the workflows ------------------------------------------------------------------------------------------------

def _yaml(name):
    import yaml
    from pathlib import Path
    return yaml.safe_load((Path(__file__).resolve().parents[1] / "workflows" / name).read_text())


def test_reading_crashes_has_its_own_concurrency_group_and_no_checkout_credentials():
    flow = _yaml("testflight.yml")
    group = flow["concurrency"]["group"]
    assert "inputs.mode == 'crashes'" in group and "'testflight-crashes'" in group and "|| 'testflight'" in group
    crashes = flow["jobs"]["crashes"]["steps"]
    assert crashes[0]["uses"].startswith("actions/checkout") and crashes[0]["with"]["persist-credentials"] is False
    watch = _yaml("crash-watch.yml")["jobs"]["watch"]["steps"]
    assert watch[0]["uses"].startswith("actions/checkout") and watch[0]["with"]["persist-credentials"] is False
