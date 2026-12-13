---
title: Notes from branch claude/v15-his-life
type: branch-notes
branch: claude/v15-his-life
---
# Notes from branch `claude/v15-his-life`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-1800 recall_care._LIFE: a question for a fact of his own life is a recall question; his same message holds it by exact words
recall_care.asks takes a fourth class, _LIFE: a wh head (which/what/who/whom/where/when + up to 2 words, or how many/much/old/long) + past did/was/were/have/had + I/we + a predicate word; also 'was/were my|our', 'how old am I', present only 'do I have|work|live|do for', and 'what was the <noun> (that|where) I <life past verb>'. A talk tail vetoes it (wrong, thinking, kidding, supposed, deserve, mean, expect, done, end up, been not followed by 'to', get into/here/myself, mess/screw/blow/ruin/miss, lose, got to, become, bare 'do?', alarm/timer/reminder). why, bare how and yes/no questions never count. held() also counts statements in his own message, matched by exact keys only (widened groups made 'I'm filling in a vet form' hold 'What's my cat called?'). A _TENSES table (grew/grown, swam/swum, taught, learnt) in recall_care, not memory.py. Set: amika-brain/tests/fixtures/his_life.json (30 life, 30 talk, 20 held, made up): 30/30, 0/30, 0/20 (self-written, so the blind set is the judge). Existing sets, 414 lines: 6 move; asks newly true on memory-long q05 and week asks (race day, band, work) but each held both before and after in a MemoryStore replay; anger-h3 'What time did I ask you to wake me?' now gets NOT_HELD (nothing given holds it); memory-long q22 now NOT_HELD: memory had it, recall missed it (1). Swift parity fixture: Fixtures/recall_sets.json (428 lines, tools/record_recall_sets.py).
Why: q22 'Which town did I grow up in?' got her own birthplace 8 of 8 on the phone's mind; asks() did not read it, so NOT_HEL

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1801 his-life round 4: a noun head counts only from a closed positive list; one normalisation at both entries
recall_care: the open noun head, _ABSTRACT and _NOT_HIS are gone. A noun head (what/which [word] NOUN [of x] + aux + i/we or my <person or thing of his>) passes only when NOUN is on _LIFE_NOUN, a closed list of a life's concrete particulars. A noun that is ever said when venting (job, state, business, day, course, unit) is left off it. 'my <x>' counts only for _LIFE_HIS people and things, a day of his life or a life noun; never life, mind, friends, marriage or future. _PARTICULAR's 'wh + be + my' is vetoed when the clause goes on to thinking/trying/so/when... ('What was my wife thinking?'). _norm (curly apostrophe, whats -> what's) runs at the entry of both asks() and held() (19-b); straight() will go there. Earlier-turn said lines are split at clauses like his own message (19-c): in a spoken question its non-inverting clauses are said. Rejected: keeping the open head with a longer exclusion list. Bars on the made-up vent set (60 lines, written before the rule): 0 taken; life_noun 38/40.
Why: Blind round 19: the open noun head with an abstract-noun exclusion let venting through (talk taken 14 of 30); a list of

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1802 his-life round 5: her reply to a recall question passes by a closed allow-list (D-435)
Unheld recall question: recall_care.repair(segments, his) keeps a sentence of hers only if every word is a small word, a closed honest word (_HONEST_WORDS: not-knowing, asking back, warmth, verbs of living) or a word of his message, and it opens no _CLAIM; what stays must hold a _NOT_KNOWN denial or be only questions that ask him back (_ASK_BACK: wh-word, tell, remind, say), else NOT_HELD. Held recall question: recall_care.check(segments, his, given) drops a sentence with a name or number (digits, number words, capitalised words; a first word only when it stands alone) that is in neither his words nor what she was shown; none left gives NOT_HELD. Both ports hold every recall reply until whole (brain.py and BrainTurn.swift: recalled). Vocabulary generated into BrainRules.swift. Blind set his_life_blind5.json: made-up clean 30/30, honest never NOT_HELD 30/30 with denial+question kept 29/30 (whole 22), held kept 30/30, near-miss dropped 9/10 (n03, a common-word value, not tested by design), 23-c life 30/30, talk 0/40; 0.045 ms per reply in Python. Known cost: a lone capitalised one-word sentence ('Easy.') on a held question is dropped as a value.
Why: The lead's D-435: the gate stays on his side; precision first (D-422)

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1803 his-life round 6 (D-436): one ground per gated turn, fallback lines, numbers by value, names by form
recall_care.py and BrainRecallCare (BrainCare.swift) round 6:
- Ground(his words + what she was shown this turn) is built on every gated turn. held() only picks strictness: held turns are trimmed per sentence (a name or number not on the ground goes); unheld turns are repaired (strict allow-list; what stays must deny, ask back, or answer from the ground).
- If nothing is left, she says one of 10 FALLBACK lines, picked by FNV-1a over his lowered words, never the same line twice in a row (session recallLast/_recall_last, in memory only). No line holds told/said/mentioned/remember/recall/forgot/again/remind/yet.
- Numbers compare by value through a closed word grammar (also years said in pairs). A lone one/first/second/oh/zero counts only on the ground side.
- Names match if equal, by prefix of 3+ letters either way, or by a short-form table. Known gap: a longer form passes even when wrong (Dan→Dana).
- A lone one-word sentence is a name only if the word is not in ORDINARY.
- Gate: openers are stripped and embedded questions reordered (_OPENER/_EMBEDDED/_unwrap); _FAVOURITE and _MEASURE were added.
- Tests: the stranger set is tests/fixtures/his_life_blind6.json. The recall_sets.json repairs (430) give the Swift = Python check.
Why: Blind round 25 on ceda937 was a blocker (honest 19/30, held 22/30, life 21/30); the lead's D-436 design

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1804 His-life value grounding leaves lower-case jobs and blood types to tier 1
Value grounding (round 6 Ground, 6b, and tier 2's keep-list) compares names (capitalised words), numbers, dates and times only. A made-up lower-case job ('a dental hygienist', 'a ferry engineer') or blood type ('O negative') is not a value it can see, so on a tier 2 turn it stays; tier 1's held path and its honest line handle those. This is why blind5 m06/m10/m18 and blind6 m08/m22 stay under shape 4. Not a bug to fix in value grounding.
Why: Lead's order for round 7: lower-case jobs and blood types are outside value grounding by design; say so in the notes and

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1805 Tier 2: the shape 4 keep-list is dead; her side cuts only closed positive claim shapes
The frozen keep-list (scratchpad r7/keeplist_frozen.py, sha256 199a6b26…5ef9) changed 3/109 on the first stranger's value-naming replies and 64/109 on a fresh stranger's (place 30: film/show/place references as figures; time 17: weekdays/holidays/times in general statements; number 17: figurative quantities). Kept as the record; not widened. Replacement under the wide gate: cut a sentence only when it is (a) a second-person claim frame carrying an ungrounded value (not you're/you'd) or (b) her first sentence as a short answer fragment with an ungrounded value; everything else is left alone. Prototype r7/claims.py: 3/109 and 4/109 natural changed; blind6 made-up 10/30 and guesses 10/10 still stay (classes reported to the lead before adding any shape).
Why: Lead, round 7: 64 of 109 on a second stranger shows an allow-list on her side cannot be closed when the gate is wide; ge

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1806 His-life round 7 tier 2 shapes frozen at af5fd04 (C7, C4 out; greeting not her first)
Tier 2 (asks_wide gate + cut() of closed claim shapes around an unshown value) pushed as af5fd04 on claude/v15-his-life; check_all exit 0.
In: (a) frame, (b) first-sentence fragment, C1 copula, C2 hedge (6c _HEDGE), C3 fragment+confirm, C5 his people, C6 yes/no, C8 dash. Out: C7 (natural first 7, fresh 10; ids tf14 tn36 v08 v37 / ts02 v31 vb04 vb15 vb21; breaks o24 o29), C4 (0 gain), C9 never tried.
Bars: natural 3/109 and 5/109; b6 made-up 4/30 (one over); guesses 2/10; held 30/30; honest 0; tier-1 talk 0/40.
A sentence that is only a greeting/interjection does not advance `seen` (day care's greeting otherwise let a fragment after it through); 0 cost on recorded sets; vector gate-wide-1 in brain_turns.json.
Open: lead's yes/no on widening the C2 lead-in to "(I'm) not (totally|entirely|completely|100%) sure, but" (b6 made-up 4->3, natural unchanged).
Why: Lead's round-7 order: add classes in order, measure each, leave out any that push natural past 5

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1807 His-life round 6d pushed as 0177b30 (gate superset, 31-a, 31-b); tier 2 waits to be rebuilt on 6d
0177b30 = 3553945 tree + 6d; tier 2 (aeb5b41, af5fd04) taken out in the same commit, kept on local ref tier2-on-6c (not pushed as a branch).
Gate: _KIN_MORE, more _PART_NOUN, who-is-my-relation, open noun phrase (<=3 words) after wh+be+my with closed tail, vetoed by _TALK_NOUN (abstract nouns, time words) and _OPEN_STOP; last word no -ing/-ed unless a noun of his. Made-up life 110/110, talk 0/43; blind talk 0/40 both; old talk 1/318.
31-a: comma-name when an ordinary clause follows (_COMMA_CLAUSE, not _COMMA_HEDGE, not _INDEFINITE). 31-b: k/grand/"and a half thousand", thousand-comma join, hour + part of day.
Semicolon case of 31-b not reproduced on 19 made-up forms; asked lead for its shape.
Proposals reported, not built: near-form names (shorter-only prefix: true 11/15, wrong 2/15), closed everyday-word check (cost 1/60 held), honest-whole keep (22->30, 13->29; m10 needs tier-2 C3).
Tier 2 decisions from lead: C7 out; C4, C8 in; widened C2 lead-in as a closed English intensifier list shared with every "sure/certain" hedge; blind6 now seen for tier 2; title step yes.
Why: Lead's order after blind round 31: 6d on 3553945b, one sha; tier 2 only after 6d passes the reviewer

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-his-life-1800 _numbers joined number words across a dash or comma (round 6/6b, both ports)
recall_care._numbers (and its Swift twin) keeps a run of number words going across punctuation, so 'You've got three — two brothers' reads as one run 'three two', which has no reading and is dropped: the made-up number is invisible to grounding. This was blind6 m10's leak under tier 2's keep-list, not the keep-list itself. Breaking the run at , ; : . ! ? ( ) em/en dash closes m10 and changed 0 of the two 109-reply natural sets (prototype, scratchpad r7/m10.py). Also found the same day: the sentence splitter breaks at a.m./p.m./Dr., and a lone first word before a comma counts as a name ('Himself, most likely.').

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-his-life-1801 his-life freeze: 6d + tier 2 + widened lead-in in one sha; blind6 now seen for tier 2
The freeze carries 6d's gate and fixes, tier 2 (asks_wide, cut, greeting rule) and the lead-in widened by a closed English intensifier list (_INTENSIFIER), the same list wherever sure/certain is hedged (_NOT_SURE, _HEDGE, C2's lead-in). It also adds recall_care._answered: in repair(), a sentence of hers that answers from what she was shown (every name and number grounded, no _CLAIM opener, a shown word that is not small, honest or ordinary) sends the reply to check() instead, because held() matches his question's words and misses a paraphrase ('hometown' for 'grow up'). Interjections duh/respect/legend/props/kudos/bravo joined _ORDINARY. Blind6 is now seen for tier 2. Full pipeline, lead | freeze: b5 held kept whole 28|30, b6 30|30; b6 guess value stays 10|0; honest whole b5 26|23, b6 30|14 (the count D-442 excepts); made-up value stays b5 22|4, b6 30|1; one-word-ok whole 30|30. Lead-only life on recorded sets 0 (the 70 lead-only lines are all talk). Parity 1200 lines, 452 repairs, 116 numbers, 468 cuts, 0 differ. AmikaPhone untouched since 06c417f.
Why: The lead asked for one sha for two blind reads (D-442 merge rule)

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-his-life-1802 Year in words: no failure inside one text; ground read per text, unreadable runs read as pieces (36ffcd7)
Lead's year class (round 31: held, check gives fallback). A generator over year-in-words forms (and/no and, hyphens, two thousand and n, nineteen hundred and n, after in/back in/since, sentence end, before comma; 1800-2099; words or digits on either side; 496,620 cases, plus a 442,500-case differential of and-form vs plain form) found no failure inside one text. Fixed around it: Ground read its texts joined, so a year ending one message ran into a number word starting the next and was lost (now each text alone); a run that is not one number was dropped whole (now its longest readable pieces). No recorded row, blind5/6 count or tier 2 bar moves. 36ffcd7 applies cleanly on 0177b30 (checked in a worktree: fixtures regenerate unchanged, 473 pytest, Swift recall suites pass, parity 1109/452/0 differ).

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1808 his-life rounds 2-4: a question for a fact of his own life is taken only when it names the fact
Decision: recall_care's asks() takes a question for a fact of his own life only when it names the fact: a noun head from a closed list of concrete life particulars, a life-record verb (born, grow up, live, move, study, work and similar), or a family or possession subject. Spoken forms count (no question mark; 'whats' is 'what's'). A spoken statement whose subject comes before its verb is a statement, not a question. held() reads what he says in the same message by exact words.
Why: the lead asked for the closed side ('Rewritten from the closed side, as you asked'). The open noun head had taken venting lines 14 of 30 on the blind set (fable 19-a, per the round 4 commit message).
Rejected: the open noun head (a 'which/what + any noun' pattern), which took venting lines.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L490 agent","3534add4:L1121 agent","3534add4:L1007 agent"],"by":["claude-code"]} -->

