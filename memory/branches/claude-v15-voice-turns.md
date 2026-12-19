---
title: Notes from branch claude/v15-voice-turns
type: branch-notes
branch: claude/v15-voice-turns
---
# Notes from branch `claude/v15-voice-turns`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-voice-4000 Voice-turns pause set: Smart Turn v3.2 at P(done)>0.982 cuts 4 (was 25), ears 0.477 s, 0 early; her voice median 2.272 s
Linux, this container, pause set of 224 Talks (Kokoro stock voices). End of turn by meaning: iPhone asks Smart Turn v3.2 (ONNX int8, pipecat-ai/smart-turn-v3@f766f81d) once per 0.2 s pause; yes above 0.982 ends the turn, else the 2 s cap. Before (1.5 s quiet): 25 cuts, ears median 0.544 s, 0 early, voice median 1.836 s. After: 4 cuts, ears 0.477 s (worst 0.687), 0 early, voice median 2.272 s (only 50 of 112 finished Talks get a yes; the rest wait for the cap). Threshold chosen on am_michael+am_adam (lowest with <=2 cuts), held-out bm_george+bf_emma: 2 cuts, 0 early, ears 0.500, voice 2.316. pipecat's default 0.5 cuts 42 (Kokoro speaks each half as a whole sentence). 0.98 gives 5 cuts and voice 0.728 on the whole set but 2.311 on held-out voices: not robust. Model time on Linux, one thread: median 0.048 s, p90 0.063 s over 360 calls. Details: docs/research/VOICE_TURNS_2026-12.md.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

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
