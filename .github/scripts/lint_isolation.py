"""Fails on a closure literal handed to an Apple framework callback from @MainActor code unless it is `@Sendable`.

Why (docs/ISOLATION.md): the apps build in Swift 6 mode. A closure literal written in @MainActor code and passed to a
framework parameter that is not `@Sendable` is inferred @MainActor, and Swift 6 checks the executor when it is entered.
The framework calls it on its own queue (audio thread, WCSession's queue, HealthKit's, the posting thread of a
notification) and the app traps. The compiler does not catch it; testkit/IsolationHarness reproduces it on Linux.
Whether a given SDK parameter is `@Sendable` cannot be read here, so the rule is on the shape: mark the literal
`@Sendable` (it then hops to the main actor itself), or put a reviewed `// isolation: <reason>` comment on the line.

It also fails on a default that makes a main-actor object and awaits on the main actor inside (lint_defaults), and
on `@preconcurrency` conformances in @MainActor types (the delegate version of the same trap).

What counts as @MainActor code here: a type or function marked `@MainActor`, an extension of such a type, a SwiftUI
View / App / Scene / ViewModifier / Widget or a UIKit view (controller), and a closure opened with `@MainActor in`.
Inside those, `nonisolated` members, `@Sendable` closures and `Task.detached` are not. This is a text scan, not a
type checker: it does not see isolation that only inference gives (it can miss), and it treats a plain closure as
having its parent's isolation (it can flag one that is not isolated: add `@Sendable` or the comment).
"""
import re
import sys
from pathlib import Path

APP_DIRS = ["AmikaWatch", "AmikaPhone", "AmikaMac", "Shared", "AmikaComplication", "AmikaWidgets", "AmikaShare", "AmikaVoiceKit"]

# Calls whose closure arguments the framework may run off the main thread.
CALLS = [
    "installTap", "scheduleBuffer", "scheduleFile", "scheduleSegment",                          # AVAudioEngine
    "requestRecordPermission", "requestAccess", "requestAuthorization", "recognitionTask",       # permissions, Speech
    "sendMessage", "sendMessageData",                                                            # WatchConnectivity
    r"HK\w+Query", "enableBackgroundDelivery", "disableBackgroundDelivery",                      # HealthKit
    "addObserver", "getNotificationSettings", "getPendingNotificationRequests", "getDeliveredNotifications",
    "dataTask", "uploadTask", "downloadTask",                                                    # URLSession
    "setEventHandler", "setCancelHandler", "setRegistrationHandler",                             # DispatchSource
    "scheduleBackgroundRefresh", "scheduleSnapshotRefresh", "performExpiringActivity", "beginBackgroundTask",
    "evaluatePolicy", "reverseGeocodeLocation", "geocodeAddressString",                          # LocalAuthentication, CoreLocation
    "requestFullAccessToEvents", "requestWriteOnlyAccessToEvents", "fetchReminders",             # EventKit
    "readValue", "writeValue", "executeActionSet",                                               # HomeKit
    # Ours: AmikaCore keeps these closures and calls them on her turn's thread (crash-hunt, F-crash-27800: build 28
    # trapped in BrainMindModel.stream calling makeRequest made in PhoneHerMind.prepareIfReady).
    "BrainMindModel", r"BrainOnIPhone\.turn",
    # PhoneMindFiles.deleteAll calls each registered forget; both callers are @MainActor today, so this is hardening
    # (crash-read sweep, site 4; review-59).
    r"PhoneMindFiles\.register",
]
# `add(` is too common a name: only when the statement is about notifications.
# The chain may break across lines (crash-audit item 1: `UNUserNotificationCenter.current()` then `.add(` on the next).
NOTIFICATION_ADD = re.compile(r"(UNUserNotificationCenter|\bcenter)\b[^\n;]*(?:\n[ \t]*(?=\.)[^\n;]*)*\.add\s*\($")
CALL = re.compile(r"(?<![\w])(?:" + "|".join(CALLS) + r")\s*\($")
# Handler properties the framework calls on its own queue.
HANDLERS = re.compile(r"\b(pathUpdateHandler|stateUpdateHandler|browseResultsChangedHandler|viabilityUpdateHandler|"
                      r"betterPathUpdateHandler|newConnectionHandler|interruptionHandler|invalidationHandler|"
                      r"stoppedHandler|resetHandler|expirationHandler|"
                      # Ours: MindLlamaEngine calls it on her reply's thread (crash-hunt review).
                      r"onPrefixSaved)\s*=\s*$")

