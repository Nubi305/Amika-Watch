# Task: listen-ahead (branch claude/v15-fast-mind)

Every Talk waits 1.8 s before anything starts: the Watch ends his turn after 1.5 s of quiet following speech
(`VoiceActivity.silenceToEnd`) plus a 0.3 s stop tail (`MicStop.tail`), in `AmikaCore/Sources/AmikaCore/VoiceCapture.swift`
(F-voice-07). Only then is the clip sent on, her ears run once on it, and her mind reads and writes. On the Intel runner
her first sound after that is about 5.3 s with reading ahead finished (run 47448429000), so after his last word she is
silent about 7 s, and the first 1.8 s of it only makes sure he has finished. A faster model is ruled out (D-263,
F-mind-02, F-mind-04), and the "during" slowdown was runner drift (F-mind-06).

## What to build

A speculative end of turn: her ears and mind start at a short pause, and she speaks only once the end is confirmed.

1. A provisional end at a short quiet (pick it by measurement, about 0.4 to 0.6 s) and the confirmed end as now (1.5 s
   plus the tail). Keep the confirmed rule unless item 5 earns a change.
2. At the provisional end the clip so far goes on with a turn id; then either "confirmed" or "he went on" follows. Find
   where the end is decided today (Watch `VoiceCapture`, the iPhone's speech end, the upload to `/audio/stream`) and put
   the provisional end where it costs the fewest hops.
3. The Bridge and her brain run her ears and mind on it at once, and hold her voice until it is confirmed. "He went on"
   drops the speculative turn without a trace: no memory written, no turn kept (the protect step), no follow-up marked,
   nothing in her history, no reading ahead left half done. Reuse what stops a Talk today (`/talk/stop`, the reading
   ahead's stop) rather than a new path.
4. When he goes on, his next provisional end carries the whole clip from his first word.
5. Only if the pause set below shows it never makes her speak over him: confirm sooner than 1.5 s when what he said is
   plainly finished.

## How it is checked (the judge)

- A pause set from made-up lines spoken by Kokoro in several voices, with room noise (never the user's voice or
  details): at least 100 finished Talks, and at least 100 with a pause of 0.4 to 1.4 s mid-thought ("I was thinking...
  maybe we could", "and, um, then"). Run it through the shipped `VoiceActivity` (swift test) and a Python replay of the
  turn path with her real ears.
- From his last word to her ears starting, finished Talks: median at most 0.7 s (now 1.8 s).
- On the pause set: 0 Talks where her voice would start before the confirmed end or while he is speaking again.
- A dropped speculative turn leaves nothing: tests at every layer (Watch or iPhone state, Bridge, brain memory, history).
- Intel runner (intel-mac.yml): her first sound measured from his last word, old and new in alternating blocks on one
  runner, compared only within a block (F-mind-06): at least 1.0 s sooner median in "before" and "none", "during" no
  worse; a Talk right after a dropped speculative turn no slower than one without. Add llama_log to the job so the
  tokens read after the cache are counted (F-mac-34's ~55 against your ~10-20 estimate).
- Wasted work: dropped speculative turns per 100 Talks of the pause set, and what they cost the CPU.
- AmikaCore `swift test`, Bridge pytest, amika-brain pytest and `check_all.sh`. The Watch and iPhone apps compile only in
  the lead's deciding run: keep the app-side change small, behind AmikaCore logic that the swift tests cover, and list
  each app file you changed. Every number with its run id. Not measured: a real Watch microphone, the user's devices
  and 6-core Mac.

## Files you own

`AmikaCore/Sources/AmikaCore/VoiceCapture.swift` and the Talk-end messages in AmikaCore, with their tests; the Watch and
iPhone code that sends his clip on (only the Talk upload in `PhoneModel.swift`: phone-amika works on iPhone screens and
UI tests, so ask the lead before any other part of it); `amika-watch-bridge/bridge/streaming.py` and the Bridge's Talk
route; `brain.py`'s turn entry and stop (not honesty, recall or day care); `amika-brain/tools/first_sound.py` and new
tools; the intel-mac.yml jobs you need; `docs/VOICE.md` and `docs/PERF.md`; their tests. Not `persona.py`, the eval
scoring, or any screen.
