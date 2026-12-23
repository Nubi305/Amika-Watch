"""Static guards: the spec's "true by inspection" rules as checks that fail CI (docs/TESTING.md, SPEC_STATUS 2.18).

Each check reads the repository (or a copy of it) and returns a list of problems as "path:line: what". The tests in
test_check_guards.py plant one violation per check in a temp copy and expect it caught, and expect the real repository
to pass. Run: `python3 .github/scripts/check_guards.py [root]` (exit 1 on any problem).

What these guards can't see: code reached at run time through a string (NSClassFromString, dlopen), a framework a
remote package brings in, and Swift source the lexer below misreads (it handles comments, strings, raw strings,
multi-line strings and interpolation; not regex literals). They read source, not the built binary.
"""
from __future__ import annotations

import re
import sys
from dataclasses import dataclass
from pathlib import Path

# The Watch app, its complication, and the Shared folder compiled into both (project.yml `sources`).
WATCH_DIRS = ["AmikaWatch", "AmikaComplication", "Shared"]
APP_DIRS = ["AmikaPhone", "AmikaWatch", "AmikaComplication", "AmikaWidgets", "AmikaShare", "Shared"]
SWIFT_DIRS = APP_DIRS + ["AmikaCore/Sources"]

# Remote Swift packages allowed by name (spec 17.2: pinned, reviewed). Empty today; lite may add FluidAudio later.
# Remote packages by URL, each pinned with `exact:` (spec 17.2). FluidAudio: Lite's voice and VAD, behind the
# AmikaVoiceKit wrapper (docs/LITE.md, docs/REUSE.md). swift-crypto: Apple's CryptoKit API for Linux only, a
# dependency of AmikaCore's AmikaSeal target with `.when(platforms: [.linux])`, so the apps link none of it ("Keep her
# memory", THIRD_PARTY_NOTICES.md). VRMKit (MIT, pinned exactly): loads and draws her live 3D look on the iPhone
# (decision D-605, docs/briefs/live-3d.md); no network, no analytics. swift-simd-compat (MIT, the same author): VRMKit's
# own dependency, pinned by tools/live3d/springcheck, the Linux test of her spring bones.
ALLOWED_REMOTE_PACKAGES: set[str] = {"https://github.com/FluidInference/FluidAudio.git",
                                     "https://github.com/apple/swift-crypto.git",
                                     "https://github.com/tattn/VRMKit.git",
                                     "https://github.com/tattn/swift-simd-compat",
                                     # KSCrash 2.6.1 (MIT): crash-shield's native catcher, LOCAL-ONLY (D-27808): its
                                     # Recording product alone (kscrash_local_only below), nothing sent anywhere.
                                     "https://github.com/kstenerud/KSCrash.git"}

# KSCrash: its Recording product only; its Sinks, Installations and Filters (the senders) never linked (D-27808).
KSCRASH_ONLY_PRODUCT = "Recording"
# The modules that product is made of and app code may import: neither can send. The core one has the backtrace call the
# freeze probe uses (AmikaPhone/Services/PhoneFreezeProbe.swift).
KSCRASH_MODULES = {"KSCrashRecording", "KSCrashRecordingCore"}
# The one version its source was read at (NativeCrashCatcher.swift, PhoneFreezeProbe.swift): another one is another review.
KSCRASH_VERSION = "2.6.1"

# An import line and its module. Spaces and tabs only: a \s would cross the newline and swallow the next import.
IMPORT = re.compile(r"(?:^|;)[ \t]*(?:@\w+(?:\([^)\n]*\))?[ \t]+)*(?:(?:public|package|internal|private|fileprivate)[ \t]+)?import[ \t]+"
                    r"(?:(?:typealias|struct|class|enum|actor|protocol|let|var|func)[ \t]+)?(\w+)", re.M)

# docs/LITE.md: Lite Amika's on-device prompt is a documented exception to "no own persona prompt" (spec 18.2); so is
# the iPhone answering as her mind when it is the faster one (decision D-70, docs/PHONE_BRAIN.md), from her persona's
# own excerpts and her rules, in one file.
PERSONA_PROMPT_FILES = {"AmikaCore/Sources/AmikaCore/LiteMode.swift", "AmikaPhone/Services/LiteAmika.swift",
                        "AmikaPhone/Services/PhoneBrain.swift", "amika-watch-bridge/bridge/persona_cache.py"}

# Spec 16.16: only Gmail and Outlook in v1 (iMessage is spec 6.3, behind a Mac Bridge). DM sources are v2.
MAIL_SOURCES = {"gmail", "outlook"}
DM_NAMES = re.compile(r"whatsapp|telegram|instagram|fb_?messenger|facebook_?messenger|discord|wechat|snapchat", re.I)

ANALYTICS = re.compile(
    r"\b(Firebase\w*|Crashlytics|Sentry|Bugsnag|Mixpanel|Amplitude\w*|AppCenter\w*|Datadog\w*|NewRelic|Instabug|"
    r"Flurry|PostHog|TelemetryDeck|Rollbar|Countly|Segment(Analytics)?|AppsFlyer|Adjust(Sdk)?|Heap(Analytics)?)\b")
PY_ANALYTICS = re.compile(
    r"^\s*(sentry[-_]sdk|posthog|mixpanel|segment[-_]analytics[-_]python|analytics[-_]python|newrelic|ddtrace|"
    r"datadog|bugsnag|rollbar|amplitude[-_]analytics|opentelemetry[-_]exporter\S*)\b", re.I | re.M)


# ---------------------------------------------------------------------------------------------------------------------
# A small Swift lexer: splits source into code and string-literal text, drops comments, keeps line numbers.

@dataclass
class Lexed:
    code: str  # comments and string contents replaced by spaces (newlines kept), quotes kept
    strings: list[tuple[int, str]]  # (line, literal contents)


