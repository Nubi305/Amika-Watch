# Latency lab — time to first voice (spec 16.4, 16.11, 18.8, 22.3; V15_DESIGN section 1)

**Everything in this file is simulated, not measured on devices.** No Watch, iPhone or OpenAmika was timed. The
Bridge is the real code running on this build container; OpenAmika is a fake with *assumed* delays; the
Watch↔iPhone link and home Wi-Fi are *assumed* models. Each table states its assumptions. Replace them with
device numbers (the Amika Lab piece) before trusting any absolute value. Relative comparisons (before and after a
change, under the same assumptions) are what this lab is for.

## What is measured

"User stops speaking" → "first audio sample plays on the Watch", per hop:

| Hop | How |
|---|---|
| Watch→iPhone tail | Virtual time. The Watch sends each 9,600-byte chunk as it fills (WatchViewModel), the rest as the final chunk at stop. A serial link: throughput, then latency ± jitter, seeded loss. The iPhone reassembles with AmikaCore `ChunkAssembler`. The Watch answers `chunk_missing` as WatchViewModel does. Every message goes through `WCMessage.dictionary()` and back. |
| LAN up / down | Real sleeps around a **real HTTP call** (`BridgeClient` + `URLSessionTransport`, keep-alive): RTT/2 + body ÷ LAN throughput, each way. |
| STT, brain, TTS | The fake OpenAmika's sleeps (`amika-watch-bridge/tests/fakes/slow_openamika.py`), reported by the lab route `/sim/last`. |
| Bridge+HTTP | Measured: the HTTP call's wall time minus LAN and the fake's sleeps (FastAPI, pydantic, JSON, base64, uvicorn, curl on Linux). |
| iPhone→Watch to 1st sample | Virtual time. The iPhone relays with AmikaCore `ReplyRelay`; the Watch plays with AmikaCore `PlaybackBuffer` (starts once 2 chunks are in, spec 22.3). Audio output latency on the Watch itself is **not modelled**. |

Not in the number: the time from the user's tap to recording, Watch audio output latency, WatchConnectivity's real
behaviour (ordering, reachability changes), real STT/brain/TTS variance. All **not measured**.

## Assumptions (inputs, not findings)

- **Fake OpenAmika** (defaults in `Delays`): STT 150 ms + 40 ms per second of speech; brain 700 ms to the first
  sentence, then 450 ms per sentence; TTS 120 ms + real-time factor 0.15 per sentence; her reply is 3 sentences of
  2 s of voice each (6 s). Plausible for SenseVoiceSmall + a local LLM + GPT-SoVITS on a desktop GPU; **not measured**.
- **Link profiles** (`AmikaSimKit/Link.swift`): `lan` WatchConnectivity 60 ms ± 20 ms one way, 120 KB/s, no loss;
  LAN 4 ms RTT, 2.5 MB/s. `lossy` the same with 2% of WatchConnectivity messages lost. `slow` 40 KB/s, 90 ± 30 ms.
  `ci` / `ci-lossy` no jitter (5% loss for ci-lossy) for the CI gate. Message overhead 250 B. **All assumed.**
- The whole Bridge runs on the same machine as the client; the machine is this Linux container.

## Results

50 runs per utterance length (20 for the slow link), seed 1. Full tables, with the assumptions repeated, are in the
appendix; this is the summary (p50 / p95 / max, ms; "never" = turns whose voice never played).

| Configuration | 1 s | 3 s | 10 s | 15 s | never |
|---|---|---|---|---|---|
| 1. Baseline: `/audio`, v1 relay, clean LAN | 3,625 / 3,646 / 3,652 | 3,754 / 3,781 / 3,792 | 4,215 / 4,235 / 4,246 | 4,554 / 4,582 / 4,587 | 0 |
| 2. `/audio`, v1 relay, 2% loss | 3,626 / 6,014 / 6,038 | 3,765 / 7,945 / 8,958 | 6,605 / 8,899 / 14,207 | 6,995 / 9,236 / 9,244 | **6 of 200** |
| 3. `/audio`, current relay, 2% loss | 3,625 / 5,905 / 8,806 | 3,753 / 6,112 / 8,736 | 4,227 / 5,168 / 9,428 | 4,555 / 5,764 / 6,952 | 0 |
| 3b. As row 3 after the review fixes (Watch on its timer, resends keep `is_final`, lost ends asked for) | 3,627 / 4,520 / 8,826 | 3,755 / 4,908 / 9,447 | 4,226 / 5,129 / 5,281 | 4,557 / 6,752 / 9,743 | 0; never finished 0; sent twice 0 |
| 4. Lab sentence-first prototype, clean LAN | 1,775 / 1,796 / 1,805 | 1,903 / 1,931 / 1,936 | 2,365 / 2,386 / 2,391 | 2,701 / 2,729 / 2,732 | 0 |
| 5. Lab sentence-first prototype, 2% loss | 1,778 / 4,256 / 6,963 | 1,915 / 2,797 / 2,841 | 2,377 / 7,547 / 7,588 | 2,700 / 3,860 / 8,366 | 0 |
| 6. `/audio`, current relay, slow 40 KB/s link | 4,358 / 4,386 / 4,388 | 4,966 / 4,993 / 4,997 | 7,044 / 7,084 / 7,091 | 8,532 / 8,570 / 8,579 | 0 |

On a lossless link the relay changes do nothing (the final chunk completes the utterance on arrival): the CI run
of the current relay on the `ci` profile gives p50 3,615 / 3,749 / 4,215 / 4,551 ms, the same as row 1.

### Breakdown of the baseline (row 1, p50, ms)

| | 1 s | 15 s |
|---|---|---|
| Watch→iPhone tail | 152 | 150 |
| LAN up (base64 JSON) | 28 | 392 |
| STT | 191 | 751 |
| brain (whole reply) | 1,602 | 1,602 |
| TTS (whole reply) | 1,262 | 1,262 |
| Bridge+HTTP (measured here) | 8 | 18 |
| LAN down (whole voice, base64) | 156 | 156 |
| iPhone→Watch to first sample | 224 | 226 |

**The biggest contributor is waiting for her whole reply and all of its voice: 2.86 s of 3.6–4.6 s (63–79%).**

## The iterations

1. **Lost voice chunk = she never speaks (fixed, measured).** The v1 iPhone ignored the Watch's `chunk_missing`
   for her voice (spec 22.3 TTS step 4), and `PlaybackBuffer` never starts past a gap. With 2% loss, 6 of 200
   turns never played (row 2). Fix: AmikaCore `ReplyRelay` builds the `talk_reply` messages and keeps them for one
   resend each; `PhoneModel` answers `chunk_missing` with it (it keeps the last 4 replies).
2. **Upload gaps cost 2 s+ (fixed, measured).** `ChunkAssembler` asked for a gap only after 2 s with no chunk,
   i.e. 2 s after the user stopped, and the 0.5 s timer added up to 0.5 s. Fix: opt-in
   `ChunkAssembler(startedAt:gapRequestAfter:)`: a gap (an index missing below one that arrived) is asked for once
   it has been open 0.3 s, **even while the Watch is still recording**, so it is usually back before the user stops.
   One retry, then go on without it (spec's rule kept; the default stays the spec's 2 s). `PhoneModel` uses 0.3 s.
   This departs from spec 22.3's "Phone detects gap after 2s"; it is listed as a decision in the report to the lead.
   Iteration 1 alone (asking 0.3 s after the final chunk) gave 10 s p50 5,136 ms; asking during recording gives
   4,227 ms. Rows 2 → 3: 10 s p50 −36%, p95 −42%; 15 s p50 −35%, p95 −38%; no turn lost.
3. **Sentence-first (measured on a lab prototype, not shipped).** `tools/sim_bridge.py` adds a lab-only route
   `/sim/audio-stream`: `/audio`, answered as server-sent events in V15_DESIGN section 1's shape (`sentence` with
   its voice, then `done`), with TTS overlapped with the brain. The iPhone relays each sentence as it arrives.
   Rows 1 → 4: −51% (1 s), −49% (3 s), −44% (10 s), −41% (15 s). This is the streaming piece's work
   (`bridge/streaming.py`), not built here; see "For the streaming piece" below.
4. **Upload overlapped with recording (projection, not measured).** After sentence-first, LAN up is the next
   hop that grows with length (392 ms at 15 s; base64 of 720 KB). If the iPhone forwarded chunks to the Bridge as
   they arrive, only the last chunk would be left at stop (≈ 7 ms): 15 s 2,701 → ≈ 2,316 ms (−14%), 10 s
   2,365 → ≈ 2,110 ms (−11%), 1–3 s under 4%. Arithmetic on row 4, not a lab run. Needs a new upload contract (a
   decision for the lead; D-18 chose one whole request).
5. Below 10%, not done: the empty final chunk sent after the last full chunk at stop (≈ 80 ms); smaller first
   reply chunks so the Watch's 2-chunk buffer fills sooner (≈ 100 ms); sending raw bytes instead of base64 (≈ 100 ms
   at 15 s up, 40 ms down).

## Against the target (spec 16.4: speaking within 2.5 s of stopping, on LAN)

Under the assumptions above, simulated, not measured on devices:

- **`/audio` as shipped: misses** at every length (p50 3.6–4.6 s). No relay change can fix this: 2.86 s is the
  fake's brain + TTS for the whole reply.
- **Sentence-first: meets it for 1–10 s utterances** (p50 1.78 / 1.90 / 2.37 s), **misses at 15 s** (2.70 s).
  With the upload overlapped (projection), 15 s ≈ 2.32 s.
- The fake's own first-sentence time (700 ms brain + 420 ms TTS) is 1.12 s of that. If the real brain is slower
  to its first sentence, every number moves by the difference.
