# Brief: voice-turns (she knows when they're done talking, and they can cut in)

Branch `claude/v15-voice-turns`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

Talking to her should feel like a conversation:
- **She cuts them off.** The Watch's fixed 1.5 s end cuts 25 of the pause set's Talks inside a 1.2 or 1.4 s pause
  (F-voice-13). A cut-off request becomes a wrong errand.
- **They can't cut her off.** There is no barge-in.

Research: `docs/research/REPO_SWEEP_2026-12.md` idea #6, and `docs/research/TAKE_SHEETS_2026-12.md`, "next wave:
voice", once it lands:
- Smart Turn v3.2 (BSD-2-Clause)
- speech-core (Apache-2.0)
- LocalVQE (Apache-2.0)

Ideas and free models only (R-001, R-017).

## Rules

- **The crisis screen always reads the raw mic.** LocalVQE warns it may attenuate screaming or crying.
- **D-009:** made-up audio only, from Kokoro stock voices as in the pause set. No real voice, ever (D-32).
- R-024: fixed clock. R-97200: bounded waits. Every timer runs from an injected clock.

## The judge

`amika-brain/tools/pause_set.py`: 112 finished and 112 mid-thought Talks, pauses 0.4 to 1.4 s, 4 voices, room noise.

| Measure | Today | Bar |
|---|---|---|
| Cuts inside a pause | 25 of 224 | 5 or fewer |
| Median from the last word to her ears, finished Talks | 0.544 s | no more than 0.744 s (+0.2 s) |
| Early starts, or starts over them | 0 | still 0 |

Report every number on Linux.

## What to build

1. **End of turn by meaning:**
   - On each pause of at least 0.2 s, run Smart Turn v3.2 (the ONNX build on Linux for the judge; Core ML in the
     app). End the turn only when it says they're done, or after a silence cap of about 2 s.
   - Never run it while she speaks.
   - Measure the model's time per call on Linux. The phone's time is not measured.
   - The model downloads through phone-ship's path, with its size counted.
2. **Barge-in** on the existing interrupt event:
   - confirm after 1.0 s of continuous speech;
   - resume her if they stop within 0.4 s;
   - a 0.3 s guard after she stops playing;
   - reset to Idle on an empty transcript.

   Write it as a state machine in AmikaCore, with tests for every edge.
3. **Echo:**
   - First try Apple's voice processing, with her playback moved into the same AVAudioEngine. That costs nothing.
   - Only if it fails on the simulator test, evaluate LocalVQE (about 3 MB), with the exact rendered samples as the
     reference.
   - The crisis screen keeps the raw mic either way.

## Report

Your final message gives the judge's table before and after, the shas, the Compile run ids and what is not
measured. The commit subject is the step plus the gate exit (R-28900).
