---
title: Notes from branch claude/v15-live-bend
type: branch-notes
branch: claude/v15-live-bend
---
# Notes from branch `claude/v15-live-bend`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-19700 live-bend step 1: the bend is a Swift field in AmikaCore, measured by the amika-bend command
Decision: the bent-body field is written in Swift (AmikaCore/Sources/AmikaCore/BodyBend.swift), measured by AmikaBendKit/BendBars.swift and the `amika-bend` command, with tests on a made-up figure. Step 1 is pushed alone so the lead can bend the real picture with the command.
Why: docs/briefs/live-bend.md step 1 asks for the field, its tests, and a command that writes it for a list of poses, pushed before steps 2 to 4. The brief says: "No new art, no 3D".
Rejected: a new art pack or a 3D model (the brief rules both out).

<!-- librarian {"since":"2026-12-22","evidence":["0f215ee1:L33 tool","0f215ee1:L139 agent","0f215ee1:L153 agent","0f215ee1:L187 agent"],"by":["claude-code"]} -->

## D-19701 live-bend: far-off-axis turns are tamed so they cannot shear her sides
Decision: a helper (`tame`) runs x out to a limit beyond a distance from her spine, so a turn about the spine cannot shear what sits far to her side (hair held out, a raised hand).
Why: the fold check measured least_determinant 0.3135 at (5,412) against the bar 0.35 (L269). After the change the same check gave 0.4030 at (727,84) (L309).

<!-- librarian {"since":"2026-12-22","evidence":["0f215ee1:L269 tool","0f215ee1:L289 agent","0f215ee1:L309 tool"],"by":["claude-code"]} -->

## F-build-19700 Swift 6.2.4 compile errors writing amika-bend: non-Sendable static tables, type-checker timeout, main-actor globals
Tried: static let names = [(name: String, path: WritableKeyPath<BodyBend.Measures, Double>)] (unverified) in AmikaCore/Sources/AmikaCore/BodyBend.swift failed with "static property 'names' is not concurrency-safe because non-'Sendable' type ... may have shared mutable state [#MutableGlobalVariable]". Worked: add `& Sendable` to the key-path type (WritableKeyPath<...> & Sendable).
Tried: a nested (0..<n).flatMap { j in (0..<m).map { i in VPoint(...) } } (unverified) with Double arithmetic in AmikaBendKit/BendBars.swift:118 failed with "the compiler is unable to type-check this expression in reasonable time". Worked: nested for-loops that append to an array.
Tried: top-level var options (unverified) in Sources/amika-bend/main.swift read from nonisolated funcs failed with "main actor-isolated var 'options' can not be referenced from a nonisolated context". Worked: `@MainActor` on loadManifest, loadMeasures and number.

<!-- librarian {"since":"2026-12-22","evidence":["0f215ee1:L230 tool","0f215ee1:L238 tool","0f215ee1:L248 tool","0f215ee1:L263 tool","0f215ee1:L268 agent"],"by":["claude-code"]} -->

## F-build-19701 AmikaCore builds are slow on this Linux PC: 390 to 430 s
`swift build --build-tests` in AmikaCore/ took 430.61 s from cold (background run, Build complete). A release build of the amika-bend product after a core change took 393.88 s. Run them in the background with PATH=/opt/swift/usr/bin:$PATH and read the output file. Compare F-build-2600 (about 260 s).

<!-- librarian {"since":"2026-12-22","evidence":["0f215ee1:L222 tool","0f215ee1:L309 tool"],"by":["claude-code"]} -->

## F-art-19700 Live-bend step 1: the field passes its bars on a made-up figure; a moving hold needs a displacement rule, not a speed
BodyBend.swift (AmikaCore) is the one field for her live body: backward warp in three closed-form steps (body, hanging, face). On the made-up 900x1800 figure, amika-bend bars --minutes 10 --seeds 3 (2026-12-22, Linux): least determinant 0.417 over all 32768 limit corners (bar 0.35), 0.709 over the director; most 1.66 px a frame at 60 fps (bar 2.5); feet 0.0000 px; 30 s idle travel 16-19 % of her height (today's app 9-12 %), longest hold 167-183 ms (bar 200; today's app 783-1217 ms). What it took: (1) a turn's source is the rotation undone, not (R-I) subtracted (that shrinks her 0.4 % at 5 degrees); (2) far from the pivot a rotation times a steep fade folds: tame the lateral reach; (3) the director's catchBreath jumps breath 1 to 0 in a frame: ease it on a spring; (4) a wander with a guaranteed speed still holds (it curves back): the rule that works is each shoulder and the face's middle at least 1.25 px from where it was 0.15 s before (Driver.keepMoving); (5) Reduce Motion and Low Power frames are not 'still', so the driver takes breathOnly. Not measured: her real picture, Metal, Mac frame time, battery.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->
