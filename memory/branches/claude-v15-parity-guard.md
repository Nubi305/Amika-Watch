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

## F-tests-1400 test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain still flakes under check_all load
On 2026-12-05 (parity-guard, 2c2fa7d) check_all quick failed only in amika-brain pytest at tests/test_ollama.py:210 (assert any(line.startswith('persona read:') ...)); tests/test_ollama.py alone passed 3 of 3 right after, and the full amika-brain pytest passed earlier the same day (1116 passed). D-073's fix does not cover it under load.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-tests-1401 Three honesty tests fail by the clock: day_care.repair drops 'Did you eat yet?' on a Saturday evening
On 2026-12-05 at 20:21 UTC (a Saturday), amika-brain pytest failed in tests/test_brain_protocol.py::test_asked_whether_she_is_an_ai_she_never_denies_it_whatever_the_model_wrote[...Did you eat yet?...], tests/test_bridge_live.py::test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial and tests/test_seam_bridge_paths.py::test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial: the reply lost 'Did you eat yet?'. honesty.repair_text keeps it; the her-day rule (day_care.repair, brain.py:647) drops it as her day given to him, since the weekend evening scene holds the word. The same three fail on a clean eedb04b and on parity-guard's 2c2fa7d, and pass with TZ=America/Los_Angeles or TZ=Asia/Tokyo (12:21 and 05:21 local). The tests do not pin the brain's clock.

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

## F-parity-1404 Parity left after PyPattern: 55 rule vectors, 545 memory cases, and their causes
Replaces F-parity-03.

After 2c2fa7d, the review's judge (tools/parity-fuzz, b853e60) showed 55 of 40,862 rule vectors differing. Later rounds brought this down: 29 after 10e7903, then 0 on seeds 7, 8 and 9 after 2a2d58a (round 4).

Memory and learn call: 545 of 63,385. The set is the same on e4d04b5, which has the lead's 3b1a4ea9 merged. Breakdown by cause, measured with scratchpad classify.py on the judge's diff-report:
1. Unicode version: 481 cases (oneLine, sentences, statements, chunksFrom, bare). Python 3.13 has Unicode 15.1, where U+1FAE9 and U+1FAEA are unassigned (Cn), so isprintable() is False and one_line turns them into a space. Swift's tables are newer and keep the emoji. Python is the reference, but Swift keeps the real emoji (iOS knows it). Python 3.14 (Unicode 16) would likely agree with Swift: not measured.
2. Final sigma: 55 cases (bare 54, factsFrom 1). MemoryRules uses String.lowercased(), 21 sites, which gives σ where Python's lower() gives a final ς. bare is MemoryRules.swift:744. Python is right.
3. OverflowError: 6 cases (eventDate, eventDay, threadOf, on "in 5000000 days" and "in 99999999999999999999 days"). Python's timedelta past year 9999 raises, and event_date catches only ValueError and StopIteration. learn_from then raises: brain._archive catches it, but nothing more is learned from that turn, and the backfill at memory.py:760 is not guarded. Swift gives 15716-06-01 for the first and nil for the second. Neither side is right; better is None on both.
4. Canonical-equivalence cache: 3 cases (stems, keyFor, topic, for "Café"). Swift's [String: …] caches compare canonically equivalent strings as equal, so NFD text gets the cached NFC stems (caf, not cafe), and the result depends on which form came first. Python is right.
None of these reaches crisis, guard or honesty.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
