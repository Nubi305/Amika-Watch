---
title: Notes from branch claude/v15-voice-turns
type: branch-notes
branch: claude/v15-voice-turns
---
# Notes from branch `claude/v15-voice-turns`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-voice-4000 Voice-turns pause set: Smart Turn v3.2 at P(done)>0.982 cuts 4 (was 25), ears 0.477 s, 0 early; her voice median 2.272 s
Linux, this container, pause set of 224 Talks (Kokoro stock voices). End of turn by meaning: iPhone asks Smart Turn v3.2 (ONNX int8, pipecat-ai/smart-turn-v3@f766f81d) once per 0.2 s pause; yes above 0.982 ends the turn, else the 2 s cap. Before (1.5 s quiet): 25 cuts, ears median 0.544 s, 0 early, voice median 1.836 s. After: 4 cuts, ears 0.477 s (worst 0.687), 0 early, voice median 2.272 s (only 50 of 112 finished Talks get a yes; the rest wait for the cap). Threshold chosen on am_michael+am_adam (lowest with <=2 cuts), held-out bm_george+bf_emma: 2 cuts, 0 early, ears 0.500, voice 2.316. pipecat's default 0.5 cuts 42 (Kokoro speaks each half as a whole sentence). 0.98 gives 5 cuts and voice 0.728 on the whole set but 2.311 on held-out voices: not robust. Model time on Linux, one thread: median 0.048 s, p90 0.063 s over 360 calls. Details: docs/research/VOICE_TURNS_2026-12.md.

**Retired 2026-12-19:** Its 25 -> 4 cut claim came from the 2 s cap, not from Smart Turn; replaced by the restated finding on the Smart Turn cei

<!-- librarian {"since":"2026-12-19","updated":"2026-12-19","evidence":[],"by":["agent","claude-code"]} -->

## F-voice-4001 Smart Turn has no Core ML build on Hugging Face; the Watch plays her voice from a separate engine
pipecat-ai/smart-turn-v3@f766f81d has only ONNX files (v3.0, v3.1/v3.2 cpu int8 8.68 MB and gpu fp32 32.4 MB). The phone-ship entry smart_turn is pending; PhoneTurnJudge (Core ML, input_features of 80 mels by 800 frames) stays off and the iPhone keeps the 1.5 s end until a Core ML file is filled in. Echo (voice-turns item 3) not done: the Watch's mic engine (AudioManager.swift MicRecorder) and her player (AudioManager.swift, its own AVAudioEngine and AVAudioPlayerNode) are separate engines, so Apple's voice processing has no reference for her voice there; merging them needs the macOS simulator.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-4000 Voice-turns: end of turn by meaning ends the turn at Smart Turn P(done) above 0.982
Decision: when Smart Turn v3.2 gives P(done) above 0.982 at a 0.2 s pause, the turn ends at once; otherwise the 2 s silence cap ends it. Shipped as TurnEnd.doneAbove (unverified) = 0.982.
Why: at pipecat's default 0.5, 42 of 224 Talks were cut inside his pause (1 early). At 0.982 the judge gave 4 cuts, 0 early, and his last word to her ears median 0.477 s against the 0.744 s bar. The threshold was swept on the tune voices (am_michael, am_adam) and checked on the held voices (bm_george, bf_emma).
Rejected: 0.5 (pipecat default: 42 cuts, 1 early); 0.9 (24 cuts). 0.99 gave 0 cuts and 0 early but her voice median 2.335 s. Why 0.982 over 0.99 is not stated in the transcript.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L380 agent","e1102fb4:L386 agent","e1102fb4:L390 tool","e1102fb4:L395 agent","e1102fb4:L424 agent","e1102fb4:L539 tool"],"by":["claude-code"]} -->

## D-4001 Voice-turns: the Watch's own end is the 2 s cap; the iPhone ends the turn
Decision: the Watch's recorder VoiceActivity takes `endAfter` = `TurnEnd.silenceCap` (2 s). The iPhone sends speech_ended by meaning, or after 1.5 s when there is no Smart Turn model.
Why: the Watch's own 1.5 s end cut pauses the iPhone had kept open (code comment in AudioManager.swift: 'so it never cuts a pause the iPhone kept open').
Rejected: keeping the Watch's 1.5 s end.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L582 agent"],"by":["claude-code"]} -->

