"""crash_watch.py against a made-up App Store Connect, a made-up GitHub and a tiny real dSYM (testdata/crash_watch,
built from three C functions with clang, ld64.lld and dsymutil): it symbolicates only when the UUID matches and says so
when it does not, groups crashes by signature, opens one issue per new signature, comments on a known one, reopens a
closed one that comes back, closes one once a newer build has been quiet for 3 days, writes nothing in dry-run, and no
name, address, device name, identifier or comment text reaches the log or an issue. The date is fixed (R-024)."""
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path

import pytest

import asc_crashes
import crash_symbols
import crash_watch
from test_asc_crashes import BUNDLE, SECRETS, ips_log, text_log

NOW = datetime(2026, 12, 20, 12, 0, tzinfo=timezone.utc)
DSYM_DIR = Path(__file__).parent / "testdata" / "crash_watch"
DSYM_UUID = "4C4C4440-5555-3144-A110-FB87782FF5C8"
LOAD = 0x104F54000

COMMENT = (f"crashed when I asked about my sister, I'm {SECRETS['first_name']} {SECRETS['last_name']}, "
           f"{SECRETS['email']}, {SECRETS['phone']}, private words xyzzy")


def apple_text_log(uuid=DSYM_UUID, exception="EXC_BREAKPOINT (SIGTRAP)"):
    """The text form App Store Connect served for the real crash, with made-up identifying fields."""
    return f"""Incident Identifier: {SECRETS['incident']}
CrashReporter Key:   {SECRETS['crash_reporter_key']}
Hardware Model:      iPhone18,2
Device Name:         {SECRETS['device_name']}
Process:             Amika [4242]
Version:             1.0 (23)
Path:                /private/var/containers/Bundle/Application/{SECRETS['container']}/Amika.app/Amika
OS Version:          iPhone OS 27.2.1 (24C55)

Exception Type:  {exception}
Exception Codes: 0x0000000000000001, 0x00000001af411660
Termination Reason: SIGNAL 5 Trace/BPT trap: 5

Thread 1 Crashed:
0   libdispatch.dylib             0x00000001af411660 _dispatch_assert_queue_fail + 120
1   Amika                         0x{LOAD + 0x4008:016x} 0x104f54000 + 16392
2   Amika                         0x{LOAD + 0x4028:016x} 0x104f54000 + 16424
3   Amika                         0x{LOAD + 0x4048:016x} main + 4 (Amika.c:3)
4   libswift_Concurrency.dylib    0x00000001b0000000 swift_task_isCurrentExecutorWithFlagsImpl + 356

Binary Images:
       0x104f54000 -        0x10591ffff Amika arm64  <{uuid.replace('-', '').lower()}> /private/var/containers/Bundle/Application/{SECRETS['container']}/Amika.app/Amika
       0x1af400000 -        0x1af4fffff libdispatch.dylib arm64e  <00112233445566778899aabbccddeeff> /usr/lib/system/libdispatch.dylib
"""


class Asc:
    def __init__(self, logs, shipped=None, comment=COMMENT):
        self.logs, self.comment = logs, comment
        self.shipped = shipped if shipped is not None else [
            {"attributes": {"version": "23", "uploadedDate": "2026-12-10T00:00:00Z", "processingState": "VALID"}}]

    def __call__(self, path):
        if path.startswith("/v1/apps?"):
            return {"data": [{"id": SECRETS["app_id"], "attributes": {"bundleId": BUNDLE}}]}
        if "/betaFeedbackCrashSubmissions?" in path:
            data = [{"type": "betaFeedbackCrashSubmissions", "id": f"{SECRETS['submission_id']}-b{build}-{i}",
                     "attributes": {"createdDate": f"2026-12-19T10:0{i}:00Z", "comment": self.comment,
                                    "email": SECRETS["email"], "deviceModel": "iPhone18,2", "deviceFamily": "IPHONE",
                                    "osVersion": "27.2.1", "appPlatform": "IOS"},
                     "relationships": {"build": {"data": {"type": "builds", "id": f"b{build}"}}}}
                    for i, (build, _) in enumerate(self.logs)]
            included = [{"type": "builds", "id": f"b{build}", "attributes": {"version": build}} for build, _ in self.logs]
            return {"data": data, "included": included}
        if "/crashLog?" in path:
            i = int(path.split("/")[3].rsplit("-", 1)[1])
            return {"data": {"attributes": {"logText": self.logs[i][1]}}}
        if path.startswith("/v1/builds?"):
            return {"data": self.shipped}
        raise AssertionError(path)