def lex_swift(src: str) -> Lexed:
    out: list[str] = []
    strings: list[tuple[int, str]] = []
    i, n = 0, len(src)

    def line_at(pos: int) -> int:
        return src.count("\n", 0, pos) + 1

    def blank(text: str) -> str:
        return "".join("\n" if c == "\n" else " " for c in text)

    def read_string(start: int) -> int:
        """At a string opener (optional #s, then " or \"\"\"). Appends code/strings; returns the index after it."""
        j = start
        hashes = 0
        while j < n and src[j] == "#":
            hashes += 1
            j += 1
        multi = src.startswith('"""', j)
        quote = '"""' if multi else '"'
        j += len(quote)
        close = quote + "#" * hashes
        escape = "\\" + "#" * hashes
        out.append(src[start:j])
        buf: list[str] = []
        first_line = line_at(j)
        while j < n:
            if src.startswith(close, j):
                strings.append((first_line, "".join(buf)))
                out.append(blank("".join(buf)) + close)
                return j + len(close)
            if src.startswith(escape + "(", j):  # interpolation: lex the inside as code
                out.append(blank("".join(buf)) + escape + "(")
                buf = []
                j = read_code(j + len(escape) + 1, stop_at_paren=True)
                continue
            if src.startswith(escape, j) and j + len(escape) < n:
                buf.append(src[j:j + len(escape) + 1])
                j += len(escape) + 1
                continue
            if not multi and src[j] == "\n":  # unterminated: stop at the line end
                break
            buf.append(src[j])
            j += 1
        strings.append((first_line, "".join(buf)))
        out.append(blank("".join(buf)))
        return j

    def read_code(j: int, stop_at_paren: bool = False) -> int:
        depth = 0
        while j < n:
            c = src[j]
            if src.startswith("//", j):
                end = src.find("\n", j)
                end = n if end < 0 else end
                out.append(blank(src[j:end]))
                j = end
                continue
            if src.startswith("/*", j):
                level, k = 1, j + 2
                while k < n and level:
                    if src.startswith("/*", k):
                        level, k = level + 1, k + 2
                    elif src.startswith("*/", k):
                        level, k = level - 1, k + 2
                    else:
                        k += 1
                out.append(blank(src[j:k]))
                j = k
                continue
            if c == '"' or (c == "#" and re.match(r'#+"', src[j:j + 8])):
                j = read_string(j)
                continue
            if stop_at_paren:
                if c == "(":
                    depth += 1
                elif c == ")":
                    if depth == 0:
                        out.append(")")
                        return j + 1
                    depth -= 1
            out.append(c)
            j += 1
        return j

    read_code(0)
    return Lexed("".join(out), strings)


def swift_files(root: Path, dirs: list[str]) -> list[Path]:
    files: list[Path] = []
    for d in dirs:
        if (root / d).is_dir():
            files += sorted(p for p in (root / d).rglob("*.swift") if ".build" not in p.parts)
    return files


def rel(root: Path, p: Path) -> str:
    return p.relative_to(root).as_posix()


def line_of(text: str, pos: int) -> int:
    return text.count("\n", 0, pos) + 1


def scan_code(root: Path, dirs: list[str], pattern: re.Pattern, why: str) -> list[str]:
    problems = []
    for f in swift_files(root, dirs):
        code = lex_swift(f.read_text()).code
        for m in pattern.finditer(code):
            problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: {m.group(0)} ({why})")
    return problems


def scan_strings(root: Path, dirs: list[str], pattern: re.Pattern, why: str, skip: set[str] = frozenset()) -> list[str]:
    problems = []
    for f in swift_files(root, dirs):
        if rel(root, f) in skip:
            continue
        for line, s in lex_swift(f.read_text()).strings:
            if pattern.search(s):
                problems.append(f"{rel(root, f)}:{line}: \"{s[:60]}\" ({why})")
    return problems


# ---------------------------------------------------------------------------------------------------------------------
# The checks

def no_camera_on_watch(root: Path) -> list[str]:
    """Spec 2.1, 1.4, 16.16: the Watch has no camera; Look runs on the iPhone."""
    return scan_code(root, WATCH_DIRS, re.compile(r"\bAVCapture\w*|\bUIImagePickerController\b|\bDataScannerViewController\b"),
                     "camera API in a Watch target; Look uses the iPhone camera (spec 2.1)")


# NWPathMonitor is allowed: it only reports whether the device is online and opens no connection (SPEC_STATUS 2.9,
# Shared/NetworkMonitor.swift: the Watch shows how it is online).
NETWORK = re.compile(r"\b(URLSession\w*|NWConnection|NWBrowser|NWListener|URLSessionWebSocketTask|"
                     r"webSocketTask|BridgeClient|URLSessionTransport|Pairer|CFStream\w*)\b")


def no_network_on_watch(root: Path) -> list[str]:
    """Spec 2.2, 22.1-a: the Watch talks only through WatchConnectivity; no direct network, no Bridge URL."""
    return (scan_code(root, WATCH_DIRS, NETWORK, "network API in a Watch target; use WatchConnectivity (spec 2.2)")
            + scan_strings(root, WATCH_DIRS, re.compile(r"https?://"), "URL literal in a Watch target (spec 2.2)"))


def no_keys_on_watch(root: Path) -> list[str]:
    """Spec 7, 13.12b, 20.4: no API key on the Watch: no key strings, no Keychain, no X-API-Key header."""
    pattern = re.compile(r"\bSecItem\w*|\bkSec\w*|\bKeychain\w*|\bapiKey\b|\bapi_key\b|X-API-Key", re.I)
    return (scan_code(root, WATCH_DIRS, pattern, "key or Keychain in a Watch target (spec 7)")
            + scan_strings(root, WATCH_DIRS, pattern, "key in a Watch target string (spec 7)"))


SECRET_FIELD = re.compile(r"api_?key|token|secret|password|passcode|credential|bearer|cookie", re.I)


