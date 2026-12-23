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

## F-audio-01 D-47 upload rate travels in audio_format
D-47 implemented in f3e9cf0 (claude/v15-perf): uploads 16 kHz PCM16 in 6,400-byte chunks (AudioFormat.upload*), replies 24 kHz (AudioFormat.reply*; old sampleRate/bytesPerSecond = reply). The rate is carried in the existing audio_format string (pcm16_16k_mono) on talk_request and POST /audio, not a new field: request fixtures' model_dump equality stays intact and an older Bridge 422s a 16 kHz upload instead of mis-hearing it. Missing/pcm16_24k_mono = 24 kHz. Bridge transcribe(pcm, sample_rate=) sends the WAV at that rate unconverted. UtteranceRecorder default stays 24 kHz (existing WakeWord tests); PhoneWakeCapture passes the upload rate. Lab default upload is 16 kHz; budget re-recorded.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-voice-04 Kokoro via ONNX Runtime on a Linux x86 build machine: real-time factor 0.21-0.24
On the Linux build machine (4 cores), Kokoro-82M through ONNX Runtime 1.23.2 with no PyTorch made speech in 0.21-0.24 of its length, and whisper heard it back word for word. The voice is the stock af_heart, not her own. Not measured on the user's Mac.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L754 tool","984b05f9:L863 agent"],"by":["claude-code"]} -->

## F-voice-05 Talk loop against amika-brain: 6 of 6 with base.en, 5 of 6 with small.en
Stand-in talk loop after the move: 7 of 7 (its own models, L500). Against amika-brain with the stand-in's small test model: the first small.en run failed the barge-in check; with base.en it passed 6 of 6. small.en writes "goodnight" as one word, which the spelling score marks as a miss (5 of 6). Models: hexgrad/Kokoro-82M for the voice, Qwen2.5-0.5B-Instruct for the mind.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L452 agent","984b05f9:L457 tool","984b05f9:L469 agent","984b05f9:L500 tool"],"by":["claude-code"]} -->

## F-perf-01 Latency lab: time to first voice (simulated, not measured on devices)
docs/PERF.md. Simulated with assumed delays (fake OpenAmika: brain 700 ms first sentence +450/sentence, TTS 120 ms + RTF 0.15, 3x2 s reply; WatchConnectivity 60 ms, 120 KB/s). /audio p50 3.6-4.6 s for 1-15 s utterances, 63-79% = waiting for whole reply + all TTS: misses spec 16.4's 2.5 s. Sentence-first lab prototype: 1.78/1.90/2.37/2.70 s (meets 2.5 s up to 10 s). Raw 48 KB/s mic PCM needs WatchConnectivity faster than that (not measured). Relay fixes D-20. CI job 'latency' gates p50 vs perf/budget.json (+10% +150 ms).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-openamika-02 OpenAmika has no API key and no user id; Talk goes through brain Socket.IO
Read from source at OpenAmika commit eaf2a641 (not run: needs Windows + NVIDIA). Ports are localhost-only with no auth; API_SERVER_KEY in the spec belongs to Hermes Agent, a helper OpenAmika calls. OpenAmika is single-user (one brain, one memory). Talk = Socket.IO to the brain on :5202, event message {text, turn_id, context, channel, voice}, then protect and speech_done (only speech_done archives the turn into memory). STT = POST :53000/api/v1/asr. TTS /api/tts_say is origin-guarded. Vision has no single-photo endpoint (stream via /ws/camera, read :8014/api/latest; default prompt is Chinese). Details: docs/OPENAMIKA_API.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["person"]} -->