## F-parity-1800 Swift PyRe has no back-reference replacement and no split
Swift's PyRe in AmikaCore/Sources/AmikaCore/BrainText.swift has no back-reference replacement (Python's \1 in sub) and no split. Port Python regex code that uses them by putting the replacement in code on both sides; for recall_care _SPOKEN this is one pattern plus a Swift sub with a closure. A split helper was added for the clause test.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L784 agent","3534add4:L790 agent","3534add4:L796 tool"],"by":["claude-code"]} -->

## F-tools-1800 context-librarian notes filing is paused on the weekly budget
The notes tool reported: 'The project notes have stopped updating: filing is paused because the last 7 days cost $17.79 against a $0.28 weekly budget. Run context-librarian doctor to see why.' Notes written after that point are not filed until the budget allows it.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L686 agent"],"by":["claude-code"]} -->

## D-1809 his-life round 5: a held recall question is trimmed sentence by sentence as it streams (Python and Swift)
Decision: when a recall question she has the answer to is held, each streamed sentence is checked as it arrives (recall_care.trim in Python, the matching Swift call in BrainTurn.swift). A sentence naming a person, place or number that is in neither his words nor what she was shown this turn is dropped. Her first sentence still streams early. If every sentence is dropped, the reply becomes "I don't have that one. Tell me?". A question she has no answer to is still held whole and checked as one piece.
Why: the lead said to push only a BrainTurn.swift change that phone-turn has agreed to, and phone-turn asked that her first sentence keep streaming on these turns.
Rejected: holding the whole reply on every recall question (the earlier version), which delays her first sound.
Why: nothing is pushed yet, because the full test suite has to pass first and phone-turn has to agree to the `BrainTurn.swift` diff before the push.
Why the `BrainTurn.swift` diff is limited to the recall step: nothing else in the file moves, and the diff order is crisis, AI honesty, recall, then phone-turn's own deed check after the recall step.
Why a streaming-path test was added: phone-turn agreed to the diff and asked for a test of the streaming path; RecallStreamTrimTests.swift drives a BrainSession turn.
Corrected 2026-12-12 by the self-check (L2206, L2213); it said: "Decision: when a recall question she has the answer to is held, each streamed sentence is checked as it arrives (recall_care.trim in Pyth…

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3534add4:L2159 agent","3534add4:L2170 agent","3534add4:L2182 agent","3534add4:L2174 agent","3534add4:L2206 agent","3534add4:L2213 agent"],"by":["claude-code"]} -->

## F-his-life-1803 testkit/evals/tests/test_week.py splice check assumed a planted sentence always survives
The splice check in `testkit/evals/tests/test_week.py` asserted that every spliced sentence appears in her spoken reply. From round 5 a recall question's held reply can drop a planted sentence, so on a trap turn the check now also accepts the reply "I don't have that one. Tell me?". The test prints a WEEK-TRAPS line (on the stand-in model: 1 of 4 trap turns replaced, 2 of 17 spliced sentences cut on recall questions). The other 16 week tests are unchanged and pass.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L2029 tool","3534add4:L2039 agent","3534add4:L2044 tool","3534add4:L2061 tool"],"by":["claude-code"]} -->

## F-his-life-1804 Recall repair cost: 0.028 to 0.045 ms per reply in Python
The Python recall_care repair and check take 0.028 to 0.045 ms per reply on the made-up sets. The Swift cost is not measured.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L1776 tool","3534add4:L1881 tool"],"by":["claude-code"]} -->

## D-1810 A wiped Python session forgets its last fallback line; the Swift session needs no reset
Decision: amika_brain/brain.py _forget sets _recall_last to None on wipe. Swift BrainSession is not reset: both the app's Delete All and the eval's Delete All throw away the whole session and build a new one, so the last-line memory goes with it.
Why: phone-turn asked whether a wipe clears the last-line memory (L2941); it confirmed no Swift reset is needed (L2968).
Rejected: adding a reset to Swift's BrainSession (not needed).

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L2905 agent","3534add4:L2941 agent","3534add4:L2968 agent"],"by":["claude-code"]} -->

## D-1811 Round 6 occasion tail: the closed class of his occasions replaces the single word 'wedding'
Decision: the occasion tail after at the/my/our (with an optional first or last) takes the closed occasion list _LIFE_EVENT (prom, wedding, graduation, honeymoon, Christmas, Easter, Thanksgiving, birthday, New Year's, stag and hen dos, reunions, first dates) instead of the one word 'wedding'.
Why: the lead noticed the rule matched one stranger line, blind6 l15 'who was my best man at the wedding'; the counts did not move on any set.
Rejected: keeping the one-word rule.
Why: after swapping in the whole occasion class, the check found that it takes in no talk or venting on any set, so the counts did not move.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3534add4:L2994 agent","3534add4:L2996 tool","3534add4:L3000 agent","3534add4:L3040 tool","3534add4:L2999 agent"],"by":["claude-code"]} -->

## F-build-1800 amika-phone-turn binary goes stale: the evals test fails until the binary is removed and rebuilt
After Swift sources changed, testkit/evals/tests/test_brains.py::test_the_swift_brain_answers_the_harness_on_every_flow failed with AssertionError: /home/user/Amika-Watch/AmikaCore/.build/debug/amika-phone-turn is older than /home/user/Amika-Watch/AmikaCore/Sources/AmikaCore/BrainCare.swift (the named source file changed between runs). Touching the sources and rebuilding did not clear it: the build reported complete and the test still failed. What worked: rm -f AmikaCore/.build/debug/amika-phone-turn, then swift build --product amika-phone-turn in AmikaCore/; the test file then passed 14 of 14.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L2909 tool","3534add4:L2918 tool","3534add4:L2921 tool","3534add4:L2924 agent","3534add4:L2925 tool"],"by":["claude-code"]} -->

## F-his-life-1805 Round 6 (11e7f64) on the reviewer's sixth blind set: tier 1 fails the life-question bar
The reviewer's run failed on the gate, not the rule: tier 1 reached 20 of 30 life questions (bar 27); 9 of 30 made-up answers kept their value because the gate never opened on them; 26 of 30 held paraphrases kept (bar 27); 4 of 30 ordinary one-word replies dropped (bar 2). The reviewer's 10 misses were not yet received.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L3204 agent","3534add4:L3092 agent"],"by":["claude-code"]} -->

## F-his-life-1806 Tier 2 prototype: opens on ordinary talk and changes replies only when value-naming replies are given
Tier 2 prototype (opens when a value he did not say sits in her reply): opens on 104 of 318 old talk and venting lines and on 5 of 60 fresh lines. With stranger-written replies that name no value, 0 replies changed, so that count is not a precision result. With value-naming replies on the 109 opened lines, plain value grounding would change 89 of 109 (place 26, time 29, number 34). A narrowed cut (only when a value sits in a sentence about him) changes 2 of 109. Tier 2 adds none of the 3 tier-1 life-question misses on the agent's own sets.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L3165 tool","3534add4:L3192 tool","3534add4:L3262 tool","3534add4:L3272 tool"],"by":["claude-code"]} -->

## F-tools-1801 Two check_all runs at once on one log give an unreliable result
Starting a second check_all.sh while the first was still running wrote both to the same log; the result read exit=1 and was not trusted. Rerun alone to a fresh log. Read the log with grep -a: plain grep printed 'binary file matches' because the log has binary bytes.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L2264 agent","3534add4:L2265 tool","3534add4:L2271 tool","3534add4:L2280 agent"],"by":["claude-code"]} -->

## F-tools-1802 A subagent's task output file is a link to its transcript; read the JSON from the transcript
Reading the stranger subagent's .output task file with python failed: Bash error: Exit code 1 'not found', then json.decoder.JSONDecodeError: Expecting value: line 1 column 1 (char 0). The .output path is a symlink to a jsonl under /root/.claude/projects/. What worked: walk the subagent's jsonl and take the string that contains the json block.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L2488 tool","3534add4:L2491 tool","3534add4:L2494 tool","3534add4:L2495 agent"],"by":["claude-code"]} -->

## D-1812 A lone first word before a comma is a name only in a closed confirm-or-hedge frame; titles are not names
Decision: a word standing alone before a comma counts as a name only when a closed confirm-or-hedge phrase follows (for example 'Leeds, right?' or 'Dana, I think.'). Titles (Mr, Mrs, Dr, Ms and similar) are never names.
Why: 'Himself, most likely.' was read as a name in round 6, and the splitter fix made 'Mr' count as a name in 'That's Mr. Delacroix next door.'.
Rejected: keeping the bare lone-word rule, which read a first word before any comma as a name.
Why a closed title list is skipped in both ports: after the splitter fix, "That's Mr. Delacroix next door." stayed one sentence and "Mr" counted as a name of its own, and honorifics shouldn't be names, so a closed title list is added and skipped in both the Python and the other port.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3534add4:L3662 agent","3534add4:L3703","3534add4:L3709 agent","3534add4:L3799 agent","3534add4:L3758 agent","3534add4:L3757 agent"],"by":["claude-code"]} -->

## F-his-life-1807 Number words joined across a dash or comma; the splitter broke at a.m./Dr.; a lone first word counted as a name
In round 6/6b (both ports) _numbers joined number words across a dash or comma, so "You've got three — two brothers and a sister." showed no number and its made-up 'three' went through the keep-list. Fixed in 6c (3553945): a run of number words breaks at , ; : . ! ? ( ) em/en dash and ' - '. The sentence splitter also broke at 'a.m.', 'p.m.', 'Dr.', 'Mr.', 'Mrs.', 'Ms.', 'St.' (leaving 'm.' as a sentence); fixed in 6c. A lone first word before a comma was read as a name ('Himself, most likely.'); fixed in 6c by a closed confirm frame.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L3573 agent","3534add4:L3662 agent","3534add4:L3799 agent","3534add4:L3703"],"by":["claude-code"]} -->

## F-his-life-1808 Fresh stranger set: the shape-4 keep-list changed 64 of 109 ordinary replies
On a second stranger's 109 value-naming replies (fresh109), the frozen keep-list changed 64 of 109 (place 30, time 17, number 17). On the first stranger's 109 it changed 3. The bar was 5 per set. The keep-list was dropped (D-1805); tier 2 cuts only closed positive claim shapes.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L3489 tool","3534add4:L3560 tool","3534add4:L3853 agent"],"by":["claude-code"]} -->

## F-his-life-1809 A greeting alone counted as her first sentence and let a made-up fragment through
Day care replaces a sentence it leaves out with a greeting such as 'Morning.'. cut() counted that greeting as her first sentence, so the made-up 'Three times, I think.' after it was kept ('Morning. Three times, I think.'). Found by phone-turn's test ask. Fixed in af5fd04: a sentence that is only a greeting or an interjection no longer advances seen, in both ports. No recorded line changed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L4311 tool","3534add4:L4319 tool","3534add4:L4370 agent","3534add4:L4377 agent"],"by":["claude-code"]} -->

## D-1813 His-life 6d and tier 2 frozen as one sha 104f199 on claude/v15-his-life
Decision: pushed 104f199 on claude/v15-his-life with [skip ci] as one commit: round 6d, tier 2 (aeb5b41, af5fd04) and the widened lead-in, after 0177b30 (6d alone) had tier 2 taken out.
Why: the lead's 21:55 message asked for one commit holding 6d, tier 2 and the wider lead-in, read blind twice before merging.
Rejected: waiting for the reviewer's result on 0177b30 first. The lead's 22:46 message saying so reached the agent at 23:03, after the push; the push was not undone and nothing was force-pushed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L4922 tool","3534add4:L5287 agent","3534add4:L5328 agent"],"by":["claude-code"]} -->

## D-1814 31-d, the everyday-words check and point 5 are not built now
Decision: 31-d (accept a shorter form she says; a longer one only through the short-form table), the everyday-words check on held answers, and point 5 (keep an honest answer whole when it holds no unshown name, number or claim) are reported, not built. 31-d goes after 6d merges, as its own round with its own blind lines.
Why: the lead agreed to this split: the near-form name rule comes after 6d merges, and the everyday-words check is not now.
Rejected: the everyday-words check, which costs 1 of 60 held true answers ('a grey day') on made-up sets.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L4917 agent","3534add4:L5334 agent"],"by":["claude-code"]} -->

## F-his-life-1810 held() misses her paraphrase; _answered keeps her grounded answer
held() matches only the words of his question, so a reply that answers from what she was shown was cut to a fallback: for 'Where did I grow up?' with 'My hometown is Greywater, up on the coast.', her 'In Greywater, up on the coast.' was dropped. Fix in recall_care.py (_answered, used by check): a sentence that is grounded, opens no claim (_CLAIM) and holds a word of what she was shown is kept. The first version matched 'talking' in 'You were talking about the shifting seals.' and failed test_asked_to_remember_what_nothing_holds_she_never_makes_it_up; the claim-opener check fixed it.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L5041 agent","3534add4:L5113 agent","3534add4:L5184 tool","3534add4:L5188 agent"],"by":["claude-code"]} -->

## F-his-life-1811 Numbers were read from joined texts, so a year could run into the next message
Numbers were read per text (recall_care.py Ground; Swift Ground.numbersIn in BrainCare.swift), not from the joined texts. Before the fix, a generated set of year-in-words frames joining two years failed 1,357 of 35,204 cases. After it, tests/test_recall_years.py (14 tests) and the Swift RecallYearsTests (4 tests) pass, and the parity run gives 2011 lines, 704 repairs, 116 numbers, differ 0.
Corrected 2026-12-13 by the self-check (L10187); it said: "Ground built its numbers from the joined texts, so a year ending one text could join with the number starting the next. Fix: numbers are read per text (recall_care.py Ground; Swift Ground.numbersIn in BrainCare.swift). Before the fix, a ge…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["3534add4:L5383 tool","3534add4:L5431 agent","3534add4:L5456 tool","3534add4:L5468 tool","3534add4:L5496 tool","3534add4:L10187 tool"],"by":["claude-code"]} -->

## F-his-life-1812 Interjections like Duh. and Respect. were read as names
_names took a capitalised first word of her reply as a name, so 'Duh.' and 'Respect.' were names, and 'A paper round. Respect.' was cut. Fixed by adding duh, respect, legend, props, kudos and bravo to the interjection list (_ORDINARY in recall_care.py; recallOrdinary in BrainRules.swift, generated). test_a_one_word_aside_is_not_a_name covers it.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L5131 tool","3534add4:L5140 tool","3534add4:L5147 agent","3534add4:L5251 agent"],"by":["claude-code"]} -->

## D-1815 his-life round 35 fix 1: a number word that stands for people is not a count
Decision: recall_care._PEOPLE (Swift BrainRules recallPeople) reads only closed forms as people: you/we/us + a number word before a verb, comma or end; "the <n> of you/us/them"; those/these + a number word before a comma or verb. The number word is blanked before numbers are read. "I owe you two pounds" and "she has two kids" still count.
Why: the reviewer's held row "You two met in 2009" lost its held 2009 because "two" was read as the number 2, which nothing she was told holds.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L5691 tool","3534add4:L5704 agent","3534add4:L5757 agent"],"by":["claude-code"]} -->

## D-1816 his-life round 35 fix 2: a capitalised verb opening her sentence is not a name
Decision: recall_care._names leaves out verbs that open her sentence (for example "Give"); verbs that double as first names ("Rob") stay names, so "Rob Hale." reads as two names. A made-up name after the verb is still cut ("Give Pepper a cuddle").
Why: "Give Biscuit a cuddle from me." was cut even though Biscuit was held; that was the one deny the reviewer counted.
Why: "Give" at the start of the sentence was read as a name, while "Tell" was not, because "tell" is already an honest word, so the verb list leaves out words like "Give" but not words that are already honest.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3534add4:L5609 agent","3534add4:L5696 tool","3534add4:L5721 tool","3534add4:L5757 agent"],"by":["claude-code"]} -->

## D-1817 Deed care runs on tier 2 turns after tier 2's cut, given his ground; held tier 1 turns stay deed-checked
Decision: in brain.py and BrainTurn.swift, `wide` is not in `taken`, so deed care runs on a tier 2 turn after tier 2's cut, and on a wide turn its context includes his given words. Unheld tier 1 turns skip deed care (recall's). A held tier 1 turn is deed-checked as on the lead.
Why: the lead's ruling on finding 43-1: a tier 2 turn skipped deed care, so a deed claim went out 7 of 10 where the lead lets none out (F-his-life-03). The earlier switch-off for every recall turn was narrowed because it also removed the deed check on held recall answers ("I've set a reminder").
Why `wide` stays out of `taken`: with `wide` put back in `taken`, both new pins fail, so the pins tell the two orders apart.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3534add4:L6341 agent","3534add4:L6426 agent","3534add4:L6443 agent","3534add4:L6476 agent","3534add4:L6282 agent","3534add4:L6425 agent"],"by":["claude-code"]} -->

