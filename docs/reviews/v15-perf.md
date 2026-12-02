# Review: claude/v15-perf at 8b52e1c

Independent review by the lead's reviewer (read-only; tests re-run at that commit; the lab replayed offline, which
reproduces CI exactly because the Bridge draws no random numbers). Probes: `v15-perf-ReviewProbes.swift.txt` next to
this file - copy it to `AmikaCore/Tests/AmikaSimTests/ReviewProbes.swift` and run `swift test --filter ReviewProbes`.

**Verdict:** fix before merge. Re-ran: Bridge 600 passed; AmikaCore 228 passed. The gate does fail with the relay
reverted to v1 (`--policy v1`), so it is a real gate - but it is blind to replies that never finish.

## Blocking

### B1. One utterance reaches the Bridge twice, the second copy cut short (new with this branch)
`AmikaPhone/Models/PhoneModel.swift` `handle(.talkRequest)` does `assemblers[chunk.id] ?? ChunkAssembler(...)`; with the new
0.3 s gap request in `AmikaCore/Sources/AmikaCore/AudioChunks.swift`, a resend that arrives after the turn finished
starts a fresh assembler for the same id. Traced (seed 5, 10 s utterance, 40 KB/s link, 2% loss): chunk 35 lost at
7.20 s; asked for at 10.03 s; the Watch's resend leaves at 10.15 s, after the final; the final arrives at 12.87 s and the
iPhone proceeds without 35; the resend arrives at 13.07 s and creates a new assembler, which asks for 0-34; the Watch
still holds talkId and sentChunks and resends them; at 24.53 s the iPhone calls the Bridge again with 336,000 bytes. The
brain gets a duplicate partial turn; the Watch gets a second reply under the same id (text doubled). Frequency: 31/500
utterances at 10 s and 56/500 at 15 s (v1 relay: 0/500; the 120 KB/s lossy profile: 0/500) - it needs a Watch link
slower than the mic rate. Fix: a bounded set of finished talk ids; drop chunks for them; test
(probe `aLateResendStartsASecondTurn`).

### B2. Replies that stop partway never finish; the gate and "never played" don't see them
`PlaybackBuffer` ignores `audio_total_chunks`, and `gap` only finds a hole below a chunk that has arrived: a lost FINAL
chunk is never asked for, `isFinished` never becomes true, the player never gets `isLast`, and `TalkMachine` has no
timeout out of `.speaking` - the Watch says "Speaking..." until Stop. A 2-chunk reply whose final chunk is lost never
starts. The Watch reports only the lowest gap, and only when a chunk arrives (`WatchViewModel.swift:217`); one traced
turn skipped gap 17 at 3.606 s then sat at chunk 21, never requested. The gate's own ci-lossy run, replayed offline
(Watch-to-iPhone delays 144 / 1,128 / 144 / 226 ms, matching the CI log): 3 of 20 replies never finish, yet it prints
PASS with 0 "never played" (probe `ciGateReplayedOffline`).

| Link (2,000 replies of 6 s) | Watch as shipped | Lab "current" | v1 |
|---|---|---|---|
| lossy (2% loss) | 63 never finish | 36 | 921 |
| ci-lossy (5% loss) | 292 never finish | 138 | 1,572 |

Fix: record in the lab whether each reply finished and count an unfinished one as a hang in the gate; make
PlaybackBuffer use audio_total_chunks so a missing final chunk is a gap; run the lab's Watch on a timer like
WatchViewModel's 0.5 s ticker; give TalkMachine a way out of `.speaking` when audio stops arriving.

## Non-blocking
1. The shipped Watch doesn't skip gaps (`WatchViewModel.swift:215` still calls `takePlayable()`), while the lab's
   "current" policy and perf/budget.json include the skip: the gate tests a Watch that doesn't ship. At 8b52e1c: 1/200
   never plays (chunk 0 and its resend both lost: "thinking" until the 30 s give-up), 6/200 never finish.
2. The merge (8a00d80/db54476) dropped the branch's decision for the 0.3 s gap request (vs spec 22.3's 2 s) from
   docs/DECISIONS.md. The lead will number it at merge; keep it in docs/PERF.md.
3. Tolerance 10% + 150 ms (about 460-610 ms headroom) while CI matched the budget within 8 ms: a uniform +500 ms
   regression passes. Tighten.
4. The gate runs the lab's re-implementation of PhoneModel/WatchViewModel, not the app code: say so in PERF.md, and add
   a test that the app calls what the lab models (item 1 shows the gap).
5. Report tables don't say which Watch was simulated (latency_report.py omits watchGapSkip); rows 2-5 predate the skip.
6. PERF.md cites spec 22.3 for "plays with gap"; it is spec 18.8.

## Claims not checked
Absolute latencies rest on the fake's assumed delays and an assumed Watch link ("biggest contributor 63-79%" follows
from the fake's brain/TTS times). Not re-run: sentence-first -41-51% (lab-only route), row 6's "1,886 stalls".
Arithmetic, not a run: upload overlap -14%. Not reproducible: "iteration 1 alone gave 5,136 ms". Not measured: real
sendMessage throughput/ordering, Watch audio output latency, /talk/stream (not on the lead yet).
Reproduced: row 2's Watch-to-iPhone delays (152 / 159 / 2,551 / 2,581 ms) exactly.