## F-voice-07 Talk audio chain on B-lite: where the first sound waits (from code, not measured)
After his speech ends, the Watch waits 1.5 s of silence plus a 0.3 s tail (1.8 s minimum; VoiceCapture.swift, VoiceActivity.silenceToEnd = 1.5). The iPhone collects the whole clip and makes one POST /audio/stream; speech-to-text runs once on it with beam 1 (ears.py:42, PhoneModel.swift:387-402,996). Her brain releases segment 1 only when segment 2's tag starts; segments 2 and later wait for the whole reply (amika_brain/brain.py:285-306, persona.py:285-291). Kokoro makes one WAV per sentence with no streaming (openamika_protocol/voice.py:58-76, onnx_voice.py:90-101); each sentence waits for the ones before it. The iPhone holds back the last 9,600-B piece of each sentence until the next event arrives. A possible extra GET /api/voice_map runs when its 60 s cache has expired. bridge/streaming.py:299-307 logs first_audio_ms in done.timing, but no real streamed run with amika-brain and Kokoro is recorded; Server-Timing covers only /talk and /audio (openamika_link.py:15).

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L5468 subagent","984b05f9:L5474 agent","984b05f9:L5476 tool","984b05f9:L5485 tool","984b05f9:L5490 tool","984b05f9:L5496 tool"],"by":["claude-code"]} -->

## F-voice-08 The Bridge cleans text before splitting into sentences, so the voice's split must match it
Tried: voiced_sentences split the raw text on sentence ends. test_the_bridges_cleaning_and_splitting_still_finds_what_was_made failed: `assert 4 == 3` for 'I *really* missed you! "Did you sleep?" Okay… good.' (the Bridge gives 3 sentences, the raw split gave 4). Worked: voiced_sentences first applies the Bridge's cleaning (_BRACKETED_RE, _LANG_LABEL_RE, _MARKDOWN_RE, _QUOTES_RE from bridge/emotion.py and openamika_live.py), then splits; 14 passed.

<!-- librarian {"since":"2026-12-04","evidence":["7b272c4d:L649 tool","7b272c4d:L653 agent","7b272c4d:L654 agent","7b272c4d:L655 tool","7b272c4d:L658 agent","7b272c4d:L659 tool"],"by":["claude-code"]} -->

## F-voice-09 The Bridge voices her later sentences only from deep_done
bridge/openamika_live.py: _on_brain handles deep_done (about line 728, turn.deep = data) and _stream_segments (line 621) voices each segment's sentences. Before 27e5cec amika-brain sent one deep_done per turn, so the Bridge had nothing of the later sentences until the reply was whole. docs/OPENAMIKA_API.md lines 228-229 describe deep_done.segments.

<!-- librarian {"since":"2026-12-04","evidence":["7b272c4d:L867 tool","7b272c4d:L870 tool","7b272c4d:L877 tool"],"by":["claude-code"]} -->

## F-voice-10 Intel run 47347853827: sending later segments as written made the gaps worse
Measured on the Intel runner (i7-8700B, 4 cores; gemma3:4b; Kokoro ONNX; 24 Talks each way, old and new in turn; medians), head f142a40. Old vs new: Talks with a gap over 0.1 s 13 vs 16 of 24 (bar at most 1); worst gap 2.06 vs 2.36 s (bar at most 0.3); first sound 16.5 vs 17.0 s (+0.49, bar at most +0.2); model 3.23 vs 2.71 tokens/s. All bars failed. Why it fails, per the agent: her model writes about as fast as Kokoro speaks, and her voice competes for the CPU, so early segments arrive later. Numbers read from the job log because artifact download is refused. Not measured: his ears, the device hops, the Watch's playback.

<!-- librarian {"since":"2026-12-04","evidence":["7b272c4d:L1378 agent","7b272c4d:L1379 tool","7b272c4d:L1399 agent"],"by":["claude-code"]} -->

## F-voice-11 Bridge clean_spoken fallback reads starred words as plain words
The Bridge's clean_spoken in amika-watch-bridge/bridge/emotion.py keeps the words of a starred span ('You have *taste*.' gives 'You have taste.'). The agent's reading (unverified, not tested) is that its fallback path reads '*smiles*' as 'smiles'. Not changed in round five.

<!-- librarian {"since":"2026-12-04","evidence":["a5fab8da:L2038 agent","a5fab8da:L2039 tool","a5fab8da:L2145 agent"],"by":["claude-code"]} -->

