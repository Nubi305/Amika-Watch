# REUSE: what Amika takes from free open-source projects

Researched 2026-12-02. Each area (voice loop, on-device ML, companion brain, avatar, Watch apps, integrations, ops, agent skills) had a scout session and a skeptic session. Where the two disagreed, this plan follows the skeptic. Nothing here has been installed or measured on your devices unless it says so (R-002).

**Licenses.** "Code" means the repository's LICENSE. "Weights" means the model's own license, which is often different. Every license below was read from the project's LICENSE file, README or model card during those sessions. "Not checked" means nobody could read it, usually because huggingface.co was unreachable. Copy rules for this public repo:
- MIT, Apache-2.0, BSD, file-level MPL-2.0 and CC0 code may be copied with its notice.
- GPL, AGPL and non-commercial (NC) code is only run alongside or read for patterns.
- Model weights, her MekaHime voice and the private locked look are downloaded or kept on the PC and never committed (D-009).

## The short version

- **Hearing and taking turns:**
  - On the PC, Smart Turn decides from your voice when you have finished.
  - On the iPhone, Apple SpeechAnalyzer and FluidAudio do the listening and give Lite Amika a voice.
  - On the Watch, Silero VAD gates what gets sent to the iPhone.
- **Looking alive:**
  - See-through splits the locked portrait into layers.
  - Anime2.5DRig rigs those layers so she blinks, glances, sways and turns.
  - A Swift port of uLipSync moves her mouth from whatever audio is playing, on the Watch, the iPhone and in Lite mode.
- **Reaching you while the app is closed:** Apprise sends Bark alerts, and Bark's new `soundUrl` rings in her own voice.
- **Staying signed with a free Apple ID:**
  - AltStore drops the Watch app.
  - WatchBridge is the only free Windows tool found that installs Watch companions. Test it first.
- **Knowing she talks well:** DeepEval with a local Ollama judge and our own local voice adapters.

## Fix first (problems found during the research)

1. **Pin Kokoro weights by revision and SHA-256 everywhere.** Someone took over the hexgrad/Kokoro-82M Hugging Face account on 2026-11-18 and served altered weights that passed Hugging Face's scans, according to the Kokoro-FastAPI README. "Anything pulling the latest weights would have pulled it." This covers the CI stand-in voice (`kokoro` package, docs/briefs/talkloop.md) and any FluidAudio model. Owner: voice/streaming.
2. **Stop pointing to AltStore.** It does not install Apple Watch apps: altstoreio/AltStore issue #229 has been open since 2020. The pointers to remove are docs/INSTALL.md lines 71–75 and resideload.sh's `altstore()` hint, printed at lines 124, 145 and 172. Owner: installer.
3. **Pin xcodegen in CI.** ci.yml lines 45 and 140 run `brew install xcodegen` with no version, and the Nov 2026 releases changed defaults. Owner: design/CI.
4. **Decide on crisis handling (Decision 1) before anyone builds a guard.** Spec 18.2 assumes OpenAmika handles self-harm, but OpenAmika's code has no crisis handling.

---

## 1. Adopt now

### 1. Smart Turn v3.2: end of turn judged from your voice, not from silence
- **Link:** https://github.com/pipecat-ai/smart-turn
- **License:** code BSD-2-Clause (Daily). Weights BSD-2-Clause (the README says "truly open model", and the Hugging Face tag on pipecat-ai/smart-turn-v3 agrees). Training-data license not stated.
- **What it does:** an 8 MB int8 ONNX classifier built on a Whisper-tiny base, covering 23 languages including English and Chinese. From up to 8 s of 16 kHz audio it decides whether you have finished. Today OpenAmika commits a turn after a fixed 500 ms pause. With Smart Turn she answers sooner when you are done and waits when you say "um… and then".
- **Owner:** voice/streaming.
- **First step:** build this into the Bridge's /live relay, which does not exist yet (there is no bridge/live_dialog.py).
  - OpenAmika sends a `partial` event 32 ms into each pause. When it arrives, run `predict_endpoint` on the buffered PCM.
  - If the model says the turn is complete, send OpenAmika's `{"type":"stop"}`.
  - Write a fake-clock test first.
  - Add a test for "you keep talking after an early stop": `stop` resets the utterance, so that speech becomes a new turn instead of being merged.
  - Download the int8 ONNX at install time with a pinned hash.
- **Watch out:**
  - The gain is at most about 300 ms per turn and is not measured. OpenAmika already prunes a committed turn when you keep talking.
  - inference.py imports `transformers` only for WhisperFeatureExtractor. Copy a small feature extractor (BSD-2 allows this, keep the notice) rather than adding transformers to the Bridge.
  - CPU latency on your PC is not measured.
  - Later, as an upstream PR: gate OpenAmika's 500 ms commit with the same model (see section 2).

### 2. Lite Amika's ears and voice: Apple SpeechAnalyzer + FluidAudio
- **Links:** https://developer.apple.com/documentation/speech/speechanalyzer · https://github.com/FluidInference/FluidAudio
- **License:**
  - SpeechAnalyzer is part of the iOS 26 SDK. The system installs its models, and nothing is bundled.
  - FluidAudio code: Apache-2.0.
  - Kokoro-82M weights: Apache-2.0.
  - Silero VAD: MIT.
  - NemoTextProcessing binary: from text-processing-rs, Apache-2.0.
  - Parakeet EOU: license not checked. Search results say NVIDIA Open Model License, so don't use it yet.
  - Sortformer: NVIDIA Open Model License, so keep the Diarizer trait off.
- **What it does:**
  - SpeechAnalyzer replaces SFSpeechRecognizer in AmikaPhone/Services/LiteAmika.swift, WakeVerifier.swift and PhoneAlwaysListening.swift. It gives:
    - streaming results while you speak, and `finalize(through:)` at the end of a turn;
    - SpeechDetector, a built-in voice-activity detector;
    - `AnalysisContext.contextualStrings` with "Amika", which should help the verifier tell "Hey Amika" from "America".
  - FluidAudio gives Lite Amika a Kokoro voice on the Neural Engine instead of the system voice, the same model family as the PC stand-in. `synthesizeDetailed` returns phoneme durations, which can time the visemes.
  - FluidAudio also streams Silero VAD on the iPhone mic, so her playback stops the moment you speak, without a round trip to the PC.
