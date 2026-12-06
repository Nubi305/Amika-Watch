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