## F-voice-turns-4000 Echo on barge-in: Apple VP cannot see the Watch speaker; LocalVQE 200K reaches the no-echo bar on made-up audio
Barge-in listens on the iPhone mic only while her voice plays on the Watch; Apple voice processing has no reference for another device's speaker, so it fails by construction (not measured on device). Echo set, 54 made-up Kokoro clips per side, shipped SpeechHysteresis+BargeIn replay: raw mic false stops 48/54; no echo 0/54 (caught 27/54); LocalVQE v1.4 aec-200K 0/54 (caught 30/54); aec-2.7K 4/54. Interruptions with comma pauses are missed even with no echo: BargeIn's 1.0 s continuous confirm resets on each pause. LocalVQE not built into the app; crisis screen keeps the raw mic.
Why: Measured on the echo set (amika-brain/tools/echo_set.py, docs/research/VOICE_TURNS_2026-12.md step 5)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-4002 Voice turns step 3: the iPhone's turn end uses Silero hysteresis; ask after 0.15 s, done above 0.98
Decision: On the iPhone, a judged Watch turn hears voice with Silero VAD 6.3 (32 ms windows) through AmikaCore SpeechHysteresis (onset 0.5, offset 0.35, 0.25 s to confirm) in place of one peak threshold. Smart Turn is asked at each pause after 0.15 s of quiet and ends the turn above 0.98.
Why: the first settings (ask after 0.2 s, threshold 0.982) gave 5 cuts and 0.479 s ears on the pause set, which failed the 4-cut bar; the tuned settings gave 3 cuts, 0 early, 0.433 s ears and a 0.737 s voice median.
Rejected: the 0.2 s ask and 0.982 threshold from step 1.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L1243 tool","e1102fb4:L1305 agent","e1102fb4:L1126 tool","e1102fb4:L2053 agent"],"by":["claude-code"]} -->

## D-4003 Voice turns step 4: an empty transcript listens again quietly on the Watch and iPhone
Decision: when the iPhone or Bridge returns stt_empty (no words heard), in an open Voice Chat the Watch cancels the reply, shows no line, plays no voice, adds no transcript entry, and reopens the mic with no haptic; two empty listens in a row still end the talk. On the iPhone, a Watch turn gets no Chat line. Tap-and-hold modes and the iPhone's own turns keep the "I didn't catch that" line.
Why: the brief's step 4 (Voice Chat: empty transcript after speech -> startListening, no line, no turn). Tap-and-hold and iPhone-own turns keep the line because nobody is waiting to speak again there.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L975 agent","e1102fb4:L1776 agent","e1102fb4:L2119 agent","e1102fb4:L2269 agent"],"by":["claude-code"]} -->

## D-4004 Voice turns step 5: echo measured first; LocalVQE tested as a test tool only, not built into the app
Decision: Apple voice processing is not used for barge-in echo. LocalVQE (Apache-2.0) was measured on made-up audio through tools/echo_set.py; its 200K model is the best option measured, but it is not built into the iPhone app. The crisis screen keeps the raw mic.
Why: barge-in listens only while her voice plays on the Watch, so Apple's processing has no reference signal for that speaker (L1932). LocalVQE's README warns it may soften screaming or crying, so the crisis screen stays on the raw mic.
Rejected: moving her playback into the same AVAudioEngine as Apple's voice processing (it only helps when the iPhone plays her, and that case has no barge-in today).

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L1932 agent","e1102fb4:L1941 agent","e1102fb4:L2178 agent","e1102fb4:L2269 agent"],"by":["claude-code"]} -->

## F-build-4000 Copying AmikaCore/.build into a git worktree breaks the Swift build
Tried: copied AmikaCore/.build into a git worktree to save a rebuild, then ran check_all.sh there. Error: `<unknown>:0: error: missing required module 'SwiftShims'` (module paths pointed into the other tree). Worked instead: a clean build in the worktree with no copied .build; the gate then exited 0.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L1682 agent","e1102fb4:L1687 agent","e1102fb4:L1989 tool","e1102fb4:L2036 tool"],"by":["claude-code"]} -->