MAIN_ACTOR_BASES = re.compile(r"\b(View|App|Scene|ViewModifier|Widget|WidgetBundle|UIViewController|UIView|"
                              r"UIViewRepresentable|UIViewControllerRepresentable|WKInterfaceObjectRepresentable|"
                              r"WKApplicationDelegate|UIApplicationDelegate)\b")
MODIFIERS = r"(?:@\w+(?:\([^)]*\))?\s+|(?:public|private|fileprivate|internal|open|final|static|override|mutating|" \
            r"nonisolated|convenience|required|indirect)(?:\([^)]*\))?\s+|class\s+(?=func|var))*"
TYPE_DECL = re.compile(r"(" + MODIFIERS + r")\b(class|struct|enum|actor|extension)\s+(?!func\b|var\b|let\b)([\w.]+)([^{}]*)$")
FUNC_DECL = re.compile(r"(" + MODIFIERS + r")(?<![.\w])(?:func\s+[\w`]+|init[?!]?|deinit|subscript)\s*(?:<[^>]*>)?\s*(?:\(|$)[^{}]*$")
MEMBER_DECL = re.compile(r"(" + MODIFIERS + r")\b(?:var|let)\s+\w+[^{}=\n]*$")
# A condition keyword with no brace or `;` between it and the call: a `{` after the call belongs to the statement.
CONDITION = re.compile(r"\b(if|guard|while|switch|for)\b[^{};]*$")
BARE_CALL = re.compile(r"(?<![\w])(" + "|".join(CALLS) + r")\s*\{")
COMMENT = re.compile(r"//\s*isolation:\s*(\S.{9,})")  # a reason, not just the word


def strip(source: str) -> str:
    """The source with comments and string literals blanked (same length, same line breaks)."""
    out = list(source)
    i, n = 0, len(source)

    def blank(a: int, b: int) -> None:
        for k in range(a, b):
            if out[k] != "\n":
                out[k] = " "

    def skip_string(start: int) -> int:
        triple = source.startswith('"""', start)
        quote = '"""' if triple else '"'
        k = start + len(quote)
        while k < n:
            if source[k] == "\\" and k + 1 < n:
                if source[k + 1] == "(":  # interpolation: skip to its closing paren, strings inside included
                    depth, k = 1, k + 2
                    while k < n and depth:
                        if source[k] == '"':
                            k = skip_string(k)
                            continue
                        depth += {"(": 1, ")": -1}.get(source[k], 0)
                        k += 1
                    continue
                k += 2
                continue
            if source.startswith(quote, k):
                return k + len(quote)
            if source[k] == "\n" and not triple:
                return k
            k += 1
        return n

    while i < n:
        if source.startswith("//", i):
            end = source.find("\n", i)
            end = n if end < 0 else end
            blank(i, end)
            i = end
        elif source.startswith("/*", i):
            end = source.find("*/", i + 2)
            end = n if end < 0 else end + 2
            blank(i, end)
            i = end
        elif source[i] == '"':
            end = skip_string(i)
            blank(i, end)
            i = end
        else:
            i += 1
    return "".join(out)


def main_actor_types(sources: dict[str, str]) -> set[str]:
    """Names of types that are @MainActor by their own declaration, so their extensions are too."""
    names = set()
    for code in sources.values():
        for match in re.finditer(r"((?:@\w+(?:\([^)]*\))?\s+|\w+\s+)*)\b(class|struct|enum)\s+(\w+)([^{\n]*)\{", code):
            if "@MainActor" in match.group(1) or MAIN_ACTOR_BASES.search(match.group(4).split("where")[0]):
                names.add(match.group(3))
    return names