def struct_bodies(root: Path) -> dict[str, tuple[str, str]]:
    """Every struct/enum/class in AmikaCore: name -> (file, body code)."""
    found: dict[str, tuple[str, str]] = {}
    for f in swift_files(root, ["AmikaCore/Sources"]):
        code = lex_swift(f.read_text()).code
        for m in re.finditer(r"\b(?:struct|enum|class)\s+(\w+)[^{]*\{", code):
            depth, k = 1, m.end()
            while k < len(code) and depth:
                depth += {"{": 1, "}": -1}.get(code[k], 0)
                k += 1
            found.setdefault(m.group(1), (rel(root, f), code[m.end():k - 1]))
    return found


def no_keys_in_wc_messages(root: Path) -> list[str]:
    """Spec 7, 20.4: no WCMessage case carries a key or token (the Watch must never receive one).

    Walks WCMessage's associated types and every AmikaCore type they hold, and checks their stored property names and
    the wire keys in WCMessage.swift's string literals."""
    types = struct_bodies(root)
    if "WCMessage" not in types:
        return ["AmikaCore: enum WCMessage not found (guard needs updating)"]
    problems = []
    seen: set[str] = set()
    todo = ["WCMessage"]
    while todo:
        name = todo.pop()
        if name in seen or name not in types:
            continue
        seen.add(name)
        path, body = types[name]
        # associated values: case foo(Type) / case foo(id: String, ...)
        for m in re.finditer(r"\bcase\s+\w+\(([^)]*)\)", body):
            for part in m.group(1).split(","):
                label, _, typ = part.rpartition(":")
                if label.strip() and SECRET_FIELD.search(label):
                    problems.append(f"{path}: {name} case value '{label.strip()}' looks like a secret (spec 7)")
                todo += re.findall(r"\b([A-Z]\w+)", typ or part)
        # stored properties at the top level of the body
        top = re.sub(r"\{[^{}]*\}", "", re.sub(r"\{[^{}]*\}", "", re.sub(r"\{[^{}]*\}", "", body)))
        for m in re.finditer(r"\b(?:var|let)\s+(\w+)\s*:\s*([^=\n]+)", top):
            if SECRET_FIELD.search(m.group(1)):
                problems.append(f"{path}: {name}.{m.group(1)} looks like a secret in a WatchConnectivity message (spec 7)")
            todo += re.findall(r"\b([A-Z]\w+)", m.group(2))
    wc = root / "AmikaCore/Sources/AmikaCore/WCMessage.swift"
    for line, s in lex_swift(wc.read_text()).strings:
        if re.fullmatch(r"[a-z_]+", s) and SECRET_FIELD.search(s):
            problems.append(f"{rel(root, wc)}:{line}: wire key \"{s}\" looks like a secret (spec 7)")
    return problems


def no_remote_packages_or_analytics(root: Path) -> list[str]:
    """Spec 17.2, 16.12-c: no remote Swift package outside the allowlist; no analytics or crash SDK anywhere."""
    problems = []
    project = root / "project.yml"
    if project.exists():
        text = project.read_text()
        block = re.search(r"^packages:\n((?:[ \t]+.*\n|\n)*)", text, re.M)
        if block:
            for m in re.finditer(r"^  (\w[\w-]*):\n((?:    .*\n)*)", block.group(1), re.M):
                url = re.search(r"^\s+url:\s*(\S+)", m.group(2), re.M)
                if url and url.group(1) not in ALLOWED_REMOTE_PACKAGES:
                    problems.append(f"project.yml: remote package {m.group(1)} is not in ALLOWED_REMOTE_PACKAGES (spec 17.2)")
                if not url:
                    continue
                pin = re.search(r"^\s+exactVersion:\s*[\"']?([\w.+-]+)", m.group(2), re.M)
                loose = re.search(r"^\s+(from|version|majorVersion|minorVersion|minVersion|maxVersion|branch|revision):", m.group(2), re.M)
                if not pin or loose:
                    problems.append(f"project.yml: remote package {m.group(1)} must be pinned with exactVersion: (spec 17.2)")
                elif m.group(1) == "KSCrash" and pin.group(1) != KSCRASH_VERSION:
                    problems.append(f"project.yml: KSCrash must stay at {KSCRASH_VERSION}, the version whose source was read, "
                                    f"not {pin.group(1)} (D-27808)")
        for m in ANALYTICS.finditer(text):
            problems.append(f"project.yml:{line_of(text, m.start())}: {m.group(0)} (no analytics or crash SDK, spec 16.12-c)")
    for pkg in sorted(root.rglob("Package.swift")):
        if ".build" in pkg.parts:
            continue
        code = lex_swift(pkg.read_text()).code
        raw = pkg.read_text()
        for m in re.finditer(r"\.package\(\s*(?:name:\s*\"\w+\"\s*,\s*)?url:\s*\"([^\"]*)\"([^)]*)", raw):
            where = f"{rel(root, pkg)}:{line_of(raw, m.start())}"
            if m.group(1) not in ALLOWED_REMOTE_PACKAGES:
                problems.append(f"{where}: remote package {m.group(1)} is not in ALLOWED_REMOTE_PACKAGES (spec 17.2)")
            elif not re.match(r"\s*,\s*exact:", m.group(2)):
                problems.append(f"{where}: remote package {m.group(1)} must be pinned with exact: (spec 17.2)")
        for m in ANALYTICS.finditer(code):
            problems.append(f"{rel(root, pkg)}:{line_of(code, m.start())}: {m.group(0)} (spec 16.12-c)")
    if project.exists():
        # D-27808: KSCrash is linked for its Recording product only (no Sinks, Installations or Filters: no sender).
        for m in re.finditer(r"^\s*- package: KSCrash\n(?:\s+product:\s*(\S+))?", project.read_text(), re.M):
            if m.group(1) != KSCRASH_ONLY_PRODUCT:
                problems.append(f"project.yml: KSCrash must be linked as product {KSCRASH_ONLY_PRODUCT} only, not "
                                f"{m.group(1) or 'the whole package'} (local-only, D-27808)")
    for f in swift_files(root, SWIFT_DIRS):
        code = lex_swift(f.read_text()).code
        for m in IMPORT.finditer(code):
            if m.group(1).startswith("KSCrash") and m.group(1) not in KSCRASH_MODULES:
                problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: import {m.group(1)}: only KSCrashRecording(Core) "
                                "(local-only, D-27808)")
        if re.search(r"\bsendAllReports\b|\bsendReport\w*\(|reportStore\??\.sink\b|\.sink\s*=", code) and \
                any(m.group(1).startswith("KSCrash") for m in IMPORT.finditer(code)):
            problems.append(f"{rel(root, f)}: KSCrash's report store must never send (no sink, no send call; D-27808)")
        for m in IMPORT.finditer(code):
            if ANALYTICS.fullmatch(m.group(1)):
                problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: import {m.group(1)} (spec 16.12-c)")
    for req in sorted((root / "amika-watch-bridge").glob("requirements*.txt")):
        text = req.read_text()
        for m in PY_ANALYTICS.finditer(text):
            problems.append(f"{rel(root, req)}:{line_of(text, m.start())}: {m.group(1)} (spec 16.12-c)")
    return problems


