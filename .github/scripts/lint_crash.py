#!/usr/bin/env python3
"""Fails on crash classes in Swift that ships in the apps (docs/briefs/crash-proof.md, step 3).

The app crashed on TestFlight (F-crash-27800). The isolation pattern behind that crash is lint_isolation.py's; this
lint holds the other classes that trap at run time, in non-test code of the iPhone app, the Watch app, their
extensions, AmikaCore, AmikaSeal, AmikaVoiceKit and MindLlama:

  try!              a thrown error becomes a crash
  as!               a failed cast becomes a crash
  fatalError / precondition / preconditionFailure
                    a trap; fine for a true programming error, never for what the files, the device or the person give
  force unwrap of outside input
                    `!` on the optional a parse, a file, the network, decoding, the bundle or the defaults gave
                    (`URL(string:)`, `Int(...)`, `Data(contentsOf:)`, `.data(using:)`, `decode`, `.url(forResource:)`,
                    `UserDefaults`, ...), and `.first!` / `.last!` / `.max()!` / `.min()!` / `.randomElement()!`
  blocking waits    `DispatchQueue.main.sync`, a `.wait()` with no timeout, `Thread.sleep`, `sleep(` / `usleep(`:
                    on the main thread the watchdog kills the app; anywhere, a wait nothing ends hangs it

A line that must keep one goes in ALLOWED, with why it cannot fail. An entry is a file and a piece of the line, so it
holds when lines move; an entry that matches nothing fails the lint too, so the list never outlives the code.

    python3 .github/scripts/lint_crash.py [files or folders...]   (default: the shipping folders)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ("AmikaPhone", "AmikaWatch", "Shared", "AmikaWidgets", "AmikaComplication", "AmikaShare",
           "AmikaCore/Sources/AmikaCore", "AmikaCore/Sources/AmikaSeal", "AmikaVoiceKit/Sources",
           "AmikaCore/MindLlama/Sources/MindLlama")

INPUT = (r"URL\(string:|URL\(fileURLWithPath|URLComponents\(|Int\(|Int32\(|Int64\(|UInt\w*\(|Double\(|Float\(|"
         r"UUID\(uuidString:|Data\(contentsOf:|String\(contentsOf:|Data\(base64Encoded:|\.data\(using:|"
         r"String\(data:|JSONSerialization|decode\(|\.url\(forResource:|\.path\(forResource:|Bundle\.main|"
         r"UserDefaults|FileManager|\.urls\(for:|\.object\(forKey:|\.string\(forKey:|\.data\(forKey:|"
         r"\.value\(forKey:|NSRegularExpression|\.firstMatch\(|Range\(|\.range\(of:|\.index\(of:|"
         r"\.firstIndex\(|\.lastIndex\(|userInfo|launchOptions|\.payload|message\[|json\[|dict\[|reply\[")
RULES: list[tuple[str, re.Pattern[str]]] = [
    ("try!", re.compile(r"\btry!")),
    ("as!", re.compile(r"\bas!")),
    ("trap", re.compile(r"\b(?:fatalError|preconditionFailure|precondition)\s*\(")),
    ("force unwrap of outside input", re.compile(r"(?:" + INPUT + r").*[\w\)\]]!(?!=)")),
    ("force unwrap of a collection end", re.compile(r"\.(?:first|last)!|\.(?:max|min|randomElement)\(\)!|\.(?:first|last)\(where:[^)]*\)!")),
    ("blocking wait", re.compile(r"DispatchQueue\.main\.sync\b|\.wait\(\s*\)|\bThread\.sleep\b|(?<![\w.])u?sleep\(")),
]

# (file, a piece of the line, why it cannot crash). Keep each reason to what holds it, so a reviewer can check it.
ALLOWED: list[tuple[str, str, str]] = [
    # Constant patterns: written in the source, compiled the first time the static is read, by every test run of
    # their suites (CrisisBackstopTests, MemoryStore*Tests, ...). A never-matching fallback would hide a broken one,
    # and for the crisis screen silently drop it (R-022), which is worse than a test-time trap.
    ("AmikaCore/Sources/AmikaCore/CrisisBackstop.swift", "dotted = try! NSRegularExpression(pattern: dottedPattern)",
     "constant pattern; CrisisBackstopTests compile it; a fallback would drop the crisis screen (R-022)"),
    ("AmikaCore/Sources/AmikaCore/CrisisBackstop.swift", "spaced = try! NSRegularExpression(pattern: spacedPattern)",
     "constant pattern; CrisisBackstopTests compile it; a fallback would drop the crisis screen (R-022)"),
    ("AmikaCore/Sources/AmikaCore/MemoryForms.swift", "(p, try! NSRegularExpression(pattern: \"(?<![A-Za-z])\" + NSRegularExpression.escapedPattern(for: p)",
     "an escaped literal between two fixed lookarounds always compiles"),
    ("AmikaCore/Sources/AmikaCore/MemoryForms.swift", "try! NSRegularExpression(pattern: pattern, options: caseless",
     "rx() is called only with pattern literals in MemoryForms.swift, all read by MemoryForms tests"),
    ("AmikaCore/Sources/AmikaCore/SpeaksFirst.swift", "try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])",
     "re() is called only with pattern literals in SpeaksFirst*.swift, read by SpeaksFirst tests"),
    ("AmikaCore/Sources/AmikaCore/NeedsYou.swift", "try! NSRegularExpression(pattern: p, options: i",
     "re() is called only with pattern literals in NeedsYou.swift, read by NeedsYou tests"),
    ("AmikaCore/Sources/AmikaCore/MemoryStoreNear.swift", "static let calledPattern = try! NSRegularExpression(",
     "constant pattern, read by the MemoryStore tests"),
    ("AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift", "static let clauseEnd = try! NSRegularExpression(",
     "constant pattern, read by the forget tests"),
    ("AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift", "static let capitalRun = try! NSRegularExpression(",
     "constant pattern, read by the forget tests"),
    ("AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift", "static let valueAfter = try! NSRegularExpression(",
     "constant pattern, read by the forget tests"),
    ("AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift", "static let wordPattern = try! NSRegularExpression(",
     "constant pattern, read by the forget tests"),
    ("AmikaCore/Sources/AmikaCore/BrainText.swift", "regex = try! NSRegularExpression(pattern: \"(?!)\")",
     "the empty negative lookahead, the never-matching fallback for a pattern that failed, always compiles"),
    ("AmikaCore/Sources/AmikaCore/MemoryRules.swift", "preconditionFailure(\"memory pattern does not compile",
     "MemoryRules' patterns are constants, every one compiled by the memory tests"),
    ("AmikaCore/Sources/AmikaCore/ArtPackZip.swift", "return (try! Huffman(lengths: l), try! Huffman(lengths:",
     "DEFLATE's fixed code lengths (RFC 1951 3.2.6), valid by construction; ArtPackZip tests inflate with them"),
    ("AmikaCore/Sources/AmikaCore/DesignTokens.swift", "precondition(digits.count == 6",
     "colours are hex literals in the source; a typo traps in the token tests, not on a device"),
    ("AmikaCore/Sources/AmikaCore/DesignTokens.swift", "let value = Int(digits, radix: 16)!",
     "colours are hex literals in the source; a typo traps in the token tests, not on a device"),
    ("AmikaCore/Sources/AmikaCore/AudioChunks.swift", "precondition(size > 0)",
     "every caller passes wcMaxChunkBytes or a positive literal"),
    ("AmikaCore/Sources/AmikaCore/MemoryExport.swift", "precondition(salt.count == 16 && nonceBytes.count == 12)",
     "salt and nonce are the sealer's own random(16) / random(12) or a test's; open() checks a file's sizes itself"),
    ("AmikaCore/Sources/AmikaCore/SpeechGate.swift", "precondition(window.count == SpeechGate.window",
     "the window and state are built by SpeechGate itself at these sizes, never read from a file or the wire"),
    ("AmikaCore/Sources/AmikaSeal/CryptoMemorySealer.swift", "precondition(status == Int32(kCCSuccess)",
     "PBKDF2 fails only on bad parameters: the passphrase is at least 8, iterations 1...maxIterations (open checks a file's)"),
    ("AmikaCore/Sources/AmikaCore/MindGovernor.swift", "cond.wait()",
     "the governor's NSCondition, waited on by the mind's own worker thread, never the main thread; resign ends it"),
    ("AmikaPhone/Services/Notifications.swift", "open(URL(string: \"\\(DeepLink.scheme)://memory-file\")!)",
     "the app's own scheme constant and a fixed path"),
    ("AmikaCore/Sources/AmikaCore/Live2DSwitch.swift", "pageURL = URL(string: \"\\(scheme)://\\(host)/live2d/page.html\")!",
     "a scheme and host constant and a fixed path"),
    ("AmikaCore/Sources/AmikaCore/PhoneWiring.swift", "URL(string: source == .gmail ? \"https://mail.google.com/mail/\" : \"https://outlook.live.com/mail/\")!",
     "one of two fixed URLs"),
    ("AmikaWatch/Services/AlwaysListeningEngine.swift", "output = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(sampleRate), channels: 1, interleaved: true)!",
     "mono 16-bit PCM at WakeSnippetChunk.sampleRate (16 kHz), a format AVAudioFormat always makes"),
    ("AmikaWatch/Interaction/MainStallWatch.swift", "Thread.sleep(forTimeInterval: 0.25)",
     "the stall watch's own thread (Thread { ... }), never main: it is what reports a stalled main thread"),
    ("AmikaPhone/Services/PhoneCrashShield.swift", "Thread.sleep(forTimeInterval: interval)",
     "the iPhone's hang watch, run() on its own Thread (\"PhoneHangWatch\", start()), never main: it is what reports "
     "a main thread that stopped answering, as MainStallWatch does on the Watch (0.5 s, 0.1 s while her checkup's window is open)"),
    ("AmikaPhone/Services/PhoneFreezeProbe.swift", "Thread.sleep(forTimeInterval: pause)",
     "the freeze probe, run() on its own Thread (\"PhoneFreezeProbe\", start()), never main; at most 0.2 s at a time"),
    ("AmikaPhone/Services/PhoneFreezeProbe.swift", "wake.wait()",
     "the freeze probe's own Thread, parked while main is idle; main only signals it, and never waits on it"),
    ("AmikaPhone/Services/PhoneFreezeProbe.swift", "Thread.sleep(forTimeInterval: 3)",
     "a DEBUG build's freeze made on purpose (-AmikaUITestForceFreeze), so a UI test sees the probe catch it"),
    ("AmikaCore/Sources/AmikaCore/BrainLearn.swift", "usleep(10_000)",
     "the stop watcher's own Thread, which ends when the learn call is out (done.isSet)"),
    ("AmikaCore/Sources/AmikaCore/MeaningEncoder.swift", "Thread.sleep(forTimeInterval: pause)",
     "2 ms steps bounded by `wait` (200 ms) in all, then the query is read anyway"),
    # Digits the pattern already bounds: \\d{1,2} / \\d{2}, or `longest` (15) checked first; asciiDigits maps every \\d.
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "out.append(clock(Int(a.asciiDigits)!, Int(m.group(2)!.asciiDigits)!",
     "recallTimeRe's groups 1 and 2 are \\d{1,2} and \\d{2}"),
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "out.append(clock(Int(a.asciiDigits)!, 0, m.group(5)))",
     "recallTimeRe's group 4 is \\d{1,2}"),
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "let value = Double(m.group(1)!.asciiDigits)!",
     "\\d+(?:\\.\\d+)? of at most `longest` digits (checked the line before)"),
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "let whole = Int(wholeDigits.asciiDigits)!",
     "digits only (commas removed), at most `longest` (checked just before)"),
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "let frac = Int(String((m.group(2)!.asciiDigits + \"00\").prefix(3)))!",
     "three ASCII digits"),
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "if alone && m.group(2)!.unicodeScalars.count <= longest { out.append([Int(m.group(2)!.asciiDigits)!]) }",
     "\\d+ of at most `longest` digits, checked on the same line"),
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "map { y in let n = Int(y.asciiDigits)!; return [n, 1900 + n, 2000 + n] }",
     "recallYearShort's group is \\d{2}"),
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", ".filter { $0.unicodeScalars.count <= longest }.map { [Int($0.asciiDigits)!] }",
     "digits only, at most `longest`, filtered on the same line"),
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "let day = Int(m.group(2)!.asciiDigits) {",
     "not a force unwrap of Int(...): an if-let; group 2 took part in the match"),
    ("AmikaCore/Sources/AmikaCore/BrainText.swift", "comps[3] = Int(six)! * [100_000, 10_000, 1000, 100, 10, 1][six.count - 1]",
     "1 to 6 ASCII digits, checked by the guard above"),
    # Collection ends with the count checked on the same line or just above.
    ("AmikaCore/Sources/AmikaCore/BrainCare.swift", "!run.isEmpty && m != nil && [\"thousand\", \"million\", \"billion\"].contains(run.last!)",
     "!run.isEmpty first on the line"),
    ("AmikaCore/Sources/AmikaCore/BrainChoice.swift", "(word.count == 1 && word.first!.isLetter",
     "word.count == 1 first"),
    ("AmikaCore/Sources/AmikaCore/DeviceDay.swift", "battery.count >= 2 ? battery.last!.t - battery.first!.t : nil",
     "count >= 2 first"),
    ("AmikaCore/Sources/AmikaCore/HandsCancelParse.swift", "let hourBest = most ? hours.max()! : hours.min()!",
     "hours maps `listed`, which the guard above found a best of (not empty)"),
    ("AmikaCore/Sources/AmikaCore/HandsLists.swift", "default: return items.dropLast().joined(separator: \", \") + \" and \" + items.last!",
     "the switch's 0 and 1 cases are above"),
    ("AmikaCore/Sources/AmikaCore/HandsSlot.swift", "if w.count > 1, [\"too\", \"also\"].contains(w.last!)",
     "w.count > 1 first"),
    ("AmikaCore/Sources/AmikaCore/Lab.swift", "min = sorted.first!", "guard !clean.isEmpty above"),
    ("AmikaCore/Sources/AmikaCore/Lab.swift", "max = sorted.last!", "guard !clean.isEmpty above"),
    ("AmikaCore/Sources/AmikaCore/Lab.swift", "?? samples.last!", "the guard above bound samples.first"),
    ("AmikaCore/Sources/AmikaCore/MemoryScreen.swift", "parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: \", \") + \" and \" + parts.last!",
     "guard !parts.isEmpty above"),
    ("AmikaCore/Sources/AmikaCore/Recap.swift", "bits.count == 1 ? bits[0] : bits.dropLast().joined(separator: \", \") + \" and \" + bits.last!",
     "guard !bits.isEmpty above"),
    ("AmikaCore/Sources/AmikaCore/Soul.swift", "t.unicodeScalars.count == 1 && test(t.unicodeScalars.first!)",
     "count == 1 first"),
    ("AmikaCore/Sources/AmikaCore/SpeaksFirstOpening.swift", "let last = words.last!.lowercased()",
     "guard !words.isEmpty just above"),
    ("AmikaCore/Sources/AmikaCore/MemoryRules.swift", "let last = scalars.lastIndex(where: { !isSpace($0) })!",
     "the guard above found a first such scalar, so a last one exists"),
    ("AmikaCore/Sources/AmikaCore/CrisisScreen.swift", "order.firstIndex(of: $0)! < order.firstIndex(of: $1)!",
     "order is CrisisCategory.allCases: every category is in it"),
]


def code_of(line: str, in_block: bool) -> tuple[str, bool]:
    """The line without its comment and the insides of its string literals; whether a \"\"\" string runs on."""
    out = []
    i, n = 0, len(line)
    if in_block:
        end = line.find('"""')
        if end < 0:
            return "", True
        i = end + 3
    while i < n:
        if line.startswith('"""', i):
            end = line.find('"""', i + 3)
            if end < 0:
                return "".join(out), True
            out.append('""')
            i = end + 3
            continue
        c = line[i]
        if line.startswith("//", i):
            break
        if c == '"':
            j = i + 1
            while j < n and line[j] != '"':
                j += 2 if line[j] == "\\" else 1
            out.append('"\\("' if "\\(" in line[i:j] else '""')
            i = j + 1
            continue
        out.append(c)
        i += 1
    return "".join(out), False