def scope_isolation(header: str, opener_tail: str, parent: bool, known: set[str]) -> bool:
    """Is the code inside the `{` that follows `header` (the code since the last brace) on the main actor?"""
    attributes = re.match(r"\s*((?:@\w+\s+)*)", opener_tail).group(1)
    type_decl, func_decl = TYPE_DECL.search(header), FUNC_DECL.search(header)
    if type_decl and (not func_decl or type_decl.start(2) > func_decl.start()):
        modifiers, kind, name, rest = type_decl.groups()
        if kind == "actor":
            return False
        if "@MainActor" in modifiers or MAIN_ACTOR_BASES.search(rest.split("where")[0]):
            return True
        return kind == "extension" and name.split(".")[-1] in known  # nested types do not inherit
    declaration = func_decl or MEMBER_DECL.search(header)
    if declaration:
        modifiers = declaration.group(1)
        if "@MainActor" in modifiers:
            return True
        if re.search(r"\bnonisolated\b", modifiers):
            return False
        return parent
    # A closure (or an if / for / switch body, which keeps its parent's isolation).
    if "@MainActor" in attributes:
        return True
    if "@Sendable" in attributes or re.search(r"\bTask\s*\.\s*detached\b[^\n]*$", header):
        return False
    return parent


def is_argument_closure(code: str, brace: int) -> bool:
    """A `{` that starts a closure passed as an argument: right after `(`, `,` or a label's `:`."""
    k = brace - 1
    while k >= 0 and code[k] in " \t\n":
        k -= 1
    return k >= 0 and code[k] in "(,:"


def closures_of_call(code: str, open_paren: int) -> list[int]:
    """Offsets of the `{` of each closure literal passed to the call whose `(` is at open_paren."""
    found, depth, k, n = [], 0, open_paren, len(code)
    while k < n:
        c = code[k]
        if c in "([":
            depth += 1
        elif c in ")]":
            depth -= 1
            if depth == 0:
                break
        elif c == "{":
            if depth == 1 and is_argument_closure(code, k):
                found.append(k)
            k = matching_brace(code, k)
        k += 1
    # Trailing closures: `) { ... } label: { ... }`.
    k += 1
    first = re.match(r"[ \t]*\{", code[k:])
    if first and CONDITION.search(code[max(0, open_paren - 400):open_paren]):
        return found  # `if try await x.evaluatePolicy(...) {`: the brace is the statement's body, not a closure
    while first:
        brace = k + first.end() - 1
        found.append(brace)
        k = matching_brace(code, brace) + 1
        first = re.match(r"\s*\w+\s*:\s*\{", code[k:])
    return found


def matching_brace(code: str, brace: int) -> int:
    depth = 0
    for k in range(brace, len(code)):
        if code[k] == "{":
            depth += 1
        elif code[k] == "}":
            depth -= 1
            if depth == 0:
                return k
    return len(code) - 1


