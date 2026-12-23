# Motion clips: item 4 done, her line and her feelings on the drawn figure done

Branch `claude/v15-motion-clips`. Resumed by the lead 2026-12-23.

**State**
- Item 4's code is in: eight kinds of stroke picked by meaning and stressed word on voice-motion's own timing, Think with
  a way in and out, a small and a big laugh, the clasp, weight shifts with a soft knee and small steps.
- The talking reply, this branch against candidate 3, video and numbers: `docs/reports/talk/`.
- CPU: 10.66 G instructions for 540,000 idle frames (callgrind, `--time-motion`, release). The bar, today's code as it was
  when the task began (`e26e2d1`), is 16.41 G: 35 % under it. Candidate 3 (`7b971b613`, no planted feet) is 12.09 G: 12 %
  under that too. Her motion is the same number for number (1.9 million values of the dumps, largest difference 0).
- **Her spoken line moves the drawn Amika** (the lead's step before item 5). voice-wire had done the wiring, so its
  `05034f00a` was merged, not written twice. Its `DrawnSpeechTests` bounds stand unchanged: 0.4 was not needed. On 60 seeds
  voice-wire's own code went over them (cut roll step on 30 seeds, cut nod step on 30, shoulders on 16); movement cut short
  now slows down instead of stopping dead, and 0 of 60 go over (`DrawnSpeechSeedTests`).
- Drawn figure, 540,000 idle frames: 32.7 G instructions after the merge, 10.38 G now. The lead's bar is 11.19 G (10.66 G
  + 5 %). Candidate 3's drawn figure is 3.95 G: it has no bending body. The 3D director is 10.69 G.
- **Her feelings are named sets of layer states in the pack** (the lead's second part of that step): `feelings` in the
  manifest, shape and rules in `art/MANIFEST.md`; `PackFeelings.swift` draws them, `FeltFaces` (Feeling.swift) holds one
  for the length of her line and eases to the next. Made-up pack with all seven: `art/proofpack.py --feelings`.
  Drawn figure's idle count with this step run on every frame: 10.63 G, under the 11.19 G bar.
  Full gate exit 0 at `1c51e3d02` (core 5,902 tests, springcheck 22). Shared/ and AmikaPhone/ not compiled: no Mac run yet.
- Drawn-stage videos and numbers: `docs/reports/talk/`; tools: `drawn-video/`.
- Her line does not yet reach her body for: the opening greeting, the floating window's own voice, a finished job's line,
  the presence clip; nor on Watch and Mac.

**Next three steps**
1. Done: CPU.
2. Done: the blind video. To make the sound again: `rec.py` (made-up text, stock Kokoro af_heart,
   onnx-community/Kokoro-82M-v1.0-ONNX at 1939ad2a8e416c0acfeecc08a694d14ef25f2231); `reply30.json` is its timings.
3. Done: the care and Reduce Motion guards bite (below). Full gate exit 0 at `24f7743bf` (30 steps; core 5,792; bridge 4,479;
   springcheck 22). Item 5, the director plays clips, waits for the lead's word.

**Each guard in `MotionDirector`, taken out one at a time in a copy; what failed** (six motion and voice suites, 127
tests; all pass with none taken out)

| guard | in care | under Reduce Motion |
|---|---|---|
| hand to her face as she thinks | two tests in `MotionBeatsTests` | `inCareAndUnderReduceMotionNoHandGoesUp` * |
| rare idle moves | `aCareTurnHasNoVariantNoWeightShiftNoGesture` | `reduceMotionLeavesOnlyBreathAndBlinks` * |
| a gesture her words name | the same | nothing did; now `underReduceMotionNoneOfItShows` |
| strokes, beats, head on her voice | four tests | `reduceMotionLeavesOnlyBreathBlinksAndTheMouth` |
| weight shifts and sway | two tests | `reduceMotionLeavesOnlyBreathAndBlinks` |
| fidgets | nothing did; now `inCareSheDoesNotFidget` | with the sway |
| nods and her reaction | `listeningNodsAndTheReactionWaitOutCare` | with the sway |
| legs solved to the floor | not guarded: her feet stand in care too | `reduceMotionLeavesOnlyBreathAndBlinks` |

\* guarded twice: taking out either one alone changes nothing she does, both together fails the test.

**For `AmikaPhone/Live3D/Live3DStage.swift`, once one-look is on the lead's branch** (leg lengths; not edited here):
- line 111: `@ObservationIgnored private var director = MotionDirector(seed: UInt64.random(in: 1...UInt64.max), start: 0)`
- after line 168, `driver = Live3DPoseDriver(instance, facing: side)`: `if let driver { director.body = driver.body }`
- `reseed(_:)`, line 200, makes a new director: it must set `director.body` from the driver again.