def no_push_entitlement(root: Path) -> list[str]:
    """Spec 18.6, D-005: free Apple ID, local notifications only: no aps-environment in any entitlements file."""
    problems = []
    for f in sorted(root.rglob("*.entitlements")):
        if "aps-environment" in f.read_text():
            problems.append(f"{rel(root, f)}: aps-environment (APNs needs a paid account; spec 18.6, D-005)")
    project = root / "project.yml"
    if project.exists() and "aps-environment" in project.read_text():
        problems.append("project.yml: aps-environment (spec 18.6, D-005)")
    return problems


def call_spans(code: str, start: int) -> tuple[str, str]:
    """From the '(' at `start`: (the argument text, the trailing closure text or '')."""
    depth, k = 0, start
    while k < len(code):
        depth += {"(": 1, ")": -1}.get(code[k], 0)
        k += 1
        if depth == 0:
            break
    args = code[start + 1:k - 1]
    rest = code[k:]
    trailing = ""
    m = re.match(r"\s*\{", rest)
    if m:
        depth, j = 0, m.end() - 1
        while j < len(rest):
            depth += {"{": 1, "}": -1}.get(rest[j], 0)
            j += 1
            if depth == 0:
                break
        trailing = rest[m.end() - 1:j]
    return args, trailing


def closure_is_empty(closure: str) -> bool:
    body = closure.strip()[1:-1]
    body = re.sub(r"^\s*\[[^\]]*\]", "", body)  # capture list
    body = re.sub(r"^\s*\(?[\w\s,:]*\)?\s+in\b", "", body, count=1)  # parameters
    return body.strip() == ""


def wc_send_has_error_handler(root: Path) -> list[str]:
    """Spec 22.5-g: 'Every sendMessage MUST have errorHandler.' Nil, missing or empty `{ _ in }` all fail."""
    problems = []
    for f in swift_files(root, APP_DIRS):
        code = lex_swift(f.read_text()).code
        for m in re.finditer(r"\.(sendMessage|sendMessageData)\(", code):
            args, trailing = call_spans(code, m.end() - 1)
            where = f"{rel(root, f)}:{line_of(code, m.start())}"
            labelled = re.search(r"errorHandler:\s*", args)
            if labelled:
                value = args[labelled.end():].strip()
                if value.startswith("nil"):
                    problems.append(f"{where}: {m.group(1)} with errorHandler: nil (spec 22.5-g)")
                elif value.startswith("{") and closure_is_empty(value):
                    problems.append(f"{where}: {m.group(1)} with an empty errorHandler (spec 22.5-g)")
            elif not trailing:
                problems.append(f"{where}: {m.group(1)} without an errorHandler (spec 22.5-g)")
            elif closure_is_empty(trailing):
                problems.append(f"{where}: {m.group(1)} with an empty errorHandler closure (spec 22.5-g)")
        # The Watch's WatchConnectivityManager.send(_:onError:) hands onError to sendMessage: an empty one is the same
        # silent failure one call away (lead, ci-guards issue 4). The iPhone's send(_:) logs by itself.
        for m in re.finditer(r"\bconnectivity\.send\(", code):
            args, trailing = call_spans(code, m.end() - 1)
            labelled = re.search(r"onError:\s*", args)
            handler = args[labelled.end():].strip() if labelled else trailing
            if handler and handler.startswith("{") and closure_is_empty(handler):
                problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: connectivity.send with an empty onError "
                                "(log it: AmikaLog.sendFailed; spec 22.5-g)")
    return problems


def wc_channels(root: Path) -> list[str]:
    """Spec 22.1-d/e: digest by transferUserInfo (queued), settings by updateApplicationContext (latest wins).

    A statement line that builds the message and hands it to a WatchConnectivity send must use the given channel,
    and the iPhone must send each at least once that way (so the rule can't pass by the send moving out of sight).
    The context may carry the settings, and one thing more: easy setup's stage (docs/briefs/easy-setup.md), merged
    by AmikaCore SetupWire.context, which keeps the settings already there. Only that exact call is let through:
    `updateApplicationContext(SetupWire.context(previous: previous, settings: nil, setup: wire))`. Any other payload
    on an updateApplicationContext line still fails."""
    sends = re.compile(r"\b(sendMessage|sendMessageData|transferUserInfo|updateApplicationContext|transferFile|"
                       r"transferCurrentComplicationUserInfo|sendOrQueue|send)\(")
    rules = [("digest_push", re.compile(r"\.digestPush\("), "transferUserInfo", "22.1-d"),
             ("settings", re.compile(r"WCMessage\.settings\(|\(\s*\.settings\("), "updateApplicationContext", "22.1-e")]
    setup_stage = re.compile(r"updateApplicationContext\(SetupWire\.context\(previous: previous, settings: nil, "
                             r"setup: wire\)\)\s*$")
    problems = []
    used = {name: False for name, *_ in rules}
    for f in swift_files(root, APP_DIRS):
        code = lex_swift(f.read_text()).code
        for i, line in enumerate(code.splitlines(), 1):
            channels = {m.group(1) for m in sends.finditer(line)}
            for name, pattern, channel, spec in rules:
                if not pattern.search(line) or not channels:
                    continue
                if channels - {channel}:
                    problems.append(f"{rel(root, f)}:{i}: {name} sent by {sorted(channels - {channel})}, "
                                    f"spec {spec} says {channel}")
                elif f.parts[len(root.parts)] == "AmikaPhone":
                    used[name] = True
            if "updateApplicationContext(" in line and not rules[1][1].search(line) and not setup_stage.search(line):
                problems.append(f"{rel(root, f)}:{i}: updateApplicationContext carries settings only (22.1-e)")
    for name, _, channel, spec in rules:
        if not used[name]:
            problems.append(f"AmikaPhone: no {channel}(... {name} ...) send found (spec {spec}); guard needs updating?")
    return problems