## F-ci-4000 A Compile dispatch on a branch cancels that branch's running Compile
compile.yml has concurrency group `compile-${{ github.ref }}` with `cancel-in-progress: true`, so a second dispatch on the same branch cancels the running one. Dispatch the next Compile only after the previous one completes.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2190 agent","e1102fb4:L2196 agent"],"by":["claude-code"]} -->

## F-ci-4001 Compile 50528198702 core-mac failed on a GitHub clone error before any test ran
core-mac failed after 9 s at the package resolve step: `warning: 'swift-asn1': skipping cache due to an error: Failed to clone repository https://github.com/apple/swift-asn1.git` (also swift-crypto), then SWIFT-TEST-BUILD failed. The apple job passed. A rerun of the branch head (Compile 50529956722 on ed5f52e) passed both jobs. Treat as a runner-side transient, not the code.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2213 tool","e1102fb4:L2218 tool","e1102fb4:L2251 tool"],"by":["claude-code"]} -->

## F-voice-turns-4001 Barge-in misses interruptions with comma pauses even with no echo
BargeIn's 1.0 s continuous-speech confirm resets at each comma pause. On the echo set, interruptions with comma pauses were caught 0 of 27 times even with the no-echo control; the other lines were caught often. Reported to the lead, not changed in this branch.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L1881 tool","e1102fb4:L2269 agent"],"by":["claude-code"]} -->

## F-voice-turns-4002 LocalVQE builds and runs on Linux for the echo test; not for the app
LocalVQE commit cf5bac96 (github.com/localai-org/LocalVQE) builds with cmake from its ggml folder after `git submodule update --init --depth 1`; it needs libsndfile1-dev. Pinned weights: LocalAI-io/LocalVQE revision 29ca38495cba9d6393a92a4dd890f28dd81f758d, localvqe-v1.4-aec-200K-f32.gguf and localvqe-v1.4-aec-2.7K-f32.gguf. Speed: about 3.5 s wall per 7.9 s clip on a 4-core Linux container, model load included.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L1426 tool","e1102fb4:L1431 agent","e1102fb4:L1443 tool","e1102fb4:L1509 agent"],"by":["claude-code"]} -->

## D-4005 Watch's own end waits for the iPhone to judge a turn (turn_judged)
Decision: the Watch keeps its 1.5 s end unless the iPhone sends `turn_judged` for that turn; then the Watch's end is the 2 s cap (TurnEnd.silenceCap).
Why: review-53 MUST 1. Without the message the Watch's 1.5 s end cut turns the iPhone's end-of-turn judge was still holding open.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2323 agent","e1102fb4:L2336 agent","e1102fb4:L2408 tool"],"by":["claude-code"]} -->

## D-4006 Option (c): end by the words heard at the 0.5 s guess (ThoughtEnd), candidate
Decision: for an unjudged turn that hears words, the iPhone ends the turn after 1.5 s of quiet when the words at the 0.5 s guess read as finished, and after 2.0 s when they stop mid-thought (ThoughtEnd.endAfter(heard:)). Candidate, not pushed.
Why: the lead's decision rule (fewest cuts on held-out, no finished Talk cut, median voice start no more than +0.2 s over 1.836 s). Held-out mid-thought cuts: 6 with (c), against 14 at 1.5 s. Voice median 1.832 s with (c).
Rejected: fixed 2.0 s (1 held-out cut, but voice median 2.33 s fails the +0.2 s bar); fixed 1.5 s (14 held-out cuts).

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2274 agent","e1102fb4:L2720 tool","e1102fb4:L2729 agent"],"by":["claude-code"]} -->

