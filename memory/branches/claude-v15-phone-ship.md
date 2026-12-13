---
title: Notes from branch claude/v15-phone-ship
type: branch-notes
branch: claude/v15-phone-ship
---
# Notes from branch `claude/v15-phone-ship`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-1616 Install docs cite the hand-over build's sizes and say nothing about what it doesn't carry
Decision: QUICKSTART, TESTFLIGHT_DAY and KNOWN_ISSUES name IPA run 49056610660 on a6356f0a (artifact 16652401645): 183.6 MB, 16.4 MB to spare, about 212 MB unpacked, Watch about 35 MB. They no longer mention the coming adapter-factors file (2.7 MB).
Why: the lead's message asked that the docs say nothing about what this build doesn't carry; the lead had sent the run id of that build.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L7004 tool","5e21f526:L7013 tool","5e21f526:L7021 agent","5e21f526:L7049 agent"],"by":["claude-code"]} -->

## F-build-1604 IPA run 49056610660 on a6356f0a: size per part (measured from the run log, not on a phone)
IPA run 49056610660 on a6356f0a (artifact 16652401645), success. .ipa 183.6 MB of the 200 MB limit. iPhone app without Watch: 167.9 MB compressed, 212.2 MB installed. Her voice and VAD (bundled models): 81.5 / 95.9 MB. Crisis screen: 70.9 / 77.3 MB. llama.framework: 4.2 / 14.0 MB. Rest of iPhone app: 11.3 / 25.0 MB. Watch app: 15.7 / 35.1 MB. Her mind's download is separate (about 2.5 GB, inside the app). Not measured on a real iPhone.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L7013 tool","5e21f526:L7017 tool"],"by":["claude-code"]} -->