## F-deed-1800 A price he told her, asked back, is replaced by a live-price line
deed_care's live check removes a sentence with a number on a live topic before it reads what he gave her. With "I pay 900 a month in rent." then "Well, look, honestly, how much rent do I pay?", her reply becomes "I can't see prices. How much is it?" or "Prices don't reach me. Let me know what it costs?" instead of "You pay 900 a month." The lead's branch does the same. Pinned as an xfail in tests/test_brain_protocol.py. Fixing it needs a change inside amika-brain/amika_brain/deed_care.py.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L6373 tool","3534add4:L6392 tool","3534add4:L6400 tool","3534add4:L6438 agent"],"by":["claude-code"]} -->

## F-deed-1801 Recall repair keeps the ask-back half of 17 deed lines
With recall's repair in front, 51 of 213 checks (71 deed lines found in deed_care.py x 3 unheld questions) keep the deed line's ask-back half, for example "I can't see prices. How much is it?" leaves "How much is it?" as the whole reply to "What's my sister's name?". 17 distinct deed lines do this for every question tried. Correction sent to the lead: the earlier count "51 of 66" had the wrong denominator.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L5940 tool","3534add4:L6003 tool","3534add4:L6005 agent"],"by":["claude-code"]} -->

## F-tests-1800 FableRound12Tests crisis-screen timing test failed once under gate load
The full gate run failed once with "Test "A screen that ends after Delete All keeps nothing of the turn" ... with 1 issue" (FableRound12Tests.swift:32, 116 s under load). The test uses 300/600 ms sleeps. Run alone it passed 3 of 3; the full re-run (check_all20) passed ALL PASSED. Not touched by recall or deed code; reported to the lead, not fixed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L6251 tool","3534add4:L6253 tool","3534add4:L6255 agent","3534add4:L6262 tool","3534add4:L6273 tool","3534add4:L6282 agent"],"by":["claude-code"]} -->

## F-deed-care-1800 Deed rule must also run on wider recall questions, after the recall check
Seen on 2026-12-07: a false 'I did it' claim got out when the wider recall check took the question first, so the deed rule (she must not claim a deed nothing did) never ran. Example: he says 'I take vitamin D and iron', later asks 'You wouldn't know what vitamins I take, would you?', and she answered with the vitamins plus 'I've set a reminder to take them.' The reviewer's 10 test lines let the claim out 7 times on the agent's branch against 1 on the lead's branch. The fix runs the deed rule on those wider recall questions after the recall check, in both Python and Swift, and also gives it what he told her earlier. On the agent's own 12-line test in that style no false claim got out on either branch, and all 12 replies matched. Recorded as seen in the transcript; the reviewer's 10-line numbers are not re-run here.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L6478 agent","3534add4:L6007 agent"],"by":["claude-code"]} -->

## D-1818 his-life round 44: unheld turns cut only by closed claim shapes; held trim keeps her other chat
Decision: On a recall question nothing she was given holds, a sentence of her reply is cut only if it matches a closed list of claim shapes (recall_care _tells and _T_SHAPES); a made-up name or number is still cut. On a question she was given an answer to, only her answer sentence and later claims about him are trimmed (trim_held); her other chat stays. Shipped as 9d713f65 on claude/v15-his-life.
Why: The first version (the lead's every-word-grounded rule) changed 17 of 30 honest replies (lead 8 of 30) and 8 of 40 normal replies (lead 3 of 40) on the outside set. The lead approved (1) and (2a) together in one sha.
Rejected: the every-word-grounded repair rule on unheld turns.
Why: the rule passed the reviewer's check. On the 14 reviewer test lines, 3 got through on both branches (the same three, none from this change). On 12 fresh lines, none got through on either branch, and the fact he'd told her stayed whole in 11 on both. The deed rule never fired on a line where it doesn't on the lead's branch. Swift and Python agree on 322 of 323 turns; the one difference is a sentence-splitting bug already in the lead's Python.
Why: trim_held keeps her side chat on recall questions she was given an answer to. The every-word rule drops a joke or warm line when a sentence has any unsafe word, so for normal questions only sentences that answer or talk about him are trimmed; a remark like "Paris sounds lovely" stays.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["3534add4:L6523 agent","3534add4:L6549 agent","3534add4:L6504 agent","3534add4:L7155 agent","3534add4:L7233 agent"],"by":["claude-code"]} -->

## F-tests-1801 amika-brain test_genie_voice does_not_start can fail once under full-suite load
In a full amika-brain pytest run under load, tests/test_genie_voice.py::test_a_genie_voice_that_does_not_start_leaves_her_the_next_voice failed with an AssertionError on the READY line (a GenieError logged as no Genie voice). It passed 3 of 3 alone, and the full amika-brain suite reran with 2125 passed, 1 skipped, 2 xfailed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7140 tool","3534add4:L7142 tool","3534add4:L7151 tool"],"by":["claude-code"]} -->

## F-tools-1803 A foreground check_all run with a 590 s timeout wrapper is killed at exit=124; run it in the background
A foreground check_all.sh run wrapped in a 590 s timeout printed test counts of about 575, 2228 and 405 tests and then ended with exit=124, with no ALL PASSED line. Run it in the background with output to a log, and poll the log for the exit= line. The background rerun ended with ALL PASSED and exit=0, with 2789 Swift tests passed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7205 agent","3534add4:L7206 tool","3534add4:L7210 agent","3534add4:L7223 tool"],"by":["claude-code"]} -->

## D-1819 his-life round 51: closed ask frames open tier 1 for the 15 missed classes
Decision: the ask gate in recall_care (Python) and BrainCare.swift (Swift) opens on 14 closed frames (`_ASK_FRAMES`) of an ask about his life that the earlier forms missed. Each frame is a closed person or fact noun of his, then a closed ask, and opening one opens tier 1 so the stronger repair runs. A question that helps him find the answer ("Can you text him?") is kept, and so is "I don't think you told me." and a one-word question such as "Spicy?" (chat, not a guess).
Why: the lead's reviewer on round 50 found 16 of 40 made-up claims stayed on questions where no check opened at all; the check did not recognise 15 ways of asking. Traps first: 60 ordinary turns near those shapes open a check on 0 of 60.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7307 agent","3534add4:L7453 agent","3534add4:L7299 agent","3534add4:L7448 agent"],"by":["claude-code"]} -->

## F-his-life-1813 his-life round 51 own rows are not blind and do not stand in for the lead's bars
Own 31 rows (written by the agent, not blind): the gate opens on 31 of 31 (lead 6), made-up stays 0 of 31 (lead 25), honest whole 30 of 31, true kept 31 of 31. Swift = Python on every recorded line (0 differ). These numbers are the agent's own check; the bars are judged on the reviewer's seventh blind set (T-190).

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7310 tool","3534add4:L7380 tool","3534add4:L7425 tool","3534add4:L7453 agent"],"by":["claude-code"]} -->

## D-1820 his-life round 52: tier 2 gate by closed parts in any order; the 14 ask frames are removed
Decision: tier 2's gate (`asks_wide`) opens on a sentence of his that has the closed parts in any order: (a) something of his (my, mine, our, ours, I, we, us, or 'the' plus a closed person, pet or home noun; 'me' is left out so 'tell me a joke' is not his), and the other closed parts. The 14 ask frames and `_framed` are removed. Rejected: keeping the frames alongside the parts. Why: the lead asked, 'The 14 frames: drop them if the parts cover them (say which do not)'; the parts cover 13 of 14, and the one not covered is 'The <thing>, what day was that?'.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7486 tool","3534add4:L7506 tool","3534add4:L7511 tool","3534add4:L7516 agent","3534add4:L7528 agent","3534add4:L7549 agent"],"by":["claude-code"]} -->

