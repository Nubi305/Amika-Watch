---
title: Notes from branch claude/v15-his-life
type: branch-notes
branch: claude/v15-his-life
---
# Notes from branch `claude/v15-his-life`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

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

## F-his-life-1800 _numbers joined number words across a dash or comma (round 6/6b, both ports)
recall_care._numbers (and its Swift twin) keeps a run of number words going across punctuation, so 'You've got three — two brothers' reads as one run 'three two', which has no reading and is dropped: the made-up number is invisible to grounding. This was blind6 m10's leak under tier 2's keep-list, not the keep-list itself. Breaking the run at , ; : . ! ? ( ) em/en dash closes m10 and changed 0 of the two 109-reply natural sets (prototype, scratchpad r7/m10.py). Also found the same day: the sentence splitter breaks at a.m./p.m./Dr., and a lone first word before a comma counts as a name ('Himself, most likely.').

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

## F-his-life-1801 his-life freeze: 6d + tier 2 + widened lead-in in one sha; blind6 now seen for tier 2
The freeze carries 6d's gate and fixes, tier 2 (asks_wide, cut, greeting rule) and the lead-in widened by a closed English intensifier list (_INTENSIFIER), the same list wherever sure/certain is hedged (_NOT_SURE, _HEDGE, C2's lead-in). It also adds recall_care._answered: in repair(), a sentence of hers that answers from what she was shown (every name and number grounded, no _CLAIM opener, a shown word that is not small, honest or ordinary) sends the reply to check() instead, because held() matches his question's words and misses a paraphrase ('hometown' for 'grow up'). Interjections duh/respect/legend/props/kudos/bravo joined _ORDINARY. Blind6 is now seen for tier 2. Full pipeline, lead | freeze: b5 held kept whole 28|30, b6 30|30; b6 guess value stays 10|0; honest whole b5 26|23, b6 30|14 (the count D-442 excepts); made-up value stays b5 22|4, b6 30|1; one-word-ok whole 30|30. Lead-only life on recorded sets 0 (the 70 lead-only lines are all talk). Parity 1200 lines, 452 repairs, 116 numbers, 468 cuts, 0 differ. AmikaPhone untouched since 06c417f.
Why: The lead asked for one sha for two blind reads (D-442 merge rule)

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-his-life-1802 Year in words: no failure inside one text; ground read per text, unreadable runs read as pieces (36ffcd7)
Lead's year class (round 31: held, check gives fallback). A generator over year-in-words forms (and/no and, hyphens, two thousand and n, nineteen hundred and n, after in/back in/since, sentence end, before comma; 1800-2099; words or digits on either side; 496,620 cases, plus a 442,500-case differential of and-form vs plain form) found no failure inside one text. Fixed around it: Ground read its texts joined, so a year ending one message ran into a number word starting the next and was lost (now each text alone); a run that is not one number was dropped whole (now its longest readable pieces). No recorded row, blind5/6 count or tier 2 bar moves. 36ffcd7 applies cleanly on 0177b30 (checked in a worktree: fixtures regenerate unchanged, 473 pytest, Swift recall suites pass, parity 1109/452/0 differ).

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