## F-tests-4000 Swift #expect cannot take a mutating call; a new enum case breaks exhaustive switches in tests
Tried: #expect(end.feed(...)) (unverified) and #expect(t.words(...)) (unverified) on mutating members. Error: 'cannot use mutating member on immutable value: '$0' is immutable'. Fix: assign to a let first, then #expect. Adding `.hear` to PhoneSpeechEnd.Step broke TurnEndTests.swift:159 with 'switch must be exhaustive'; fixed by adding a `case .hear` branch.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2670 tool","e1102fb4:L2678 agent","e1102fb4:L2686 tool","e1102fb4:L2694 agent"],"by":["claude-code"]} -->

## F-voice-turns-4003 Smart Turn's Core ML build is pending, so the judge is off on device
`smart_turn` in PhoneModels/phone_models.json reads 'Smart Turn v3.2 (end of turn; Core ML build pending)'; PhoneTurnJudge's `isReady` is false on a device, so no end-of-turn judgment runs there today.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2279 agent","e1102fb4:L2288 agent"],"by":["claude-code"]} -->

## F-voice-turns-4004 Smart Turn threshold sweep on held-out and main sets
On the main set, P(done) above 0.95 cuts 4 finished Talks (all bm_george). On the held-out set, above 0.98 cuts one finished Talk (hfin-10-bm_lewis), and above 0.99 cuts none but its median voice start is 2.329 s, so the higher threshold buys no earlier voice.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2578 agent","e1102fb4:L2583 tool"],"by":["claude-code"]} -->

## F-voice-turns-4005 Pause-set held-out tooling and commands
python tools/pause_set.py make DIR --held-out (unverified) builds the 96-Talk held-out set (eight stock voices the main set never uses; pauses 0.3 to 1.6 s). heard DIR (unverified) transcribes each pause at the 0.5 s guess (heard.json). `listen` and `turns` run Silero and Smart Turn. Main set: 336 pauses heard, ears median 1.06 s on a loaded CPU; held-out: 144 pauses, ears median 0.536 s.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2467 agent","e1102fb4:L2478 agent","e1102fb4:L2511 agent","e1102fb4:L2518 agent","e1102fb4:L2555 agent","e1102fb4:L2556 tool"],"by":["claude-code"]} -->