## F-voice-12 Pause-set judge, local Linux with base.en: listen-ahead numbers
112 finished Talks and 112 with a 0.4 to 1.4 s pause mid-thought, Kokoro stock voices, room noise. His last word to her ears median 0.544 s (bar 0.7 s: met), worst 0.687 s. The Watch's confirmed end median 1.836 s. Finished Talks confirmed from the provisional start 112 of 112. Provisional starts 138.8 per 100 Talks; dropped (he went on) 49.1 per 100. Her ears on dropped clips 24.21 s per 100 Talks. Her ears on the provisional clip median 0.481 s. Same words from the provisional clip as the whole clip 195 of 201. 25 Talks were cut by the Watch's own 1.5 s end, which the old rule does too. Not measured: a real Watch microphone and the WatchConnectivity hop, her brain's time on dropped turns.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L1561 tool","f42112dc:L1590 tool","f42112dc:L1599 tool"],"by":["claude-code"]} -->

## F-voice-13 Listen-ahead pause set: ears start 0.544 s after his last word (was 1.836 s), 0 early; the Watch's own 1.5 s end cuts 25
Intel-mac run 47477661178, job pause-set (ubuntu, swift:6.2-noble). The pause set has 112 finished and 112 mid-thought Talks (pauses 0.4 to 1.4 s), in 4 Kokoro stock voices with room noise. They were replayed through the shipped VoiceActivity and SpeculativeTurn (pauseToGuess 0.5 s, 0.2 s chunks).

Results:
- His last word to her ears, finished Talks: median 0.544 s (worst 0.687 s), against 1.836 s at the confirmed end.
- 112 of 112 finished Talks confirmed from the provisional start.
- Early or over him, from listen-ahead: 0.
- 25 Talks are cut inside a 1.2 or 1.4 s pause by today's 1.5 s rule. This happens old and new alike, so it is not listen-ahead's. In 23 of them voice in the tail drops the turn and the whole clip is sent. In 2 the held clip ends about 0.35 s before a soft onset that her ears hear as the same words.
- Starts: 138.8 per 100 Talks. Drops: 49.1 per 100. Her ears on dropped clips: 26.6 s per 100 Talks (base.en on the CI CPU).
- Same words from the provisional clip as from the whole clip: 193 of 201. The differences are a name's spelling (Tamsin/Tamzin), "6" vs "six", and fillers.
- From the provisional start to the drop: median 0.8 s (local replay of the same set).

Confirm sooner (item 5) is not built: 25 Talks already cut by 1.5 s show the pause set gives no room to shorten it.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-voice-14 Intel run 47483169948: reading a provisional turn in 16-token pieces missed the drop bars and slowed every new-round Tal
Intel run 47483169948 (claude/v15-fast-mind at 947d593, macos-15-intel, gemma3:4b CPU, ears base.en, Kokoro ONNX, 8 rounds, old/new in alternating blocks). New rounds read each provisional Talk's prompt in 16-token pieces (OllamaMind.stream piece_tokens, one token written per piece), so a drop stops at the piece under way.
- Drop bars missed: a Talk right after a drop vs none, per block: -1.21, +7.64, -2.78, -1.0 s (median of blocks -1.1 s; bar: <= 0 in every block). Ears after a drop 1.77 s vs 1.02 s none (0.75 s more; bar <= 0.3). Run 47477661178 without pieces: 7.72 vs 0.69 s.
- Stop landed (brain thread returned) median 0.07 s, worst 0.17 s; llama-server still finishes the piece under way.
- Cost: every new-round Talk read ~295-315 tokens at 77-87 ms per token (24-25 s) against old rounds' 23 (before) to 247 (none) tokens at ~49 ms per token. The pieces walk the whole fresh part of the prompt, already cached or not, so "before" lost its cache (294 tokens against 23), and each piece adds a written token and a chat template tail. Sooner bars from round 1 went to -12 to -21 s (missed).
- Backed out of brain.py/_segments and ollama.py stream. Next tried: her model's server at niceness 10 in new rounds (first_sound --nice-new, sudo renice).
Why: From the run's listen-ahead job log (first_sound and llama_log tables)

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-voice-15 Intel run 47489307714: her model server at niceness 10 did not keep a dropped read off his ears (6.34 s vs 0.54 s); roun
Intel run 47489307714 (claude/v15-fast-mind at b1eef49, macos-15-intel, gemma3:4b CPU, ears base.en, Kokoro ONNX, 8 rounds; first_sound --listen both --nice-new 10: Ollama serve and runner at niceness 10 in new rounds, 0 in old, via sudo renice; set in every round).
- Drop bar missed: dropped - none per block -0.46, +0.56, -0.83, +1.01 s (median of blocks +0.05). Ears after a drop 6.34 s vs 0.54 s none (bar <= 0.3 missed).
- Sooner (old - new), median of blocks: none 2.24 s (met), before 0.89 s (missed, bar 1.0; worst 0.62), during 0.48 s (met). Within each block "none" and "before" at nice 10 were no slower than at nice 0, but that includes listen-ahead's earlier ears: the niceness's own cost is not measured.
- Product: Ollama on his Mac is started by the Ollama app; setup-mac.sh only sets its environment (launchctl setenv, login item com.amika.ollama-env), so there is no Ollama plist for a Nice key. Not changed (lead: option a only on bars met).
- Round 2 ends here per the lead; pieces backed out (F-voice-14); shipped behaviour as in run 47477661178.
Why: From the run's listen-ahead job log

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-voice-17700 The iPhone's speech-to-text: which paths write sentence ends
From the code and Apple's doc pages, not measured on a device: SpeechAnalyzer's SpeechTranscriber has only the .etiquetteReplacements TranscriptionOption, with no punctuation switch, and Apple's page does not say whether it writes sentence ends. The SFSpeechRecognizer fallback in AmikaPhone/Services/LiteAmika.swift (transcribeWithSFSpeech, about line 140) never sets addsPunctuation, which Apple's page reads as off by default. The Mac path's OpenAmika speech-to-text (SenseVoice) and the faster-whisper stand-in both punctuate.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L11076 agent","722d2df1:L11084 agent","722d2df1:L11087 tool","722d2df1:L11104 agent"],"by":["claude-code"]} -->

