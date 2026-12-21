---
title: Notes from branch claude/v15-crash-shield
type: branch-notes
branch: claude/v15-crash-shield
---
# Notes from branch `claude/v15-crash-shield`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-33600 crash-shield breadcrumbs hold only fixed names and numbers
Decision: crash-shield breadcrumbs hold only fixed event kinds, subsystem or screen names and at most one number; no field takes the person's words.
Why: the brief requires the report to hold no personal content, and D-188 bans third-party SDKs and any sending without the person's tap.

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L137 agent","f944ee1c:L33 tool"],"by":["claude-code"]} -->

## D-33601 crash-shield Safe Mode after two early bad endings
Decision: two bad endings in a row within 60 s of launch start Safe Mode for the next launch; Safe Mode keeps the crisis card working and stops her mind, voice, 3D look and art pack.
Why: the person said: "make this an amazing anti-crashing and if it crashes we need a way to report it and fix it ... detailed and working".

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L33 tool","f944ee1c:L137 agent"],"by":["claude-code"]} -->

## D-33602 stopped the background gate to rerun after review fixes
Decision: the background check_all gate (b2aw7l8hb) was stopped and will rerun after the review fixes.
Why: the Fable review (NOT YET, L745) found defects in the tree the gate was testing: the agent wrote "The gate is testing a tree I'm about to change".

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L745 subagent","f944ee1c:L760 agent"],"by":["claude-code"]} -->

## F-crash-shield-33600 breadcrumb write race (fixed)
A queued async write of the breadcrumb ring could land after a synchronous flush with an older snapshot. Fixed by routing every write through one serial queue (writeFile on that queue, clear() via queue.sync). Found by the test: "Test aHangIsRecordedWithTheSubsystemThatWasRunning() recorded an issue at CrashShieldTests.swift:290:9: Expectation failed: (BreadcrumbLog.read(run.breadcrumbs.fileURL).last?.kind → .started) == .hang".

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L356 tool","f944ee1c:L366 agent","f944ee1c:L374 agent","f944ee1c:L376 tool"],"by":["claude-code"]} -->

## F-crash-shield-33601 Fable review NOT YET: causes found on the uncommitted tree
Fable reviewer (L745), read-only, on the staged tree at HEAD 61a95aa; core swift tests passed 66 in 9 suites; the iPhone glue was not run.
MUST 1: PhoneHangWatch (AmikaPhone/Services/PhoneCrashShield.swift:157-177) measures systemUptime minus lastAnswer and never pauses for suspension, so each resume after more than 8 s records a hang.
Other causes: the Watch-link breadcrumb is started and never finished, so lastUnfinished blames it (AmikaPhone/Services/PhoneServices.swift:69, CrashShieldBreadcrumbs.swift:112); RunLedger treats a never-fronted launch as clean and resets the streak (CrashShieldRuns.swift:85-90); ranFor is the last written crumb and screen crumbs do not write (CrashShieldBreadcrumbs.swift:177).
Status: fixes applied at L782 to L804, not yet tested or gated.

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L745 subagent","f944ee1c:L782 agent","f944ee1c:L795 agent","f944ee1c:L804 agent"],"by":["claude-code"]} -->

## F-tests-33600 made-up secret words must not be substrings of fixed names
A made-up secret word "she" matched inside the fixed breadcrumb name "finished", so the privacy test failed: "Expectation failed: !((bytes → ..."kind":"finished"...).contains(word → "she") → true)". Use made-up words that are not substrings of any fixed event, subsystem or field name.

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L348 tool","f944ee1c:L354 agent"],"by":["claude-code"]} -->

## F-crash-shield-33602 ResilienceUITests airplane test cannot pass without a paired Mac
testHomeSaysAirplaneModeAndPublicWiFi waits for 'Airplane Mode - Amika offline', but PhoneOnlyWording.linkBanner (AmikaCore Resilience.swift:260) returns nil unless macPaired, and the test seeds no bridge URL. It failed in crash-shield Compile runs 50728165119 and 50739026996 (the full 60 s wait). The code is already in base 3faa909; not run on the base (reasoned from code, not measured). Separately, core-mac stalled once in MotionSpecTests.sheReactsWithinAQuarterSecondOfThePersonFinishing (run 50739026996; passed in 50728165119), untouched by crash-shield.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