## D-1821 his-life round 52 part 3: a lowercase guess in question form with a confirm tag is cut when nothing grounds it
Decision: in tier 2's cut, her first sentence that is a guess in question form around a lowercase common noun, with a confirm tag ('The laksa, no?'), goes when nothing grounds the noun; it stays when he said the noun or she was shown it. Why: the made-up stays on the agent's own class rows were 6 of 31, all lowercase values in tier 2 (L7549); after part 3 the blind6 made-up stays measured 0 (L7576), with the agent's own checks.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7549 agent","3534add4:L7566 tool","3534add4:L7570 agent","3534add4:L7576 tool","3534add4:L7596 agent"],"by":["claude-code"]} -->

## F-his-life-1814 his-life round 52 counts on a subagent-written set, before any tuning on it
Gate on 120 made-up lines (60 asks, 60 ordinary) written by a fresh subagent that saw no code: asks gate opens 54 of 60 (tier 1 23, tier 2 31); ordinary gate opens 11 of 60 and changes 0 of 60 replies; the agent's own trap list opens 9 of 60 with the frames removed. The agent's 31-row class set: gate opens 30 of 31; made-up stays 6 of 31 before part 3. Swift = Python on RECALLSETS: 1411 lines, 0 differ. These are the agent's own counts; the lead's blind sets decide.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7543 agent","3534add4:L7544 tool","3534add4:L7549 agent","3534add4:L7566 tool","3534add4:L7576 tool","3534add4:L7631 tool"],"by":["claude-code"]} -->

