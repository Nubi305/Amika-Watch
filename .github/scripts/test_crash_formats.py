"""Every crash format the reader accepts (made-up files: .ips, a Jetsam memory report, the older .crash text, MetricKit's
JSON, KSCrash's JSON), the pattern tag each one gets, a folder of pulled reports (asc_crashes.py --dir) and the
"symbols approximate" flag. Nothing identifying, and no other app's name, reaches the output."""
import json
from datetime import datetime, timezone
from pathlib import Path

import pytest

import asc_crashes
import crash_symbols
import crash_watch
from test_asc_crashes import SECRETS, ips_log, text_log
from test_crash_watch import (BUNDLE, DSYM_DIR, DSYM_UUID, LOAD, NOW, TOOL, Asc, GitHub, apple_text_log,
                              assert_private, no_dsym, with_dsym)

needs_symbolizer = pytest.mark.skipif(TOOL is None, reason="no atos or llvm-symbolizer here")
OTHER_APP = "SecretDiaryPlus"


def jetsam_log(ours_killed=True):
    header = {"bug_type": "298", "timestamp": "2026-12-19 09:00:00.00 +0000", "os_version": "iPhone OS 27.2.1 (24C55)",
              "incident_id": SECRETS["incident"]}
    body = {"crashReporterKey": SECRETS["crash_reporter_key"], "product": "iPhone18,2", "largestProcess": "Amika",
            "processes": [{"name": OTHER_APP, "rpages": 9000, "reason": "vm-pageshortage"},
                          {"name": "Amika", "rpages": 128000, **({"reason": "per-process-limit"} if ours_killed else {})},
                          {"name": "MobileSafari", "rpages": 4000}]}
    return json.dumps(header) + "\n" + json.dumps(body)


def metrickit_payload(uuid=DSYM_UUID, exception_type=6, signal=5, frames=None):
    frames = frames or [("libdispatch.dylib", "00112233-4455-6677-8899-aabbccddeeff", 0x1AF400000, 0x11660),
                        ("libswift_Concurrency.dylib", "00112233-4455-6677-8899-aabbccddeeaa", 0x1B0000000, 0x40),
                        ("Amika", uuid, LOAD, 0x4008), ("Amika", uuid, LOAD, 0x4028)]
    frame = None
    for name, u, load, offset in reversed(frames):
        frame = {"binaryName": name, "binaryUUID": u, "address": load + offset, "offsetIntoBinaryTextSegment": offset,
                 "sampleCount": 1, "subFrames": [frame] if frame else []}
    diag = {"version": "1.0.0",
            "diagnosticMetaData": {"appBuildVersion": "24", "appVersion": "1.0", "osVersion": "iPhone OS 27.2.1 (24C55)",
                                   "deviceType": "iPhone18,2", "regionFormat": "US", "bundleIdentifier": "com.example.amikawatch",
                                   "exceptionType": exception_type, "signal": signal, "exceptionCode": 1,
                                   "terminationReason": "Namespace SIGNAL, Code 5 Trace/BPT trap: 5",
                                   "platformArchitecture": "arm64e"},
            "callStackTree": {"callStackPerThread": True,
                              "callStacks": [{"threadAttributed": False, "callStackRootFrames": []},
                                             {"threadAttributed": True, "callStackRootFrames": [frame]}]}}
    return {"timeStampBegin": "2026-12-19 08:00:00", "crashDiagnostics": [diag]}


def kscrash_report(kind="nsexception"):
    error = {"type": kind, "mach": {"exception": 10, "exception_name": "EXC_CRASH", "code": 0},
             "signal": {"signal": 6, "name": "SIGABRT"}, "reason": "index 3 beyond bounds"}
    if kind == "nsexception":
        error["nsexception"] = {"name": "NSRangeException", "reason": "*** -[__NSArrayM objectAtIndex:]: index 3 beyond bounds"}
    return {"report": {"id": SECRETS["incident"], "timestamp": "2026-12-19T07:00:00Z", "type": "standard"},
            "system": {"CFBundleVersion": "25", "CFBundleExecutable": "Amika", "system_name": "iOS",
                       "system_version": "27.2.1", "machine": "iPhone18,2", "device_app_hash": SECRETS["crash_reporter_key"]},
            "user": {"name": SECRETS["first_name"], "email": SECRETS["email"]},
            "binary_images": [{"image_addr": LOAD, "image_vmaddr": 0x100000000,
                               "name": f"/private/var/containers/Bundle/Application/{SECRETS['container']}/Amika.app/Amika",
                               "uuid": DSYM_UUID},
                              {"image_addr": 0x180000000, "name": "/usr/lib/libobjc.A.dylib",
                               "uuid": "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"}],
            "crash": {"error": error, "threads": [
                {"index": 0, "crashed": True, "backtrace": {"contents": [
                    {"instruction_addr": 0x180000100, "object_name": "libobjc.A.dylib", "symbol_name": "objc_exception_throw",
                     "symbol_addr": 0x1800000F0},
                    {"instruction_addr": LOAD + 0x4008, "object_name": "Amika"},
                    {"instruction_addr": LOAD + 0x4028, "object_name": "Amika"}]}}]}}