# A URL written whole in the source (`URL(string: "https://...")!`) is a constant: it parses or every test fails.
LITERAL_URL = re.compile(r'URL\(string: ""\)!')


def problems(text: str) -> list[tuple[int, str, str]]:
    found = []
    block = False
    for number, line in enumerate(text.split("\n"), 1):
        code, block = code_of(line, block)
        code = LITERAL_URL.sub("URL", code)
        for name, rule in RULES:
            if rule.search(code):
                found.append((number, name, line.strip()))
    return found


def shipping(file: Path) -> bool:
    parts = file.parts
    return not any(p.endswith("Tests") or p == "Tests" or p.endswith("UITests") for p in parts)


def main(argv: list[str]) -> int:
    targets = [Path(a) for a in argv] or [ROOT / d for d in DEFAULT]
    files = [f for t in targets for f in ([t] if t.is_file() else sorted(t.rglob("*.swift")) if t.is_dir() else [])]
    files = [f for f in files if shipping(f)]
    used: set[int] = set()
    bad = 0
    for file in files:
        shown = str(file.relative_to(ROOT) if file.is_relative_to(ROOT) else file)
        for number, name, line in problems(file.read_text(encoding="utf-8")):
            hit = [k for k, (path, piece, _) in enumerate(ALLOWED) if shown == path and piece in line]
            if hit:
                used.update(hit)
                continue
            bad += 1
            print(f"{shown}:{number}: {name}: {line}")
    if not argv:
        for k, (path, piece, _) in enumerate(ALLOWED):
            if k not in used:
                bad += 1
                print(f"lint_crash.py ALLOWED: nothing in {path} has `{piece}` any more: take the entry out")
    if bad:
        print(f"{bad} crash-class line(s): fix each, or add it to ALLOWED in lint_crash.py with why it cannot fail")
        return 1
    print(f"crash classes: none outside the allow-list in {len(files)} files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
