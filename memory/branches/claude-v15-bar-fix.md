---
title: Notes from branch claude/v15-bar-fix
type: branch-notes
branch: claude/v15-bar-fix
---
# Notes from branch `claude/v15-bar-fix`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-56800 A mind already on this iPhone is never asked to download again
Decision: `MindDownloadGate.decide` in AmikaCore/Sources/AmikaCore/ModelFetch.swift takes `ready` (her file is on the iPhone and checked). When it is true there is nothing to ask for, with or without consent; cellular stays off without a yes.
Why: first run asked for a 2.6 GB download of a mind already here (files kept through Delete All lose their consent, MindDownload.wipe), and every product bar run stopped at that ask (bar-fix brief).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L298 agent","59bbbead:L330 tool"],"by":["claude-code"]} -->

## F-ci-56800 Release-probe job timings on Compile 50923883147
Compile 50923883147 release-probe job (ReleaseProbeUITests, Release app on the iOS simulator with her real GGUF) passed all four cases: test1TextWithNoMind 155 s, test2TextWithNoMindAndFullBodyPack 116 s, test3TextWithHerMind 302.7 s, test4TextWithHerMindAndFullBodyPack 280 s. A full-body reply from her mind took 56 s after the text. Each case stays well under the 600 s wait bound (R-97200).

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L302 tool"],"by":["claude-code"]} -->

## F-tests-56800 ModelFetchTests aMindAlreadyHereIsNeverAskedForAgain fails without the ready check
With the gate as `guard agreed != nil else`, aMindAlreadyHereIsNeverAskedForAgain fails: `gate(nil, .wifi)` returns `.ask(bytes: 195, licence: "Apache-2.0")` where `.go(allowCellular: false)` is expected, and the suite reports 4 issues. With `guard agreed != nil || ready else`, `swift test --filter "ModelFetchTests|VoiceDownloadPlanTests"` runs 36 tests in 2 suites and passes.

<!-- librarian {"since":"2026-12-22","evidence":["59bbbead:L298 agent","59bbbead:L301 tool"],"by":["claude-code"]} -->