class GitHub:
    def __init__(self, issues=None, label=True):
        self.issues = issues or []
        self.label = label
        self.writes = []

    def __call__(self, method, path, body):
        if method != "GET":
            self.writes.append((method, path, body))
        if method == "GET" and path.startswith("/issues?"):
            return [dict(i) for i in self.issues] if "page=1" in path else []
        if method == "GET" and path == "/labels/crash":
            if not self.label:
                raise crash_watch.GitHubError(404)
            return {"name": "crash"}
        if method == "POST" and path == "/labels":
            self.label = True
            return {}
        if method == "POST" and path == "/issues":
            number = 100 + len(self.issues)
            self.issues.append({"number": number, "state": "open", "title": body["title"], "body": body["body"],
                                "user": {"login": "github-actions[bot]"}})
            return {"number": number}
        if method == "PATCH" and path.startswith("/issues/"):
            issue = next(i for i in self.issues if i["number"] == int(path.rsplit("/", 1)[1]))
            issue.update(body)
            return issue
        if method == "POST" and path.endswith("/comments"):
            return {}
        raise AssertionError((method, path))


def with_dsym(build):
    return crash_symbols.find_dsyms(DSYM_DIR), ""


def no_dsym(build):
    return [], f"run for build {build} kept no dSYM artifact"


TOOL = crash_symbols.symbolizer()
needs_symbolizer = pytest.mark.skipif(TOOL is None, reason="no atos or llvm-symbolizer here")


def everything_written(lines, gh):
    return "\n".join(lines) + "\n" + json.dumps(gh.writes) + "\n" + json.dumps(gh.issues)


def assert_private(text):
    for name, value in SECRETS.items():
        assert value not in text, name
    assert "Pat" not in text and "xyzzy" not in text and "sister" not in text
    assert SECRETS["email"].split("@")[0] not in text


def test_the_dsym_fixture_reads_as_mach_o():
    [dsym] = crash_symbols.find_dsyms(DSYM_DIR)
    [sl] = dsym.slices
    assert sl.uuid == DSYM_UUID.replace("-", "").lower() and sl.text_vmaddr == 0x100000000
    assert crash_symbols.match([dsym], "0" * 32) is None


@needs_symbolizer
def test_matching_uuid_symbolicates_the_own_frames():
    gh = GitHub()
    code, lines = crash_watch.run(BUNDLE, Asc([("23", apple_text_log())]), gh, with_dsym, TOOL, NOW, mode="apply")
    text = "\n".join(lines)
    assert code == 0
    assert "TFCRASH-1   1 Amika PhoneHerMind_prepareIfReady (Amika.c:1) [dSYM]" in text
    assert "TFCRASH-1   2 Amika BrainMindModel_stream (Amika.c:2) [dSYM]" in text
    assert "TFCRASH-1 symbols: 3 frame(s) from build 23's dSYM (UUID matched)" in text
    assert "TFCRASH-1   3 Amika main (Amika.c:3) [dSYM]" in text
    assert "TFCRASH-SIG" in text and "EXC_BREAKPOINT (SIGTRAP) | PhoneHerMind_prepareIfReady | BrainMindModel_stream | main" in text
    assert "TFCRASH-ISSUE opened #100 (1 crash(es)): [Swift isolation trap] EXC_BREAKPOINT (SIGTRAP) | PhoneHerMind_prepareIfReady" in text
    [issue] = gh.issues
    assert "| 23 | 1.0 | 1 |" in issue["body"] and "**First seen:** 2026-12-19. **Last seen:** 2026-12-19." in issue["body"]
    assert "**Devices:** IPHONE iOS 27.2.1." in issue["body"] and "comment" not in issue["body"]
    assert "10:00" not in issue["body"]  # the day only, never the time
    assert ("POST", "/issues", gh.writes[-1][2]) == gh.writes[-1] and gh.writes[-1][2]["labels"] == ["crash"]
    assert_private(everything_written(lines, gh))


def test_a_uuid_that_does_not_match_is_said_and_no_symbol_is_guessed():
    other = "11111111-2222-3333-4444-555555555555"
    code, lines = crash_watch.run(BUNDLE, Asc([("23", apple_text_log(uuid=other))]), GitHub(), with_dsym,
                                  TOOL or ("llvm", "/nonexistent"), NOW, mode="off")
    text = "\n".join(lines)
    assert "no dSYM of build 23 has the UUID of Amika" in text and "not symbolicated here (1 dSYM(s) checked)" in text
    assert "1 Amika 0x104f54000 + 16392 (not symbolicated)" in text
    assert "[dSYM]" not in text and "PhoneHerMind_prepareIfReady" not in text
    assert "EXC_BREAKPOINT (SIGTRAP) | Amika+16392 | Amika+16424 | main" in text


