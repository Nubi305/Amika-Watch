---
title: Notes from branch claude/v15-buddies
type: branch-notes
branch: claude/v15-buddies
---
# Notes from branch `claude/v15-buddies`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-57900 Buddies: WebP committed per bundle, look_buddy a device key, the Mac keeps its own choice
Buddies' art: art/buddies.py converts ArtSource/buddies/<buddy>/<mood>.png to committed BuddyArt/<bundle>/Buddies/<buddy>_<mood>.webp (phone and Mac 512, widgets 256, watch 224, complication 96, quality 82), with BuddyArt/manifest.json holding each source's SHA-256; --check (art pytest) fails a stale, missing or extra file and a set over 6 MB; check_ipa.py counts the set in the .ipa against the same 6 MB. 0.24 MB with neutral only, about 2.1 MB projected with all nine moods. The choice: HerLook in AmikaCore Buddies.swift, stored as amika.look.buddy in the App Group defaults (widgets and complication read it) and as AmikaSettings.lookBuddy, wire key look_buddy, a device key (watchOnlyKeys): sent to the Watch with the settings, never stored by the Bridge. The Mac picks its own buddy in its Settings (no iPhone link there). In care or beside the crisis card a buddy is caring (neutral if not drawn) and still: no breath, no bob, no mouth, only a blink. Rejected: HEIC (no encoder here), the asset catalog (takes no WebP), PNG (several times larger). Later: the idle-motion setting (buddy_idle) is in the worktree and not shipped yet (see the decision on idle motion).

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["11f66eef:L1034 tool","11f66eef:L1040 agent"],"by":["agent","claude-code"]} -->

