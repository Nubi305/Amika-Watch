---
title: Notes from branch claude/v15-first-day-qa
type: branch-notes
branch: claude/v15-first-day-qa
---
# Notes from branch `claude/v15-first-day-qa`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-82500 First-day QA walks launch without -AmikaUITest where they can
Decision: the first-day QA walks in AmikaPhoneUITests/FirstDayUITests.swift launch the app without `-AmikaUITest` where possible, so a new person's first run is what gets tested.
Why: the brief says to find every failure a real person meets on day one (docs/briefs/first-day-qa.md). `-AmikaUITest` answers the permission prompts and keeps the Bridge off, so it would hide what a real first run shows.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L31 agent","baf4e155:L84 tool","baf4e155:L312 agent"],"by":["claude-code"]} -->

## F-install-82500 Her mind's pinned Hugging Face URL redirects to a CDN; its size matches the manifest
The pinned URL https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/gemma-3-4b-it-Q4_K_M.gguf returns HTTP 302 with a location on us.aws.cdn.hf.co and `x-linked-size: 2489757856`, which matches the `size` in PhoneModels/phone_models.json for the mind entry (checked by curl -sI, 2026-12-20).

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L153 tool","baf4e155:L147 tool"],"by":["claude-code"]} -->

## F-tests-82500 Launch arguments for a fresh install and the test Bridge
`-AmikaUITest` answers the permission prompts without the system alerts and keeps the Bridge test off the network. `-AmikaUITestBridgeOK` makes the Bridge answer. `-AmikaResetOnboarding` is the fresh install: first-run is off in the simulator without it. Source: the header of AmikaPhoneUITests/OnboardingUITests.swift.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L84 tool"],"by":["claude-code"]} -->

## F-setup-82500 First-day QA probe 1 on the simulator with no Apple Intelligence and no mind file: Lite fallback text reaches the user
Compile 50577062735 (claude/v15-first-day-qa): setup walks to Home with no Mac (test01 passed). On the simulator (no Apple Intelligence, no mind file): setup's 'Say hi' shows 'Lite: I can't answer just now. Try me again in a moment.' because OnboardingScreens.swift:113 takes the fallback line as a reply, so the better line at :123 never shows. Chat's 'hi' gets the same line (PhoneModel.swift liteUnavailable ~1160, TalkFlow.swift:14). A typed crisis line gets that error line in front of the crisis card (card and numbers do show). Reminder and timer asks work with no Mac.