def lint_source(path: str, source: str, known: set[str]) -> list[str]:
    code = strip(source)
    lines = source.split("\n")
    line_of = lambda offset: code.count("\n", 0, offset) + 1  # noqa: E731

    def reviewed(*numbers: int) -> bool:
        return any(0 < n <= len(lines) and COMMENT.search(lines[n - 1]) for n in numbers)

    # Pass 1: the isolation of every offset, from the scopes that enclose it.
    isolated_at: dict[int, bool] = {}  # offset of each `{` -> isolation inside it
    stack: list[bool] = [False]
    boundary = 0
    for k, c in enumerate(code):
        if c == "{":
            inside = scope_isolation(code[boundary:k], code[k + 1:k + 80], stack[-1], known)
            isolated_at[k] = stack[-1]  # where the literal is written: the context that infers its isolation
            stack.append(inside)
            boundary = k + 1
        elif c == "}":
            if len(stack) > 1:
                stack.pop()
            boundary = k + 1

    problems = []

    def check(brace: int, api: str, api_line: int) -> None:
        if not isolated_at.get(brace, False):
            return
        if re.match(r"\s*(@\w+\s+)*@Sendable\b", code[brace + 1:brace + 80]):
            return
        if reviewed(line_of(brace), api_line, api_line - 1):
            return
        problems.append(f"{path}:{line_of(brace)}: closure passed to {api} from @MainActor code is not @Sendable "
                        "(docs/ISOLATION.md: mark it `{ @Sendable ... in` and hop inside, or add `// isolation: <reason>`)")

    # Pass 2: closure literals handed to the listed APIs.
    for match in re.finditer(r"\(", code):
        before = code[max(0, match.start() - 200):match.end()]
        call = CALL.search(before) or NOTIFICATION_ADD.search(before)
        if not call:
            continue
        name = re.search(r"(\w+)\s*\($", before).group(1)
        if re.search(r"\bfunc\s+" + re.escape(name) + r"\s*\($", before):
            continue  # a declaration with that name, not a call
        for brace in closures_of_call(code, match.start()):
            check(brace, name, line_of(match.start()))
    for match in BARE_CALL.finditer(code):  # `requestAuthorization { ... }`: a trailing closure and no parentheses
        if not re.search(r"\bfunc\s+$", code[max(0, match.start() - 40):match.start()]):
            check(match.end() - 1, match.group(1), line_of(match.start()))
    for match in re.finditer(r"=\s*\{", code):
        handler = HANDLERS.search(code[max(0, match.start() - 80):match.start() + 1])
        if handler:
            check(match.end() - 1, handler.group(1), line_of(match.start()))

    # The delegate version: an isolated witness behind `@preconcurrency`, called on the framework's queue.
    for match in re.finditer(r":[^{\n]*@preconcurrency\s+\w+[^{\n]*\{", code):
        number = line_of(match.start())
        if not reviewed(number, number - 1):
            problems.append(f"{path}:{number}: @preconcurrency conformance: its methods are checked at run time and trap "
                            "off the main thread (make them `nonisolated` and hop, or add `// isolation: <reason>`)")
    return problems


# The F-crash-27800 shape seen from the side that keeps the closure (crash-hunt): a type the compiler does not check
# (`@unchecked Sendable`), or a `nonisolated(unsafe)` variable, holding a closure that is neither `@Sendable` nor
# `@MainActor`. A literal handed to it from @MainActor code is inferred main-actor isolated, and the trap waits for the
# first call from another thread (BrainMindModel.makeRequest, called on her reply's thread: build 28).
UNCHECKED_DIRS = APP_DIRS + ["AmikaCore/Sources", "AmikaCore/MindLlama/Sources"]
UNCHECKED_TYPE = re.compile(r"\b(?:class|struct|enum|extension)\s+[^{;]*?@unchecked\s+Sendable\b[^{;]*\{")
FUNCTION_TYPE = r"\(?\s*((?:@\w+\s+)*)\((?:[^()]|\([^()]*\))*\)\s*(?:async\s+)?(?:throws\s+)?->"
STORED_CLOSURE = re.compile(r"^[ \t]*(?:(?:public|private|fileprivate|internal|open|static|final|lazy|weak|"
                            r"nonisolated\(unsafe\)|private\(set\)|public\(set\))\s+)*(?:let|var)\s+(\w+)\s*:\s*"
                            + FUNCTION_TYPE, re.M)
UNSAFE_CLOSURE = re.compile(r"\bnonisolated\(unsafe\)\s+(?:(?:public|private|fileprivate|internal|static)\s+)*"
                            r"var\s+(\w+)\s*:\s*\[?\s*" + FUNCTION_TYPE)


def lint_kept_closures(path: str, source: str) -> list[str]:
    code = strip(source)
    lines = source.split("\n")
    found: dict[int, str] = {}
    for match in UNCHECKED_TYPE.finditer(code):
        brace = match.end() - 1
        body = code[brace:matching_brace(code, brace)]
        for stored in STORED_CLOSURE.finditer(body):  # members only: a local `let` in a method is not kept
            if body[:stored.start()].count("{") - body[:stored.start()].count("}") == 1:
                found[code.count("\n", 0, brace + stored.start(1)) + 1] = stored.group(1)
    for unsafe in UNSAFE_CLOSURE.finditer(code):
        found[code.count("\n", 0, unsafe.start(1)) + 1] = unsafe.group(1)
    problems = []
    for number, name in sorted(found.items()):
        line = lines[number - 1]
        attributes = re.search(r":\s*\[?\s*\(?\s*((?:@\w+\s+)*)\(", line)
        if attributes and re.search(r"@(Sendable|MainActor)\b", attributes.group(1)):
            continue
        if COMMENT.search(line) or (number > 1 and COMMENT.search(lines[number - 2])):
            continue
        problems.append(f"{path}:{number}: `{name}` keeps a closure in a type the compiler does not check, and it is not "
                        "@Sendable (F-crash-27800: one made in @MainActor code traps when called off the main thread; "
                        "mark the type `@Sendable` or `@MainActor`, or add `// isolation: <reason>`)")
    return problems


