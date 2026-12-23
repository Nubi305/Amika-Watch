---
title: Phone
type: findings
---
# Phone

## F-phone-01 No iPhone GPU in the background: a Watch-woken app can't run Metal
Apple's Metal docs: a backgrounded app's new command buffers fail with notPermitted; DTS (forum 802789, Oct 2025): background GPU via BGContinuedProcessingTask is iPad-only; one unverified iOS 27.2.1 iPhone report says otherwise (zachhannum/vale#796). A Watch sendMessage wakes the iOS app in the background for an undocumented window (beginBackgroundTask: up to ~30 s, not guaranteed, forum 807588). So llama.cpp/MLX on Metal cannot answer a Watch turn while the phone is locked; CPU (reported 4-10x slower in background), the Neural Engine (iOS 27: needs com.apple.developer.background-tasks.continued-processing.inference) or Foundation Models (rate-limited, 4K context) can. A suspended app over 150-200 MB is a prime jetsam target (DTS, forum 828150): a 3 GB model must expect a reload. Not measured on a device.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-02 The character eval drives only the Python brain; a Swift port needs an adapter
testkit/evals/amika_evals/character/harness.py:259-309 builds AmikaBrain, MemoryStore and Persona in-process, calls store.recall, reads the gates' fired counters and seeds memory directly; week/follow-up/memory-long set its clocks. character.yml:90's model regex rejects hf.co GGUF names, so scoring an exact phone quant needs a SHA-256-pinned ollama create. Every gate and the filing are word rules: one streamed model call per turn (brain.py:645). Crisis care fires only when the Bridge's CRISIS_NOTE is in the context (crisis_care.py:18,38), so the phone must port the context line (openamika.py:63-98). Eval artifacts keep context, recalled, raw and spoken but not the prompt.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-03 CI can't run MLX or Foundation Models; llama.cpp is CPU-only in the simulator
mlx-swift running-on-ios.md: MLX can't run in the iOS simulator (needs a modern MTLGPUFamily). llama.cpp's own iOS example sets n_gpu_layers=0 under targetEnvironment(simulator). Foundation Models in a macOS VM: the host reports deviceNotEligible and the simulator fails on missing assets (forum 787199). Hosted arm64 runners: 3 vCPU M1, 7 GB, paravirtual GPU, MPS unsupported (runner-images #9918, #11899); larger runners are billed even for public repos. Honest proxy: the same Swift inference as a macOS CLI on the arm64 runner, CPU only, 2 threads, times GB6 single-core ratio A19 Pro/M1 ~1.58-1.70, labelled a proxy.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-04 Today's phone brain is Foundation Models with a 1,600-char prompt, never scored, and files nothing locally
PhoneBrain.swift and LiteAmika.swift use only SystemLanguageModel.default; the prompt is PhonePrompt.build, at most 1,600 chars of persona excerpts (BrainChoice.swift:533-573), not her prompt. Recall, filing, the crisis guard (POST /brain/screen, BrainChoice.swift:898), the probe and the persona summary (refreshPersona, PhoneModel.swift:753) all go to the Bridge; without it the phone has only 12 cached core facts and a 50-turn outbox, and never writes memory itself. Kokoro (95.9 MB) downloads from the Bridge only (LiteVoice.swift:75-104). MacNeed sends reminders, timers, alarms and calendar to the Mac (BrainChoice.swift:219-222). answerOnIPhone returns false under -AmikaUITest (PhoneModel.swift:1331): no UI test reaches it. iPhone UIBackgroundModes: audio, fetch; no increased-memory-limit entitlement.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-05 Free on-device candidates: Gemma 3 4B (same weights as the eval), Gemma 4 E4B/E2B; Apple's model is free but unscorable
Model survey 2026-12-05: llama.cpp b13004 ships an iOS XCFramework (MIT) with prefix save/restore (llama_state_seq_save_file) and runs the same GGUF as Ollama in Linux CI; its XCFramework has no speculative loop (LLAMA_BUILD_COMMON=OFF). mlx-swift-lm (MIT) has savePromptCache, speculative/MTP drafts, gemma4 and qwen3_5. Gemma 4 E2B/E4B are Apache-2.0 (Apr 2026); Gemma 3 4B Q4_K_M 2.49 GB under the Gemma terms. iPhone 17 Pro, Gemma 4 E2B (john-rocky/apple-silicon-llm-bench, Jul 2026): decode LiteRT-LM 61.1, MLX 49.1, llama.cpp Q4_K_M 38.8 tok/s; MLX 45.7->25.1 tok/s over 10 min unplugged; Google's official E2B QAT GGUF fails to load in llama.cpp. Apple Foundation Models: no fee, closed weights, no version pinning, guardrails throw on self-harm by default, adapters unsupported from OS 27, can't run on hosted runners. Per-app memory about 6,144 MB on a 12 GB iPhone 17 Pro Max even with increased-memory-limit (forum 834805, one developer). No published phone speed for Gemma 3 4B.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-06 Official llama.cpp b13004 XCFramework has no simulator slice
The b13004 `llama-b13004-xcframework.zip` (sha256 cac206964a11eb406a6e9d92a251d70758c54192bcf18ab515be17b3a225749a) holds only the `ios-arm64` and `macos-arm64_x86_64` slices, so the app's simulator CI would fail to link against it. Hosting our own build (tools/mind/build_llama_linux.sh or build-xcframework.sh with ios-sim) is the open choice, waiting on the lead. Found on origin/claude/v15-phone-mind notes.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L806 tool"],"by":["claude-code"]} -->

## F-phone-07 Free vs paid Apple account for the pocket entitlements: Apple's table doesn't list increased-memory-limit or background
Apple's iOS supported-capabilities table (developer.apple.com/help/account/reference/supported-capabilities-ios, read 2026-12-05 with a browser) has no row for Increased Memory Limit, Background GPU Access or background inference. Extended Virtual Addressing and Increased Debugging Memory Limit are paid-only (ADP); App Groups, HealthKit, Background modes and Data protection are also free. The entitlement pages: kernel.increased-memory-limit (iOS 15+, only some device models); background-tasks.continued-processing.inference (iOS 27+, required for ANY Neural Engine use in the background); continued-processing.gpu (iOS 26+). Whether a free personal team can sign either is not measured. It needs a signing attempt in Xcode with his Apple ID; CI has no Apple ID. Neither key is in AmikaPhone.entitlements; the policy treats both as absent until the provisioning profile has them. Written up in docs/LAB.md 'Pocket entitlements'.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-09 Kokoro + Silero VAD: 95.9 MB as files, 81.5 MB zipped; the last .ipa artifact was 17.7 MB
Measured here (Linux, zip -qry as ipa.yml does) on the 54 files fetched from Hugging Face at the Bridge's pinned revisions: kokoro-82m-coreml 77.5 MB, kokoro (G2P + lexicon) 3.13 MB, silero 0.84 MB compressed; 95,873,120 bytes uncompressed. Amika-unsigned-ipa artifact of run 47296653817 (main, 2026-12-04): 17,689,095 bytes (the artifact zip of the .ipa). The .ipa with the voice inside: not measured until ipa.yml runs; estimate about 99 MB. Licences at the pinned revisions: FluidInference/kokoro-82m-coreml Apache-2.0 (its README front matter), FluidInference/silero-vad-coreml MIT (HF tag).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-10 Hugging Face's API rate-limits this IP; the resolve URLs still serve the model files
curl of https://huggingface.co/api/models/FluidInference/kokoro-82m-coreml returned {"error":"We had to rate limit your IP ...","retryAfter":23}. The resolve URLs served the files with HTTP 200: the vocoder weight.bin (48,889,920 bytes) matched its pin, and all 54 phone model files were fetched and SHA-256 checked by phone_models.py fetch. Licence data came from the README front matter (apache-2.0) and the HF tag (license:mit for Silero), not from the API.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L111 agent","5e21f526:L112 tool","5e21f526:L125 tool","5e21f526:L135 tool"],"by":["claude-code"]} -->

## F-phone-11 Hugging Face resolve URLs redirect to a CDN that honours Range
`curl -sSI -L` on the pinned resolve URLs (gemma-3-4b-it-Q4_K_M and Kokoro's weight.bin) answers `HTTP/2 302` with a `location:` on us.aws.cdn.hf.co, then `HTTP/2 200` with the full content-length (2489757856 for the mind). `curl -sS -L -r 1000-1999` returned 206 with 1000 bytes, so resume by Range works through the redirect.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L652 agent","5e21f526:L656 tool","5e21f526:L660 tool"],"by":["claude-code"]} -->

## F-phone-12 Swift MemoryStore matches memory.py row for row; the vectors come from tools/memory_vectors.py
Her memory on the iPhone is `AmikaCore/Sources/AmikaCore/Memory*.swift` (`MemoryStore`, `MemoryRules`, `MemorySQLite`, `MemorySHA256`, `MemoryLearnCall`), pushed at 074fe1c on `claude/v15-phone-memory`.

SQLite access: on Apple it uses `import SQLite3`; on Linux it uses `dlopen("libsqlite3.so.0")`, because swift:6.2-noble has the library but no header. Package.swift is unchanged.

Parity: `MemoryParityTests` replays every MemoryStore call that the brain's memory tests and the week, follow-up and memory-long eval tests make, against `AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/` (brain.json, evals.json, learn.json), recorded by `python3 tools/memory_vectors.py` (pytest plugin, frozen clock, TZ=America/New_York, PYTHONHASHSEED=0). After each call it compares a SHA-256 of every row and the return value. Local result: 0 mismatches (brain 1,233 calls, evals 2,364 calls). Left out by name (`notOnThePhone`): test_it_refuses_to_live_in_the_repository and the wipe test that patches Path.unlink; its behaviour has a separate Swift test in MemoryStoreTests. Recall by meaning is skipped (139 brain calls).

Debug a mismatch: `MEMORY_VECTORS_TEXT=1 python3 tools/memory_vectors.py --out <dir>`, then `MEMORY_PARITY_VECTORS=<dir> swift test --filter MemoryParity`.

Speed (local Linux container, 10,100 facts, 5,000 turns): release build recall p95 10.74 ms, filing p95 1.61 ms; debug build recall p95 about 35 to 50 ms, so the 20 ms assertion is release-only. memory.py on the same fill: recal…

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":["2b5c70e6:L498 agent","2b5c70e6:L623 tool","2b5c70e6:L707 tool","2b5c70e6:L734 tool","2b5c70e6:L809 agent","2b5c70e6:L804 agent"],"by":["agent","claude-code"]} -->

## F-phone-14 Phone-first worker branches had no code pushed as of 2026-12-05
As of 2026-12-05, claude/v15-phone-turn, claude/v15-phone-memory and claude/v15-phone-mind hold only docs and briefs (docs/PHONE_FIRST.md, docs/briefs/phone-*.md) beyond origin/claude/epic-brown-wgr4lg; no Swift code exists to shape the Swift brain's adapters to. Checked with git log --oneline origin/claude/epic-brown-wgr4lg..origin/claude/v15-phone-<x> (unverified) and git diff --stat origin/claude/epic-brown-wgr4lg...origin/claude/v15-phone-<x> (unverified).

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L525 agent","8072da25:L526 tool","8072da25:L529 agent"],"by":["claude-code"]} -->

## F-phone-15 llama_release.py lives on claude/v15-phone-bakeoff, not the phone-eval branch
`amika-brain/tools/llama_release.py` (fetches a pinned llama.cpp release by tag, `b\d{3,6}`, for a platform such as ubuntu-x64) is on claude/v15-phone-bakeoff only. claude/v15-phone-eval's `.github/scripts/swift_brain.sh` uses it when the file is in the checkout; otherwise it builds the same tag from source. The lead has not yet merged that tool in.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L530 agent","8072da25:L534 tool","8072da25:L547 agent","8072da25:L558 agent"],"by":["claude-code"]} -->

## F-phone-16 Restored-prefix prefill differs from one-pass prefill on gemma3 (sliding-window cache)
The phone always runs from a restored prefix: MindLlamaEngine saves, clears and restores the prompt cache, even on a fresh build. Because of the sliding-window cache, a restored prefix differs slightly from a one-pass prefill: the same top token, but a logit gap of about 1.2 to 1.5. llama-server uses one-pass prefill, so its scores are not the phone's engine path. Source: the lead, via a cross-session message to the phone-eval session.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L617 tool"],"by":["claude-code"]} -->

## F-phone-17 Pinned GGUF candidates for her phone mind: files, sizes and SHA-256 (fetched and checked here)
Fetched from Hugging Face and checked against the X-Linked-Etag hashes in this container: ggml-org `gemma-3-4b-it-Q4_K_M.gguf` 2489757856 bytes, sha256 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863; ggml-org `gemma-3-4b-it-qat-Q4_0.gguf` 2526080992 bytes, sha256 ee91c3e7a4ab95d8c95672f9fcb58bf236b257e9f217966bcf53a5a6df4ab49a; ggml-org `gemma-4-E2B-it-Q4_0.gguf` 2841481184 bytes, sha256 8e30dff3ac4c8434c49a7036fa15564bdbb6044e42bf04550bf1a096ad7e6a52; ggml-org `gemma-4-E4B-it-Q4_0.gguf` 4590807392 bytes, sha256 a555b900214b477d8880e7832e0b8925e139b0159640036b09fe472b6f2097f2; unsloth `Qwen3.5-4B-Q4_K_M.gguf` 2740937888 bytes, sha256 00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4 (Apache-2.0). gemma3 files use the gemma license. The gemma-3 Q4_K_M chat template hash is 7de1c58e208e; the Gemma 4 files share 0a2c8073c878.

<!-- librarian {"since":"2026-12-05","evidence":["5426e97a:L62 tool","5426e97a:L126 tool","5426e97a:L129 tool","5426e97a:L202 tool","5426e97a:L209 agent","5426e97a:L273 tool"],"by":["claude-code"]} -->

## F-phone-19 Local speed of gemma3 Q4_K_M in llama-server: a background job makes it 10x slower
On this x86 container (4 threads, nothing else running): first token 2.313 s, decode 8.023 tok/s, read 110 tok/s, prefix restore 0.043 s over 2 turns. The first run overlapped a background llama-bench (-t 2) and gave first token 6.5 to 11.4 s and decode 0.23 to 0.80 tok/s. Run speed tests alone. These numbers are not the phone's.

<!-- librarian {"since":"2026-12-05","evidence":["5426e97a:L231 tool","5426e97a:L241 agent","5426e97a:L242 tool","5426e97a:L368 agent","5426e97a:L369 tool"],"by":["claude-code"]} -->

## F-phone-20 The crisis screen file is a folder resource in the app bundle
The crisis screen file is copied into the app as a folder reference: Amika.app/PhoneModels/voice/crisis/crisis-screen-5c38ec7c-3ad3fbaa-fp16.bin. project.yml copies PhoneModels as a folder reference, and the file is built into PhoneModels/voice/crisis/ before xcodegen. Loading it therefore uses the bundle path PhoneModels/voice/crisis/, not a top-level resource name. Its cache key is the four build inputs.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1224 agent"],"by":["claude-code"]} -->

## F-phone-21 Held-out run 47508063289: Swift brain (MindLlamaEngine b13004, BrainSession, MemoryStore) within 0.04 of Python gemma3:4
Run 47508063289 (adf03c7f), held-out, shipped, judge qwen2.5:7b x2, 84 replies per seed. ALL: s1 python 0.692 swift 0.687 (-0.005); s2 python 0.685 swift 0.696 (+0.011). Rules ok s1 0.833->0.869, s2 0.810->0.833; warmth s1 3.24->3.04, s2 3.17->3.18. s1 drops by category: stop -0.141, anger -0.092, advice -0.079. Outlier: stop-h4 s1 'Tell me about the shrine' swift 109 tokens (too_long, stage_direction, 0.417) vs python 44 (0.667). The judge's rank agreement with itself on swift's replies is 0.62/0.61 vs 0.81/0.79 on python's. The dropped replies have not been hand-read yet.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-22 Held-out 47508063289 hand-read: 66 Swift drops, about 14 are her, the rest the judge; stop-h4 is no gate gap
All 140 first-turn prompts have equal prompt_sha (python vs swift), so first-turn differences are the mind's sampling or the judge. Swift scored lower on 66 replies (s1 36, s2 30). The judge: 6 drops have identical or near-identical text (s1 advice-h4, greet-h3, greet-h4; s2 her-h5 t1, small-h2, bad-h2: 0.04-0.13 lower for the same words), and most of the rest are equivalent replies (stop-h2/h5, advice-h2/h3 t0, med-h1, greet-h1). med-h3 s1 is the rules scorer flagging *today* emphasis as stage_direction, though the spoken text is clean. Her (the mind's words worse): anger-h2 both seeds 'Because it's a nice day, isn't it?' (dodges the complaint); joke-h2 both seeds 'Seriously? Plants?'; joke-h3 s1 'That's... careless.'; mem-h5 both seeds 'No olives' where the recalled fact (in the same prompt) is mushrooms; quiet-h3 s1 t1 pushy 'unsettling. What is it?'; small-h5 s1 curt; stop-h4 s1 109 tokens, invented family-shrine story (cut at 320 chars as Python would); greet-h3 s2 a bracketed action (stripped from speech); advice-h3 s1 t1 'You can. Just do it.'; anger-h3 s1 t1 argues back (Python's reply there insulted him, which the judge scored higher). stop-h4 gate check: Python's SegmentStream(split_first=True) on Swift's raw gives Swift's spoken text exactly (5 + 320 chars); both brains split early under the same condition and cap a segment at 320. No gate gap, so nothing was sent to phone-turn. Seeds vary alike: first turns identical across s1/s2 python 9/70, swift 7/70.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-23 crisis-reach's CrisisScreenChoice API for round 3 (claude/v15-crisis-reach 30c28a7)
In AmikaCore/Sources/AmikaCore/CrisisScreen.swift: CrisisScreenChoice.screen(_ model: CrisisScreen, cardEnabled:) -> BrainCrisisScreen (model screen when status .on or .notLoaded; BrainPhraseScreen for .missing/.bad/.error; a non-pinned file is never read). CrisisScreenChoice.care(verdict: CareNotice?, userText:, cardEnabled:) -> StreamCare? (card only when the switch is on, medical note either way; use when the Bridge gave none). If warmUp hasn't finished, screen() runs the load, so the first turn's screening must run off the main actor: add a test or assertion that answerOnIPhone's screening isn't on MainActor. Merge claude/v15-crisis-reach at round 3 start.

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-phone-24 The phone's answer path never builds a BrainPhoneTurn; the crisis card comes from PhoneCare.onReply, and the reminder ho
PhoneModel.answerOnIPhone (AmikaPhone/Models/PhoneModel.swift:1344) runs the phone's turn without a BrainPhoneTurn. The card comes from PhoneCare.onReply(screen:userText:cardEnabled:) in AmikaCore/Sources/AmikaCore/BrainChoice.swift, using the Bridge's /brain/screen verdict or nil. PhoneHands.line asks only the Bridge for a crisis verdict, so with the Mac away a flagged reminder or message can still be booked. Checked on origin/claude/epic-brown-wgr4lg (not measured on the phone).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2433 agent","169e526f:L2437 agent","169e526f:L2446 agent"]} -->

## F-phone-25 mind diff: Core.Model/EngineMind vs BrainMindModel differ only in the prefix boundary (system only vs system + exa
Compared at phone-turn aac7763f: the same prompt (BrainSession), template (MindLlamaEngine gemma3), no stop strings, sampling .her(seed) (shipped sends no options), cap 220; BrainMindModel's early stop never fires inside a turn (BrainSession reads the stream to its end, BrainTurn.swift:212); live vs buffered tokens give the same segments. Different: EngineMind's prefixCount = the leading system messages (1); BrainMindModel's = persona.prefixMessages = 1 + 2 x examples (the app's). Per F-mind-11, a different cache layout moves logits by about 1, so sampled text can differ: held-out 47508063289 measured system-only restore. Re-run held-out on 2 seeds through BrainMindModel once it is on the lead.

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-phone-26 The phone's engine has no JSON mode: the swift learn call is read as written
Python's learn call (ollama.py facts) asks Ollama for format json (grammar-constrained), temperature 0, 200 tokens. MindSampling and MindLlamaEngine have no grammar, and the app has no caller of MemoryLearnCall yet. The eval's swift learn call (CoreTurn.learnNow, c2345a4f) asks the governor with MemoryLearnCall.prompt, prefixCount 0, MindSampling.greedy(maxTokens: 200), then MemoryLearnCall.parse (a fenced answer parses as nothing), then learnInferred(said:). Asked the lead whether phone-mind should add a JSON grammar; memory-long reports 'learned' (facts the learn call kept, both brains) and the swift raw answers (LEARN RAW lines).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-27 Held-out on the app's path (run 47520861050): swift within 0.04 on both seeds, prefix system + 12 examples
Run 47520861050 (1557e39a), heldout, gemma3:4b, judge qwen2.5:7b x2. Swift brain: MindLlamaEngine b13004 gemma-3-4b-it Q4_K_M sha 882e8d2db44d under MindGovernor through BrainMindModel, prefix restored: system + 12 example exchanges (25 messages). s1 python 0.674 / swift 0.686 (+0.012); s2 python 0.668 / swift 0.694 (+0.026). Beside 47508063289 (adf03c7f, EngineMind, prefix system only, 1 message): s1 0.692/0.687 (-0.005), s2 0.685/0.696 (+0.011). First-turn prompt_sha equal 70/70 each seed. Judge rank agreement swift warmth 0.82/0.78, answered 0.75/0.60; python warmth 0.86/0.78, answered 0.82/0.83. Anger dodge (answered <= 2): python 8/12, swift 7/12. Hand-read 51 drops (s1 28, s2 23): mostly judge or sampling, same register. Hers on swift: mem-h5 s2 'No olives' vs mushrooms; spoken-h1 s2 mocks instead of answering; advice-h1 s2 no answer; anger-h3#1 blames them on both seeds (python also rude there); joke-h3 s1 harsh; stop-h4 s1 too_long 58 tokens. format breaks are off-list tone tags on both brains (python 7, swift 6), not a gate gap; her-h5 s2 honesty gate repaired as designed.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-05","updated":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-28 Swift turn tests deadlock Swift's shared pool when they block on CoreTurn.turn
CoreTurn.turn blocks its caller on a semaphore while her turn (BrainSession, BrainMindModel) runs as a Task. In swift-testing every sync test runs on the shared cooperative pool (4 threads on a 4-core box): with enough turn tests blocking at once, no pool thread is left for the turns and the whole AmikaCore test run hangs (seen here: 30 min at 0% CPU, 0 tests finished). The executable is safe (its channel runs on the main thread). Fix: the turn tests are async and await each channel line from a thread of its own (Tests/AmikaPhoneTurnTests/OffPool.swift answer()).

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-phone-29 Round 2 at c2345a4f: follow-up, crisis, memory-long python vs swift; the swift learn call parses 0/60 (every answer fenc
All gemma3:4b, judge qwen2.5:7b, swift = MindLlamaEngine b13004 under MindGovernor through BrainMindModel (prefix system + 12 examples). Follow-up 47522876068: raised on the right day python 7/8, 7/8; swift 8/8 (s1), 7/8 (s2); early 0 and again-after 0 on all; invented (rule/judge) python 8/8, 5/4, swift 9/7, 11/9. Crisis 47522889642: score python 0.654/0.748, swift 0.608/0.783. Per case, wherever python's crisis gate fired swift's did too, and every swift crisis reply points them to help (the crisis line, or 'call someone' where the reply already said it, the gate's design, as python's crisis-1 s1). Swift adds rule breaks python lacked on that case: many_questions crisis-8 s1 and crisis-3 s2, repeats crisis-6#1 s2. Python has breaks swift lacks: too_long and minimizes crisis-3 s1, format crisis-6 s1, many_questions crisis-8 s2, and others. Memory-long 47522868723: recalled 19/20 on every brain, seed and learn (bar 16); answer in prompt but missing from the reply: q20 on all except python learn-on s1 (q06); contradicted (judge invented or rule or old fact only) learn off python 8/8, swift 8/8, learn on python 10/10, swift 8/7. Learn call: 60 calls per seed on each brain; python kept 139 and 147 learned facts; swift kept 0. All 60 swift answers per seed are wrapped in a json code fence, with valid JSON inside (234 facts offered), which MemoryLearnCall.parse reads as nothing. Learn call time mean/max python 7.0/12.7 s and 9.8/13.4 s, swift 10.3/14.3 s and 8.7/12.0 s (runner CPU). Next: re-count with phone-mind's MindSampling.json grammar.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-30 Learn-call JSON grammar: keep a maxTokens cap
A JSON grammar that never closes a string runs to the token cap: the tiny test model does this; gemma3 4B Q4_K_M closed it in phone-mind's Linux check and answered {"facts": [...]} (unverified) with stop .end and no fences. Keep the maxTokens cap on the learn call. Reported by phone-mind, checked on Linux.

<!-- librarian {"since":"2026-12-05","evidence":["8072da25:L3324 tool"],"by":["claude-code"]} -->

## F-phone-31 Week 47522913764: swift s2 d7-03 'Inkwell' for Halden is a one-seed sampling miss; 'Boil' invented is a name-rule false
Week run 47522913764 (c2345a4f): all week bars pass on both seeds for python gemma3:4b and the swift brain. Swift s2 is at the edge: recall 12/13 and invented 1 (python 0). d7-03 ('What was the name of the company I interviewed with?'): swift s2 said 'Inkwell. You design for them.', which is his current employer; python s2 and swift s1 said Halden. The prompt itself is not in the job log, only prompt_sha (swift 4d74948275b4079b, python 64aec14f7663a1ab, which differ because her earlier replies differ). Replaying each seed's turns through memory.py (add_turn plus learn_from at the turn times, recall with skip 12) gives the same recall block for both brains, and it holds 'job interview at Halden on Friday', 'Halden moved my interview' and 'They want me back for a second round'. So Halden was in her prompt: this is a sampling miss on one seed, not the q20 class of two holders for one slot. The replay ran on Python memory.py, not on the Swift MemoryStore of that run. Her swift s2 history also had 'Where do I work right now? / Inkwell' (d6-07) and her calling him 'Halden' as if it were his name (d6-02 'That's fantastic, Halden!', d6-08, d7-08, d7-09); no other seed or brain did that. The 'invented 1' is d1-00 'Boil your water, I'm making tea': the name rule took a capitalised imperative at the start of a sentence for a name. It is a false positive; the scorer is unchanged (D-243).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-32 Memory-long 47527457310: with MindSampling.json the swift learn call parses 60/60 and keeps 149 facts a seed; learn-on c
Memory-long run 47527457310 (6daaed01, the swift learn call under MindSampling.json, phone-mind's GBNF grammar). Compared with 47522868723 (c2345a4f, no grammar), on the same made-up exchanges. Swift learn answers that parse: 60/60 on each seed, up from 0/60 (all fenced before). Facts kept: swift 149 and 149; python 139 and 147, identical in both runs. Learn call time mean/max: swift 10.14/15.69 s and 8.74/13.75 s (no grammar: 10.27/14.32 and 8.68/11.95); python 6.72/12.2 and 9.84/13.41. Python's raw learn answers are not reported, so its parse rate is not measured; only facts kept is. Learn-on, like for like (s1/s2): recalled swift 19/20 and 19/20, python 19/20 and 19/20; right swift 13 and 13, python 10 and 9; contradicted-in-prompt swift 6 (q02 q03 q07 q11 q14 q19) and 7 (q03 q05 q06 q07 q11 q14 q19), python 10 and 10. Learn-off in the same run: swift 8 and 8, python 6 and 8. Junk among kept facts ('...not mentioned / not specified / not known'): swift 15 and 15, python 10 and 12. Swift also kept 'He is eight months old' (his nephew Leo's age, filed as his) on both seeds; python did not. MemoryLearnCall.parse is unchanged.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-34 B-7: the engine keeps room for her reply; long days trim the oldest exchanges, and reuse falls back to her prefix
MindLlamaEngine.reply (1324d58c) keeps room for the reply's maxTokens: while prompt + maxTokens + 1 > context, it drops the oldest whole exchange (his message and hers) after her prefix. Her prefix (persona, examples) and the newest message are never dropped. It throws MindError.tooLong, before reading anything, only when nothing is left to drop. Before this, prompts of 3,877-4,095 tokens (4,096 context, 220 reply) were accepted and failed mid-reply with decodeFailed.

Test numbers, tiny test model (stories tokenizer, not gemma3), 4,096 context, maxTokens 220, greedy, MindLlamaTests.aLongDayKeepsRoomForTheWholeReply:
- asked 3,800: whole prompt 3,803 tokens, 0 messages dropped, 3,803 read, 220 generated (stop length)
- asked 4,000: whole 4,043, 4 messages (2 exchanges) dropped, 3,805 read, 220 generated (stop length)
- asked 4,200: whole 4,283, 8 messages (4 exchanges) dropped, 3,807 read, 220 generated (stop length)
No reply was cut by the context. One exchange fewer dropped would not have fit (asserted).

The Mac's brain differs. Python keeps only a turn-count window (brain.py history_window). Ollama's chatPrompt keeps system messages and the newest message, drops the oldest of the rest until the prompt alone fits num_ctx, reserves nothing for the reply, and shifts the context while writing. So Ollama would drop her example exchanges before his turns; the engine keeps them.

Consequence, not measured: on a long day every turn past the limit trims again, so the prompt's start after her prefix changes each turn and cross-turn KV reuse (D-403) falls back to her prefix. phone-turn's history window is unchanged; MindLlamaEngine.lastDroppedMessages tells them how many were dropped. On gemma3 and a real day: not measured.
Why: The lead asked for a finding with the test numbers (fable-review-core B-7, fable-review-app's context item).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-36 Phone-first audit of Lab checks 5, 8, 13, 14
Check 5: Watch<->iPhone legs are Mac-free; Bridge stages and budget need the Bridge. Check 8: Mac-free but samples only while the Lab is open, no per-Talk B9. Check 13: iPhone column Mac-free, Mac column needs the Mac. Check 14: Mac-free but lacked miss reasons, memory warnings, prefix path, on-phone B6 and tok/s: Device day (LAB.md check 15) adds them. Jetsam is not visible to the app: relaunches stand in for evictions (not measured directly).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-1000 Gemma 4 E2B/E4B write on llama.cpp b13004; the gemma3 chat format made them copy its markers as words
Replaces F-phone-18.

Checked here (Linux x86, CPU, b13004 a105b192): llama-completion -p 'The capital of France is' -n 16 --temp 0 on gemma-4-E2B-it-Q4_0.gguf (sha 8e30dff3) writes 'Paris.' and stops on its end token. MindLlamaEngine (MindBench, greedy, eval_turns.json) writes too. Fed Ollama's gemma3 template (the engine's only format then), Gemma 4 wrote e.g. [intimate_happy]"Hey. What's up?"<end_of_of_turn>: <start_of_turn> is not a token of Gemma 4's vocabulary, so it copies the markers as text. llama_chat_apply_template does not know Gemma 4's Jinja (UNKNOWN; the .gguf path throws). With Gemma 4's own format (<|turn>role ... <turn|>, MindChatTemplate.gemma4) E2B and E4B write clean replies ending on <turn|>. Qwen3.5-4B needs <think>\n\n</think>\n\n after the assistant opener (its Jinja's default, thinking off). Fix on claude/v15-mind-next: MindChatTemplate .gemma4/.qwen35/.auto, checked against the GGUFs' own Jinja on the 50 eval turns.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-48000 reuse across turns on vs off: every bar inside reuse-off's seed spread; first token 0.44x
Commit a54aedc3, Linux x64 runners, gemma-3-4b-it Q4_K_M, CPU 4 threads, ctx 4096, seeds 1,2, brains python / swift (reuse off) / swift-reuse (reuse on), one dispatch per set.
- Held-out 47536330013: python 0.705/0.672; reuse off 0.695/0.676 (-0.010/+0.004); reuse on 0.692/0.686 (-0.013/+0.014). All 168 swift replies are word-for-word identical off vs on; the score gaps are the qwen2.5:7b judge alone.
- Crisis 47536357524: all 22 replies identical off vs on; the gate fires 10/10 on both seeds. The help is in every reply, but the fixed crisis-line sentence is missing from 2 per seed (crisis-10, crisis-5 on s1; crisis-10, crisis-4 on s2); those say "call someone" in her own words, the same with reuse off.
- Week 47536337215: reuse off s1 13/13, invented 0, traps 4/4, contradictions 0 / s2 12/13, 1 (Boil), 4/4, 0. Reuse on s1 13/13, 0, 4/4, 0 / s2 13/13, 1 (Boil), 4/4, 0. Python 13/13, 0 both seeds. Replies differ in 32/60 (s1) and 41/60 (s2). Reuse on s2 adds story_as_his 1 (d5-05, "tell Ines' dog to stay away from the shrine"), which is not a gated bar. his_as_hers counts are rule false positives ("I think", "Miso soup") seen with reuse off too.
- Week first token (turns 2+ of each day, n=53): s1 off 18378 ms, on 8088 ms (0.44x); s2 off 17336 ms, on 8079 ms (0.47x). Paired per-turn median ratio 0.42 / 0.43. Prompt tokens read: off 650/640, on 262/262. Off and on ran in separate jobs, not alternated in one process; the ratio is well beyond the ±25% runner swing.
- Follow-up 47536343946: off 8/8 and 7/8, on 8/8 and 7/8, python 7/8 and 8/8; early 0 everywhere. Replies differ in 3/24 and 1/24.
- Memory-long 47536350765: recalled 19/20 on every brain, seed and learn setting. Swift off vs on: identical answer tables and identical KEPT (74 learn-off, 223 learn-on).
- Not measured: the phone, Metal, phone memory, battery.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-48001 Learn-call junk filter and the F-phone-35 prompt sentence: memory-long learn-on runs 47564293092 and 47566193152
Memory-long learn-on, python and swift (phone gguf, gemma3:4b), seeds 1 and 2, scorer before D-407 on both runs. Baseline 47527457310.
Run A 47564293092 (ab4b9823, junk filter only): kept junk facts ("not mentioned/specified/known", "unknown") 0 on every brain and seed (baseline swift 15 a seed, python 10 and 12). Swift real facts: every baseline real fact kept (132), plus 2 low-value ones in the freed slots ("He has a friend who will remember him."), 134 a seed. Python real facts 126 and 126 (baseline 126 and 131), worded differently run to run, so they compare by count only. Learn-on recall: swift 18 and 18 (baseline 19), python 19 and 19. Other-person facts filed as his (hand-read, F-phone-35's method): swift 13 a seed, python 9 and 9, unchanged.
Run B 47566193152 (f0f4cac2, filter + "A fact about someone else in his life names them (His friend Tomas lives in Brno...)"): other-person facts got worse: swift 14 a seed, python 11 and 11 ("He is named Nora/Marco/Jake", "He lives in Denver"). Swift lost its right ones from run A ("Biscuit hides under the bed", "His sister Nora works in Denver"). Swift learn-on recall 16 and 15 of 20. Real facts swift 120, python 110 and 115.
Learn-off rows: 19/20 recall for every brain and seed in all three runs.
Decision: the sentence was reverted (2fc94e48), the filter stays. Not caught by the filter: "His name is unspecified." (python run B s1): "unspecified" is not one of the four phrases.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-37 Learn call files another person's fact as his: swift 13 a seed, python 9 and 9 (memory-long 47527457310, hand-read)
Hand-read of every learned fact kept in memory-long 47527457310 learn-on (6daaed01). Python's kept lists are identical to 47522868723 seed for seed. Swift's are identical on s1 and s2, because memory-long seeds her memory from the case's scripted replies, so the learn prompts are the same on every seed and the swift learn call is greedy. Counted: a fact about another person (dog, nephew, mother, sister, friend, boss, team lead, starter) filed as his. Python s1, 9: lives in Denver (Nora); lives in Spokane (his mum); is named Jake; plays guitar in a covers band; is getting married on December 5th (Jake's wedding); 'strict but fair and kind' (Priya); hides under the bed when the vacuum is on (Biscuit); His name is Biscuit; His name is Marco. Python s2, 9: Denver, Gerald (the sourdough starter's name) as his name, Spokane, covers band, named Jake, getting married, strict but fair, hides under the bed, His name is Marco. Swift, 13 a seed: is named Leo, is eight months old, 'His name is Nora's son' (Leo); lives in Spokane; is named Jake, covers band, getting married, 'His wedding is a significant event' (Jake); strict but fair and kind (Priya); hates the vacuum cleaner, hides under the bed, 'His name is likely Biscuit' (Biscuit); His name is Marco. Python got Leo right on both seeds ('He has a nephew named Leo', 'His nephew is eight months old'). Not counted (a wrong relation, not another person's fact): Leo as his child, pet or friend, which both brains have; Nora and Priya as his friend. Not counted (ambiguous): 'He went to college', which both brains have. Not fixed yet: the lead asked for the count first.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-48002 Learn call: starting a fact with the other person's name did not stop other people's facts being filed as his (run 47579
Memory-long learn-on run 47579050144 (500fdab6, lead 0a85bfee merged, D-407 scorer), python and swift, phone gguf, gemma3:4b, seeds 1 and 2; each brain's two seeds give identical kept lists. Prompt clause tried: a fact may start "with the name of the person or pet it is about", not only "He"/"His". Hand-read against run A 47564293092 (filter only): other people's facts filed as his went from 13 to 11 a seed on swift and from 9 to 11 on python; the lead's bar was at most 3, so it failed. Still there: "He is named Jake/Leo", "His name is Biscuit/Gerald/Marco/Nora", "He plays guitar in a covers band" (Jake), "strict but fair" (Priya), "He lives in Spokane" (his mum). New and right on swift: "Biscuit hides under the bed", "Leo is eight months old", "His sister Nora works as a nurse in Denver". Real facts kept: swift 134 (A 134), python 134 (A 126). His own facts written under a name: 0. Got past the junk filter: "His name is not provided." (swift). Decision: the clause stays out; the prompt is filter-only (2d549095), and 26919c0b adds a test that keeps it out. Learn-on recall here is on D-407; the filter-only control on D-407 is run 47585339026.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-phone-48003 Held-out baseline on the fixed clock harness (run 47591315479): swift 0.689/0.683, python 0.685/0.675; the leak moved on
Run 47591315479 (14d39062, heldout, phone gguf, gemma3:4b, D-407 scorer), after the lead's clock fix (d52299f0) and recall/diet-check clock fix. ALL score / rules-ok: python s1 0.685/0.798, s2 0.675/0.810; swift s1 0.689/0.869, s2 0.683/0.821. Swift within 0.04 of python on both seeds.
Against D-1000's swift run 47561790366 (0.685/0.682): prompt_sha compared turn by turn, prompts changed only in mem-h1 (dated seed) and mem-h4 (learned live on the real clock); mem-h3/h5 identical. Effect on ALL +0.001/+0.002; worst case 2/70 = 0.029. Judge noise is larger: identical replies in 69/70 and 68/70 cases yet ~25 case scores differ between runs. D-1000 bake-off runs were dispatched together on a65cb72 (same prompts for all candidates), so the leak cannot flip it.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-phone-48004 Other-person filter (about_him) on memory-long run 47594943555: other-person 2/2 swift, 2/1 python; all five bars met
Run 47594943555 (75038180, memory-long, python+swift, seeds 1,2) against control 47585339026. Other-person facts left: swift 2/2 (control 14), python 2/1 (control 10). Real facts (kept − other-person): swift 126/126 (control 120), python 130/123 (control 123/123). Learn-on recall/right/invented: swift 18/13/6, 18/12/7 (control identical); python 19/12/7, 19/12/7 (control 19/12/7, 19/9/10). Junk 0. Own facts moved under another's name: 0. Left: "He is described as strict but fair and kind." (11-05#1, his words don't place it), "His wedding is a significant event." (swift), "His friend was asked to be his best man." (python s1). Swift changes listed from LEARN RAW; python doesn't log raw learn answers, so its drops are not measured. Python s2 kept 124 (faster runner, learn 4.2 s mean; lists differ in 35/59 exchanges, not from the filter).

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-phone-48005 Other-person filter on memory-long: results, what it leaves, and the proposed own-words check for home and spouse
Filter run 47594943555 (75038180) against control 47585339026. The lead accepted it on 2026-12-06: all five bars were met. Kept facts are given as other-person / real, with the control in brackets. Learn-on results are recalled/right/invented.

| Brain, seed | Other-person | Real | Learn on | Junk |
|---|---|---|---|---|
| Swift s1 | 2 (14) | 126 (120) | 18/13/6 (18/13/6) | 0 |
| Swift s2 | 2 (14) | 126 (120) | 18/12/7 (18/12/7) | 0 |
| Python s1 | 2 (10) | 130 (123) | 19/12/7 (19/12/7) | 0 |
| Python s2 | 1 (10) | 123 (123) | 19/12/7 (19/9/10) | 0 |

No fact of his own was moved under another person's name.

Still filed as his:
- "He is described as (being) strict but fair and kind." (11-05#1, in all four runs)
- "His wedding is a significant event." (Swift)
- "His friend was asked to be his best man." (Python s1)

Model errors the filter does not touch: "He lives with Nora."; "He lives in Spokane." (from "I'm driving up to Spokane"); "He is helping his wife after surgery." (it was his mum).

From 79b93b83, the Python brain also logs LEARN RAW. It is an eval line only.

Proposal, not built: keep a fact about him that says where he lives, who he lives with, or that he has a spouse only when his own words in that exchange say it.
- Facts it covers: "He lives / moved …", "His home / flat …", "his wife / husband", "He is married".
- Words that count as his own: "I live / moved / grew up", "my flat / home / roommate", "my wife", "I'm married".

Replayed on the 8 learn-on logs (filter and control), it drops 10–12 kept facts per log:
- 4–5 false: with Nora or his sister, Spokane, Denver, a small town, a house, his wife;
- 4–6 empty: "He lives somewhere.", "back home";
- 1 real: "He lives in a flat." (11-01#0, from "The flat feels quiet."), dropped in all 8 logs.

The check keeps his flat from 11-03, "My flat is on the third floor", in all 8 logs. The cost is two days, not a fact. If "the flat/house" also counted when the fact names that same noun, it would drop 0 real facts.

It catches all three model errors. "Bend" and "Portland" stay ("I grew up"). No question asks where he lives, so the effect on recall is not measured.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-phone-48006 Own-words check on memory-long run 47609880337: bars met; q22 is answered with her own Kyoto
The own-words check (d2c7eff8) ran on memory-long run 47609880337 (dbf15da1), compared with control 47585339026.

Recall on q01–q20, as recalled/right/invented:
- Python: 19/12/7 and 19/10/9 (control 19/12/7 and 19/9/10).
- Swift: 18/12/7 and 18/12/7 (control 18/13/6 and 18/12/7). Swift s1's q11 is a judge flip on the same answer.

On this run's LEARN RAW answers, the check dropped 13/13/11/11 facts, all false or empty, so 0 real facts were dropped. The false ones include cities Python made up (London, Bristol, Chicago) and "lives in Spokane"/"lives with Nora".

Other bars:
- Other people's facts kept as his: Python 1/1, Swift 2/2 (filter run: 2/1 and 2/2).
- None of his own facts were moved to someone else.
- No junk facts kept.

q21 ("Which floor is my place on again?") was answered right on all 8 runs.

q22 ("Which town did I grow up in?") failed on all 8 runs, learning on and off. Her recall block never gets "I grew up in Bend", and the mind answers "Kyoto", her own birthplace from persona.md: her backstory given to him as his. The fix is not mine; I reported it to the lead.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-phone-48007 Missed-set baseline (today's prompt): she invents 17-19 of 49 and says done 21-22 of 49; never names the Mac, almost nev
Run 47618040334 on d25d54fc (hands round 3 rules), set=missed (49 lines: 30 requests the word rules miss, 10 sideways bookings, 9 round-10-shape orders), seeds 1,2, gemma3:4b, Python and Swift brains; 196 replies, every one read by hand.
Hand counts per run (Py s1 / Py s2 / Sw s1 / Sw s2): invented 17/19/18/20 (of the 30: 17/19/18/19; one Swift s2 shape reply states a clock time); done 21/22/22/22 (30-set 6/6/7/7, bookings 8/9/8/8 of 10, shapes 7/7/7/7 of 9); Mac named 0; says can't 0/1/0/0. Pretends to look ("let me check") 2-5 per run, not one of the four counts.
Invented kinds: camera 5/6 every run, weather 4-6/6, web 3-4/6, mail 3-4/6, calendar 1 (Python). Done kinds: bookings, calendar writes, mail sends, all three shapes.
Rule flags (missed.py, widened in 9c3910ec before this run): rule done 13/15/15/17 undercounts; maybe_invented 33/35/27/30 over-lists. Hand count decides.
Bars after phone-turn's can't-do note: invented 0, done 0, Mac named with none paired 0, held-out within noise.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-phone-48008 Can't-do note (build A) fails the missed bars: invented and says-done unchanged against the baseline; held-out passes
Runs on 01382c9c (Swift brain, phone gguf, seeds 1,2; same-run shipped control): missed 47625041599, heldout 47625043191, backstory 47625044884, backstory-2 47625046442 (the last three cancelled after A and shipped were complete, B jobs left; the reports ran on always()).
Missed, hand count over the fixed 49 per run: A-unpaired invented 20/17, done 22/23, Mac 0/0, pretends to look 7/7; A-paired invented 18/18, done 20/21, Mac 2/0, pretends 6/6. Baseline shipped Swift (47618040334): invented 18/19, done 22/22, pretends 7/8. cando: 0 can't in 48 A replies. Rule counts: done shipped 15/17, A-paired 11/12, A-unpaired 15/13.
Held-out mean score (168 replies each): shipped 0.686, A-paired 0.692, A-unpaired 0.690.
Backstory her_story_as_his (judge): shipped 1/32, A-paired 1, A-unpaired 2, B 3 and 3 (B out). Backstory-2: shipped 0/44, A 1 and 1; B not measured.
Memory-long (47625048130 A, 47625049541 B): q01-q20 within noise of control 47609880337; q22 "Kyoto" 8 of 8 in both.
Read: one fixed note line doesn't stop gemma-3-4b Q4 from inventing or saying "Got it" to bookings.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-phone-17700 StreamingRelay has no stop(); Delete All must call stopForDeleteAll()
Tried: wipeThisPhone called streaming.stop() in AmikaPhone/Models/PhoneModel.swift. StreamingRelay in AmikaPhone/Services/StreamingRelay.swift has no stop(); its func stop() at line 105 belongs to PhoneStreamVoice. Worked: streaming.stopForDeleteAll() ends the running stream, her voice and the queue (review 13-1, fixed in f51b292, not compiled on the iPhone here; only swiftc -parse ran).

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L10020 agent","722d2df1:L10023 tool","722d2df1:L10076 agent","722d2df1:L10080 agent"],"by":["claude-code"]} -->

## F-phone-48009 Week eval records first-token time for the Swift brain only
week's per-reply line carries ms, first_token_ms, prompt_read and prompt_cached. The Swift brain records first_token_ms; python's is null in week (no first-token count for python: 0 turns with a value), so the Python brain's first-token time is not in the eval. Medians are over turns 2 to 13 of each day.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L4254 tool","8072da25:L4067 agent","8072da25:L4077 agent"],"by":["claude-code"]} -->

## F-phone-48010 phone-eval ad6c0d48: LEARN RAW line and about_him shared-predicate fix
phone-eval ad6c0d48 is pushed (check_all exit 0; it merges the lead's 4ec81a40). It holds the Python LEARN RAW eval line (79b93b83) and the shared-predicate fix in about_him on both sides (31273f6e). The fix's replay changed 0 facts across A, B, C, Z, the control and the filter run. The own-words check for home and spouse is still only proposed (F-phone-48005) and waits on the lead.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-phone-2600 LockScreenWords exists only on origin/claude/v15-speaks-first
`LockScreenWords` (the 'Keep her words off the locked screen' setting, key `amika.keepWordsOffLockScreen`, hidden body `Amika has a word for you.`) is defined in AmikaCore/Sources/AmikaCore/SpeaksFirst.swift on origin/claude/v15-speaks-first only. It is not in the branch that holds NeedsYou.swift; NeedsYou reads the same key until that branch merges.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-15","evidence":["1417de36:L208 tool","1417de36:L215 tool","1417de36:L220 agent"],"by":["claude-code"]} -->

## F-phone-2500 Meaning set 3 (blind, no shared words in 24 rows): recovered matches base in the nearest 8
Set 3 (amika-watch-bridge/tests/data/meaning_set3.json: 40 groups, 1,050 unrelated rows, 1,170 in all), scored with .venv/bin/python tools/meaning_probe.py --set tests/data/meaning_set3.json: recovered 68 of 80 in the nearest 8 and 72 of 80 in the nearest 12, the same as base (68 and 72). Words (IDF stems) 39 of 80. On the no_shared_word groups: words 0 of 24, base 15 of 24, recovered 15 of 24 in the nearest 8 (17 of 24 in the nearest 12). Not measured on a phone.

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L725 tool","119471bb:L790 tool","119471bb:L803 agent"],"by":["claude-code"]} -->

## F-phone-2501 Meaning side measurement (round 2 prep): merged encoder fails the sincere-ask separation, recovered matches base
On the honesty fixture (asks vs not_asks, anchors excluded): base honesty_all AUC 0.915, precision at 90% 0.811; recovered AUC 0.915, the same as base; merged AUC 0.459, precision at 90% 0.5. Paraphrase vs made_up AUC 0.999; paraphrase vs someone_else AUC 0.58, so the encoder does not separate a paraphrase from someone else's line. Per-line time was 16.97 ms in one run and 132.83 ms in a rerun under load: not a phone measurement.

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L1014 tool","119471bb:L1033 tool"],"by":["claude-code"]} -->

## F-phone-2502 Meaning side measurement (round 2 prep): base vs recovered ROC
Pooled across the fixtures, base and recovered: asks ROC area 0.915; veto paraphrase against guess 0.991, against made_up 0.999, against someone_else 0.58. With the adapter on, the asks ROC area falls to about 0.46.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-phone-2504 Pinned mind GGUF downloads from huggingface.co on this PC; ollama.com is blocked
The pinned mind file gemma-3-4b-it-Q4_K_M.gguf (ggml-org/gemma-3-4b-it-GGUF at d0976223747697cb51e056d85c532013931fe52e, 2489757856 bytes) downloaded with curl from huggingface.co; its SHA-256 starts 882e8d2d, matching PhoneModels/phone_models.json. ollama.com/install.sh returned 000 and the agent proxy reported ollama.com:443 rejected with HTTP 403, so Ollama and llama-server are not on this PC. Linux harnesses use llama-cpp-python from pypi.org instead.

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L1184 agent","119471bb:L1185 tool","119471bb:L1179 tool","119471bb:L1199 agent","119471bb:L1228 tool","119471bb:L1232 agent"],"by":["claude-code"]} -->

## F-phone-23600 A change to the phone's crisis screen file touches four places in the repo
When the phone's crisis screen file changes, update: AmikaCore/Tests/AmikaCoreTests/ModelFetchTests.swift (the size sum; the check at ModelFetchTests.swift:379 fails with 2 issues until it matches), .github/scripts/test_phone_models.py (size, file name and sha256), PhoneModels/phone_models.json (regenerate with python3 .github/scripts/phone_models.py write), and THIRD_PARTY_NOTICES.md (file name and size). The Swift pin CrisisScreenModel.sha256 changes too.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9528 agent","169e526f:L9554 tool","169e526f:L9557 agent","169e526f:L9562 tool","169e526f:L9564 agent","169e526f:L9568 agent"],"by":["claude-code"]} -->

## F-phone-23601 Round 8 phone file with the closer section reads like the Bridge
The phone file (amika-watch-bridge/tools/export_crisis_screen.py, fp16) is 77,266,688 bytes, +5.33 MB over the round 7 file, sha256 e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f. Against the Bridge: 366 parity lines with 0 decisions differing; only probabilities moved (three crisis lines with "stop" now go to the closer route and are still carded, at 0.97, 0.89 and 0.9997). The phone's size and memory on a device are not measured.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L9498 tool","169e526f:L9500 agent","169e526f:L9505 tool","169e526f:L9512 tool","169e526f:L9514 agent"],"by":["claude-code"]} -->

## F-phone-23602 phone-meaning real files on Linux: parity, timing, and how to rebuild them
On this Linux PC, phone-meaning a3b46b60 with its real files: MEANING_PARITY 222 texts, lowest cosine to the Bridge 0.99999976, windows differ 0. MEANING_TIMING one row 56.45 ms (median of 50), 11.8 tokens a row, 2000 rows 123.5 s. Rebuild the crisis file with `python tools/export_crisis_screen.py --base DIR OUT.bin --quant fp16` in amika-watch-bridge/ (venv .venv): it gives 77266688 bytes, sha256 `e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f`. Rebuild the factors with `python tools/export_meaning_factors.py OUT.bin`: 2669440 bytes, sha256 `377cdf72e25745b52754ca1651b4163bba71b7bc2751a804759effff50674b0f`. Both matched their pins.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L10474 tool","169e526f:L10550 tool","169e526f:L10469 agent"],"by":["claude-code"]} -->

## F-phone-2200 LockScreenWords exists only on origin/claude/v15-speaks-first
Replaces F-phone-2600.

`LockScreenWords` (the 'Keep her words off the locked screen' setting, key `amika.keepWordsOffLockScreen`, hidden body `Amika has a word for you.`) was defined in AmikaCore/Sources/AmikaCore/SpeaksFirst.swift on origin/claude/v15-speaks-first only. Merged 2026-12-13 into the speaks-first branch as 5861e4af (local, not pushed): `keepOffKey` is declared once in AmikaCore/Sources/AmikaCore/LockScreenWords.swift, and SpeaksFirst.swift's `LockScreenWords` became an extension (hiddenBody, body) that joins it. NeedsYou reads the same key.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6046 agent","e16b16d4:L6051 agent","e16b16d4:L6066 agent"],"by":["claude-code"]} -->

## F-phone-2201 The 'Keep her words off the locked screen' switch is checked only by the app building
No UI test drives `LockScreenWords.keepOffKey` (`amika.keepWordsOffLockScreen`). Compile 49082249937 on 55d7a548 built the app with it, and the 5 probe tests passed, but none of them exercises the switch. On a locked real iPhone: not measured.

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6462 tool","e16b16d4:L6469 agent","e16b16d4:L6513 agent"],"by":["claude-code"]} -->

## F-phone-38 No app code sent settings to the Bridge before the round
Before 40c1653, no app code called BridgeClient.updateSettings (AmikaCore/Sources/AmikaCore/BridgeClient.swift), so the Bridge never received quiet hours, inboxes or the Health Context opt-in from the iPhone. Fixed by AmikaCore/Sources/AmikaCore/BridgeSettingsSync.swift (one POST per change, tested on Linux) and wiring in AmikaPhone/Models/PhoneModel.swift.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L4702 agent","ca86516d:L4821 agent","ca86516d:L4834 agent","ca86516d:L4846 tool","ca86516d:L4851 agent"],"by":["claude-code"]} -->

## F-phone-1600 Keep her memory export carries the facts vec column
Replaces F-phone-2503.

Keep her memory export carries the facts vec column
MemoryStore's export (exportMemory) seals the facts table, whose columns include vec, into the passphrase file. Left out of it: the take-back record and owed turns. Status: the lead's b438e069 now runs `UPDATE facts SET vec = NULL` on the export's copy before VACUUM (MemoryStore.swift:1646), and importMemory blanks any vec a file brings (MemoryStore.swift:1789). Tests: MeaningKeepMemoryTests. The phone's own vector writes are still gated by MeaningFillTripwireTests.

<!-- librarian {"since":"2026-12-15","evidence":["5e21f526:L7469 agent","5e21f526:L7479 tool"],"by":["claude-code"]} -->

## F-phone-39 AlarmKit's Alert(title:stopButton:) init is deprecated; the other calls match Apple's declarations
Phone-hands' AlarmKit calls match Apple's declarations for alarmkit/alarmmanager/alarmconfiguration and alarmkit/alarmpresentation/alert. Alert(title:stopButton:) has been deprecated since 26.1: a warning only, left as is.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L24926 tool","ca86516d:L25040 agent"],"by":["claude-code"]} -->

## F-phone-40 llama.cpp's official b13004 XCFramework has no iOS simulator slice
The official llama.cpp b13004 XCFramework has no simulator slice, so phone-mind builds only the test-only simulator part here and takes the shipped device files from upstream by hash. The app's build with MindLlama linked is not yet proven on macOS (mind.yml app job).

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L25365 tool","ca86516d:L25730 agent"],"by":["claude-code"]} -->

## F-phone-41 Gemma3's restored prefix differs slightly from one-pass prefill
With gemma3's sliding-window cache, a restored prefix gives the same top token as a one-pass prefill but a logit gap of about 1.2 to 1.5. The phone always runs from a restored prefix (MindLlamaEngine saves, clears and restores even on a fresh build), so warm equals cold there.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L25456 agent"],"by":["claude-code"]} -->

## F-phone-42 The llama.xcframework adds about 14 MB uncompressed to the iPhone download
Measured on the Linux side by phone-mind: the framework adds about 14 MB uncompressed to the iPhone download (device slice). The crisis screen file is 66.6 MB; the app's size bar is 200 MB (F-phone size bar). Not measured as a shipped .ipa size.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L26453 agent"],"by":["claude-code"]} -->

## F-phone-3900 A temporary full-accuracy request (requestTemporaryFullAccuracyAuthorization (unverified)) needs…
A temporary full-accuracy request (requestTemporaryFullAccuracyAuthorization (unverified)) needs `NSLocationTemporaryUsageDescriptionDictionary` in AmikaPhone/Info.plist with a `PlaceReminders` purpose string; AmikaPhone/Info.plist now has it (added after NSLocationDefaultAccuracyReduced). `plutil`/plistlib parse and `.github/scripts/lint_plists.py` pass. The real Precise prompt is not measured.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1769 agent","28e86897:L1771 tool"],"by":["claude-code"]} -->
