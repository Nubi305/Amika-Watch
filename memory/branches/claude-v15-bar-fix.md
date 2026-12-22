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

## F-ci-56801 An app built with CODE_SIGNING_ALLOWED=NO cannot use a background URLSession on the simulator
Checked in Bar probe run 50947146163 (macos-15, build 47's Release products): nsurlsessiond drops the unsigned (linker-signed) app's connection (NSCocoaErrorDomain 4097) and every background download ends at once with NSURLErrorDomain -1 and 0 bytes. Amika logged started at 02:03:05.634 and interrupted at 02:03:05.656. This is the product bar's 3% stall: her voice (an ephemeral session) is the 3%, her mind's background transfer never ran. A probe app failed the same way unsigned; built with CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES the same code fetched all 2,489 MB in about 60 s, Wi-Fi-only rules included. A UI test of her mind's real download must sign the app ad hoc. Not measured: a real iPhone.

**Superseded 2026-12-22:** run 50955429796: signing the finished app ad hoc, without entitlements, did not help; replaced by F-ci-56802

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-ci-56802 Built with CODE_SIGNING_ALLOWED=NO, Amika's background URLSession is refused on the simulator; re-signing ad hoc afterwa
nsurlsessiond drops the app's connection (NSCocoaErrorDomain 4097) and every background download ends at once with NSURLErrorDomain -1 and 0 bytes: the product bar's 3% stall (her voice, an ephemeral session, is the 3%). Bar probe 50947146163: build 47 as built, refused; a probe app built with CODE_SIGNING_ALLOWED=NO, refused; the same probe built with CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES fetched 2,489 MB in about 60 s. Bar probe 50955429796: build 47 re-signed with `codesign --force --deep --sign -` (no entitlements), still refused. Likely but not proven: the service needs the entitlements xcodebuild adds when it signs (application-identifier). Not measured: Amika itself built signed; a real iPhone.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->