- **Owner:** Lite Amika.
- **First step:**
  1. Swap SFSpeechRecognizer for SpeechAnalyzer behind the existing LiteListener and WakeVerifier interfaces. Fall back to DictationTranscriber or SFSpeechRecognizer when `SpeechTranscriber.isAvailable` is false. Add an Amika Lab line comparing false wakes.
  2. Add FluidAudio 0.18.5 or later; its current README lists no GPL dependencies. Turn on only the TTS trait. Serve the model files from the Bridge (`ModelRegistry.baseURL` / `REGISTRY_URL`), pinned by revision and SHA-256. Add an Amika Lab line for time to first audio and memory.
- **Watch out:**
  - FluidAudio's TTS is beta and American English only.
  - Its Kokoro ANE v3 path is "unvalidated" on a physical iPhone.
  - Neither SpeechAnalyzer nor FluidAudio runs on the Watch.
  - Whether SpeechAnalyzer keeps working in the background is not measured.
  - Whether a Kokoro-FastAPI voice blend (.pt) loads in FluidAudio is not verified.

### 3. Silero VAD on the Watch, converted to Core ML
- **Link:** https://github.com/snakers4/silero-vad
- **License:** code and weights MIT, in the same repo. coremltools is BSD-3-Clause.
- **What it does:** a learned speech-versus-noise gate of about 2 MB that runs before anything is sent to the iPhone, so fans, music and TV stop producing snippets. Core ML runs on watchOS 4 and later.
- **Owner:** Always Listening.
- **First step:**
  - Add a CI step that converts the MIT model in the repo (`silero_vad_16k` ONNX or safetensors) with coremltools. Keep the recurrent state outside the model, as FluidAudio does, so MLState (watchOS 11+) is not needed.
  - Commit the converted model of about 2 MB with the MIT notice.
  - Use it to gate EnergyVAD in AmikaCore WakeWord.swift.
  - Add an Amika Lab line for milliseconds per chunk and battery on your Watch.
- **Watch out:**
  - The conversion, and speed and battery on the Watch, are not measured.
  - Convert our own copy. FluidAudio's converted file is hosted on Hugging Face, and its license was not read.

### 4. uLipSync, ported into AmikaCore LipSync
- **Link:** https://github.com/hecomi/uLipSync
- **License:** MIT. No ML weights. Don't copy its sample profiles or Unity-chan assets.
- **What it does:**
  - Gives mouth shapes A, I, U, E, O, N and silence from MFCCs of the audio being played, matched against a per-voice profile.
  - It needs no text and no timings, and vowels work in any language. That covers her Chinese and Japanese GPT-SoVITS lines, Lite Amika and the Watch: one lip-sync method on every path, with no extra data sent from the PC.
  - It replaces the fixed formant table (VowelFormants) in LipSync.swift.
- **Owner:** alive art/runtime.
- **First step:**
  - Port the MFCC and profile-matching code from C# to a pure Swift function in AmikaCore. Use a portable FFT/DCT, because Linux has no Accelerate; the apps can use vDSP.
  - Test it with synthetic vowels.
  - Put the MIT notice in the file header and in the third-party notices.
  - Ship a default profile calibrated on the Kokoro stand-in voice.
  - Where the Bridge already sends phoneme timings (the Kokoro stand-in), use those instead.
- **Watch out:**
  - Vowels only: no closed-lip consonants.
  - Per-frame CPU cost on the Watch is not measured.
  - A profile calibrated from her real voice needs your answer (Decision 2).

### 5. See-through and Anime2.5DRig: one portrait to a rigged, blinking Amika
- **Links:** https://github.com/shitagaki-lab/see-through · https://github.com/852wa/Anime2.5DRig
- **License:**
  - See-through: code Apache-2.0. LayerDiff3D and Marigold weights OpenRAIL++-M; its use-based terms don't restrict anything we do. SAM body parsing Apache-2.0.
  - Anime2.5DRig: MIT code. The sample PSDs belong to their artists, so don't copy them. Check where lib/genericparts.js's built-in eye and mouth art comes from before copying it.
- **What it does:**
  - See-through splits one anime illustration into up to 23 inpainted, depth-ordered layers and saves them as a PSD: front and back hair, face, eye whites, irises, lashes, brows, mouth, clothes.
  - Anime2.5DRig rigs that PSD automatically:
    - separate left and right blinks, irises clipped to the eye whites, gaze, brows;
    - mouth open and close;
    - spring physics on hair and chest sway;
    - expression presets;
    - a head turn done as parallax and shear by per-layer depth.
  - This is the strongest version of D-016's layered-sprite method.
- **Owner:** alive art/runtime.
- **First step:**
  1. Write an art/ script that runs See-through locally on the PC at a pinned commit with weight hashes, tested on the stand-in image.
  2. Do a WKWebView spike on the iPhone: load Anime2.5DRig with the stand-in PSD, and drive blink, mouth, head and expression from AliveDirector through a JS bridge.
  3. If the spike holds up, port the rigger (pure TypedArray code) and the springs into AmikaCore. Draw with Metal on the iPhone and with SKWarpGeometryGrid (watchOS 3+) on the Watch.
- **Watch out:**
  - Run See-through locally only. Never use its Hugging Face Space or ModelScope demo, which would upload the private portrait (D-009).
  - It needs about 8 GB of VRAM (NF4) to 16 GB (bf16), and your GPU's VRAM is not known.
  - Which layers come out varies with the random seed.
  - Merge the neck into the top layer, because head turns tear it.
  - The rig's mouth only opens and closes, so the a/i/u/e/o mouths still come from art/layers.py.
  - The port is 1–2 weeks (estimate).
  - Not measured: WebGL speed in a WKWebView, and SKWarpGeometryGrid's cost on the Watch.

### 6. Home Assistant Companion: the Watch voice pieces
- **Link:** https://github.com/home-assistant/iOS
- **License:** Apache-2.0, with no NOTICE file. Copied pieces need the Apache header and a change note. Copy no Home Assistant names or logos.
- **What it does:** a shipped, copyable Watch voice loop to compare with ours.
  - A watchOS 26 ControlWidget that opens Talk from Control Center, the Action button and the Smart Stack.
  - Pieces for AmikaWatch/Services/AudioManager.swift:
    - a 0.3 s stop tail, so the last word isn't cut off;
    - a clean stop on an audio interruption or route change;
    - a level meter held still for the first second;
    - the iPhone telling the Watch that speech has ended (their `assistAudioStreamStop` message);
    - when streaming fails, uploading the whole recording in 32 KB chunks, each acknowledged.