def one(text):
    [crash] = asc_crashes.parse_all(text)
    return crash


# ---- each format and its tag ----------------------------------------------------------------------------------------

def test_ips_watchdog():
    crash = one(ips_log())
    assert crash.form == "ips" and crash_watch.pattern(crash) == "watchdog"


def test_text_bad_access():
    crash = one(text_log())
    assert crash.form == "text" and crash.build == "" and crash_watch.pattern(crash) == "bad access"


def test_the_real_crash_shape_is_a_swift_isolation_trap():
    crash = one(apple_text_log())
    assert crash_watch.pattern(crash) == "Swift isolation trap"
    assert crash.process == "Amika"


def test_jetsam_is_a_memory_kill_with_no_stack_and_no_other_app_named():
    crash = one(jetsam_log())
    assert crash_watch.pattern(crash) == "memory kill" and crash.frames == []
    lines = asc_crashes.render(crash)
    text = "\n".join(lines)
    assert "jetsam reason=per-process-limit resident=2000 MB largest process: this app" in text
    assert "memory kill (a Jetsam report has no stack)" in text
    assert OTHER_APP not in text and "MobileSafari" not in text and "vm-pageshortage" not in text
    assert crash_watch.signature(crash) == "JetsamEvent | Amika (no stack)"
    assert asc_crashes.parse_all(jetsam_log(ours_killed=False)) == []
    assert_private(text)


def test_metrickit_payload_reads_the_attributed_thread():
    [crash] = asc_crashes.parse_all(json.dumps(metrickit_payload()))
    assert crash.form == "metrickit" and crash.exception == "EXC_BREAKPOINT" and crash.signal == "SIGTRAP"
    assert crash.build == "24" and [f.image for f in crash.frames] == ["libdispatch.dylib", "libswift_Concurrency.dylib", "Amika", "Amika"]
    assert crash.frames[2].own and crash.frames[2].address == LOAD + 0x4008
    assert crash.images["Amika"].uuid == DSYM_UUID.replace("-", "").lower() and crash.images["Amika"].load == LOAD
    # one diagnostic alone, as MXCrashDiagnostic.jsonRepresentation() gives it
    single = metrickit_payload()["crashDiagnostics"][0]
    assert one(json.dumps(single)).exception == "EXC_BREAKPOINT"
    text = "\n".join(asc_crashes.render(crash))
    assert "US" not in text.split() and "com.example.amikawatch" not in text


def test_metrickit_runtime_failure_and_bad_access_tags():
    runtime = metrickit_payload(frames=[("libswiftCore.dylib", "00112233-4455-6677-8899-aabbccddee00", 0x190000000, 8)])
    runtime["crashDiagnostics"][0]["diagnosticMetaData"]["terminationReason"] = "Namespace SIGNAL, Code 5 Trace/BPT trap: 5"
    [crash] = asc_crashes.parse_all(json.dumps(runtime))
    crash.frames[0].symbol = "_assertionFailure(_:_:file:line:flags:) + 8"   # as the symbolizer names it
    assert crash_watch.pattern(crash) == "Swift runtime failure"
    [bad] = asc_crashes.parse_all(json.dumps(metrickit_payload(exception_type=1, signal=11,
                                                                frames=[("Amika", DSYM_UUID, LOAD, 0x4008)])))
    assert bad.exception == "EXC_BAD_ACCESS" and bad.signal == "SIGSEGV" and crash_watch.pattern(bad) == "bad access"


def test_kscrash_objc_and_cpp_exceptions():
    crash = one(json.dumps(kscrash_report()))
    assert crash.form == "kscrash" and crash.build == "25" and crash.process == "Amika"
    assert crash_watch.pattern(crash) == "C++/ObjC exception"
    text = "\n".join(asc_crashes.render(crash))
    assert "exception reason: NSRangeException (its message is not printed)" in text and "beyond bounds" not in text
    assert "0 libobjc.A.dylib objc_exception_throw + 16" in text and "1 Amika 0x104f54000 + 16392" in text
    assert_private(text)
    cpp = kscrash_report("cpp_exception")
    cpp["crash"]["error"]["cpp_exception"] = {"name": "std::runtime_error"}
    cpp["crash"]["threads"][0]["backtrace"]["contents"][0]["symbol_name"] = "__cxa_throw"
    assert crash_watch.pattern(one(json.dumps(cpp))) == "C++/ObjC exception"


