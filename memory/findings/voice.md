---
title: Voice
type: findings
---
# Voice

## F-voice-01 Stale Watch report moved Talk replies to the iPhone
Commit 8e455f7 (voice): HourlyRuntime.speaker returns .phone for a Watch report older than 2 h as well as for charging, so a Watch-made Talk reply was spoken by the iPhone. Answer: D-57 (charging only). Source: docs/reviews/v15-voice-r2.md B1.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-voice-02 Rewriting a region of a shared Swift file by slice dropped another piece's code
voice-b commit 243cb9f replaced PhoneVoice (AmikaPhone/Services/PhoneAlwaysListening.swift) from 'func say' to the end of the class with a script and so deleted alive-b's lip-sync (startMouth, VoiceMouth.shared.stop). A merge was clean and took the deletion; review r4 caught it. Restored in ff97bcc with a source-scan test (theIPhonesVoiceStillFeedsHerMouth). When editing a file other pieces also change: replace exact lines, then diff the file against the lead (git diff origin/claude/epic-brown-wgr4lg -- file) and read every removed line.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-voice-03 Intel Mac voice numbers: her own voice is slower than real time, Kokoro fp32 is not
Run 46971494324 (macos-15-intel, i7-8700B 4 cores, 14 GB, stand-in voice model). Genie on CPU: RTF mean 1.86 Japanese, 2.45 English (1.5 to 3.8), first sound 2 to 24 s, load 36 to 81 s, peak 5.3 to 5.5 GB. Kokoro fp32: RTF 0.74, first sound 1.4 s, 0.5 GB. Kokoro int8: RTF 1.76 (slower than fp32). Decision D-69: live replies on Intel use Kokoro fp32; her own voice for lines made ahead. The user's 6-core Mac: not measured.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-voice-04 Kokoro via ONNX Runtime on a Linux x86 build machine: real-time factor 0.21-0.24
On the Linux build machine (4 cores), Kokoro-82M through ONNX Runtime 1.23.2 with no PyTorch made speech in 0.21-0.24 of its length, and whisper heard it back word for word. The voice is the stock af_heart, not her own. Not measured on the user's Mac.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L754 tool","984b05f9:L863 agent"],"by":["claude-code"]} -->

## F-voice-05 Talk loop against amika-brain: 6 of 6 with base.en, 5 of 6 with small.en
Stand-in talk loop after the move: 7 of 7 (its own models, L500). Against amika-brain with the stand-in's small test model: the first small.en run failed the barge-in check; with base.en it passed 6 of 6. small.en writes "goodnight" as one word, which the spelling score marks as a miss (5 of 6). Models: hexgrad/Kokoro-82M for the voice, Qwen2.5-0.5B-Instruct for the mind.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L452 agent","984b05f9:L457 tool","984b05f9:L469 agent","984b05f9:L500 tool"],"by":["claude-code"]} -->

## F-perf-01 Latency lab: time to first voice (simulated, not measured on devices)
docs/PERF.md. Simulated with assumed delays (fake OpenAmika: brain 700 ms first sentence +450/sentence, TTS 120 ms + RTF 0.15, 3x2 s reply; WatchConnectivity 60 ms, 120 KB/s). /audio p50 3.6-4.6 s for 1-15 s utterances, 63-79% = waiting for whole reply + all TTS: misses spec 16.4's 2.5 s. Sentence-first lab prototype: 1.78/1.90/2.37/2.70 s (meets 2.5 s up to 10 s). Raw 48 KB/s mic PCM needs WatchConnectivity faster than that (not measured). Relay fixes D-20. CI job 'latency' gates p50 vs perf/budget.json (+10% +150 ms).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-listening-01 Always listening: what watchOS/iOS allow (researched 2026-12-02)
Watch: WKBackgroundModes audio + AVAudioSession record/playAndRecord keeps recording in the background, but it must be started by a user tap in the foreground and cannot resume by itself after a call/Siri interruption (Apple engineer, developer.apple.com/forums/thread/750432, 751866). No documented time cap. Speech framework (SFSpeechRecognizer, SpeechAnalyzer) is NOT on watchOS (docs + WWDC25 session 277). SoundAnalysis with a custom Core ML model exists on watchOS 6+; background use undocumented. HKWorkoutSession keeps the app alive but mic use under it is undocumented; costs a logged workout + HR sensors. iPhone: audio background mode + active session = indefinite recording if activated in the foreground (DTS, forums/thread/826462); orange mic indicator; no GPU in background; on-device speech limits do not apply (WWDC19 256), background speech recognition undocumented. Free Apple ID: Background Modes and HealthKit allowed, Siri capability NOT (Apple's supported-capabilities tables). Porcupine/ONNX Runtime/sherpa-onnx: no watchOS. Battery cost: no published measurement (not measured).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-openamika-01 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO
Read from source at OpenAmika commit eaf2a641 (not run: needs Windows + NVIDIA). Ports are localhost-only with no auth; API_SERVER_KEY in the spec belongs to Hermes Agent, a helper OpenAmika calls. OpenAmika is single-user (one brain, one memory). Talk = Socket.IO to the brain on :5202, event message {text, turn_id, context, channel, voice}, then protect and speech_done (only speech_done archives the turn into memory). STT = POST :53000/api/v1/asr. TTS /api/tts_say is origin-guarded. Vision has no single-photo endpoint (stream via /ws/camera, read :8014/api/latest; default prompt is Chinese). Details: docs/OPENAMIKA_API.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->
<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-audio-01 D-47 upload rate travels in audio_format
D-47 implemented in f3e9cf0 (claude/v15-perf): uploads 16 kHz PCM16 in 6,400-byte chunks (AudioFormat.upload*), replies 24 kHz (AudioFormat.reply*; old sampleRate/bytesPerSecond = reply). The rate is carried in the existing audio_format string (pcm16_16k_mono) on talk_request and POST /audio, not a new field: request fixtures' model_dump equality stays intact and an older Bridge 422s a 16 kHz upload instead of mis-hearing it. Missing/pcm16_24k_mono = 24 kHz. Bridge transcribe(pcm, sample_rate=) sends the WAV at that rate unconverted. UtteranceRecorder default stays 24 kHz (existing WakeWord tests); PhoneWakeCapture passes the upload rate. Lab default upload is 16 kHz; budget re-recorded.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->
<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->
