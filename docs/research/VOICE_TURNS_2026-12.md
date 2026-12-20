# Voice turns: end of turn by meaning, and barge-in (2026-12-19)

The brief is `docs/briefs/voice-turns.md`. Every number here was measured on Linux, in this repository's container (an
x86_64 CPU), with the listen-ahead pause set (`amika-brain/tools/pause_set.py`): 112 finished Talks and 112 Talks
with a pause mid-thought (0.4 to 1.4 s), spoken by four of Kokoro's stock voices with room noise. Every line is made
up. No real voice was used.

**Restated after review-53 (read this first).** The "cuts 25 → 4" below came from the 2 s cap, not from Smart Turn:
the cap alone (`PAUSE_SET_DONE_ABOVE=1.01`, the judge never says yes) gives 0 cuts on the main set, with the same ears
and her voice about 0.5 s later. Smart Turn's 0.982 sits within 0.008 of the most the model ever answered (P 0.9897
over 428 calls, the reviewer's count), so small changes move it: ONNX Runtime 1.32 against 1.23 alone moves the cuts
from 4 to 2 (the reviewer's run; this container has 1.23.2). Step 3's "3 cuts" at 0.98 included a finished Talk cut
mid-sentence (fin-08-bm_george). Smart Turn is not on any device (`isReady` is false) and stays off until it is
recalibrated on its exact Core ML build and passes the held-out check. What ships for turns now is option (c) below:
1.5 s, or 2.0 s when the words heard so far end mid-thought. The Watch keeps 1.5 s unless the iPhone says, for that
turn, that it judges.

## How it is judged

```
python tools/pause_set.py make DIR       # the clips
python tools/pause_set.py turns DIR      # Smart Turn v3.2 (ONNX) at every pause the iPhone would ask at
(cd AmikaCore && PAUSE_SET_DIR=DIR swift test --filter PauseSetReplay)   # swift.json (today) and swift-turns.json
python tools/pause_set.py judge DIR --ear base.en                                       # before
python tools/pause_set.py judge DIR --replay swift-turns.json --ahead-bar 0.744 --cut-bar 5 --ear base.en   # after
```

In the replay by meaning:
- The Watch's own end is the 2 s cap (`TurnEnd.silenceCap`). Since review-53 the app does this only after the iPhone
  sends `turn_judged` for that turn; otherwise the Watch keeps 1.5 s.
- The iPhone reads each 0.2 s chunk once it is whole. At each pause of 0.2 s it asks Smart Turn once, and gets the
  answer after the model's measured time on Linux for that call.
- On a yes, the iPhone tells the Watch to stop, and the Watch stops after its 0.3 s tail. Her ears start at the yes
  (`SpeculativeTurn.turnEnded`) or at listen-ahead's 0.5 s guess, whichever comes first.
- The WatchConnectivity hop counts as 0, because it is not measured.

## Before and after

| Measure | Bar | Before (1.5 s of quiet) | After (P(done) > 0.982, cap 2 s) |
|---|---|---|---|
| Cuts inside a pause | 5 or fewer | 25 | **4** |
| Their last word to her ears, finished Talks, median | 0.744 s or less | 0.544 s | **0.477 s** |
| ... worst | | 0.687 s | 0.687 s |
| Her voice early or over them | 0 | 0 | **0** |
| Their last word to the confirmed end (when her voice may start), median | none | 1.836 s | 2.272 s |
| Finished Talks confirmed from a provisional start | | 112 of 112 | 111 of 112 |
| Provisional starts per 100 Talks | | 138.8 | 148.7 |
| Dropped (they went on) per 100 Talks | | 49.1 | 49.1 |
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

## Step 3: two-threshold voice (take 3), on Linux

What changed: on the iPhone, a judged Watch turn now hears voice with Silero, where before it used one peak threshold.
The model is the Watch's own 32 ms Core ML conversion of silero-vad 6.3, now compiled into the iPhone app too
(1.3 MB). Silero's probability for each 32 ms window goes through AmikaCore `SpeechHysteresis`, which uses
speech-core's Silero preset:
- speech starts at a probability of 0.5 or more, and needs 0.25 s to confirm;
- a pause opens below 0.35;
- inside a pause, the turn's end is TurnEnd's (the judge or the 2 s cap).

Values between the two thresholds keep the current state. A click never starts speech, and a soft trailing word does
not open a pause. The Watch keeps the peak rule, with its 2 s cap. Without Smart Turn the iPhone also keeps the peak
rule, because Silero hears speech end later, about 60 ms after the peak rule does (median over the 112 finished
Talks), so a turn without the judge would end later.

Because of that lag, Smart Turn is asked sooner: after 0.15 s of quiet rather than 0.2 s. Both the ask pause and the
threshold were chosen on am_michael and am_adam only: the shortest ask, then the lowest threshold, with at most 2
cuts and no early start on those two voices. That gave 0.15 s and P > 0.98 (`PhoneSpeechEnd.listeningAsksAfter`,
`listeningDoneAbove`).

Sweep on all 224 Talks: cuts, early starts, median from the last word to her ears, median to her voice. The ears
here are the timing only; the model times are those of the sweep's run.

| ask after | P > | cuts | early | ears | voice |
|---|---|---|---|---|---|
| 0.2 s | 0.982 | 5 | 0 | 0.479 s | 0.815 s |
| 0.2 s | 0.985 | 2 | 0 | 0.492 s | 2.294 s |
| 0.15 s | 0.97 | 9 | 0 | 0.376 s | 0.675 s |
| **0.15 s** | **0.98** | **2** | **0** | **0.417 s** | **0.722 s** |
| 0.15 s | 0.985 | 1 | 0 | 0.494 s | 2.311 s |
| 0.1 s | 0.98 | 3 | 1 | 0.455 s | 2.248 s |

On the held-out voices only (bm_george, bf_emma):

| | cuts | early | ears | voice |
|---|---|---|---|---|
| Peak rule, ask 0.2 s, P > 0.982 | 2 | 0 | 0.500 s | 2.316 s |
| Two thresholds, ask 0.15 s, P > 0.98 | 1 | 0 | 0.491 s | 2.306 s |

The run of record is `pause_set.py listen`, the Swift replay and `judge --replay swift-listen.json --ear base.en`,
with fresh model times. Its bars are no worse than the peak rule's: 4 or fewer cuts, ears within 0.477 s, 0 early.

| Measure | Peak rule, by meaning (e420b74) | Two thresholds |
|---|---|---|
| Cuts inside a pause | 4 | **3** |
| Last word to her ears, median | 0.477 s | **0.433 s** |
| Early starts | 0 | **0** |
| Last word to her voice (confirmed end), median | 2.272 s | **0.737 s** |
| Finished Talks confirmed from a provisional start | 111 of 112 | 111 of 112 |
| Starts per 100 Talks | 148.7 | 149.1 |
| Drops per 100 Talks | 49.1 | 49.6 |
| Same words, provisional clip vs whole clip | 217 of 223 | 217 of 223 |

Smart Turn was asked 366 times, median 0.049 s per call. Silero takes a median of 0.16 ms per 32 ms window (ONNX,
one thread, Linux). From run to run the cuts move by one and the ears by about 0.02 s (2 and 0.417 s in the sweep,
3 and 0.433 s here), because the measured model times move the answers' arrival.

Not measured:
- Silero's Core ML speed and answers on an iPhone; the ONNX build was not compared with the Core ML conversion;
- real voices, a real Watch mic, and the WatchConnectivity hop.

The voice median falls from 2.27 s to 0.74 s mostly because more finished Talks are ended by meaning.

## Step 4: empty words listen again, quietly

The iPhone (Amika Lite's `LiteListener`) and the Bridge (`/talk/audio`, `/talk/stream`) answer a turn whose words
came back empty with error `stt_empty` and the "I didn't catch that" line. Before, the Watch showed that line as her
reply and the iPhone booked it in Chat, so a Voice Chat stopped on a breath or a cough. Now (AmikaCore `EmptyWords`):

| Where | Voice Chat open | Tap, hold, or a Voice Chat already ended |
|---|---|---|
| Watch | no line, no voice, no transcript entry; the reply is cancelled and confirmed, then `heardNothing`: the mic opens again with no haptic | the line shows, as before |
| Watch, the second empty listen in a row | Voice Chat ends with the one line it already had ("Voice Chat ended - I didn't hear anything") | - |
| iPhone, a Watch turn | no Chat line, not said on the iPhone | same: the Watch decides |
| iPhone, its own turn | the line shows, as before | the line shows, as before |

An empty listen the Watch's own VAD finds and an empty transcript from the iPhone count together: speech heard in
between (`silenceDetected`) resets the count. Tests: `EmptyWordsTests` (5) in AmikaCore, with the existing
`TalkFlowEmptyListenTests`. Not measured: on a Watch; the Compile builds the Watch and iPhone apps with it.

## Step 5: echo, measured first (take 5)

**Where her voice plays when barge-in listens.** `BargeInListener` (AmikaPhone/Services/LiteVoice.swift) runs only
while a reply's voice goes to the Watch: the iPhone's mic listens, the Watch's speaker plays. When the iPhone says the
reply itself (the Watch on its charger, D-57), no barge-in listens. Apple's voice processing
(`setVoiceProcessingEnabled(true)`, already on in `VadMic`) cancels what the iPhone's own audio unit plays; it has
no reference for a sound from another device. Moving her playback into the same AVAudioEngine would only help when
the iPhone plays her, and that case has no barge-in today. Playing the reply on the iPhone too, as a reference, would
mean she speaks from both devices. So **Apple's path fails for this case by construction**. It was not measured: voice
processing does not run on Linux, and whether it runs in an offline render was not checked.

**The echo set** (amika-brain/tools/echo_set.py), made up throughout (D-009, D-32):
- her six replies in Kokoro's stock voice af_heart; four interruptions in four other stock voices (am_michael,
  bf_emma, am_adam, bm_george), 1.5 s after her voice starts, at a 9000 peak;
- a made-up Watch-speaker-to-iPhone-mic path: 300 Hz to 6 kHz, a room tail decaying 60 dB in 0.3 s, a delay of 0.08,
  0.25 or 0.6 s (the WatchConnectivity hop is not measured), an echo peak of 1500, 5000 or 12000 (far, near, beside
  the speaker), and room noise at 300;
- 54 clips of her voice alone and 54 with an interruption over it.

Every clip runs through the shipped decision: AmikaCore `SpeechHysteresis` with Silero's preset over Silero VAD 6.3's
32 ms windows, read every 0.256 s as `BargeInListener` reads its 4096-sample chunks, then `BargeInGate` and `BargeIn`
(`EchoSetReplayTests`, `ECHO_SET_DIR`). The versions:
- **raw**: the mic as it is;
- **dry**: the same mic with no echo at all (the bar);
- **lvqe-200K** and **lvqe-2.7K**: the raw mic after LocalVQE v1.4's echo-only models, given the reply the iPhone sent
  as their reference. LocalVQE is Apache-2.0, cf5bac96, run here as its own command-line tool.

| version | her voice alone: false stops | by echo level 1500/5000/12000 | interruptions caught | stopped before they spoke | their first word to the stop, median |
|---|---|---|---|---|---|
| raw | 48 of 54 | 14/17/17 | 44 of 54 | 0 | 1.528 s |
| dry (no echo) | 0 of 54 | 0/0/0 | 27 of 54 | 0 | 2.296 s |
| lvqe-200K | 0 of 54 | 0/0/0 | 30 of 54 | 0 | 2.296 s |
| lvqe-2.7K | 4 of 54 | 0/2/2 | 36 of 54 | 0 | 2.168 s |

How to read it:
- **Without echo cancellation**, her own voice stops her in 48 of 54 replies (16 at each delay). Even the far level,
  1500, stops her in 14 of 18. The raw "caught" column is inflated: her echo carries the confirm on through their
  words.
- **With LocalVQE's 200K model**, the false stops fall to 0 of 54, the no-echo bar, and it catches 30 interruptions,
  3 more than the bar. The 2.7K model leaves 4 false stops; its extra catches come from echo left behind, not from
  their words.
- **The misses are not echo.** Even with no echo at all, the two interruptions with comma pauses ("Wait, hang on a
  second, ..."; "Hold on, hold on, ...") are caught 0 of 27. Each pause ends the speech flag, and that resets BargeIn's
  1.0 s of continuous speech. The two without pauses are caught 27 of 27. That is a matter for BargeIn's confirm, not
  for echo; it is reported, not changed here.
- **Speed:** LocalVQE took about 3.5 s for a 7.9 s clip on this Linux container, model load included, with 4 threads.
  Not measured on an iPhone.

**Decision.** Apple's path cannot see the Watch's speaker, so LocalVQE's 200K echo-only model is the one that reaches
the bar, on made-up audio. It is not built into the app here: a GGML build for iOS, the reply's timing against the
mic (the hop's delay), and its cost on the phone are all unmeasured. The **crisis screen keeps the raw mic**: echo
cancellation would feed only the barge-in decision. LocalVQE's README warns that it may soften screaming or crying,
so it stays out of every crisis path.

Not measured: a real room, a real Watch speaker, the real WatchConnectivity delay, Apple's voice processing on a
device, FluidAudio's 256 ms Silero model (Silero 6.3's 32 ms windows plus hysteresis stand in for it), and LocalVQE on
an iPhone.

## Review 53: the four ends compared, on the main set and a held-out set

Held-out set: `python tools/pause_set.py make DIR --held-out`. 96 Talks written fresh for this (24 finished lines and
24 mid-thought pairs, each in 2 voices): 48 finished and 48 with a pause mid-thought of 0.3 to 1.6 s. The voices are
8 Kokoro voices that are not in the main set: am_puck, bf_isabella, am_eric, af_kore, bm_lewis, bf_alice, am_liam,
bm_daniel. Every line is made up. The words at each pause, for (c): `python tools/pause_set.py heard DIR --ear base.en`
(faster-whisper base.en on the clip up to the pause's 0.5 s guess). Replays: `PAUSE_SET_END=1.5|2.0|words swift test
--filter PauseSetReplay` for (a) to (c), and `PAUSE_SET_DONE_ABOVE=p` on the judged replay for (d).

"Voice" is the median from the last word to when her voice may start, over finished Talks. Today it is 1.836 s (main)
and 1.831 s (held-out). The rule (the lead's): fewest cuts on held-out, no finished Talk cut mid-sentence, and voice no
more than 0.2 s over today's.

| End | Main: cuts / finished cut / voice | Held-out: cuts / finished cut / voice | Rule |
|---|---|---|---|
| (a) 1.5 s fixed (today) | 25 / 0 / 1.836 s | 14 / 0 / 1.831 s | holds, most cuts |
| (b) 2.0 s fixed | 0 / 0 / 2.335 s | 1 / 0 / 2.330 s | fails: +0.50 s |
| **(c) 1.5 s, or 2.0 s when the words end mid-thought** | **11 / 0 / 1.836 s** | **6 / 0 / 1.832 s** | **holds** |
| (d) Smart Turn, P > 0.95 | 12 / 4 / 0.669 s | 8 / 1 / 0.675 s | fails: finished cut |
| (d) P > 0.97 | 9 / 1 / 0.685 s | 5 / 1 / 0.710 s | fails: finished cut |
| (d) P > 0.98 | 2 / 1 / 0.737 s | 4 / 1 / 0.714 s | fails: finished cut |
| (d) P > 0.985 | 1 / 0 / 2.311 s | 2 / 1 / 2.256 s | fails: finished cut, +0.43 s |
| (d) P > 0.99 | 0 / 0 / 2.335 s | 1 / 0 / 2.329 s | fails: +0.50 s |

(d) fails at every threshold. Where it is fast it cuts a finished Talk; where it cuts none it is the 2 s cap. So (c)
is chosen. The (d) runs use Smart Turn through ONNX Runtime 1.23.2 on Linux, not its Core ML build.

(c) says a pause is mid-thought when the words so far end in a comma, dash or "...", end in a word that cannot end a
thought (and, so, but, um, the, a, to, of, ...), or have no verb yet (`AmikaCore ThoughtEnd`). Its 6 held-out cuts
and 11 main cuts are all pauses of 1.2 to 1.6 s after words that read as finished, such as "I went to the shop." then
"And then I saw her." No finished Talk reads as mid-thought, so (c) never makes a finished Talk wait longer, and the
voice median does not move.

How (c) runs in the apps:
- The iPhone (no Smart Turn: today on every device) keeps the Watch's audio for the turn. At each pause of 0.5 s it
  transcribes it on the device (`AnalyzerSpeech`, iOS 26), with a limit of 0.8 s (`ThoughtEnd.hearWithin`).
- If the words end mid-thought, the iPhone sends `pause_held`, and the Watch waits 2.0 s for that pause only. Voice
  again ends the hold.
- An answer that comes late, or after the pause is over, holds nothing, and the end stays at 1.5 s.
- The Watch's own default is 1.5 s. It waits 2.0 s on every pause only after the iPhone sends `turn_judged` for that
  turn, which happens only when Smart Turn is ready.

On Linux, base.en took a median of 1.061 s to transcribe up to the pause on the main set (CPU shared with other runs)
and 0.536 s on held-out. In the replay the words are taken as known at the guess, so the measured cuts assume the
iPhone answers within the 1.5 s end.

Not measured:
- AnalyzerSpeech's time and words on an iPhone for these pauses;
- the WatchConnectivity hop for `pause_held`; a hold that lands after 1.5 s of quiet does nothing;
- real voices and the Watch's mic;
- Smart Turn's Core ML build. It must be recalibrated on that build (its features match NumPy only to 2e-3) and pass
  this held-out check before `isReady` may be true.

Also from review-53:
- BargeIn's pauseHer and resumeHer do nothing on a device. There is no pause message over WatchConnectivity, so a
  confirmed barge-in waits 0.4 s and then stops her for good.
- BargeIn's 0.3 s guard after her voice is unused in the app. The iPhone listens for a barge-in only while her reply
  plays and stops when it ends, so `herVoiceStopped` is never called, and no caller passes `herVoicePlaying`.
- At launch, off the main actor, the iPhone now reads Smart Turn and its Silero and asks once (`PhoneTurnJudge.warmUp`),
  so a first judged turn does not load them on main. This does nothing until Smart Turn is ready, and the time it
  saves is not measured.

## After the crisis audit and review-53's barge-in trial (2026-12-20)

- **Crisis audit hole 9, closed.** `EmptyWords.quietOnPhone` and `listensAgain` are false for a reply that carries the
  crisis card, so its Chat line and card show on both devices and the Watch does not reopen the mic. The Watch also
  checks the care it kept from an earlier chunk of the turn. Traced: the Bridge's own empty-words replies
  (`bridge/app.py`, `bridge/streaming.py`) carry no care, but the iPhone's (`PhoneModel.swift`, the lite path) goes
  through `CrisisBackstop.screened(original:)`, which copies the Bridge's care from the original reply. A flagged
  Bridge fallback followed by empty words did reach the hole.
- **Voice barge-in ships off by default**, behind the existing switch "Stop her when I talk". In review-53's trial,
  with her voice cleaned by LocalVQE, false stops were 7 of 54 with the 0.4 s resume check and 10 of 54 without it;
  the check catches 14 of 54 real cut-ins, against 41 of 54 without it. LocalVQE 200K gave 7 of 54 false stops on the
  reviewer's fresh set (all at a 0.9 s delay), against 0 of 54 on step 5's set. That set is not in this repository,
  so it was not rerun here.
  The numbers are in docs/KNOWN_ISSUES.md.
