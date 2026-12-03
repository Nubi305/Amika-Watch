# Task: own-voice (branch claude/v15-own-voice)

On his Intel Mac every hour with a digest is spoken by Kokoro's stock voice, or by the system voice when the 8 s cap
is missed, and the clip is labelled 'amika' whatever made it (audit of 2026-12-03; tests/test_hourly_voice.py never
checks the label against the engine). D-69 says her own voice (Genie, her GPT-SoVITS model on ONNX, CPU) is for lines
made ahead of time, and the hourly clip is made about 15 minutes ahead, so it can be hers.

## What to build

1. Lines made ahead of time are spoken in her own voice on Intel: hourly clips (time and digest), greetings, the
   wind-down, presence clips if their source has none. Render them early enough for Genie's speed (D-69 measured it
   1.5 to 3.8 times slower than real time on the runner), keep Kokoro as the fallback only when hers cannot finish.
2. Every clip carries the truth about its voice: `amika` only when her own voice made it, `stock` for Kokoro, `system`
   for the device voice, through the Bridge, the iPhone and the Watch, and the Lab shows it.
3. Lite and the iPhone's own mind: when her own clip cannot be had, say which voice played, never pretend.

## How it is checked (the judge)

- Bridge pytest: on tier b-lite with a fake Kokoro and a fake Genie worker, POST /hourly/clip for a two-name line
  returns Genie audio labelled `amika`; with Kokoro only it is labelled `stock`; a Genie timeout falls back in time.
- On the Intel runner: render times of a typical hourly line in Genie and Kokoro and how far ahead it must start
  (with a stand-in voice model, never her real voice files in CI or git: D-32). Not measured on his Mac.
- AmikaCore tests for the label through the wire; check_all.sh before every push; a macOS CI run if app code changes.

## Files you own

amika-watch-bridge hourly and premade-line code, amika-brain/amika_brain/genie_voice.py and voice.py scheduling, the
voice label in AmikaCore and the Lab. Her real voice files never enter git, CI or a brief (D-32).