## D-57901 Buddies on the Mac desk: the buddy stands with its bob, no walk
Decision: On the Mac desk a chosen buddy stands and bobs in the bust's margin, with no walk.
Why: The Mac desk has no walk on claude/v15-buddies (desk-life's walk is not on this branch), so the walk could not be reused.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["11f66eef:L442 tool","11f66eef:L447 agent","11f66eef:L448 agent"],"by":["claude-code"]} -->

## F-tests-57900 New notification attachment writers must be listed in DeleteAll's knownStoringCalls
Adding a PNG copy for UNNotificationAttachment in Shared/BuddyFace.swift made AmikaCore's swift test fail: DeleteAllTests found it unlisted. The gate reported 'Test run with 4335 tests in 774 suites failed ... with 2 issues'. Fix: list "Shared/BuddyFace.swift .add(UNNotificationRequest" or the matching key under .notifications in AmikaCore/Sources/AmikaCore/DeleteAll.swift, with a comment that it is a bundled picture copy for iOS to move into the notification store. DeleteAllTests|Buddy then passed 50 of 50.

<!-- librarian {"since":"2026-12-20","evidence":["11f66eef:L713 tool","11f66eef:L722 agent","11f66eef:L736 agent","11f66eef:L737 tool"],"by":["claude-code"]} -->

## D-57902 Buddy idle motion: Full, Gentle or Still per device, Watch default Gentle
Decision: Settings has an Idle animation choice for the buddy (Full, Gentle, Still), stored as `buddy_idle` and synced to the Watch as a device key (in watchOnlyKeys). The Watch's default is Gentle. Still keeps the mouth moving with her voice and drops the other motion; care and Reduce Motion still win. Beats are picked from 14 idle beats by weight, with cooldowns. Not shipped yet: it is on the worktree branch buddies-beats.
Why: the lead's idle-motion design message to the buddies worker (its text is cut in the transcript).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["11f66eef:L1124 tool","11f66eef:L1087 agent","11f66eef:L1141 agent"],"by":["claude-code"]} -->

## R-57900 Buddy art is drawn by the lead; the worker reports a wrong picture and does not fix it
The lead draws the buddy pictures (ArtSource/buddies). If a buddy picture looks anatomically wrong (arms, legs, wings, ears, eyes), tell the lead which one and do not fix the art yourself. The lead's words: "If any buddy picture in the app looks wrong anatomically (count arms, legs, wings, ears, eyes), tell me which, and don't fix the art yourself."

<!-- librarian {"since":"2026-12-20","evidence":["11f66eef:L889 tool"],"by":["claude-code"]} -->

## D-57903 Idle beats show the happy picture only mid-beat
Decision: in BuddyBeats.swift the happy picture is set only when 0.1 < p < 0.9 (`if p > 0.1 && p < 0.9 { pose.picture = .happy }`), so every beat starts and ends at rest.
Why: the test everyBeatStartsAndEndsAtRestAndStaysSmall failed at BuddyBeatsTests.swift:33:17 with `Expectation failed: (pose.picture → .happy) == nil`; after the change the filter passed 155 tests in 60 suites.

<!-- librarian {"since":"2026-12-21","evidence":["11f66eef:L1265 tool","11f66eef:L1269 agent","11f66eef:L1270 tool"],"by":["claude-code"]} -->

## F-art-57900 Buddy art build: size budget and the dragon's second arm
`python3 art/buddies.py` converts ArtSource/buddies PNGs to webp, and `python3 art/buddies.py --check` verifies them. Output: "buddies' art: 0.23 MB now; 2.11 MB projected with every mood drawn (budget 6 MB)". The dragon neutral picture was regenerated after merge 90baabc (commit 85fc0b3).

<!-- librarian {"since":"2026-12-21","evidence":["11f66eef:L1340 agent","11f66eef:L1341 tool","11f66eef:L1360 agent"],"by":["claude-code"]} -->

## F-build-57900 Buddies.swift memberwise call: argument order must match the declaration
Tried: `swift test --filter "Buddy|Buddies|Settings"` on Linux failed with `Buddies.swift:283:27: error: argument 'offsetX' must precede argument 'dimmed'`. Worked: reorder the arguments so offsetX comes before dimmed (commit 7f95068).

<!-- librarian {"since":"2026-12-21","evidence":["11f66eef:L1244 tool","11f66eef:L1248 agent"],"by":["claude-code"]} -->

## F-build-57901 A Swift test that names a function without () fails to compile
BuddyBeatsTests.swift:166:21 failed with `function value was used as a property; add () to call it`, and 167:35 with `function produces expected type '[String : Any]'; did you mean to call it with '()'?`. The cause was `s.wcDictionary` with no parentheses. Fixed by writing `s.wcDictionary()`.

<!-- librarian {"since":"2026-12-21","evidence":["11f66eef:L1250 tool","11f66eef:L1256 agent"],"by":["claude-code"]} -->

## F-build-57902 springcheck's own .build misses new AmikaCore source files: gate step fails with cannot find type
After new files were added to AmikaCore/Sources (BuddyBeats.swift, BuddyClips.swift), check_all's 'live3d springcheck' step failed: 'cannot find type BuddyBeatNow in scope' in Buddies.swift, while AmikaCore's own swift test passed (4351 tests). tools/live3d/springcheck depends on AmikaCore by path and keeps its own incremental .build, which did not see the new files. Fix that worked: rm -rf tools/live3d/springcheck/.build/x86_64-unknown-linux-gnu/debug/AmikaCore.build, .../Modules/AmikaCore*, .../description.json, then swift test there: 19 tests in 6 suites passed. swift_build_fresh.py cleans only AmikaCore/.build.
Why: Gate run 3 on claude/v15-buddies 85fc0b3 failed only at live3d springcheck

<!-- librarian {"since":"2026-12-21","evidence":[],"missed":["2026-12-21 known_failure"],"by":["agent"]} -->

## D-57904 Feature freeze until she works reliably
Decision: No new features until she works reliably. The buddies branch finishes its current commit, merges claude/v15-buddies-art, runs the gate, pushes, reports the sha and the picker state, then stops and starts nothing new. claude/v15-buddies is not merged into the lead during the freeze.
Why: The person said "We need first a working product" (relayed by the lead, R-27801).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["11f66eef:L1540 tool","11f66eef:L1546 agent"],"by":["claude-code"]} -->

## F-art-57901 Buddies art size with the dragon's happy and sleepy
After `python3 art/buddies.py` converted the dragon's happy and sleepy, it printed `buddies' art: 0.27 MB now; 2.11 MB projected with every mood drawn (budget 6 MB)`. The new pictures were checked by eye: two arms, two wings, two legs.

<!-- librarian {"since":"2026-12-21","evidence":["11f66eef:L1558 tool","11f66eef:L1561 agent","11f66eef:L1563 tool"],"by":["claude-code"]} -->
