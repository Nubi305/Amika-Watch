"""Crisis screen on the iPhone (crisis-reach round 3): the 66.6 MB model file is read off the main thread at launch.

A static guard on the app's sources: AmikaPhoneApp's init calls PhoneCrisisScreen.warmUp(); warmUp reads the file only
inside a detached task; and nothing else in the app calls load() on the shared screen (which would run on the caller's
thread, possibly the main actor). AmikaCore's CrisisScreenChoiceTests proves the other half at run time: a detached
load runs off the main thread (CrisisScreen records the thread of the read). On the user's iPhone: not measured."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "AmikaPhone"
SCREEN = APP / "Services" / "PhoneCrisisScreen.swift"


def block_at(source: str, at: int) -> str:
    """The braced block that opens at or after `at`, braces included ("" when unbalanced)."""
    open_at = source.find("{", at)
    if open_at < 0:
        return ""
    depth = 0
    for i in range(open_at, len(source)):
        depth += {"{": 1, "}": -1}.get(source[i], 0)
        if depth == 0:
            return source[open_at:i + 1]
    return ""


def function_body(source: str, name: str) -> str:
    """The body of `func name(` ("" when absent)."""
    start = source.find(f"func {name}(")
    return block_at(source, start) if start >= 0 else ""


def loads_off_main(warm_up: str) -> bool:
    """warmUp's body calls load() only inside a Task.detached { ... } block, and does call it there."""
    detached = warm_up.find("Task.detached")
    if detached < 0:
        return False
    inside = block_at(warm_up, detached)
    outside = warm_up.replace(inside, "")
    return ".load()" in inside and ".load()" not in outside


def stray_loads(sources: dict[str, str]) -> list[str]:
    """Calls of load() on the shared crisis screen anywhere in the app but warmUp."""
    bad = []
    for name, text in sources.items():
        body = function_body(text, "warmUp") if name.endswith("PhoneCrisisScreen.swift") else ""
        rest = text.replace(body, "") if body else text
        for line in rest.splitlines():
            if re.search(r"(PhoneCrisisScreen\.)?shared\.load\(\)|PhoneCrisisScreen\.shared\.load", line) and (
                    "PhoneCrisisScreen" in line or name.endswith("PhoneCrisisScreen.swift")):
                bad.append(f"{name}: {line.strip()}")
    return bad


def test_the_guard_tells_a_detached_load_from_one_on_the_callers_thread():
    assert loads_off_main("{\n Task.detached(priority: .utility) {\n let s = shared.load()\n log(s)\n }\n}")
    assert not loads_off_main("{\n let s = shared.load()\n Task.detached { log(s) }\n}")
    assert not loads_off_main("{\n Task { @MainActor in shared.load() }\n}")
    assert stray_loads({"A.swift": "func f() { PhoneCrisisScreen.shared.load() }"}) != []
    assert stray_loads({"A.swift": "func f() { PhoneCrisisScreen.warmUp() }"}) == []


def test_the_app_reads_the_crisis_screen_file_off_the_main_thread_at_launch():
    source = SCREEN.read_text()
    warm_up = function_body(source, "warmUp")
    assert warm_up, "PhoneCrisisScreen.warmUp() is gone"
    assert loads_off_main(warm_up), "warmUp must read the file inside Task.detached, never on the caller's thread"
    app = (APP / "AmikaPhoneApp.swift").read_text()
    assert "PhoneCrisisScreen.warmUp()" in app, "the app's launch must start the crisis screen's load"
    sources = {str(p.relative_to(ROOT)): p.read_text() for p in APP.rglob("*.swift")}
    assert stray_loads(sources) == []