def test_unreadable_and_empty():
    assert asc_crashes.parse_all("") == [] and asc_crashes.parse_all("hello\nworld") == []
    assert crash_watch.pattern(None) == "unreadable"


# ---- a folder of pulled reports -------------------------------------------------------------------------------------

def pulled_folder(tmp_path):
    folder = tmp_path / "crashes"
    (folder / "Retired").mkdir(parents=True)
    device = SECRETS["device_name"].replace("'", "")
    (folder / f"Amika-2026-12-19-{device}.ips").write_text(ips_log())
    (folder / "Retired" / "Amika-2026-12-18.crash").write_text(apple_text_log())
    (folder / "JetsamEvent-2026-12-19.ips").write_text(jetsam_log())
    (folder / f"{OTHER_APP}-2026-12-19.ips").write_text(ips_log().replace("AmikaPhone", OTHER_APP))
    (folder / "metrickit.json").write_text(json.dumps(metrickit_payload()))
    (folder / "kscrash.json").write_text(json.dumps(kscrash_report()))
    (folder / "notes.txt").write_text("not a report")
    return folder, device


@needs_symbolizer
def test_dir_symbolicates_and_groups_the_apps_reports_only(tmp_path):
    folder, device = pulled_folder(tmp_path)
    code, lines = crash_watch.run_dir(folder, DSYM_DIR, TOOL)
    text = "\n".join(lines)
    assert code == 0 and lines[0] == "TFCRASH-COUNT 5 report(s) of the app in the folder"
    assert OTHER_APP not in text and device not in text and "Amika-2026" not in text
    sigs = [l for l in lines if l.startswith("TFCRASH-SIG")]
    assert len(sigs) == 5
    assert any("[Swift isolation trap]" in s and "PhoneHerMind_prepareIfReady | BrainMindModel_stream" in s for s in sigs)
    assert any("[memory kill]" in s and "JetsamEvent | Amika (no stack)" in s for s in sigs)
    assert any("[C++/ObjC exception]" in s and "builds=25:1" in s for s in sigs)
    assert any("[watchdog]" in s for s in sigs)
    assert "PhoneHerMind_prepareIfReady (Amika.c:1) [dSYM]" in text      # MetricKit's frames, symbolicated by UUID
    assert_private(text)


def test_dir_via_asc_crashes_cli(tmp_path, capsys):
    folder, _ = pulled_folder(tmp_path)
    assert asc_crashes.main(["--dir", str(folder)]) == 0
    out = capsys.readouterr().out
    assert "TFCRASH-COUNT 5" in out and "symbols: as in Apple's log: no --dsym folder given" in out
    assert asc_crashes.main(["--dir", str(tmp_path / "empty-missing")]) == 2


# ---- symbols approximate --------------------------------------------------------------------------------------------

def test_a_uuid_mismatch_is_flagged_in_the_issue():
    gh = GitHub()
    other = "11111111-2222-3333-4444-555555555555"
    crash_watch.run(BUNDLE, Asc([("23", apple_text_log(uuid=other))]), gh, with_dsym,
                    TOOL or ("llvm", "/nonexistent"), NOW, mode="apply")
    [issue] = gh.issues
    assert issue["title"].startswith("[Swift isolation trap] EXC_BREAKPOINT (SIGTRAP) | Amika+16392")
    assert "**Symbols approximate:** no dSYM of the build matched the crashed binary's UUID" in issue["body"]
    assert "symbols approximate: no dSYM of build 23 has the UUID of Amika" in issue["body"]
    # a later crash with a matching dSYM does not hide that the earlier frames were approximate
    gh2 = GitHub()
    crash_watch.run(BUNDLE, Asc([("23", apple_text_log())]), gh2, no_dsym, TOOL, NOW, mode="apply")
    assert "Symbols approximate" not in gh2.issues[0]["body"]


# ---- the issue holds nothing from the device (the lead's list) --------------------------------------------------------

FAKE = {  # made-up values, one per field the lead named (R-001: test data is made up)
    "incident": "D3ADBEEF-0000-4000-8000-00000000F00D",
    "vendor": "5EED5EED-1111-4111-8111-111111111111",
    "team": "Z9Y8X7W6V5",
    "cohort": "8f3a2c1d9e7b4a60",
    "udid": "00008150-001C0FFEE0DE5EED",
    "serial": "Q1W2E3R4T5Y6",
    "timestamp": "2026-12-19 09:41:27.33 +0000",
    "time_of_day": "09:41",
}