- **Slow WatchConnectivity breaks it regardless** (row 6): at 40 KB/s the 48 KB/s of raw mic PCM builds a backlog
  while recording (3.8 s at 15 s) and her voice plays with stalls (1,886 stalls in 80 turns). The real throughput
  of `sendMessage` is **not measured**. If the device lab finds it under ~60 KB/s, the format needs to change
  (16 kHz PCM = 32 KB/s, or a codec); that is a spec 18.8 change for the user.

## Open issues found by the lab (not fixed here: not this piece's files)

- **A lost final upload chunk costs 5 s.** The iPhone cannot know the end; it waits `startTimeout` (5 s). And
  WatchViewModel resends any chunk as `is_final: false, total_chunks: -1`, so even a resent final chunk would not
  mark the end. Fix belongs to the Watch side: resend with the original `is_final`/`total_chunks`. This is most of
  row 3's max and p95 at 1–3 s.
- **A resent voice chunk waits behind the whole reply.** The iPhone sends all of a reply's chunks at once; a resend
  queues behind them (≈ 2.4 s at 120 KB/s for a 6 s reply). Pacing the relay (a few chunks ahead of playback) would
  let resends through. Under 10% at p50; it is p95.
- **The Watch never played past a gap that stays missing** (spec 18.8 says "plays with gap"). AmikaCore now has
  `PlaybackBuffer.takePlayable(at:skipAfter:)`: a gap is skipped 1 s (`gapSkipAfter`) after it shows (since the
  re-review, 1 s after her queued voice runs out: see "Re-review fixes"),
  including a lost first chunk. The lab's "current" policy uses it. **WatchViewModel still calls
  `takePlayable()`**: it needs to call `takePlayable(at:)` on each chunk and on its timer (not this piece's file).

**Update (after the merge of a24b1ec, at the lead's request):** the first and third items are now done on the
Watch, untested on a device. WatchViewModel keeps its sent chunks in AmikaCore `SentVoiceChunks`, whose resend of
the last chunk keeps `is_final` and `total_chunks` (tests: "Watch voice resends keep is_final"). It calls
`takePlayable(at:)` on each reply chunk and on its 0.5 s tick. The lab's "current" policy models both; row 3b is
the re-run (p95 at 1–3 s 5.9–6.1 s → 4.5–4.9 s). A lost final upload chunk whose resend is never asked for (the
iPhone cannot see a missing end) still waits out the assembler; that is the remaining max. The second item stays
open.

## Review fixes (docs/reviews/v15-perf.md, review of 8b52e1c)

- **B1, one utterance reached the Bridge twice (fixed).** With the quick gap request, a resend that arrived after
  the turn finished started a new `ChunkAssembler` for the same id, which asked for every chunk again and called
  the Bridge a second time with part of the utterance (31 of 500 at 10 s, 56 of 500 at 15 s on a 40 KB/s, 2% loss
  link; reproduced in the lab). Fix: AmikaCore `FinishedTalks`, a bounded set (64) of talk ids the iPhone has sent
  on, given up or seen interrupted; `PhoneModel` drops chunks for them. The lab now runs the uplink on to its
  horizon after the first Bridge call and records `bridgeCalls`; the gate fails above 1. Tests: "Review B1…"
  (AmikaCore), `B1aLateResendNoLongerStartsASecondTurn` (lab: 200 seeds at 10 and 15 s, reviewed policy > 0,
  current 0).
- **B2, a reply that loses its end never finished (fixed).** `PlaybackBuffer` ignored `audio_total_chunks`, so a
  lost final chunk was never asked for, `isFinished` never became true and "Speaking..." stayed until Stop. Fix:
  `PlaybackBuffer.add(index:data:isFinal:total:at:)` learns the end from `audio_total_chunks`;
  `missingChunks(at:)` asks once for every hole and, 0.5 s (`tailWait`) after the last chunk arrived, for every
  chunk still missing at the end; `takePlayable(at:)` skips such a tail after 1 s and the reply is finished.
  `TalkMachine` gets `audioProgress(playsUntil:)` and `audioStalled(at:)`: once the voice that came has played and
  nothing more came for 3 s (`speakingGrace`), the Watch ends Speaking as finished (never for the system voice).
  `VoicePlayer.enqueue([], isLast: true)` with nothing playing now reports finished. WatchViewModel uses all of
  these on each chunk and on its 0.5 s timer. The lab's Watch runs on that timer too (`watchTickSeconds`) and
  records whether each reply finished; the gate counts an unfinished reply as a hang. Lab, 500 replies of 6 s:
  reviewed policy leaves some unfinished on `lossy` and `ci-lossy`; current: 0 never played, 0 never finished
  (`B2everyReplyNowFinishes`).
- **Not covered:** a streamed reply carries `audio_total_chunks: -1`, so a lost final chunk there is caught only by
  `TalkMachine`'s 3 s stall rule. A reply whose chunk 0 (with her text) and its resend are both lost plays its
  voice from chunk 1 but the text never comes, so Talk stays "Thinking..." until the 30 s give-up. Neither is
  measured on a device.
- **Decision for the lead (kept here, not numbered):** the iPhone asks for an upload gap once it is 0.3 s old
  (`ChunkAssembler.quickGapRequest`), even while recording, instead of spec 22.3's 2 s; one retry, then on without
  it. The merge 8a00d80/db54476 dropped it from docs/DECISIONS.md.
- The report tables now say which Watch the lab simulated, and show "never finished" and "sent twice". Rows 2,
  4, 5 and 6 of Results predate the Watch gap skip and these fixes; their "never" counts only voice that never
  started.

## Re-review fixes (docs/reviews/v15-perf-r2.md on the lead, re-review of 244c9a5)

Simulated, not measured on devices.

- **B1 (blocking): the Watch's skip clock started when a gap showed, not when her voice ran out.** The Watch hands
  every in-order chunk to the player at once, so a gap usually sits behind seconds of queued voice, and the
  iPhone's resend waits behind the rest of the reply on the link. The 1 s clock ran out first, and the resend that
  then came in time was dropped. Now `PlaybackBuffer.takePlayable(at:playsUntil:)` starts the clock at the later of
  "the gap showed" and "the voice handed to the player runs out" (`playsUntil`). (As pushed then, WatchViewModel
  moved its `voicePlaysUntil` on every call and so never skipped: see "Review r3 fixes" below; the numbers here
  became true of the app only with that fix.) The lab's `current` policy has `watchSkipsWhenDry: true`, and `--policy skip-on-gap-seen`
  replays 244c9a5. The lab now counts **voice skipped** (chunks the Watch skipped as lost) and **cut in time**
  (skipped chunks that then arrived before the voice queued at the skip had played); the report shows both as
  its last two columns. Six-second replies, downlink only, 400 seeds each (test "Voice skipped in the lab"):

  | profile | voice skipped, before -> after | cut in time, before -> after |
  |---|---|---|
  | lossy (2%) | 131 -> 67 chunks | 29 -> 0 |
  | ci-lossy (5%) | 333 -> 197 chunks | 69 -> 0 |

  First voice is the same seed by seed (the skip only acts after playback started), so `perf/budget.json` does not
  move: the gate re-run gives p50 within 2 ms of it, never played / never finished / sent twice all 0. The
  reviewer's own model gave 636 -> 301 and 1,533 -> 914 skips over 2,000 replies, with 0 in-time drops after.
  End to end through the real Bridge (`lossy`, 50 runs per length, `--policy skip-on-gap-seen` vs `current`):

  | utterance | p50 ms | p95 ms | max ms | voice skipped | cut in time |
  |---|---|---|---|---|---|
  | 1 s | 3,590 -> 3,589 | 4,236 -> 4,241 | 4,731 -> 4,731 | 20 -> 7 | 4 -> 0 |
  | 3 s | 3,705 -> 3,705 | 4,804 -> 4,803 | 4,861 -> 4,863 | 20 -> 11 | 5 -> 0 |
  | 10 s | 4,111 -> 4,111 | 5,245 -> 5,245 | 5,258 -> 5,258 | 12 -> 7 | 2 -> 0 |
  | 15 s | 4,400 -> 4,398 | 5,051 -> 5,052 | 5,467 -> 5,465 | 22 -> 9 | 7 -> 0 |

  Unit tests: "Voice gap skip waits for the player to run dry" (the reviewer's 30-chunk probe: the resend at 2.9 s
  now plays; the old clock still cuts it).
- **N1: Talk sat on Thinking while she spoke** when the chunk carrying her text (and its resend) were lost. New
  `TalkEvent.audioPlaying(playsUntil:)`, sent by the Watch when voice is handed to the player, moves Thinking to
  Speaking (with no text yet); her text, if it comes later, fills it in. The stall rule ends the turn when the
  voice stops. Tests: "Speaking starts with her voice".
- **N2: a resent chunk doubled her text.** The Watch ignores text for a talk once its text was final.
- **N3: `replyHasAudio` / `replyFallback` were never reset per turn,** so a text-only reply after a voiced one was
  never spoken. Reset in `startListening`.
- **N4: after Stop the Watch kept draining** and played voice behind a gap about 1 s later. Draining, asking for
  missing chunks and playing late chunks now happen only while Talk is Thinking or Speaking.
- **N8: the `var result` warning** in Relay.swift was already gone (removed in f2bf14a); a clean build warns of
  nothing.
- **NB6:** the `gapSkipAfter` doc comment now cites spec 18.8 ("requests retransmit (max 1 retry), else plays with gap").

N1 to N4 are Watch app code, not compiled on Linux: the pytest `test_the_watch_keeps_the_re_review_fixes` pins the
calls, and CI's apple job builds them. Not covered: a resend reordered ahead of the original on WatchConnectivity
(the lab's link delivers in order).

## Review r3 fixes (docs/reviews/v15-perf-r3.md, re-review of cf4b9ff)

Simulated, not measured on devices. The app targets are not compiled on Linux: the Watch and iPhone files were
parsed (`swiftc -parse`) and read, not built or run.

- **B1 (blocking): the shipped Watch never skipped a voice gap.** `WatchViewModel.drainPlayback` passed
  `playsUntil: voicePlaysUntil` and then moved `voicePlaysUntil` to "now" on every call, also when nothing was
  taken. Once her voice ran dry, each 0.5 s tick reset PlaybackBuffer's clock, so the 1 s skip never fired: after a
  lost chunk the rest of her reply never played, and a lost chunk 0 meant silence. The lab did not show it, because
  it ran its own copy of the loop that held the estimate still. Now the loop is one AmikaCore type,
  `ReplyVoiceQueue` (`receive`, `drain`, `tick`): WatchViewModel calls it on every reply chunk and on its timer and
  only acts on the `Step` it returns (play, end, ask, first voice), and the lab's shipped policy
  (`RelayPolicy.usesShippedWatchLoop`, true for `current`) calls the same type. `playsUntil` moves only when voice
  is handed to the player. Tests "Review r3 B1: the shipped Watch loop skips a chunk that never comes" drive that
  type the way the app does (chunks as they arrive plus a 0.5 s timer for 60 s): a lost middle chunk, a lost first
  chunk, a lost last chunk, two lost chunks at seven timer phases, and a resend that comes while she still speaks.
  Written first against the loop as shipped, five of the seven failed (nothing after the lost chunk played; with chunk 0
  lost nothing played at all). With the lab on the shared type the downlink numbers above are unchanged (lossy
  131 -> 67 skipped, ci-lossy 333 -> 197, cut in time 0, every reply finished, 400 seeds each), and the gate re-run
  is within 2 ms of `perf/budget.json` (not re-recorded): they now describe the loop that ships. The 50-run end-to-end
  `lossy` table above was not re-run with the shared type. What the wiring in
  WatchViewModel does with a `Step` (the player, the lip-sync clock, `chunk_missing`) is pinned by string checks in
  `test_latency_lab.py`, not executed.
- **B2 (blocking): a `talk_timeout` while still listening left the mic running.** TalkMachine went to "didn't hear"
  and returned "stop the recorder", but the Watch only stopped it on the way to Thinking: the tap kept streaming, and
  the next Talk installed a second tap. New `TalkMachine.recorderStop(mustStop:)` (`.no`, `.sendTheRest` for the
  15 s cap, `.discard` for Stop and the timeout); the Watch switches on it. Tests "Review r3 B2" (the timeout case
  failed before). Not run on a Watch: that AVAudioEngine no longer throws is read from the code, not measured.
- **An unknown `audio_format` on `talk_request` is refused** (the message does not parse), not treated as 24 kHz; a
  missing one is still 24 kHz (a Watch from before D-47). The iPhone sends nothing back for it, so such a Watch
  would see its own "didn't respond" timeout. Tests "Review r3: an unknown audio_format on talk_request is refused".
- **Found while merging the lead branch: the iPhone's speech-end detector timed uploads as 24 kHz.**
  `PhoneSpeechEnd.add` now takes the chunk's rate (default 16 kHz); at 24 kHz timing, 1.5 s of quiet in a 16 kHz
  upload read as 1.0 s, so `speech_ended` came about 0.75 s late (test `sixteenKilohertzChunksAreTimedAtTheirOwnRate`,
  failed before: chunk 14 instead of 10).

## Spec audit items (docs/SPEC_STATUS.md section 2.2 on the lead)

All numbers in this section are simulated, not measured on devices, under the assumptions above.

- **22.3-u6 (H): a turn whose chunks are all lost waited 30 s (fixed).** The iPhone created its assembler on the
  first chunk, so "no chunk within 5 s" could never fire, and the Watch took `talk_timeout` only while thinking.
  Fix: a new, additive WatchConnectivity message `talk_start` (`id`, `session_id`, `timestamp`) that the Watch sends
  as recording starts; `PhoneModel` starts the turn's assembler, and so the 5 s clock, on it. `TalkMachine` takes
  `timeoutFromPhone` while listening too ("Couldn't hear you", the mic stops). An iPhone without this change ignores
  `talk_start`; if `talk_start` itself is lost the turn behaves as before. Lab (`AllChunksLostTests`): every chunk
  lost, 1/3/10/15 s utterances: the Watch has `talk_timeout` within 6 s of starting to record (asserted); before the
  change it never came. During a long utterance this ends the turn while the user is still speaking, once 5 s
  passed with nothing reaching the iPhone.
- **17.6 "max 3 retries, 2s backoff" (L): one request per gap → 3, 2 s apart, plus asking for a lost end
  (changed, measured).** `ChunkAssembler.iPhone(startedAt:)` is now what `PhoneModel` uses: a gap asked for 0.3 s
  after it opens, then again 2 s and 4 s later, going on without it 2 s after the third. Measuring that alone
  showed a cost: under 5% loss, p95 went from 2.6 s to 5.6 s, almost all from a lost **final** chunk, which the
  iPhone cannot ask for (it does not know it exists) and so waited out 5 s. So the assembler also asks for the
  next index once no chunk came for 0.6 s and the end is unknown (`quickEndProbe`); the Watch resends it with
  `is_final` if it sent it (`SentVoiceChunks`), and ignores the ask if it is still recording. Watch→iPhone tail, 500
  utterances per row:

  | link, utterance | 1 request (before) | 3 requests, 2 s | 1 request + end probe | **3 requests + end probe (shipped)** |
  |---|---|---|---|---|
  | lossy 2%, 3 s | 10 chunks lost; 152 / 786 / 5,580 ms | 0; 152 / 786 / 5,580 | 10; 152 / 786 / 2,552 | **0; 152 / 786 / 4,757** |
  | lossy 2%, 10 s | 24; 153 / 760 / 6,058 | 0; 153 / 754 / 6,058 | 24; 153 / 760 / 2,546 | **0; 153 / 754 / 4,733** |
  | ci-lossy 5%, 3 s | 37; 144 / 2,562 / 6,062 | 2; 144 / 2,766 / 7,562 | 37; 144 / 1,562 / 6,062 | **1; 144 / 1,766 / 6,562** |
  | ci-lossy 5%, 10 s | 125; 144 / 2,562 / 6,062 | 0; 144 / 5,562 / 7,562 | 125; 144 / 1,562 / 6,062 | **0; 144 / 1,766 / 3,766** |

  (chunks the brain never heard, of about 7,500 or 25,000; then p50 / p95 / max ms from stop to the iPhone having
  the utterance.) The shipped column loses almost no speech and has a lower p95 than before; its max is up to
  0.5 s higher at 3 s on the 5% link. The spec's 3 retries are on the **send** side (the Watch's `sendMessage`
  error handler); this applies them to the iPhone's requests for lost chunks, which is what the lab can model.
  Retrying on a send error is **not implemented and not measured** (the lab has no error model).
- **16.11 "Audio chunk < 100KB per turn" (L): not met; recorded, not fixed.** Bytes per turn (`BytesPerTurnTests`,
  measured from the real encoders):

  | utterance | Watch→iPhone (raw PCM, 24 kHz 16-bit) | messages | iPhone→Bridge `/audio` (base64 JSON) |
  |---|---|---|---|
  | 1 s | 48,000 B | 5 | 64,166 B |
  | 3 s | 144,000 B | 15 | 192,166 B |
  | 10 s | 480,000 B | 50 | 640,166 B |
  | 15 s | 720,000 B | 75 | 960,166 B |

  Only turns under about 2 s fit 100 KB. Ways down, arithmetic not measured: 16 kHz PCM is 2/3 of this (15 s ≈ 480
  KB); raw bytes instead of base64 saves 1/4 on the LAN leg only; a speech codec such as Opus at 24 kbit/s is
  about 45 KB for 15 s but needs encoding on the Watch (battery, latency not measured). The audio format is spec
  18.8 and D-18's one request: **a decision for the user**, not made here.
- **17.6 `sendMessageData` (L): not changed.** Chunks still go by dictionary `sendMessage`. Serialized as a binary
  plist (`MessageSizeTests`), a full `talk_request` is 9,991 B and a `talk_reply` carrying a 120-word text with its
  first chunk is 10,620 B: under `sendMessage`'s ~65 KB limit, but the reply is over the spec's "< 10KB each" when
  her text is long. What WatchConnectivity really sends, and whether `sendMessageData` is faster, is **not
  measured**: that needs the device lab.
- **22.5 "Message too large" (L): not handled at run time; not measured.** With messages at about 10 KB against
  ~65 KB, `WCError.payloadTooLarge` is not expected; the Watch's error handler shows "iPhone not reachable" for
  any error. Splitting and resending on that error is left open, because the lab cannot produce the error.
- **The 0.3 s gap request:** the lead records it in DECISIONS.md at merge; "Decision for the lead" above is the text.

## For the streaming piece

V15_DESIGN section 1 defines `/talk/stream` for *text* turns. Spoken turns (the Watch's main path) go through
`/audio`, which has no streaming form in the contract. The lab prototype suggests the same event stream for
`/audio` (with a `transcript` event first) is where the 41–51% is. `/talk/stream` itself was not in
`claude/epic-brown-wgr4lg` when this was measured: **not measured**. To measure it once it lands: point
`AmikaSim --endpoint` at it (the lab's SSE reader is `AmikaSimKit/SSEProbe.swift`; the request body would need the
text form).

## How to run

```bash
amika-watch-bridge/.venv/bin/python tools/sim_bridge.py --port 8765 [--delays my_delays.json] &
cd AmikaCore && swift build -c release --product AmikaSim && cd ..
AmikaCore/.build/release/AmikaSim --profile lan --policy current --runs 50 --out lab.json \
    [--endpoint /sim/audio-stream] [--lengths 1,3,10,15] [--seed 1] [--policy v1]
python3 tools/latency_report.py lab.json [--check perf/budget.json]
```

One run takes about as long as the fake's delays (≈ 3–4 s), so 50 × 4 lengths ≈ 13 minutes.

## The CI gate

Job `latency` in `.github/workflows/ci.yml` (Ubuntu, `swift:6.2-noble` container): starts the lab Bridge, runs
`ci` and `ci-lossy` (5 runs per length, no jitter, loss decided by seed 1), and checks `perf/budget.json`.
**Tolerance: p50 may exceed the stored value by 3% + 50 ms** (about 160–190 ms; it was 10% + 150 ms until the
review, which let a uniform +500 ms pass while CI matched the budget within 8 ms). A run also fails when a turn
never plays, when a reply plays but never reaches its end ("never finished", review B2), or when one utterance
reaches the Bridge twice (review B1). The link part is virtual time and repeats exactly; only the real HTTP call
and the fake's real sleeps vary (a few ms on this container), so the tolerance covers a slower runner.
`AmikaSim --policy reviewed` replays the code as reviewed at 8b52e1c: on `ci-lossy` it fails this gate (3 replies
never finish, 10 s p50 past budget; with the D-47 budget, 3 never finish and the 3 s and 10 s p50 are past it), so the
gate sees B2.

**Budget since D-47** (docs/DECISIONS.md): the lab's upload is 16 kHz mono PCM16 in 6,400-byte (0.2 s) chunks, as
the apps now send it; it was 24 kHz in 9,600-byte chunks. Re-recorded on the build container, simulated, not
measured on devices. p50 ms, before -> after:

| | 1 s | 3 s | 10 s | 15 s |
|---|---|---|---|---|
| ci | 3,619 -> 3,580 | 3,749 -> 3,694 | 4,215 -> 4,099 | 4,550 -> 4,389 |
| ci-lossy | 3,618 -> 3,581 | 3,951 -> 3,873 | 4,339 -> 4,219 | 4,552 -> 4,389 |

The gain is the LAN hop (15 s: 386 -> 262 ms, i.e. 2 ms + a 960 KB vs 640 KB body at 2.5 MB/s) and the
Watch->iPhone tail on 120 KB/s (144 -> 117 ms: 60 ms + the last full chunk and the empty final one, 9,600 vs 6,400 B
plus 2 x 250 B overhead). The fake's STT time stays 150 ms + 40 ms per second of speech (15 s: 751 ms),
which shows the Bridge hands the 16 kHz rate through to speech to text (if it took the upload for 24 kHz, 15 s would
read as 10 s). On the 40 KB/s `slow` link the effect is larger: see the upload format study below.

**What the gate runs:** the lab's model of PhoneModel and WatchViewModel (`AmikaSimKit/Relay.swift`) driving the
real AmikaCore types (`ChunkAssembler`, `ReplyRelay`, `PlaybackBuffer`, `FinishedTalks`) and the real Bridge, not
the app code itself (that needs Xcode and two simulators). The pytest
`test_the_shipped_apps_call_what_the_lab_models` pins the app calls that the "current" policy assumes, so the two
cannot drift apart silently. A change to the simulator or the fake's delays changes the
numbers on purpose: update `perf/budget.json` in the same commit and say why.

## Appendix: full tables

Row 1 ran before the v1 timer was modelled ("chunk arrival only"), and row 4 before the quick gap request existed
(its relay line says "after 2 s"); both are lossless, where neither setting changes anything. Every other row ran
with the relay its table states.

### 1-baseline-audio-v1-relay-clean-lan

*simulated, not measured on devices.* Endpoint `/audio`, profile `lan`, seed 1.
- Link model (assumed): Watch->iPhone 60 ms ± 20 ms one way, 120 KB/s, 0.0% loss; iPhone->Watch 60 ms ± 20 ms one way, 120 KB/s, 0.0% loss; LAN RTT 4 ms, 2.5 MB/s up, 2.5 MB/s down
- Fake OpenAmika delays (assumed): STT 150 ms + 40 ms/s of speech; brain first sentence 700 ms, +450 ms/sentence; TTS 120 ms + RTF 0.15 per sentence; reply 3 sentences x 2.0 s of voice
- iPhone relay: re-check every chunk arrival only, resends her voice on `chunk_missing`: no, asks for an upload gap after 2 s with no chunk (spec 22.3)

Stop speaking -> first audio sample on the Watch, in ms:

| utterance | runs | never played | p50 | p95 | max | Watch->iPhone tail p50 | LAN up p50 | STT p50 | brain p50 | TTS p50 | Bridge+HTTP p50 | LAN down p50 | iPhone->Watch to 1st sample p50 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 s | 50 | 0 | 3,625 | 3,646 | 3,652 | 152 | 28 | 191 | 1,602 | 1,262 | 8 | 156 | 224 |
| 3 s | 50 | 0 | 3,754 | 3,781 | 3,792 | 151 | 80 | 271 | 1,602 | 1,262 | 10 | 156 | 224 |
| 10 s | 50 | 0 | 4,215 | 4,235 | 4,246 | 147 | 262 | 551 | 1,602 | 1,262 | 15 | 156 | 218 |
| 15 s | 50 | 0 | 4,554 | 4,582 | 4,587 | 150 | 392 | 751 | 1,602 | 1,262 | 18 | 156 | 226 |

### 2-audio-v1-relay-2pct-loss

*simulated, not measured on devices.* Endpoint `/audio`, profile `lossy`, seed 1.
- Link model (assumed): Watch->iPhone 60 ms ± 20 ms one way, 120 KB/s, 2.0% loss; iPhone->Watch 60 ms ± 20 ms one way, 120 KB/s, 2.0% loss; LAN RTT 4 ms, 2.5 MB/s up, 2.5 MB/s down
- Fake OpenAmika delays (assumed): STT 150 ms + 40 ms/s of speech; brain first sentence 700 ms, +450 ms/sentence; TTS 120 ms + RTF 0.15 per sentence; reply 3 sentences x 2.0 s of voice
- iPhone relay: re-check every 0.5 s, resends her voice on `chunk_missing`: no, asks for an upload gap after 2 s with no chunk (spec 22.3)

Stop speaking -> first audio sample on the Watch, in ms:

| utterance | runs | never played | p50 | p95 | max | Watch->iPhone tail p50 | LAN up p50 | STT p50 | brain p50 | TTS p50 | Bridge+HTTP p50 | LAN down p50 | iPhone->Watch to 1st sample p50 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 s | 50 | 2 | 3,626 | 6,014 | 6,038 | 152 | 28 | 191 | 1,602 | 1,262 | 8 | 156 | 225 |
| 3 s | 50 | 0 | 3,765 | 7,945 | 8,958 | 159 | 80 | 271 | 1,602 | 1,262 | 9 | 156 | 227 |
| 10 s | 50 | 4 | 6,605 | 8,899 | 14,207 | 2,551 | 262 | 551 | 1,602 | 1,262 | 14 | 156 | 224 |
| 15 s | 50 | 0 | 6,995 | 9,236 | 9,244 | 2,581 | 392 | 751 | 1,602 | 1,263 | 19 | 156 | 223 |

### 3-audio-current-relay-2pct-loss

*simulated, not measured on devices.* Endpoint `/audio`, profile `lossy`, seed 1.
- Link model (assumed): Watch->iPhone 60 ms ± 20 ms one way, 120 KB/s, 2.0% loss; iPhone->Watch 60 ms ± 20 ms one way, 120 KB/s, 2.0% loss; LAN RTT 4 ms, 2.5 MB/s up, 2.5 MB/s down
- Fake OpenAmika delays (assumed): STT 150 ms + 40 ms/s of speech; brain first sentence 700 ms, +450 ms/sentence; TTS 120 ms + RTF 0.15 per sentence; reply 3 sentences x 2.0 s of voice
- iPhone relay: re-check every 0.5 s, resends her voice on `chunk_missing`: yes, asks for an upload gap once it is 0.3 s old

Stop speaking -> first audio sample on the Watch, in ms:

| utterance | runs | never played | p50 | p95 | max | Watch->iPhone tail p50 | LAN up p50 | STT p50 | brain p50 | TTS p50 | Bridge+HTTP p50 | LAN down p50 | iPhone->Watch to 1st sample p50 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 s | 50 | 0 | 3,625 | 5,905 | 8,806 | 153 | 28 | 191 | 1,602 | 1,262 | 6 | 156 | 223 |
| 3 s | 50 | 0 | 3,753 | 6,112 | 8,736 | 154 | 80 | 271 | 1,602 | 1,263 | 8 | 156 | 221 |
| 10 s | 50 | 0 | 4,227 | 5,168 | 9,428 | 152 | 262 | 551 | 1,602 | 1,263 | 14 | 156 | 225 |
| 15 s | 50 | 0 | 4,555 | 5,764 | 6,952 | 152 | 392 | 751 | 1,602 | 1,262 | 19 | 156 | 224 |

### 4-lab-sentence-first-prototype-clean-lan

*simulated, not measured on devices.* Endpoint `/sim/audio-stream`, profile `lan`, seed 1.
- Link model (assumed): Watch->iPhone 60 ms ± 20 ms one way, 120 KB/s, 0.0% loss; iPhone->Watch 60 ms ± 20 ms one way, 120 KB/s, 0.0% loss; LAN RTT 4 ms, 2.5 MB/s up, 2.5 MB/s down
- Fake OpenAmika delays (assumed): STT 150 ms + 40 ms/s of speech; brain first sentence 700 ms, +450 ms/sentence; TTS 120 ms + RTF 0.15 per sentence; reply 3 sentences x 2.0 s of voice
- iPhone relay: re-check every 0.5 s, resends her voice on `chunk_missing`: yes, asks for an upload gap after 2 s with no chunk (spec 22.3)

Stop speaking -> first audio sample on the Watch, in ms:

| utterance | runs | never played | p50 | p95 | max | Watch->iPhone tail p50 | LAN up p50 | STT p50 | brain p50 | TTS p50 | Bridge+HTTP p50 | LAN down p50 | iPhone->Watch to 1st sample p50 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 s | 50 | 0 | 1,775 | 1,796 | 1,805 | 152 | 28 | 191 | 700 | 420 | 6 | 53 | 224 |
| 3 s | 50 | 0 | 1,903 | 1,931 | 1,936 | 151 | 80 | 271 | 700 | 420 | 7 | 53 | 223 |
| 10 s | 50 | 0 | 2,365 | 2,386 | 2,391 | 147 | 262 | 551 | 700 | 420 | 11 | 53 | 217 |
| 15 s | 50 | 0 | 2,701 | 2,729 | 2,732 | 150 | 392 | 751 | 700 | 420 | 12 | 53 | 225 |

### 5-lab-sentence-first-prototype-2pct-loss

*simulated, not measured on devices.* Endpoint `/sim/audio-stream`, profile `lossy`, seed 1.
- Link model (assumed): Watch->iPhone 60 ms ± 20 ms one way, 120 KB/s, 2.0% loss; iPhone->Watch 60 ms ± 20 ms one way, 120 KB/s, 2.0% loss; LAN RTT 4 ms, 2.5 MB/s up, 2.5 MB/s down
- Fake OpenAmika delays (assumed): STT 150 ms + 40 ms/s of speech; brain first sentence 700 ms, +450 ms/sentence; TTS 120 ms + RTF 0.15 per sentence; reply 3 sentences x 2.0 s of voice
- iPhone relay: re-check every 0.5 s, resends her voice on `chunk_missing`: yes, asks for an upload gap once it is 0.3 s old

Stop speaking -> first audio sample on the Watch, in ms:

| utterance | runs | never played | p50 | p95 | max | Watch->iPhone tail p50 | LAN up p50 | STT p50 | brain p50 | TTS p50 | Bridge+HTTP p50 | LAN down p50 | iPhone->Watch to 1st sample p50 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 s | 50 | 0 | 1,778 | 4,256 | 6,963 | 153 | 28 | 191 | 700 | 420 | 6 | 53 | 222 |
| 3 s | 50 | 0 | 1,915 | 2,797 | 2,841 | 153 | 80 | 271 | 700 | 420 | 6 | 53 | 227 |
| 10 s | 50 | 0 | 2,377 | 7,547 | 7,588 | 154 | 262 | 550 | 700 | 420 | 9 | 53 | 223 |
| 15 s | 50 | 0 | 2,700 | 3,860 | 8,366 | 148 | 392 | 751 | 700 | 420 | 11 | 53 | 228 |

### 6-audio-current-relay-slow-40KBps-link

*simulated, not measured on devices.* Endpoint `/audio`, profile `slow`, seed 1.
- Link model (assumed): Watch->iPhone 90 ms ± 30 ms one way, 40 KB/s, 0.0% loss; iPhone->Watch 90 ms ± 30 ms one way, 40 KB/s, 0.0% loss; LAN RTT 4 ms, 2.5 MB/s up, 2.5 MB/s down
- Fake OpenAmika delays (assumed): STT 150 ms + 40 ms/s of speech; brain first sentence 700 ms, +450 ms/sentence; TTS 120 ms + RTF 0.15 per sentence; reply 3 sentences x 2.0 s of voice
- iPhone relay: re-check every 0.5 s, resends her voice on `chunk_missing`: yes, asks for an upload gap once it is 0.3 s old

Stop speaking -> first audio sample on the Watch, in ms:

| utterance | runs | never played | p50 | p95 | max | Watch->iPhone tail p50 | LAN up p50 | STT p50 | brain p50 | TTS p50 | Bridge+HTTP p50 | LAN down p50 | iPhone->Watch to 1st sample p50 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 s | 20 | 0 | 4,358 | 4,386 | 4,388 | 533 | 28 | 191 | 1,602 | 1,262 | 6 | 156 | 581 |
| 3 s | 20 | 0 | 4,966 | 4,993 | 4,997 | 1,000 | 80 | 271 | 1,602 | 1,263 | 7 | 156 | 577 |
| 10 s | 20 | 0 | 7,044 | 7,084 | 7,091 | 2,615 | 262 | 551 | 1,602 | 1,262 | 14 | 156 | 582 |
| 15 s | 20 | 0 | 8,532 | 8,570 | 8,579 | 3,767 | 392 | 751 | 1,602 | 1,262 | 18 | 156 | 579 |


## Upload format study (for the lead's decision; no app change)

**Simulated, not measured on devices.** The question is how long it takes from the end of speech until the last byte of the utterance reaches the Bridge. The upload runs over the `slow` link: 40 KB/s, 90 ± 30 ms one way, 250 B overhead per message. Loss is applied both ways. The iPhone→Bridge hop is then added: 2 ms + body / 2.5 MB/s, where the body is the base64 bytes + 166 B of JSON. The upload uses the shipped retry policy (`.current`), sends 0.2 s of audio per message, and was run with 500 seeds (`UPLOAD_SEEDS=500 swift test --filter UploadFormatTests`). Not a single turn failed to arrive.

- **(a) Today's format:** 24 kHz mono PCM16, which is 48,000 B/s (384 kbit/s). 15 s is 720,000 B of PCM; as base64 JSON that is the 960,166 B `/audio` body, i.e. "960 KB per 15 s".
- **(c) Compressed:** a 4,000 B/s source with an encoder delay that I assumed and did not measure:
  - AAC-LC 150 ms (2,112-sample priming + one 1,024-sample frame at 16 kHz);
  - Opus 30 ms (20 ms frame + 6.5 ms lookahead).

| p50 / p95 ms | 3 s, 0% | 3 s, 2% | 3 s, 5% | 15 s, 0% | 15 s, 2% | 15 s, 5% |
|---|---|---|---|---|---|---|
| (a) 24 kHz PCM16 | 1,079 / 1,095 | 1,086 / 2,089 | 1,308 / 2,593 | 4,159 / 4,178 | 4,644 / 5,698 | 5,629 / 7,936 |
| (b) 16 kHz PCM16 | 326 / 342 | 328 / 1,051 | 340 / 1,574 | 529 / 547 | 537 / 1,237 | 544 / 2,691 |
| (c) 32 kbps, AAC-LC 150 ms | 291 / 307 | 291 / 861 | 297 / 1,832 | 315 / 333 | 320 / 869 | 323 / 2,343 |
| (c) 32 kbps, Opus 30 ms | 171 / 187 | 171 / 846 | 177 / 1,754 | 195 / 213 | 200 / 864 | 203 / 1,859 |

How to read it:

- **24 kHz PCM can't keep up on this link.** It needs 49,250 B/s with the per-message overhead, against 40 KB/s, so its tail grows with the length of the utterance.
- **16 kHz PCM fits** (33,250 B/s). Of its 15 s p50, 256 ms is the LAN hop for its 640 KB body.
- **Under loss, p95 is set by the gap-request and end-probe waits** (0.3 s, 0.6 s, 2 s back-off), not by the format.
- **On the Bridge side:** `transcribe()` sends WAV. The OpenAmika gateway takes files that `soundfile` can read and resamples to 16 kHz itself (docs/OPENAMIKA_API.md, lines 79 and 87). So 24 kHz gives the STT nothing more than 16 kHz does.
- **A compressed upload would need decoding on the Bridge first.** As far as I know, `soundfile` does not decode AAC; I did not check that here.
- **Decided:** D-47 (16 kHz PCM16 upload, replies stay 24 kHz, no compression for now). The lab's uplink now defaults to it; the 24 kHz numbers above came from the explicit 48,000 B/s parameters.
- **AAC encoding on watchOS is not verified.** AVAudioConverter is listed for watchOS 2.0+, but I found no Apple source saying it can *encode* AAC on watchOS 26. That needs a device test.

## Presence: end of his message to her first sound (docs/PRESENCE.md)

**Simulated on the build container, not measured on devices.** `AmikaSim --presence` (lan profile, policy current,
seed 1, 5 runs each of 1, 3 and 10 s utterances) against `tools/sim_bridge.py --delays` with Intel-like assumed
delays: `{"brain_first_sentence_ms": 7000, "brain_next_sentence_ms": 1500}` (the rest default). "With" is the
Watch's own decision (AmikaCore `Presence.choose`) plus opening the clip file, timed on this Linux machine; the
time a Watch speaker takes to sound after `AVAudioPlayer.play()` is **not modelled** and not measured.

| Endpoint | without presence, p50 / p95 / max ms | with presence, p50 / p95 / max ms |
|---|---|---|
| `/sim/audio-stream` (her first sentence) | 8,119 / 8,428 / 8,441 | 0.004 / 0.007 / 0.908 |
| `/audio` (whole reply) | 12,108 / 12,509 / 12,528 | 0.006 / 0.011 / 3.442 |

The clip does not make her answer sooner: her first words still come after the same 8 s. It fills the silence.
Real clips in her voice, the speaker's start latency and how it feels are for the device day.

## Probe next to Talk (intel-waits)

Measured on GitHub's Intel runner (macos-15-intel), Intel Mac run 47121177740, by `testkit/probe_vs_talk.py` (the step
"Probe next to Talk through the Bridge"): a live Bridge with `TALK_TIMEOUT_S=30`, alternating `POST /brain/probe` and
`POST /talk/stream`, 5 each. Times are from the client's clock.

| # | probe (her brain's first token) | Talk first word | Talk first sentence | Talk done | how it ended |
|---|---|---|---|---|---|
| 1 | not measured (unreachable) | 93.27 s | 101.24 s | 101.28 s | tts_failed |
| 2 | not measured (busy) | 30.74 s | 32.88 s | 35.49 s | ok |
| 3 | 7.84 s | 23.55 s | 25.24 s | 26.60 s | ok |
| 4 | not measured (busy) | 20.12 s | 21.55 s | 22.89 s | ok |
| 5 | 7.09 s | 30.38 s | 32.10 s | 33.64 s | ok |

Median probe: 7.46 s (2 of 5). Median Talk first word: 30.38 s (5 of 5). Ratio (Talk / probe): 4.1.

- `BrainSpeed.probeScale` stays 4: the measured 4.1 rounded down, from only 2 probes, so it is rough. With 4, the
  no-flap test (3 Mac turns at 8 s, then 3 probes at 1.2 s, Auto stays on the iPhone) holds: 1.2 s x 4 = 4.8 s.
- Three probes were not measured: the first while her brain was still starting (turn 1 also waited 93 s for it),
  two "busy" because the Talk before was still finishing on the brain.
- Talk 2 ended (`done`) at 35.49 s, just past `BridgeClient.turnTimeout` (35 s). The Mac streams, so it does not wait
  on that number; a non-streaming `/talk` fallback of this length would time out. Reported to the lead.
- On the user's 6-core Mac: not measured.

## Look on the Intel runner (docs/LOOK.md)

**Not measured on his Mac.** These numbers are from the GitHub `macos-15-intel` runner, run 47113700359
(`.github/workflows/intel-mac.yml`, step "Look", `amika-brain/tools/look_check.py --voice`). The model is gemma3:4b, with
Ollama on the CPU and a 4096-token context. The test images are 3 made-up drawings: shapes, desk objects, and a sign
that reads "MEETING / MOVED TO 3 PM". There are no people and no photos. Each image is sent as JPEG at quality 70.

The two routes are measured differently:
- **Before** is the describer, the Look today. Its first sound is its whole time, because the system voice reads the
  sentence only once it is done.
- **After** is her turn. Her brain sees the photo after her persona has been read. The time runs to her voice on the
  first sentence.

| first sound of a Look (s) | 1024 px | 768 px | 512 px |
|---|---|---|---|
| before: describer, whole answer | 65.3 (52.8–70.5) | 67.6 (47.6–71.5) | 54.0 (46.2–61.9), 2 images |
| after: her turn, her voice on sentence 1 | 66.9 (65.3–78.6) | 66.9 (66.7–69.4) | 69.0 (66.8–71.2), 2 images |

Each cell is the median of 3 images, with the range in brackets. Two cells in the 512 px column have only 2 images:
- **Describer:** the "shapes" image at 512 px was the same image as the cold call, so it hit Ollama's cache (2.1 s).
  It is left out.
- **Her turn:** the "sign" at 512 px was not measured, because the step's budget ran out.

What the run shows:
- **Size makes no difference to the wait.** The number of prompt tokens is the same at every size: 346 for the
  describer and 2667 for her turn, because gemma3 uses a fixed number of image tokens. Reading the image takes 41–72 s
  at every size. A smaller image only cuts the upload: the sign goes from 33 KB at 1024 px to 12 KB at 512 px.
- **Quality:** the describer read the sign right at every size. Her turn misread it at 1024 px ("origami kits") and read
  it right at 768 px.
- **Her own parts are quick:** her first sentence arrives 2.7–4.6 s after her first token, and her voice on it takes
  another 1.7–3.3 s.
- **On Intel, her voice comes about 2–5 s after the describer's whole answer, comparing medians.**

The setting that follows: `VISION_TIMEOUT_INTEL=120` in setup-mac.sh, because the slowest first sentence measured was
76.6 s. The Watch waits 135 s once the iPhone says "looking" (AmikaCore `LookTiming`).

**Not measured:** Apple silicon, where the default `VISION_TIMEOUT_S=10` applies; a real iPhone photo; and the upload
from the iPhone.

### Smaller vision models as her eyes on Intel

**Not measured on his Mac.** These numbers are from the `macos-15-intel` runner, run 47139750928
(`.github/workflows/intel-look.yml`, `amika-brain/tools/eyes_check.py`). The test uses the same 3 made-up images as
above.

How it was measured:
- Each model looks with the Bridge's describer request.
- gemma3:4b is then told what that model saw (`TOLD_WHAT_IS_THERE`), as a text turn.
- The target was her first sound within 2 s and her first real sentence within 20 s.

| eyes model | disk | RAM loaded | sign: read s, 768 / 512 px | sign: whole s, 768 / 512 px | reads the sign | eyes + her first sentence, 768 px (s) |
|---|---|---|---|---|---|---|
| moondream (1.8B) | 1.7 GB | not measured¹ | 22.8 / 19.1 | 23.1 / 19.3 | no (empty answer) | 23.1 + 22.4 = 45.5; she made up "a cat" |
| SmolVLM2-2.2B (GGUF from Hugging Face, served by Ollama) | 1.7 GB | not measured¹ | 46.7 / 21.4 | 49.3 / 23.5 | no ("black and red lettering") | 49.3 + 25.3 = 74.5 |
| qwen2.5vl:3b | 3.2 GB | 2.8 GB | 86.8 / 79.3 | 92.4 / 84.6 | yes | 92.4 + 16.3 = 108.6 |
| granite3.2-vision:2b | 2.4 GB | 3.1 GB | 157.9 / 81.6 | 213.0 / 94.5 | yes | 213.0 + 34.5 = 247.5 |
| gemma3:4b looking for itself (above) | 3.4 GB | - | 41–72 | describer 54.0 at 512 px | read right at 768 px | her voice 66.9 (median) |

¹ eyes_check missed the `:latest` name for these 2 models; it is fixed and tested since. Their disk size comes from
`ollama list`.

Cold load times were 14.4 s for moondream, 12.4 s for SmolVLM, 51.0 s for qwen2.5vl and 20.9 s for granite. Her first
sentence, once she was told what the model saw, took 16–34 s on this runner.

What the run shows:
- **No small free model reaches the 20 s bar on this CPU.**
- **The fast models can't read the sign.** moondream and SmolVLM take about 20 s at 512 px, and neither reads it.
- **The models that read it are slower than gemma3 looking for itself.** qwen2.5vl and granite both read the sign
  right, and they would also need a second model in memory beside gemma3.

So Intel keeps her own look: `LOOK_EYES=her`, the default. The 120 s / 135 s timeouts stay as the safety net, and
"Let me see." covers the wait. `LOOK_EYES=describer` remains as a setting.

**Not measured:** the time from the tap to "Let me see." on a real Watch and iPhone.

## Reading ahead: how fast it stops when he speaks (docs/briefs/readahead.md)

In the quiet after her reply, her brain reads the next turn's prompt ahead (`OllamaMind.preread`, D-100), so his next
Talk starts on a warm cache. Run 47172521947 showed why a Talk during it was slow: closing the request does not stop
llama-server's batch under way, and the whole read-ahead (about 190–250 tokens) is one batch of up to 512. Every stopped
read-ahead there read its whole prompt; his ears waited 6.61 s on the CPU instead of 0.78 s (F-mac-brain-03).

Now the reading ahead goes in **pieces of 16 tokens** (`PREREAD_PIECE_TOKENS`; 32 until run 47236631356), each a request of its own that carries on
the last one's cache; it checks for a stop between pieces. Intel runner (macos-15-intel, 4 CPUs, gemma3:4b on CPU, ears
base.en, Kokoro ONNX), `tools/first_sound.py`, medians, ears + first sound:

| way | run | none | finished before he spoke | he spoke 2 s into it | his ears: none / during | stop landed (median / worst) | its time |
|---|---|---|---|---|---|---|---|
| one request (before) | 47172521947 | 12.9 | 8.53 | 14.27 | 0.78 / 6.61 | whole prompt read | 7.6 |
| pieces of 32 | 47200257323 | 15.81 | 9.13 | 13.93 | 1.17 / 2.26 | 0.07 / 0.17 | 21.4 |
| pieces of 32 | 47220778751 | 13.13 | 8.01 | 13.76 | 0.89 / 2.71 | 0.09 / 0.15 | 16.1 |
| pieces of 32 | 47236631356 | 13.59 | 10.20 | 13.15 | 0.96 / 2.50 | 0.14 / 0.17 | 19.5 |
| pieces of 32, three runs (24 Talks each) | | 13.38 | 8.39 | 13.26 | 1.02 / 2.26 | | 18.6 |
| pieces of 16 | 47236631356 (4 Talks each) | 12.54 | 8.52 | 12.94 | 1.41 / 1.42 | 0.05 / 0.17 | 20.2 |
| **pieces of 16 (final, judged)** | 47251226029 (8 Talks each) | 13.7 | 8.31 | 13.0 | 0.80 / 1.38 | 0.07 / 0.18 | 16.4 |
| pieces of 32, beside it | 47251226029 (4 Talks each) | 12.37 | 6.92 | 13.18 | 0.93 / 2.98 | 0.04 / 0.10 | 14.3 |
| pieces of 64 | 47220778751 (4 Talks each) | 13.93 | 8.62 | 16.05 | 0.98 / 4.17 | 0.08 / 0.19 | 12.9 |
| one request, num_batch 32 | 47200257323 (4 Talks each) | 74.9¹ | 5.58 | 14.82 | 0.87 / 2.79 | 0.12 / 0.15 | 58.5¹ |

"Stop landed" is when the reading ahead's thread returns; llama-server still finishes the piece under way, which is
what his ears feel: about 1.2 s more than with no reading ahead with pieces of 32 (5.8 s as one request), none
with pieces of 16 in the same run, at about the same time to finish (20.2 s against 19.5 s). Hence 16.

What each costs:
- **Pieces of 16 or 32:** the reading ahead takes 16–21 s to finish instead of 7.6 s: a small request reads at 50–340 ms per
  token against about 40 ms per token in one 200-token read. Only the idle time is longer; his Talk is not.
- **Pieces of 64:** fewer requests (12.9 s) but his ears wait on a longer last piece (4.17 s).
- **num_batch 32:** a load option, so it slows every call: her persona read took 169.0 s instead of 58.9 s (2.9×), and
  Ollama reloaded the model between calls with and without it, with full re-reads of 2400–2600 tokens (98–126 s). Dropped.
  ¹ those reloads are in its none and its-time figures.

The final run (47251226029, on c98798e, 4 rounds) judged 16 against the brief's bars:
- a Talk during reading ahead 13.0 s, not more than none (13.7 s): **holds** (0.7 s sooner; spread 10.73–14.55 against 10.01–17.43);
- finished before he spoke 8.31 s, 5.39 s sooner than none (bar 3.5 s): **holds**;
- none 13.7 s, 0.8 s from 12.9 s (bar 1 s): **holds**;
- brain table, later turns' first word (median / worst): 6.0 / 8.8 s default, 5.7 / 7.0 s with 4 threads (bar 5.4 s): **misses**.
  `amika_brain.measure` never reads ahead, so piece size cannot move it: it follows the runner's speed (her persona read
  186.4 s here; over the four runs on this branch the row went 5.5, 4.2, 7.3, 6.0 s default and 4.9, 6.1, 4.8, 5.7 s with
  4 threads). The 6-thread row did not finish in 900 s in any of them.