## F-voice-97200 Int16 reads over Data bytes: bindMemory can read misaligned; loadUnaligned is the safe form
`raw.bindMemory(to: Int16.self)` over a Data buffer's bytes can read misaligned. The safe form in the repo is `raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self)`, used in AmikaPhone/Services/LiteAmika.swift:177 and AmikaCore/Sources/AmikaCore/Lab.swift:609. The same bindMemory pattern is at AmikaPhone/Services/WakeVerifier.swift:78, AmikaWatch/Services/AudioManager.swift:703 and AmikaCore/Sources/AmikaCore/VoiceCapture.swift:87. As of L8847 none of these is fixed; the lead was asked who writes the WakeVerifier fix.

<!-- librarian {"since":"2026-12-13","evidence":["01e77706:L8834 tool","01e77706:L8844 tool","01e77706:L8847 agent","01e77706:L8853 agent"],"by":["claude-code"]} -->

## F-voice-63900 Old peak reader on a misaligned Data slice did not trap in a Linux probe
The old peak(ofPCM16 data: Data) (bindMemory to Int16 over a Data slice) ran on a slice with startIndex 1 and printed peak 10000 with exit 0. An AddressSanitizer build of the same probe reported only leaks from the probe itself, not a misaligned access.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L7251 tool"],"by":["claude-code"]} -->