def test_no_dsym_artifact_is_said():
    code, lines = crash_watch.run(BUNDLE, Asc([("23", apple_text_log())]), GitHub(), no_dsym, TOOL, NOW, mode="off")
    assert "TFCRASH-1 symbols: as in Apple's log: run for build 23 kept no dSYM artifact" in "\n".join(lines)


def test_crashes_group_by_signature_and_count_per_build():
    logs = [("24", apple_text_log()), ("23", apple_text_log()), ("23", ips_log()), ("23", text_log())]
    gh = GitHub(label=False)
    code, lines = crash_watch.run(BUNDLE, Asc(logs), gh, no_dsym, TOOL, NOW, mode="apply")
    sigs = [l for l in lines if l.startswith("TFCRASH-SIG")]
    assert len(sigs) == 3
    assert any("count=2 builds=23:1, 24:1 EXC_BREAKPOINT (SIGTRAP) | Amika+16392" in s for s in sigs)
    assert ("POST", "/labels", gh.writes[0][2]) == gh.writes[0]  # the label is made first, once
    assert len([w for w in gh.writes if w[1] == "/issues"]) == 3
    assert_private(everything_written(lines, gh))


def test_dry_run_writes_nothing_and_says_what_it_would_do():
    gh = GitHub()
    code, lines = crash_watch.run(BUNDLE, Asc([("23", apple_text_log())]), gh, no_dsym, TOOL, NOW)
    assert gh.writes == []
    assert any(l.startswith("TFCRASH-ISSUE would open (1 crash(es)): [Swift isolation trap] EXC_BREAKPOINT") for l in lines)


def test_a_known_signature_gets_a_comment_once_and_a_closed_one_reopens():
    gh = GitHub()
    asc = Asc([("23", apple_text_log())])
    crash_watch.run(BUNDLE, asc, gh, no_dsym, TOOL, NOW, mode="apply")
    gh.writes.clear()
    # the same crash again: nothing to write
    code, lines = crash_watch.run(BUNDLE, asc, gh, no_dsym, TOOL, NOW, mode="apply")
    assert gh.writes == [] and "TFCRASH-ISSUE nothing to write" in lines
    # a new crash of the same signature from build 24
    code, lines = crash_watch.run(BUNDLE, Asc([("23", apple_text_log()), ("24", apple_text_log())]), gh, no_dsym,
                                  TOOL, NOW, mode="apply")
    comment = [w for w in gh.writes if w[1].endswith("/comments")]
    assert len(comment) == 1 and "from build 24; 2 in all." in comment[0][2]["body"]
    assert "| 24 | 1.0 | 1 |" in gh.issues[0]["body"]
    # closed, then it comes back
    gh.issues[0]["state"] = "closed"
    gh.writes.clear()
    later = Asc([("23", apple_text_log())])
    later.logs = [("25", apple_text_log())]
    code, lines = crash_watch.run(BUNDLE, later, gh, no_dsym, TOOL, NOW, mode="apply")
    assert gh.issues[0]["state"] == "open"
    assert any("It came back" in w[2]["body"] for w in gh.writes if w[1].endswith("/comments"))
    assert_private(everything_written(lines, gh))


def test_an_issue_closes_once_a_newer_build_was_quiet_for_three_days():
    gh = GitHub()
    crash_watch.run(BUNDLE, Asc([("23", apple_text_log())]), gh, no_dsym, TOOL, NOW, mode="apply")
    gh.writes.clear()
    shipped = [{"attributes": {"version": "24", "uploadedDate": "2026-12-18T12:00:01Z", "processingState": "VALID"}},
               {"attributes": {"version": "23", "uploadedDate": "2026-12-10T00:00:00Z", "processingState": "VALID"}}]
    # build 24 is 2 days and 23:59:59 old: not yet
    code, lines = crash_watch.run(BUNDLE, Asc([], shipped), gh, no_dsym, TOOL, NOW, mode="apply")
    assert gh.writes == [] and gh.issues[0]["state"] == "open"
    shipped[0]["attributes"]["uploadedDate"] = "2026-12-17T12:00:00Z"
    code, lines = crash_watch.run(BUNDLE, Asc([], shipped), gh, no_dsym, TOOL, NOW, mode="apply")
    assert gh.issues[0]["state"] == "closed"
    assert any(l.startswith("TFCRASH-ISSUE closed #100: Build 24 has been on TestFlight for 3 days") for l in lines)
    # a build still processing does not count
    gh2 = GitHub()
    crash_watch.run(BUNDLE, Asc([("23", apple_text_log())]), gh2, no_dsym, TOOL, NOW, mode="apply")
    shipped[0]["attributes"]["processingState"] = "PROCESSING"
    crash_watch.run(BUNDLE, Asc([], shipped), gh2, no_dsym, TOOL, NOW, mode="apply")
    assert gh2.issues[0]["state"] == "open"