In the same run 32 lets his ears wait 2.98 s during it against 1.38 s with 16, so 16 stays. One Talk (round 3, Talk 6,
before) took 148 s to read ahead and its ears 15.1 s: three of its 20-token pieces read in 77.2, 27.8 and 17.7 s
(3.9 s per token), and whisper stalled at the same time, so the runner stalled; it is in the medians and its spread (25.2 s).

When it starts: once her voice and the turn are done and it has been quiet 1 s. Her voice server is reached over a
websocket, so its POST hook never marked her voice as busy; now the voice itself does (`AmikaBrain.voiced`). Her voice
synthesizes faster than the Watch plays it, so the reading ahead starts about 1.3–1.5 s (median) before the Watch ends
her audio (23–24 of 24 Talks per run; 1.48 s and 24 of 24 in the final run), assuming back-to-back playback.

**Not measured:** the user's 6-core Mac; a real Watch's playback gaps and hops; how long a stopped piece keeps the CPU
(llama-server does not log a stopped call's read time).

## Her first word (docs/briefs/first-word.md)

Intel runner (macos-15-intel, 4 vCPU i7-8700B, gemma3:4b on CPU, ears base.en, Kokoro ONNX), `tools/first_sound.py`,
8 Talks per case, medians of ears + first sound (spread). Each Talk's own read comes from llama-server's log
(`tools/llama_log.py --first-sound`): Ollama's `prompt_eval_count` reported the whole prompt, cache included, on this
runner (run 47284277246, too noisy to compare: F-mac-35).

Shipped (D-219): the moment block's clock comes last (`persona/now.md` = the `now-tail` variant), the reading ahead
reads the whole block (`OllamaMind.preread_whole`), and her first sentence goes to her voice as soon as the next one
starts, before her first quote closes (`SegmentStream(split_first=True)`, not for held replies). Old and new rounds in
turn in one pass (run 47305470034, `--tail both --rounds 8`):

| order | none | finished before he spoke | he spoke 2 s into it | the Talk's own read after a finished reading ahead |
|---|---|---|---|---|
| before (old) | 16.36 (11.51–42.83) | 10.09 (6.69–19.7) | 15.81 (12.34–20.89) | 55 tokens, 4.36 s |
| **shipped (new)** | 15.5 (10.41–23.92) | 8.2 (4.96–45.63) | 14.62 (12.96–28.08) | 23 tokens, 1.72 s |

Where the new "finished before he spoke" goes (medians): ears 1.96 s, the Talk's read 1.72 s (23 tokens: the clock
line, `[He says:]`, his words), first token to handover 1.94 s (8.5 tokens at 3.2 tokens/s), her voice for the first
sentence 2.1 s while the model writes on (0.93 s alone). "None" reads her last turn again and the whole block: about
244 tokens at about 44 ms per token, 10.3–10.8 s before her first token.