## F-voice-2000 VoiceCapture.swift peak reads PCM with bindMemory(to: Int16.self) on possibly sliced Data
AmikaCore/Sources/AmikaCore/VoiceCapture.swift:87 (VoiceActivity.peak(ofPCM16:)) reads Data with raw.bindMemory(to: Int16.self), the same unaligned-read pattern the Watch player had. The watch-real session did not change it (it is not that session's file) and reported it to the lead, who decides.

<!-- librarian {"since":"2026-12-13","evidence":["3258b9fc:L3544 tool","3258b9fc:L3549 agent"],"by":["claude-code"]} -->

## F-voice-16 Kokoro-82M speed on the 4-core CPU and the lead-time correction
Kokoro-82M on the 4-core CPU runs at 2.0x realtime with 2 threads and 3.3x with 4. On a busy CPU with 4 threads it drops to 0.17 to 0.36x, so set the thread count (VOICE_THREADS) to match. Kokoro audio runs about 55 ms ahead of the cumulative pred_dur, corrected by AUDIO_LEAD in voice.py. kokoro 0.8 and later, which expose pred_dur and word timestamps, need Python below 3.13. This is a stand-in voice measurement, not a measured device result.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L3838 subagent"],"by":["claude-code"]} -->

## F-voice-17 Kokoro-82M copy in use: revision and file hashes
The Kokoro-82M copy used here is hexgrad/Kokoro-82M revision f3ff3571791e39611d31c381e3a41a3af07b4987 (2025-04-10; no later commit on main). kokoro-v1_0.pth sha256 496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4; voices/af_heart.pt sha256 0ab5709b8ffab19bfd849cd11d98f75b60af7733253ad0d67b12382a102cb4ff. Both match the hashes Hugging Face records for that revision, and the kokoro package loads them with torch weights_only=True (pipeline.py:147). The research survey says the hexgrad account was taken over on 2026-11-18; that report was not independently verified. Pin every Kokoro download by revision and hash.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L4464 agent","ca86516d:L4465 tool","ca86516d:L4473 tool","ca86516d:L4484 agent"],"by":["claude-code"]} -->

## F-voice-18 Kokoro speed on the Intel runner varies about twofold between runs
Kokoro ran at 0.74 of real time in one Intel runner run and 1.48 in another. Any claim that Kokoro is fast enough on the user's Mac is not measured until that Mac runs it.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L10757 agent"],"by":["claude-code"]} -->

## F-voice-19 Her tones: Kokoro stock voices with 8 emotion tones, measured on the Intel runner
Before this change, every live reply on the Intel Mac used one Kokoro voice (af_heart), and the Bridge's emotion tag was dropped before the voice received it (tag_of in amika-brain/openamika_protocol/voice.py). Her-tone adds 8 tones chosen from the tag.
Intel run 47283129574 on c156949d (success, 57 passed): happy against sad and calm against excited differ on rate, F0 median, F0 range and energy (|d| of at least 0.8 on all four, per the merge message). The first segment is within 0.15 s of the stock voice (bar 0.2 s). Real-time factor is at most 3.6% slower than stock (bar 10%).
Her own clips exist only on the user's Mac, so her own voice is not measured. The sample pair docs/samples/her-tone/happy.wav and sad.wav uses Kokoro stock voices; the user was asked to listen and say whether each sounds like its feeling.

<!-- librarian {"since":"2026-12-04","evidence":["ca86516d:L20376 tool","ca86516d:L20379 tool","ca86516d:L20388 tool","ca86516d:L20399 agent","ca86516d:L20411 agent","ca86516d:L20418 agent"],"by":["claude-code"]} -->

## F-voice-20 Intel 4-core: model writes about as fast as she speaks; overlapping voice slows both
On the Intel runner (i7-8700B, 4 cores) gemma3:4b writes at about 3.2 tokens/s, roughly her speaking speed. Running her voice while the model writes slowed the model by 16% and the voice by 19% (run 47347853827). First-word's reading-ahead test (Intel run 47334186157) gave first sound 17.77 s against 17.14 s, so it was not shipped. First sound on this runner is about 16.5 s; the 6-core Mac is not measured.

<!-- librarian {"since":"2026-12-04","evidence":["ca86516d:L21743 agent","ca86516d:L22114 agent","ca86516d:L21884 agent"],"by":["claude-code"]} -->

## F-voice-4001 Smart Turn has no Core ML build on Hugging Face; the Watch plays her voice from a separate engine
pipecat-ai/smart-turn-v3@f766f81d has only ONNX files (v3.0, v3.1/v3.2 cpu int8 8.68 MB and gpu fp32 32.4 MB). The phone-ship entry smart_turn is pending; PhoneTurnJudge (Core ML, input_features of 80 mels by 800 frames) stays off and the iPhone keeps the 1.5 s end until a Core ML file is filled in. Echo (voice-turns item 3) not done: the Watch's mic engine (AudioManager.swift MicRecorder) and her player (AudioManager.swift, its own AVAudioEngine and AVAudioPlayerNode) are separate engines, so Apple's voice processing has no reference for her voice there; merging them needs the macOS simulator.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
