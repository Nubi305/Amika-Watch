# Voice turns: end of turn by meaning, and barge-in (2026-12-19)

The brief is `docs/briefs/voice-turns.md`. Every number here was measured on Linux, in this repository's container (an
x86_64 CPU), with the listen-ahead pause set (`amika-brain/tools/pause_set.py`): 112 finished Talks and 112 Talks
with a pause mid-thought (0.4 to 1.4 s), spoken by four of Kokoro's stock voices with room noise. Every line is made
up. No real voice was used.

## How it is judged

```
python tools/pause_set.py make DIR       # the clips
python tools/pause_set.py turns DIR      # Smart Turn v3.2 (ONNX) at every pause the iPhone would ask at
(cd AmikaCore && PAUSE_SET_DIR=DIR swift test --filter PauseSetReplay)   # swift.json (today) and swift-turns.json
python tools/pause_set.py judge DIR --ear base.en                                       # before
python tools/pause_set.py judge DIR --replay swift-turns.json --ahead-bar 0.744 --cut-bar 5 --ear base.en   # after
```

In the replay by meaning:
- The Watch's own end is the 2 s cap (`TurnEnd.silenceCap`).
- The iPhone reads each 0.2 s chunk once it is whole. At each pause of 0.2 s it asks Smart Turn once, and gets the
  answer after the model's measured time on Linux for that call.
- On a yes, the iPhone tells the Watch to stop, and the Watch stops after its 0.3 s tail. Her ears start at the yes
  (`SpeculativeTurn.turnEnded`) or at listen-ahead's 0.5 s guess, whichever comes first.
- The WatchConnectivity hop counts as 0, because it is not measured.

## Before and after

| Measure | Bar | Before (1.5 s of quiet) | After (P(done) > 0.982, cap 2 s) |
|---|---|---|---|
| Cuts inside a pause | 5 or fewer | 25 | **4** |
| His last word to her ears, finished Talks, median | 0.744 s or less | 0.544 s | **0.477 s** |
| ... worst | | 0.687 s | 0.687 s |
| Her voice early or over him | 0 | 0 | **0** |
| His last word to the confirmed end (when her voice may start), median | none | 1.836 s | 2.272 s |
| Finished Talks confirmed from a provisional start | | 112 of 112 | 111 of 112 |
| Provisional starts per 100 Talks | | 138.8 | 148.7 |
| Dropped (he went on) per 100 Talks | | 49.1 | 49.1 |
| Her ears on dropped clips, seconds per 100 Talks (base.en) | | 44.01 | 29.43 |
| Same words from the provisional clip as the whole clip | | 195 of 201 | 217 of 223 |

**The cost.** Her voice starts later at the median: 2.272 s against 1.836 s. Only 50 of the 112 finished Talks get a
yes above 0.982. Those end about 0.6 s after the last word. The rest wait for the 2 s cap. The bars hold, but the
median wait for her voice is 0.44 s longer than today's.

## Smart Turn's threshold

pipecat's default is 0.5. At 0.5, 42 Talks are cut. Kokoro speaks each half of a mid-thought Talk as a whole
sentence, so an audio-only model often hears "I was thinking..." as finished.

The threshold was chosen on two voices (am_michael, am_adam): the lowest one that cuts at most 2 of their 112 Talks.
It was then judged on the other two voices (bm_george, bf_emma), which were held out.

| P(done) above | Tuning voices: cuts, early, ears, voice | Held out: cuts, early, ears, voice | All 224: cuts, early, ears, voice |
|---|---|---|---|
| 0.5 | 21, 0, 0.306, 0.607 | 21, 1, 0.299, 0.599 | 42, 1, 0.303, 0.603 |
| 0.9 | 9, 0, 0.317, 0.617 | 15, 0, 0.307, 0.607 | 24, 0, 0.311, 0.611 |
| 0.97 | 3, 0, 0.339, 0.639 | 5, 0, 0.369, 0.669 | 8, 0, 0.354, 0.655 |
| 0.98 | 3, 0, 0.366, 0.666 | 2, 0, 0.494, 2.311 | 5, 0, 0.421, 0.728 |
| **0.982** | **2, 0, 0.419, 0.728** | **2, 0, 0.500, 2.316** | **4, 0, 0.477, 2.272** |
| 0.99 | 0, 0, 0.540, 2.329 | 0, 0, 0.556, 2.343 | 0, 0, 0.544, 2.335 |