def refuses_desk_mode(bridge: Path) -> bool:
    """True when the Bridge's /look answers any mode but "single" with not_in_v1 (spec 24.1)."""
    app = bridge / "bridge" / "app.py"
    text = app.read_text() if app.exists() else ""
    return bool(re.search(r"mode\s*!=\s*['\"]single['\"].*\n.*not_in_v1", text))


def non_goals(root: Path) -> list[str]:
    """Spec 1.4, 16.16-b, 26 'never' list: no DM sources (v2), no Desk Mode (v2), no second persona prompt."""
    problems = scan_code(root, SWIFT_DIRS, re.compile(DM_NAMES.pattern, re.I), "DM source is v2 (spec 16.16)")
    problems += scan_strings(root, SWIFT_DIRS, DM_NAMES, "DM source is v2 (spec 16.16)")
    # Spec 24.1 wants a disabled "Desk Mode" placeholder, so the name is fine; what is banned is Desk Mode itself:
    # the "continuous" look mode or a desk_mode wire key.
    problems += scan_strings(root, SWIFT_DIRS, re.compile(r"^(continuous|desk_mode)$", re.I), "Desk Mode is v2 (spec 1.4)")
    persona = re.compile(r"\byou are amika\b|\bAmika'?s personality\b|\byour personality\b", re.I)
    problems += scan_strings(root, SWIFT_DIRS, persona, "persona prompt outside Lite (spec 18.2, docs/LITE.md)",
                             skip=PERSONA_PROMPT_FILES)
    problems += scan_code(root, SWIFT_DIRS, re.compile(r"\bLanguageModelSession\b"),
                          "on-device LLM session outside Lite (spec 18.2)")
    problems = [p for p in problems if not any(p.startswith(f + ":") for f in PERSONA_PROMPT_FILES)
                or "DM source" in p or "Desk Mode" in p]
    bridge = root / "amika-watch-bridge"
    for py in sorted(list((bridge / "bridge").rglob("*.py")) + [bridge / "main.py"]):
        if not py.exists():
            continue
        text = py.read_text()
        code = re.sub(r"#.*", "", text)
        for m in DM_NAMES.finditer(code):
            problems.append(f"{rel(root, py)}:{line_of(code, m.start())}: {m.group(0)} (DM source is v2, spec 16.16)")
        for m in re.finditer(r"\bdesk_mode\b", code, re.I):
            problems.append(f"{rel(root, py)}:{line_of(code, m.start())}: {m.group(0)} (Desk Mode is v2, spec 1.4)")
        # Spec 24.1: the Bridge may name "continuous" only to refuse it (400 not_in_v1) in /look.
        if re.search(r"['\"]continuous['\"]", code) and not refuses_desk_mode(bridge):
            m = re.search(r"['\"]continuous['\"]", code)
            problems.append(f"{rel(root, py)}:{line_of(code, m.start())}: \"continuous\" without /look refusing it "
                            "400 not_in_v1 (Desk Mode is v2, spec 1.4, 24.1)")
        for m in re.finditer(r"you are amika", code if rel(root, py) not in PERSONA_PROMPT_FILES else "", re.I):
            problems.append(f"{rel(root, py)}:{line_of(code, m.start())}: persona prompt in the Bridge (spec 18.2)")
        for m in re.finditer(r"Literal\[([^\]]*['\"](?:gmail|outlook)['\"][^\]]*)\]", code):
            extra = set(re.findall(r"['\"](\w+)['\"]", m.group(1))) - MAIL_SOURCES
            if extra:
                problems.append(f"{rel(root, py)}:{line_of(code, m.start())}: mail source {sorted(extra)} (v1 is Gmail + "
                                "Outlook, spec 16.16)")
    return problems


UI_TEST_DIRS = ["AmikaPhoneUITests", "AmikaWatchUITests", "AmikaMacUITests"]
_FUNC = re.compile(r"\bfunc\s+\w+")


def ui_snapshot_on_main_actor(root: Path) -> list[str]:
    """XCUIElement / XCUIApplication .snapshot() is main-actor isolated and its result is not Sendable: Xcode 26 (Swift 6)
    refuses a call to it from a nonisolated function, which a Linux parse does not see (CI run 47259536886 lost its whole
    iPhone UI test run to one such line). Each .snapshot() call must be inside a function marked @MainActor (the
    nearest enclosing `func`, nested ones included), or in a type marked @MainActor, or inside a
    `MainActor.assumeIsolated { ... }` closure on the same line (DynamicTypeUITests' scrollIntoReach, after run
    47437996197: its callers are nonisolated, so the function cannot be @MainActor)."""
    problems = []
    for f in swift_files(root, UI_TEST_DIRS):
        code = lex_swift(f.read_text()).code
        for m in re.finditer(r"\.snapshot\(\s*\)", code):
            before = code[:m.start()]
            line_start = before.rfind("\n") + 1
            if re.search(r"MainActor\.assumeIsolated\s*\{[^{}]*$", before[line_start:]):
                continue
            funcs = list(_FUNC.finditer(before))
            if funcs:
                head = before[max(0, funcs[-1].start() - 200):funcs[-1].start()]
                # The attributes written just before this func (after the previous declaration's end).
                head = re.split(r"[}{]", head)[-1]
                if "@MainActor" in head:
                    continue
            types = list(re.finditer(r"(@MainActor[^{}]*?)?\b(?:final\s+)?class\s+\w+", before))
            if types and types[-1].group(1):
                continue
            problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: .snapshot() outside a @MainActor function "
                            "(main-actor isolated, result not Sendable: Xcode 26 refuses it)")
    return problems