def leaky_ips() -> str:
    """An .ips whose every string field, frame symbols and image paths included, holds one of the fake values."""
    ids = f"{FAKE['incident']} {FAKE['vendor']} {FAKE['team']} {FAKE['cohort']} {FAKE['udid']} {FAKE['serial']}"
    header = {"app_name": "Amika", "app_version": "1.0", "build_version": "23", "timestamp": FAKE["timestamp"],
              "bug_type": "309", "os_version": "iPhone OS 27.2.1 (24C55)", "incident_id": FAKE["incident"],
              "slice_uuid": FAKE["incident"], "bundleID": "com.example.amikawatch"}
    path = f"/private/var/containers/Bundle/Application/{FAKE['vendor']}/Amika.app/Amika"
    body = {"incident": FAKE["incident"], "crashReporterKey": FAKE["udid"], "deviceIdentifierForVendor": FAKE["vendor"],
            "codeSigningTeamID": FAKE["team"], "teamID": FAKE["team"], "serialNumber": FAKE["serial"],
            "udid": FAKE["udid"], "captureTime": FAKE["timestamp"], "procName": "Amika", "procPath": path,
            "trialInfo": {"rollouts": [{"rolloutId": FAKE["cohort"], "deploymentId": 240000001}],
                          "experiments": [{"treatmentId": FAKE["cohort"], "experimentId": FAKE["cohort"]}]},
            "exception": {"type": "EXC_BREAKPOINT", "signal": "SIGTRAP", "codes": f"0x1, {FAKE['serial']}"},
            "termination": {"namespace": "SIGNAL", "code": 5, "indicator": "Trace/BPT trap: 5",
                            "reasons": [f"team {FAKE['team']} device {FAKE['udid']} at {FAKE['timestamp']}"]},
            "asi": {"libswiftCore.dylib": [f"Fatal error for {ids}"]},
            "faultingThread": 0,
            "threads": [{"queue": f"com.apple.main-thread {FAKE['vendor']}", "frames": [
                {"imageIndex": 1, "symbol": "_dispatch_assert_queue_fail"},
                {"imageIndex": 2, "symbol": "swift_task_isCurrentExecutorWithFlagsImpl"},
                {"imageIndex": 0, "symbol": f"closure #1 in PhoneHerMind.prepareIfReady() {ids}", "imageOffset": 40},
                {"imageIndex": 0, "symbol": f"BrainMindModel.stream(_:) at {FAKE['timestamp']}", "imageOffset": 80},
                {"imageIndex": 0, "imageOffset": 120}]}],
            "usedImages": [{"name": "Amika", "path": path, "uuid": FAKE["incident"], "base": LOAD},
                           {"name": "libdispatch.dylib", "path": "/usr/lib/system/libdispatch.dylib", "base": 0x1AF400000},
                           {"name": "libswift_Concurrency.dylib", "path": "/usr/lib/swift/libswift_Concurrency.dylib",
                            "base": 0x1B0000000}]}
    return json.dumps(header) + "\n" + json.dumps(body)


def leak_check_issue():
    class LeakyAsc(Asc):
        def __call__(self, path):
            out = super().__call__(path)
            if "/betaFeedbackCrashSubmissions?" in path:
                for d in out["data"]:
                    d["attributes"]["createdDate"] = "2026-12-19T09:41:27.330Z"
            return out
    gh = GitHub()
    code, lines = crash_watch.run(BUNDLE, LeakyAsc([("23", leaky_ips())]), gh, no_dsym, TOOL, NOW, mode="apply")
    [issue] = gh.issues
    comment_gh = GitHub(issues=[dict(issue, state="open")])
    again = LeakyAsc([("24", leaky_ips())])
    crash_watch.run(BUNDLE, again, comment_gh, no_dsym, TOOL, NOW, mode="dry-run")
    code2, dry = crash_watch.run(BUNDLE, LeakyAsc([("23", leaky_ips())]), GitHub(), no_dsym, TOOL, NOW)
    return issue, lines, dry


def test_no_device_value_reaches_the_issue_or_its_dry_run():
    issue, lines, dry = leak_check_issue()
    written = issue["title"] + "\n" + issue["body"]
    printed = "\n".join(l for l in dry if l.startswith("TFCRASH-ISSUE"))
    log = "\n".join(dry)  # the job's whole log: public too
    assert "TFCRASH-1 build=23 when=2026-12-19 device=IPHONE os=27.2.1" in log
    for where in (written, printed, log):
        for name, value in FAKE.items():
            assert value not in where, name
        assert "Bundle/Application" not in where and "com.example" not in where
    # what it does hold: the signature, kind, frames, build and version, count, first and last day
    assert issue["title"].startswith("[Swift isolation trap] EXC_BREAKPOINT")
    assert "| 23 | 1.0 | 1 |" in issue["body"] and "**First seen:** 2026-12-19. **Last seen:** 2026-12-19." in issue["body"]
    assert "PhoneHerMind.prepareIfReady()" in issue["body"]
    assert "**Devices:** IPHONE iOS 27.2.1." in issue["body"]
    assert "TFCRASH-ISSUE-TITLE [Swift isolation trap]" in printed and "TFCRASH-ISSUE-BODY | **Total:** 1." in printed