- **Owner:** voice/streaming (talk loop).
- **First step:**
  - Add the ControlWidget to the Watch widget extension (AmikaComplication).
  - Move TalkToAmikaIntent from `openAppWhenRun`, deprecated in watchOS 26, to `supportedModes: .foreground`.
  - Plan half a day, including XcodeGen and CI.
- **Watch out:**
  - Port the code rather than pasting it. Home Assistant uses ObservableObject, Combine and its own Shared module, not Swift 6 strict concurrency.
  - Their loop is half-duplex: no barge-in and no echo cancellation.

### 7. Alerts: Apprise and Bark, ringing in her voice
- **Links:** https://github.com/caronc/apprise · https://github.com/Finb/Bark · https://github.com/Finb/bark-server
- **License:** Apprise BSD-2-Clause. The Bark app and bark-server are MIT.
- **What it does:**
  - One Python call in the Bridge sends Bark alerts in all three D-005 modes, chosen by a URL in `.env`: self-hosted bark-server, api.day.app, or none.
  - Through Apprise's Bark support we get:
    - `call=1`, which rings for 30 s;
    - critical and time-sensitive alert levels;
    - grouping, an icon and a tap-through URL;
    - AES-GCM encryption that sends nothing rather than plaintext if encryption fails.
  - New in Bark (2026-11-10): `soundUrl` plays a .caf file of up to 30 s from a URL as the alert sound. Her hourly clip (hourly_voice.py) or "Amika is calling" can then ring in her own voice while the app is closed.
- **Owner:** alerts.
- **First step:**
  - Write bridge/alerts.py on a pinned Apprise; pip-audit already runs.
  - Apprise has no `soundUrl`, so add one direct POST to Bark for it, with the .caf served by the Bridge on the LAN or tailnet.
  - Keep the Bark device key in the keystore and never log it.
- **Watch out:**
  - Apprise encrypts only with AES-GCM. Bark's documentation example uses AES-128-CBC, and whether the app offers GCM was not checked. If it doesn't, encrypt in the Bridge.
  - Not checked: whether the App Store build of Bark already has `soundUrl` and the Watch app.
  - Custom sounds probably won't play on the Watch (F-hourly-01).

### 8. Conversation-quality tests: DeepEval with a local judge
- **Links:** https://github.com/confident-ai/deepeval · https://huggingface.co/datasets/AI-companionship/INTIMA
- **License:**
  - DeepEval: Apache-2.0.
  - INTIMA dataset: CC-BY-4.0. Download it at test time with attribution; don't commit it.
  - faster-whisper: MIT, and the Systran weights are MIT.
  - jiwer: Apache-2.0.
- **What it does:**
  - Tests whether she behaves like a companion:
    - Role Adherence: she stays Amika;
    - Knowledge Retention: she remembers what you said;
    - Turn Relevancy and Conversation Completeness;
    - our own rubrics: short, warm, speakable, no markdown for TTS.
  - ConversationSimulator plays a user persona on a local Ollama model.
  - Voice mode simulates spoken calls with interruptions once we write three adapters: Kokoro as the TTS, faster-whisper as the STT, and a connector to the Bridge's `POST /audio`.
  - INTIMA's 368 prompts test healthy boundaries. They are single-turn and English only.
- **Owner:** companion brain (eval), shared with red team.
- **First step:**
  - Create `requirements-eval.txt` with its own venv. deepeval needs `rich<15`, and requirements-dev pins `rich==15.0.0` for bandit.
  - Set `DEEPEVAL_TELEMETRY_OPT_OUT=1` and `DEEPEVAL_DISABLE_DOTENV=1`.
  - Never run `deepeval login`, and never enable its built-in TTS/STT providers, which are all cloud services.
  - Run the suite against tests/fakes on Linux to check the plumbing, and against live OpenAmika on the PC for real scores.
  - Calibrate the judge on a few hand-labelled, made-up transcripts.
- **Watch out:**
  - Run against OpenAmika's Ollama preset. On the OpenRouter preset every replayed turn is billed (R-001).
  - How good a local judge is has not been measured, so assert on thresholds averaged over several runs.
  - The audio-quality metrics may need cloud judges (not checked).

### 9. Installer: uv and WinSW
- **Links:** https://github.com/astral-sh/uv · https://github.com/winsw/winsw
- **License:** uv is MIT OR Apache-2.0. WinSW is MIT, which allows shipping the exe with attribution.
- **What it does:**
  - uv installs Python itself and builds hash-locked environments. That removes the "install Python from python.org and tick Add to PATH" step, the most fragile one today. `-Upgrade` becomes backup, then git pull, then `uv sync --locked`.
  - WinSW replaces `-UseNssm` with one renamed exe and an XML file: restart on failure, rolling logs, and running as your account.
- **Owner:** installer.
- **First step:**
  1. In install.ps1 and install.sh, download a pinned uv from its GitHub release and check its SHA-256. Use 0.13.10 or later, which fixes GHSA-vjvj-3m3f-fgmm. Don't use `irm … | iex`.
  2. Add `uv.lock` and keep the CI jobs `install-windows` and `install-macos` green.
  3. Then switch to WinSW 2.14.2:
     - use WinSW.NET462.exe, which needs .NET Framework 4.6.2 (built into Windows 10 1607+ and 11);
     - pin it by hash and follow the docs on the v2 branch;
     - run the service as your account, not LocalSystem, which runs in session 0 and changes %APPDATA%.
- **Watch out:**
  - WinSW, like Servy, only notices a process that has died. Add a watchdog thread in the Bridge that exits when the event loop stalls, and use Uptime Kuma (section 2) for HTTP checks.
  - WinSW's Nov 2026 releases changed a lot, so test on your PC.

### 10. WatchBridge: keep her signed from the PC (test it first)
- **Link:** https://github.com/AdminZachary/WatchBridge
- **License:** MIT, inherited from iloader. Its signing crate, apple-codesign-quick, declares no license: run the tool, but never copy that code.
- **What it does:** the only free tool found that installs an iPhone app together with its Watch companion app using an Apple ID from Windows, without Xcode. It re-signs before the 7 days run out, from a tray icon with optional start at login. The PC already runs all the time for the Bridge.
- **Owner:** installer.
- **First step:** a 1-hour test on your real devices.
  - Build the IPA on the Mac with your own bundle prefix. Never publish it as a public CI artifact.
  - Check that the Watch app launches, the complication appears, and the App Group is shared (the pet shows in the complication).
  - If it passes, replace the AltStore section of docs/INSTALL.md.
  - If it fails, a launchd agent runs resideload.sh on the Mac daily and at login, and re-signs once 48 h or less are left.
