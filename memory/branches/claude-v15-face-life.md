---
title: Notes from branch claude/v15-face-life
type: branch-notes
branch: claude/v15-face-life
---
# Notes from branch `claude/v15-face-life`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-31400 face-life: a feeling takes its fuller look only when the pack has its pictures; else build 51's look whole
FaceLife.swift (claude/v15-face-life, 2026-12-22). Each feeling has a fuller look (new states: eyes look_left/right/down, soft, wide, tears; brows raised/sad/cross/one_up; mouths laugh/pout/smirk/small_smile) and build 51's look. FeltFace.fuller(face) picks one whole per feeling from AliveManifest.faceSet; optional pictures inside a fuller look are left out one by one. Four feelings added: delighted (very_happy), teasing (playful), tearful (tearful, very_sad), sulky (jealous); on a pack from before they show laughing, laughing, sad, cross, as their tags did. Timeline: eyes 0.105 s, brows 0.165, mouth 0.245, head from 0.24; whole until 0.9 s after the sentence, 0.9 s settling, a 9 s trace. Mood: mean of ten minutes' feelings; at rest her mouth is small_smile (closed when low or within 2 min of a sad or cross word); a pack without small_smile keeps smile. Rejected: per-instant fallback between the two looks; small_smile only when glad (her idle mouth is already the full smile, so glad would have shown less smile than neutral). An older build takes a pack with unknown states and layers and never draws them (FaceStatesTests). The apps are not wired yet: they still lay FeltFace with the classic set.
Why: A look mixed per instant from two timelines showed half lids where build 51 smiled shut; and 'nothing worse than today'

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-art-31400 PackState.happyEyes asks the pack for eyes state 'happyClosed'; packs name it 'happy_closed'
PackStates.swift uses AliveEyes.happyClosed.rawValue ('happyClosed') as the manifest state name, and PackStatesTests' fixture names its state the same way, so the test passes while a real pack (eyes.happy_closed, art/MANIFEST.md) reads as missing 'happy eyes' in Settings' line under the kept pack. Seen by reading on claude/v15-face-life 2026-12-22; not run against a real pack and not fixed there (a UI test may hold the line's text). Fix: AliveManifest.eyeNames[.happyClosed].

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-31401 face-life: her resting mouth is small_smile whenever she is not low
Decision: her resting mouth is `small_smile` whenever she is not low, and closed when she is low or has just said something sad. Packs without `small_smile` keep `smile`.
Why: her idle mouth today is already the full `smile`, so a glad feeling with the brief's `small_smile` would show less smile than neutral.
Rejected: keep `smile` as the resting mouth. The user can reverse it; asked in the report.

<!-- librarian {"since":"2026-12-22","evidence":["dfdc02bd:L401 agent"],"by":["claude-code"]} -->

## F-build-31400 Linux AmikaCore build and test times after an edit
On this Linux PC, `swift build --build-tests` in AmikaCore after source edits took `Build complete! (135.69s)` to `Build complete! (172.52s)`. The focused filter of 523 tests ran as `Test run with 523 tests in 102 suites passed after 97.446 seconds.`. The 292 art tests took `292 passed in 381.87s (0:06:21)`.

<!-- librarian {"since":"2026-12-22","evidence":["dfdc02bd:L302 tool","dfdc02bd:L350 tool","dfdc02bd:L376 agent"],"by":["claude-code"]} -->

## F-tools-31400 context-librarian show misses entries kept in memory/branches files
`node .context-librarian/cli.mjs show D-27826 D-27825 R-27808 R-27805 F-art-27804 R-28900 R-2800 R-003` printed `no entry` for D-27826, D-27825, R-27808, R-27805 and F-art-27804. R-27805 does exist: `grep -rn` finds ## R-27805 After a flagged turn... (unverified) in memory/branches/claude-v15-batch52.md. `show` did find R-28900 and R-2800 (in memory/rules.md). For entries not found by `show`, use grep over memory/ and docs/.

<!-- librarian {"since":"2026-12-22","evidence":["dfdc02bd:L47 agent","dfdc02bd:L49 tool","dfdc02bd:L53 tool"],"by":["claude-code"]} -->