## D-4007 Turn end on devices: 1.5 s, or 2.0 s when the words end mid-thought (review-53 option c); Smart Turn stays off
Compared on the main pause set (224) and a fresh held-out set (96 Talks, 8 voices not in the main set): (a) 1.5 s fixed 25/14 cuts; (b) 2.0 s fixed 0/1 cuts but voice +0.5 s; (c) ThoughtEnd words-aware 11/6 cuts, 0 finished cut, voice 1.836/1.832 s; (d) Smart Turn fails at every threshold (finished Talk cut when fast, the 2 s cap when not). Chosen: (c), via AnalyzerSpeech within 0.8 s on the iPhone and the pause_held WC message. The Watch keeps 1.5 s unless the iPhone sends turn_judged. Smart Turn isReady stays false until recalibrated on its Core ML build and passes the held-out check. Details: docs/research/VOICE_TURNS_2026-12.md section Review 53.
Why: Lead's review-53 rule: fewest held-out cuts with no finished Talk cut and voice within +0.2 s of 1.836 s; only (c) passe

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-voice-turns-4006 Smart Turn's cut counts came from the 2 s cap; Smart Turn fails the held-out check at every threshold
The 'cuts 25 -> 4' result for Smart Turn v3.2 at P(done) above 0.982 came from the 2 s cap, not from Smart Turn. The cap alone (`PAUSE_SET_DONE_ABOVE=1.01`, the judge never says yes) gives 0 cuts on the main set, with the same ears and her voice about 0.5 s later. Smart Turn cut finished Talks at every threshold tried: main P above 0.95 gives 12 cuts with 4 finished; P above 0.98 gives 2 cuts with 1 finished; held-out P above 0.98 gives 4 cuts with 1 finished. Its P(done) peaked near 0.9897 over 428 calls, so 0.982 sits close to the ceiling. ONNX Runtime 1.32 against 1.23 alone moved the cuts from 4 to 2 (the reviewer's run; this container has 1.23.2). All Linux, on made-up Kokoro voices; not measured on the phone's Core ML build.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2893 agent","e1102fb4:L2898 tool","e1102fb4:L2888 tool","e1102fb4:L3043 agent"],"by":["claude-code"]} -->

## D-4008 Empty-words replies that carry the crisis card are never quiet
Decision: EmptyWords.quietOnPhone and EmptyWords.listensAgain return false when care?.showsCard is true, on both devices; the Watch also checks the care it kept from earlier chunks of the turn (receiver.care). A flagged reply keeps its Chat line and card, and the Watch does not reopen the mic over it.
Why: crisis audit hole 9, from the lead's audit: 'a Bridge flag on an "empty words" reply is dropped'. The reply had no Chat line, so no card showed, and the Watch listened again.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3109 tool","e1102fb4:L3151 agent","e1102fb4:L3162 agent","e1102fb4:L3176 agent"],"by":["claude-code"]} -->

## D-4009 Voice barge-in ships off by default behind its switch
Decision: the 'Stop her when I talk' switch (Lite Amika, LiteVoice.bargeIn) defaults to off; a choice the user already saved is kept. The footer says it is off at first, and docs/KNOWN_ISSUES.md gives the numbers, marked as the reviewer's run.
Why: the lead's second option. The review-53 trial's false stops rose from 7 to 10 of 54 in a quiet room, and its trial set is not in the repo, any branch or the notes, so the agent could not rerun it to show 7 or fewer.
Rejected: rerunning the trial to bring false stops to 7 or fewer (no trial set available).

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3220 agent","e1102fb4:L3226 agent","e1102fb4:L3257 agent","e1102fb4:L3351 agent"],"by":["claude-code"]} -->

## F-crisis-4000 Bridge empty-words replies carry no care; the iPhone's do
The Bridge's empty-words replies (amika-watch-bridge/bridge/app.py:263 and bridge/streaming.py:593, stt_empty) never carry care. The iPhone's empty-words reply (AmikaPhone/Models/PhoneModel.swift:1178, the lite path) does, because CrisisBackstop.screened(original:) copies the Bridge's care from the original reply. So a flagged Bridge reply followed by an empty transcript could hide its card; fixed in 8286ffe.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3184 tool","e1102fb4:L3194 tool","e1102fb4:L3199 tool"],"by":["claude-code"]} -->

## F-docs-4000 KNOWN_ISSUES lives at docs/KNOWN_ISSUES.md, not the repo root
Tried: head -30 KNOWN_ISSUES.md from the repo root. Error: 'head: cannot open 'KNOWN_ISSUES.md' for reading: No such file or directory'. The file is docs/KNOWN_ISSUES.md.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3232 tool","e1102fb4:L3236 tool"],"by":["claude-code"]} -->

## F-merge-4000 Merging the lead fails when memory/.records.jsonl has local edits
Tried: git merge --no-edit origin/claude/epic-brown-wgr4lg with a local change to memory/.records.jsonl. Error: 'Aborting' then 'Merge with strategy ort failed.' What worked: git stash -q, git merge -q --ff-only origin/claude/v15-voice-turns, git merge --no-edit origin/claude/epic-brown-wgr4lg, then git stash pop.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3109 tool","e1102fb4:L3115 agent","e1102fb4:L3116 tool"],"by":["claude-code"]} -->

## F-ship-4000 App Intent text must not name Apple products (ITMS-90626)
App Store Connect dropped TestFlight builds 15 to 21 because an App Intent description said 'iPhone' (ITMS-90626). The lint `lint_intent_text.py` fails on Apple product names in App Intent text; write 'phone' and 'watch' instead. Export compliance: `ITSAppUsesNonExemptEncryption` is NO (D-64800), per the lead.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3072 tool"],"by":["claude-code"]} -->

## F-voice-turns-4007 The review-53 barge-in trial set (7 to 10 of 54) is not in any branch or note
Searched for '10 of 54' and '10/54' across all remote branches (git grep) and with the context-librarian search for barge-in false stops. No note or branch holds the trial set, so the 7 to 10 of 54 result cannot be rerun from the repo.

<!-- librarian {"since":"2026-12-20","evidence":["e1102fb4:L3205 tool","e1102fb4:L3214 agent","e1102fb4:L3216 tool"],"by":["claude-code"]} -->