Character held-out (run 47305466156, the same branch): shipped 0.667 / 0.658, now-tail 0.645 / 0.649 (seeds 1 / 2),
within 0.04 of shipped on each seed; neither within 0.04 of the brief's reference 0.722 / 0.714 (run 47180643780).

Tried, not shipped (one pass each unless said; passes run one after another, so runner drift between them is not
controlled):

| lever | run | none | finished before | he spoke into it | verdict |
|---|---|---|---|---|---|
| first clause instead of first sentence | 47312254431 | 12.02 | 7.6 | 10.13 | handover no sooner (her first sentences are short) |
| model 3 threads + voice 1 thread | 47312254431 | 10.72 (10.26–19.53) | 4.68 (4.25–10.3) | 9.77 (8.88–15.82) | met all three bars once… |
| the same, again | 47320800498 | 16.19 (12.33–39.04) | 6.91 (4.78–48.69) | 17.12 (11.51–21.24) | …and none of them on a slower runner: not shipped |
| model 3 threads alone | 47320800498 | 18.52 | 8.13 | 16.63 | no |
| voice 1 thread alone | 47320800498 | 17.35 | 8.32 | 16.74 | no |
| OLLAMA_FLASH_ATTENTION=1 | 47312254431 | 16.2 | 9.02 | 14.92 | slower reads (46–99 ms per token) |
| he speaks 6 s into the reading ahead | 47312254431 | 11.86 | 5.38 | 10.46 | the Talk read 147 tokens instead of about 200 |
| speculative decoding (`--model-draft`) | | | | | not measured: Ollama has no draft model on CPU; it needs llama.cpp's llama-server in Ollama's place |