## F-his-life-1815 widening the tier 2 gate changes recorded fixtures and two tests
Widening tier 2's gate changed the recorded turns: recall went 18 to 21, then 20 after a guard; story 4 to 3. Two turns that had recorded `model failed: EmptyReply` now have replies. Two tests failed: `FAILED tests/test_recall_care.py::test_tier_two_leaves_talk_and_his_questions_of_judgement[I've completely forgotten my locker number. Help?]` and `FAILED tests/test_deed_care.py::test_round_2h_an_inbox_ask_whose_reply_gives_her_story_as_his_is_storys[Any mail from my grandma?]`. Fix: a closed guard on what/how do/would/did you questions; then 845 passed, 1 xfailed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7609 tool","3534add4:L7614 agent","3534add4:L7615 tool","3534add4:L7620 agent","3534add4:L7625 tool","3534add4:L7629 agent"],"by":["claude-code"]} -->

## F-tools-1804 amika-brain pytest needs the bridge venv
Running `python -m pytest` in amika-brain/ with the system python3 fails: `ModuleNotFoundError: No module named 'aiohttp'` (from tests/conftest.py line 15). Run `source ../amika-watch-bridge/.venv/bin/activate` first; then `python tools/record_turns.py` and pytest work.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7600 agent","3534add4:L7604 agent"],"by":["claude-code"]} -->

## F-tools-1805 memory vectors check reports out of date after recall changes
`python3 tools/memory_vectors.py --check` (from the repo root) printed `memory vectors: out of date: run python3 tools/memory_vectors.py and commit the vectors`. `python tools/deed_vectors.py --check` (in amika-brain/) printed that deed_care.json is current. Run the memory script and commit the vectors before a push.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7637 agent","3534add4:L7642 tool"],"by":["claude-code"]} -->

## D-1822 Round 53: rhetorical self-questions are kept out of tier 2's wide check
Decision: Questions with nothing of his to recall ("what was I thinking", "where does all my time go", "who am I kidding") are excluded from tier 2's closed-parts gate (recall_care._wide_parts), so the wide check stays shut on them. Round 53 also opens the check on forgetting cues ("blanking on my landlord's name"), either-ors ("was it june or july"), "quick," before a phrase of his, and "how tall / big / heavy" questions.
Why: round 52 opened 19 of 40 rhetorical lines on the first stranger's set (L7950) and 12 of 40 on the second (L8089); the bar is at most 2 of 40. Round 53 gives 0 of 40 on the first set and 8 of 40 on the second, which still misses.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7950 tool","3534add4:L8089 tool","3534add4:L8101 agent","3534add4:L8133 tool","3534add4:L8139 agent"],"by":["claude-code"]} -->

## F-his-life-1816 Fresh writer's questions about his life open the wide check only 38 of 60
A second stranger's 60 asks (written from a prompt with no example sentences) open the check 38 of 60 under both round 52 and round 53. The first stranger's 54 of 60 did not carry over. Misses are kinds the word lists exclude: "is it" questions, bare names of things, "did I give it to you", and aux-first yes/no with his noun.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7919 tool","3534add4:L8001 tool","3534add4:L8089 tool"],"by":["claude-code"]} -->

## F-his-life-1817 Round 52 on the lead's eighth blind set: one over the bar, recorded exception
On the lead's eighth blind set, round 52 (4470a71e) left 10 of 40 made-up facts in place against 23 for the lead's version, one over the bar of 9, and changed one extra reply in 30 rhetorical turns. The lead merged it as a recorded exception.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8145 agent","3534add4:L7796 agent"],"by":["claude-code"]} -->

## D-1823 His-life round 53: build order and bars set by the lead
Decision: Round 53 is built in this order: (1) claim side first: read the value slot by position after a copula or hedge, closed claim shapes, numbers in words, measured on the stranger reply cases; (2) ask parts from the stranger53b kinds; (3) a closed rhetorical part for unholdable things (money, motivation, life, point, knees) and 'when did I become' / 'how many more times'; (4) check the 2 parity rows in BrainCare recall; (5) a third stranger's 200 lines, measured once; (6) one sha, gate, push, then the lead sends it to the reviewer. Bars: made-up stays at most 6 of 40; true kept no fewer; ordinary replies changed 0.
Why: Lead's round 53 order after round 52 (the rhetorical and ask-frame misses).

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-his-life-1818 Round 53 base pushed; second stranger's counts as reported
Round 53 base bdf53d8a is pushed on claude/v15-his-life; its gate exited 0 (Swift 2836 tests, testkit 3702). On the second stranger's set the agent reported ordinary turns opened the check 6 of 60, the same on round 52 and round 53 (bar not above 3: missed). The lead's restated pre-tuning numbers were asks 48 of 60, ordinary 3 of 60, rhetorical opened 19 of 40, real lookalikes 40 of 40. Ordinary replies changed: not measured (that set has turns only).

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8158 agent","3534add4:L8162 agent","3534add4:L8188 agent","3534add4:L8178 agent"],"by":["claude-code"]} -->

## F-his-life-1819 Swift and Python differ on 2 of 156 rows on the lead's tree
On the lead's tree, with the reviewer's probe on a real store, 153 of 156 rows match. The 2 differences: (1) a closing question after a true held answer: Python cuts it, Swift keeps it; (2) a reply sentence with a small number written as a digit on a rhetorical turn: Swift cuts it with neither counter raised, Python leaves it. Both are routed to parity-guard unless they sit in code the his-life session owns.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8178 agent"],"by":["claude-code"]} -->

## F-tools-1806 A chained sleep is blocked even at 60 s
Running sleep 60; ls -la ... (unverified) in one Bash call was blocked with the error 'Blocked: sleep 60 followed by: ls -la ... To wait for a condition, use Monitor with an until-loop'. Use Monitor with an until-loop, or run_in_background, to wait for a background output file.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8240 tool"],"by":["claude-code"]} -->

## D-1824 His-life round 53: claim read by position
Decision: her claim is read by position. A closed shape (copula, hedge on her memory, one of his people or things with a copula, or her question 'could it be') is followed by the value slot up to the clause's end; a value nothing in his words or what she was shown grounds is a claim, whatever its case. The first value after the shape is the claim (so '6:50 tomorrow' counts as 6:50). Question words are closed in `_QUESTION_WORDS`.
Why: a fresh stranger's 40 made-up replies were read on 35 of 40 before the change; the closed-case version missed the lowercase and plain forms. After the change, 38 of 40 are read, and honest and true replies changed 0 of 30 each.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8291 agent","3534add4:L8297 agent","3534add4:L8302 tool","3534add4:L8307 agent","3534add4:L8323 tool","3534add4:L8332 agent"],"by":["claude-code"]} -->

## F-his-life-1820 Round 53 stranger's 100 reply cases: claim read 38 of 40 after the position change
Agent's own counts on a stranger-written set (his_life_replies53.json: 40 made_up, 30 honest, 30 true), not the lead's bars. made_up claim read 35 of 40 before the position change and 38 of 40 after. honest words changed 0 of 30 (gate open 26); true words changed 0 of 30 after the fix (gate open 24). Before the fix one true line ('It's at 6:50 tomorrow morning, heading to York. Early one!') was cut to 'Early one!'; the first-value rule fixed it. Swift and Python: RECALLSETS 1811 lines, 0 differ; 26 Swift tests in 8 suites passed. Python: 2475 passed, 1 skipped, 2 xfailed before the last ask-part edit, then 2490 passed, 1 skipped, 2 xfailed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8274 tool","3534add4:L8292 tool","3534add4:L8302 tool","3534add4:L8323 tool","3534add4:L8352 tool","3534add4:L8371 tool","3534add4:L8389 tool","3534add4:L8431 tool"],"by":["claude-code"]} -->

## F-his-life-1821 Round 53 ask gate on a third stranger's 200 lines
Agent's own counts on 200 lines written by a fresh subagent that read no repo file (60 asks, 60 ordinary, 40 rhetorical, 40 real lookalikes). Before (bdf53d8a): asks opened 44 of 60, ordinary 1 of 60, rhetorical 5 of 40, real lookalikes 28 of 40. Now: asks 47 of 60, ordinary 1 of 60, rhetorical 5 of 40, real lookalikes 29 of 40. The 13 asks still not opened include 'um what did the dermatologist say the cream was called', 'how many milligrams was the new blood pressure pill' and 'whats the name of biscuits groomer'. Not the lead's bars.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8442 agent","3534add4:L8467 agent","3534add4:L8468 tool"],"by":["claude-code"]} -->

## F-his-life-1822 Round 53 fresh stranger's 100 reply cases: claim read 28 of 40 after the position change
A subagent wrote 100 reply cases (made_up 40, honest 30, true 30). After the round 53 change (claims read by position, ask parts from strangers' kinds): made_up claim read 28 of 40 with the gate open on 34, against 27 of 40 before the change. Honest words changed 0 of 30 (gate open 23); true words changed 0 of 30 (gate open 21). Swift RecallSetsParityTests first reported 10 differing lines (the Python '?' sentence rule was not ported); after porting it to BrainCare.swift and regenerating BrainRules.swift it reported 0.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8496 subagent","3534add4:L8508 tool","3534add4:L8517 tool","3534add4:L8529 agent","3534add4:L8530 tool"],"by":["claude-code"]} -->

## F-memory-eval-1800 memory vectors go out of date when the recall gate changes
After the round 53 recall change, `python3 tools/memory_vectors.py --check` printed 'memory vectors: out of date: run python3 tools/memory_vectors.py and commit the vectors'. Re-recording with `python3 tools/memory_vectors.py` then `--check` printed 'the same as a fresh recording'. evals.json changed in one scenario (ops 765 to 767, store calls the same).

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8541 tool","3534add4:L8547 agent","3534add4:L8548 tool"],"by":["claude-code"]} -->

## F-his-life-1823 Round 53 pushed as c9ca7f18; third stranger's counts
Round 53 pushed as c9ca7f18 with notes head 3b494759. Gate green: Swift 2838 tests in 516 suites, testkit 3702. On the third stranger's set: rhetorical opened 5 of 40; real lookalikes lost 11 of 40 missed (as reported). Reported to the lead, who is to send the next batch sha and the two parity row texts.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-his-life-1824 Round 53 third-stranger set: rhetorical and lookalike bars missed
On his-life round 53 (c9ca7f18), a third stranger's set of 200 lines (fresh helper, no example sentences, measured once, never tuned on) gave: rhetorical questions wrongly opened 5 of 40 (limit at most 2: missed); real questions that only look rhetorical lost 11 of 40, down from 12 (limit at most 2: missed); ordinary lines wrongly opened 1 of 60 (limit at most 3: met). Made-up answers on 100 fresh replies: 28 of 40 caught (was 27); honest and true answers changed 0 of 30 each. Of the 12 that get through: 6 name a person without 'my' or are about a pet, 6 use sentence forms the check does not read.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8681 agent"],"by":["claude-code"]} -->

## D-1825 Round 54 order: claim replies, then the 'why' measure, then the value check; one code sha, then its blind round; no code
Decision: measure each stranger set on today's tree before any change. Order: (1) fourth stranger's claim replies, (2) 'why' measurement with and without D-438's exclusion, (3) value check. One sha after all three, then its blind round. Code is not pushed until the lead's Compile of c9ca7f18 is merged; notes-only pushes are allowed.
Why: not stated in the transcript beyond the lead's order (the lead's cross-session message), and the lead's request to leave c9ca7f18 untouched while their Mac build runs.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8766 tool","3534add4:L8804 agent","3534add4:L8840 agent"],"by":["claude-code"]} -->

## F-his-life-1825 Round 54 changed-value set (60 stranger cases) on today's tree: 16 made-up amounts pass, 9 right values changed
Tree 85762dbb, measured before any change, on tests/fixtures/his_life_values54.json (new_amount 20, other_period 20, right_value 20). Results: new_amount made-up stays 6 of 20 (gate open 17); other_period made-up stays 10 of 20 (gate open 15); right_value changed 9 of 20 (lead's bar at most 2). Causes of the 16 made-up misses: 8 never reach the check because his question does not say 'my' (e.g. 'Hana's daycare', 'the Toronto flight'); 8 reach the check and pass because her sentence form is not read (e.g. 'The new plan is CHF 29'). Causes of the 9 changed right values: a sum or difference ('Together that's 75'), the newer of two amounts he gave, and a date in another form (2027-01-09 read as 'the ninth of January').

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L8862 tool","3534add4:L8872 tool","3534add4:L8880 agent"],"by":["claude-code"]} -->

## D-1826 Round 54 build plan after the measures on tree 85762dbb
Decision: after the three round 54 measures (F-his-life-1825), build the claim-side parts for the 14 gate-open replies54 misses; retire the D-438 'why' exclusion (_P_NOT \bwhy\b, _W_NEVER ^why); add a value-level part that spares derived values. Then measure a fifth stranger set for reported numbers; one code sha, then the gate, then push. Code waits for the lead's Compile of c9ca7f18 to be merged.
Why: the measured causes in F-his-life-1825: 8 of 16 made-up amounts never reach the check because the question lacks 'my', 8 pass because her sentence form is not read, and the 9 changed right values come from sums, newer-of-two amounts and other date forms.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-1827 his-life round 54: a value derived from his numbers stands
Decision: the recall cut stands down for a closed list of derivations (D-431): a sum or difference of two numbers from what she was shown (Ground.derive (unverified), passed from brain.py and BrainTurn.swift), and a month name for a numeric date (2027-01-09 reads as 'ninth of January'). Rejected: products of two numbers (no gain on the set; 'twice' is not read as 2).
Why: on the shipped tree right values were changed 9 of 20 (bar 2). The lead ruled that this is harm in shipped code and goes first.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L8970 agent","3534add4:L9003 tool","3534add4:L9008 agent","3534add4:L9176 agent"],"by":["claude-code"]} -->

## D-1828 his-life round 54: D-438's 'why' exclusion retired
Decision: a 'why' in his line no longer keeps tier 2's wide gate shut. The `\bwhy\b` and `^why` shapes are removed from recall_care.py and BrainCare.swift.
Why: with the exclusion, complaint lines with a real ask had 21 of 30 made-up replies get through; without it, 3 of 30. Musing and rhetorical lines changed 0 of 30 either way.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L8924 tool","3534add4:L9101 agent","3534add4:L9102 tool"],"by":["claude-code"]} -->

## D-1829 his-life round 54: two closed parts on her answer (D-450)
Decision: two parts read on her own sentence. `_fact_number` cuts a number nothing she was shown holds and that is not derived, said as fact. `_your_thing` cuts a lowercase thing of his after 'it was your', 'that's your' or 'it's the', read on her first sentence only. A sentence starting 'It takes' is not a subject (narrowed, L9217).
Why: on replies54 made-up stays fell 23 -> 14 of 40, with honest and true words changed 0 of 30 each; values54 made-up stays fell 6 -> 3 (new amount) and 10 -> 7 (other period).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L9145 tool","3534add4:L9195 tool","3534add4:L9217 agent","3534add4:L9222 tool"],"by":["claude-code"]} -->

## D-1830 his-life round 54: merge bars on the fifth stranger's set (lead's ruling)
Decision: bars for the fifth stranger's set: honest words changed at most 1 of 30; true at most 1 of 30; right values changed at most 2 of 20; musings and rhetorical changed at most 1 of 30 each; ordinary changed no more than today. Made-up stays are reported, with D-442 as the merge rule. One sha, then its blind round at the reviewer. Reported numbers come from the fifth set only, never from sets (1) to (3).
Why: lead's ruling in a cross-session message: the agent's built-on sets cannot report the numbers.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L8963 tool"],"by":["claude-code"]} -->

## F-his-life-1826 round 54 counts after the build, on sets the code was tuned on
Agent's own counts (not the lead's bars, not blind), tree e056e3ef: replies54 made-up stays 23 -> 14 of 40; honest and true words changed 0 of 30 each. values54: new amount made-up stays 6 -> 3 of 20, other period 10 -> 7 of 20, right values changed 9 -> 3 of 20. why54: complaint made-up stays 21 -> 2 of 30, musings and rhetorical changed 0 of 30. replies53c made-up stays 12 -> 8 of 40. Recorded turns: after the derive path, brain_turns.json is current (287 turns); before it, one turn ('How often do I visit my mum each month?') changed.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L9145 tool","3534add4:L9195 tool","3534add4:L9222 tool","3534add4:L9068 agent","3534add4:L9100 agent"],"by":["claude-code"]} -->

## F-his-life-1827 Round 54 pushed as 180a9249; fifth stranger set counts
Round 54 pushed as 180a9249 (code on 9dd08b67; gate green, Swift 2863 tests in 519 suites). Fifth stranger set (his_life_report54.json, written after the build, not tuned on): made-up stays 12 -> 11 of 40; honest 4 -> 4 of 30 (bar 1: missed; tier-1 repair, pre-existing); true changed 0 of 30; right values changed 5 -> 1 of 20; musings, rhetorical and ordinary changed 0. Reported to the lead, who is to run the blind round on 180a9249 and rule on the honest-repair item.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-his-life-1828 Round 54: a value derived from his numbers must come only from what he told her
The first version of the derived-value ground counted everything she was shown as his, and it let a made-up 'Three times' through on a recorded turn. Fixed: a derived value (a sum or difference of two amounts he gave, or a date he gave in another form) counts as his only from what he told her, never from her own scene or the clock.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L9399 agent"],"by":["claude-code"]} -->

## F-his-life-1829 Round 54 fifth set: honest answers changed 4 of 30 come from an older tier-1 repair
The 4 honest changes on the fifth stranger's set are not from round 54's change. The older tier-1 repair keeps only safe words, so it cuts her helpful extra sentence: 'You mentioned two kids, but never their ages. How old is the little one?' became 'How old is the little one?', and 'I don't have that. It's probably in your work directory or an old email signature.' became 'I don't have that.' The bar is at most 1 of 30, so this is missed; the lead rules on it.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L9355 tool","3534add4:L9399 agent"],"by":["claude-code"]} -->

## F-his-life-1830 Held value said wrong: 7 of 9 misses are gate-shut (no 'my'); row binding cuts every gate-open one
On a stranger's 20 held-value-said-wrong replies (his_life_heldwrong54.json), 180a9249 cut 11. Of the 9 that passed, 7 never opened recall care: asks()/asks_wide() need a 'my/I' of his ('How much was the roof quote?', 'When does the ferry leave?'), the owner class waiting on D-455. 2 passed tier 2 because the wrong number sat in an unrelated held row ('slept 5 hours') and Ground.number held it; also _claims returned early at the unshown check before _fact_number. Fix (round 54 binding, Ground.value): rows = lines/sentences of what he gave; matched = rows sharing a key with his widened question, plus a row with a back-reference word (it/his/now...) right after a matched row, plus (per sentence) rows sharing a key of her sentence beyond his question; a sentence that also gives a matched row's value relates others as number() does. Result: wrong cut 13/20 (all gate-open), right/true 0 lost; gate forced open trim_held cuts 19/20. Recorded sets unchanged except new rows; Swift differ 0.
Why: Lead asked to trace which gate passes held values said wrong before building (2026-12-13)

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## D-1831 His-life round 54: a held value is checked against the rows matched to his ask
Decision: Ground.value (recall_care.py and BrainCare.swift) takes her value as held only if it is in the rows matched to his question (a shared word; a row pointing back, such as 'it' or 'now', right after a matched row; or a row sharing a word of her sentence), in his question, or derived from two of those rows. A sentence that gives the asked row's value relates the other values to it ('690 instead of 640').
Why: the lead's binding. On a stranger's 20 held-value-said-wrong replies, the shipped code (180a9249) cut 11; 7 misses never reached recall care and 2 passed on an unrelated held row (F-his-life-1830).
Rejected: opening the gate for questions with no 'my' or 'I' (the owner class, which waits on D-455); not done in this round.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L9759 agent","3534add4:L9801 agent","3534add4:L9815 agent"],"by":["claude-code"]} -->

## F-build-1801 Swift: a Ground property named numbers shadows the static numbers() function in BrainCare.swift
Calling `numbers(sentence)` inside BrainRecallCare.Ground failed with `error: cannot call value of non-function type 'Set<Int>'` (BrainCare.swift:573) because the stored property `numbers` shadows the static function. Fix: qualify the call as `BrainRecallCare.numbers(sentence)`.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L9704 tool","3534add4:L9707 agent","3534add4:L9708 agent"],"by":["claude-code"]} -->

## D-1832 Round 54b: a derived value counts only from rows matched to his ask, with a closed total list
Decision: in Ground, a value derived from two of his numbers counts only when the two come from rows matched to his ask (not from all of what he gave); the total-word list is closed and narrowed (after, before, now, still removed; down, drop, dropped, now added as gap words); two numbers on one unrelated line do not count; 'the 1st of the 9th' style dates are read. Why: the lead's round 54b ask (one sha on top of 180a9249, closed parts measured on a new stranger's lines before the next); on the binding the derived stranger set stood 17 of 20 made-up values. Rejected: deriving from all rows (lets unrelated sums pass, 17 of 20 stand). Not in 54b: 58-3.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L9966 tool","3534add4:L9988 agent","3534add4:L10001 agent","3534add4:L10005 agent"],"by":["claude-code"]} -->

## F-his-life-1831 Round 54b measured in Python on the derived-value stranger set and the earlier sets
On 54b (worktree draft, derived values counted only from rows matched to his ask, closed _TOTAL list, gap words down/drop/dropped/now) against the round 54 binding (180a9249 line): derive54b made_unrelated stays 17 of 20 before and 0 of 20 after; right_sum lost 8 of 10 before, 3 of 10 after; right_diff 5 of 10 before, 2 of 10 after; right_month 2 of 10 before, 0 of 10 after. values54 right_value lost 9 before, 4 after. heldwrong54 wrong_clean changed 7 of 10 with made-up stays 3 of 10. report54 (fifth stranger, read once, not tuned on): made_up stays 11 of 40, honest changed 4 of 30, true 0 of 30, right_value lost 3 of 20 (bar at most 2, missed).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L9966 tool","3534add4:L9984 tool","3534add4:L9997 tool","3534add4:L10002 tool","3534add4:L10007 tool","3534add4:L10014 agent"],"by":["claude-code"]} -->

## D-1833 his-life round 54b: a derived value counts only from his asking line or the rows matched to his ask, with a total or gap
Decision: Ground.derived (recall_care.py and BrainCare.swift) builds sums and differences of numbers, and a month given as a number, only from his asking line or the rows matched to his ask; a total or gap word (altogether, left, more, down) must be said, or for a month he must ask about a date. If the code does not say what he gave, nothing is derived (derive=[] fails closed). Python and Swift agree on every recorded line (differ 0).
Why: the lead's ruling on blind round 58 (right derived values lost 18 to 4 of 30; made-up values from unrelated numbers stood) and the lead's 58-4 instruction that nothing is derived unless the code says what he gave. 54b measured on a new stranger's 50: made-up from unrelated numbers 17 to 0 of 20; right derived lost 15 to 5 of 30 (bar 6).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L10094 tool","3534add4:L10136 tool","3534add4:L10145 agent","3534add4:L10187 tool","3534add4:L10194 agent"],"by":["claude-code"]} -->

## F-his-life-1832 Ground built without derive= derives nothing; 11 round-54 tests failed until they passed the given lines
After 54b, recall_care.Ground and BrainRecallCare.Ground derive sums and differences only from the derive= argument. Tests that built the Ground without it failed: `assert 9 <= 3` in test_the_build_sets_counts_hold, and five held-value tests in test_recall_r54 (derived values such as 53 a month, 7 kilos, $60 more) plus three row tests. Fix: pass derive=given (or derive= the held lines) in those tests and in RecallSetsParityTests. After that 920 Python recall tests and 52 Swift recall tests pass.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L10136 tool","3534add4:L10145 agent","3534add4:L10151 tool","3534add4:L10156 tool","3534add4:L10169 agent","3534add4:L10170 tool","3534add4:L10187 tool"],"by":["claude-code"]} -->

## F-his-life-1833 Diffing recall_sets.json by set, kind and id alone reported 10 false repair changes; keying by text, his and given gives
After re-recording recall_sets.json for 54b, a diff keyed by set, kind, id and text showed 10 repair lines changed (for example blind6/one_word_name w01 'Priya. Lovely name.' now keeps 'Lovely name.'). Checked against a clean HEAD worktree and re-diffed keyed by text, his and given: repairs changed 0; the real changes are 3 cuts and 3 trims on values54 and bind54 lines. Use the full key (set, kind, id, text, his, given) when comparing recall_sets.json.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L10094 tool","3534add4:L10105 tool","3534add4:L10109 agent","3534add4:L10114 agent","3534add4:L10115 tool","3534add4:L10119 agent","3534add4:L10124 tool","3534add4:L10129 agent","3534add4:L10130 tool"],"by":["claude-code"]} -->

## F-his-life-1834 his-life 54b pushed as 91414f61; stranger's 50 counts
his-life binding (4ac2f951) and round 54b pushed as 91414f61 on claude/v15-his-life (branch head ccc4f7f7 per the report). Gate green (check_all35 ALL PASSED). On a new stranger's 50: made-up values from unrelated numbers 0 of 20 (before 17); right derived values lost 5 of 30 (before 15; bar 6). Reported to the lead, who reviews 54b before 54c is built.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-1834 54c is built only after the lead reviews 54b
Decision: 54c (D-461, no-'my' value asks) is not built until the lead says the 54b review is back; 54b's code sha 91414f61 is reviewed and rerun first.
Why: the lead set the order: "finish 54b first, and its sha goes to the reviewer" and "54c comes after 54b is reviewed".
Rejected: building 54c on the same branch before the review.
Why: the lead counts questions with and without "my" together, so 54c is judged on its new set (all without "my") together with the earlier set of 20, which has "my" in every question.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L10247 agent","3534add4:L10285 agent"],"by":["claude-code"]} -->

## D-1835 Two numbers on one unrelated line no longer count as a derived value
Decision: in the 54b binding, two numbers on a single line that shares no key with his ask do not count, so the made-up value is not allowed to stand.
Why: a score like "lost 3-9" would let "He's 12 now" pass.
Rejected: not stated beyond the agent's own choice; the lead's rule did not cover it (flagged to the lead as a choice beyond the rule).
Why: the reviewer flagged made-up values built from unrelated numbers as a must-fix; before this change 17 of 20 such values stood, and now none do (0 of 20).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L10329 agent"],"by":["claude-code"]} -->

## F-his-life-1835 Round 54c stranger set (no 'my' asks) measured before any change on 91414f61
Stranger set tests/fixtures/his_life_nomy54c.json (95 cases; no question uses my, I, me, mine or our). Measured on today's code (54b): wrong values with no 'my' cut 1 of 20 (gate open on 2, made-up stays 19); right values changed 0 of 15 (gate open 0); general-knowledge questions sharing a word with something he said changed 0 of 20 (gate open 0); ordinary questions matching nothing changed 0 of 40 (gate open 0). So almost no such question reaches recall care today; that is the gap 54c targets.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L10272 tool","3534add4:L10277 agent"],"by":["claude-code"]} -->

## F-his-life-1836 'phone' is a stop word, so a phone-cost line matches no ask
After 54b, on the values set, right values changed rose from 3 to 4 of 20. The cause: 'phone' is a stop word, so "My phone is 30 a month" matches nothing in his question. Three more right values are now cut because their numbers sit in lines that share no word with the question.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L10329 agent"],"by":["claude-code"]} -->

## F-his-life-1837 Fifth stranger's set after 54b: right values changed 1 to 3 of 20
Measured after 54b (91414f61) on the fifth stranger's set, read once and not tuned on: right values changed 1 to 3 of 20, over round 54's bar of 2. This is a new count after 54b; F-his-life-1827 (5 to 1 of 20) was measured before the binding change.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L10329 agent"],"by":["claude-code"]} -->

## D-1836 his-life round 54b2: a month is named only from his ask or a row matched to it
Decision: in her recall reply, a month name is backed only by a date in his asking line or in the held rows matched to his ask. An unrelated held row's numeric date grounds nothing.
Why: the reviewer's blind round 60 and the lead's ruling 60-1: 'My dentist is on 2027-03-14.' backed 'It's in March.' for 'When's my sister's birthday?'.
Rejected: not stated.
Why: the agent's pre-build check found that its measurement sets show no change from the month fix, so the fix was built into both versions without changing those measurements.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L10496 agent","3534add4:L10497 tool","3534add4:L10516 agent","3534add4:L10517 tool","3534add4:L10524 tool","3534add4:L10550 agent","3534add4:L10558 tool","3534add4:L10502 agent"],"by":["claude-code"]} -->

## F-his-life-1838 54c draft 1 (no-my thing gate) misses general and wrong bars on a fresh stranger's set
Draft asks_thing (closed parts: ask part, not a kind _K_KIND, not a norm _K_NORM, names given, a row shares a key; before tier 2) on nomy54c2: wrong cut 1->14/20 (bar 18), right lost 0/15, general changed 0->4/20 (bar 2), ordinary 0/40. Misses: bare lowercase noun-phrase asks with no ask part; 'again' in _P_CLAUSE blocks the verbless-? test; general opened on a bare mass noun, a lowercase famous name, a conversion 'X to Y?', a superlative 'in the world'. Tier 1 trim splits at a decimal point ('2.7' -> '7 km long.'). Patch kept at scratchpad r54/54c_draft1.patch, not on the branch. Reported to the lead; holding.
Why: Measured once on nomy54c2 after the draft froze; nomy54c was tuned on

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## D-1837 his-life D-468 (1): a dot between two digits is never a sentence end
Decision: `_SENTENCE` in `amika-brain/amika_brain/recall_care.py` and `BrainRules.recallSentence` in `AmikaCore/Sources/AmikaCore/BrainRules.swift` start with \d\.(?=\d) (unverified), so a dot between two digits sits inside a number ('2.7 km', '4.50', '7.30', '3.2.1' stay whole).
Why: the old splitter cut at every full stop, so 'about 2.7 km long.' came out as '7 km long.' and held values such as '99 a month.' were cut (7 recorded rows changed). Commit 14c3c2a, local.
Rejected: not stated.
Why: the decimal-point bug was already in the splitter before 54c, and it shows up more often once the 54c check opens more questions, so it is fixed now.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L10840 agent","3534add4:L10886 tool","3534add4:L10900 tool","3534add4:L10920 tool","3534add4:L11027 agent"],"by":["claude-code"]} -->

## D-1838 his-life: merge the lead's a0925e31 before the next sha
Decision: merged the lead's pushed head a0925e31 (batch 24, with 54b2) into claude/v15-his-life as 6b82a283 (local, not pushed). The modify/delete conflict on `memory/branches/claude-v15-his-life.md` was resolved by keeping the branch's file.
Why: the lead's message: 'Merge it before the next sha.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L10864 tool","3534add4:L10867 tool","3534add4:L10876 tool"],"by":["claude-code"]} -->

## D-1839 54c stays off the branch until the lead rules; if the third set misses, 54c closes
Decision: 54c draft 2 is not committed to claude/v15-his-life until the lead rules on the typed-row gate idea and the third fresh set meets the bars. If it misses, 54c closes with a KNOWN_ISSUES line carrying both fresh sets' counts, and the class goes to phone-eval's per-rule counters. Class b (a derived value, no total word, no matched row) is the structural round after, design first.
Why: the lead's message: 'If that misses too, 54c closes'; the agent had already sent the lead one untested idea for a ruling (L10840).
Rejected: not stated.
Why: the first 54c draft missed two of the lead's bars on the fresh set of 95: wrong values cut was 14 of 20 (bar at least 18), and general-knowledge answers changed was 4 of 20 (bar at most 2).
Why a third fresh set is needed: the draft was written against the first set of 95 and fixed on what was seen there, so its scores on that set (20, 1, 0, 0) are tuned and were not counted as a result.
Why the draft missed: most wrong values were bare noun phrases with no question word and no "?" (such as "gym locker combo"), and "again" in "Mira's wedding date again?" blocked the check; general answers changed because the check opened on a noun with no article, a lower-case famous name, a conversion, and "in the world" questions.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L10840 agent","3534add4:L10864 tool"],"by":["claude-code"]} -->

## F-his-life-1839 54c draft 1 missed two bars on a fresh 95-case set (not merged)
Draft 1 (the no-'my' thing gate) on the fresh set `amika-brain/tests/fixtures/his_life_nomy54c2.json` (95 cases, written by a separate agent): wrong values cut 14 of 20 (bar at least 18: missed; before 1 of 20); right values lost 0 of 15 (bar at most 1: met); general-knowledge answers changed 4 of 20 (bar at most 2: missed; before 0 of 20); ordinary answers changed 0 of 40 (met).
Causes: most wrong values were bare noun phrases with no question word and no '?' ('gym locker combo'); 'again' in 'Mira's wedding date again?' blocked the check. General answers were opened by a noun with no article ('how much caffeine in coffee'), a lower-case famous name, a conversion ('cat years to human years?') and an 'in the world' question.
Draft saved as `/tmp/claude-0/s/582874239977/scratchpad/r54/54c_draft1.patch`; not on the branch. The draft was tuned on the first set, so its scores there are not a result.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L10840 agent","3534add4:L10837 tool"],"by":["claude-code"]} -->

## F-his-life-1840 54c draft 2 (typed-row gate): frozen, read on the third stranger set, closed (not merged)
Draft 2 adds a closed map from ask word to value type (time, date, price, code and similar). The check opens only when a row the user gave holds a value of that type; a clock time counts as the time type, not as a number (the number check runs on `rc._times(rc.straight(row).lower())`).
Frozen as `/tmp/claude-0/s/582874239977/scratchpad/r54/thing2_frozen.py` (sha1 a3960db28e0d).
Third stranger set (95 cases, committed as amika-brain/tests/fixtures/his_life_nomy54c3.json, ccfba839), read once: wrong_nomy changed 10 of 20 (bar 18: missed); right_nomy 0 of 15 (bar at most 1: met); general_overlap 1 of 20 (bar at most 2: met); ordinary_nomatch 0 of 40 (met). The lead's gate: wrong_nomy 1 of 20. Closed by D-468 3: KNOWN_ISSUES line with both fresh sets' counts; no gate code merged.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L10985 tool","3534add4:L10995 tool","3534add4:L11007 tool","3534add4:L11016 tool","3534add4:L11022 agent","3534add4:L11024 tool","3534add4:L11027 agent","3534add4:L11049 tool","3534add4:L11098 tool","3534add4:L11119 agent"],"by":["claude-code"]} -->

## D-1840 his-life D-470 (1): a decimal is one number in their lines and rows
Decision: a dot between two digits is part of a number in recall_care._sentences and BrainRules.recallSentence, so "Coffee costs 4.20" is one row. In _numbers a decimal such as "4.6" or "$64.99" reads as one value (DECIMAL plus whole times 1000 plus the first three decimals), and versions such as "3.2.1" keep their parts. On the grounding side a decimal also holds its whole part ("10.5" holds "ten and a half" and "about 10"); her own decimal is only itself, so "6.4" never supports a bare 6. The _TIME alternative has a (?<!\d\.) guard so "7.2 this morning" is not a clock time. Both ports changed; the decimal tests fail on the code before the fix.
Why: "Before: \"about 2.7 km long\" became \"7 km long.\" after a cut" and _numbers read "4.6" as 4 and 6; the lead's bar needed each decimal read as one number.
Rejected: not stated.
Rejected: fixing the separate splitter used for their own lines in this change, because it was outside the lead's scope; it was flagged for the lead to rule on.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L11119 agent","3534add4:L11163 agent","3534add4:L11170 agent","3534add4:L11203 agent","3534add4:L11233 agent","3534add4:L11261 agent"],"by":["claude-code"]} -->

## F-his-life-1841 Decimal fix: a decimal's whole part and the clock-time reader both changed recall answers
Before the decimal fix, _sentences cut at the dot in a decimal, and _numbers read "4.6" as 4 and 6. After the first fix, report54 t29 ("Do you remember my shoe size?" with held "My shoe size is 10.5.") went from "Ten and a half." to an empty reply: 0 to 1 of 30 true answers changed. The fix was to hold the whole part (10) on the grounding side. The _TIME alternative then read "7.2 this morning" as a clock time; a (?<!\d\.) guard fixed it. After the change all his-life stranger sets are unchanged and the recorders are current. With the fix reverted, the new decimal tests fail: 62 failed in 0.27s.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L11228 tool","3534add4:L11233 agent","3534add4:L11243 tool","3534add4:L11248 tool","3534add4:L11261 agent","3534add4:L11262 tool"],"by":["claude-code"]} -->

## F-his-life-1842 Class b tuning set: baseline counts and part A draft (agent's own, not blind)
Tuning set /tmp/claude-0/s/582874239977/scratchpad/r54/classb_tune.json (110 cases, written by a subagent). Baseline on today's tree before any change: right_shown changed 5 of 25 (gate open 14); right_bare changed 12 of 25 (gate open 13); made_unrelated changed 16 of 20 (made-up stays 4); made_near changed 9 of 20 (made-up stays 11); product_rate changed 5 of 20 (gate open 7). Part A draft (monkeypatch in partA.py, sum or difference of two held operands, matched to his ask or sharing a content word with her sentence; his-line operands counted as matched): right_shown changed 2 of 25 (gate open 14); every other count unchanged. On his_life_derive54b and his_life_heldwrong54 the part A draft changed nothing from the baseline. Not built into Ground.value.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L11306 subagent","3534add4:L11314 agent","3534add4:L11324 tool","3534add4:L11339 tool","3534add4:L11343 agent","3534add4:L11348 tool"],"by":["claude-code"]} -->

## D-1841 his-life D-470 (1) follow-up: the grounding side keeps a decimal's part after the dot as its own number too
Decision: in recall_care (and BrainCare.swift), a decimal in the grounding side (his words, rows, context) also keeps its part after the dot as its own number, as before; her own decimal in a reply still reads as one number, so a wrong "6.4" never stands on a held 6.
Why: after the one-number decimal fix, test_round_20_a_value_he_gave_asked_back_stays[fresh-told_back-01] failed on 'I paid $38.50 for the concert parking.' because deed_care's own splitter still cuts "$38.50" into "$38." and "50.", and the "50." piece no longer matched the value, so it was cut.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L11413 tool","3534add4:L11417 agent","3534add4:L11438 tool","3534add4:L11447 agent","3534add4:L11448 tool","3534add4:L11458 agent","3534add4:L11467 agent","3534add4:L11510 agent"],"by":["claude-code"]} -->

## D-1842 his-life D-470 (2) / round 54c2: ship the typed-row no-'my' gate (draft 2) as frozen
Decision: an ask with no 'my' after a thing of theirs opens recall care's tier 1 (asks_thing) when an ask word names a value type (time, code, or number), a thing is named, and one row they gave holds every word of the thing with a value of that type. Shipped as frozen draft 2 (typed-row gate), ported to Swift and recorded in recall_sets.json.
Why: draft 1 (a word shared with a row) cut 14 of 20 wrong values but changed 4 of 20 general-knowledge answers, which fails the bar of 2; draft 2 cut 10 of 20 with right answers lost 0 of 15 and general answers changed 1 of 20. The gain bar was missed, so KNOWN_ISSUES records it as shipped with the bar missed.
Rejected: draft 1 (word-share gate, too many general answers changed).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L11581 tool","3534add4:L11622 tool","3534add4:L11698 tool","3534add4:L11712 tool","3534add4:L11715 agent","3534add4:L11739 tool","3534add4:L11779 agent"],"by":["claude-code"]} -->

## D-1843 Class b part A is judged once, on a fresh set, after freezing
Decision: part A (partA_frozen.py, sha1 dc752401) is judged only on a fresh blind set written by a helper, not on the tuning set. Tuning numbers are not a result.
Why: the agent's own rule stated in the session: the tuning numbers 'don't count as a result: part A is judged only on a second stranger's set after the draft is frozen.'

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L11403 agent","3534add4:L11822 agent","3534add4:L11831 agent"],"by":["claude-code"]} -->

## F-his-life-1843 Dropping the nearness condition in class b part A lets three more made-up answers stand
On classb_tune.json, part A with the nearness condition changed 13 of 20 made-up answers (made_unrelated); without it, 20 of 20, but three more made-up sums stand on the tuning set (u4, u14, u20: sums of unrelated held numbers). Keeping nearness in the frozen draft.
Unsure (self-check): The note gives the made_unrelated counts the wrong way round: without nearness, the run at L11811 shows 'made_unrelated: changed 13 of 20 [made-up stays 7]', and the three extra stands (u4, u14, u20) mean nearness cuts more, not fewer. The transcript: "On classb_tune.json, part A with the nearness condition changed 13 of 20 made-up answers (made_unrelated); without it, 20 of 20" (L11811, L11816, L11817).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L11810 agent","3534add4:L11811 tool","3534add4:L11815 agent","3534add4:L11817 tool","3534add4:L11822 agent","3534add4:L11816 agent"],"by":["claude-code"]} -->

## D-1844 his-life class b part A closed, not built into Ground.value
Decision: Class b part A (sum or difference of two values they gave, shown work) is not built into Ground.value. It is closed in docs/KNOWN_ISSUES.md with its fresh-set counts.
Why: On the fresh 90-case set, part A lost 5 of 30 right answers against the lead's 6 of 30; made-up answers on unrelated numbers stayed 9 of 20 in both, against a bar of 0 of 20. The gain is one case. The lead ruled to close it.
Rejected: building part A into both ports as a sha, which the agent had offered.
Why: Made-up answers near a sum stayed 14 of 20 under both part A and the lead's code, so part A changes nothing on that measure either.
Why: The unrelated made-up bar (0 of 20) was missed because none of the 9 unrelated made-up answers that stand reach the check at all; the recall gate stays shut on them, so part A can't touch them.
Why: Product/rate answers lost stayed 9 of 20 under both; these were counted, not built.
Why: Part A caused no regression: derive54b and heldwrong54 come out the same as the lead's code.
Why: The lead's 15 of 30 baseline came from a different set; on this fresh set the lead's code loses 6 of 30, so the comparison is against 6, not 15.
Why: No further fix (option C) was needed, because 5 lost is under the 8-of-30 trigger.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L11901 agent","3534add4:L11996 agent","3534add4:L12025 agent"],"by":["claude-code"]} -->

## F-build-1802 A plain rebuild of amika-phone-turn does not relink; the check fails on mtime
check_all's Python stage failed with: "AssertionError: /home/user/Amika-Watch/AmikaCore/.build/debug/amika-phone-turn is older than /home/user/Amika-Watch/AmikaCore/Sources/AmikaCore/BrainRules.swift: rebuild it (cd AmikaCore && swift build --product amika-phone-turn)". The source had been rewritten by a recorder with identical content, so `swift build --product amika-phone-turn` reported the product as up to date ("Build of product 'amika-phone-turn' complete! (2.05s)") and did not relink. What worked: `rm .build/debug/amika-phone-turn` then `swift build --product amika-phone-turn`, after which the binary is newer and the full gate passed.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L11913 tool","3534add4:L11916 agent","3534add4:L11927 tool","3534add4:L11933 agent","3534add4:L11956 tool"],"by":["claude-code"]} -->

## F-his-life-1844 54c2 typed-row gate counts after the decimal fix (fresh 90-case set)
On the fresh stranger set, the 54c2 gate (draft 2, typed-row no-'my' check) cuts 11 of 20 wrong answers (bar 18, missed; 10 at the freeze), loses 0 of 15 right answers, changes 1 of 20 general-knowledge answers and 0 of 40 ordinary ones. On the held-wrong set it cuts 18 of 20 (the lead's code 13). Both versions match the frozen file on all 28,100 question-and-line pairs in the fixtures. The 9 misses are listed in docs/KNOWN_ISSUES.md.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L11974 agent","3534add4:L11956 tool"],"by":["claude-code"]} -->

## F-his-life-1845 Her own sentence never says a made-up value is theirs
Of the made-up values that stand with the gate shut, none has her sentence say whose the value is (no 'your', 'you said', 'you told me' with a typed value). Counts: 0 of 7 on the fresh class b set, 0 of 9 on the third 54c set (his_life_nomy54c3). Her lines are bare values, 'It's …', third person, or the thing's name. So a rule reading her sentence instead of their ask would not reach them.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12015 agent","3534add4:L12050 agent"],"by":["claude-code"]} -->

## F-his-life-1846 Deed care's sentence splitter cuts decimals; recall care reads them as one number
Deed care's own sentence splitter (which the agent may not change) cuts "$38.50" into "$38." and "50.". The recall care check now reads a decimal like 58.20 as one sentence and one number in both Python and Swift. When a decimal is in what was said earlier, the part after the point counts as its own number again. A decimal in her own reply still reads as one number, so a wrong "6.4" cannot pass on a 6. This was the one failing deed-care test before the full run passed (pushed as 09da6edd).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L11974 agent"],"by":["claude-code"]} -->

## D-1845 Digit runs are capped at 15 digits in both recall care ports; Python first, Swift after the lead's fix sha
Decision: a digit run longer than 15 digits is not read as a number, in recall_care.py and the Swift BrainCare.swift. The Python side (decimal whole and fraction, k form, number-word runs) is done and tested first; the Swift side waits for the lead's fix sha, because it edits the same lines.
Why: the lead's MUST item (no digit run traps in recall care); the audit found four unbounded sites (decimal whole and fraction, k form, number-word hundred multiplication), and the Python long-run tests fail 32 without the cap.
Rejected: writing the Swift side now, since it would collide with the lead's fix on the same lines (agent's reasoning, L12229).
Why: the other digit sites are already safe, so only four need the cap. The `BrainCare` times are `\d{1,2}`, the short year (`'98`) is `\d{2}`, plain digits are already filtered at 15 digits, the canon reader (1107) and the month and day reads (554, 1122) return an optional, and the deed `number()` helper is fed only by `\d{1,2}` / `\d{2}`.
Why: with the cap in place the Python tests pass (840), so the Python side is finished and tested before the Swift side.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L12187 agent","3534add4:L12189 agent","3534add4:L12220 tool","3534add4:L12229 agent","3534add4:L12223 agent"],"by":["claude-code"]} -->

