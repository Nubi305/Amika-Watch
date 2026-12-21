"""asc_crashes.py against a made-up App Store Connect (no network) and made-up crash logs, both forms: it prints the
build, the time, the exception, the termination reason, the crashed thread with the app's frames first and the
comment, says TFCRASH-NONE when nothing was shared, and lets no identifying field of the person or their device reach
the output."""
import json

import asc_crashes

BUNDLE = "com.example.amikawatch"

# Made-up identifying values, each of which must never be printed.
SECRETS = {
    "email": "pat.sample@example.org",
    "incident": "4F1C2B3A-1111-2222-3333-444455556666",
    "crash_reporter_key": "0a1b2c3d4e5f60718293a4b5c6d7e8f901234567",
    "udid": "00008150-001A2B3C4D5E6F70",
    "device_name": "Pat's iPhone",
    "serial": "F2LXK0ABCDEF",
    "ip": "192.168.44.17",
    "container": "9E8D7C6B-AAAA-BBBB-CCCC-DDDDEEEEFFFF",
    "tester_id": "tester-7f3e",
    "submission_id": "sub-abc123",
    "app_id": "app-998877",
    "build_id": "build-xyz",
    "phone": "+1 305 555 0142",
    "first_name": "Pat",
    "last_name": "Sample",
}


def ips_log() -> str:
    header = {"app_name": "AmikaPhone", "timestamp": "2026-12-20 10:01:02.00 +0000", "app_version": "1.0",
              "bug_type": "309", "os_version": "iPhone OS 27.2.1 (24C55)", "incident_id": SECRETS["incident"],
              "name": "AmikaPhone", "slice_uuid": "ABCDEF01-2345-6789-ABCD-EF0123456789"}
    app_path = f"/private/var/containers/Bundle/Application/{SECRETS['container']}/AmikaPhone.app/AmikaPhone"
    body = {
        "incident": SECRETS["incident"], "crashReporterKey": SECRETS["crash_reporter_key"],
        "deviceIdentifierForVendor": SECRETS["container"], "udid": SECRETS["udid"], "serialNumber": SECRETS["serial"],
        "deviceName": SECRETS["device_name"], "ipAddress": SECRETS["ip"], "procName": "AmikaPhone",
        "procPath": app_path, "modelCode": "iPhone18,2",
        "osVersion": {"train": "iPhone OS 27.2.1", "build": "24C55"},
        "exception": {"type": "EXC_CRASH", "signal": "SIGKILL", "codes": "0x0000000000000000, 0x0000000000000000"},
        "termination": {"namespace": "FRONTBOARD", "code": 2343432205, "indicator": "watchdog",
                        "reasons": ["scene-create watchdog transgression: app exhausted real (wall clock) time "
                                    f"allowance of 10.00 seconds, device {SECRETS['udid']}"]},
        "faultingThread": 0,
        "threads": [{"queue": "com.apple.main-thread", "frames": [
            {"imageIndex": 1, "symbol": "mach_msg2_trap"},
            {"imageIndex": 2, "symbol": "MindLlama.load(model:)"},
            {"imageIndex": 0, "symbol": "AmikaPhoneApp.init()"},
            {"imageIndex": 1, "imageOffset": 4242},
        ]}],
        "usedImages": [
            {"name": "AmikaPhone", "path": app_path, "uuid": "ABCDEF01-2345-6789-ABCD-EF0123456789"},
            {"name": "libsystem_kernel.dylib", "path": "/usr/lib/system/libsystem_kernel.dylib"},
            {"name": "llama", "path": f"/private/var/containers/Bundle/Application/{SECRETS['container']}/AmikaPhone.app/Frameworks/llama.framework/llama"},
        ],
    }
    return json.dumps(header) + "\n" + json.dumps(body, indent=2)