def test_no_crash_at_all():
    code, lines = crash_watch.run(BUNDLE, Asc([]), GitHub(), no_dsym, TOOL, NOW)
    assert code == 0 and lines[0] == "TFCRASH-NONE no crash shared from TestFlight for this app"


def test_fake_atos_gets_the_load_address_and_frame_addresses(tmp_path):
    atos = tmp_path / "atos"
    atos.write_text("#!/bin/sh\necho \"$@\" > \"$(dirname \"$0\")/args\"\necho 'A.f() (A.swift:3)'\necho 0x1\n")
    atos.chmod(0o755)
    [dsym] = crash_symbols.find_dsyms(DSYM_DIR)
    names = crash_symbols.symbolize(("atos", str(atos)), dsym, dsym.slices[0], LOAD, [LOAD + 8, LOAD + 16])
    assert names == ["A.f() (A.swift:3)", None]
    args = (tmp_path / "args").read_text().split()
    assert args[:2] == ["-arch", "arm64"] and args[4:6] == ["-l", hex(LOAD)] and args[6:] == [hex(LOAD + 8), hex(LOAD + 16)]


def test_artifact_zip_paths_cannot_leave_the_folder(tmp_path):
    import io
    import zipfile
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("../../escape.txt", "x")
        for f in DSYM_DIR.rglob("*"):
            if f.is_file():
                z.write(f, str(f.relative_to(DSYM_DIR)))

    def gh(method, path, body):
        if "/workflows/" in path:
            return {"workflow_runs": [{"id": 7, "run_number": 23}]}
        if path.startswith("/actions/runs/7/artifacts"):
            return {"artifacts": [{"id": 9, "name": "Amika-iOS-dSYM", "expired": False}]}
        if path == "/actions/artifacts/9/zip":
            return buf.getvalue()
        raise AssertionError(path)
    dsyms_for = crash_watch.dsyms_from_runs(gh, tmp_path / "work")
    found, why = dsyms_for("23")
    assert len(found) == 1 and why == ""
    assert not (tmp_path / "escape.txt").exists() and not list(tmp_path.rglob("escape.txt"))
    assert dsyms_for("99")[1] == "no testflight.yml run numbered 99 (the build number is that run's number)"


def _workflow():
    import yaml
    data = yaml.safe_load((Path(__file__).resolve().parents[1] / "workflows" / "crash-watch.yml").read_text())
    data["on"] = data.pop(True, data.get("on"))
    return data


def test_the_workflow_runs_every_6_hours_and_by_hand_on_linux_and_uploads_nothing():
    import yaml
    wf = _workflow()
    assert set(wf["on"]) == {"schedule", "workflow_dispatch"}
    assert wf["on"]["schedule"] == [{"cron": "23 */6 * * *"}]
    assert wf["on"]["workflow_dispatch"]["inputs"]["issues"]["default"] == "dry-run"
    job = wf["jobs"]["watch"]
    assert job["runs-on"].startswith("ubuntu") and job["permissions"] == {"contents": "read", "actions": "read", "issues": "write"}
    text = yaml.safe_dump(job)
    assert "upload-artifact" not in text and "crash_watch.py" in text
    step = next(s for s in job["steps"] if s.get("name", "").startswith("Crashes, symbols"))
    assert step["env"]["ISSUES"] == "${{ github.event_name == 'schedule' && 'apply' || inputs.issues }}"
    last = job["steps"][-1]
    assert last["if"] == "always()" and last["run"].strip() == 'rm -f "$RUNNER_TEMP/AuthKey.p8"'
    assert wf["concurrency"] == {"group": "crash-watch", "cancel-in-progress": False}


def test_the_workflow_writes_the_key_as_testflight_does():
    import yaml
    tf = yaml.safe_load((Path(__file__).resolve().parents[1] / "workflows" / "testflight.yml").read_text())
    key = "API key (written to the runner's temp folder, removed at the end)"
    ours = next(s for s in _workflow()["jobs"]["watch"]["steps"] if s.get("name") == key)
    theirs = next(s for s in tf["jobs"]["testers"]["steps"] if s.get("name") == key)
    assert ours["run"] == theirs["run"]
