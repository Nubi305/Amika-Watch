# Task: her-tone (branch claude/v15-her-tone)

On his Intel Mac every live reply is stock Kokoro (`af_heart`, amika-brain `onnx_voice.py`) in one tone: voice.py's own
words, "The map is empty: Kokoro has one tone." The Bridge already tags each sentence with her emotion (`【tag】`,
openamika_live.py:886; 69 keys to 67 tags, amika_brain/emotion.py `VOICE_MAP`), but only OpenAmika's GPT-SoVITS uses
it; Kokoro and Genie (her own voice for lines made ahead, `genie_voice.py`, one `neutral1` reference, STUDIO.md:137)
ignore it. Kokoro on the Intel runner: RTF 0.74, first sentence 1.4 s alone (run 46971494324, F-mac-31).

## What to build

1. Kokoro with feeling: map the tags to a few prosody classes (happy, tender, calm, sad, worried, excited or what the
   tags support) and voice them: speed, and style-vector blending (Kokoro voices are style vectors; blends of stock
   voices are a known way to shift tone), plus pauses at sentence ends where a class wants them. Stock voices only.
2. Genie with feeling where her own voice runs: pick a per-class reference clip when the private folder on his Mac has
   one, `neutral1` otherwise. Her real clips never enter git, CI, tests or messages (D-32): test with made-up audio;
   on his Mac it is not measured.
3. Keep her first sound: no class may make the first segment slower to make.

## How it is checked (the judge)

- Measured on the Intel runner (intel-mac.yml step, yours): for 3+ classes, 10 made-up sentences each, the voice
  differs between classes beyond the spread within a class on at least two features (speech rate, F0 median or range
  with a free pitch tracker such as librosa's pyin, energy): effect size at least 0.8 between happy and sad and
  between calm and excited. First segment synthesis within 0.2 s of the stock voice's; RTF within 10%.
- One pair for the user to judge by ear: the same sentence, happy and sad, stock voice, as small audio files on your
  branch under docs/samples/her-tone/ (under 300 KB in all). The lead plays them to the user.
- amika-brain pytest (the map, the blend, the fallback to neutral); `check_all.sh`.

## Files you own

`amika-brain/amika_brain/voice.py`, `onnx_voice.py`, `genie_voice.py`, `emotion.py`'s voice side, their tests, the
voice step in intel-mac.yml, docs/VOICE.md. A thread-count change asked by first-word comes through the lead.

## Working rules

- Base: the lead branch `claude/epic-brown-wgr4lg`. Merge it into yours before you report and whenever the lead says it moved.
- Push with `[skip ci]`; never dispatch ci.yml (D-098, R-011): the lead's deciding run compiles and tests the Swift. Run
  `.github/scripts/check_all.sh` and push only on its own exit code 0 (R-003); `python3 .github/scripts/check_guards.py`
  catches the two Swift errors a Linux parse misses (F-ci-55, F-ci-64).
- Don't push while your own macOS or Intel run is in progress (R-010: a push cancels it). At most one run of yours in
  flight at a time.
- Free models only (R-001). Test data is made up: never the user's name, details, her likeness or her voice files (D-009, D-32).
- Every number you report carries its run id; what you didn't measure, say "not measured" (R-002). The user's 6-core
  Intel Mac and real devices are not measured unless the user runs it.
- Files outside "Files you own": ask the lead first (send_message to "@parent"). Report to the lead with send_message when
  the bars are met or you have used the moves a top expert would try: numbers, run ids, what is not measured, branch head.