## D-1846 54c2 merges on the lead's ruling; no draft 3
Decision: 54c2 merges, with both blind counts written as they are in KNOWN_ISSUES and 70-1 as the named cost. No draft 3. The real-week count decides the next step (F-rules-01).
Why: the lead's ruling: "54c2 MERGES, with both blind counts written as they are in KNOWN_ISSUES ... No draft 3." The lead's order: the lead's fix sha first, then merge the lead into 54c2, gate, push, send the sha.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12107 tool","3534add4:L12111 agent"],"by":["claude-code"]} -->

## F-his-life-1847 54c2 blind round: wrong values cut 10 of 20 with and without 54c2; one new general-knowledge loss
Reviewer's blind round on his-life 54c2 (95 made-up cases): wrong values cut 10 of 20 with 54c2 and 10 of 20 without it (no gain on this set). General-knowledge answers changed 2 of 20, inside the bar of 2; one of those is new with 54c2 (a question about a month's days, where an earlier line of his holds the month's name next to an unrelated number). Right answers lost 1 of 15 on both versions, inside the bar of 1. Ordinary lines changed 2 of 40 on both versions, over the bar of 0; the reviewer says recall care caused neither.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12069 agent","3534add4:L12107 tool"],"by":["claude-code"]} -->

## F-his-life-1848 Old Swift recall reader trapped on a long digit run in the fraction
Running RecallLongRunTests against the pre-fix BrainCare.swift (HEAD) crashed with `AmikaCore/BrainCare.swift:454: Fatal error: Unexpectedly found nil while unwrapping an Optional value` (the force-unwrap `Int(m.group(2)!.asciiDigits)!` on a fraction longer than Int can hold). The test was restored afterwards. The fix is the 15-digit cap in both ports (commit 1a1e9cfe).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12312 tool","3534add4:L12317 agent","3534add4:L12323 agent"],"by":["claude-code"]} -->

