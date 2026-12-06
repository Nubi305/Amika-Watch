---
title: Watch
type: findings
---
# Watch

## F-watch-01 Watch idle tick deactivates the shared audio session twice a second (read in code, not run on a Watch)
WatchViewModel.swift:127-129 ticks every 0.5 s; event(_:) 297-298 calls finishTalk() when the talk is idle or failed; finishTalk() (278-281) calls VoicePlayer.deactivateSession() and moves lastTurnAt. On a real Watch this would likely end the wake mic, her hour line and the Lab checks. Also read: reply parts dropped when the Watch is unreachable (PhoneServices.swift:60-63) and text parts carry no index (WCMessage.swift:173-185); mic is one engine tap with no watchdog; activation on the main actor at tap time. All with watch-real (docs/briefs/watch-real.md). Nothing here is measured on a device.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
