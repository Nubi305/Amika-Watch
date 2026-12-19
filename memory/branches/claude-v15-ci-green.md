---
title: Notes from branch claude/v15-ci-green
type: branch-notes
branch: claude/v15-ci-green
---
# Notes from branch `claude/v15-ci-green`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-ci-3500 Lead's Watch step timeout since 2026-12-16 is NeedsYouWatchUITests (about 45 min alone)
The apple-watch step 'watchOS build + UI tests' ran 20-25 min through run 49441321361 (90dcb22e2) and hit its 55-min limit on every full run from 49700715826 (9eceb267c, which merged needs-you's NeedsYouWatchUITests). Its grep and awk did not flush, so those logs showed no test; the exported attachments and the screenshots' clocks show the tests up to MomentsUITests done by about 11 min in, then about 30 min to NeedsYou's list screenshot, about 6 more to its card, and the step killed 9-12 min later. The test looked for each item's row by identifier and turned the Crown 60 times for each search that failed. Home and the pushed list each carry an ApprovalOverlay, so a reopened card's approvalDeny is in the tree twice. ci-green rewrote the test (answer buttons only, the hittable deny, NEEDS-YOU timing lines) and made the Watch steps' log filters flush every line. Not yet confirmed by a run.
Why: Screenshot clocks in the lead's runs 50223094197 and 50387419750

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3501 apple (rest) never finished on the lead since 2026-12-05; split into rest (A-L) and late (M-Z)
Every full run on the lead from 2026-12-05 to 50387419750 ran apple (rest)'s iOS UI-test step into its 115-min limit; it reached only classes A-E, and 24 classes have no result in the last three runs. Three tests fail every time: AliveBodyUITests.testAccessibilityAuditWithHerFullBody (-902 Invalid target app), EasySetupUITests.testNewScreensPassTheAuditDark (no Settings tab after the home-setup placement; passed 2026-12-09/10), EasySetupUITests.testNewScreensPassTheAuditLargestLightNotice (600 s budget). ci-green added a third shard (late, M-Z) via .github/scripts/phone_shards.py; the three failures are not fixed (KNOWN_ISSUES Not measured).
Why: Jobs 145728385830 through 155456366974

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3502 phone-memory speed passes drifted upward within one job; passes now start from one copied store
The release speed test ran its three passes in one store that kept learning from the same eight sentences, so recall CPU p95 rose pass by pass (10.63, 16.11, 23.89 in 50298480551; 10.87, 17.73, 22.82 in 49700715826) and best of 3 was in effect the first pass; 50387419750 failed on a slow first pass (28.43, 23.49, 24.23), and its re-run passed (17.19, 23.66, 20.56). ci-green: each pass starts from a copy of the filled store at the same hour, best of 5; the 20 ms bar is unchanged and is the lead's to rule on.
Why: MEMORY-SPEED lines of the lead's runs 49700715826 through 50387419750 and re-run job 155547996831

**Superseded 2026-12-19:** A local A/B (Linux, release) read flat passes with the old test: 10.35, 10.25, 10.28 and 10.05, 10.10, 8.85, so the stor; replaced by F-ci-3503

<!-- librarian {"since":"2026-12-19","updated":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3503 phone-memory speed: CI passes vary 2-3x within one job; the test's own passes are equal work
On the lead's runs, release recall CPU p95 per pass read 10.21 to 37.26 ms, often rising within one job (10.63, 16.11, 23.89 in 50298480551); 50387419750 failed (28.43, 23.49, 24.23) and its re-run job 155547996831 passed (17.19, 23.66, 20.56). The same test on a quiet Linux box reads flat passes (10.35, 10.25, 10.28), so the variation is the hosted runner, not the test. ci-green keeps the gate as it was (best of the first 3, 20 ms) and adds 2 more passes plus a fixed memory-walk reference timed after each pass, printed as MEMORY-SPREAD (recall p95 over reference), for the lead to rule on the bar.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