def text_log() -> str:
    return f"""Incident Identifier: {SECRETS['incident']}
CrashReporter Key:   {SECRETS['crash_reporter_key']}
Hardware Model:      iPhone18,2
Device Name:         {SECRETS['device_name']}
Serial Number:       {SECRETS['serial']}
Process:             AmikaPhone [812]
Path:                /private/var/containers/Bundle/Application/{SECRETS['container']}/AmikaPhone.app/AmikaPhone
Identifier:          com.example.amikawatch
Date/Time:           2026-12-20 10:05:06.000 +0000
OS Version:          iPhone OS 27.2.1 (24C55)

Exception Type:  EXC_BAD_ACCESS (SIGSEGV)
Exception Subtype: KERN_INVALID_ADDRESS at 0x0000000000000010
Exception Codes: 0x0000000000000001, 0x0000000000000010
Termination Reason: SIGNAL 11 Segmentation fault: 11 from {SECRETS['ip']}
Triggered by Thread:  3

Thread 0:
0   libsystem_kernel.dylib        0x00000001e1a2b3c4 mach_msg2_trap + 8

Thread 3 Crashed:
0   libswiftCore.dylib            0x0000000191a2b3c4 swift_release + 32
1   AmikaCore                     0x0000000101a2b3c4 MemoryStore.save(_:) + 120 (MemoryStore.swift:88)
2   AmikaPhone                    0x0000000100a2b3c4 PhoneTurn.run() + 44 (PhoneTurn.swift:12)
3   libdispatch.dylib             0x0000000191a2b3c4 _dispatch_call_block_and_release + 32

Thread 3 crashed with ARM Thread State (64-bit):
    x0: 0x0000000000000000

Binary Images:
       0x100a00000 -        0x100bfffff AmikaPhone arm64  <abcdef0123456789abcdef0123456789> /private/var/containers/Bundle/Application/{SECRETS['container']}/AmikaPhone.app/AmikaPhone
       0x191a00000 -        0x191bfffff libswiftCore.dylib arm64e  <00112233445566778899aabbccddeeff> /usr/lib/swift/libswiftCore.dylib
"""


class FakeAsc:
    def __init__(self, logs, comment=None):
        self.logs = logs
        self.comment = comment
        self.paths = []

    def __call__(self, path):
        self.paths.append(path)
        if path.startswith("/v1/apps?"):
            return {"data": [{"id": SECRETS["app_id"], "attributes": {"bundleId": BUNDLE}}]}
        if "/betaFeedbackCrashSubmissions?" in path:
            data = [{"type": "betaFeedbackCrashSubmissions", "id": f"{SECRETS['submission_id']}-{i}",
                     "attributes": {"createdDate": f"2026-12-20T10:0{i}:00Z", "comment": self.comment,
                                    "email": SECRETS["email"], "deviceModel": "iPhone18,2", "deviceFamily": "IPHONE",
                                    "osVersion": "27.2.1", "appPlatform": "IOS", "timeZone": "America/New_York",
                                    "locale": "en-US"},
                     "relationships": {"build": {"data": {"type": "builds", "id": SECRETS["build_id"]}},
                                       "tester": {"data": {"type": "betaTesters", "id": SECRETS["tester_id"]}}}}
                    for i in range(len(self.logs))]
            included = [{"type": "builds", "id": SECRETS["build_id"], "attributes": {"version": "28"}},
                        {"type": "betaTesters", "id": SECRETS["tester_id"],
                         "attributes": {"firstName": SECRETS["first_name"], "lastName": SECRETS["last_name"]}}] if data else []
            return {"data": data, "included": included}
        if path.endswith("/crashLog?fields[betaCrashLogs]=logText"):
            i = int(path.split("/")[3].rsplit("-", 1)[1])
            return {"data": {"type": "betaCrashLogs", "id": "log", "attributes": {"logText": self.logs[i]}}}
        raise AssertionError(f"unexpected call {path}")


def assert_private(lines):
    text = "\n".join(lines)
    for name, value in SECRETS.items():
        assert value not in text, name
    assert "Pat" not in text


def test_no_crash_shared_says_so():
    code, lines = asc_crashes.run(BUNDLE, FakeAsc([]))
    assert code == 0 and lines == ["TFCRASH-NONE no crash shared from TestFlight for this app"]


