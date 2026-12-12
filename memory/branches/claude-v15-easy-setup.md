---
title: Notes from branch claude/v15-easy-setup
type: branch-notes
branch: claude/v15-easy-setup
---
# Notes from branch `claude/v15-easy-setup`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-1500 Easy setup: first-run order is mind, permissions, Watch, Mac (optional); mail only on the Mac's path
OnboardingFlow order: welcome, disclaimer, mind, permissions (no mail), watch, mac, [bridgeSetup + mail only after Add my Mac], demo (Try her), defaults. isLive = Bridge test passed OR her mind chosen (Download). DemoMode.shouldUse(mindChosen:) is false once her mind is chosen. A flow saved at bridgeSetup resumes at .mac (fixtures recorded from 078dd8f). Taps: 10 to her first reply, 12 to Home (EasySetupTests). Rejected: keeping mail on the default path.
Why: The brief wants her first real reply with no Mac; mail lives on the Mac, so asking it on the default path is a dead ques

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1501 Easy setup wire: SetupWire outside WCMessage, status in the application context under 'setup', hello with an 8 s round t
setup_hello / setup_hello_ack via sendMessage with replyHandler (Watch answers in didReceiveMessage:replyHandler:); 'Connected.' only after the ack (SetupHello, timeout 8 s). setup_status merged into the context by SetupWire.context(previous:settings:setup:). Free-space margin for her mind: 1 GB on top of the file. Handlers built in nonisolated static helpers and the error goes through AmikaLog.sendFailed (ResilienceAuditTests rule).
Why: WCMessage switches are exhaustive and owned by phone-turn; the application context is one dictionary (latest wins) that

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1502 list: at accessibility XXXL, Settings > Setup is audited in its first group only (a known limit of the audit)
At the largest size, EasySetupUITests audits only Settings > Setup's first group. Each later group prints AUDIT-IGNORED naming the scheme, the size, the screen, and its group number and section titles. The test asserts that the second group's section titles (Apple Watch) were audited on Home's Setup card at the same size in the same run. The whole card is audited in Settings at the default size. This is a limit of the audit, not a pass for the text under the bar. Evidence from probe 47703472564 (dark): 'Ready, on this iPhone.' measured 1.85:1 at (36, 28.7) under the bar, against 17.62:1 for the same text in group 1. Rows are about 16 pt apart against a 145 pt top band. Not audited at XXXL anywhere: the Mac (optional) row's section in Settings (Home's short card does not show it), apart from the Add my Mac sheet's own audit. Rejected: (a) widening AuditRules to named failures across a navigation bar edge (D-210); (c) leaving it for the person's D-416 decision. Code: AmikaPhoneUITests/EasySetupUITests.swift auditInGroups(firstGroupOnly:).
Why: Lead's decision (b) after probe 47703472564: text above any later group stays under the navigation bar's scroll-edge fad

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1503 Easy setup: Health and Camera are asked at first use, not in first run
Decision: first run asks only Notifications and Microphone before Home; Health and Camera leave first run and are asked at first use (Look asks for the camera when it is undetermined).
Why: the lead's round asked for it, and the code already asks for both at first use (Look for the camera, the Health Context toggle in Settings).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L949 agent","f1ed87bd:L950 agent","f1ed87bd:L1097 agent"],"by":["claude-code"]} -->

## F-ci-1500 amika-brain test_turn_vectors_are_current fails on the gate's default time zone
The gate run check_all.log (first run, default zone) failed `tests/test_brain_swift.py::test_turn_vectors_are_current` (AssertionError) with `1 failed, 1238 passed, 1 skipped`. The lead reports it passes with `TZ=America/Los_Angeles`; a rerun with that zone was started, and the base commit was not confirmed.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1108 tool","f1ed87bd:L1119 tool","f1ed87bd:L1114 agent","f1ed87bd:L1123 agent"],"by":["claude-code"]} -->

## F-tools-1500 A pytest run in a plain git worktree with system python fails on aiohttp
Running `python3 -m pytest -q tests/test_brain_swift.py::test_turn_vectors_are_current` in a fresh worktree failed at collection with `ModuleNotFoundError: No module named 'aiohttp'` (tests/conftest.py imports aiohttp). Run amika-brain tests with the gate's own interpreter ($PY in check_all.sh) instead.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1121 tool"],"by":["claude-code"]} -->

## D-1504 Add my Mac runs `--mac-brain-only` as a literal line
Decision: MacSetupCommand.line is the exact literal line `bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh) --mac-brain-only`, written out with no string interpolation, and the separate branch constant was removed.
Why: phone-ship's test looks for the exact literal line in SetupStatus.swift; `--mac-brain` would reinstall everything on the iPhone first.
Rejected: `--mac-brain` (reinstalls the iPhone part first).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1164 agent","f1ed87bd:L1172 agent","f1ed87bd:L1192 agent","f1ed87bd:L1205 agent"],"by":["claude-code"]} -->

## D-1505 Demo Mode only via Skip; Later with no Mac finishes live as Lite
Decision: Demo Mode (and its 'Connect Bridge' banner) is offered only by 'Skip Setup, Use Demo Mode'. Later with no Mac finishes live on Lite, with a Lite banner on the tabs. Old flows get her mind's step. Space is checked on Try again.
Why: the Fable reviewer's findings R-001 and R-006 on d281946; the lead then decided the design questions and asked for a merge of 40cb9b5.
Rejected: keeping Demo Mode after Later with no Mac.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1840 agent","f1ed87bd:L1862 agent","f1ed87bd:L1891 agent","f1ed87bd:L1907 agent"],"by":["claude-code"]} -->

## D-1506 Context guard exception is only the exact SetupWire.context call
Decision: check_guards' wc_channels rule lets the updateApplicationContext setup stage through only for the exact SetupWire.context(previous:settings:nil,setup:) call; any other payload still fails, covered by six reverse tests.
Why: not stated beyond the lead's note on d281946 (the narrowing the lead asked for).
Rejected: allowing any setup payload on that line.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1303 agent","f1ed87bd:L1467 agent"],"by":["claude-code"]} -->

## F-ci-1501 Glass secondary buttons on an opaque card fail contrast
An AmikaButton secondary (Liquid Glass) placed on the opaque Setup card fails the Apple accessibility audit: AUDIT-EASYSETUP [dark-home-setup] 1.73:1 on 'Add my Mac' (probe run 47595983857 on 809a831). Fix: use CardSecondaryButton / AmikaCardButtonStyle (palette text on the palette surface, 44pt minimum height).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L2089 tool","f1ed87bd:L2114 agent","f1ed87bd:L2119 agent","f1ed87bd:L2130 agent"],"by":["claude-code"]} -->

## F-setup-1500 A container accessibilityIdentifier hides its rows' identifiers
Setting .accessibilityIdentifier("setupCard") on the Setup card's container overrode the ids of its rows, so setupLine-* and setupAction-* were never found by UI tests (5 tests failed on d281946, run 47592064825). Fix: the identifier was removed from SetupViews.swift.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1550 agent","f1ed87bd:L1558 agent","f1ed87bd:L1613 agent"],"by":["claude-code"]} -->

## F-setup-1501 Chat keeps turns across launches; a demo test needs a clean Chat
OnboardingUITests' Say hi in another test's onboarding is now a real turn, and Chat keeps turns across launches. The demo test resets the Chat with the UI-test cache arguments so its Say hi reply is the one it checks.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L2200 agent","f1ed87bd:L2208 agent"],"by":["claude-code"]} -->
