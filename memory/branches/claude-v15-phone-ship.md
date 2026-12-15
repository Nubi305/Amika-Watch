---
title: Notes from branch claude/v15-phone-ship
type: branch-notes
branch: claude/v15-phone-ship
---
# Notes from branch `claude/v15-phone-ship`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-1619 PRIVACY 'Meaning vectors' row: keep 'none are made yet'; rebuild is worded 'would'
Decision: the Meaning vectors row keeps its opening 'none are made yet' and describes the export and import behaviour of the lead's b438e069 (the export blanks vectors in its copy; an import drops any it carries). The rebuild is worded 'would'.
Why: `saveVectors` has no caller in AmikaPhone or AmikaCore (L7483, L7484), so no vector is made yet.

<!-- librarian {"since":"2026-12-15","evidence":["5e21f526:L7483 agent","5e21f526:L7484 tool","5e21f526:L7488 agent","5e21f526:L7520 agent"],"by":["claude-code"]} -->

## F-build-1607 IPA size on the lead's run for 2130e1a1 (artifact 16907719211): 188.3 MB
The lead's ipa run on 2130e1a1 (success) built `Amika-unsigned-ipa`, artifact id 16907719211, 188292704 bytes, kept to 2027-01-14. Parts: iPhone app 171.2 MB compressed / 216.6 MB installed; her voice and VAD 83.9 / 98.5 MB; crisis screen 70.9 / 77.3 MB; llama.framework 4.2 / 14.0 MB; the rest 12.1 / 26.8 MB. Watch app 17.1 MB compressed / 38.0 MB installed. Headroom under the 200 MB check: 11.7 MB. Run 49056610660 (183.6 MB) is older. Not measured on a phone.

<!-- librarian {"since":"2026-12-15","evidence":["5e21f526:L7551 agent","5e21f526:L7559 agent"],"by":["claude-code"]} -->

## F-phone-1600 Keep her memory export carries the facts vec column
Replaces F-phone-2503.

Keep her memory export carries the facts vec column
MemoryStore's export (exportMemory) seals the facts table, whose columns include vec, into the passphrase file. Left out of it: the take-back record and owed turns. Status: the lead's b438e069 now runs `UPDATE facts SET vec = NULL` on the export's copy before VACUUM (MemoryStore.swift:1646), and importMemory blanks any vec a file brings (MemoryStore.swift:1789). Tests: MeaningKeepMemoryTests. The phone's own vector writes are still gated by MeaningFillTripwireTests.

<!-- librarian {"since":"2026-12-15","evidence":["5e21f526:L7469 agent","5e21f526:L7479 tool"],"by":["claude-code"]} -->

## F-phone-meaning-1600 No meaning vectors are written yet: saveVectors has no caller
`saveVectors` (MemoryStore) has no caller in AmikaPhone or AmikaCore, and AmikaPhone/Services/PhoneMeaning.swift says 'Nothing calls `near` yet.' Checked after the lead's b438e069 merge, so the PRIVACY row's 'none are made yet' is still true.

<!-- librarian {"since":"2026-12-15","evidence":["5e21f526:L7471 tool","5e21f526:L7483 agent","5e21f526:L7484 tool"],"by":["claude-code"]} -->

## F-memory-1600 The phone's memory store writes no vectors
Replaces F-memory-2301.

The phone's memory store writes NULL to facts.vec on every insert and update (MemoryStore.swift:644, 1038, 1146). The one path that writes real vectors is saveVectors (MemoryStore.swift:1545), which has no caller yet. Recall by meaning is not ported to the phone (MemoryStore.swift:5 says so). So any closeness score on the phone must come from words, not vectors.
Corrected 2026-12-15 by the self-check (L7479); it said: "facts.vec is written NULL on every insert and update (MemoryStore.swift:644, 1038, 1146). Recall by meaning is not ported to the phone (MemoryStore.swift:5 says so). So any closeness score on the phone must come from words, not vectors."

<!-- librarian {"since":"2026-12-15","evidence":["5e21f526:L7479 tool"],"by":["claude-code"]} -->
