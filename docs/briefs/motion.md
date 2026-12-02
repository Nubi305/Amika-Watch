# Task: motion (branch claude/v15-motion, continues claude/v15-alive-b)

The user's words about her art in the apps: "she stays in the same position", "we need head movement, smile, lip
sync", "lip sync needs to be better". Today the players draw one base image with eye and mouth patches, and "sway"
turns the whole picture around a pivot (AmikaCore AliveManifest.swift says why: patches are cut against the neutral
head). A turning picture is not a person moving. Make her move like one, from a pack, on the Watch and the iPhone.

## What to build

1. Format (art/MANIFEST.md, amika-alive/1, additive: an old pack still plays as it does now): the picture in groups.
   At least a body layer (shoulders and what is behind the head, with the area under the head filled in) and a head
   layer with its own pivot at the neck; the eye, brow, mouth and blush patches belong to the head and move with
   it. Optional further layers the tooling can cut (front hair moving a little more than the head, back hair a little
   less). Sizes stay inside the Watch budget the manifest already checks, or say what it costs.
2. Tooling (art/, CPU only, free models): from one portrait with alpha, a head mask and a face box, write the grouped
   pack: cut the head, fill the body behind it, re-cut the patches against the head layer. The mask may be given
   as a file (the private art has one) or made by the tools the repo already pins. Stand-in art for every test
   (art/standin.py); never a real image (D-009).
3. Runtime: AliveDirector (AmikaCore, tested on Linux) drives the head on its own: idle micro-movement that never
   repeats exactly, a tilt while she listens, a small nod when she has heard him (a beat another session will
   call: give it a one-line entry point), movement with her speech (head and chin follow loudness and sentence
   ends, not a metronome), a turn of the head with her gaze, settling back to rest. The body breathes on its own.
   Limits by state and by the user's switches: Reduce Motion and Always On are a calm still, as now.
   The players (Shared/AliveAvatar.swift) draw the groups with plain SwiftUI transforms so the Watch can do it.
4. Lip-sync on pack art: mouth shapes cross-fade instead of switching (no pop between a and o), hold a minimum
   time, close on silence and on m/b/p when the timings give them (AmikaCore LipSync.swift, LipSyncTimings.swift,
   ULipSync.swift), and the jaw moves the chin a little with openness. Measure, in AmikaCore tests with recorded
   timing data, how often the drawn mouth is open in silence and closed in speech, before and after.
5. The drawn fallback face (AmikaFace) gets the same head movement, so CI's simulators show it without any art.

## Files you own

art/alive.py's grouped export and its tests, art/MANIFEST.md, AmikaCore AliveDirector.swift, AliveManifest.swift,
LipSync*.swift, ULipSync.swift and their tests, Shared/AliveAvatar.swift, Shared/AmikaFace.swift's motion. The made-up
pack and the simulator workflow belong to claude/v15-art-proof: when its pack builder is on the lead, add the groups
to it and use its workflow for your simulator check; until then use AmikaCore tests and the existing UI tests.

## How it is checked

- AmikaCore tests: the director's ranges, that movement never repeats within a minute, the nod, stillness under
  Reduce Motion, patch positions following the head exactly (a patch never drifts off the head by more than a pixel
  at any pose, on every target), the lip-sync numbers of step 4.
- art tests on stand-in art: the grouped pack composes back to the original portrait at rest within 2 levels.
- On a simulator (AmikaPhoneUITests/AliveBlinkCheck.swift's frame comparison): the head region moves while the
  shoulders stay, on the drawn face in ci.yml's run and on the made-up pack in art-proof's workflow.
- AmikaCore `swift test`, art pytest, Bridge pytest, `.github/scripts` pytest, lint_isolation.py, `swiftc -parse` on
  app files touched.
- Report: what moves now, the numbers, what is not measured (the real art, a real Watch).