- **Watch out:**
  - It is v0.1.8 and three weeks old.
  - Its README warns that a Watch App Group association may be skipped. Shared/PetStore.swift would then degrade without an error.
  - Its README doesn't say whether it handles extensions nested inside the Watch app, or whether it works with a free Apple ID.
  - It supports one paired Watch.
  - The exe is unsigned, so Windows SmartScreen will warn.
  - Like every free sideloader, it relies on Apple's private endpoints, which can break any week.

### 11. Builder kit for the Claude Code sessions
- **Links:** https://github.com/AvdLee/Swift-Concurrency-Agent-Skill · https://github.com/twostraws/SwiftUI-Agent-Skill · https://github.com/CharlesWiltgen/Axiom · https://github.com/MightyDillah/apple-doc-mcp
- **License:** all MIT.
- **What it does:** fewer CI round trips on Swift mistakes that only macOS CI can catch, because Linux sessions cannot compile the apps.
  - AvdLee's concurrency skill covers Swift 6 strict concurrency and targets Swift 6.2, our toolchain.
  - twostraws SwiftUI Pro covers current SwiftUI and VoiceOver.
  - Axiom's `axiom-watchos` skill covers WCSession activation, which transfer method to use, background tasks, complications and watchOS 26.
  - apple-doc-mcp-server reads developer.apple.com, which is reachable from cloud sessions.
- **Owner:** design/CI (every builder session).
- **First step:**
  - Vendor pinned SKILL.md trees, with their LICENSE files, into `.claude/skills/`.
  - Patch SwiftUI Pro's "Target Swift 6.4 or later" line: we build in Swift 6.0 language mode with tools 6.2.
  - Take only Axiom's `axiom-watchos` folder, not the plugin. The plugin registers 7 hooks that would run beside context-librarian, and it ships Mach-O binaries.
  - Add `npx apple-doc-mcp-server@1.9.6` to `.mcp.json`.
- **Watch out:**
  - Skills steer the agent, so pin commits and review diffs before updating.
  - Check Axiom's SDK claims against the docs MCP.

### 12. Test kit: snapshots, view inspection, lint
- **Links:** https://github.com/pointfreeco/swift-snapshot-testing · https://github.com/cashapp/AccessibilitySnapshot · https://github.com/nalexn/ViewInspector · https://github.com/realm/SwiftLint · https://github.com/swiftlang/swift-format
- **License:** swift-snapshot-testing MIT, AccessibilitySnapshot Apache-2.0, ViewInspector MIT, SwiftLint MIT, swift-format Apache-2.0.
- **What it does:**
  - swift-snapshot-testing and AccessibilitySnapshot pin each iPhone screen as an image and as its VoiceOver order. There are no SwiftUI image snapshots on watchOS.
  - ViewInspector gives structural tests for Watch views (ApprovalCard, JobsView, Lab) without relaunching the Watch UI-test app, which is flaky on CI.
  - SwiftLint's two opt-in accessibility rules and swift-format run on Linux before a push.
- **Owner:** design/CI.
- **First step:**
  - Add hosted unit-test bundles AmikaPhoneTests and AmikaWatchTests to project.yml; there are none today.
  - Add ViewInspector's DEBUG-only testable shim to the Watch app.
  - Write `.swiftlint.yml` with `only_rules: [accessibility_label_for_image, accessibility_trait_for_button]`. On Linux, set `LINUX_SOURCEKIT_LIB_PATH=/opt/swift/usr/lib`.
  - Write `.swift-format` with 4-space indentation and 130 columns. The default config gives about 22,600 warnings.
- **Watch out:**
  - Reference images come from stand-in art only (D-009).
  - Pin the CI simulator and set a precision.

### Next in line (adopt when its piece is being built)