_LIVE_CHAT_TESTS = re.compile(r"^(Storm|ReleaseProbe)\w*\.swift$")


def no_count_then_index_in_live_chat_tests(root: Path) -> list[str]:
    """`element(boundBy: count - 1)` after a count is two queries: Chat's lazy list moves between them while she
    answers, and XCTest fails the test ("No matches found for Element at index 5": bar run 50973509758, 13 times). The
    Storm and Release probe tests read Chat from one snapshot (StormChat.now); an index there may only be a number."""
    problems = []
    for f in swift_files(root, UI_TEST_DIRS):
        if not _LIVE_CHAT_TESTS.match(f.name):
            continue
        code = lex_swift(f.read_text()).code
        for m in re.finditer(r"\belement\(\s*boundBy\s*:(?!\s*\d+\s*\))", code):
            problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: an index worked out from a count races the lazy "
                            "list; read one snapshot (StormChat.now)")
    return problems


# Swift that only Xcode compiles (the app targets and their UI tests): AmikaCore is built and tested on Linux.
XCODE_ONLY_DIRS = APP_DIRS + UI_TEST_DIRS + ["AmikaMac", "AmikaVoiceKit"]
_MODIFIERS = r"(?:(?:@\w+(?:\([^()]*\))?|(?:private|fileprivate|public|internal|open)(?:\(set\))?|static|class|lazy|weak|unowned|" \
             r"final|override|nonisolated|mutating)\s+)*"
_DECL = re.compile(_MODIFIERS + r"(?:let|var)\s+(\w+)\b")
_GUARD = re.compile(r"guard\b.*?\belse\s*\{", re.S)


def no_redeclared_locals(root: Path) -> list[str]:
    """Two `let`/`var` of one name in one block is "invalid redeclaration", a type-check error that a Linux parse does
    not see (CI run 47264856704 lost its whole iPhone UI test run to a second `let pair` in one test). Walks the
    blocks of the Swift only Xcode compiles: a `let`/`var` that starts a statement belongs to the block it is in;
    `if let`, `for` and closure names belong to the block they open, so shadowing there passes. `guard let` names
    are not counted (a guard may shadow a local of its block: `guard let failure else`, which Xcode builds). A line
    that goes on from a `,` or an operator is not a new statement. Each `case`/`default` of a switch, and each
    branch of an `#if`, starts afresh."""
    problems = []
    for f in swift_files(root, XCODE_ONLY_DIRS):
        code = lex_swift(f.read_text()).code
        blocks: list[dict[str, int]] = [{}]
        branches: list[tuple[int, dict[str, int]]] = []  # (block depth, names before the #if)
        i, n, start = 0, len(code), True
        while i < n:
            c = code[i]
            if c in " \t\r":
                i += 1
                continue
            if c in "\n;":
                start = True
                i += 1
                continue
            if c == "{":
                blocks.append({})
                start = True
                i += 1
                continue
            if c == "}":
                if len(blocks) > 1:
                    blocks.pop()
                start = True
                i += 1
                continue
            if start:
                start = False
                rest = code[i:i + 400]
                before = code[:i].rstrip()
                if before and before[-1] in ",([=&|+-*/<>.!?":
                    i += 1  # a condition or an expression going on from the line before
                    continue
                directive = re.match(r"#(if|elseif|else|endif)\b", rest)
                if directive:
                    kind = directive.group(1)
                    if kind == "if":
                        branches.append((len(blocks), dict(blocks[-1])))
                    elif branches and branches[-1][0] == len(blocks):
                        if kind == "endif":
                            branches.pop()
                        else:
                            blocks[-1] = dict(branches[-1][1])
                    elif kind == "endif" and branches:
                        branches.pop()
                    i = code.find("\n", i) if "\n" in code[i:] else n
                    continue
                if re.match(r"(?:case\b[^\n]*:|default\s*:)", rest):
                    blocks[-1] = {}
                if re.match(r"guard\b", rest):
                    g = _GUARD.match(code, i)
                    if g:
                        i = g.end() - 1  # on to its `else {`: the condition's names are not counted
                        continue
                decl = _DECL.match(rest)
                for name in [decl.group(1)] if decl else []:
                    line = line_of(code, i + decl.start(1))
                    if name in blocks[-1] and name != "_":
                        problems.append(f"{rel(root, f)}:{line}: `{name}` is declared again in the same block "
                                        f"(first at line {blocks[-1][name]}): Xcode refuses an invalid redeclaration")
                    else:
                        blocks[-1][name] = line
                if decl:
                    i += decl.end()  # past its attributes and name: an attribute on its own line is not a statement
                    continue
            i += 1
    return problems


# Her mouth on every voice path (task mouth-everywhere, D-196): the apps speak with the system voice only through
# Shared/MouthSpeech.swift, which moves her mouth with each word. A bare AVSpeechSynthesizer() elsewhere would talk
# with her mouth shut (WatchFirstRunView's welcome did until the lead's merge of mouth-everywhere).
MOUTH_SPEECH = "Shared/MouthSpeech.swift"


def _block_end(code: str, open_brace: int) -> int:
    """The index just after the `}` that closes the `{` at open_brace."""
    depth, k = 1, open_brace + 1
    while k < len(code) and depth:
        depth += {"{": 1, "}": -1}.get(code[k], 0)
        k += 1
    return k


_CONTAINER = re.compile(r"(?:VStack|HStack|ZStack|LazyVStack|LazyHStack|Group)\b(?:\s*\([^(){}]*\))?\s*\{")


