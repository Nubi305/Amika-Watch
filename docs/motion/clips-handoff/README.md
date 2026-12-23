# Motion clips: item 4 nearly done

Branch `claude/v15-motion-clips`. Resumed by the lead 2026-12-23.

**State**
- Item 4's code is in: eight kinds of stroke picked by meaning and stressed word on voice-motion's own timing, Think with
  a way in and out, a small and a big laugh, the clasp, weight shifts with a soft knee and small steps.
- Motion tests (`Motion|Alive|Voice|DrawnSpeech`): 489 passed on exactly this Swift code. **Not run on it: the full gate,
  springcheck's own tests (FeetTests was changed), the bridge's.**
- The talking reply, this branch against candidate 3, video and numbers: `docs/reports/talk/`.
- CPU: 10.66 G instructions for 540,000 idle frames (callgrind, `--time-motion`, release). The bar, today's code as it was
  when the task began (`e26e2d1`), is 16.41 G: 35 % under it. Candidate 3 (`7b971b613`, no planted feet) is 12.09 G: 12 %
  under that too. Her motion is the same number for number (1.9 million values of the dumps, largest difference 0).
- `DrawnSpeechTests`: head roll step bound 0.35 -> 0.4, because the drawn figure's random draws changed (voice-motion's bar).

**Next three steps**
1. Done: CPU.
2. Done: the blind video. To make the sound again: `rec.py` (made-up text, stock Kokoro af_heart,
   onnx-community/Kokoro-82M-v1.0-ONNX at 1939ad2a8e416c0acfeecc08a694d14ef25f2231); `reply30.json` is its timings.
3. Done: the care and Reduce Motion guards bite (below). Left: the full gate, the report. Then item 5: the director
   plays clips.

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
- line 107: `@ObservationIgnored private var director = MotionDirector(seed: UInt64.random(in: 1...UInt64.max), start: 0)`
- after line 164, `driver = Live3DPoseDriver(instance, facing: side)`: `if let driver { director.body = driver.body }`
- `reseed(_:)`, line 196, makes a new director: it must set `director.body` from the driver again.
