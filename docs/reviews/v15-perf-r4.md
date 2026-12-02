# Review: perf r4 (claude/v15-perf-b @ 6870024), re-review

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. **Verdict: merge.**

- r3-B1 (the Watch never skipped a voice gap / never finished on a lost chunk): fixed. The Watch holds AmikaCore's
  ReplyVoiceQueue (no loop of its own); probes driving it as the app does: lost chunk 10, 0 or 19 each play the rest,
  skip the lost one and finish; every single lost index x 50 timer phases: 0 bad in 1,000 runs.
- r3-B2 (mic left open on talk_timeout while listening): fixed (recorderStop .discard stops the recorder; not run on
  a device).
- r2-B1 (an in-time resend was cut) still fixed; unknown non-PCM audio_format names refused; the lab's shipped policy
  calls the same type.
- Latency gate (5 runs per length, ci and ci-lossy): PASS at both commits; first-voice p50/p95 moved at most 8 ms.

Non-blocking: AudioChunks.sampleRate(ofFormatName:) traps on overflow ("pcm16_9223372036854775807k_mono") and
accepts any pcm16_<N>k_mono (an allow-list {16k, 24k} fixes both); recorder.stop() runs twice on Stop while
listening; one or two stray talk_request chunks can follow a talk_timeout (the iPhone drops them); the lip-sync clock
runs ahead of her voice by a skipped gap; WatchViewModel's Step handling is pinned by string checks, not executed.

Tests: Bridge 1290 passed, 8 skipped; bandit clean; AmikaCore 720 tests. App code parsed, not compiled. Merged into
the lead after voice-b (conflicts in PhoneModel and WatchViewModel resolved keeping both; ReplyRelay gained
spokenOnPhone for D-57, with a test).