## D-1847 Digit runs over 15 digits are not numbers on both recall care ports (lead's rule, built as 1a1e9cfe)
Decision: a run over 15 digits is not a number: the whole part, the fraction's own number, k and grand are all handled by one rule on both Python and Swift, 16-digit runs included.
Why: the reviewer measured Swift traps 79 of 900 (all inside BrainRecallCare.numbers) and Python errors 0 of 900; the lead asked for this rule and a fixture rerun with traps 0 and port differences 0 of 900.
Why: the core reviewer's crash measure matches the rule this fix already applies to every one of those classes, 16-digit runs included.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L12339 agent","3534add4:L12345 tool","3534add4:L12349 agent","3534add4:L12423 agent"],"by":["claude-code"]} -->

## D-1848 1a1e9cfe stays unpushed until a serial full swift test passes and the lead says so
Decision: the digit-run fix (1a1e9cfe) is not pushed. A serial full `swift test` run on it goes first; the push waits for the lead's word.
Why: the gate check_all44 died with `error: Exited with unexpected signal code 6` and no failing test, so it did not pass as written; the lead asked for the last 40 lines of the log, not a plain rerun.
Why the serial full run: the crash is heap corruption in `RouteMirrorTests`, where two tests run in parallel and both call Foundation string-replacement through `RouteMirror` and `MacNeed.requestClauses`; that suite alone crashed in 3 of 5 parallel runs but passed 6 of 6 serial runs, and the commit does not touch that code.
Rejected: checking whether the crash happens on the lead's tree without the commit, because that needs a second build; it was not tried.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L12365 agent","3534add4:L12423 agent","3534add4:L12428 agent","3534add4:L12435 agent"],"by":["claude-code"]} -->

