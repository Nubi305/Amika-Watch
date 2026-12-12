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
