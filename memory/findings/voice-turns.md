---
title: Voice turns
type: findings
---
# Voice turns

## F-voice-turns-4000 Echo on barge-in: Apple VP cannot see the Watch speaker; LocalVQE 200K reaches the no-echo bar on made-up audio
Barge-in listens on the iPhone mic only while her voice plays on the Watch; Apple voice processing has no reference for another device's speaker, so it fails by construction (not measured on device). Echo set, 54 made-up Kokoro clips per side, shipped SpeechHysteresis+BargeIn replay: raw mic false stops 48/54; no echo 0/54 (caught 27/54); LocalVQE v1.4 aec-200K 0/54 (caught 30/54); aec-2.7K 4/54. Interruptions with comma pauses are missed even with no echo: BargeIn's 1.0 s continuous confirm resets on each pause. LocalVQE not built into the app; crisis screen keeps the raw mic.
Why: Measured on the echo set (amika-brain/tools/echo_set.py, docs/research/VOICE_TURNS_2026-12.md step 5)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-voice-turns-4001 Barge-in misses interruptions with comma pauses even with no echo
BargeIn's 1.0 s continuous-speech confirm resets at each comma pause. On the echo set, interruptions with comma pauses were caught 0 of 27 times even with the no-echo control; the other lines were caught often. Reported to the lead, not changed in this branch.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L1881 tool","e1102fb4:L2269 agent"],"by":["claude-code"]} -->

## F-voice-turns-4002 LocalVQE builds and runs on Linux for the echo test; not for the app
LocalVQE commit cf5bac96 (github.com/localai-org/LocalVQE) builds with cmake from its ggml folder after `git submodule update --init --depth 1`; it needs libsndfile1-dev. Pinned weights: LocalAI-io/LocalVQE revision 29ca38495cba9d6393a92a4dd890f28dd81f758d, localvqe-v1.4-aec-200K-f32.gguf and localvqe-v1.4-aec-2.7K-f32.gguf. Speed: about 3.5 s wall per 7.9 s clip on a 4-core Linux container, model load included.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L1426 tool","e1102fb4:L1431 agent","e1102fb4:L1443 tool","e1102fb4:L1509 agent"],"by":["claude-code"]} -->

## F-voice-turns-4003 Smart Turn's Core ML build is pending, so the judge is off on device
`smart_turn` in PhoneModels/phone_models.json reads 'Smart Turn v3.2 (end of turn; Core ML build pending)'; PhoneTurnJudge's `isReady` is false on a device, so no end-of-turn judgment runs there today.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2279 agent","e1102fb4:L2288 agent"],"by":["claude-code"]} -->

## F-voice-turns-4004 Smart Turn threshold sweep on held-out and main sets
On the main set, P(done) above 0.95 cuts 4 finished Talks (all bm_george). On the held-out set, above 0.98 cuts one finished Talk (hfin-10-bm_lewis), and above 0.99 cuts none but its median voice start is 2.329 s, so the higher threshold buys no earlier voice.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2578 agent","e1102fb4:L2583 tool"],"by":["claude-code"]} -->

## F-voice-turns-4005 Pause-set held-out tooling and commands
python tools/pause_set.py make DIR --held-out (unverified) builds the 96-Talk held-out set (eight stock voices the main set never uses; pauses 0.3 to 1.6 s). heard DIR (unverified) transcribes each pause at the 0.5 s guess (heard.json). `listen` and `turns` run Silero and Smart Turn. Main set: 336 pauses heard, ears median 1.06 s on a loaded CPU; held-out: 144 pauses, ears median 0.536 s.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2467 agent","e1102fb4:L2478 agent","e1102fb4:L2511 agent","e1102fb4:L2518 agent","e1102fb4:L2555 agent","e1102fb4:L2556 tool"],"by":["claude-code"]} -->

## F-voice-turns-4006 Smart Turn's cut counts came from the 2 s cap; Smart Turn fails the held-out check at every threshold
The 'cuts 25 -> 4' result for Smart Turn v3.2 at P(done) above 0.982 came from the 2 s cap, not from Smart Turn. The cap alone (`PAUSE_SET_DONE_ABOVE=1.01`, the judge never says yes) gives 0 cuts on the main set, with the same ears and her voice about 0.5 s later. Smart Turn cut finished Talks at every threshold tried: main P above 0.95 gives 12 cuts with 4 finished; P above 0.98 gives 2 cuts with 1 finished; held-out P above 0.98 gives 4 cuts with 1 finished. Its P(done) peaked near 0.9897 over 428 calls, so 0.982 sits close to the ceiling. ONNX Runtime 1.32 against 1.23 alone moved the cuts from 4 to 2 (the reviewer's run; this container has 1.23.2). All Linux, on made-up Kokoro voices; not measured on the phone's Core ML build.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2893 agent","e1102fb4:L2898 tool","e1102fb4:L2888 tool","e1102fb4:L3043 agent"],"by":["claude-code"]} -->

## F-voice-turns-4007 The review-53 barge-in trial set (7 to 10 of 54) is not in any branch or note
Searched for '10 of 54' and '10/54' across all remote branches (git grep) and with the context-librarian search for barge-in false stops. No note or branch holds the trial set, so the 7 to 10 of 54 result cannot be rerun from the repo.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3205 tool","e1102fb4:L3214 agent","e1102fb4:L3216 tool"],"by":["claude-code"]} -->