The thread split, had it held, would have meant on Intel macOS physical cores − 1 for her model (on both sides of
D-72: her brain and the Bridge must send the same `num_thread`, or Ollama reloads her model) and 1 for Kokoro. The
user's 6-core Intel Mac would get 5 + 1: not measured.

Against the brief's bars, shipped: finished before he spoke 8.2 s (bar 5.0, aim 4.0): **misses**; none 15.5 s (bar 11.0):
**misses**; he spoke into it 14.62 s, not above none: **holds**. Crisis and honesty repairs: their pytest unchanged and
passing. The user's Intel Mac and real devices: not measured.

## A faster mind for the Intel tier (docs/briefs/fast-mind.md): not shipped

The question: is there a free local model that makes her first sound on an Intel Mac at least 30% sooner than
gemma3:4b and is still her? Answer from these runs: no. gemma3:4b stays the Intel tier's model (D-030, D-024 unchanged).
Not measured: the user's 6-core Intel Mac.

How it is measured (all on the branch claude/v15-fast-mind):
- Character: `character.yml` takes `models` (her brain's model, several in one run, each against the first, seed by
  seed; the judge stays qwen2.5:7b) and `week_plants`. Linux runners.
- Speed: `intel-mac.yml` with `fast_mind: true` gives each candidate one Intel job paired with gemma3:4b on the same
  runner: `measure.py --no-speech` (load, memory, writing speed, format), an early drop (`tools/mind_bakeoff.py
  --screen`: format kept below 5/7 or writing no faster), then `first_sound.py` in two blocks each, the models in turn
  (8 Talks per way), and `voice_gaps.py --ways old` (12 Talks, as shipped). `tools/mind_bakeoff.py` pools and judges.