| Project | License | Use it for | Note |
|---|---|---|---|
| [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) forced alignment | code Apache-2.0; English MFA models CC BY 4.0 (needs attribution); Chinese model license not stated | exact English word and phoneme timings for her real voice, on top of uLipSync | pip install on the Bridge; no Japanese aligner; cost per sentence not measured |
| [Rhubarb Lip Sync](https://github.com/DanielSWolf/rhubarb-lip-sync) | MIT; dependencies permissive; the output is yours | fallback if the uLipSync port slips | English recognizer; mouth poses, not vowels; last release 2025-04 |
| [Schemathesis](https://github.com/schemathesis/schemathesis) | MIT | fuzz every Bridge route from FastAPI's OpenAPI schema on Linux CI (`from_asgi` with the fakes) | its pins fit ours; routes with side effects need a fresh app state per example |
| [KSCrash](https://github.com/kstenerud/KSCrash) | MIT | crash capture in AmikaPhone | cannot catch Mach exceptions or signals on watchOS; skip it there |
| [go-ios](https://github.com/danielpaulus/go-ios) | MIT | copy the OS crash reports (Watch reports included, since they sync to the paired iPhone) to the PC | not tested whether Watch reports come through; iOS 17+ needs an admin tunnel |
| Apple SoundAnalysis + Create ML | Apple SDK | a learned "Hey Amika" stage on the Watch (`SNClassifySoundRequest`, watchOS 6+) | train on your clips (kept local) plus Kokoro clips; accuracy unknown |
| [WhisperKit](https://github.com/argmaxinc/WhisperKit) | code MIT; Whisper weights MIT; the Core ML conversion's license not checked | a speech-to-text spike on the Watch, starting from its WhisperAXWatchApp | needs an Apple Watch Series 9, Ultra 2 or newer |
| [VecturaKit](https://github.com/rryam/VecturaKit) | MIT | offline memory search for Lite Amika (watchOS 11 / iOS 18), with Apple's NLContextualEmbedding | Swift 6 build not verified; include it in Delete All |
| [AnyLanguageModel](https://github.com/huggingface/AnyLanguageModel) | Apache-2.0 | Lite brain: the same LanguageModelSession API over Apple's model, your PC's Ollama, or an on-device model | needs swift-tools 6.3; add a test that refuses its cloud providers (R-001) |
| [MLX Swift LM](https://github.com/ml-explore/mlx-swift-lm) | MIT; weights per model, not checked | offline camera vision in Lite | 1–4 GB models; whether a free Apple ID allows the increased-memory entitlement was not checked |
| [Foundation Lab](https://github.com/rudrankriyam/Foundation-Models-Framework-Example) | MIT | Lite prompt recipes: Generable replies that drive her expressions, tool calls | copy only recipes on iOS 26 APIs; the repo itself builds with Xcode 27.2 |
| [agents-from-scratch](https://github.com/langchain-ai/agents-from-scratch) | MIT (© 2026 LangChain) | 16 labelled, made-up emails as a triage regression seed; its memory-update prompt for bridge/feedback.py | map respond/notify/ignore to NEEDS_REPLY/WAITING/DONE; cite a commit after 2026-06-15 |
| [VRMKit](https://github.com/tattn/VRMKit) | MIT | a 3D Amika on the iPhone, only if the 2D rig proves not enough | needs a VRM model, and no free tool turns an image into one |
| [xcbeautify](https://github.com/cpisciotta/xcbeautify) | MIT | readable CI logs and JUnit output | keep the raw log too, because ci.yml greps it for the AUDIT lines |
| [Inno Setup](https://github.com/jrsoftware/issrc) | Inno Setup License (permissive) | a double-click setup exe that calls install.ps1 | unsigned, so SmartScreen warns; do this last |

---

## 2. Run alongside on the PC

These are services and tools installed next to the Bridge. Nothing from them is copied into the repo.

| Service | License | What it does for Amika | Notes |
|---|---|---|---|
| [bark-server](https://github.com/Finb/bark-server) | MIT | self-hosted push channel (D-005) | it still pushes through Bark's own APNs key; your device key is the only secret |
| [Uptime Kuma](https://github.com/louislam/uptime-kuma) 2.5.x | MIT | HTTP checks on the Bridge's /health, Ollama :11434 and each OpenAmika service, alerting through Bark | it alerts but never restarts anything; its Bark alerts are plain text; keep its web UI off the LAN |
| [restic](https://github.com/restic/restic) 0.20.0 | BSD-2-Clause | encrypted, deduplicated snapshots for backup.bat | back up the SQLite online-backup copy, not the live bridge.db; stop OpenAmika first; keep the repository on another disk; losing its password loses the backups |
| [Tailscale](https://github.com/tailscale/tailscale) | core BSD-3-Clause; the iOS and Windows apps are closed source | reach the Bridge from the iPhone away from home with `tailscale serve` (copy OpenAmika's Tailscale_Serve_OpenAmika.bat), with the ts.net URL in the pairing QR | Decision 4; there is no watchOS client |
| [Granite Guardian](https://github.com/ibm-granite/granite-guardian) 4.1-8B GGUF | code and weights Apache-2.0 | screens your turns and her replies in parallel and adds a crisis card beside her reply | Decision 1; trained on English only; about 5 GB of VRAM at Q4 (estimate); self-harm, distress and dependence come from criteria we write, tested on our own made-up set |
| [Qwen3Guard](https://github.com/QwenLM/Qwen3Guard) Gen-0.6B | weights Apache-2.0; the repo has no license, but there is nothing to copy | fallback guard if VRAM is short | its self-harm label covers content that encourages or describes methods, not someone voicing hopelessness |
| [Llama Prompt Guard 2](https://github.com/meta-llama/PurpleLlama/tree/main/Llama-Prompt-Guard-2) 86M | weights Llama 4 Community License | scores untrusted mail, vision text and search or calendar results for attempts to override her instructions, and flags those digest items (bridge/sanitize.py) | Decision 5; run it as a separate process because it needs torch; 512-token chunks; it catches only explicit override attempts |
| [garak](https://github.com/NVIDIA/garak) | Apache-2.0; its toxicity detector weights are OpenRAIL++ (downloaded, run only) | red-team the mail triage (function generator wrapping `bridge.triage_llm`, with made-up mail) and /talk | its own venv (Python 3.11+; it pulls in cloud SDKs it doesn't need); turn helpers off when probing /talk |
| [open-meteo-mcp](https://github.com/cmer81/open-meteo-mcp) | MIT; Open-Meteo's server AGPL-3.0; data CC BY 4.0; the API is free for non-commercial use | weather in conversation; for the hourly line, the Bridge calls api.open-meteo.com directly | Decision 7; an attribution line in About; needs Node 22 |
| [SearXNG](https://github.com/searxng/searxng) + [mcp-searxng](https://github.com/ihor-sokoliuk/mcp-searxng) | SearXNG AGPL-3.0 (run as a separate service only); mcp-searxng MIT | web search with no API key | needs Docker or WSL, with JSON output turned on; set `searxng_web_search` to auto and `web_url_read` to deny, because it can fetch LAN addresses such as the Bridge |
| [ms-365-mcp-server](https://github.com/softeria/ms-365-mcp-server) / [google-calendar-mcp](https://github.com/nspady/google-calendar-mcp) | both MIT | "what's my day", leave-by alerts | Decision 6; start `--read-only`; Outlook with your own client id (`OUTLOOK_CLIENT_ID`) |
| [Home Assistant MCP server](https://github.com/home-assistant/core) | Apache-2.0 | lights and scenes by voice; every action waits for a Yes on the Watch | Decision 8; use `/api/mcp` (the example's `/mcp_server/sse` is the legacy endpoint); without Home Assistant, OpenAmika's servers/openamika-iot (OpenAmika is MIT; zigbee2mqtt and mosquitto licenses not checked) |
| [PachiPakuGen](https://github.com/kazuya-bros/PachiPakuGen) | MIT; its bundled frame-interpolation model comes from Practical-RIFE, MIT | by hand: Watch blink and vowel-mouth loops as PNG or APNG | make its 7 input expressions with local SDXL inpainting, not the image-editing AIs its README suggests (D-009) |
| [THA3](https://github.com/pkhungurn/talking-head-anime-3-demo) | code MIT; weights CC BY 4.0 (credit required) | D-016 method B: Watch-size pre-renders and comparison | her face renders at about 128 px; art/pose.py already pins it |
| [FasterLivePortrait](https://github.com/warmshao/FasterLivePortrait) | MIT; LivePortrait, JoyVASA and chinese-hubert-base weights MIT | optional pre-rendered head turns, nods and laughs for the iPhone | use `--mp`: its Hugging Face repo also ships InsightFace-derived detectors (non-commercial research only); trained on real faces; inactive since 2025-06 |
| [EchoMimicV3](https://github.com/antgroup/echomimic_v3) | code and weights Apache-2.0 | optional special clips (a greeting, a goodnight) | offline only; quality on anime not measured; low priority |
| [Audio2Face-3D](https://github.com/NVIDIA/Audio2Face-3D-SDK) | SDK MIT; weights NVIDIA Open Model License (Hugging Face tag; the license text was not read) | experiment only if uLipSync isn't enough: 52 facial blendshape curves from her audio | heavy toolchain (CUDA, TensorRT); trained on human faces |
| [OpenAmika's Live2D engine](https://github.com/zeekk0/openamika) (D-017 switch) | OpenAmika MIT; pixi-live2d-display MIT; Live2D Cubism Core proprietary (terms not read) | the WKWebView loads the engine, Cubism Core and her model from your PC at run time through the Bridge | none of the three enters the repo; works only while the PC is up |
| [Genie-TTS](https://github.com/High-Logic/Genie-TTS) | MIT; its ~391 MB resource pack license not checked | her own voice on the CPU when the GPU path is down | Decision 2; no streaming; about 1 s per sentence |
| [Kokoro-FastAPI](https://github.com/remsky/Kokoro-FastAPI) | Apache-2.0; Kokoro weights Apache-2.0; espeak-ng (GPL-3.0) used at run time | optional stand-in/CI voice server with word timestamps | copy its revision-pin and SHA-256 check now either way |
| [Moonshine](https://github.com/moonshine-ai/moonshine) Micro training recipe | models MIT; licenses of its training data (ZipVoice, People's Speech) not stated | train a ~1.3 MB "Hey Amika" model on your GPU if the Create ML classifier is weak | its output targets microcontrollers; no tested path to Core ML or watchOS |
| [LongMemEval](https://github.com/xiaowu0162/LongMemEval) | code and dataset MIT | optional check of her long-term memory | use only the 15 MB oracle file or a subset |
| [Servy](https://github.com/aelassas/servy) | MIT | optional: start several OpenAmika processes in order | no HTTP health check |

### Changes to offer upstream to OpenAmika (MIT) instead of building beside it
- **First-sentence streaming in `vendor/tts-engine/main.py`.** Line 1209 calls TTS.py with `streaming_mode: False`.
  - The pinned GPT-SoVITS (b4570b87, 2026-10-19) already contains semantic streaming (commit 1d9fe63), so no pin bump is needed.
  - Stay on v2ProPlus. Moving her voice to V5 would mean training on it, which MekaHime's terms forbid.
  - Measure first-sentence time on your GPU before building this. At the published speed (RTF 0.028), a 3 s sentence takes about 85 ms to compute, so the gain may be small.
  - Streaming mode 3 is the "lower quality" mode.
  - Once audio has started playing, OpenAmika can no longer re-synthesize a sentence that dropped out.
- **A Smart Turn gate on the 500 ms commit in `speech/api.py`,** so pauses mid-thought don't commit a turn.
- **A read-only export of the memory_f facts.** Today the only memory route is `/api/clear_memory`. The export feeds a "What Amika knows" screen with per-fact delete, and a facts digest for Lite Amika.
- **Fixes to `config/tools.example.json`:**
  - Home Assistant at `/api/mcp`.
  - The Hermes default is an OpenRouter cloud model, which conflicts with R-001 if it is enabled as shipped.

### Tool policies for new MCP servers
OpenAmika auto-runs only tools whose names start with `list_`, `get_`, `read_`, `search_`, `query_`, `describe_`, `health` or `status`. Every other tool waits for a Yes on the Watch. For each server:
- Set read tools to auto, actions to confirm, and URL fetchers to deny.
- Bind it to 127.0.0.1.
- Turn its telemetry off.

---

## 3. Patterns only

These are GPL, AGPL, non-commercial, or app-specific code. We take one idea from each and copy nothing.

| Project | License | The one idea |
|---|---|---|
| [Pipecat](https://github.com/pipecat-ai/pipecat) | BSD-2-Clause | on barge-in, drop queued speech using a per-frame "interruptible" flag, and combine the VAD with a turn classifier |
| [Unmute / Kyutai DSM](https://github.com/kyutai-labs/unmute) | Unmute MIT; DSM speech-to-text weights CC-BY-4.0 | start speaking while the LLM is still writing |
| [Open-LLM-VTuber](https://github.com/Open-LLM-VTuber/Open-LLM-VTuber) | MIT, except its Live2D samples | apply each sentence's emotion to her expression at the moment it plays |
| [Project AIRI](https://github.com/moeru-ai/airi) | MIT | auto blink, auto look-at and idle eye movement as default avatar behaviour |
| [Chums](https://github.com/lcoutodemos/chums) | Apache-2.0 (code and art) | its liveliness numbers: blinks close in 70 ms, hold 30 ms and open in 120 ms; the next blink comes after 2.5–6 s; 15% are double blinks; 35% of eye movements trigger a blink; an idle gesture from a shuffled set every 9–18 s; only the top 3 states (approval, needs you, blocked) buzz. Never copy StayOn.swift (private API), and never run its hub (it drives paid agents). |
| [Dusha](https://github.com/Somme4096/dusha) | Apache-2.0 | a daily cap and a cooldown on how often she speaks first on your wrist (OpenAmika already stops after 2 unanswered openings) |
| [thoughtful-agents](https://github.com/xybruceliu/thoughtful-agents) | Apache-2.0 | ask "is this worth interrupting you now?" before buzzing, as a cheap rule rather than another LLM call |
| [openWakeWord](https://github.com/dscripka/openWakeWord) | code Apache-2.0; pre-trained models CC BY-NC-SA 4.0 | train the wake word on entirely synthetic speech, then add a second stage that checks it is the owner's voice |
| [SpeziHealthKit](https://github.com/StanfordSpezi/SpeziHealthKit) | MIT | how to set up HealthKit authorization, background delivery and statistics queries for heart rate and HRV (heart rate never goes into logs, D-011) |
| [Home Assistant iOS](https://github.com/home-assistant/iOS) (the rest of the app) | Apache-2.0 | the phone owns the network connection and the Watch talks only to the phone; a server-URL chooser for home versus away |
| [VoiceCheck](https://github.com/sujitnoronha/voicecheck) | MIT | voice test scenarios in YAML: assert time to first audio, interrupt after N ms, inject silence and noise |
| [EVA](https://github.com/ServiceNow/eva) | MIT | definitions for turn-taking and latency metrics |
| [Inbox Zero](https://github.com/elie222/inbox-zero) | AGPL-3.0 | mail triage rules written in plain language, and tracking which mails await a reply |
| [LlamaFirewall](https://github.com/meta-llama/PurpleLlama) | MIT | layered input scanners; skip AlignmentCheck, which needs a cloud key |
| [CaMeL](https://github.com/google-research/camel-prompt-injection) | license not checked | keep the model that reads untrusted text separate from the one that can act: the triage and vision models get no tools |
| [THA4](https://github.com/pkhungurn/talking-head-anime-4-demo) | code MIT; weights CC BY-NC 4.0 | a per-character student model under 2 MB is how a neural head could run live on a phone; non-commercial, so personal use only, never in the repo, and not now |
| [Inochi2D](https://github.com/Inochi2D/inochi2d) | BSD-2-Clause | an open puppet file format, if our rig description ever needs a standard |

---

## 4. Avoid

| Project | Why |
|---|---|
| AltStore Classic | AGPL-3.0, and it cannot install Watch apps (issue #229, open since 2020). Remove it from INSTALL.md and resideload.sh. |
| SideStore (with iloader) | No evidence it installs Watch apps; it takes one of the 3 free sideload slots; the current 0.7 line is alpha. |
| Impactor | Not until upstream fixes #326 (extensions inside an embedded Watch app aren't signed, so the whole IPA is rejected) and #42 (registering the Watch's device ID). |
| isideload | Last resort only: we would own Watch signing and App Groups for 4 bundles, in Rust. |
| Tuist, fastlane | No gain over XcodeGen; fastlane's signing needs a paid account. |
| Picovoice Porcupine | Needs a Picovoice AccessKey. |
| LiveKit turn detector | Its model license allows use only inside LiveKit Agents. |
| Chatterbox | Retired in Aug 2026; weights license unstated; cloning her voice conflicts with MekaHime's terms. |
| VibeVoice | Research-only; fixed voices, so it cannot be Amika. |
| A second, stock GPT-SoVITS api_v2 process | Breaks her voice (it refuses or trims her 10–14 s reference clips and loses her emotion routing) and costs about 2.5 GB more VRAM. |
| MuseTalk, SadTalker | Built for real faces. SadTalker is stale since 2023; MuseTalk was trained on HDTF plus private data. |
| Graphiti, mem0 | They duplicate OpenAmika's Candidate-F memory, which already supersedes outdated facts and keeps validity dates. OpenAmika runs tools only after she has spoken, so she couldn't consult them mid-reply. Telemetry is on by default. A "What Amika knows" screen fed from them would show facts she doesn't actually use. |
| Letta | Would replace her brain; its codebase is in transition. |
| promptfoo | Its simulated user and red-team generation run only on its remote service. |
| EVA as a test harness | Needs OpenAI, Gemini, Bedrock, ElevenLabs and Deepgram. |
| Inspect AI | Fine, but it duplicates DeepEval; adopt one. |
| LLM Guard, Rebuff, NeMo Guardrails | LLM Guard archived 2026-07; Rebuff archived 2025-05 and needs OpenAI and Pinecone keys; NeMo Guardrails is far heavier than the Bridge needs. |
| A11yUITests, GTXiLib | Archived. |
| ntfy | Duplicates Bark (D-005). Apprise can add it as one URL if it is ever needed. |
| Gotify | Its only client is Android. |
| Headscale | A phone away from home would need a public control server, which means port forwarding. |
| Servy as the main supervisor | No HTTP health check; WinSW plus the watchdog plus Uptime Kuma cover it. |
| MobileBuildMCP | macOS only, and builder sessions run on Linux; its UI automation (AXe, GPL-3.0) covers iPhone and iPad simulators only. |
| Prefire | Adds a binary build plugin and CI workarounds; the test kit already covers it. |
| sherpa-onnx on the iPhone | FluidAudio covers VAD, TTS and speaker embeddings in Core ML. Use sherpa-onnx only for keyword spotting, and only if Amika Lab shows SpeechAnalyzer plus a VAD falls short. |
| Moonshine's Swift speech-to-text, LocalLLMClient | They overlap FluidAudio/SpeechAnalyzer and AnyLanguageModel/MLX. |
| Core AI / coreai-models, MLXFoundationModels | Need Xcode 27 and OS 27; CI is on Xcode 26. |
| Hosted demos and editors (See-through's Hugging Face Space and ModelScope demo, StretchyStudio's hosted editor, image-editing AIs) | They would upload the private portrait (D-009). |
| StretchyStudio's Spine export | Spine runtimes need a paid editor license. |
| Sample art from any repo (Live2D samples, Anime2.5DRig's PSDs, the Chums characters, Unity-chan) | Not ours to copy. |

---

## 5. Gaps: nothing free covers these

| Gap | What we do |
|---|---|
| Her real voice off the PC (on the Watch, in Lite mode) | Nothing free can carry her MekaHime voice there. The fallback is one fixed Kokoro voice blend on the iPhone (FluidAudio). On the Watch, the system voice (AVSpeechSynthesizer), whose phoneme markers (watchOS 9+) drive the visemes. |
| Speech recognition on the Watch | Apple offers none on watchOS. The Watch relays audio to the iPhone; a WhisperKit spike only on a Series 9, Ultra 2 or newer. |
| The Watch talking straight to the PC | watchOS blocks WebSocket and the Network framework except while actively streaming audio or during a CallKit call (Apple TN3135). Keep the iPhone relay. |
| A "Hey Amika" model | None is free and permissively licensed. Train our own: a Create ML sound classifier on your clips (kept local) plus Kokoro-synthesized clips, with the Moonshine recipe as a backup. |
| Full-duplex talk and echo cancellation on the Watch | No open-source implementation. Apple's docs list voice processing (`setVoiceProcessingEnabled`) on watchOS 6+, but how well it cancels the Watch speaker is not measured. Tap to interrupt on the Watch. |
| Backchannels ("mm-hm") in her voice | No free model does this in a custom voice. Short acknowledgement clips rendered locally in her voice, for personal use and never committed. |
| A Swift/Metal 2D puppet runtime | None exists: Live2D's core is proprietary, Spine needs a paid editor, Inochi2D has no Apple backend. Port Anime2.5DRig's rigger to AmikaCore; Metal on the iPhone, SKWarpGeometryGrid on the Watch. |
| A finished rig from one image; vowel mouths in her likeness | No tool does either. Anime2.5DRig's heuristic rig plus art/layers.py SDXL inpainting. |
| A neural talking head running live on the iPhone or Watch | None: every one needs an NVIDIA GPU, and THA4's student model is non-commercial. |
| A mood engine | None mature. Drive the avatar's mood from her own per-sentence emotion tags; write the wrist-delivery cap and cooldown in AmikaCore. |
| Crisis help | No free localized helpline directory, and no validated guard for unhealthy dependence. Curate the numbers by hand; write our own criteria, a made-up test set, and run INTIMA. |
| Memory she can show you | OpenAmika has no read-only facts export. Upstream PR (section 2). |
| Proving she talks well by voice | No fully local "simulated caller" exists. We write the Kokoro, faster-whisper and Bridge adapters for DeepEval. No free local judge exists for voice naturalness or lip-sync quality. |
| Stress from HRV | No permissively licensed library. RMSSD and a personal baseline in AmikaCore, from HKHeartbeatSeriesQuery. |
| Battery-aware inference | No library. Pause on thermal state and Low Power Mode, next to the existing battery floor; measure each model in Amika Lab. |
| Push and "Amika calls you" with a free Apple ID | Impossible without APNs or CallKit. Bark `call=1` plus `soundUrl`. |
| Signing the Watch app without a Mac | Only Xcode is proven. The WatchBridge test, with launchd plus resideload.sh as the fallback. |
| Crash reports from sideloaded apps | No App Store crash logs. KSCrash on the iPhone and go-ios (OS reports, Watch included) into a small Bridge /diagnostics endpoint, keeping each build's dSYMs. |
| Windows code signing | No free certificate for individuals, so SmartScreen warnings remain. The SignPath Foundation signs open-source projects, but you have to apply. |
| One GPU for everything | OpenAmika's LLM, SenseVoice, GPT-SoVITS, the embedder, Ollama triage and a guard model: whether they all fit is not measured. Measure in Amika Lab before adding Granite Guardian or streaming. |
| Weather without a paid account | WeatherKit needs the paid membership as far as we know (not checked). Open-Meteo instead. |
| Watch screen snapshots | No image snapshots on watchOS. ViewInspector plus XCUITest screenshots. |
| Model cards nobody could read | Some research sessions couldn't reach huggingface.co: Parakeet EOU, FluidInference's Core ML conversions, the WhisperKit conversions, Genie's resource pack, MekaHime's card. Read them before shipping anything that uses them. |

---

## 6. Decisions for you

1. **A crisis card.**
   - The spec (18.2) says the Bridge must not filter, and the Watch shows crisis resources only if OpenAmika returns them. OpenAmika has no crisis handling.
   - Recommendation: Granite Guardian runs beside every turn and adds a crisis card next to her reply. It never hides or changes what she says.
   - You choose the helpline numbers for your country.
   - Cost: about 5 GB of VRAM (estimate).
2. **Her voice files under MekaHime's terms** (personal use, no redistribution, no training other models on them).
   - Two uses would stay on your PC:
     - (a) Genie-TTS converting her v2ProPlus model to ONNX, for a CPU fallback in her own voice;
     - (b) calibrating a lip-sync profile from her audio.
   - We read the terms only through OpenAmika's notices, not MekaHime's own card.
   - Without your yes: the fallback voice is a Kokoro blend, and the profile comes from Kokoro.
3. **Training on the locked look** (a THA4 student model or a LoRA).
   - Only ever on your own generated look, never on MekaHime's art. Whether your look counts as MekaHime art is for you to say.
   - Recommendation: not now. The layered rig comes first.
4. **Access away from home.** Tailscale needs a free Tailscale account; the plan terms were not checked. Without it, Amika works on your home Wi-Fi only.
5. **Llama Prompt Guard 2.**
   - It probably needs a free Hugging Face account and accepting Meta's Llama 4 Community License (whether the download is gated was not checked).
   - Without it, we rely on design instead: triage has no tools, actions need your Yes, and untrusted text stays labelled.
6. **Calendars: which accounts Amika may read.**
   - Google: while the OAuth app is in Testing mode, tokens expire every 7 days. Publishing it removes that but shows an "unverified app" warning. The same probably applies to the Bridge's Gmail sign-in (not checked).
   - Alternative: the iPhone's EventKit reads your synced calendars with no OAuth, which is enough for the next-event complication.
7. **Weather.** May the Bridge send a rounded location to api.open-meteo.com? It is free for non-commercial use and needs no account.
8. **Smart home.** Only if you run Home Assistant. Every action waits for your Yes on the Watch.

---

**For the project's notes:**
- The hexgrad/Kokoro-82M Hugging Face account was taken over on 2026-11-18 (Kokoro-FastAPI README). Pin a revision and SHA-256 in the stand-in (docs/briefs/talkloop.md) and for the FluidAudio models.
- AltStore cannot install Watch apps (altstoreio/AltStore#229), yet INSTALL.md 71–75 and resideload.sh 124/145/172 point to it. Impactor #326: extensions inside a Watch app aren't signed, so the IPA is rejected.
- Spec 18.2 (AMIKA_WATCH_SPEC.md, around line 1028) assumes OpenAmika handles self-harm; a grep of OpenAmika finds no crisis handling.
- OpenAmika's pinned GPT-SoVITS (b4570b87) already includes semantic streaming (1d9fe63), and main.py:1209 has `streaming_mode` False. A second stock api_v2 process would break her reference clips and emotion routing.
- deepeval 4.3.7 needs `rich<15`, while requirements-dev pins `rich==15.0.0`, so it needs its own venv.
- Home Assistant's MCP lives at `/api/mcp`; `/mcp_server/sse` is legacy. OpenAmika auto-runs only list_/get_/read_/search_/query_/describe_/health/status tools (brain/f_tools.py:99); all others wait for a Yes on the Watch.
- KSCrash cannot catch Mach exceptions or signals on watchOS (KSSystemCapabilities.h). Watch crash reports reach the paired iPhone; `go-ios crash cp` is untested.
- TalkToAmikaIntent uses `openAppWhenRun`, deprecated in watchOS 26 (move to `supportedModes`). CI installs xcodegen unpinned (ci.yml 45, 140).
---

**Lead's check of the Kokoro claim (2026-12-02):** the copy used in this project is hexgrad/Kokoro-82M revision
f3ff3571791e (2025-04-10; no later commit on main). Its kokoro-v1_0.pth (sha256 496dba11...ad1e4) and voices/af_heart.pt
(0ab5709b...2cb4ff) match the hashes Hugging Face records for that revision, and the `kokoro` package loads both with
torch `weights_only=True`. The takeover report itself was not independently confirmed; pinning the revision and the
hashes is done regardless.
