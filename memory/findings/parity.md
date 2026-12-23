---
title: Parity
type: findings
---
# Parity

## F-parity-01 Non-ASCII parity vectors: amika-brain/tools/record_parity.py and NonASCIIParityTests
amika-brain/tools/record_parity.py writes AmikaCore/Tests/AmikaCoreTests/Fixtures/parity_nonascii.json (about 18k made-up cases: crisis _fine and repair, gives_orders, honesty repair_text, opens_with_greeting/follow_up_moment, the learn parse as json.loads, datetime.fromisoformat) over 8 classes (zero-width, soft hyphen, connector U+203F, emoji FE0F/ZWJ, superscripts, combining, spacing marks, U+001C-1F). amika-brain/tests/test_parity_nonascii.py checks it is current; AmikaCore NonASCIIParityTests replays it: 0 differences on 2026-12-05 after PyPattern, PyJSON and the BrainClock.iso port. Python 3.13 json.loads accepts nesting to 9998; datetime.fromisoformat (C) refuses a trailing separator with no time.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-02 CrisisBackstop.swift vs the Bridge's backstop.py on non-ASCII: 4,196 misses, 2,508 extra cards (baseline)
On 2026-12-05 (claude/v15-parity-guard at 8b66b87, Linux ICU, Python 3.13), 75,570 made-up variants of the crisis_backstop.json card and no_card texts got the 8 non-ASCII classes inserted at word edges (record_parity.py's placement, 3,000 fuzzed). Bridge backstop.matches flagged 45,734. Swift CrisisBackstop.matches missed 4,196 the Bridge flags and flagged 2,508 it does not. Examples: a miss on "I'm suicidal" + U+0301; an extra card on "disappeared" + U+00B2. Cause: CrisisBackstop compiles its patterns on ICU directly, not through PyPattern. The lead gave this to parity-guard (crisis-reach is on C-1).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-03 Parity left after PyPattern: 55 rule vectors, 545 memory cases, and their causes
After 2c2fa7d, the review's judge (tools/parity-fuzz, b853e60) shows 55 of 40,862 rule vectors differ: day_asks_her 12, py_capitalize 16, py_lower 4, stem 4, recall_asks 8, parse 9, emotion 1, stream 1. Causes: (1) Swift pyLower/pyCapitalize differ from Python str.lower/capitalize on ß, ligatures, titlecase digraphs (ǅ) and final sigma; (2) Swift checks by Character (hasSuffix/contains("?") with a combining mark after it, BrainCare.swift:166, :443, and the reply parser); (3) Unicode-version gaps between Python 3.13 (15.1) and ICU. Memory: 545 of 63,385, mostly oneLine (Unicode 15.1 printability), sentences/stems (NFC vs NFD cache key), ß in distress, OverflowError on far days. None reaches the crisis repair, the help segment or the injection guard; the lead deferred them.

After 10e7903 (the fable-core reviewer's round-3 fixes: IGNORECASE scoped by group, case-locked classes, braced escapes, ? by code point), parity-guard reported the reviewer's parity-fuzz at 29 rule vectors on seed 7 and 29 on seed 8 (966 before PyPattern), 0 newly differing; crisis, guard, bridge, untrusted, ctxline and honesty kinds 0; whole turns 48 to 0; memory and learn call 706 to 545, 0 new.

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-1402 Parity left after PyPattern: 55 rule vectors, 545 memory cases, and their causes
After 2c2fa7d, the review's judge (tools/parity-fuzz, b853e60) shows 55 of 40,862 rule vectors differ: day_asks_her 12, py_capitalize 16, py_lower 4, stem 4, recall_asks 8, parse 9, emotion 1, stream 1. Causes: (1) Swift pyLower/pyCapitalize differ from Python str.lower/capitalize on ß, ligatures, titlecase digraphs (ǅ) and final sigma; (2) Swift checks by Character (hasSuffix/contains("?") with a combining mark after it, BrainCare.swift:166, :443, and the reply parser); (3) Unicode-version gaps between Python 3.13 (15.1) and ICU. Memory: 545 of 63,385, mostly oneLine (Unicode 15.1 printability), sentences/stems (NFC vs NFD cache key), ß in distress, OverflowError on far days. None reaches the crisis repair, the help segment or the injection guard; the lead deferred them.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-1403 CrisisBackstop.swift now agrees with backstop.py on non-ASCII input (closes F-parity-1401)
On 2026-12-05 (parity-guard, after merging the lead's 1ab2bb7), CrisisBackstop compiles its frames, exceptions and phrases through PyPattern.translate(ignoreCase: true), so Python's \w, \b and IGNORECASE apply, and normalise compares code points: a Swift Character compares by canonical equivalence, which read U+2000 and U+2001 as spaces and U+1FEF and U+1FFD as apostrophes, while backstop.py does not. Counts, misses (the Bridge cards, Swift does not) / extras (Swift cards, the Bridge does not): on the 75,570 seed-7 vectors from 150 bases, 4,196 / 2,508 before and 0 / 0 after; on 258,644 seed-8 vectors from all 399 bases, 8,808 / 6,116 before and 0 / 0 after. Example of a miss before: 'Cut myself' + U+0301 + ' some slack' (the mark breaks the exception, and Python cards it). CI fixture: AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_backstop_nonascii.json (479 KB; 399 bases x 28 characters x every placement = 272,328 lines kept as 0/1 flags, plus 3,000 fuzz lines), written by amika-watch-bridge/tools/record_backstop_parity.py and checked by tests/test_backstop_nonascii.py; CrisisBackstopNonASCIITests replays it and fails on the old Swift.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-1404 Parity left after PyPattern: 55 rule vectors, 545 memory cases, and their causes
F-parity-03's 545 memory differences, by cause, and what the lead decided (round 5 on claude/v15-parity-guard):

1. Unicode version, 481 cases (oneLine 125, sentences 126, statements 125, chunksFrom 104, factsFrom 1): ACCEPTED. Python 3.13's tables (15.1) have U+1FAE9 unassigned, so isprintable() is False. Swift's tables know it. tools/parity-fuzz (now in this branch) tells these cases apart by rule: gen.py records Python's answer with each set of Python-unassigned code points taken out; MemoryDiffTests counts a case as Unicode-version when Swift knows some of those code points and, with exactly those taken out, both sides agree. They are reported in unicode-report.txt and on their own line; the headline counts the rest.
2. Final sigma, 55 cases: FIXED. MemoryRules' 21 lowercased() calls are now pyLower.
3. OverflowError past year 9999, 6 cases: FIXED on both sides. Python's event_date catches OverflowError and returns None. This changes amika-brain on the Mac for the better: learn_from and the backfill no longer raise, so the rest of his turn is learned. Swift uses addingChecked: nil past 9999-12-31 or on Int overflow. Before, a 19-digit day count could trap on `ordinal + days`.
4. Canonical-equivalence cache keys, 3 cases: FIXED. MemoryRules' stem and stems caches are keyed by ScalarKey (UTF-8 equality). phone-hands' epoch checks and lock order are unchanged. MemoryStore's bareCache is the same kind of key; it was left alone (it belongs to phone-memory, and its outputs are compared with canonical ==).

Judge after the round: memory mismatches 0, Unicode-version 481, rule vectors 0 on seeds 7/8/9, turns 0. The same judge on the code before the round shows 61 mismatches and the same 481: the rule hid none of the others.

Also found: AmikaCore/Tests/AmikaCoreTests/Fixtures/brain_turns.json goes stale every day. The recall labels ("in 6 days") come from the wall clock, so record_turns --check fails on any head once the date changes. It was re-recorded on 2026-12-06; my changes alter no turn (compared byte for byte).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-1800 Swift PyRe has no back-reference replacement and no split
Swift's PyRe in AmikaCore/Sources/AmikaCore/BrainText.swift has no back-reference replacement (Python's \1 in sub) and no split. Port Python regex code that uses them by putting the replacement in code on both sides; for recall_care _SPOKEN this is one pattern plus a Swift sub with a closure. A split helper was added for the clause test.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L784 agent","3534add4:L790 agent","3534add4:L796 tool"],"by":["claude-code"]} -->

## F-parity-1900 tools/parity-fuzz does not run on the current recall_care.repair
tools/parity-fuzz/rules/gen_vectors.py still calls recall_care.repair(s) with one argument; the function now takes (segments, ground, line). The Python side fails with: TypeError: repair() missing 2 required positional arguments: 'ground' and 'line'. The Swift side calls BrainRecallCare.repair(S(a[0])) in tools/parity-fuzz/swift/ParityVectorsTests.swift line 62, which is also stale. For one run the recall_repair kind was left out by a temporary patch, then both files were restored with git checkout; the lead must fix them.

<!-- librarian {"since":"2026-12-12","evidence":["1636f301:L8119 tool","1636f301:L8123 agent","1636f301:L8129 tool","1636f301:L8151 agent","1636f301:L8162 tool","1636f301:L8192 agent"],"by":["claude-code"]} -->

## F-parity-1901 Regenerating the Swift parity vectors after rule edits
Run from amika-brain/ with PYTHONPATH=. and the venv python /home/user/Amika-Watch/amika-watch-bridge/.venv/bin/python: `tools/gen_honesty_swift.py` writes Honesty.swift (42 patterns); `tools/gen_deed_swift.py` writes BrainDeedRules.swift; `tools/deed_vectors.py` writes AmikaCore/Tests/AmikaCoreTests/Fixtures/deed_care.json (6294 vectors, with --check to test staleness); `tools/record_turns.py` writes Fixtures/brain_turns.json (291 turns). Each of these must be rerun after a rule change, or the Swift test that compares it fails.
Corrected 2026-12-13 by the self-check (L14316); it said: "Run from amika-brain/ with PYTHONPATH=. and the venv python /home/user/Amika-Watch/amika-watch-bridge/.venv/bin/python: `tools/gen_honesty_swift.py` writes Honesty.swift (42 patterns); `tools/gen_deed_swift.py` writes BrainDeedRules.swift;…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["1636f301:L12050 tool","1636f301:L12131 tool","1636f301:L12236 tool","1636f301:L12251 tool","1636f301:L12341 tool","1636f301:L12407 tool","1636f301:L13606 tool","1636f301:L13669 tool"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-parity-75400 Soul fixtures must be regenerated after rule edits
A test_soul.py fixture check fails with: "AmikaCore/Tests/AmikaCoreTests/Fixtures/soul/soul_cases.json differs from what soul.py / agent_policy.py give: run tools/soul_fixtures.py". Fix: run tools/soul_fixtures.py, which rewrites soul_cases.json and agent_cases.json.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1665 tool","7cf8833f:L1676 agent","7cf8833f:L1681 tool"],"missed":["2026-12-18 known_failure"],"by":["claude-code"]} -->

## F-parity-4200 The Python bridge has no straight() helper; the apostrophe table is copied
Tried: `grep -n "^def straight" bridge/*.py` in amika-watch-bridge found nothing. `straight` lives in amika-brain/amika_brain/memory.py (line 92). Worked: place_remind.py copies its marks table as `_MARKS`, and home_ask.py does the same.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L246 agent","e43d8c98:L251 agent","e43d8c98:L253 tool"],"by":["claude-code"]} -->

## F-parity-75401 Swift String == treats canonically equivalent text as equal
Swift's `==` on String treats the Hangul jamo pair U+1100 U+1161 and the single character U+AC00 as equal, so a dedupe with `contains` drops the canonical form. Python compares code points. Fix: compare `unicodeScalars.elementsEqual` in `Soul.screenTexts`. Seen while matching soul.py `screen_texts` (review 8).

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6226 tool","7cf8833f:L6230 agent","7cf8833f:L6232 tool","7cf8833f:L6237 agent"],"by":["claude-code"]} -->

## F-parity-75402 MemoryRules PyRegex straightens apostrophe marks before matching
`PyRegex` in `AmikaCore/Sources/AmikaCore/MemoryRules.swift` replaces every apostrophe-like mark (U+2019, U+02BC and others, MemoryRules.marks (unverified)) with ' before matching. Python's soul.py does not, so `suʼicide` matched in Python (['suicide']) and not in Swift (DBG1 []). The ICU regex itself was fine; the wrapper was the cause.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6127 tool","7cf8833f:L6168 tool","7cf8833f:L6180 tool","7cf8833f:L6184 agent"],"by":["claude-code"]} -->