def test_ips_crash_prints_build_time_exception_reason_and_app_frames_first():
    asc = FakeAsc([ips_log()], comment="It froze on launch then closed")
    code, lines = asc_crashes.run(BUNDLE, asc)
    assert code == 0
    assert all(l.startswith("TFCRASH-") for l in lines)
    text = "\n".join(lines)
    assert "TFCRASH-1 build=28 day=2026-12-20 device=IPHONE os=27.2.1 platform=IOS" in text  # the day, the family
    assert "exception=EXC_CRASH signal=SIGKILL" in text
    assert "termination namespace=FRONTBOARD code=2343432205" in text
    assert "scene-create" not in text and "com.apple.main-thread" not in text  # free text and the queue: not printed
    app_at = text.index("app frames (thread 0 crashed):")
    assert text.index("llama MindLlama.load(model:)") > app_at
    assert text.index("AmikaPhone AmikaPhoneApp.init()") > app_at
    assert text.index("thread 0 crashed:\n") > app_at
    assert "libsystem_kernel.dylib mach_msg2_trap" in text
    assert "comment: the tester added one (not printed)" in text and "froze" not in text
    assert_private(lines)


def test_text_form_crash():
    code, lines = asc_crashes.run(BUNDLE, FakeAsc([text_log()]))
    assert code == 0
    text = "\n".join(lines)
    assert "exception=EXC_BAD_ACCESS (SIGSEGV) codes=0x0000000000000001, 0x0000000000000010" in text
    assert "subtype=KERN_INVALID_ADDRESS" in text
    assert "termination namespace=SIGNAL code=11" in text and "Segmentation" not in text
    app = text.index("app frames (thread 3 crashed):")
    assert text.index("1 AmikaCore MemoryStore.save(_:)") > app
    assert text.index("2 AmikaPhone PhoneTurn.run()") > app
    assert "0 libswiftCore.dylib swift_release + 32" in text
    assert "mach_msg2_trap" not in text  # thread 0 did not crash
    assert "comment: none" in text
    assert_private(lines)


def test_nothing_identifying_reaches_the_output_even_from_the_comment():
    comment = f"Crashed again, I'm {SECRETS['first_name']} {SECRETS['last_name']} write {SECRETS['email']} or call {SECRETS['phone']}"
    code, lines = asc_crashes.run(BUNDLE, FakeAsc([ips_log(), text_log()], comment=comment))
    assert code == 0
    assert_private(lines)
    assert "comment: the tester added one (not printed)" in "\n".join(lines) and "Crashed again" not in "\n".join(lines)
    # the API's e-mail, tester and device model fields are never asked for
    asc = FakeAsc([ips_log()])
    asc_crashes.run(BUNDLE, asc)
    ask = next(p for p in asc.paths if "/betaFeedbackCrashSubmissions?" in p)
    fields = ask.split("fields[betaFeedbackCrashSubmissions]=")[1].split("&")[0].split(",")
    assert "email" not in fields and "tester" not in fields and "timeZone" not in fields and "locale" not in fields
    assert "deviceModel" not in fields and "betaTesters" not in ask and "include=build&" in ask and "email" not in ask


def test_a_crash_log_not_served_is_said_and_the_rest_go_on():
    class Refusing(FakeAsc):
        def __call__(self, path):
            if path.endswith("crashLog?fields[betaCrashLogs]=logText") and path.split("/")[3].endswith("-0"):
                raise asc_crashes.ApiError(404, ["NOT_FOUND"])
            return super().__call__(path)
    code, lines = asc_crashes.run(BUNDLE, Refusing([ips_log(), text_log()]))
    text = "\n".join(lines)
    assert code == 0 and "TFCRASH-1 crash log not served: 404" in text and "TFCRASH-2 exception=EXC_BAD_ACCESS" in text


def test_no_app_record():
    code, lines = asc_crashes.run(BUNDLE, lambda path: {"data": []})
    assert code == 1 and lines[0].startswith("TFCRASH-ERROR")


def test_scrub_keeps_dates_and_codes():
    line = "when=2026-12-20T10:00:00Z codes=0x0000000000000001, 0x0000000000000010 os=27.2.1"
    assert asc_crashes.scrub(line) == line