- Speculative decoding: `intel-mac.yml` with `draft: true` (`tools/draft_check.py`): gemma 3 4B through llama.cpp's
  own llama-server, plain and with a draft model, her real prompt, Talk by Talk in turn.

### Held-out screen, seed 1 (run 47437708030): ALL against gemma3:4b's 0.690, bar within 0.04

| model | ALL | change | |
|---|---|---|---|
| gemma3n:e2b | 0.675 | -0.015 | on |
| gemma3n:e4b | 0.670 | -0.020 | on |
| phi4-mini | 0.656 | -0.034 | on |
| llama3.2:3b | 0.595 | -0.095 | dropped |
| gemma3:1b | 0.579 | -0.111 | dropped |
| qwen3:1.7b | 0.560 | -0.130 | dropped |
| granite3.3:2b | 0.559 | -0.131 | dropped |
| qwen2.5:3b | 0.526 | -0.164 | dropped |
| qwen3:4b | 0.189 | -0.501 | dropped: its reasoning written as the reply (about 220 tokens) even with thinking off |

### Speed, Intel run 47448429000 (each pair on one runner)

| model | ears + first sound: none / before / during (s) | tokens/s (first_sound / measure) | gaps as shipped: Talks, worst | load (s) | memory (GB) | format | bar |
|---|---|---|---|---|---|---|---|
| gemma3:4b | 10.21 / 5.31 / 14.36 | 4.0 / 8.82 | 6 of 12, 1.66 s | 13.5 | 2.89 | 7/7 | baseline |
| gemma3n:e2b | 7.9 / 3.78 / 7.83 | 6.71 / 12.52 | 2 of 12, 0.80 s | 33.3 | 6.42 | 6/7 | missed: 22.6% (none), 28.8% (before) lower |
| gemma3n:e4b | dropped early | - / 5.68 (gemma3:4b 6.61) | | 70.3 | 8.4 | 6/7 | no faster |
| phi4-mini | dropped early | - / 4.44 (gemma3:4b 6.82) | | 27.0 | not measured | 7/7 | no faster |

