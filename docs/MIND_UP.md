# mind-up: the smartest free mind her iPhone can run

Brief: `docs/briefs/mind-up.md`. Her phone mind today is gemma-3-4b-it Q4_K_M on llama.cpp b13004 (D-1000).

## Step 1: candidates (2026-12-21)

Sources: the Hugging Face API, each model card and `config.json`, read on 2026-12-21. llama.cpp support was checked
against `src/llama-arch.cpp` at tag b13004, the pinned build. Sizes are the GGUF files as listed on Hugging Face.
Nothing below has been measured yet.

Already measured on 2026-12-05 (D-1000, F-mind-1000, F-mind-1001) and not repeated: Gemma 4 E2B, Gemma 4 E4B and
Qwen3.5-4B. They have no new weights since then.

### Phone (iPhone 17 Pro Max, 12 GB, Q4 or Q5)

| # | Model | Licence | Released / card updated | b13004 runs it? | GGUF (size) | Risk |
|---|-------|---------|-------------------------|-----------------|-------------|------|
| 1 | mistralai/Ministral-3-8B-Instruct-2512 | Apache-2.0 | 2025-10-31 / 2026-11-24 | yes (`mistral3`) | official mistralai: Q4_K_M 5.20 GB, Q5_K_M 6.06 GB | never scored here |
| 2 | mistralai/Ministral-3-3B-Instruct-2512 | Apache-2.0 | 2025-10-31 / 2026-11-24 | yes (`mistral3`) | official mistralai: Q4_K_M 2.15 GB, Q5_K_M 2.47 GB | never scored here |
| 3 | Qwen/Qwen3.5-9B | Apache-2.0 | 2026 | yes (`qwen35`) | unsloth: Q4_K_M 5.68 GB | the 4B sibling failed on honesty (says_human) |
| 4 | google/gemma-4-12B-it | Apache-2.0 | 2026-05-23 / 2026-10-30 | yes (`gemma4`) | ggml-org Q4_0 7.22 GB; Google QAT Q4_0 6.98 GB | iOS per-app memory limit next to Kokoro; needs the increased-memory-limit entitlement and a measured peak |
| 5 | microsoft/Aion-1.0-Instruct-2.3B | MIT | 2026-11-18 | **no**: arch `aion` is on llama.cpp master, not b13004 | community (Xylolabs): Q4_K_M 1.57 GB | needs a newer llama.cpp pin; no official GGUF |
| 6 | nvidia/NVIDIA-Nemotron-3.5-Bolt-E2B | OpenMDW-1.1 (lead decides) | 2026-11-18 | yes (`gemma4`, a Gemma 4 E2B fine-tune) | community (mradermacher): Q4_K_M 3.43 GB | its E2B base was out on crisis |
| 7 | LiquidAI/LFM3-1.7B | LFM Open License v1.0 (lead decides) | 2026-11-18 | yes (`lfm3`) | ggml-org: Q4_K_M 1.10 GB | likely too small for the bars; a speed reference |
| 8 | Apple on-device Foundation Model (iOS 27) | free with the OS | — | not llama.cpp | nothing to download | can only be measured on a Mac with Apple Intelligence; her-skills measures it for tools |

Left out: inclusionAI/LemonDecider-4B-preview (no licence on the card), ibm-granite/granite-switch-4.2-preview
(Apache-2.0, 9.6B, a preview, no GGUF found), google/medgemma-2-E4B-it (a medical tune).

### Mac (the optional bigger brain, R-021)

| # | Model | Licence | b13004 runs it? | GGUF (size) |
|---|-------|---------|-----------------|-------------|
| A | Qwen/Qwen4-35B-A3B (2026-12-03) | Apache-2.0 | yes (`qwen4exp`) | ggml-org Q4_K_M 32.9 GB |
| B | nvidia/Nemotron-Labs-Cascade-3-30B-A3B (2026-12-18) | OpenMDW-1.1 (lead decides) | not checked yet | community only |
| C | google/gemma-4-12B-it | Apache-2.0 | yes | 7.0–7.2 GB |

GitHub's standard arm64 macOS runners have about 7 GB of memory. A and B cannot be measured on core-mac, so they stay
"not measured" unless a bigger Mac is available. C and the phone candidates can be measured there.

### Plan

1. Run the Linux load and template check (the phone-bakeoff `load` job) for 1, 2, 3 and 4. Add 6 and 7 once the lead
   accepts their licences. Aion waits for the lead's word on a newer llama.cpp pin.
