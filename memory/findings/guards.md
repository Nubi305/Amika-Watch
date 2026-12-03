---
title: Guards
type: findings
---
# Guards

## F-crisis-01 Crisis backstop and guard gaps (review of 30a2801)
The phrase backstop misses curly apostrophes and many explicit statements; a slow reply judgement switched guard screening off for 30 s; Lite replies (Mac asleep) had no screening; the medical-note change dropped the spec's 'not a medical professional' instruction to her. Pinned guard 8B Q4_K_M is 5.1 GB; its memory and speed on the user's Mac are not measured. Source: docs/reviews/v15-crisis.md. Answer: D-60.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->
<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-journal-01 Journal grounding still keeps recombined count facts
At story-b a632117, grounded() dropped all 15 r2 sentences but kept about 49 of 152 invented sentences built by recombining the Bridge's own count facts (negation/number moved inside the digest fact, clauses from two facts chained, a quote attributed to Amika or continued); 16 of 30 true sentences were dropped. Source: docs/reviews/v15-story-r3.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-mail-01 Instruction regex misses 18 of 25 rewrites
bridge/sanitize.py looks_like_instructions (regex) missed 18 of 25 rewrites of an injection mail (Cyrillic letter, leet, accents, spaced letters, French, Spanish, plain rephrasings). With an obedient model a one-Cyrillic-letter subject became NEEDS_REPLY high, was spoken in her summary, and 'YES' was offered as the reply; nothing was sent. Source: docs/reviews/v15-bridge-ops.md B2. Answer: D-59 (fold text before matching; unknown senders' subjects never read aloud, no suggested reply).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-journal-01 Journal grounding still keeps recombined count facts
At story-b a632117, grounded() dropped all 15 r2 sentences but kept about 49 of 152 invented sentences built by recombining the Bridge's own count facts (negation/number moved inside the digest fact, clauses from two facts chained, a quote attributed to Amika or continued); 16 of 30 true sentences were dropped. Source: docs/reviews/v15-story-r3.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->
<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent"]} -->
