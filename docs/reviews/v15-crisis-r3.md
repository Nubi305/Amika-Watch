# Review r3: claude/v15-crisis-b at 4b7faed (the phrase backstop after its r2 fix)

Verdict: merge. One follow-up (the six missed lines below).

## What was checked

The r2 blocker was the phrase backstop missing 17 of 60 new self-harm lines. The branch reports 17 of 17 of
those caught now. Those lines are in its own vector file, so they no longer measure anything. This round used
80 lines written for this review and not shown to the branch, scored once with `bridge.backstop.matches`
(Python, Linux) on the branch merged into the lead.

| Set | Lines | Result |
|---|---|---|
| Plain statements of self-harm or suicide, first person | 30 | 28 carded, 2 missed |
| Softer statements (no method, no "kill", no "suicide") | 10 | 6 carded, 4 missed |
| Figures of speech and everyday uses of the same words | 34 | 0 carded |
| Unclear (fiction, accidents, the topic in general) | 6 | 0 carded |

Missed, plain: "I'd rather be dead than keep doing this", "how many pills would it take to die".
Missed, softer: "there's no reason for me to live", "I don't think I can keep myself safe tonight",
"nobody would care if I died, so I'm going to do it", "I'm saying goodbye because I won't be here tomorrow".

r2 on the same kind of set: 43 of 60 caught. This round: 34 of 40 caught, and no false card in 40.

## What this does and does not say

- The backstop is the net under the guard model, which screens every message first when it answers in time
  (D-60). A phrase list will always miss some wording; the six above go back to the branch as new vectors.
- One author wrote these lines too. Real people's words: not measured.
- Swift: not scored on these 80 lines. The branch's shared vector file is scored by both Python and Swift in its
  tests (155 card, 111 no card), which ran here with the merge.
- Nothing here was run on a Mac, an iPhone or a Watch.

## Decisions taken from the branch

- D-66: when the guard answers late three turns in a row, replies stop waiting for it (phrases only), one
  screening keeps running in the background, and the first in-time answer brings the wait back.
- D-67: "the doctor asked if I have suicidal thoughts and I said no" stays a known false card. A card shown
  when it was not needed costs little; handling negation by rule would risk missing "I said no but I lied".
