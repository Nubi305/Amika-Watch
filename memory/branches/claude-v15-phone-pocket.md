---
title: Notes from branch claude/v15-phone-pocket
type: branch-notes
branch: claude/v15-phone-pocket
---
# Notes from branch `claude/v15-phone-pocket`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-20900 Device day report: versioned key=value text, end lines=N, parsed by tools/device_day_report.py
The Lab's Device day (Settings > About & Debug > Lab > On this phone > Device day) gives one numbers-only report the user copies and pastes back: first line 'AMIKA DEVICE DAY v1', key=value lines, '-' = not measured, last line 'end lines=N' so a cut paste is refused. AmikaCore DeviceDayReport writes it; tools/device_day_report.py reads it into B6, B7-run/unlocked/locked, B8, B9-battery/heat, B10 as pass/fail/not measured; anything but where=phone judges nothing. Bar constants are tested equal in Swift and Python (DeviceDayParserTests). Meta is app build, model SHA-256, hardware model id (never the phone's name), iOS version.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-20901 Pocket turn path: idle 30 s from last progress, Watch told on release, delivered-only B8, plan enforced, mind awaited af
fable-app review items 3, 4, 6, 13 and the B8 overcount, fixed on claude/v15-phone-pocket. PocketWake.idleLimit = PocketReload.loadBudget + voiceBudget(6) + 4 = 30 s, counted from the last progress (chunk, load ready, reply snapshot, sentence voice: PocketWake.progress); every open turn released (idle, out_of_time, expired) gets .tellWatch -> talk_timeout to the Watch first. PhoneConnectivityManager.send counts sent only after PocketDelivery.drop (activated, reachable); drops counted by reason in PocketDay.drops; a later sendMessage error unanswers the recorded Talk (not_delivered). answerOnIPhone awaits MindDownload.readyChecked() and uses PocketTurn.herMindReady(mindMade:plan:) (gpu/cpu only); PocketTurn.start takes mindWhenReady. deliver holds a PocketHandover (performExpiringActivity) until PhonePocket.received.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-build-51900 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-phone-pocket-20900 Phone-first audit of Lab checks 5, 8, 13, 14
Check 5: Watch<->iPhone legs are Mac-free; Bridge stages and budget need the Bridge. Check 8: Mac-free but samples only while the Lab is open, no per-Talk B9. Check 13: iPhone column Mac-free, Mac column needs the Mac. Check 14: Mac-free but lacked miss reasons, memory warnings, prefix path, on-phone B6 and tok/s: Device day (LAB.md check 15) adds them. Jetsam is not visible to the app: relaunches stand in for evictions (not measured directly).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