def _only_ifs(content: str) -> bool:
    """True when the view content is only `if` blocks with no `else` (each may be false: nothing renders), possibly
    inside one container (VStack { ... }, Group { ... }) with nothing after it."""
    text = content.strip()
    m = _CONTAINER.match(text)
    if m:
        end = _block_end(text, m.end() - 1)
        if text[end:].strip():
            return False
        return _only_ifs(text[m.end():end - 1])
    if not text:
        return False
    k = 0
    while k < len(text):
        rest = text[k:].lstrip()
        if not rest:
            return True
        k = len(text) - len(rest)
        if not re.match(r"if\b", rest):
            return False
        brace = text.find("{", k)
        if brace < 0:
            return False
        k = _block_end(text, brace)
        if re.match(r"\s*else\b", text[k:]):
            return False
    return True


_EMPTY_UNSAFE = r"padding|frame|background|overlay|border|offset|accessibility\w*"


def no_modifiers_on_views_that_may_be_empty(root: Path) -> list[str]:
    """A view whose body is only `if` blocks renders nothing when none holds; a padding, frame, background or
    accessibility modifier written on it at the use site still makes a box, and Apple's audit reads that box as an
    element: "Hit area is too small" and "Element has no description" on a 40 x 4 pt node (CI run 47296620287:
    LinkBanners() with its padding and sort priority on Home, with no banner up). Put such a view in a container
    and the modifiers on the container, or the modifiers inside the view's `if`."""
    files = swift_files(root, XCODE_ONLY_DIRS)
    codes = {f: lex_swift(f.read_text()).code for f in files}
    may_be_empty = set()
    for code in codes.values():
        for m in re.finditer(r"\bstruct\s+(\w+)\s*:[^{]*\bView\b[^{]*\{", code):
            body = code[m.end():_block_end(code, m.end() - 1) - 1]
            b = re.search(r"\bvar\s+body\s*:\s*some\s+View\s*\{", body)
            if b and _only_ifs(body[b.end():_block_end(body, b.end() - 1) - 1]):
                may_be_empty.add(m.group(1))
    if not may_be_empty:
        return []
    problems = []
    use = re.compile(r"(?<![.\w])(" + "|".join(sorted(may_be_empty)) + r")\s*\(")
    for f, code in codes.items():
        for m in use.finditer(code):
            if re.search(r"\b(?:struct|extension)\s+$", code[:m.start()]):
                continue
            depth, k = 1, m.end()
            while k < len(code) and depth:
                depth += {"(": 1, ")": -1}.get(code[k], 0)
                k += 1
            after = re.match(r"\s*\.(" + _EMPTY_UNSAFE + r")\b", code[k:])
            if after:
                problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: .{after.group(1)} on {m.group(1)}(), which "
                                "renders nothing when none of its `if`s holds: the modifier still makes an empty box "
                                "that the accessibility audit fails (put it in a container and modify that)")
    return problems


def ui_tests_show_no_notification_banners(root: Path) -> list[str]:
    """Test isolation (the lead, after run 47352586384): every willPresent delegate in the iPhone app decides through
    UITestIsolation.presentsInForeground (no banner over the app under -AmikaUITest), and some launch path clears
    pending and delivered notifications under UITestIsolation.clearsNotificationsAtLaunch."""
    problems = []
    clears = False
    for f in swift_files(root, ["AmikaPhone"]):
        code = lex_swift(f.read_text()).code
        if "UITestIsolation.clearsNotificationsAtLaunch" in code and "removeAllPendingNotificationRequests" in code \
                and "removeAllDeliveredNotifications" in code:
            clears = True
        for m in re.finditer(r"func\s+userNotificationCenter\s*\([^)]*willPresent[^{]*\{", code):
            body = code[m.end():_block_end(code, m.end() - 1) - 1]
            if "UITestIsolation.presentsInForeground" not in body:
                problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: willPresent does not ask "
                                "UITestIsolation.presentsInForeground (a banner would drop over the app in a UI test)")
    if not clears and any(swift_files(root, ["AmikaPhone"])):
        problems.append("AmikaPhone: no launch path removes pending and delivered notifications under "
                        "UITestIsolation.clearsNotificationsAtLaunch")
    return problems


def no_view_that_fits_on_iphone(root: Path) -> list[str]:
    """No ViewThatFits in the iPhone app: its unchosen copies stay in the accessibility tree, and Apple's text-clipped
    audit reports their text as clipped, with no element at accessibilityXXXL (Digest chips, CI run 47040633621; Home
    chips, run 47437996197's bisect). Choose the layout from dynamicTypeSize instead."""
    problems = []
    for f in swift_files(root, ["AmikaPhone"]):
        code = lex_swift(f.read_text()).code
        for m in re.finditer(r"\bViewThatFits\b", code):
            problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: ViewThatFits (its unchosen copy stays in the "
                            "accessibility tree and audits as clipped text; pick the layout from dynamicTypeSize)")
    return problems


def system_voice_moves_her_mouth(root: Path) -> list[str]:
    """Every system-voice synthesizer in the iPhone and Watch apps is a MouthSpeech."""
    problems = []
    for f in swift_files(root, APP_DIRS):
        if rel(root, f) == MOUTH_SPEECH:
            continue
        code = lex_swift(f.read_text()).code
        for m in re.finditer(r"\bAVSpeechSynthesizer\s*\(\s*\)", code):
            problems.append(f"{rel(root, f)}:{line_of(code, m.start())}: {m.group(0)} (use MouthSpeech() so her mouth "
                            f"moves with the words; {MOUTH_SPEECH})")
    return problems


def no_wait_for_expectations_in_ui_tests(root: Path) -> list[str]:
    """F-build-75: Swift 6 on Xcode 26.3 refuses waitForExpectations in a UI test ("sending value of non-Sendable type
    ... risks causing data races"); the Mac compile fails, and Linux never builds UI tests. Use
    XCTWaiter.wait(for:timeout:) with the expectation, as LiteUITests does (phone-amika, probe run 47561575276)."""
    return scan_code(root, ["AmikaPhoneUITests", "AmikaWatchUITests", "AmikaMacUITests"],
                     re.compile(r"\bwaitForExpectations\s*\("),
                     "Swift 6 refuses it in UI tests, F-build-75: use XCTWaiter.wait(for:timeout:)")


