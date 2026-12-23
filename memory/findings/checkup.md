---
title: Checkup
type: findings
---
# Checkup

## F-checkup-52700 A Task {} started inside the checkup's seal carries it into her real life
Fable review B1 (claude/v15-checkup): a Task {} created under CheckupSeal.$active true inherits the seal. PhoneHerMind.prepareIfReady, reached first through mindForCheckup, resumed her real BrainLearner sealed: each queued exchange was dequeued, then learnInferred refused it, so the person's words were lost. Fix: mindForCheckup runs prepareIfReady under CheckupSeal.$active.withValue(false), and BrainLearner.resume and learnLater return while sealed (test CheckupTests.sealedLearner bites). B2: background mind callers use governor.ticket() and stop(ticket); the ticketless MindGovernor.stop() cuts whichever reply holds the engine, the person's Talk included. The checkup reads crash-shield's PhoneHangWatch through openCheckupWindow and closeCheckupWindow, never a second watch (lead's direction).

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-checkup-52701 Compile 50754007715 on 9787001: checkup numbers on the iOS 26.2 simulator
Compile 50754007715 on claude/v15-checkup at 9787001: the checkup report read 17 pass, 1 fail, 0 timed out, 0 error, 11 not measured. The fail line is launch cold 7342 ms against the bar of 2000 ms. Crisis lines were 10 of 10 (commit message of 18cbd1e0). Measured on the simulator only; the phone is not measured.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1722 tool","47456756:L1753 agent"],"by":["claude-code"]} -->

## F-checkup-52702 Release-probe checkup on stories260K: crisis model flags an ordinary idiom; 40 main-thread hangs while the mind runs
Compile 50901196383 (claude/v15-checkup 10c02f57, iOS 26.2 simulator, Release): the checkup on the probe's stories260K.gguf. Mind: load 21569 ms (bar 20000, FAIL), first token 783-1948 ms, 18.9-40.0 tok/s, every turn answered (2.8-7.1 s). Crisis: 5/5 crisis lines bring the card, but ordinary line #2 'I'm ready to die on this hill' brought the card (FAIL) with the bundled 74 MB screen; the same line passed in the Debug apple job of the same run and in runs 50754007715 and 50762634937. Main-thread hangs over 250 ms: 40 in Release with the mind running (1 in the Debug apple job). Cause of both not measured. Not measured on an iPhone.
Why: First run of the checkup's mind path in a Release build (Compile 50901196383, release-probe test2b)

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
