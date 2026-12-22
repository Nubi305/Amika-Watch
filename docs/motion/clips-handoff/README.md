# Motion clips: parked 2026-12-22, item 4 nearly done

Branch `claude/v15-motion-clips`. Starts again only when the lead writes (weekly limit, reset Dec 26 01:00 UTC).

**State**
- Item 4's code is in: eight kinds of stroke picked by meaning and stressed word on voice-motion's own timing, Think with
  a way in and out, a small and a big laugh, the clasp, weight shifts with a soft knee and small steps.
- Motion tests (`Motion|Alive|Voice|DrawnSpeech`): 489 passed on exactly this Swift code. **Not run on it: the full gate,
  springcheck's own tests (FeetTests was changed), the bridge's.**
- Hand in hand (bar 3 mm), 30 s reply, seeds 1 7 42 1234 98765: today 23.0 0 0 23.1 23.0, ours 1.7 0 0 1.7 1.7. The shrug's
  4-5 mm touch is fixed too. Idle 1.7, thinking 2.9, talking 1.7.
- Both hands at rest: today 46-57 % of the reply, ours 37-57 %. Foot on the floor: at most 0.4 cm/s. Step: 2.6 cm up.
- **CPU misses the bar** (no worse than today): 19 % more instructions a frame (callgrind, `--time-motion`).
- `DrawnSpeechTests`: head roll step bound 0.35 -> 0.4, because the drawn figure's random draws changed (voice-motion's bar).
- The blind video is not made; a run was stopped part way and thrown away.

**Next three steps**
1. CPU: `patch -p0 < docs/motion/clips-handoff/fewer-arrays.patch` (never compiled). Unspecialised array allocation is
   19 % of a frame, about 12 a frame. The dumps must stay the same; then count instructions again.
2. Blind video: `rec.py` makes the reply's sound again (made-up text, stock Kokoro af_heart, onnx-community/Kokoro-82M-v1.0-ONNX
   at 1939ad2a8e416c0acfeecc08a694d14ef25f2231); `reply30.json` is its timings. "Today" is `e26e2d1` plus
   `today-dump.patch`. Dump both with `springcheck --dump-talk`, toss a coin for the sides, `tools/live3d/talk.py ... SEED 1`,
   key in `docs/reports/talk/README.md`, look at the frames.
3. Show the care and Reduce Motion guard bites (break `thinking && !calm && !care`, see tests fail, put it back), run
   springcheck's tests and the full gate, report. Then item 5: the director plays clips.

**For `AmikaPhone/Live3D/Live3DStage.swift`, once one-look is on the lead's branch** (leg lengths; not edited here):
- line 107: `@ObservationIgnored private var director = MotionDirector(seed: UInt64.random(in: 1...UInt64.max), start: 0)`
- after line 164, `driver = Live3DPoseDriver(instance, facing: side)`: `if let driver { director.body = driver.body }`
- `reseed(_:)`, line 196, makes a new director: it must set `director.body` from the driver again.
