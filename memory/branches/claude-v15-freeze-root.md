---
title: Notes from branch claude/v15-freeze-root
type: branch-notes
branch: claude/v15-freeze-root
---
# Notes from branch `claude/v15-freeze-root`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-apps-65800 Main-thread Hang Risk lines appear in release-probe logs (NSCondition wait, QoS inversion)
The app's fault log in release-probe runs 50835857965 and 50860889840 has `[com.apple.runtime-issues:Hang Risk]` lines on the main thread: a User-interactive thread waiting on a Default-QoS thread, antipattern trigger `-[NSCondition wait]`. 9 lines in 50835857965 and 3 in 50860889840. Not yet proven to cause the stalls.

<!-- librarian {"since":"2026-12-21","evidence":["b69ed88d:L142 tool","b69ed88d:L331 agent"],"by":["claude-code"]} -->

## F-apps-65801 Release-probe main-thread stalls: timing from the stage logs
In run 50835857965 (crash-hunt 3519da08), the longest main-thread gaps were 29.2 s (after `token`), 16.3 s (after `engine-in`) and 14.2 s; the `shown` mark came within 60 ms after each. Tokens kept coming during the 16.3 s gap (220 tokens in all). In run 50860889840 (d0f6f084) with the mind loaded but idle: 12 of 117 windows were 1 s or more, median 0.48 s, max 3.54 s. With no mind, gaps of 1 to 3.3 s occur, so the runner alone breaks a 1 s bar.

<!-- librarian {"since":"2026-12-21","evidence":["b69ed88d:L97 tool","b69ed88d:L241 tool","b69ed88d:L331 agent"],"by":["claude-code"]} -->

## F-apps-65802 Unproven: the still-thinking pet update runs on main and may be the stall start
Unproven candidate, not measured as the cause: `petStillThinking` (PhoneModel.swift:2489-2491, via PhonePet.swift:29-31) writes the pet widget file, reloads widget timelines and may start a Live Activity, all on main. Four of the big in-reply stalls began 0.3 to 1.5 s after the `still-thinking` mark. The stall probe in the freeze-root report is the test.

<!-- librarian {"since":"2026-12-21","evidence":["b69ed88d:L299 tool","b69ed88d:L303 agent","b69ed88d:L331 agent"],"by":["claude-code"]} -->

## F-apps-65803 Emoji-only turn in release probe 50860889840 never ended
In run 50860889840 the emoji-only turn reached `mind-done` at n=220 (stop=length), then no `streamed` mark for 600 s with the main thread free. Open: crash-hunt's voice bound targets this but has not run yet.

<!-- librarian {"since":"2026-12-21","evidence":["b69ed88d:L331 agent"],"by":["claude-code"]} -->

## F-build-65800 crash-hunt Compile 50884777287 on fce8156a fails the test build at StreamingRelay.swift:38:25
Compile 50884777287 (crash-hunt, fce8156a) stopped at the build: `error: default argument cannot be both main actor-isolated and nonisolated` at AmikaPhone/Services/StreamingRelay.swift:38:25, then `** TEST BUILD FAILED **`. The release probe and its sampler never ran in that run.

<!-- librarian {"since":"2026-12-21","evidence":["b69ed88d:L71 tool","b69ed88d:L331 agent"],"by":["claude-code"]} -->

## F-ci-65800 Release-probe job runs only when docs/compile/REQUEST.md has a release-probe line
Compile's release-probe job runs only if `grep -qx "release-probe" docs/compile/REQUEST.md` matches. Otherwise it prints `no release probe asked` and ends in about 11 s, so that Compile run has no probe data. Seen on the lead's runs 50885353942 and 50910941154.

<!-- librarian {"since":"2026-12-21","evidence":["b69ed88d:L52 agent","b69ed88d:L56 tool","b69ed88d:L331 agent"],"by":["claude-code"]} -->
