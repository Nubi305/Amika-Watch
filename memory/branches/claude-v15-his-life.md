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
