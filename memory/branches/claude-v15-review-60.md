---
title: Notes from branch claude/v15-review-60
type: branch-notes
branch: claude/v15-review-60
---
# Notes from branch `claude/v15-review-60`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-68600 A mutating call on a struct inside #expect does not compile
A probe test in AmikaCore failed with `macro expansion #expect:2:6: error: cannot use mutating member on immutable value: '$0' is immutable` when a mutating call (sender.submit) sat inside #expect(...). Worked: assign the call's result to a let first, then #expect on that let.

<!-- librarian {"since":"2026-12-21","evidence":["fd739c54:L216 agent","fd739c54:L221 agent","fd739c54:L225 tool"],"by":["claude-code"]} -->

## F-review-68600 watch-link review-60 verdict NOT YET at ca165fdaf: MUSTs 1-4
Read-only Fable review of claude/v15-watch-link at ca165fdaf over lead 26b92e056: verdict NOT YET. MUST 1: a reply can go out twice and show 'Not sent' while the link still retries: ReplyTracker.timeout is 20 s (AmikaCore/Sources/AmikaCore/WatchScreens.swift:214), the link keeps the same reply 90 s (WatchLink.swift:54), RetryQueue keeps it 24 h, and Retry makes a new id (AmikaWatch/ViewModels/WatchViewModel.swift:1362). MUST 2: a quick idea whose ack was lost shows as waiting up to 26 h: the Watch resends by transferUserInfo (AmikaWatch/Interaction/QuickIdea.swift:59-67), and the iPhone gate drops the repeat (AmikaPhone/Services/PhoneServices.swift:439) before PhoneModel.swift:1341 can re-ack. MUST 3: 'Sent to iPhone' and the success haptic show at submit, before any ack (WatchViewModel.swift:1080-1082). MUST 4: no test holds the app-side wiring: with dedupe, ack, seal check, beginOnce and stale-age switched off in the app, the full suite still passed (4,475 tests, exit 0). SHOULD: the typed-turn give-up is unguarded (WatchViewModel.swift:1326-1331; TalkMachine.swift:144-146). Ran: full AmikaCore swift test 4,475 tests exit 0 (1 known issue aCasualAskWithNoSubjectIsAKnownGap); lint_crash.py exit 0; 10 core mutations each bite (dedupe 8 failing, ack check 10, retry 4, ActionOnce 2, others 1 to 3); Compile 50743878915 green. Not run: the UI tests, and anything on a device or simulator (the Watch and iPhone app code does not compile on Linux).

<!-- librarian {"since":"2026-12-21","evidence":["fd739c54:L301 agent","fd739c54:L276 tool","fd739c54:L232 tool","fd739c54:L236 agent","fd739c54:L289 tool","fd739c54:L217 tool"],"by":["claude-code"]} -->

## F-watch-68600 Apple TN3135 checked against docs/WATCH_NETWORK.md
Apple's TN3135 was fetched with curl from developer.apple.com's tutorials JSON (HTTP 200) and compared with docs/WATCH_NETWORK.md on ca165fdaf. They match: high-level URLSession works for every app; low-level networking works only for an audio streaming app, a VoIP call (watchOS 9 and later) or a DeviceDiscoveryUI listener; an NWConnection waits with ENETDOWN; an NWPathMonitor stays unsatisfied; BSD sockets never work. The Watch's own network code uses only NWPathMonitor (AmikaWatch/Services/WatchResilience.swift:23), with no URLSession or NWConnection in AmikaWatch/ or Shared/ for the Watch. Behaviour on a real Watch is not verified.

<!-- librarian {"since":"2026-12-21","evidence":["fd739c54:L249 agent","fd739c54:L250 tool","fd739c54:L254 agent","fd739c54:L258 tool","fd739c54:L263 tool","fd739c54:L242 tool"],"by":["claude-code"]} -->
