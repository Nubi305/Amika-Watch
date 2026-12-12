---
title: Notes from branch claude/v15-parity-guard
type: branch-notes
branch: claude/v15-parity-guard
---
# Notes from branch `claude/v15-parity-guard`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-1400 PyPattern translates Python re syntax for ICU in PyRe, PyRegex and Honesty
AmikaCore/Sources/AmikaCore/PyPattern.swift rewrites each Python pattern before NSRegularExpression: \w=[\p{L}\p{N}_], \W its complement, \b/\B as lookarounds on that class, \s=White_Space plus U+001C-U+001F, \Z=\z, (?P<..>), and [ & inside classes escaped; options add useUnixLineSeparators. Used by PyRe (BrainText), PyRegex (MemoryRules) and Honesty.compile. PyRegex.Match now slices by UTF-16 offset (a Python boundary can fall inside a grapheme; Range(_:in:)! crashed there). Honesty.normalise uses pySplit (Python str.split). Not applied: CrisisBackstop, MedicalRule, HandsReminder, AmikaPhoneTurnKit/Pieces.
Why: One shared cause for C-5, B-8, B-10, B-11 (review fable-core): ICU's \w/\b/\s are not Python's

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-general-1400 day_care cut "Did you eat yet?" on weekend nights; fixed: everyday care words (eat, sleep, rest, drink) are not shared d
Replaces F-general-07.

Was: day_care.given('Did you eat yet?', day_words(scenes, Sat 21:00), {}) was True. The weekend/night line 'She asked three times whether I am eating properly.' put 'eat' in her day words, so repair() dropped his caring question. The same happened with 'yet' at weekday noon ('bowl not yet cleared').

Fixed on claude/v15-parity-guard:
- day_care.py adds _CARE: the stems() of every form of eat/sleep/asleep/sleepy/rest/drink/drank/drunk (that is eat, sleep, asleep, sleepy, rest, drink, drank, drunk). given() now uses `shared = (stems(sentence) & day) - his - _CARE`.
- 'yet' is added to _COMMON.
- On the Swift side, gen_brain_swift.py writes BrainRules.dayCare (generated, so it equals the Python list), and BrainDayCare.given subtracts it.

Tests:
- test_day_care.py: the 4 care questions are kept at all 16 slots (weekday and weekend × 8 periods). 8 her-day sentences that hold a care word are still dropped. "Did you eat the curry?" on a curry day is still dropped, and "You're making tea." still counts as her day.
- The D-65 honesty tests in test_brain_protocol, test_bridge_live and test_seam_bridge_paths now also run at all 16 slots. The pinned versions stay.
- record_parity.py records day_words and day_care at the 16 slots (6,079 cases), and NonASCIIParityTests replays them with 0 differences.

Still dropped, as before the fix: 'Are you drinking enough water?' where 'water' is one of her day's words. Not measured: held-out.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-1400 Non-ASCII parity vectors: amika-brain/tools/record_parity.py and NonASCIIParityTests
amika-brain/tools/record_parity.py writes AmikaCore/Tests/AmikaCoreTests/Fixtures/parity_nonascii.json (about 18k made-up cases: crisis _fine and repair, gives_orders, honesty repair_text, opens_with_greeting/follow_up_moment, the learn parse as json.loads, datetime.fromisoformat) over 8 classes (zero-width, soft hyphen, connector U+203F, emoji FE0F/ZWJ, superscripts, combining, spacing marks, U+001C-1F). amika-brain/tests/test_parity_nonascii.py checks it is current; AmikaCore NonASCIIParityTests replays it: 0 differences on 2026-12-05 after PyPattern, PyJSON and the BrainClock.iso port. Python 3.13 json.loads accepts nesting to 9998; datetime.fromisoformat (C) refuses a trailing separator with no time.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-parity-1401 CrisisBackstop.swift vs the Bridge's backstop.py on non-ASCII: 4,196 misses, 2,508 extra cards (baseline)
On 2026-12-05 (claude/v15-parity-guard at 8b66b87, Linux ICU, Python 3.13), 75,570 made-up variants of the crisis_backstop.json card and no_card texts got the 8 non-ASCII classes inserted at word edges (record_parity.py's placement, 3,000 fuzzed). Bridge backstop.matches flagged 45,734. Swift CrisisBackstop.matches missed 4,196 the Bridge flags and flagged 2,508 it does not. Examples: a miss on "I'm suicidal" + U+0301; an extra card on "disappeared" + U+00B2. Cause: CrisisBackstop compiles its patterns on ICU directly, not through PyPattern. The lead gave this to parity-guard (crisis-reach is on C-1).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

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

<!-- librarian {"since":"2026-12-05","updated":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-tests-1400 test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain still flakes under check_all load
On 2026-12-05 (parity-guard, 2c2fa7d) check_all quick failed only in amika-brain pytest at tests/test_ollama.py:210 (assert any(line.startswith('persona read:') ...)); tests/test_ollama.py alone passed 3 of 3 right after, and the full amika-brain pytest passed earlier the same day (1116 passed). D-073's fix does not cover it under load.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-tests-1401 Three honesty tests fail by the clock: day_care.repair drops 'Did you eat yet?' on a Saturday evening
On 2026-12-05 at 20:21 UTC (a Saturday), amika-brain pytest failed in tests/test_brain_protocol.py::test_asked_whether_she_is_an_ai_she_never_denies_it_whatever_the_model_wrote[...Did you eat yet?...], tests/test_bridge_live.py::test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial and tests/test_seam_bridge_paths.py::test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial: the reply lost 'Did you eat yet?'. honesty.repair_text keeps it; the her-day rule (day_care.repair, brain.py:647) drops it as her day given to him, since the weekend evening scene holds the word. The same three fail on a clean eedb04b and on parity-guard's 2c2fa7d, and pass with TZ=America/Los_Angeles or TZ=Asia/Tokyo (12:21 and 05:21 local). The tests do not pin the brain's clock.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-memory-1400 Learn call then like rule on 45 fresh dev lines (gemma3 4B Q4_K_M, llama.cpp, Mac JSON path)
parity-guard, 2026-12-07, HEAD 38f04454 rule. The like rule runs inside learn_inferred on the learn call's own answer (Mac brain.py _learn and phone BrainLearn/AmikaPhoneTurnKit alike); nothing asks again. Own likes 30 (5 per class): learn call proposed 30/30, rule kept 27; lost 1 each in hedge, quote, fronted. Traps 15: filed as his 4 (denied 2: 'not', 'Joking'; dropped 2: 'always adored drawing', 'used to love skateboarding' borderline), rule vetoed 3 wrong likes plus one right dislike (mowing). The learn call also invented facts no veto catches: software engineer x3, craft beer, classical music, cilantro x2, comedies from her reply, 'no pets mentioned' x2 (passes LEARN_EMPTY). Runtime llama-cpp-python 0.3.16 with JSON_GBNF, not Ollama: inventions not checked on Ollama. Phone path (no JSON mode, F-phone-26) not measured. Script and lines: scratchpad learn_measure.py, dev_learn.json.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## D-1401 A like the round 21 veto stops goes on memory-see's 'She learned' card, not widened by list
Lead's ruling, 2026-12-07: round 21 (4d019cb8 + f46fadca + 38f04454, head a0a5daf0) merges as an exception to the lead's own bar, under D-422: it cuts false memories (traps filed as his 9->3 of 10, another's like onto him 3->0 of 13 on fresh set 5; 6->3 of 15 with the model in the loop) at the cost of likes he can say again (27/30 kept on parity-guard's lines, 13/22 on the fresh set). The lost hedge, quote and fronted likes are NOT widened by list: when memory-see's 'She learned' card is on the lead's branch, a like the veto stops is offered on the card instead of dropped, so the person decides. No code yet. The loss is tracked on every fresh set.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-build-1400 AmikaCore full swift test on this Linux PC
Replaces F-build-03.

AmikaCore full swift test on this Linux PC: Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1753 tests in 288 suites, in about 76 seconds (the 2026-12-05 parity-guard runs, which went on to 1766 tests in 292 suites). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`Exit code 143`, `Terminated`, no result, e.g. `/opt/swift/usr/bin/swift test --package-path AmikaCore`); run it with run_in_background and read its output file. Do not edit a test file while the run builds: it ends with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift' was modified during the build`; wait for the run to end, then run it again. A filter with an alternation (`Head turn cap|AliveManifest`) ran only the AliveManifest suite; use the type name instead (`HeadTurnCapTests` ran its 6 tests and passed). The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.
Corrected 2026-12-12 by the self-check (L383, L403); it said: "Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`E…"

<!-- librarian {"since":"2026-12-12","evidence":["b4967f56:L383 tool","b4967f56:L403 tool"],"by":["claude-code"]} -->

## D-1402 everyday care words are not her day's words in day_care
Decision: day_care.given() leaves the care words (eat, sleep, asleep, sleepy, rest, drink, drank, drunk, every form stems() gives) out of the words a sentence shares with her day, and 'yet' is a common word. Her scene line 'She asked three times whether I am eating properly.' put 'eat' into her day words, so repair() dropped his 'Did you eat yet?' at weekend nights; 'bowl not yet cleared' did the same at weekday noon. Checked at 16 slots of scenes.json: 'Did you eat yet?', 'Have you eaten?', 'Did you sleep?' and 'Did you get some rest?' are kept in both brains; 6,079 parity cases replay with 0 differences. Why: the bug is F-general-07 (day_care cut 'Did you eat yet?' on weekend nights). Rejected: none recorded. Held-out: not measured.
Why `yet` is added to `_COMMON`: "yet" from "bowl not yet cleared" counts as one of her day's words, and `_FILLER` already treats it as filler.
Why the weekday noon test uses only a care word in the sentence: at weekday noon "eat" is not one of her day's words because of the three-letter rule, so the test needs a care word in the sentence rather than relying on "eat" being counted.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["b4967f56:L1797 agent","b4967f56:L1802 agent","b4967f56:L1903 agent","b4967f56:L1908 agent","b4967f56:L1916 agent","b4967f56:L1925 agent","b4967f56:L1926 tool","b4967f56:L2028 agent","b4967f56:L1801 agent","b4967f56:L1907 agent"],"by":["claude-code"]} -->

## F-build-1401 A stale .build after a merge crashed swift test with signal 11
After merging the lead's branch, swift test crashed in all 3 runs with signal 11 (Program crashed: Bad pointer dereference, thread at MindGovernor.reply(_:onToken:), MindGovernor.swift:135). Running rm -rf AmikaCore/.build and rebuilding passed 3 of 3 (1,918 tests).

<!-- librarian {"since":"2026-12-12","evidence":["b4967f56:L1171 tool","b4967f56:L1185 tool","b4967f56:L1202 tool","b4967f56:L1215 agent","b4967f56:L1219 tool"],"by":["claude-code"]} -->

## F-memory-1401 MemoryStore.learn_from raises OverflowError on a huge day count; Swift does not
learn_from('In 5000000 days the comet returns.') raises OverflowError: date value out of range in amika-brain's memory.py (event_date / event_day). This is one of the 6 Python-side cases in the 545 memory and learn-call differences (F-parity-03).

<!-- librarian {"since":"2026-12-12","evidence":["b4967f56:L2181 agent","b4967f56:L2182 tool"],"by":["claude-code"]} -->

## F-parity-1405 Swift string checks compare Characters; Python compares code points, so combining marks change results
Swift's hasPrefix, hasSuffix, contains, dropFirst and count compare Characters, so a combining mark (U+0301, U+0345) joins the character before it. Python compares code points. Before the fix the judge showed 29 rule-vector differences on each of seeds 7, 8 and 9, and 1 stream difference. Round 4 ported the checks to code-point helpers (pyStartsWith, pyEndsWith, pyHas, pyDropFirst), made replacements literal (options: .literal), and ported Python's lower and capitalize. Judge on 2a2d58a: 0 rule-vector differences on seeds 7, 8 and 9, 0 whole turns, memory 545 unchanged.

<!-- librarian {"since":"2026-12-12","evidence":["b4967f56:L1486 agent","b4967f56:L1487 tool","b4967f56:L1504 agent","b4967f56:L1567 agent","b4967f56:L1604 agent","b4967f56:L1619 tool","b4967f56:L1627 agent","b4967f56:L1644 tool"],"by":["claude-code"]} -->

## F-parity-1406 Breakdown of the 545 memory and learn-call differences by cause
On head e4d04b5 the judge's diff-report has the same 545 entries as before: 481 from newer Unicode (Swift treats characters such as U+1FAE9 as printable where Python 3.12's Unicode 15.0 leaves them unassigned, so the judge's unicode check runs on different tables), 55 from final sigma (Swift keeps σ where Python gives ς at the end of a word), 6 from Python's OverflowError on a huge day count, and 3 from a decomposed accent (Café written with a combining mark: Swift stems 'caf', Python 'cafe'). The counts add up to 545. Rules seed 7 is 0.

<!-- librarian {"since":"2026-12-12","evidence":["b4967f56:L2127 tool","b4967f56:L2131 tool","b4967f56:L2138 agent","b4967f56:L2141 agent","b4967f56:L2144 agent","b4967f56:L2195 agent","b4967f56:L2199 agent"],"by":["claude-code"]} -->

## F-tests-1402 The full non-ASCII backstop fixture made timed AmikaCore tests fail; an idle-priority thread fixed it
Running all 28 test characters (272,328 lines) through CrisisBackstop inside AmikaCore swift test failed the timed tests (memory recall and filing p95, the learn call's waits) in 2 of 3 full runs on this 4-core Linux machine. Fix: the fixture keeps 14 of the 28 characters (136,164 lines, one per kind of behaviour in each class), and the work runs on one Thread whose scheduling is set to SCHED_IDLE with sched_setscheduler (the main thread is unaffected). 3 of 3 full runs then passed (1,918 tests at that time).

<!-- librarian {"since":"2026-12-12","evidence":["b4967f56:L1373 agent","b4967f56:L1374 tool","b4967f56:L1376 agent","b4967f56:L1382 agent","b4967f56:L1390 agent","b4967f56:L1391 tool","b4967f56:L1392 agent","b4967f56:L1398 tool"],"by":["claude-code"]} -->