# A default (a property's, `lazy` and `static` too, or a parameter's) that makes a main-actor object and, in a
# `@MainActor in` closure inside it, awaits: "default argument cannot be both main actor-isolated and nonisolated".
# Swift 6.2 says it for exactly that pair (either alone compiles), and Linux never builds the app files: Compiles
# 50884777287 and 51038705817 failed on it. Make the object in init instead.
CORE_DIR = "AmikaCore/Sources"
DEFAULT_CALL = re.compile(r"(?<![=!<>+\-*/&|])=\s*(?:try[?!]?\s+)?((?:\w+\.)*)(\w+)(?=\s*[({])")
MAIN_ACTOR_CLOSURE = re.compile(r"\{\s*@MainActor\b[^{}\n]*\bin\b")


def in_type_body(code: str, offset: int) -> bool:
    """Is `offset` directly in a type's body (its members and their parameters), not in a function or an accessor?"""
    depth = 0
    for k in range(offset - 1, -1, -1):
        if code[k] == "}":
            depth += 1
        elif code[k] == "{":
            if depth == 0:
                header = code[max(code.rfind(c, 0, k) for c in "{}") + 1:k]
                kind, function = TYPE_DECL.search(header), FUNC_DECL.search(header)
                return bool(kind) and (not function or kind.start(2) > function.start())
            depth -= 1
    return False


def lint_defaults(path: str, source: str, known: set[str]) -> list[str]:
    code = strip(source)
    problems = []
    for match in DEFAULT_CALL.finditer(code):
        name = match.group(2) if match.group(2) != "init" else match.group(1).rstrip(".").split(".")[-1]
        if name not in known or not in_type_body(code, match.start()):
            continue
        k = match.end()
        while code[k] in " \t\n":
            k += 1
        closures = closures_of_call(code, k) if code[k] == "(" else [k]
        bodies = [code[brace:matching_brace(code, brace) + 1] for brace in closures]
        if any(re.search(r"\bawait\b", body[found.start():matching_brace(body, found.start())])
               for body in bodies for found in MAIN_ACTOR_CLOSURE.finditer(body)):
            problems.append(f"{path}:{code.count(chr(10), 0, match.start(2)) + 1}: a default that makes the main-actor "
                            f"`{name}` and awaits in a `@MainActor in` closure: Apple's compiler refuses it (Compile "
                            "51038705817; make it in init)")
    return problems


def lint(root: Path) -> list[str]:
    sources = {}
    for directory in APP_DIRS:
        for path in sorted((root / directory).rglob("*.swift")) if (root / directory).is_dir() else []:
            sources[path.relative_to(root).as_posix()] = path.read_text(encoding="utf-8")
    known = main_actor_types({path: strip(text) for path, text in sources.items()})
    core = {path.as_posix(): strip(path.read_text(encoding="utf-8")) for path in sorted((root / CORE_DIR).rglob("*.swift"))}
    made = known | main_actor_types(core)
    problems = []
    for path, text in sources.items():
        problems += lint_source(path, text, known)
        problems += lint_defaults(path, text, made)
    for directory in UNCHECKED_DIRS:
        for path in sorted((root / directory).rglob("*.swift")) if (root / directory).is_dir() else []:
            if ".build" not in path.parts:
                problems += lint_kept_closures(path.relative_to(root).as_posix(), path.read_text(encoding="utf-8"))
    return problems


if __name__ == "__main__":
    found = lint(Path(sys.argv[1] if len(sys.argv) > 1 else "."))
    print("\n".join(found) or "Framework callbacks in @MainActor code: all @Sendable or reviewed")
    sys.exit(1 if found else 0)
