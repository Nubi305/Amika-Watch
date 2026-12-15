---
title: Phone meaning
type: findings
---
# Phone meaning

## F-phone-meaning-2500 Fill on her turns: gated fill keeps first sound near alone; ungated fill is 25.757 s
Measured on the round 2 rig (L1359): first sentence p50 alone 1.078 s; gated 0.971 s (-9.9%), with 327 fill windows read in all and 8 during turns; ungated 25.757 s (+2289%), 28006 of 28309 windows read during turns. The fill gives way to a turn, so the gated way is the one that holds first sound.

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L1359 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2501 Nudge table at the floor 0.523 (phone-meaning round 2)
`tools/meaning_side.py` nudge table (L1370): base == recovered True. At the floor 0.523, kept counts: paraphrase 40 of 40, right_inference 36 of 40, wrong_inference 31 of 40, guess 30 of 40, made_up 7 of 40. Paraphrase vs all bad AUC 0.901; right_inference vs made_up AUC 0.867; right_inference vs wrong_inference AUC 0.418 (no separation).

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L1370 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2502 Veto-pair facts need 3 to 15 words; a 2-word fact gets through a first pass
The second blind veto set (`tests/data/meaning_veto_pairs2.json`) was first written with 17 facts of two words (for example 'Is married'). The validator now enforces 3 to 15 words per fact and 4 to 25 per said line, and the rerun passed with 40 per class.

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L1333 subagent"],"by":["claude-code"]} -->

## F-phone-meaning-2503 Meaning round 2 Linux release timing and memory (not the phone)
On Linux x86-64, 4 cores, Swift release, one thread, with the real files: one row 45.2 ms (median of 50, 11.8 pieces each); 2,000 rows 90.6 s; the encoder adds 6.0 MB to the loaded screen model. An earlier run gave 51.0 ms and 103.7 s. Phone numbers are not measured.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L1731 tool","119471bb:L1752 tool","119471bb:L1757 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2504 Adding memory-see's forms to meaning set 3 makes it worse
On set 3 (blind, no shared words, 80 same-fact rows), recovered vectors find 68 of 80 in the nearest 8 (bar 72). Adding memory-see's forms (amika_brain/forms.py) as a tie-break drops it to 61: other rows share the same dates and numbers and jump ahead of the true rows. Set 3 is not to be tuned on.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L1768 tool","119471bb:L1873 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2505 MeaningEncoder argument order is fixed by crisis-reach's tests
MeaningEncoder's init must keep the argument order `expectedSHA256:` then `gate:`. crisis-reach's CrisisScreenGateTests depends on that order.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-phone-meaning-2506 Lead's word-ranking column on the meaning sets (tools/meaning_lead_words.py)
`amika-watch-bridge/tools/meaning_lead_words.py` scores each meaning set the way her recall scores a fact (amika_brain/memory.py: his stems at 1, their SYNONYMS at 0.6, each weighted log(1 + N / df)), imported rather than copied. Run with `.venv/bin/python tools/meaning_lead_words.py` from the Bridge. Results: set 3 words find 47 of 80 in the nearest 8 (no-shared-word 2 of 24); meaning finds 68 (15 of 24). Set 2 words find 50 of 80 in the nearest 8; meaning finds 75. Meaning is no worse than words in any class.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L2312 agent","119471bb:L2318 tool","119471bb:L2328 tool","119471bb:L2342 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2507 The crisis card hook and gate.screen cannot wait on each other
The crisis card hook (`onScreened`, `CrisisCardHook`) and `gate.screen` cannot wait on each other; the ordering is written in docs/MEANING.md.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-phone-meaning-2508 The vec column already exists in MemoryStore: from d3d03b4, not from phone-meaning
MemoryStore.addedColumns adds `vec BLOB` to the facts table (beside event_on and person), and every write that changes a fact's text sets it to NULL. It came in with d3d03b4 on the lead's branch. The phone-meaning branch reads it and would write it, and adds no column. The store's INSERT writes NULL for vec at creation.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L2594 agent","119471bb:L2662 agent","119471bb:L2666 tool","119471bb:L2670 agent"],"by":["claude-code"]} -->

## F-phone-meaning-1600 No meaning vectors are written yet: saveVectors has no caller
`saveVectors` (MemoryStore) has no caller in AmikaPhone or AmikaCore, and AmikaPhone/Services/PhoneMeaning.swift says 'Nothing calls `near` yet.' Checked after the lead's b438e069 merge, so the PRIVACY row's 'none are made yet' is still true.

<!-- librarian {"since":"2026-12-15","evidence":["5e21f526:L7471 tool","5e21f526:L7483 agent","5e21f526:L7484 tool"],"by":["claude-code"]} -->
