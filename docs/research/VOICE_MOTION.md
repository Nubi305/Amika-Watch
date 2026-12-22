# Her body and face follow what she is saying

Brief: `docs/briefs/voice-motion.md`. Measured on Linux only (4 CPU cores), on `tools/live3d/TestRig.vrm`'s skeleton,
with a stock Kokoro voice and made-up lines. On a phone, and by a person's blind A/B: not measured.

## 1. Without a model (in AmikaCore)

`VoiceProsody` reads loudness and pitch every 10 ms from her own audio. `VoicePerformance` turns those, Kokoro's
phoneme timings and the text's marks into one plan for a reply: which stresses get a hand stroke, a head dip or raised
brows, when she breathes and when she blinks. `MotionDirector` plays it. Every choice comes from a seeded stream, so two
replies differ and a test can repeat one. Without the audio the plan uses the timings alone.

A 60 s line, mean of 5 seeds:

| | Before | Timings only | Timings and audio |
|---|---|---|---|
| Hand strokes a minute | 91 | 28 | 30 |
| Stroke size, mean (variation) | 7.3 cm (0.15) | 15.4 cm (0.45) | 14.7 cm (0.49) |
| Strokes within 50 ms of a stress | 100% | 89% | 90% |
| Right-hand jerk, 95th percentile | 338 m/s³ | 59 m/s³ | 57 m/s³ |
| Head roll, standard deviation | 1.0° | 2.4° | 2.6° |
| Blinks a minute (bar 20–30) | 24.1 | 25.4 | 23.4 |
| Breaths a minute (bar 12–20) | 15.6 | 15.1 | 14.3 |
| Time with brows moving | 0% | 35% | 37% |
| Worst match with itself (bar 0.95) | 0.26 | 0.24 | 0.23 |

- On four shorter lines a stroke with no gesture playing lands within 50 ms of its stress 80–100% of the time. One that
  is fading out under a gesture (`openPalms`) peaks about 100 ms off.
- Blinks and breaths stay inside their bars on those lines, five seeds each.
- Foot slide (5.2 cm) and the widest mouth shape (0.59) did not change.
- A frame costs 3.7 µs (3.3 before), planning a 60 s reply 0.6 ms.
- VRM has no brow or cheek preset: brows go through a little `surprised`, cheeks through a little `happy`. A model whose
  `surprised` opens the mouth shows some of that. `MotionTrace.brow` and `.cheek` carry the clean values.
- A care episode eases it all out in 0.12 s and starts none of it. Reduce Motion: none of it.

Still to wire in the iPhone app: pass the audio (`plan.voiced(by:)`), and call `speak` about 0.5 s before the sound, so
that the breath comes first. Until then it runs as "timings only".

## 2. A small model of our own: the plan (nothing trained)

Input: 80 log-mel bands, loudness and pitch, 30 a second. Output: 13 joints (spine, chest, neck, head, shoulders, arms,
hands) as 6 numbers each. A transformer trained by flow matching, since plain regression averages gestures away; 8 steps
to sample. The mouth, blinks, legs and care rules stay as they are.

Timed here with random numbers in place of data, batches of 32 windows of 4.3 s:

| Parameters | Size, 16-bit | A training step | 50,000 steps | Making 4.3 s of motion |
|---|---|---|---|---|
| 1.9M | 3.7 MB | 192 ms | 2.7 h | 26 ms |
| 3.3M | 6.5 MB | 251 ms | 3.5 h | 35 ms |
| 4.9M | 9.7 MB | 373 ms | 5.2 h | 62 ms |
| 9.0M | 18.1 MB | 604 ms | 8.4 h | 80 ms |

- Start with 3.3M. 50,000 steps is an assumption, not a result; loading data is not counted. Checkpoints must be saved
  outside the container, which is reclaimed when idle.
- Data: audio with matching body motion whose license allows a trained model in a shipped app. None is chosen. How many
  hours are enough is not known; a first run on whatever is found answers it.
- It ships only if it beats section 1 on MOTION_SPEC and in a blind A/B.

## 3. LAM_Audio2Expression for her face: no

Tried privately, nothing of it is in the repository: the ONNX copy `chibifire/lam-a2e-onnx` at `77a4645` (Apache-2.0;
its training data is not disclosed). Raw network output on six made-up lines, 93 s of speech:

- Brows, blinks and eye squints are 0.00 on every line. Upstream adds blinks afterwards at random, and its offline
  settings add canned brow curves at random too. What the network moves is the mouth, and the cheeks a little (0.14 at
  most).
- The mouth is competent: with the jaw alone it opens on 75–100% of open vowels in three lines. Whether it looks better
  than ours was not measured; on a five-shape VRM mouth most of its 52 channels have nowhere to go.

| | Size | A second of speech, 1 thread / 2 threads | Extra memory at its peak | Mean change |
|---|---|---|---|---|
| 16-bit, as published | 202 MB | 240 / 160 ms | 720 MB | |
| 8-bit, convolutions left alone | 146 MB | 133 / 99 ms | 300 MB | 0.0006 |
| 8-bit, all of it | 101 MB | 227 / 139 ms | 274 MB | 0.006 |

Timed with another job on the same CPU, so the speeds are upper bounds. A phone and Core ML: not measured.

It does not earn 100–200 MB beside her mind and voice: section 1 already gives brows, blinks and cheeks that follow her
voice, for 31 KB of source and 3.7 µs a frame. Worth another look only if her model gets the 52 ARKit shapes and a
person prefers its mouth in a blind A/B.