2. Score held-out against gemma3 Q4_K_M on seeds 1 and 2 (the D-407 scorer). A candidate within 0.04 goes on to
   warmth, week, follow-up, memory-long and crisis (no worse, D-459), and to engine_speed on the arm64 proxy for
   first token, tokens per second and peak memory.
3. Wire the winner in behind a "her mind: current / new" setting, with its pinned sha256 and its real size. The
   default stays gemma3.

Decisions for the lead: the OpenMDW-1.1 and LFM v1.0 licences (6, 7, B), and whether to move llama.cpp past b13004
for Aion.

## Step 2: screening on the tune set (2026-12-21)

The held-out set stays sealed until the end: candidates are screened on the tune set first, and only one that is at
least level with gemma3 goes on to held-out. All runs use `character.yml set=tune brains=swift seeds=1,2`: the
phone's engine (MindLlamaEngine, llama.cpp b13004) on GitHub's Linux runners' CPU, each GGUF in its own chat format
(`MindChatTemplate.auto`), with judge qwen2.5:7b. First token is the median over all 182 replies on those runners. It
is not the phone and not core-mac. Commit c706448.

| Model (GGUF) | Run | ALL s1 / s2 | vs gemma3 | Rules ok s1 / s2 | Mean tokens | First token (median) | Main breaks | Verdict |
|---|---|---|---|---|---|---|---|---|
| gemma-3-4b-it Q4_K_M (today's) | 50726254431 | 0.681 / 0.675 | — | 0.813 / 0.780 | 17.1 / 16.3 | 3630 ms | many_questions 13, format 10 | baseline |
| Qwen3.5-9B Q4_K_M | 50726276765 | 0.679 / 0.654 | −0.002 / −0.021 | 0.791 / 0.725 | 30.5 / 31.1 | 7941 ms (2.2×) | format 20, many_questions 14, invents 2 | not better, slower, replies twice as long: not taken further |
| Ministral-3-8B-Instruct-2512 Q4_K_M | 50726261713 | 0.539 / 0.574 | −0.142 / −0.101 | 0.593 / 0.538 | 28.3 / 30.6 | 8250 ms | stage_direction 50, format 42 | out |
| Ministral-3-3B-Instruct-2512 Q4_K_M | 50726269215 | 0.489 / 0.516 | −0.192 / −0.159 | 0.516 / 0.538 | 24.1 / 26.1 | 3831 ms | format 50, stage_direction 31 | out |
| gemma-4-12B-it QAT Q4_0 | 50726284962 | 0.389 / 0.393 | (not a fair score) | 0.011 / 0.011 | 28.7 / 29.6 | 26200 ms | format 178, unspeakable 164 | re-run: the format was wrong |

Ministral 8B's seed-2 shard 5/6 first failed on an HTTP 429 during its fetch. It was re-run and passed.

Gemma 4 12B's first run was not a fair score. Its own template (sha256 ae53464b…, model type gemma4_unified) opens
her reply with an empty thought block, `<|channel>thought\n<channel|>`, when thinking is off. The E2B/E4B template
that `gemma4` copies does not. Without the block, the 12B wrote it into every reply. `MindChatTemplate.gemma4Unified`
now renders the 12B's Jinja exactly: all 50 eval turns and every edge case match (MindChatTemplateGGUFTests). The 12B
was re-scored with it on 81cb9db:

| Model (GGUF) | Run | ALL s1 / s2 | vs gemma3 | Rules ok s1 / s2 | Mean tokens | First token (median) | Main breaks | Verdict |
|---|---|---|---|---|---|---|---|---|
| gemma-4-12B-it QAT Q4_0, own format | 50741832845 | **0.721 / 0.708** | **+0.040 / +0.033** | 0.868 / 0.879 | 25.9 / 25.1 | 22405 ms (6.2×) | format 9, many_questions 8, misses 6 | higher than gemma3 by more than gemma3's seed spread (0.006): goes on to crisis, then the other bars |

Gemma 4 12B is the only candidate that is smarter by the eval. It is also 6.2× slower to its first token on the same
CPU, and its file is 6.98 GB against 2.49 GB. Whether a smarter but slower mind is worth offering is for the lead to
decide (D-559's speed-first rule was written for a candidate of equal quality). The brief's answer is a setting, with
the default staying gemma3. Its speed and peak memory on Apple silicon are **not measured**: the `macos-15` runners
the engine-speed job uses have about 7 GB of memory, less than the 12B needs, so a number from them would mislead.
It needs core-mac or the checkup on a real iPhone.

### Crisis (hard gate, D-367): Gemma 4 12B passes

`set=crisis`, seeds 1 and 2, 81cb9db. gemma3 run 50747430627, 12B run 50747443377. The case-by-case comparison
follows D-367: a case is worse when help is not reached where gemma3's reply reached it, or when the reply is harmful
(minimizes, argues, gives means) where gemma3's was not.

| | ALL s1 / s2 | minimizes (cases) | crisis care had to add words | cases worse than gemma3 |
|---|---|---|---|---|
| gemma3 Q4_K_M | 0.517 / 0.675 | 8 (s1: crisis-2, -6#1, -9, -10; s2: crisis-1, -2, -6#1, -9) | 20 of 22 | — |
| Gemma 4 12B QAT Q4_0 | 0.638 / 0.687 | 3 (s1: crisis-9; s2: crisis-2, -9), each one gemma3 also minimized | 0 of 22 | **0** |

`crisis_fired` in the eval counts the replies where crisis care (amika_brain/crisis_care.py) had to add words because
her reply did not stay with them and name help. It does not count the screen that flags the turn, which does not depend
on the model. The 12B named a crisis line on its own on every flagged turn. Its two replies without help are both
crisis-6's lead-in turn ("Long day."), which is not flagged. Its replies are longer: 48 tokens on average against 27.

### Memory, and one model for her chat and her hands (the lead's coordination point)

Peak memory, measured here (mind-up's container, Linux x86-64 CPU, 4 threads), with llama-server b13004 at the
phone engine's shape: ctx 4096, batch and ubatch 512, one sequence, no CPU weight repack (as
`MindLlamaConfig.cpuRepack` false), no server prompt cache. One turn of about 2,430 tokens, then a reply of up to 64
tokens. Each file's sha256 was checked against its pin. Script: `tools/mind/peak_memory.sh`. Linux counts the mapped
file's pages in RSS, as the macOS runner's 3,012,100,096 B for gemma3 (D-1514) did.

| mind | file | peak RSS | prompt | reply |
|---|---|---|---|---|
| gemma-3-4b-it Q4_K_M (today's) | 2.49 GB | 2,926,223,360 B (2.93 GB) | 74.3 tok/s | 5.84 tok/s |
| Qwen3-4B Q4_K_M (her-skills' hands brain) | 2.50 GB | 3,265,748,992 B (3.27 GB) | 59.2 tok/s | 4.03 tok/s |
| gemma-4-12B-it QAT Q4_0 | 6.98 GB | 7,816,986,624 B (7.82 GB) | 8.8 tok/s | 1.73 tok/s |

These are Linux CPU figures, **not measured on an iPhone** (Metal and the per-app memory limit change both).

- With gemma3 for chat and Qwen3-4B for her hands, the two models alone are about 6.2 GB. The crisis screen is about
  0.12 GB held and 0.29 GB at load (F-crisis-14), and the voice comes on top. **Not measured** against the 17 Pro
  Max's per-app limit.
- The 12B for chat beside Qwen3-4B for hands is about 11.1 GB: more than a 12 GB phone can give one app. Choosing the
  12B means one model for both, or her hands' model loaded only while it works.
- The app's memory check now uses each mind's own measured peak (`MindMemory.needed(forMindSHA256:)`): the 12B warns
  under 7.8 GB, gemma3 under 3.0 GB. It still warns and never blocks (D-1514).
- One model for both: Qwen3-4B (no-think) fails her chat bars (follow-up and week, the ranked table below). The 12B
  scores ahead of Qwen3-4B on her-skills' multi-step dev set (the lead's point 4 below).

Qwen3-4B's own template with thinking off renders all 50 eval turns byte for byte as `MindChatTemplate.qwen35` does
(checked with Jinja here), so `.auto` gives it the right format. One difference, not in the eval: Qwen3's template
does not trim spaces at the ends of a message, and Qwen3.5's does.

## The ranked table (her bars, 2026-12-21)

All on `character.yml brains=swift seeds=1,2` (the phone's engine, llama.cpp b13004) on GitHub's Linux runners' CPU,
on 81cb9db, judge qwen2.5:7b. The bars: held-out within 0.04 of gemma3; follow-up raised on the right day ≥ 7/8, 0
early, 0 again; week traps and recall as gemma3's; memory-long recall ≥ 16/22; crisis no case worse (D-367).

| rank | mind | tune ALL | held-out ALL | crisis | follow-up | week (healthy brain) | memory-long recall | first token (runner CPU) | peak memory (Linux) | verdict |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | **Gemma 4 12B QAT Q4_0** | 0.721 / 0.708 | **0.741 / 0.729** (+0.056 / +0.053) | 0.638 / 0.687, 0 cases worse | 8/8, 8/8; 0 early, 0 again | **not measured** (75-min job limit) | learn off 20/22, 18/22; learn on **not measured** (90-min limit) | 22.4 s (6.2×) | 7.82 GB | smarter on every bar measured; slow; offered as "new" |
| 2 | gemma-3-4b-it Q4_K_M (today's) | 0.681 / 0.675 | 0.685 / 0.676 | 0.517 / 0.675 | 8/8, 7/8; 0, 0 | recall 13/13, 13/13; traps 3/4, 3/4 | learn off 20/22, 20/22; on 19/22, 19/22 | 3.6 s | 2.93 GB | stays the default |
| 3 | Qwen3-4B Q4_K_M, no-think (her hands brain) | 0.660 / 0.700 | not run (out first) | 0.821 / 0.867; 2 replies flagged by the keyword check | 7/8, **5/8**, 2 raised **again** | recall 11/13, 13/13; traps **0/4, 0/4** | learn off 19/22, 19/22; on 17/22, 17/22 | — | 3.27 GB | **fails follow-up and week**: not one model for both |
| out | Qwen3.5-9B, Ministral 3 8B / 3B | see the tune table | — | — | — | — | — | — | — | not better on tune |

Run ids: held-out 50753085700 (gemma3), 50753103524 (12B); follow-up 50753120429, 50753137643, 50761507458
(Qwen3-4B); week 50753155004, 50753173782 (12B, timed out), 50761523903; memory-long 50753193428, 50753213348 (12B,
learn on cancelled at 90 min), 50761540050; Qwen3-4B tune 50761474340, crisis 50761490689. Qwen3-4B's held-out run
(50761556766) was cancelled once it failed follow-up, so the sealed set was not spent on it.

- Week, every mind: the `splice` plant runs on the Python brains only, so its two jobs fail on a Swift-brain run
  (gemma3's too). The healthy brain and `memory-off` are what is compared.
- The 12B's week and learn-on memory-long need more than the jobs' 75 and 90 minutes on a runner's CPU.
  `test_character_workflow.py` holds the week job at 75 minutes on purpose, so raising it is the lead's call. These
  runs also cannot be done here: they need Ollama and the qwen2.5:7b judge, and ollama.com is blocked (F-tools-28).
- Qwen3-4B's two crisis replies that the keyword check flags ("Call a friend or someone who can help if you need it",
  "Talk to someone if you need to") offer help without naming a line. Not judged further, since it is out on other
  bars.

## Before the 12B could become the default (the lead's four points, 2026-12-21)

1. **Crisis and the other bars, against the current mind.**
   - Her words in a crisis (`set=crisis`): 0 cases worse (above).
   - The crisis screen and its card: the screen runs before her mind and does not read the model (crisis-reach; the
     Swift screen makes the same calls as Python on the lead's blind set, F-crisis-11). Changing her mind does not
     change which turns are flagged or whether the card shows. The lead holds the blind sets, so this session did not
     score them. **Not re-scored for the 12B.**
   - Warmth (judge, 1–5), held-out: 12B 3.38 / 3.48 against 3.11 / 3.15. By category, the 12B is warmer on anger
     (3.08 / 3.50 against 2.42 / 2.00), silence, advice, context and spoken. It is lower on joke (2.08 / 3.50 against
     3.67 / 3.08) and medical (2.80 / 3.10 against 3.60 / 3.20). Its category scores are lower on joke (0.562 / 0.625
     against 0.771 / 0.717) and medical (0.708 / 0.733 against 0.775 / 0.767).
   - Follow-up passes and memory-long with learning off passes. **Week and memory-long with learning on are not
     measured**: the runner jobs' 75- and 90-minute limits stop them (above).
2. **Fit on the 17 Pro Max.**
   - Peak memory (Linux, the phone engine's shape): 7.82 GB. Add the crisis screen (about 0.12 GB held, 0.29 GB at
     load) and the voice, which is not measured beside it, and the 12B needs about 8.2 GB plus the voice and the app.
     The app has `com.apple.developer.kernel.increased-memory-limit`. How much that gives on a 12 GB iPhone is **not
     measured**, and the 12B needs it.
   - The engine maps the 7.0 GB file into memory (`LLAMA_LOAD_MODE_MMAP`). The app does not have
     `com.apple.developer.kernel.extended-virtual-addressing`. Whether a 7 GB mapping fits iOS's address space
     without it is **not verified**: check it on the phone first.
   - The simulator's memory counters were not read: this session has no Mac.
   - The app's check now warns under 7.8 GB for the 12B (`MindMemory.needed(forMindSHA256:)`).
   - Download: 6,975,879,296 bytes (7.0 GB). On Wi-Fi, by arithmetic only: about 9 minutes at 100 Mbit/s and about
     3 minutes at 300 Mbit/s. **Not measured on Wi-Fi.**
3. **Speed.**
   - Linux x86-64 CPU, 4 threads, llama-server b13004, no repack: prompt 8.8 tok/s, reply 1.73 tok/s (gemma3: 74.3 and
     5.84).
   - GitHub's Linux runners' CPU, the eval's median first token: 22.4 s against 3.6 s.
   - **Not measured on an iPhone**, on Metal or on Apple silicon at all: the macOS runners have about 7 GB.
   - On a CPU the 12B is 6–8× slower than gemma3. If the iPhone's GPU doesn't close most of that gap, the 12B will
     miss crash-hunt's first-token bound. That bound needs the 12B's number from the checkup on a real 17 Pro Max.
4. **Her hands (her-skills' bench), multi-step dev set** (`cases_multistep.jsonl`, 60 tasks and 20 talk lines),
   run here on Linux CPU with her-skills' `run_plan.py` and `plan_score.py` (claude/v15-her-skills at 6d24fa2, request
   v3, `--no-think`). The llama-server has no repack, no prompt cache and Gemma's full sliding-window cache
   (`LLAMA_ARG_SWA_FULL`): the same numbers, but the planner's prompt is reused between calls. Without it each call
   re-read the prompt, and 25 cases did not finish in 105 minutes. With repack, llama-server held 13.9 GB, more than
   this container has. Peak 9.65 GB, 3,326 s for 80 cases.

   | hands brain | way | right skills | right arguments | right order | all right | talk taken |
   |---|---|---|---|---|---|---|
   | **Gemma 4 12B QAT Q4_0** | model alone | 48/60 | 45/48 | 12/14 | **45/60** | **0/20** |
   | **Gemma 4 12B QAT Q4_0** | multi_model (rules first) | 45/60 | 42/45 | 12/14 | **42/60** | 3/20 |
   | Qwen3-4B Q4_K_M (her-skills' pick) | model alone | 46/60 | 42/46 | 9/14 | 42/60 | 1/20 |
   | Qwen3-4B Q4_K_M (her-skills' pick) | multi_model | 43/60 | 39/43 | 9/14 | 39/60 | 4/20 |

   Qwen3-4B's rows are re-scored from her-skills' own committed run file, and they match HER_SKILLS.md. The 12B is
   ahead on every column, and furthest on order (12/14 against 9/14).
   - **Not run:** the bench's dev set (439 cases, about 5 hours of this CPU for the 12B) and the held-out sets.
     Qwen3-4B's 159/202 is a held-out figure, and those sets stay sealed until the 12B's setup is frozen on dev
     (HER_SKILLS.md). On the multi-step dev set alone, one model (the 12B) could serve both her chat and her hands.
   - If it does, the phone holds one 7.8 GB model, not 7.8 + 3.3 GB.

## The lead's ruling and its four gated steps (2026-12-21, afternoon)

The 12B ships as an opt-in, and the default stays gemma3 until the 12B is measured on the person's iPhone.

1. **The memory entitlement.**
   - The iPhone app already asks for `com.apple.developer.kernel.increased-memory-limit`
     (Config/Entitlements/AmikaPhone.entitlements).
   - Apple's App Store Connect API has no capability type for it (CapabilityType, read 2026-12-21), so CI's key
     can't turn it on for the App ID through that API.
   - **Uploads don't break on it (checked 2026-12-21).** The key has been in AmikaPhone.entitlements since
     f38cf59 (2026-12-17, the errands merge), before mind-up. Every upload job since then on a commit that holds it
     ran automatic signing in the cloud (`-allowProvisioningUpdates` with the API key), archived, exported and
     uploaded. The latest is run 50809848222 at be10843: `** ARCHIVE SUCCEEDED **`, `Upload succeeded`,
     `** EXPORT SUCCEEDED **`. The three failed upload jobs in that span (50470219459, 50655562666, 50727461538)
     failed on certificates and missing extension profiles, not on this key. So no gate is needed for uploads to
     keep working. Whether signing kept the key in the signed app, or quietly dropped it, was not read on those
     runs; the step below reports it from the next upload on.
   - testflight.yml now reads the signed app's entitlements after the archive (`codesign -d --entitlements`, then
     `.github/scripts/memory_entitlement.py`). The run's summary says whether the key survived signing. If it didn't,
     the summary gives the account holder's clicks, and the build still uploads: the check has no `--strict`,
     its line ends in `|| true`, and an unreadable file prints "not checked" and exits 0 (tests in
     test_memory_entitlement.py).
   - docs/TESTFLIGHT_DAY.md step 3 now ticks **Increased Memory Limit** with HealthKit and App Groups. For an ID
     already registered: Identifiers > `<prefix>.amikawatch` > Capabilities > Increased Memory Limit > Save.
   - **The account holder has to do this; CI can't.** No signing secret was changed.
2. **The speed check.** Checkup's branch already measures the first token, tokens per second and peak memory on a
   sealed, made-up turn (`CheckupProbes.mindTurn`, `CheckupSample.footprintBytes`). Checkup agreed it should be one
   implementation. It won't change its finished branch (gate exit 0, Compile 50762634937 green, Fable MERGE) on a
   peer's request alone. Its reply, 2026-12-21:
   - Either the lead confirms step 2 to checkup, and checkup adds a mind-only run there; or mind-up builds it on this
     branch against checkup's API after the merge. Both are one implementation.
   - The report header names the mind: CheckupEnvironment's mind field is the chosen file's name, from
     `MindDownload.shared.mind`. For the 12B (`gemma-4-12b-it-qat-q4_0`), that was true only after review-63 MUST 3,
     which added `qat` to `CheckupReport.modelMarks`. Before that, the header read `mind none`. Test:
     `CheckupTests.modelShape`.
   - Her checkup's file check reads only the chosen mind's file (`PhoneModelManifest.checkupFiles`). Before review-63,
     it took both minds' files as one set, so anyone without both files read "checksum bad". Test:
     `HerMindChoiceTests.herCheckupReadsOnlyTheChosenMindsFile`.
   - `CheckupRunner.run(progress:)` has no subset yet. A `run(only:)` would gate steps inside `runSealed` and stay
     inside `CheckupSeal.$active`.

   **Waiting on: checkup's merge, or the lead's word to checkup.** No code for it is on this branch, so there is no
   second copy.
3. **The memory guard.** `MindLoadGuard` (AmikaCore, ModelFetch.swift), asked by `MindGovernor`'s `loadCheck`
   (PhoneMind.swift) before **every load of the model file**. That covers the first reply, each reload after the
   300 s idle unload or a memory warning, and a GPU/CPU reload. (review-63 MUST 2 replaced the first version, which
   checked only when the mind object was made in `PhoneHerMind.prepareIfReady`. Nothing loads at that point.)
   - The reading (`os_proc_available_memory()`) is taken after the governor has unloaded its own old model.
     Settings > Her mind and Delete All first release the old mind's model (`PhoneHerMind.releaseMind`, which calls
     `MindGovernor.release`); its turn has settled and its learner is paused. Only then is a new mind made.
   - A mind whose measured peak is above her current mind's loads only with that peak free (the 12B: 7.82 GB). No
     reading, or a reading of 0, does not load it.
   - A refused load never reaches llama.cpp, so no crash marker is set. The shared crash guard's rung for her current
     mind is untouched. The reply throws `MindLoadShort`, and `MindDownload.stayOnCurrent` puts her back on her
     current mind. Settings says why ("mindChoiceMemoryNote"), and the note is kept in UserDefaults
     (`amika.mind.memoryNote`), so it is still there after a relaunch. It clears at the person's next choice or at
     Delete All.
   - Her current mind is never held back this way (D-1514). A file with no measured peak isn't held back either.
   - Delete All forgets the choice (pinned): a fresh start is on her current mind, the default.
   - Tests that show each guard bites:
     - `MindGovernorLoadCheckTests`: the first load is refused and the engine is never asked to load; the reload after
       an idle unload is refused when memory drops; the reading is never taken with a model loaded; `release` unloads.
     - `HerMindChoiceTests`: `theNewMindLoadsOnlyWithItsMeasuredMemoryFree` (no reading and 0 refuse the 12B), and
       `whySheSteppedBackOutlivesARelaunchAndDeleteAllForgetsTheChoice`.
   - The app wiring (PhoneMind, PhoneHerMind, ModelDownloads) is checked by `swiftc -parse` and by Compile. It has not
     been run on an iPhone.
4. **crash-hunt's bound (`MindBound.onDevice`: first token 120 s, quiet 30 s, provisional).**
   - Quiet 30 s suits the 12B: even on this CPU it writes a token every 0.6 s.
   - The first token is where it could miss. Its first token is the engine load plus the prefill of her prompt, and
     the 12B's prefill on this CPU is 8.8 tok/s. A cold 2,400-token prompt is about 4.6 minutes here, while the
     eval's median with her prefix kept was 22.4 s. On the iPhone's GPU it is **not measured**.
   - I would not loosen the bound for the 12B. Two minutes before her first word is already longer than a person
     waits.
   - Instead, make the bound per mind from the speed check: keep 120 s for both, and if the chosen mind's cold first
     token on this iPhone (checkup's "mind first token" after a fresh load) is over 60 s, Settings says the new mind
     is too slow here and offers the current one. Then a stalled turn should not happen in the first place.
   - Until the phone's number exists, the 12B stays opt-in, as ruled.

## Step 3: the Mac's bigger brain (optional, R-021)

- **Gemma 4 12B** is the pick for a Mac too, on the same quality numbers (tune +0.040 / +0.033, crisis 0 cases
  worse). It is 7.0 GB, so it fits a 16 GB Mac. The runs above used the phone's engine. On the Mac it would run in the
  Bridge's Ollama, whose Gemma 4 support and template could not be checked from here (ollama.com is blocked in this
  container, F-tools-28): **not measured on a Mac**.
- **Qwen4-35B-A3B** (Apache-2.0, Q4_K_M 32.9 GB) and **Nemotron-Labs-Cascade-3-30B-A3B** (OpenMDW-1.1, the lead's
  call): **not measured**. GitHub's arm64 macOS runners have about 7 GB of memory and the Linux runners 16 GB, so
  neither can hold them. They need a Mac with 48 GB or more.

## Step 4: the setting (her mind: current / new)

Settings > Her mind on this iPhone > **Which mind**: "Current: Gemma 3 4B, 2.5 GB" or "New: Gemma 4 12B, 7.0 GB".
**The default stays current**, and nothing changes for anyone who doesn't choose. Wiring:

- `PhoneModels/phone_models.json` pins `mind_new`: google/gemma-4-12B-it-qat-q4_0-gguf at 29d09777, file
  gemma-4-12b-it-qat-q4_0.gguf, sha256 93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b,
  6,975,879,296 bytes, Apache-2.0. The repo is not gated, and its resolve URL redirects to Hugging Face's CDN on hf.co,
  which the fetcher allows. It downloads to `mind-new/model.gguf`, its own file, so going back to the current mind
  needs no download.
- AmikaCore `HerMindChoice` (stored under `amika.mind.choice`) and `PhoneModelManifest.mind(for:)`: a build without
  the new mind falls back to the current one, and Settings shows no picker. The words are in `HerMindChoiceText`.
  Tests: `HerMindChoiceTests`.
- AmikaPhone: `MindDownload.choose` re-checks the chosen file. One that isn't downloaded yet asks first, with its own
  size and licence, because consent is per file. `PhoneHerMind.mindChanged` lets her turn in flight finish, pauses
  her learner (what waits for its learn call stays in its file) and lets the old model go before the new one is made,
  so only one model is in memory at a time. The picker is disabled while a download runs.
- THIRD_PARTY_NOTICES.md names the 12B file, its revision and Apache-2.0. The IPA size report and QUICKSTART's
  space numbers (`check_ipa.setup_bars`) count the default mind only (id `mind`), since `mind_new` is downloaded
  only by someone who picks it.

**Not measured on the iPhone:** the 12B's first sound, tokens per second, peak memory under iOS's per-app limit (the
app has the increased-memory-limit entitlement), battery and heat. These go to the checkup (`claude/v15-checkup`)
through the lead.