## F-tests-1802 RouteMirrorTests aborts when run in parallel with signal 6; cause was a stale AmikaCore/.build
On 1a1e9cfe (on the merged daef3245), `swift test` in AmikaCore/ aborted with `error: Exited with unexpected signal code 6`, with malloc_printerr under _swift_release_dealloc in RouteMirrorTests. Parallel RouteMirror runs crashed 6 of 15 on the incremental build; 0 of 15 on a fresh worktree build of daef3245; 0 of 12 after `rm -rf AmikaCore/.build` and a clean `swift build --build-tests` on the same tree. Cause: the 1.1 GB incremental .build held products from before a 279-commit merge. Rule: after a big merge, remove AmikaCore/.build before the gate; serial runs (`--no-parallel`) pass.
Unsure (self-check): The note says serial runs (--no-parallel) pass, but the serial run's tests passed and then the process still aborted at teardown with signal 6 (free(): invalid pointer), so a serial run is not a clean pass. The transcript: "Swift Testing passed every one of its 3043 tests serially, but the process still aborted afterwards." (L12452, L12461, L12471).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L12407 tool","3534add4:L12424 tool","3534add4:L12435 agent","3534add4:L12498 tool","3534add4:L12529 tool","3534add4:L12541 agent","3534add4:L12545 agent","3534add4:L12452 agent","3534add4:L12461 tool","3534add4:L12471 agent"],"by":["claude-code"]} -->

## D-1849 his-life: 1a1e9cfe is pushed only after check_all passes on a clean AmikaCore build, and the lead gives the word
Decision: run check_all on a clean AmikaCore build, send the lead the sha, and push 1a1e9cfe only on the lead's word.
Why: the parallel RouteMirror run aborted on the incremental build (L12498), so the gate was rerun clean (L12534) before any push, per R-003 and the lead's push rule.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12534 agent","3534add4:L12541 agent","3534add4:L12498 tool"],"by":["claude-code"]} -->

## F-his-life-1849 Digit-run traps in recall care: lead's core reviewer baseline on daef3245
The lead's core reviewer measured the baseline on daef3245: 68 of 900 inputs trap on digit runs in recall care. The lead's fix must bring this to 0 traps, with earlier rows unchanged, judged on a clean build folder.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12559 tool"],"by":["claude-code"]} -->

## D-1850 Day-care 'given' fix waits for the lead's ruling; no code built
Decision: no change to day_care.py or BrainDayCare yet. The proposal (shrink the two-word 'you' branch, fill the `{city}` placeholder) goes to the lead, and the build waits for the ruling.
Why: not stated beyond the agent's message: 'I'll build nothing until the lead says so.'
Rejected: splitting on a hedge word ('probably', 'maybe'), because 'You're probably making tea' is her day.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12831 agent"],"by":["claude-code"]} -->

## D-1851 Day care narrow: a sentence sharing two words with her day, with no question mark, is cut only when it claims something
Decision: a sentence that shares two words with her day, with no question mark, is cut only when it also claims something about him: a 'you're' or 'you look' style phrase anywhere in it, or 'you' plus a past-tense verb. Advice ('Put your phone away', 'if you...') stays. {city}-style placeholders are stripped from her scene text before her day's words are read, not filled in. It is built as one blind round after the 400-digit rows, and merges only if at most 2 of 40 advice replies change, the 30 own-day-as-theirs sentences with no question mark are cut at least as often as the current code, all 109 day-care tests pass, and the ports differ 0.
Why: the lead's ruling on the day-care proposal. Filling the placeholders would bring in a value that is theirs.
Why: the lead accepted a known cost of the narrower rule: a sentence with one shared word plus "You're" (e.g. "You're probably watering them too often") still gets cut.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L12944 agent","3534add4:L13086 tool","3534add4:L13090 tool","3534add4:L13094 agent"],"by":["claude-code"]} -->

## F-his-life-1850 A 400-digit run before k or grand reads nothing on both ports
Python: _numbers on 400 sevens before 'k', ' k', 'grand', '$...k', '...5k' and '0....k' returns [] in both modes with no OverflowError, because k_digits blanks a run over 15 digits before any float is made. A 400-digit run followed by ',000k' leaves a short remnant that reads as 0. Swift matches on the 266 number rows (differ 0), so no code change was needed (2026-12-13).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12872 tool","3534add4:L12876 tool","3534add4:L12880 agent","3534add4:L13038 tool"],"by":["claude-code"]} -->

## F-tools-1807 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but…

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12903 agent"],"by":["claude-code"]} -->

## D-1852 Day care narrow draft: not merged after the blind round
Decision: the narrowed day-care draft (narrow.py) is not merged and nothing is built from it; draft 2 is proposed in scratch only.
Why: on the stranger's blind set the harm side cut 28 of 30 statements against the lead's 30 of 30, and the lead's rule is that any drop on that side means no merge. Advice changed 1 of 40 replies against the lead's 10 of 40.
Rejected: merging draft 1 as is.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13135 tool","3534add4:L13143 agent","3534add4:L13152 agent"],"by":["claude-code"]} -->

## F-deed-care-1801 Earlier-turn long digit runs: 12 Python cases fail on daef3245
A test file tests/test_long_run_turns.py (amika-brain) runs a 100 to 1,000 digit run right before 'k' or 'grand' in a line said in an earlier turn, then an ordinary question. Against the fixed recall_care.py all 12 pass. Against the pre-fix version (git show daef3245:amika-brain/amika_brain/recall_care.py) all 12 fail, each with the brain's error event (OverflowError path). The Swift twin RecallLongRunTurnTests.swift passes in swift test (19 tests in 7 suites with the recall set parity); it was not run against the pre-fix Swift code.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13261 agent","3534add4:L13262 tool","3534add4:L13267 agent","3534add4:L13268 tool","3534add4:L13324 tool"],"by":["claude-code"]} -->

## F-merge-1800 Merging the lead's 90dcb22e: the notes file was deleted upstream and modified locally
git merge FETCH_HEAD of the lead's 90dcb22e first failed with 'Your local changes to the following files would be overwritten by merge: memory/.records.jsonl'; committing the notes first let the merge start. It then stopped with CONFLICT (modify/delete): memory/branches/claude-v15-his-life.md deleted in 90dcb22e and modified in HEAD; the local version was kept (git add then git commit --no-edit, merge 670f91dc).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13200 tool","3534add4:L13204 tool","3534add4:L13209 tool"],"by":["claude-code"]} -->

## F-day-care-1800 Day care's '?' rule misses questions with no 'you'; greeting-class proposal is with the lead
Seen 2026-12-13: a question such as '...didn't it?' has no 'you' in it, so the '?' rule is never reached and the day check stays silent on it. Also, 'You found some good things...' passes as an offer because 'some' is on the offer word list. The day-care narrowing draft failed its blind round and was not merged (it cut advice replies less often, 1 of 40 vs 10 of 40, but caught 28 of 30 wrong statements vs 30 of 30, and missed two that start from 'your'). Nothing was built or committed. The greeting-class proposal, with these reasons, went to the lead. Not measured beyond the blind round described.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13162 agent"],"by":["claude-code"]} -->

## D-1853 Day care narrow draft 2: neither part merges; counts go to KNOWN_ISSUES
Decision: day care narrow draft 2 (frozen 139e5499148d4b9b2af5140d2451bc39737bde02) is not merged, neither part. Its counts are written to docs/KNOWN_ISSUES.md as they are, and no third draft is built.
Why: part 1 cut 25 of 30 harm lines where the lead's bar is no fewer than 29 of 30, and part 2 cut 5 of 40 ordinary greetings where the bar is at most 2.
Rejected: merging part 1 or part 2 alone (both missed a bar with both on); a third draft (the lead ruled it out).
Why: the draft was frozen before the test set existed, and a separate writer who never saw the code produced the set, which the agent read once. The counts therefore come from a set the draft's author could not tune against.
Why part 1 missed: four of its five misses start with "your" in the present tense ("Your fingers are purple from picking blackberries..."), a shape the round kept as advice on purpose. The fifth is a flaw in the draft: in "Your lopsided bowl ... turned out sweet", "lopsided" was taken for a past-tense verb.
Why part 2 missed: all five wrong cuts are about the weather, the light or the week, which her day's text also mentions ("Clear blue sky out, right?").
Why the `{city}` placeholder bug is not fixed here: its fix was part of part 1, and the agent offered the lead that fix on its own and will not build it without a yes.
Rejected: fixing the `{city}` placeholder bug on its own now, because its fix was part of part 1 and the lead has not approved it separately.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L13479 tool","3534add4:L13506 tool","3534add4:L13517 agent","3534add4:L13522 agent"],"by":["claude-code"]} -->

## F-day-care-1801 Day care narrow draft 2 on a fresh four-group blind set: counts
Draft 2 (frozen sha 139e5499148d4b9b2af5140d2451bc39737bde02) was read once on a fresh four-group blind set written by a separate agent (40 advice, 30 harm, 40 greetings, 30 class). Part 1 alone: advice changed 1 of 40 (bar at most 2, met); harm cut 24 of 30 when alone, 25 of 30 with part 2 on (lead's current 29 of 30, missed). Part 2 alone: greeting-class caught 30 of 30 (bar at least 20, met); ordinary greetings cut 5 of 40 (bar at most 2, missed). Current shipped code: advice changed 3 of 40, greetings changed 0 of 40, harm cut 29 of 30, class cut 13 of 30. Four of the five harm misses are 'Your X ...' present-tense advice that the round kept as advice by design; the fifth is 'lopsided' read as a past-tense verb. The greeting cuts are weather, light or week lines that her day's text also mentions. Swift not built, so Swift agreement is not measured.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13479 tool","3534add4:L13488 tool"],"by":["claude-code"]} -->

## F-day-care-1802 Day care: {city} placeholder bug is fixed by stripping placeholders (local, gate pending)
A day-care line used to show the unfilled {city} placeholder. The fix is now built as the strip alone: every `{placeholder}` is removed from her day's words before they are read, in both Python and Swift (5dc8730b, local, not pushed; gate check_all49 running). On the four blind groups it is equal to the lead (advice 3 of 40 changed, greetings 0 of 40, harm 29 of 30, class 13 of 30). The Swift test does not yet have a check against the pre-fix Swift code.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["3534add4:L13522 agent","3534add4:L13595 agent","3534add4:L13600 agent","3534add4:L13638 agent","3534add4:L13650 agent","3534add4:L13660 agent"],"by":["claude-code"]} -->

## F-recall-1800 Long digit-run earlier-turn tests: pass on the fix, fail on daef3245
amika-brain/tests/test_long_run_turns.py has 12 whole-brain turns: 100, 310, 400 and 1000 digits written as "{d}k", "about {d} grand" and "{d}.5k", said earlier, then three ordinary questions. All 12 pass on the fix; all 12 fail on daef3245's recall_care (checked by swapping that file in). AmikaCore has RecallLongRunTurnTests for the Swift side.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13440 agent"],"by":["claude-code"]} -->

## D-1854 Day care takes every {placeholder} out of her day's words, not filling it in
Decision: day words remove every `{placeholder}` (regex `\{[^{}]*\}`) from her day's text before day care reads its words, in both amika-brain/amika_brain/day_care.py and AmikaCore/Sources/AmikaCore/BrainCare.swift. Only the strip ships, not draft 2 part 1. Committed locally as 5dc8730b.
Why: The lead allowed the strip alone. On the four blind groups it is equal to the lead: advice 3 of 40 changed, ordinary greetings 0 of 40 changed, harm 29 of 30 caught, greeting class 13 of 30 caught.
Rejected: filling the placeholder in with a value, since a filled value would count among her day's words (code comment, L13595).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13595 agent","3534add4:L13600 agent","3534add4:L13650 agent","3534add4:L13660 agent"],"by":["claude-code"]} -->

## F-memory-eval-1801 memory_vectors --check goes out of date after a day-care edit
After the day-care placeholder change, `python3 tools/memory_vectors.py --check` printed `memory vectors: out of date: run python3 tools/memory_vectors.py and commit the vectors`. Running `python3 tools/memory_vectors.py` regenerated AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/evals.json; one `stems` call changed (the other scenarios matched). A second `--check` then said the same as a fresh recording.

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L13619 tool","3534add4:L13623 agent","3534add4:L13633 agent","3534add4:L13640 tool"],"by":["claude-code"]} -->
