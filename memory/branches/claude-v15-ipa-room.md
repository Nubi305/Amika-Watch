---
title: Notes from branch claude/v15-ipa-room
type: branch-notes
branch: claude/v15-ipa-room
---
# Notes from branch `claude/v15-ipa-room`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-35000 ipa-room: Kokoro voice downloads with her mind, not in the .ipa
Decision: her Kokoro voice (about 94.8 MB) is taken out of the .ipa. It downloads with her mind (one ask showing both sizes, one progress line, voice first, then her mind), or on its own from Settings when the Mac is her brain.
Why: the .ipa was 205.2 MB, over the 200.0 MB limit that check_ipa.py enforces (TestFlight run 50655562666 was refused the upload). Brief: docs/briefs/ipa-room.md.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L33 tool","7e56e26e:L301 agent","7e56e26e:L424 agent","7e56e26e:L451 tool"],"by":["claude-code"]} -->

## D-35001 ipa-room: VAD and crisis screen stay bundled in the .ipa
Decision: the Silero VAD and the crisis screen stay inside the .ipa, not downloaded.
Why: crisis screening must work the moment the app is installed, with nothing downloaded (docs/briefs/ipa-room.md, R-022).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L33 tool","7e56e26e:L600 agent"],"by":["claude-code"]} -->

## D-35002 LiteVoice pause cancels the download session instead of wrapping a Task
Decision: LiteVoice's voice download is paused by cancelling the stored download session, not by a Task wrapper.
Why: lint_isolation.py failed with `AmikaPhone/Services/LiteVoice.swift:159: closure passed to downloadTask from @MainActor code is not @Sendable (docs/ISOLATION.md: mark it `{ @Sendable ... in` and hop inside, or add `// isolation: <reason>`)`. The Task-wrapper version was replaced; lint_isolation then printed 'Framework callbacks in @MainActor code: all @Sendable or reviewed'.
Rejected: marking the closure @Sendable (not tried; the session-cancel version was simpler).

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L467 tool","7e56e26e:L471 agent","7e56e26e:L486 agent","7e56e26e:L487 agent"],"by":["claude-code"]} -->

## F-build-35000 AmikaCore full build-for-tests on this Linux PC takes about 5 minutes
`swift build --build-tests` in AmikaCore/ on this Linux PC ran about 1,190 steps and printed 'Build complete! (293.29s)', run in the background with PATH=/opt/swift/usr/bin:$PATH. A targeted `swift test --skip-build --filter` then ran 237 tests in 39 suites, all passed, in about 17 s.

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L404 agent","7e56e26e:L506 tool","7e56e26e:L515 tool"],"by":["claude-code"]} -->

## F-ci-35000 lint_test_waits.py flags UI test waits the gate does not lint
Running `python3 .github/scripts/lint_test_waits.py AmikaPhoneUITests` reports pre-existing short waits: AmikaPhoneUITests/CrisisUITests.swift:156 (3 s), FirstEveningUITests.swift:55 and :104 (60 s), OnboardingUITests.swift:170 (3 s). The gate runs the lint on AmikaCore/Tests only, so these pass the gate. Not fixed in this session; the lint's message asks for a poll to 600 s or a `// wait-lint: timing` reason.

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L771 tool","7e56e26e:L775 agent"],"by":["claude-code"]} -->

## F-tests-35000 Settings voice row reads as one label; exact-match check on 'On this iPhone' fails
The Lite settings row for her voice is one accessibility element with the label 'Voice (Kokoro, stock), On this iPhone'. The UI test testHerVoiceDownloadsOnItsOwnAndSpeaksWithNoBridge waited for label == 'On this iPhone' or value == 'On this iPhone' and failed after 653.899 seconds in Compile 50666108012 (apple, Probe step; the download had landed). Fixed in eb53f31: the predicate uses label CONTAINS / value CONTAINS on the element 'liteVoiceStatus'.

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L740 tool","7e56e26e:L749 tool","7e56e26e:L755 agent"],"by":["claude-code"]} -->

## F-tools-35000 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

A foreground Bash command is moved to the background when it runs past its limit. With no timeout set, the limit was 120 s: sleep 150; tail -3 ... (unverified) (L500) and sleep 240; grep ... (unverified) (L554) each returned 'Command did not complete within its 120s timeout and was moved to the background (ID: ...)' and said to read the output file rather than start a second copy. A call that sets a timeout runs to that timeout (a 600000 ms timeout was the earlier notice; not re-checked here). Wait with a background until-loop (run_in_background: true) or Read the output file.

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L500 tool","7e56e26e:L554 tool"],"by":["claude-code"]} -->

## F-ipa-size-35000 ipa-room: .ipa is 124.9 MB once Kokoro downloads (IPA run 50669685619)
IPA run 50669685619 on claude/v15-ipa-room eb53f31 (unsigned archive, check_ipa.py --models) measured .ipa size 124.9 MB, limit 200.0 MB, down from 205.2 MB (TestFlight run 50655562666). Kokoro (94.8 MB) is now delivery: downloaded. The iPhone app without the Watch app is 101.5 MB compressed: crisis screen 70.9 MB, VAD and meaning factors 3.3 MB, llama.framework 4.2 MB, the rest 23.1 MB. The Watch app is 23.3 MB. The largest remaining file is the crisis screen .bin (77.3 MB installed), which must stay bundled (R-022). Not measured: the signed TestFlight .ipa.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->