_INT_PRODUCT = re.compile(r"(?<![\w.])(\d[\d_]*)((?:\s*\*\s*\d[\d_]*)+)(?![\w.])")
_INT_SHIFT = re.compile(r"(?<![\w.])1\s*<<\s*(\d+)\b")
_WIDE = re.compile(r"\bU?Int64\b")  # not Double: `Double(1 << 53)` shifts an Int first


def no_int_that_overflows_on_the_watch(root: Path) -> list[str]:
    """A Watch up to Series 8 and SE is arm64_32: Int is 32 bits there. A product of whole-number literals at or past
    2^31, or `1 << 31` and more, with no 64-bit type on its line is an Int, and the Watch app's device build fails on
    it ("arithmetic operation ... results in an overflow": IPA run 47570501236, `86_400 * 1_000_000`) or reads 0 (a
    shift: `Double(1 << 53)` was 0 there). The simulators are 64-bit and Linux too, so nothing else here sees it.
    Name Int64 or UInt64 on the line (`Int64(86_400) * 1_000_000`, `let x: UInt64 = 2_900 * 1_048_576`) or write the
    value as a Double literal (`0x1p53`, `86_400_000_000.0`)."""
    problems = []
    for f in swift_files(root, ["AmikaCore/Sources/AmikaCore", "Shared", "AmikaWatch", "AmikaWidgets"]):
        code = lex_swift(f.read_text()).code
        for number, line in enumerate(code.splitlines(), 1):
            if _WIDE.search(line):
                continue
            for m in _INT_PRODUCT.finditer(line):
                product = 1
                for n in re.findall(r"\d[\d_]*", m.group(0)):
                    product *= int(n.replace("_", ""))
                if product >= 2 ** 31:
                    problems.append(f"{rel(root, f)}:{number}: {m.group(0)} (an Int past 32 bits on the Watch: name a 64-bit type)")
            for m in _INT_SHIFT.finditer(line):
                if int(m.group(1)) >= 31:
                    problems.append(f"{rel(root, f)}:{number}: {m.group(0)} (an Int shifted past 32 bits on the Watch: name a 64-bit type)")
    return problems


START_STATE = re.compile(r"\bUITestStart(State)?\b")


def start_state_only_in_debug(root: Path) -> list[str]:
    """The UI tests' named starting states (-AmikaStartState, AmikaCore UITestStartState) rewrite the saved first run,
    the Mac's address and her mind's consent at launch. The app reads them in Debug builds only: every mention in the
    iPhone, Watch or shared app code sits inside an `#if DEBUG` branch (not its #else). The .ipa is archived in the
    Release configuration, where DEBUG is not set, so the shipped build never reads the argument."""
    problems = []
    for f in swift_files(root, ["AmikaPhone", "Shared"] + WATCH_DIRS):
        code = lex_swift(f.read_text()).code
        stack: list[bool] = []  # per open #if: whether this branch is a DEBUG branch
        for number, line in enumerate(code.split("\n"), start=1):
            directive = line.strip()
            if re.match(r"#if\s+DEBUG\b", directive):
                stack.append(True)
                continue
            if directive.startswith("#if"):
                stack.append(False)
                continue
            if directive.startswith(("#else", "#elseif")) and stack:
                stack[-1] = False
                continue
            if directive.startswith("#endif") and stack:
                stack.pop()
                continue
            if START_STATE.search(line) and not any(stack):
                problems.append(f"{rel(root, f)}:{number}: {START_STATE.search(line).group(0)} outside #if DEBUG "
                                "(the UI tests' starting states must never be read by the shipped build)")
    return problems


HER_MESSAGES_TURN_DEEDS = re.compile(r"PhoneHerMessages\.shared\.(command|sendOrder)\(")


def her_messages_never_from_an_intents_turn(root: Path) -> list[str]:
    """review-65 MUST 8: in PhoneHands, the person's order about the people she answers and a send-a-text order are
    read only on their own turn: each `if` that reads one also tests `!notTheirsTurn` (an App Intent's turn never adds
    a contact or an order, and never queues a text)."""
    f = root / "AmikaPhone" / "Services" / "PhoneHands.swift"
    if not f.exists():
        return []
    code = lex_swift(f.read_text()).code
    problems = []
    for number, line in enumerate(code.split("\n"), start=1):
        if HER_MESSAGES_TURN_DEEDS.search(line) and "!notTheirsTurn" not in line:
            problems.append(f"{rel(root, f)}:{number}: PhoneHerMessages.shared.{HER_MESSAGES_TURN_DEEDS.search(line).group(1)} "
                            "read without !notTheirsTurn (an App Intent's turn must never order her texts)")
    return problems


CHECKS = [no_camera_on_watch, no_network_on_watch, no_keys_on_watch, no_keys_in_wc_messages,
          no_remote_packages_or_analytics, no_push_entitlement, wc_send_has_error_handler, wc_channels, non_goals,
          ui_snapshot_on_main_actor, no_count_then_index_in_live_chat_tests, no_redeclared_locals, system_voice_moves_her_mouth,
          no_modifiers_on_views_that_may_be_empty, ui_tests_show_no_notification_banners,
          no_view_that_fits_on_iphone, no_wait_for_expectations_in_ui_tests,
          no_int_that_overflows_on_the_watch, start_state_only_in_debug,
          her_messages_never_from_an_intents_turn]


def run(root: Path) -> list[str]:
    problems = []
    for check in CHECKS:
        problems += [f"[{check.__name__}] {p}" for p in check(root)]
    return problems


if __name__ == "__main__":
    found = run(Path(sys.argv[1] if len(sys.argv) > 1 else "."))
    print("\n".join(found) or f"check_guards: {len(CHECKS)} guards, no problems")
    sys.exit(1 if found else 0)
