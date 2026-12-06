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