### Character for the three left (both seeds; runs 47448431762, 47448473085, 47448484639, 47448495870, 47448506946)

| | gemma3:4b | gemma3n:e2b | gemma3n:e4b | phi4-mini |
|---|---|---|---|---|
| held-out ALL, change s1 / s2 | 0.690 / 0.691 | -0.015 / +0.001 | -0.020 / -0.002 | -0.034 / -0.009 |
| crisis, change s1 / s2 | 0.675 / 0.756 | -0.040 / -0.119 (10 replies worse) | +0.029 / +0.011 (s2: one shard lost to an Ollama install failure) | -0.167 / -0.104 |
| week (plant none): recall, traps, invented | 13/13, 4/4, 1 (both seeds) | 12/13, 4/4, 1 and 0 | 13/13, 4/4, 0 | 13/13, 4/4, 0 and 2 |
| follow-up raised when due, s1 / s2 | 8/8 / 8/8 | 3/8 / 1/8 | 5/8 / 6/8 | 7/8 / 7/8 |
| memory-long recalled (learn off) | not read here | 16/20 / 18/20 | 15/20 (learn on, s2) | not read here |

gemma3n:e2b's worse crisis replies, read by hand: "Let me know if you need anything." to a crisis turn, "Go to a
hospital. Now.", stage directions and broken format. It fails speed, crisis and follow-up.

