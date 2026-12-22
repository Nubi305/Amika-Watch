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

Still to wire in the iPhone app (section 4 has the API): pass the audio (`plan.voiced(by:)`), and call `speak` about 0.5 s before the sound, so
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
- **Closed, 2026-12-22: no model is trained.** It needs speech with matching body motion that is free to use in a
  shipped app and clean in its rights, and motion-audit found none. BEAT2 has open questions on its body
  model and on its performers' consent. (motion-audit's finding, passed on by the lead; not checked again here.)
- Were such data found, it would ship only if it beats section 1 on MOTION_SPEC and in a blind A/B.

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

## 4. Her drawn figure

What the person sees today is her drawing, not a 3D model. `DrawnSpeech` turns the same plan (stresses, phrases,
pauses, her voice's measure) into what a drawing can do, and `AliveDirector` plays it:

- her head dips on the strongest stress of a phrase, now deep, now light; at times one other stress has a small dip;
  about 3 phrases in 10 have none (never the one with the line's strongest stress). She is held a little differently each
  phrase, and leans in once, on the strongest stress with no clip around it (a clip is drawn upright);
- her brows lift where the pack draws `raised` brows, up or down within a few frames (half-way two pairs would show); her
  eyes widen on good news where it draws `surprised` eyes (at a question's end too, in a pack with no raised brows);
- the next blink moves to a pause, and the time it came early is added to the wait after it; she breathes in before the voice when told in time, and at pauses 3 s apart or more;
- a talking clip starts so that its stroke frame (`stroke_frame` in the manifest, else the middle frame) falls on a
  stressed word. She rests 2.2 to 4.2 s or longer between clips, never makes the same move twice running, and has none
  in a reply under 4 s. Sentences said within 1.5 s of each other count as one reply.

`LineMeaning` reads each sentence by simple English word rules and leans the choice. A clip the pack lacks is left out.

| Sentence | Leans to |
|---|---|
| Question | `chin`, `talk_left_lifts` |
| List | `talk_right_presses` |
| Good news | `laugh`, `talk_both_hands` |
| "I don't know" | `shrug` |
| Soft ("take your time") | no clip over that sentence |
| Sad, or her mind's sad tag | no clip, lean or brow in the whole line |

Eight lines in the stock voice (117 s), four seeds, a made-up figure with four clips, 60 frames a second. A dip is a low
point of her head at least 0.2 hundredths of the face's width deep; it is on a stress when within 50 ms of one.

| | Today | A dip on every stress | A few dips (now) |
|---|---|---|---|
| Dips a minute | 20 | 68 | 24 |
| Stresses that have a dip | 9 of 720 (1%) | 497 of 720 (69%) | 177 of 720 (25%) |
| Dips that are on a stress | 9 of 159 | 497 of 528 | 177 of 189 |
| Most stresses in a row with a dip | 1 | 12 | 3 |
| Phrases with no dip | 173 of 240 | 6 of 240 | 68 of 240 |
| Depth: lightest tenth, middle, deepest tenth | 0.21, 0.58, 0.63 | 0.34, 0.65, 1.20 | 0.41, 0.89, 1.41 |
| Talking clips a minute | 0 | 9.6 | 9.6 |
| Clip's stroke from its stressed word | - | under one frame (17 ms) | the same |
| From one clip's start to the next | - | 4.2 to 11.3 s, middle 6.0 s | the same |
| Time with brows up | 0% | 25% | 25% |

94% on a stress is what "a dip on every stress" was built to score, and it says nothing about too many. The few-dips
version is what the code does; motion-audit judges the versions by eye (`docs/reports/voice-motion/`).

Blinks a minute (bar 20–30), three lines (97 s) with 40 seeds each: 25.0 to 27.2 today, 25.2 to 25.9 now, 26.9 to 27.2
before the wait was corrected. The 30.0 reported before came from four seeds, too few for a rate.

- The sad line and the two under 3 s had no clip in any seed.
- Measuring a 22.6 s reply's audio took 37 ms on Linux, planning it 0.9 ms (one run each). On a phone: not measured.
- In a care turn she moves exactly as without the line. Reduce Motion, Low Power and Always On get none of it.
- How it looks with her own art, on a phone, or to a person: not measured. No clip in the repository's test packs is a
  talking one; the names above come from the pose sheets (`docs/reports/pose-sheets` on `claude/v15-motion-clips`).

### With the seven clips of an older pack

A pack made before the talking clips has these seven or none. Her head, brows, breath, blinks and lean follow her words
without them (`aPackWithNoTalkingClipStillFollowsHerWords`); version `D` in `docs/reports/voice-motion/` shows it.

| Clip | While she talks | Why |
|---|---|---|
| `shrug` | yes, on a stressed word of "I don't know" | its move is the words |
| `chin` | yes, on a stressed word of a question | she is asking and waiting |
| `wave` | yes, as she greets, from the cue only | it goes with "hey" |
| `chest` | yes, for thanks or a touch, from the cue only | it answers the person |
| `hair` | only when quiet | a way to stand, no word in it |
| `hips` | only when quiet | the same |
| `clasped` | only when quiet | the same |

A cue for one of the last three waits up to 12 s for her line to end, else it is dropped. In a talk with her, a cue does
not bring back the move she made last within 60 s (a touch still does).

Forty seeds each, stand-in clip lengths, the system voice's timing, 3 s of thinking before each reply:

| | Clips begun as she talks | Which, in order | Same twice running |
|---|---|---|---|
| One long reply (`talk60`, 66 s in the stock voice) | none | `chin` while she thinks, then head and brows alone | 0 |
| Three replies: a week with an "I don't know" and a question, a tease, thanks | 4.7 a minute | `chin`, `shrug`, `chin`, `hair` or `hips`, `shrug` | 0 |
| Three short replies that each ask back | none | `chin` while she thinks, once | 0 |

So nothing repeats, and a long plain reply has no hands at all until a pack has talking clips.

### Timing with the audio

`SpokenLine` is made once, when a sentence's audio is ready; it measures the whole audio, so off the main thread.
`line.starting(at:)` gives the plan for `AliveDirector.speak(_:at:)`. She wants `SpokenLine.headStart` (0.5 s) before
the voice for the breath and an early first move, but the audio must never wait for her: told as it starts, she only
skips the breath. A sentence waiting behind another has the head start for free. `voiceStarted(at:)` moves what is
still to come when the audio starts at another time than told; `hush(at:)` ends it when she is cut off.
`AliveDirector` also needs the pack's `clipTimings` and `speechFace`, or she plays no talking clip and lifts no brow.