Ears and voice are medians in seconds from the last word, over finished Talks.

The threshold is not robust across voices. The finished Talks' answers sit just below and just above 0.98, and where
they fall depends on the voice. At 0.98 the whole set has a voice median of 0.728 s, but the held-out voices have
2.311 s. 0.98 was not picked, because only the whole set (the judge) favours it.

## Smart Turn's time per call

The model is `pipecat-ai/smart-turn-v3@f766f81d`, file `smart-turn-v3.2-cpu.onnx` (int8, 8,679,182 bytes, SHA-256
pinned). It ran through ONNX Runtime 1.23.2 on one thread, with the features in NumPy.

| Calls | Median | p90 |
|---|---|---|
| 360 | 0.048 s | 0.063 s |

The NumPy features match transformers 4.57.1's WhisperFeatureExtractor to 1.3e-6. AmikaCore's `SmartTurnFeatures`
(Swift) matches the NumPy features to 2e-3 on a made-up signal. The phone's time is not measured.

## Barge-in

AmikaCore `BargeIn` implements speech-core's rules:
- confirm after 1.0 s of continuous speech;
- resume her if they stop within 0.4 s of the confirmation;
- a 0.3 s guard after she stops playing;
- reset to Idle on an empty transcript.

Each edge has a test (`BargeInTests`, 18 tests on a made-up clock).

The iPhone's barge-in listener uses it on the existing interrupt event (`talk_interrupted`). WatchConnectivity has no
pause or resume message for her voice on the Watch yet, so on the iPhone a confirmed barge-in waits the 0.4 s and
then stops her. A recovery stops nothing.

## Not measured

- A real Watch microphone, and the WatchConnectivity hop between the Watch and the iPhone, in both directions.
- Smart Turn on the iPhone. Hugging Face has no Core ML build, so the phone-ship entry `smart_turn` is pending and
  the app keeps today's 1.5 s end until one is filled in.
- The user's own devices, and real human pauses. The pause set's pauses are made, and its halves are spoken as whole
  sentences.
- Echo (item 3): the simulator test of Apple's voice processing was not run, and LocalVQE was not evaluated.

## Against the take sheets (docs/research/TAKE_SHEETS_2026-12.md, merged after the build)

- Take 1 (Smart Turn): the same window (last 8 s, zero-padded at the front), one call per pause, never while she speaks, a 2.0 s cap from the pause start. Two differences, both measured on Linux here. (1) The threshold is 0.982, not the take's 0.5. At 0.5 the pause set gives 42 cuts and 1 early start, because Kokoro reads each half of a mid-thought Talk as a whole sentence. (2) We ask at 0.2 s quiet rather than at the 0.5 s listen-ahead guess; the brief asks for 0.2 s. A NaN answer fails `p > doneAbove`, so the turn holds until the cap (the take's edge case 6).
- The take names a Core ML conversion with the front end inside the graph (aufklarer/Smart-Turn-v3.2-CoreML: audio [1,128000] in, 16.8 MB, iOS 17+). REUSE.md asks for our own conversion, and coremltools needs a Mac, so the `smart_turn` manifest entry stays pending and the app keeps the 1.5 s end. The Swift mel front end (SmartTurnFeatures, matching NumPy) is there for a graph that takes [1,80,800]; a graph that takes raw audio would not need it. Neither is measured on an iPhone.
- Take 2 (barge-in): BargeIn builds the real pause-then-resume the take recommends, since speech-core's recovery event cannot fire with its own defaults. The Watch has no pause or resume WC message yet, so only the interrupt reaches her voice today.
- Echo (take on LocalVQE): not built. The take says to measure false barge-in stops first; that measurement needs a simulator or device run and is not done.