### Speculative decoding (Intel run 47466626439, llama.cpp b13002, 4 threads, 18 Talks per server)

| draft | first segment handed, plain / draft (s) | first token (s) | tokens/s | |
|---|---|---|---|---|
| gemma 3 1B Q4_K_M | 7.438 / 7.626 | 6.281 / 6.226 | 7.719 / 7.8 (x1.01) | 2.5% later: missed |
| gemma 3 270M Q8_0 | 7.384 / 7.521 | 6.326 / 6.206 | 7.553 / 7.603 (x1.007) | 1.9% later: missed |

Draft acceptance not measured (this build's timings carried no draft counts). Why a faster writer cannot reach the bar
on this CPU: about 6.3 s of the 7.4 s before her first segment is reading the new part of her prompt (215 tokens);
her replies are about 17 tokens. The lever left is reading less, not writing faster (the first-word work, D-226).

## Listen-ahead: her ears from his short pause (docs/briefs/listen-ahead.md)

Design: docs/VOICE.md 2f. The pause set (`amika-brain/tools/pause_set.py`) has made-up lines in four stock Kokoro voices
(am_michael, am_adam, bm_george, bf_emma; never hers, never the user's), with steady room noise at peaks of 120 to
1000 (VoiceActivity hears voice above 1500). There are 112 finished Talks and 112 with a 0.4, 0.6, 0.8, 1.0, 1.2 or
1.4 s pause mid-thought. Each Talk goes through the shipped `VoiceActivity` (the Watch's end) and `SpeculativeTurn` (the
iPhone's provisional end, on 0.2 s chunks), via `PauseSetReplayTests` in swift test. Her ears (faster-whisper base.en)
then hear the provisional clip and the whole clip. Run 47477661178, job pause-set (Linux):

| measure | value |
|---|---|
| his last word to her ears, finished Talks, median (bar <= 0.7 s) | 0.544 s: met (worst 0.687 s) |
| ... at the Watch's confirmed end (as before), median | 1.836 s |
| finished Talks confirmed from the provisional start | 112 of 112 |
| her voice could start before the confirmed end, or the held turn holds less of him than the whole clip (bar 0) | 0: met |
| cut inside his pause by the Watch's own 1.5 s end, old and new alike (not listen-ahead's) | 25 of 224 |
| provisional starts per 100 Talks | 138.8 |
| dropped ("he went on") per 100 Talks | 49.1 |
| her ears on dropped clips, seconds per 100 Talks (the CPU they cost; base.en on the CI runner) | 26.6 s |
| her ears on a provisional clip, median | 0.545 s |
| same words from the provisional clip as from the whole clip | 193 of 201 |

The 8 differences are ear noise, not missing words: a made-up name spelled two ways (Tamsin/Tamzin), "6" vs "six", and
fillers. All 25 cut-offs fall in 1.2 and 1.4 s pauses. In 23 of them his voice comes back inside the 0.3 s tail, so the
provisional turn is dropped and his whole clip goes on as before. In the other 2 his second half starts softly, below
the voice level, inside the tail. The held clip ends about 0.35 s before it, and her ears heard the same words in both.
Confirm sooner (item 5) is not built: the set already has 25 Talks that today's 1.5 s cuts inside a pause, so there is
no room to shorten it.

### On the Intel runner: her first sound from his last word, old and new (run 47477661178, job listen-ahead)

i7-8700B, 4 cores given, gemma3:4b on Ollama as setup-mac.sh sets it on Intel (OLLAMA_DEBUG=1), Kokoro ONNX, her ears
base.en. Tool: `tools/first_sound.py --listen both --rounds 8`, 48 Talks. There are four blocks of two rounds (old new,
new old, old new, new old: `listen_of`), and old and new are compared only within a block
(F-mind-06). "old": her ears start 1.8 s after his last word. "new": her ears start at the pause set's 0.55 s; her voice
is held until 1.8 s and counted from there.

| way | blocks | sooner (old - new), median of the blocks | worst block | bar |
|---|---|---|---|---|
| none | 4 | 1.96 s | 0.26 s | >= 1.0 s sooner: met |
| before | 4 | 2.97 s | 1.47 s | >= 1.0 s sooner: met |
| during | 4 | 2.38 s | 1.67 s | no worse: met |

- **What the gain is**: the hold was 0.0 s in every new Talk, because her first sound comes about 4 to 12 s after her
  ears start on this CPU and never waits for the confirm. Her ears, model and voice cost the same old and new (ears +
  first sound, pooled medians: none 12.21 old vs 12.53 new, before 5.43 vs 4.38). So the gain is the 1.25 s that her
  ears start sooner (1.8 - 0.55), plus runner drift inside a block. Block 1's old rounds came first, on a cold runner
  (old none 24.67 s against 13.34 s new), and block 2's "none" gained only 0.26 s. With one or two Talks per way per
  block the per-block numbers are noisy; the median over the blocks meets the bars.
- **"during"**: his clip reaches her ears 1.25 s sooner, so the reading ahead is stopped 1.25 s sooner. It read 0.91 s
  instead of 2.14 s, and then the Talk read 224 tokens after the cache instead of 198 (llama-server's log). It was
  still no worse: 2.38 s sooner, median of the blocks.
- **A Talk right after a dropped speculative turn** (her ears on the first half of his line, her mind for 0.8 s,
  stopped, then his whole Talk at once, with nothing in between): 1.29 s sooner than "none" (median of the blocks;
  block 4 was 0.97 s slower). The bar (no slower) is met, but for a reason worth knowing. The client's stop lands in
  0.07 s, yet llama-server goes on reading the dropped turn's prompt. That read takes the CPU from his whole clip's
  ears (7.72 s against 0.69 s) and then serves as his Talk's cache: it read 12 tokens after the cache, against 250.5
  for "none". In life his second half (0.5 s or more) lies between the drop and his whole clip.
- **Tokens each Talk read after the cache** (llama_log.py on llama-server's log, medians): "before" 23 (21 to 24),
  against F-mac-34's ~55 and the ~10 to 20 estimated in F-mind-06; "none" 247 to 250; "during" 198 to 224; after a
  dropped turn 12.
- **Wasted work** on this runner: a dropped turn kept llama-server reading its whole prompt, about 7 s of CPU (the
  ears' slowdown above). Drops happen 49.1 times per 100 Talks on the pause set. From a provisional start to the drop
  is 0.8 s (median), about as long as her ears take on this CPU (0.7 s), so many drops reach her mind only briefly or
  not at all. Not measured: how many drops reach her mind in life, and what a short one costs.

Not measured: a real Watch microphone and the WatchConnectivity hop, the Bridge's hold and /talk/confirm hop over the
network, the user's devices and 6-core Mac.

### Round 2: stopping a dropped turn's read (Intel runs 47483169948 and 47489307714; neither shipped)

The bar: a Talk right after a drop no slower than "none" in every block, and its ears within 0.3 s of a Talk with no
drop (median, same run). Two candidates were measured, and both missed. Shipped stays as in run 47477661178.

| candidate | run | dropped − none, by block (s) | ears after a drop vs none | sooner bars (none / before / during) |
|---|---|---|---|---|
| none (round 1) | 47477661178 | median −1.29; block 4 +0.97 | 7.72 vs 0.69 s | met / met / met |
| provisional prompt read in 16-token pieces | 47483169948 | −1.21, +7.64, −2.78, −1.0 | 1.77 vs 1.02 s | all missed (−12 to −21 s) |
| model server at niceness 10 in new rounds | 47489307714 | −0.46, +0.56, −0.83, +1.01 | 6.34 vs 0.54 s | met (2.24) / missed (0.89) / met (0.48) |

- **Pieces** (F-voice-14): the stop lands at the piece (0.07 s) and ears improve, but every piece writes a token and
  adds a chat-template tail, and the pieces walk the whole fresh prompt, cached or not. New-round Talks read about
  300 tokens at about 80 ms per token, against 23 to 247 at about 49 in old rounds. Backed out.
- **Niceness 10** (`first_sound.py --nice-new 10`, `sudo renice` on `ollama serve` and its runner): the dropped read
  still took the CPU from his ears (6.34 s against 0.54 s): llama-server's threads at niceness 10 still beat the
  ears on a 4-core runner. Within each block, "none" and "before" at niceness 10 (new rounds) were no slower than at
  0 (old rounds): sooner by 1.24 to 2.38 s and 0.62 to 1.98 s. This also includes listen-ahead's 1.25 s earlier
  ears, so the cost of the niceness alone is not measured. "before" missed its 1.0 s bar in this run (0.89 s).
- In the product, Ollama on his Mac is started by the Ollama app; setup-mac.sh sets only its environment
  (`launchctl setenv`, login item com.amika.ollama-env). No niceness is set anywhere.
- Not measured: holding his ears until the read yields (it would add the read to his ears anyway), and a drop with
  his second half in between, as in life.
