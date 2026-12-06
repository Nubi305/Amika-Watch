---
title: Watch
type: findings
---
# Watch

## F-watch-01 Watch idle tick deactivates the shared audio session twice a second (read in code, not run on a Watch)
WatchViewModel.swift:127-129 ticks every 0.5 s; event(_:) 297-298 calls finishTalk() when the talk is idle or failed; finishTalk() (278-281) calls VoicePlayer.deactivateSession() and moves lastTurnAt. On a real Watch this would likely end the wake mic, her hour line and the Lab checks. Also read: reply parts dropped when the Watch is unreachable (PhoneServices.swift:60-63) and text parts carry no index (WCMessage.swift:173-185); mic is one engine tap with no watchdog; activation on the main actor at tap time. All with watch-real (docs/briefs/watch-real.md). Nothing here is measured on a device.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-watch-02 Outside sources for the gap list read at the source: Watch field report, the gateway's voice, wake, security and API pag
Read 2026-12-06 after the three hosts were added to the session's network (curl through the session proxy works; the WebFetch tool still fails on them with ENOTFOUND). Summary with quotes in docs/COMPANION_NEXT.md, section 'Read at the source'. For our Watch: one developer's engine tap on a real Watch returned all-zero audio of the right length with no error, and they record to a file; first session activation took about five seconds; one extended runtime session per app, ending one ends the other's; a player per chunk cuts at each boundary; numbered events survive wrist-down; old audio must not replay after a relaunch. For talk: a stop phrase is the whole utterance with punctuation ignored and only while a talk is open; talk-over calibrates its floor at turn start, never during playback; speech-to-text can return phantom text on silence. For approvals: no answer in 300 s is a deny, an expired prompt cannot be reopened, an approval never asks for a command that cannot be read in full (our Watch card cuts at 160 characters and still offers Approve). None of it is a measurement of this app. Sent to watch-real and talk-flow.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