<!-- librarian {"since":"2026-12-20","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-82501 First-day QA puts the keyboard away with return, not a drag on Chat
Decision: the first-day QA test puts the keyboard away with the return key on an empty field, not with a drag on the conversation.
Why: probe 2 (Compile 50583291756) showed the test's drag on Chat pulled it to refresh and scrolled the conversation away.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L990 agent","baf4e155:L1006 agent"],"by":["claude-code"]} -->

## D-82502 First-day QA is a test-only file; findings print as AUDIT-FIRSTDAY lines
Decision: the first-day QA walk is a tester's test file, AmikaPhoneUITests/FirstDayUITests.swift. Findings print as AUDIT-FIRSTDAY FAIL lines; the app code is not changed by the QA.
Why: not stated; the commit message calls it a tester's file and says nothing in the app is changed.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L592 agent"],"by":["claude-code"]} -->

## F-art-82500 Import Her Art is in Her Mind settings, not Appearance
The Import Her Art row is in the Her Mind settings group (AmikaArtSettingsSection holds ArtPackRow), not in Settings → Appearance. Probe 4 (Compile 50596453632) printed 'FAIL [her look] expected: an Import Her Art button in Settings → Appearance | actual: none reachable'; the test was moved to the Her Mind row in the next step.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L1284 tool","baf4e155:L1293 tool","baf4e155:L1313 agent"],"by":["claude-code"]} -->

## F-build-82500 A test helper name clashing with a local breaks the iOS test build
In FirstDayUITests.swift a helper named `seen` clashed with a local of the same name in one test. Compile 50604550893 (apple job) failed with 'error: cannot infer contextual base in reference to member 'staticText'' at FirstDayUITests.swift:1049:147. Fix: the helper renamed `onScreen`; Compile 50608037457 then compiled.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L1396 tool","baf4e155:L1406 agent","baf4e155:L1407 agent","baf4e155:L1412 agent"],"by":["claude-code"]} -->

## F-ci-82500 check_guards refuses a snapshot read outside the main actor in a test file
check_guards.py failed in the full gate on a snapshot read outside the main actor in FirstDayUITests.swift (gate exit 1: 'FAILED: check_guards scripts pytest'). After the fix, check_guards reported 18 guards with no problems, and the scripts pytest step passed (708 passed, 1 skipped); lint_test_waits exited 0.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L820 tool","baf4e155:L827 agent","baf4e155:L832 tool","baf4e155:L849 tool"],"by":["claude-code"]} -->

## F-install-82501 Her mind download sits at 0% in the probe
In probe 5 (Compile 50608037457) the mind download wait ran 600 s at 'Downloading her mind: 0% of 2.5 GB' with no Pause button. The cause has not been checked; the test05 failure at FirstDayUITests.swift:785 is also in that run.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L1479 agent","baf4e155:L1484 tool"],"by":["claude-code"]} -->

## F-tests-82501 Reading .label of a gone XCUIElement ends the test
Reading `.label` of an XCUIElement that has disappeared ends the test. In Compile 50577062735, first-day QA test04 failed (gh error: Process completed with exit code 65) while the audit read elements one by one. Fix: read each element from one snapshot, and leave out any element that went away between the count and the read.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L658 tool","baf4e155:L664 agent","baf4e155:L827 agent"],"by":["claude-code"]} -->

## F-tools-82500 A gate Bash call cut off by a container restart
A quick gate run was killed mid-run with 'Exit code 137' while Claude Code shut down. The uncommitted test edits and the probe request line in docs/compile/REQUEST.md survived; re-running the quick gate passed (ALL PASSED, exit 0).

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L1026 tool","baf4e155:L1043 agent","baf4e155:L1045 tool","baf4e155:L1056 agent","baf4e155:L1076 tool"],"by":["claude-code"]} -->

## F-ui-audit-82500 Chat does not follow new lines below the keyboard
In Chat with some history, new lines land below the keyboard and the conversation does not follow them. Seen in probe 3 (Compile 50590291919): the typed 'hi' got her line after 4 s, but the screenshots show it under the keyboard.

<!-- librarian {"since":"2026-12-20","evidence":["baf4e155:L1151 tool","baf4e155:L1159 agent","baf4e155:L1164 tool"],"by":["claude-code"]} -->

## F-first-day-qa-82500 First-day QA on the simulator: what a fresh install with no Mac shows
Probed by FirstDayUITests on claude/v15-first-day-qa (simulator, no Apple Intelligence, no mind file, no Mac), Compile runs 50577062735, 50583291756, 50590291919, 50596453632, 50608037457. Fails: first reply everywhere is 'I can't answer just now. Try me again in a moment.' (OnboardingScreens.swift:113, TalkFlow.swift:14); her mind's download reads 'Downloading her mind: 0% of 2.5 GB' with a Resume button for 600 s and no reason (ModelDownloadViews.swift); crisis line: that error line sits in front of the card and the card's first numbers are above the fold with the keyboard up (PhoneViews.swift:205); Chat does not follow new lines once there is history and the keyboard cannot be put away (PhoneViews.swift:239); Import Her Art is under Her Mind, not Appearance (SettingsGroupViews.swift); pull to refresh in Chat says 'Bridge offline - Check Mac is on' with no Mac (PhoneWiring.swift:94). Passed: 10 setup steps to Home, reminder, timer, list, calendar, place reminder asks, 17 switches flip and stay, Delete All leaves setup step 1. Not run: test10/test11 audits, most Settings rows, Watch, import through Files.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->
