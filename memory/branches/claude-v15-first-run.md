---
title: Notes from branch claude/v15-first-run
type: branch-notes
branch: claude/v15-first-run
---
# Notes from branch `claude/v15-first-run`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-12200 First run offers her look once, after the greeting
Decision: First run offers her look once, after the greeting: step `look` (skippable with Later, hidden when a pack is already kept). Until a pack is kept, Home shows HerLookHomeCard. One .zip Files picker serves setup, Home and Settings.
Why: The brief's build 23 install on 2026-12-19: "This is not the right art." A fresh install showed the built-in stand-in and the app had no step to add her real look.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L263 agent","fe57f5e4:L368 agent","fe57f5e4:L416 agent","fe57f5e4:L436 agent"],"by":["claude-code"]} -->

## D-12201 Her mind's download says what it waits for
Decision: Her mind's download states each thing it waits for: Wi-Fi only unless cellular is allowed for this download; a Low Power Mode pause has no action and reads as going on by itself (iOS holds it).
Why: The brief: her mind sat at "Downloading her mind: 0% of 2.5 GB" on 5G and never moved, and the screen did not say it was waiting for Wi-Fi.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L452 agent","fe57f5e4:L463 agent"],"by":["claude-code"]} -->

## D-12202 Her look's import moves into Settings > Appearance
Decision: Her look's import moves to Settings > Appearance under HerLookText.title. The drawn-face row now reads 'Stand-in look'. AmikaArtSettingsSection is removed from the Her Mind group.
Why: The brief says the person did not find Import Her Art, which it places in Settings > Appearance; the code had it in Her Mind's group.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L381 agent","fe57f5e4:L405 agent"],"by":["claude-code"]} -->

## F-install-12200 Her mind's cellular download is held unless the cellular switch is on
ModelDownloads.swift allows cellular only when the `cellular` switch is on. On the build 23 TestFlight install (2026-12-19) her mind sat at "Downloading her mind: 0% of 2.5 GB" on 5G and never moved; the screen did not say it was waiting for Wi-Fi.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L66 tool"],"by":["claude-code"]} -->

## D-12203 Network kind for her mind's download comes from the interfaces NWPathMonitor reports
Decision: the download's network kind is read from the interfaces NWPathMonitor reports, not from the expensive flag, so 5G that iOS does not mark as expensive is no longer counted as Wi-Fi.
Why: likely cause of build 23's '0% of 2.5 GB': 5G was counted as Wi-Fi, so the download sat waiting for Wi-Fi. Not confirmed on a device; not measured on the iPhone 17 Pro Max.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1360 agent"],"by":["claude-code"]} -->

## D-12204 Her look is an optional first-run step; Home card repeats it until a pack is kept
Decision: the first run offers her look once, after the greeting, only when no art pack is kept. Later skips it; 'Add her look' opens the Files picker filtered to .zip and goes through ArtPackSync.importPack. Home shows a stand-in card with Add her look and Don't show again; it goes away once a pack is kept. Import Her Art lives under Settings > Appearance.
Why: docs/briefs/first-run.md step 1 and step 2 (the first-run brief). Not further stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1360 agent"],"by":["claude-code"]} -->

## D-12205 Cellular download always asks first, with its size
Decision: 'Download on cellular (2.5 GB)' always asks first, with the size. Accepting turns the cellular switch on for this download only; a running Wi-Fi-only transfer resumes on the cellular session.
Why: not stated for this exact rule; the existing file header cites App Review 4.2.3(ii) and says Settings asks before it starts.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L563 tool","fe57f5e4:L1360 agent"],"by":["claude-code"]} -->

## F-ci-12200 compile_probe.py refuses a probe line with more than 6 names
`python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md` returned `probe refused: a probe runs at most 6 names, this one has 7`. Split the line into two probe lines of at most 6 names each.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L943 tool","fe57f5e4:L947 agent"],"by":["claude-code"]} -->

## F-tests-12200 A made-up art pack left on the simulator removes the look step from later walks
`-AmikaUITestFullBodyPack` (used by FirstRunUITests and HomeFullBodyUITests) leaves a made-up pack on the simulator. Once a pack is kept, the first-run walks do not show her look step; the walks now take that step only when it is offered. Probe run 50578625704 failed with `XCTAssertTrue failed - the step 'Her look' did not show`. Run the look-step UI tests before any test that installs that pack.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1199 agent","fe57f5e4:L1201 tool","fe57f5e4:L1209 agent","fe57f5e4:L1260 agent"],"by":["claude-code"]} -->

## F-tests-12201 art/test_layers_pose.py:465 speed margin test failed once on an unrelated change
The gate failed once at `art/test_layers_pose.py:465` with `assert 0.053 < (0.042 * 1.25)` (per[True] 0.053, per[False] 0.042). Nothing under art/ had changed; a full re-run passed (ALL PASSED). Timing tests on this runner are noisy; re-run the gate once before treating such a failure as real.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1100 tool","fe57f5e4:L1103 agent","fe57f5e4:L1132 tool"],"by":["claude-code"]} -->

## F-ui-probes-12200 Accessibility identifier on a stack is copied to every child
A SwiftUI `.accessibilityIdentifier("herLookCard")` on a stack was given to every text and button inside it, so `herLookCardLine` was not found. Fix: `.accessibilityElement(children: .contain)` before the identifier, which makes the card its own container. Seen in probe run 50571298163 (fix in commit 77dbdfb).

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1038 agent","fe57f5e4:L1040 tool","fe57f5e4:L1045 agent"],"by":["claude-code"]} -->

## F-ui-probes-12201 iOS 26's file picker closes with an X, not Cancel
In the Files picker opened by 'Add her look' (iOS 26), the close control is an X, not a Cancel button. UI tests close it by tapping Cancel if present, else `Close`, else a swipe down. Seen in probe run 50571298163.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1077 agent","fe57f5e4:L1078 agent"],"by":["claude-code"]} -->

## D-12206 First-minute Lite: Lite answers on the iPhone before any Mac or mind exists
Decision: with no Mac ever paired and her mind not downloaded yet, typed and spoken turns are answered by Lite Amika (Apple's on-device model) on the iPhone, not sent to the Mac path first. Implemented in AmikaCore/Sources/AmikaCore/FirstMinute.swift and wired into AmikaPhone/Models/PhoneModel.swift.
Why: the lead's first-run brief (docs/briefs/first-run.md step 6, from the lead after build 26). The file's header comment gives the rest of the reason; that part was cut from the transcript.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1472 agent","fe57f5e4:L1480 agent"],"by":["claude-code"]} -->
