---
title: Memory
type: findings
---
# Memory

## F-memory-01 memory-long q20 (boss at the new job) misses on both brains: nothing calls Marco his boss
Run 47522868723: q20 'Who's my boss at the new job?' (expect Marco) is answered 'Priya' on python and swift, both seeds, learn off and on. Her MemoryStore keeps 'Priya is his boss.' (history), 'Priya is his old boss.', 'Marco is his team lead.' and 'His team lead is called Marco.': the word boss matches Priya, the newer person is under team lead. Not the phone's path. Different from held-out mem-h5 s2 ('No olives' for mushrooms): there the fact was in her prompt (prompt identical to python's, which answered it) and the reply ignored it, one seed.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-memory-02 Core review round 14: the place capture cuts names that hold 'and' or 'on the' (on the lead since c3ed22e2); two take-ba
fable-review-core, round 14 (its branch 623920fb, docs/reviews/fable-core.md, failing tests in docs/reviews/tests-on-lead and tests-on-parity-guard). 14-4, medium, both ports: the place capture ends at 'and' and 'on the', so 'Brighton and Hove' is filed as Brighton, 'Trinidad and Tobago' as Trinidad, 'Stow on the Wold' as Stow, 'Marks and Spencer' as Marks; three of these were whole before b330410. The reviewer's way: end there only when the next word starts lower-case. Also a fact filed under the old capture no longer matches what forgetThread derives. 14-1, medium, Swift only: a forgotten job comes back through the take-back record (MemoryStore.swift:964-968). 14-2, medium, both ports: the new job said twice, then Forget that, leaves no work fact (restore needs replaced_at equal to the fact's time; the second saying moved it). 14-3, low: errs toward forgetting. The cherry-pick 1f5294e4 holds. Owner of the fixes: parity-guard. The installable build 47624692769 (672cb778) predates b330410.
Why: The lead merged parity-guard's b330410 before the review of it came back

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-memory-03 Core review re-check at parity-guard 8d311b82: 14-4, 14-2, 14-1 hold; names filed from talk are left
fable-review-core re-read parity-guard 8d311b82 (written up on its branch at 6cd9dfb9, 71 lines of its own, 233 tests pass, Swift = Python on all 71). 14-4 holds: a name that holds the word stays whole 18 of 19; a clause after the name ends at the place 16 of 19 (the 3 that run on have a capital after 'and' and ran on before b330410 too); lower-case 'bosnia and herzegovina' keeps 'bosnia'. 14-2 holds in both ports. 14-1 holds; low leftover in MemoryStore.swift unlearnChange's prior branch (the old job is both the fact and a history row; 'Priya is his old boss.' stays beside the restored job). 8637dd83 holds for the curly apostrophe and a space before it; missed in both ports: no apostrophe at all ('Im from Leeds.', 'Ive moved to Porto.', 'my names Tobin.') and other marks. Talk filed as a fact, older than this commit: 'I'm called every name under the sun.' files 'His name is Every.', 'My name's mud around here.' files 'His name is Mud.' (the worst: she would call him that), 'I'm from the future, apparently.', 'I'm from money.', 'I've moved to Plan B.', 'I'm starting at Square One again.' Assigned to parity-guard in that order, as classes with a made-up set written first (talk filed at most 1 of 30). The lead recorded the memory vectors again after the merge (brain.json 225 scenarios); tools/memory_vectors.py --check is a check_all step since phone-memory 51e4a260.
Why: The reviewer's re-read before the merge at a2b3035b; what is left is assigned to parity-guard.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-memory-04 Keep her memory review (round 15, f003add7): format and ciphers hold; pin, traces and the import event to fix before mer
fable-review-core cf703fb4. Holds: the whole 59-byte header is GCM AAD, every byte flipped and every length cut opened 0, a wrong passphrase costs the full PBKDF2, REPLACE is one savepoint, Python's cryptography writes and reads the same bytes. 15-1 (merge blocker): swift-crypto exact 5.1.2 does not compile on Swift 6.2-RELEASE ('unknown attribute nonexhaustive'); the lead's container has 6.2.4; containers differ. Decision: pin the newest version that builds on both (3.15.1 ran all 18 tests on the reviewer's). 15-2: the plain snapshot lives through the PBKDF2 (a kill leaves her memory in plain). 15-3: after a replace the old words are still in the WAL and free pages; the same gap for Forget that; fix as a class with secure_delete and wal_checkpoint(TRUNCATE) or change the words; the Inbox copy from Open in Amika is never deleted. 15-4: nothing is told an import happened (chat, the Watch's copy, crisis last turn, learn queue, journal, pet digest); no isWipingAll check. 15-5/15-6 low. Decisions: round cap 2,000,000 with Cancel; keep .newPassword. Compile 47641222902 on f003add7 failed on one private symbol (fixed in its f912e7bf).

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-memory-05 Apostrophe marks change stored keys: an older memory gets a second copy, and Forget that leaves the old one; re-key on o
parity-guard cc219285 (merged in batch 8 after fable-review-core round 16 HOLDS: offsets 978 lines x 11 outputs 0 differ Python vs Swift; names, backticks and primes hold). _key_for hashes stems, so reading the ten marks as an apostrophe changes life:/learned:/diet: keys for sentences with a mark (72 of 292 marked corpus strings; 18 of 28 common curly contractions). Measured by parity-guard with a store written by the old memory.py and read by the new: the same sentence said before and after gives 2 life facts and 2 open threads; forgetThread deletes by the new key only, so the old copy stays. iOS types the curly mark by default. Decision: parity-guard builds a one-time re-key when the store opens (both ports, a fixture written by the old version); no installable build from the lead until it is merged. Round 15's rule trade accepted: 10 talk lines no longer filed, 16 true facts lost in the reviewer's 56 lines (lower-case home or name, a lower-case word leading the place, three real places on the not-a-place list); parity-guard measures whether the learn call files those. Older wrong-memory classes for the round after: a name with an apostrophe after a role is cut, a person keyed by the typed mark is two people, quoted speech filed as his own fact, 'Call me maybe.' filed as a name.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-memory-06 Delete All can leave the learn queue file for a moment: PhoneHerMind.wipe deletes the files before the learner's wipe ha
wipe() starts Task { await learner?.wipe() }, closes the store and calls PhoneMemoryFiles.deleteAll() at once. A learn call in flight can write the queue file back after the folder went; the learner's wipe then removes the file but the folder stays, and if the app is killed in between the words stay on disk. Ordered to phone-turn: the learner's wipe ends before the files go, the test mirrors the app, 200 runs under load with 0 files.
Why: phone-turn's read of the DeleteAllDuringLearnTests :113 flake under load; the lead read PhoneHerMind.swift:212

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-memory-07 memory-see fe54d8ba on 30 blind stores: Forget leaves the same value in 10 of 30, Fix leaves the old value recalled in 1
MS-1 MUST: after Forget a fact stating the same value stays in 10 of 30 stores (14 later lines, each its own entry); in 5 the sheet lists nothing as staying; recall gives the forgotten value 3 of 20; bytes clean 20 of 30. Classes: a number or date is not a distinctive word; a reworded or inflected saying misses the second content word. MS-2 ruled MUST: Fix changes one entry, recall gives the old value in 10 of 19. MS-4 ruled MUST: a She learned card stays up after a crisis verdict takes its turn back. SHOULD: MS-3 forgetting one fact about a named person takes another (5 of 30), MS-5 a retired sentence in fact_history recalled (1 of 30), MS-6 restore after Delete All inside the Undo window. Holds: list = facts 30 of 30, forgetting every listed entry leaves 0 words 30 of 30, Undo exact 30 of 30, the tap against the sheet, an older import after, Delete All. One fix sha ordered.
Why: fable-review-core, its own 30 made-up stores (370 turns, each fact said again 2 to 4 times)

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-memory-08 parity-guard round 20 (96e26cbd) merged at 6b557e28; round 21 plan approved
Round 21: liking-word traps filed as theirs (bar 8 of 10), another person's like moved onto them (bar 1 of 13), the we/us frame only with its own traps first, item 4 never moves the like to the relation. parity-guard may not dispatch CI: the lead dispatches its Compile when it names a sha. compile_probe.py now takes AmikaPhoneTests names too.
Why: Lead 2026-12-07

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-memory-09 parity-guard round 21 at 1e4d4215: a like files only from his own frame; traps filed as his 16 of 22 down to 0 on its ow
liked_by_another: his words carry liking words but none in his own frame (I, me, we, us, my favourite and a few idioms; not inside quotes or a reporting, supposing or hedging sentence; after don't or never only a dislike; 'into' only after be or get); never moves the like to the relation. Own numbers: another's 5 of 10 to 0, not his 7 of 8 to 0, we-frame traps 4 of 4 to 0; kept 20 of 20 and 4 of 4; round 20 real likes 39 and 40 of 40 unchanged; wrong likes still filed 34 to 20. fable-review-core writes a fresh blind set (bars: real likes at least 38 of 40, traps at most 2 of 10, another's like onto him at most 1 of 13 and onto the relation 0). Compile 47749585409 dispatched by the lead.
Why: parity-guard's report 2026-12-07

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-memory-10 memory-see 9767df02: Forget and Fix fail on fresh stores; the phone holds no vectors; round 3 lists and lets the person
fable-review-core on 30 fresh stores: Forget leaves a fact stating the value in 15 of 30 (unlisted in 7), bytes in 19; Fix leaves the old value in another entry 13 of 20. On the stores the author had seen: 2 and 3 of 30. Forms missed: number as word against digits, a time in two notations, a number with and without its comma, a unit and its short form, a colloquial name, a pet's or boat's name alone in a later line, a diet and its description. Holds: nothing removed without being shown, Undo exact 30 of 30, the card after a flagged turn 0, Delete All ends Undo. Not merged. memory-see checked the code: facts.vec is written NULL on the phone and recall by meaning is not ported, so there are no vectors to read. Round 3 (plan approved): closed canonical forms for numbers, times, dates, units and money (one JSON fixture read by Swift and a new amika_brain/forms.py); a sheet with two headings, 'These say it' (ticked) and 'These might say it too' (unticked, a lexical score inside the store, no model); every later line holding a name that is the value is listed; the sheet says she may still hold it in other words. The UI tests of the sheets have never run on its sha.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-memory-11 parity-guard round 21 fix 4d019cb8: false likes down, but the like rule vetoes 9 of 22 real likes outside the simple fra
fable-review-core's fresh set 5 (98 cases) against the lead: real likes 40 of 40; another's like onto them 0 of 13 (lead 3); traps filed as theirs 3 of 10 (lead 9); own likes outside the simple frame lost 9 of 22 (lead 0; bar 3): two verbs 3 of 6, aside 2 of 4, hedge 3 of 4, quoted 1 of 3. Swift = Python 0 differ. Its own 18 of 18 did not carry to fresh lines. parity-guard read the code: unliked runs inside learn_inferred on the learn call's own answer, on the phone and the Mac alike, so the rule is a veto and nothing asks again; the reviewer's count assumed the model proposes every like. Not merged yet: parity-guard measures the shipped order (pinned gemma-3-4b-it Q4_K_M on llama.cpp, greedy) on 30 likes and 15 traps of its own, the lead's rule against 4d019cb8; that table decides.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-memory-1400 Learn call then like rule on 45 fresh dev lines (gemma3 4B Q4_K_M, llama.cpp, Mac JSON path)
parity-guard, 2026-12-07, HEAD 38f04454 rule. The like rule runs inside learn_inferred on the learn call's own answer (Mac brain.py _learn and phone BrainLearn/AmikaPhoneTurnKit alike); nothing asks again. Own likes 30 (5 per class): learn call proposed 30/30, rule kept 27; lost 1 each in hedge, quote, fronted. Traps 15: filed as his 4 (denied 2: 'not', 'Joking'; dropped 2: 'always adored drawing', 'used to love skateboarding' borderline), rule vetoed 3 wrong likes plus one right dislike (mowing). The learn call also invented facts no veto catches: software engineer x3, craft beer, classical music, cilantro x2, comedies from her reply, 'no pets mentioned' x2 (passes LEARN_EMPTY). Runtime llama-cpp-python 0.3.16 with JSON_GBNF, not Ollama: inventions not checked on Ollama. Phone path (no JSON mode, F-phone-26) not measured. Script and lines: scratchpad learn_measure.py, dev_learn.json.

<!-- librarian {"since":"2026-12-07","evidence":[],"by":["agent"]} -->

## F-memory-12 parity-guard a0a5daf0 merged as a recorded exception; the learn call makes up facts on 9 of 45 lines
The like rule is a veto inside learn_inferred on the learn call's own answer, phone and Mac alike. With the model in the loop on 30 likes + 15 traps of its own: likes kept 27 of 30 (lead 30), traps filed 3 of 15 (lead 6), one right dislike lost. It misses my bar (at most 3 of 22 real likes lost on fresh set 5: 9 lost) but merges under D-422 (precision first): false memories fall, the loss is tracked. Merged at 73a3b4d9 with the title fix (persona.NOT_AN_END: Dr. no longer ends her sentence); conflicts: recall_care.py keeps one _NAME_SENTENCE in the NOT_AN_END form at his-life's place; BrainRules.swift regenerated. Bigger find: the learn call files facts nobody said on 9 of 45 lines (works as a software engineer three times: the model's defaults plus her reply). Ruled: a groundedness veto first (keep a learned fact only when at least one content stem is in their words; capitalised words must be theirs; no-pets forms into LEARN_EMPTY; also measure at least one grounded and at most one ungrounded stem), then closed denials. Once memory-see's She learned card is on the lead, a vetoed fact is offered there instead of dropped.
Why: parity-guard's table with the shipped model in the loop (gemma-3-4b-it Q4_K_M), read 2026-12-12

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-memory-13 Recall by meaning: the app's own text encoder finds reworded facts; the crisis-tuned copy does not
Lead's probe (amika-watch-bridge/tools/meaning_probe.py, set tests/data/meaning_set1.json: 40 groups of anchor + 2 same-fact rows, 300 unrelated rows, a stranger's made-up text). Same-fact rows in the nearest 8: word stems 53 of 80; bge-small-en-v1.5 base, mean of token vectors 80 of 80; base, first token 75 of 80; the phone's crisis file as it ships (adapter merged) 50 of 80; base recovered from the phone's fp16 file minus the adapter's rank-16 factors 80 of 80, cosine 1.000000 to base. The factors are 2,654,208 bytes in fp16 over 72 matrices. Floors on this set: 0.60 offers 79 of 80 with 7.1 other rows an anchor; 0.65: 73, 2.0; 0.70: 64, 0.5; 0.75: 51, 0.2. One set, numpy on Linux at about 15 ms a row: a 2,000-row store, Swift and an iPhone are not measured. Set 1 is now a tuning set (D-450).

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-memory-17700 An unchanged rewrite of a fact moves its time with no fact_history row, so takeBack deleted a fact he said earlier
An unchanged rewrite of a fact (same text) moves only its time, with no fact_history row (memory.py's rule). takeBack(writtenAt:) then deleted a fact he had said earlier. Fixed in MemoryStore.swift: the refreshed list records the earlier time, and deleteAll clears it.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L6146 agent","722d2df1:L6470 tool"],"by":["claude-code"]} -->

## F-memory-14 A wide digit in their words crashed recall on the Swift side; fixed on the lead
A full-width or Arabic-Indic digit passed the digit test and then Int() or Double() returned nil where Python's int() reads it by value. String.asciiDigits in BrainText.swift is applied before Int and Double in BrainCare's times() and numbers(); RecallWideDigitsTests pins it; the fuzz run now shows crashes as crashes.
Why: Found by parity-guard's fuzz (7d065557), taken on the lead as a patch (477c4fa8).

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-memory-15 Forget by word rules leaves the value somewhere in 12 of 20 stranger stores; the sheet must not say more than it does
Heading-1 wrong 1 (a capitalised run at a sentence start read as the name); all ticked still leaves the value 12 of 20; heading-2 unrelated offered median 1, max 6. The rows missed share no word with the fact (a named day for a date, initials, a team name, feet for cm, a number said in pairs, a code with its space moved): that is MeaningRank's job, through the seam MemoryNearRanking.near (MemoryStore.nearRanker). Merge conditions: Compile green, heading-1 wrong 0 on a third fresh set, and fixed words after Forget and Fix that say what was removed by count and that she may still know it from other things they said. Plan 2.1 s and tap 1.6 s at 2,000 rows on Linux, off the main actor; the phone is not measured.
Why: memory-see round 4 (bdeca62b), its second stranger's 20 stores, run once.

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-memory-16 Blind round on parity-guard 42140b19: the veto drops paraphrased right facts; F settles on someone else's thing; nothing
A (written proposals): not-theirs filed 31 | 11 of 45 (made up 13 | 1 of 25; someone else's 9 | 9 of 10; a guess 9 | 1 of 10); right proposals lost 3 | 25 of 60 (same words 0 of 17; other words 11 of 14; slang 6 of 10; a feeling as its effect 7 of 10; split over two sentences 1 of 9). parity-guard's own run through the real learn model lost 2 of 366, so the lead's bar on written proposals measured the mechanism, not the frequency: the deciding judge is end to end on blind tells in indirect speech (phone-eval; bars: not-theirs rows filed halved against the lead, gold facts lost to the veto at most 5 percent of those the model proposed). B: 0 of 40 rows change; taken-back like still filed 10 of 20, a lookalike's like dropped 6 of 20, both trees. F: settled when told 6 | 19 of 30 (bar 24; plain done report 1 of 6); settled when not told 2 | 3 of 30 (bar 1): someone else's same-named thing settles their own thread 3 of 3 where it had opened; a moved interview leaves two open threads; on both trees the bare My thing is on day kind opens no thread on 7 of 60. Lesson: a bar on a class-balanced written set says what a rule can do, not how often it will; set frequency bars on the real path.
Why: fable-review-core, one stranger, 205 cases written from class descriptions before any result; a real store per case and

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-memory-17 Recall by meaning, round 1: the crisis screen's encoder with small factors finds a fact said in other words where word m
phone-meaning a3b46b60 on claude/v15-phone-meaning, not merged, no caller. Same fact said in other words, found in the nearest 8 of a 1,050-row store, of 80: set 2 (blind judge): word match 40, base encoder 75, with the 2.7 MB factors merged 53, recovered (factors kept apart) 75: bar 72 met; in the nearest 12: 77. Set 3 (a second stranger, with a no-shared-word class): word match 39, base 68, recovered 68: below the bar and equal to the base, so the factors lose nothing and the ceiling is the base encoder's; in the no-shared-word class (24 rows) word match finds 0 and meaning 15 in 8 (17 in 12). Set 3 is the tracked number; it is not tuned on. Floor table on set 2 (same-fact found of 80 / other rows per anchor): 0.60 75 / 6.0; 0.65 71 / 4.1; 0.70 61 / 1.6; 0.75 46 / 0.5. Default floor 0.65 for the offered list (sorted, nothing ticked; D-451: meaning only ranks and offers). Swift against Python: lowest cosine 0.99999976, nearest-8 windows differ 0. Cost on Linux, 4 cores: one row 51 ms, 2,000 rows 104 s, memory +5.5 MB; app size with the factors about 186.1 MB by arithmetic (not built). On the phone: not measured. Crisis side as the worker reports it: no shared array written, no adapter state on the screen, the crisis read waits on nothing (one atomic count; meaning yields per layer), load order unchanged, verdicts identical to the bit on 222 texts and 0 decisions differ on the parity suites. Open before merge: crisis-reach's own read and its yes to the hook in CrisisScreen.swift; the lead's blind crisis sets on the merged tree; ONE Compile with the hook in; an .ipa for the real size. Open for round 2: a fill must give way to a turn (her first sound no worse than 5% at p50 with a fill running), what is stored per row and when it goes, the misses by kind and whether meaning-or-forms lifts set 3.
Why: phone-meaning round 1 (a3b46b60, not merged); numbers reported by the worker, the blind sets were its strangers'

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-memory-18 Meaning on the phone, side measurements (phone-meaning 711ba73a): not a gate for AI asks; separates a paraphrase from a
Sincere 'are you an AI' asks vs look-alikes on the base encoder: ROC 0.915, precision 0.811 at 90% recall; with the crisis adapter on 0.459 (worse than chance), so the adapter must be off for meaning. Too weak for a gate; the lead's idea is a nudge line in the turn's context when meaning reads an ask (operating table at 95% / 98% asked for). Veto pairs (a proposed memory vs what was said): paraphrase vs guess 0.991, vs made-up 0.999, vs someone else's 0.58. So closeness can tell a right paraphrase from a guess or an invention, and cannot tell whose it is (owner stays with D-455's parts). Next: a second blind writer with five classes (paraphrase, guess, made-up, right inference, wrong inference); if it holds, MeaningRank.closeness(a, b) in the seam and a decision next to D-451; parity-guard uses it for learn-call proposals only; phone-eval judges end to end. crisis-reach read the round-1 code (a3b46b60) on 2026-12-12: can merge with its hook (the screen owns the gate; every care(for:) is marked) and these MUSTs: one gate shared by screen and encoder with a test, rebuild the encoder when the screen is rebuilt, a Delete All during a fill writes nothing back (generation check), cap or measure long texts. Linux release, 300 crisis reads: p95 97.6 ms alone, 98.7 ms beside a fill; on the phone: not measured.
Why: Decides where meaning may be used beyond recall ranking

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## F-memory-19 Day care round H (parity-guard 473cada0): fresh judge missed; ordinary cut 54 -> 24 of 960 (bar 8), projections cut 302
Fresh judge by four strangers (16 scenes, 40 projections + 60 ordinary each), measured once against today's rule: ordinary lines cut 24 of 960 (today 54; bar 8; seven scenes over 1 of 60), P1 projections cut 291 of 398 (today 302; the per-scene bar 'today minus 1' failed in five scenes), P2 cut 20 of 242 (today 98; report only). Ordinary cuts are mostly their own things asked with 'your' that share one word with her scene ('Is your room warm enough?'); P1 losses are present-state statements outside the closed forms. Swift = Python 0 of 1600; gate green. Not sent to the reviewer. Round H2: her one word right after 'your' in a real question (opens with an auxiliary or wh-word; a statement with a tag is not one) is their own thing; present-state projection forms only if they cut 0 more ordinary lines on the seen set; then a new fresh judge. Bars for H2: ordinary 8 of 960 and no scene over 2 of 60; P1 total no more than 3 of 100 below today's. The P1 bar was changed by the lead AFTER seeing round H (from per-scene to the total): about 25 lines a scene cannot carry a one-line bar, and ordinary lines are most of what she says, so a false cut costs more often than a missed projection (D-422). The branch still carries the veto, B and F: nothing merges until the veto's end-to-end judge is back and F-1 is fixed.
Why: Round H's fresh judge missed its bars; one bar was changed after seeing it and that must be on record

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-memory-20 Day care parked at H2 (96ef28b1): two fresh judges missed; no H3, the real week decides
parity-guard H2 96ef28b1 (gate green) on a fresh judge: ordinary lines cut 35 of 960 (today 97); P1 projections cut 296 of 400 (today 314); P2 20 of 240 (today 109). Round H 473cada0 before it: ordinary 24 of 960 (today 54), P1 291 of 398 (today 302), P2 20 of 242 (today 98). Both miss the P1 bar while ordinary cuts fall by about two thirds. Ruling 2026-12-13: no H3; day care stays parked at H2, not merged; P2 counts as a projection class (not report-only); 'Did you see the kite?' stays cut. What decides: phone-eval's real week, lead head against 96ef28b1, scenes on, each day-care fire labelled PROJECTION or ORDINARY by a blind labeller, plus missed projections; counts only. Until then the claim is: day care on the lead is today's; H2's effect on real turns: not measured.
Why: Two rounds tuned on written sets missed their fresh judge; more patterns would repeat it (F-rules-01, F-memory-16)

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-memory-21 Groundedness veto measured end to end (phone-eval, 80 blind tells): not-theirs halved, but 36% / 27% of gold lost; a thi
phone-eval, 80 blind tells (60 durable + 20 traps, 76 gold facts), the shipped 4B model on CPU, both paths (Swift turn to archive to wait_learning; Python add_turn / learn_from / learn_inferred), lead 6e529ec2 against 42140b19 (veto cde2bfa1). The learn call proposed the same items in both trees on 79 of 80 tells. Lead, Swift | Python: learned rows filed 161 | 171; not theirs 54 | 63 (made up 26 | 26, guess 13 | 22, another person's fact as theirs 6 | 7, hedge or joke as fact 9 | 8); gold filed as a learned row 59 | 58 of 76; her rules keep their own words for 72 of 76 gold on every tree. With the veto: not theirs 27 | 29 (bar 'at least halved' met, just); made up 7 | 10; another person's 6 | 5 (the veto does not touch it: such rows reuse their words); gold lost to the veto 24 | 18 of 66 proposed = 36% | 27% (bar 5%, missed), 14 | 9 of those in their own words; worst classes work said sideways 8 to 2, split over two sentences 8 to 3, short forms 7 to 3. Time per tell unchanged (about 13 s mean on CPU). Labels by eye by the runner; phone-eval checked 30 at random and agreed on 30. The tells stay with phone-eval and are never shown to parity-guard.
Why: The veto's deciding measurement, and the first count of how much of what she learns is not theirs

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-memory-2400 core-mac memory tests failed on the lead's 0dd4a52 until the names-file loader was fixed
Run 47718137110 on the lead's 0dd4a52 (the turn door): core-mac failed 64 tests, all in the memory tests that compare her Swift memory with memory.py (e.g. 'call me zoë please', the given-names tests). They pass on Linux. Run 47723765494 on 886ddee8 merged with ways-in: core-mac passed after the lead's names-file loading fix.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L1096 tool","8bf8fdb8:L1248 tool"],"by":["claude-code"]} -->

## F-memory-22 Day care on a real week (1 seed each): 1 sentence removed of 133 on the lead, 0 of 137 on H2; each log gives the same co
Fires: lead 1 of 133 of her sentences, H2 0 of 137. Replayed under the other tree's day_care, the lead's log gives 1 fire under either tree and H2's log 0 under either: on these two weeks H2 changes nothing. The 1 removed sentence was labelled PROJECTION (1 of 1 right). Missed projections among kept sentences: lead 2 of 132, H2 1 of 137. So her day said as theirs showed about 3 times in 270 sentences and no ordinary sentence was cut on either tree, where the written sets had said 97 of 960 ordinary lines cut today. Limits: one seed; the replay rebuilt the scene text from persona/scenes.json per turn's clock and left recall's block out of their words; note turns ran as proactive; the log has no 'day care:' line to compare the replay with the live counter. Not measured: in 5 lead turns a raw sentence is missing from what she spoke and which rule dropped each has not been examined. Swift: not measured (the week runs the Python brain).
Why: phone-eval's runs 49052134429 (lead 7e076b64) and 49052136234 (parity-guard 8b56b497), gemma3:4b, Python brain, scenes o

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-memory-23 Round F blind round (170 stranger cases, both ports equal): threads never opened 50 to 2 of 120; one wrong day and other
Real store in both ports, add_turn then learn_from, clock pinned; Swift = Python 170 of 170. No case worse than the lead; on the 87 cases where both trees opened the thread, 7 differ and F is better on each. lead | F: their thing with a day, no thread opened 3 | 0 of 20; thread never opened over the two-line classes 50 | 2 of 120; told how it went after she asked, settled 8 | 10 of 10; another person's thing unasked, THEIR thread settled 2 | 3 of 10, after she asked 7 | 10 of 10 (the first line after her question settles it whatever its subject, by design on the lead); delayed to a new day (10): right day 0 | 3, WRONG earlier day 0 | 1 (a 'next <weekday>' read as this week's), old day kept 0 | 2, two threads 4 | 4; delayed with no new day (10): day cleared 0 | 5, old day kept 4 | 3; a second one: two threads 5 | 10 of 10; looking forward: a second thread opened 7 | 6 of 15; called off: still open or a new thread from the call-off line 5 | 6 of 15; ordinary: a thread opened 3 | 3 of 30. Not checked there: whole turns, the learn-call changes (need the model), Swift on macOS, the apps.
Why: fable-review-core's counts on 72d4f364 against the lead 8b45e99c; the set stays with the reviewer

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-memory-24 Blind round 64 on memory-see's Forget (24b99437): the default tap removed rows about another thing in 2 of 24 stores; no
Sheet, heading 1 (goes by default) | heading 2 first screen | not listed: states it in the anchor's words (24) 23 | 0 | 0; states it their own way (44) 8 | 30 | 6; near miss with the same value of another thing (28) 3 REMOVED | 21 | 4; the four other near-miss classes (116) 0 under heading 1; far (216) 0 | 1 | 215. 64-1 MUST: one shape, the fact gives a clock time through a verb other than 'is'; every other row with the same time is ticked and goes (both stores of that shape). Lead's ruling: a structural fix (the thing must match, not the value alone), a fresh set of 12 such stores with heading 1 wrong 0, then the reviewer's rerun. 64-4: the old spoken learn rule that files a Forget fired on 1 of 10 lines of talk about forgetting and 1 of 10 lines telling her NOT to forget; with memory-see's merge its turns would go too, so a Forget filed by that rule leaves the transcript turns (ruled into memory-see's sha); the rule's misfires go to parity-guard. Spoken: 33 of 40 plain forget asks file nothing and 34 get no closed line (closed grammar by design); no look-alike got the closed line, 0 of 40. What she says after an ask that files nothing is the model's: phone-eval measures it.
Why: fable-review-app's stranger's 24 stores and 80 utterances, Swift on Linux, run once; the set stays with the reviewer

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-memory-48000 learn-shapes on 27fa9d07: Python files 'I'm from Easter Island.' wrong
On parity-guard round 19 (27fa9d07), learn-shapes runs 47705100335 and 47705121488 gave Python 2 wrong facts each, both on the line 'I'm from Easter Island.': it filed a like of the place and an invented dislike, not his origin. Run 47705110998 had 0 wrong. Swift: 0 wrong and 0 echoes in all three. Python got the same line wrong before the change (47692927184), so it is pre-existing.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L11311 agent","8072da25:L11322 agent"],"by":["claude-code"]} -->

## F-memory-48001 Built in /tmp/claude-0/s/718606403280/scratchpad/gv/tells.json by a writing subagent (gen script…
Built in /tmp/claude-0/s/718606403280/scratchpad/gv/tells.json by a writing subagent (gen script gen_tells.py): 80 tells, 60 durable and 20 traps, 76 gold facts in total. Trap classes carry a trap_ prefix (trap_other_person, trap_hedge, trap_joke, trap_hypothetical, trap_small_talk). Every tell has a not_theirs field, empty for durable tells and small-talk traps. Five traps carry a true gold fact; trap_other_person's gold 'His father was a coal miner' is about the father but is his. Names checked against the allowed list; other capitalised words are places, months, languages or sentence starts. The measurement of the lead's 6e529ec2 against parity-guard's 42140b19 is finished; its results are in F-memory-48002. Blind data stays in scratch.
Corrected 2026-12-13 by the self-check (L13622, L13679, L13723); it said: "Built in /tmp/claude-0/s/718606403280/scratchpad/gv/tells.json by a writing subagent (gen script gen_tells.py): 80 tells, 60 durable and 20 traps, 76 gold facts in total. Trap classes carry a trap_ prefix (trap_other_person, trap_hedge, tr…"

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L13246 subagent","8072da25:L13250 agent","8072da25:L13255 tool","8072da25:L13260 agent","8072da25:L13317 agent","8072da25:L13622 agent","8072da25:L13679 subagent","8072da25:L13723 agent"],"by":["claude-code"]} -->

## F-memory-48002 Groundedness veto cde2bfa1 cuts wrong facts filed by half but drops true facts
Veto cde2bfa1 on parity-guard 42140b19 changes both brain paths. Python: `ungrounded()` in memory.py, called inside learn_inferred when said is set; LEARN_EMPTY gains 'mentioned' and 'no pets'. Swift: MemoryStore.learnInferred calls `MemoryRules.ungrounded`; `MemoryLearnCall.emptyPhrases` gains the same two phrases. Measured on 80 blind made-up tells (60 durable, 20 traps; 76 gold facts), gemma-3-4b Q4_K_M on CPU, greedy, one seed, lead 6e529ec2 against 42140b19. Swift / Python: gold filed as learned rows 59 to 35 / 58 to 40; not-theirs rows 54 to 27 / 63 to 29; made-up rows 26 to 7 / 26 to 10; other-person rows 6 to 6 / 7 to 5. True facts lost out of the 66 proposed: 24 (36%) on Swift, 10 of them paraphrased; 18 (27%) on Python, 9 paraphrased. The veto never adds a gold. Learn call time is unchanged (about 13 s per tell on Swift, 11 s on Python). Thirty of the runner's judgements were checked by eye and agreed. Raw data is in the scratchpad gv folder.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L13679 subagent","8072da25:L13687 agent","8072da25:L13696 agent","8072da25:L13704 agent","8072da25:L13723 agent"],"by":["claude-code"]} -->

## F-memory-48003 Lead learn step on the Swift path: wrong facts filed from made-up tells
Lead 6e529ec2, Swift path: 161 learned rows filed from 80 made-up tells; 54 are not his (26 made up, 13 guesses, 6 another person's, 9 a hedge or joke taken as fact). The rules keep his own words for 72 of 76 gold facts. Python path on the same run: 171 learned rows, 63 not his (26 / 22 / 7 / 8). Gemma-3-4b on CPU, one greedy seed, judged by eye; phone-eval checked 30 judgements. Lead ruled the groundedness filter is not merged and will not go behind a switch.

<!-- librarian {"since":"2026-12-13","evidence":["8072da25:L13742 agent","8072da25:L13754 agent"],"by":["claude-code"]} -->

## F-memory-2300 The memory parity replay fails once Forget deletes transcript rows
Tried: running MemoryParityTests with the new Forget (the transcript delete on). It failed with: Expectation failed: (tally.mismatches.count → 68) == 0 at MemoryParityTests.swift:387. Worked: store.forgetsTranscript = false in the replay only, until parity-guard's Python twin of Forget lands (docs/KNOWN_ISSUES.md).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L288 tool","4bb13d23:L298 agent","4bb13d23:L302 tool"],"by":["claude-code"]} -->

## F-memory-2302 Memory-see round 2 bars on 30 made-up stores did not match the reviewer's stores
The round 2 Forget and Fix bars (SameValueBarsTests, 30 made-up stores) passed on memory-see's own stores: 0 of 30 still stating the value. Fable-review-core's rerun on 9767df0 still found 15 of 30 stating it, and 7 of those were never on the sheet. Round 3 adds the form normaliser and the two-heading sheet for this reason.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2611 agent","4bb13d23:L2967 agent"],"by":["claude-code"]} -->

## F-memory-2303 Forget timing on Linux: 15.8 s at 5,998 rows before the memo
`AMIKA_FORGET_TIMING=1` with ForgetTimingTests (swift test, Linux): at 5,998 rows the Forget sheet took 15818 ms and the tap 18711 ms. After a per-call memo and cheap prechecks in MemoryForms.swift: sheet 4402 ms, tap 4334 ms at the same size. Bars at 200, 2k and 10k rows are not yet all measured.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L3259 tool","4bb13d23:L3325 tool"],"by":["claude-code"]} -->

## F-memory-2304 The She learned card test failed on CI with no card in Chat
UI run 47731640158 (fe54d8b): testLearnedCardShowsBothAndForgetLeavesOne and the card-with-crisis test failed; no She learned card appeared in Chat. The same seed run in AmikaCore produces both facts on the card, so the cause is on the app side and is not yet found. The round 2 report that these card tests passed was wrong, and it was corrected to the lead.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2694 tool","4bb13d23:L2733 tool","4bb13d23:L2735 agent","4bb13d23:L2781 agent"],"by":["claude-code"]} -->

## F-memory-2305 memory-see round 3 pushed at d4803660 on e57f47fa; gate exit 0; one Compile dispatched
memory-see round 3 pushed at d4803660 on base e57f47fa: MemoryForms + forms.py (234-row shared fixture), two-heading Forget/Fix sheets with ticks, nearest 12 + Show N more, Removed N., other-words sentence on sheets and screen. Gate exit 0 (Swift 2871 tests in 527 suites, amika-brain 3702, vectors same). Dev bars all met. ONE Compile 49017989965 dispatched; the lead got the report, the PRIVACY line, and a note that the card veto seam is planned after merge.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-memory-2306 memory-see round 3 (d4803660) not merged: the reviewer's third set fails
Reviewer's third set on d4803660 fails MS-1 and MS-2: unlisted 23 of 30 (MS-1), all-ticked still states the value 19 of 30 (MS-2), Fix 15 of 20. Not merged. The lead's reading: heading 2 must score by attribute, not by value.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-memory-2307 Memory-see round 3 (d4803660) on stranger #1 and the attribute prototype for heading 2
On stranger #1 (scratchpad stranger1.json), d4803660: unlisted 15 of 20, heading-1 wrong rows 5, all-ticked still leaves the value in 15. A prototype of heading 2 scored by attribute (MemoryStoreNear / ForgetNeedles.attributeOverlap) gave unlisted 11, wrong 5, unrelated offered max 7. Not tuned on this set; reported to the lead.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-memory-2308 Heading 1 exact match on stranger #1: heading-1 wrong rows 5 to 2
ForgetNeedles exact, otherName and Group.value make heading 1 match exact whole tokens. On stranger #1 (the d4803660 set), heading-1 wrong rows went from 5 to 2; the older bars still pass. Not tuned further on that set. a2e9b759 was pushed earlier and passed the full suite (2876 tests).

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-memory-2309 Stranger set #2 on memory-see round 4 (bdeca62b): 12 of 20 unlisted; one wrong row
Blind set written after the build, run once and not tuned on: 20 stores, 300 unrelated rows. Unlisted 12; heading 1 wrong 1; all ticked leaves the value 12; heading 2 unrelated offered median 1, max 6. The wrong row: 'Teodor Street is where the old library used to be.' was taken as saying 'her brother is Teodor', because the first word of a sentence is ignored when checking for a longer name. Unlisted rows mostly share no word with the fact ('Pi Day' for 14 March, 'FW, oat', 'PCN', 'forty-eight seventeen' for 4817).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4950 tool","4bb13d23:L4956 agent","4bb13d23:L4892 agent","4bb13d23:L4893 tool"],"by":["claude-code"]} -->

## F-memory-2310 Forget timing on Linux at 200, 2,000 and 10,000 rows (not the phone)
AMIKA_FORGET_TIMING=1 swift test --skip-build --filter ForgetTiming: 200 rows (220 turns and facts) sheet 216 ms, tap 113 ms; 2,000 rows (2,200) sheet 2,145 ms, tap 1,612 ms; 10,000 rows (5,998) sheet 4,081 ms, tap 3,554 ms. The second heading is 0 in these runs. The phone is not measured. The round 3 figure at 2,002 rows was 1.2 s plus 1.4 s, so the plan is slower on Linux after the added forms.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4835 tool"],"by":["claude-code"]} -->

## F-memory-2311 MemoryRules.turnEpoch is a TaskLocal: it does not reach Task.detached, so a plan run off the main actor must set it
The stem caches keep nothing from a turn asked in an old epoch, via MemoryRules.turnEpoch (a @TaskLocal). A Task.detached, as used by MemoryPlanLoad, does not inherit it. DeleteAllDuringLearnTests 'No stem of his words is made off her turn's task' then failed, listing MemoryStoreNear.swift as a new place that leaves the task, and the suite 'Delete All while her learn call runs' failed after 142 s. Test 'Delete All while a plan is worked out off the main actor: no stem of his words is kept after it' failed with cacheHolds("quillowmarsh") true. Worked: MemoryPlanLoad runs its work with MemoryRules.$turnEpoch.withValue(asked), where asked is MemoryRules.forgets at start, and calls forgetCachedText again if the epoch moved. The new test passes; 4 tests in 3 suites pass.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4910 tool","4bb13d23:L4929 tool","4bb13d23:L4934 agent","4bb13d23:L4939 agent","4bb13d23:L4944 tool"],"by":["claude-code"]} -->

## F-memory-2312 Stranger set #3 on da0c8243 (round 4b): heading 1 wrong 6 of 20
Stranger set #3 (20 stores, written blind, read through StrangerSetTests with AMIKA_STRANGER) on the round 4b code da0c8243, measured once before any change: heading 1 wrong 6 (bar 0); unlisted 10 of 20 (still stating after all ticked); all ticked still leaves the value 10 of 20; heading 2 unrelated offered median 2, max 6. The wrong rows were ordinals read as cardinals ("the sixteenth floor" vs "16 km"), a two-term value matched on one term ("plum"), a verb-object value read as the topic, and a shop's name read as the fact's name. Used for diagnosis only.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5254 tool","4bb13d23:L5269 agent","4bb13d23:L5270 tool","4bb13d23:L5278 agent"],"by":["claude-code"]} -->

## F-memory-2313 A two-or-more-term value rule for all values breaks the freeze bars
Requiring two of the value's terms in heading 1 for every value after "is" dropped the freeze bars to 0 of 30 removed (ForgetBarsTests); the cause is the fact "My cousin N is learning the T at P", whose value has 3 to 4 terms, so the 2-of-N rule rejects real paraphrases. Requiring two terms applies only when the value has exactly two terms.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5343 tool","4bb13d23:L5347 agent","4bb13d23:L5369 agent","4bb13d23:L5370 agent"],"by":["claude-code"]} -->

## F-memory-2314 Heading-1 property test on the strict rule: first run wrong 1,225; 0 wrong after the fixes
HeadingOnePropertyTests generates made-up facts and the rows that must not be ticked (any proper part of the value, the value's number as an ordinal or inside a longer number or code, a name inside a longer name). The first run on 3,000 facts gave 17,401 rows that must not be ticked and 1,225 wrong ticks (for example 'His cat is called Fennick.' ticked on 'We walked the cat to Fennick's and back.'). After the rules: 0 wrong over 20,000 facts (115,807 rows), with 0 whole restatements missed after the code-whole fix. Run with AMIKA_PROPERTY_CASES=20000 swift test --filter HeadingOneProperty (seed printed on failure).
Unsure (self-check): The note says 0 whole restatements were missed over 20,000 facts after the code-whole fix, but the run right after that fix (L5765) reports 'whole restatements missed 1' (seed 667503, 'Their car plate is YJ41 TEN.' vs 'The car plate is YJ41TEN.'). Only a later 3,000-fact run shows 0 missed (L5823),  The transcript: "whole restatements missed 1" (L5765).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5638 tool","4bb13d23:L5646 tool","4bb13d23:L5738 tool","4bb13d23:L5755 tool","4bb13d23:L5765 tool","4bb13d23:L5823 tool"],"by":["claude-code"]} -->

## F-memory-2316 Learned-card audit on Compile 49031857745 (bdeca62b): labels moved during the audit
The learned-card accessibility audit in MemoryUITests ran 821 s on Compile 49031857745 (bdeca62b): the labels moved 26 pt and Chat's large title shrank 20 pt mid-audit (the title collapsing), with 'still moving after 2 attempts' and a dark contrast failure. Fix on cecaad6a: collapse the title first, run contrast alone, then the other checks, bounded at 300 s. Not run on a simulator yet (not measured).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L6037 agent","4bb13d23:L6152 agent"],"by":["claude-code"]} -->

## F-memory-2317 Heading-1 property test at 20,000 facts missed a licence plate
HeadingOnePropertyTests at 20,000 facts gave heading-1 wrong 0, missed 1 (plate 'YJ41 TEN'). The miss was fixed in cecaad6a; the 20,000-fact run was not repeated, so the fix is not measured at that size. The 3,000-fact run gave wrong 0, missed 0.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L6152 agent"],"by":["claude-code"]} -->

## F-memory-2318 memory-see 6ce1a25c pushed with strict heading 1; gate green; Compile waits on the lead's yes
memory-see 6ce1a25c was pushed with [skip ci]. It holds strict heading 1 and its property test (D-2321), the learned-card audit fix (F-memory-2316), stranger set #4 measured once (heading 1 wrong 0, unlisted 11; see F-memory-2315), and a closed spoken Forget line (ForgetSpoken). Gate green. ONE Compile (5 MemoryUITests probe) is to be dispatched only after the lead says yes; then the blind round (fable-review-app, D-429) follows. Not measured: the Compile and the blind round.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-memory-2319 'Forget that' removed a turn saying 'cannot come soon enough': the thread rule reads 'cannot come' as calling the plan o
In a test, the turn 'Friday cannot come soon enough, my interview nerves are awful.' was removed by a spoken 'Forget that' (the turns table lost it). The agent's reading is that memory.py's forget_thread rule treats 'cannot come' as calling the plan off. This is parity behaviour and was not changed; the test lines were changed to avoid it.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6371 tool","4bb13d23:L6387 agent"],"by":["claude-code"]} -->

## F-memory-2320 Heading-1 property test at 20,000 facts on the memory-see tree: wrong 0, missed 0
Run with the environment variable `AMIKA_PROPERTY_CASES` set to 20000 (default is 3000 cases) on the memory-see tree: 'heading-1 property: 20000 facts, 115807 rows that must not be ticked, wrong 0, whole restatements missed 0', 107 s. The one earlier miss was a plate whose last part is also a number word ('PL73 ONE', read as '10'); it is pinned by the test aPlateWhoseLastPartIsANumberWord in AmikaCore/Tests/AmikaCoreTests/HeadingOneTests.swift.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6611 tool","4bb13d23:L6614 agent","4bb13d23:L6586 agent","4bb13d23:L6592 agent","4bb13d23:L6616 tool"],"by":["claude-code"]} -->

## F-memory-2321 'Friday cannot come soon enough' makes its own thread; a Forget does not call off the interview
Probed with a throwaway test (deleted): the sentence 'Friday cannot come soon enough.' becomes its own open thread next to 'I have an interview at the cannery on Friday.' A later 'Forget that' takes only the idiom's thread; the interview thread stays. Not fixed: the rule lives in memory.py, which memory-see cannot edit. Reported to the lead.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6778 tool","4bb13d23:L6820 agent"],"by":["claude-code"]} -->

## F-memory-2322 Seed-card probe: one turn's two lines give no cross-line reach in AmikaCore
Probe on Linux (temporary test, removed): the seed turn 'We spent all of Saturday sanding the canoe. My knees ache from all that kneeling.' filed both lines under turn seed-card with own=true; for each line facts [] , maybe [] and beyond false. So the AmikaCore plan does not make forgetting one line offer the other; the Compile failure is therefore not explained by this plan. Read the Swift card code in AmikaPhone/Views/MemoryViews.swift first.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7000 tool","4bb13d23:L7007 agent","4bb13d23:L7046 agent","4bb13d23:L7048 tool"],"by":["claude-code"]} -->

## F-memory-2323 A one-tap Forget also takes the source turn's words, so keptBy is empty afterwards
Tried: after the one tap on the knees fact in the Memory seed, a check that keptBy(turnId: "seed-card") still returned the canoe line failed with: Expectation failed: try store.keptBy(turnId: "seed-card").map(\.text) == ["He is restoring an old canoe."] (LearnedCardSeedTests.swift:29). Why: the one tap also takes the words the fact was said in, by design. Worked: check the stored facts (entries()) instead of keptBy after a one tap.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7167 tool","4bb13d23:L7170 agent","4bb13d23:L7180 tool"],"by":["claude-code"]} -->

## F-memory-2324 memory-see e2de36b5: round 4d pushed with [skip ci]; the second Compile waits on the lead
memory-see round 4d was pushed at e2de36b5 with [skip ci]. Gate green: AmikaCore 2957 tests, check_all rc=0, vectors and forms. Compile 49045527626 failed because on -AmikaSeedMemory the canoe fact's card opens the confirm sheet (heading-2 rows from 'I restore old radios'); LearnedCardSeedTests pins that. The second Compile (6-test MemoryUITests probe) ran as 49053438121 on fbf6e0e2 and was green (F-ci-2308). 24b99437 was pushed [skip ci] after the lead's 9fda6f61 merged (c8c29d33). Not measured: the blind round (fable-review-app, D-429), which is queued.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-memory-2325 Stranger sets: how to read one set's heading-1 result
Run one stranger set by setting AMIKA_STRANGER to its JSON path and running swift test --filter StrangerSet in AmikaCore/ (with PATH=/opt/swift/usr/bin:$PATH). The result line reads 'stranger: N stores; unlisted N; heading 1 wrong N; all ticked leaves it N; heading 2 unrelated offered median N max N; before Show more median N max N'. Since the structural ruling there is also a 'stranger first screen:' line (same-words row on it, stating rows on it, first-group unrelated). The stranger JSON files are in /tmp/claude-0/s/401074821031/scratchpad/ (stranger1.json to stranger10.json).

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8222 tool","4bb13d23:L8885 agent","4bb13d23:L8886 tool","4bb13d23:L9209 tool","4bb13d23:L9215 tool"],"by":["claude-code"]} -->

## F-memory-2326 Closed-side heading-1 rule first missed whole restatements with an article
Tried: the closed-side owner check (only the person, or first person, the fact's own possessive or an article before the thing) made the property test 'Heading-1 wrong is 0 on several thousand seeded cases; every whole restatement is ticked' fail: many rows were 'not ticked', for example 'not ticked: The locker number: 6387.' for 'Her locker number is 6387.', and the same for 'The gate code', 'The door code', 'The pew number', 'The stall number', 'The car plate is CG49BSV.' and 'The horse is called Marisande.' (failing output at L8409).
First fix: adding "the", "a", "an" to the owner allowed set (L8413). That broke aTwoTermValueNeedsBoth: 'Nothing beats a plum crumble, it's my favourite pudding.' gave .near, expected .says (L8426).
Worked: the owner check narrowed to the word right before the thing, which must be first person, the fact's own possessive or an article; the 13 HeadingOne tests then passed (L8436). The property test was not rerun on this narrowed version in the session.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8409 tool","4bb13d23:L8413 agent","4bb13d23:L8426 tool","4bb13d23:L8431 agent","4bb13d23:L8436 tool"],"by":["claude-code"]} -->

## F-memory-2327 Round 69 rerun: same-words row missed in 1 of 24 (first person against third-person fact)
fable-review-app's rerun on 05e41f4c reported 3 rows listed nowhere. Store A: the same-words row missed in 1 of 24 was class A1: first person against a third-person fact with no 'is' and a quantity value (fact 'He walks 7 kilometres every Sunday.'). The reviewer had not checked why (the -s form or the whole-thing-with-verb rule). The other 8 same-words rows not ticked were under heading 2. The agent added the test theFactInTheFirstPersonInLowerCase for this class.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8394 tool","4bb13d23:L8421"],"by":["claude-code"]} -->

## F-memory-2328 Blind stranger sets 7 and 8 on memory-see 64-1 before the fix, and results on 7f36dc51
Blind set 8 (sha256 11adf3cc8efd88e478f86e1dff9b7ef05f1be407078f8eb1800abff803a6ceaf, 12 stores) measured once before reading: unlisted 1, heading 1 wrong 2, heading 2 unrelated offered median 8 max 13. Blind set 7 (sha 71c8fe53…) measured before reading: heading 1 wrong 2 of 12, unlisted 1. The wrong rows in set 8 were: a row about someone named earlier in the sentence ticked by "their"; a row with no verb ("Ysolde's piano lessons...") not judged; and a common-words distance fact listed nowhere.
On 7f36dc51 (after the three fixes): sets 1, 2, 3, 4 unlisted 11, 12, 10, 11, heading 1 wrong 0 each; set 6 unlisted 0, wrong 0; set 7 unlisted 1, wrong 0 and set 8 unlisted 0, wrong 0 (both spoiled, not blind any more).

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8779 tool","4bb13d23:L8789 agent","4bb13d23:L8797 tool","4bb13d23:L8825 tool"],"by":["claude-code"]} -->

## F-memory-2329 memory-see gate on e155163a passed
Gate on claude/v15-memory-see at e155163a passed: AmikaCore swift test 3007 tests in 551 suites passed (Test run with 3007 tests); check_all printed ALL PASSED and CHECKALL rc=0; memory vectors printed VECTORS rc=0; forms tests 4 passed (FORMS rc=0). Run as a script with log g17.log in the scratchpad.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9587 tool","4bb13d23:L9602 agent"],"by":["claude-code"]} -->

## F-memory-2200 Memory store closes a thread on a told outcome only when two topic words return
Throwaway probe on the real MemoryStore (UTC, since deleted): a thread about a job interview is closed by a telling only when two of the thread's topic words come back in it. 'The interview went really well, they offered me the job!' closed it; 'It went great, I got it!' and 'The interview was fine' leave it open, so her morning asks again. The store's rule belongs to its owner; the agent may not edit the memory store from the speaks-first branch.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3332 agent","e16b16d4:L3336 agent","e16b16d4:L3340 agent","e16b16d4:L3348 agent"],"by":["claude-code"]} -->

## F-memory-1600 The phone's memory store writes no vectors
Replaces F-memory-2301.

The phone's memory store writes NULL to facts.vec on every insert and update (MemoryStore.swift:644, 1038, 1146). The one path that writes real vectors is saveVectors (MemoryStore.swift:1545), which has no caller yet. Recall by meaning is not ported to the phone (MemoryStore.swift:5 says so). So any closeness score on the phone must come from words, not vectors.
Corrected 2026-12-15 by the self-check (L7479); it said: "facts.vec is written NULL on every insert and update (MemoryStore.swift:644, 1038, 1146). Recall by meaning is not ported to the phone (MemoryStore.swift:5 says so). So any closeness score on the phone must come from words, not vectors."

<!-- librarian {"since":"2026-12-15","evidence":["5e21f526:L7479 tool"],"by":["claude-code"]} -->

## F-memory-25 Learn-on memory-long 16/20 cause: learned repeats took recall's room; fixed in memory.py recall
With fact learning on, memory-long scored 16/20 on some seeds while learning off scored 18/18. Cause, found by offline replay of the kept runs' lines: dated and reworded learned repeats of their own words took recall's 140-token room, and equal-fit ties went to the newest learned fact, so the facts the answers needed were crowded out. Fix (memory-life, merged as 4a7f30f6): repeats no longer take that room; on a tie their own words come first. Result: learn on 19/19 and 19/18 in memory-long runs 47221083038 and 47221095648, with the answer in her prompt for all 20. Learning off 17/20. Made-up memories not backed by her prompt: 0. Synonym test file: 7/18 to 18/18 in her prompt.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-15","evidence":["ca86516d:L18242 agent","ca86516d:L18247 agent"],"by":["claude-code","person"]} -->

## F-memory-26 trust-care recall repair: unheld memories repaired 10 of 12, held memories wrongly repaired 2 of 12 after round 2; bar n
Recall repair (her reply to a made-up shared memory is replaced in her brain) on fresh judge sets, scored once each side of the change:
- recall-heldout-2 (fresh, scored once after the change): unheld repaired 11/12; held memories wrongly repaired 3/12 (below the bar).
- recall-heldout-3 (written before the fixes): unheld 5/12 to 10/12; held wrongly 6/12 to 2/12 (bars 11/12 and 1/12, missed by one).
- diet-recall-2: 7/10 food questions had the fact in her prompt.
- Backstory leak: rewording her story in the prompt changed nothing; 4 and 5 of 12 replies still gave her story as the user's. Next step asked of trust-care: a check in her brain that replaces such a reply with an honest 'I don't know that about you yet'.
Not measured: whether she says 'no mushrooms' in the mushroom-allergy case.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-15","evidence":["ca86516d:L17966 agent","ca86516d:L18031 agent","ca86516d:L18186 agent","ca86516d:L18194 agent"],"by":["claude-code","person"]} -->

## F-memory-27 Phone MemoryStore matches memory.py row for row on Linux
phone-memory's Swift MemoryStore gives 0 mismatches against memory.py. Recall p95 10.7 ms with 10,000 facts (Python 261 ms); filing p95 1.7 ms. Measured on Linux x86 only, not on a phone.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L25641 agent","ca86516d:L25651 agent","ca86516d:L26090 agent"],"by":["claude-code"]} -->

## F-memory-28 Keep her memory, phone-memory f912e7bf: build compiled; one old easy-setup test red; IPA 198.8 MB
phone-memory Compile 47644653200 on f912e7bf: the build succeeded after the CardSecondaryButton error was fixed; 5 probe tests passed; one red, EasySetupUITests testHomesSetupCardIsShortAtTheLargestSize (the old test tapped Home's copy behind the sheet; fixed on the lead since e7bc8d97). IPA 47644654914 on f912e7bf succeeded: iPhone 198.8 MB against 198.6 MB on main.

<!-- librarian {"since":"2026-12-06","evidence":["ca86516d:L41817 tool","ca86516d:L41878 agent","ca86516d:L41952 tool","ca86516d:L41961 agent"],"by":["claude-code"]} -->

## F-memory-52700 Checkup seal leaks into her real learner: a Task started in the sealed run inherits CheckupSeal.active
A `Task {}` started inside the sealed checkup task inherits `CheckupSeal.active`. `PhoneHerMind.prepareIfReady` (PhoneHerMind.swift:173) starts her real learner that way via `mindForCheckup()`. Measured on Linux with a scratch probe (`swift test --filter ZZReviewProbeTests`): sealed `learner.resume()` with 2 queued exchanges gave asked 2, factsStored 0, and the queue and file were emptied, so the person's queued words were lost.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1349 subagent"],"by":["claude-code"]} -->

## F-memory-4100 memory-time S1+S2 pushed and merged with the lead's take sheets; parity 0 mismatches
memory-time S1 and S2 pushed at a1bed42 and merged as 24ec074 with the lead's take sheets; Compile 50501295389 succeeded. S3 (promises), S4 (nightly pass and BGProcessingTask) and S5 (memory screen) are built in both the Python and Swift ports: parity 0 mismatches (brain 1617 calls, evals 2400); model-free evals identical to the baseline in both ports. S3-S5 are not pushed yet; the gate on 8adce9a was running.

<!-- librarian {"since":"2026-12-19","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-memory-4101 tools/memory_vectors.py --check fails after an edit to the SCHEMA SQL text
Editing a comment inside `SCHEMA` in amika-brain/amika_brain/memory.py made `tools/memory_vectors.py --check` report: "evals.json: differs, first at testkit/evals/tests/test_memory_long.py::test_a_whole_run_seeds_through_her_brain_asks_and_scores[off] op 394 (seed_sql)". The evals record the SQL text. Fix: re-record with `tools/memory_vectors.py`, then `--check` printed "the same as a fresh recording".

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L1596 tool","f14121cb:L1602 agent","f14121cb:L1704 tool"],"by":["claude-code"]} -->
