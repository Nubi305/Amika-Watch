---
title: Notes from branch claude/v15-mind-up
type: branch-notes
branch: claude/v15-mind-up
---
# Notes from branch `claude/v15-mind-up`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-mind-20600 mind-up tune screen: Ministral-3 8B/3B out, Qwen3.5-9B not better and 2.2x slower than gemma3 Q4_K_M
character.yml set=tune brains=swift seeds 1,2, commit c706448, MindLlamaEngine b13004 on Linux runners, judge qwen2.5:7b. ALL s1/s2: gemma3 Q4_K_M 50726254431 0.681/0.675 (first token median 3630 ms, 17 tokens); Qwen3.5-9B Q4_K_M 50726276765 0.679/0.654 (7941 ms, 30 tokens, invents 2); Ministral-3-8B Q4_K_M 50726261713 0.539/0.574 (stage_direction 50, format 42); Ministral-3-3B Q4_K_M 50726269215 0.489/0.516. Ministral rendered in its own format (MindChatTemplate.mistral3, Jinja-checked). Table in docs/MIND_UP.md.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-mind-20601 Gemma 4 12B's template opens her reply with an empty thought block; without it the 12B writes it into every reply
Gemma 4 12B-it GGUFs (Google QAT Q4_0 and ggml-org Q4_0) carry chat template sha256 ae53464b..., which with thinking off ends the generation prompt with <|turn>model\n<|channel>thought\n<channel|>. E2B/E4B's 0a2c8073 does not. Rendered with MindChatTemplate.gemma4, the 12B wrote the block into 178 of 182 replies (run 50726284962: format 178, unspeakable 164, ALL 0.389/0.393, not a fair score). Otherwise the two templates render the eval's 50 turns identically. MindChatTemplate.gemma4Unified (detected from the template) adds the block; commit 81cb9db.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-20600 mind-up: her chat formats gain mistral3 and gemma4Unified in MindChatTemplate, checked against each GGUF's own Jinja
Decision: MindChatTemplate gets a `mistral3` format (Ministral 3) and a `gemma4Unified` format (Gemma 4 12B: gemma4 with her reply opened by an empty thought block). Both are checked by tools/mind/template_renders.py against the GGUF's own template in MindChatTemplateGGUFTests.
Why: Ministral's GGUFs would fall back to the Gemma 3 format, which is wrong for them (L207). The 12B's template writes an empty thought block into every reply, which the gemma4 format lacked (F-mind-20601); without it the 12B scored format 178 and unspeakable 164 breaks (run 50726284962).
Rejected: scoring the 12B with the gemma4 format; that run was not a fair score.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L207 agent","7eb367e1:L258 agent","7eb367e1:L585 agent","7eb367e1:L592 agent","7eb367e1:L600 agent","7eb367e1:L705 agent"],"by":["claude-code"]} -->

## D-20601 mind-up: Settings offers Gemma 4 12B as a 'new' mind beside her current one; the default stays gemma3:4b
Decision: the manifest gets a `mind_new` entry (Gemma 4 12B QAT Q4_0 pinned to commit 29d097773436b69ff9feafd636ab4cf873786537), and Settings > Her mind shows a picker. Choosing 'new' asks again for its own size and licence. The default is the current mind (gemma3:4b).
Why: the 12B is 6.2x slower to the first token on the runner (22405 ms vs 3630 ms), and its phone bars are not measured. D-559 keeps gemma3:4b unless a candidate clears speed, then crisis as a hard gate, then the other bars.
Rejected: making the 12B the default before the held-out, follow-up, week, memory-long and phone measurements are in.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L713 agent","7eb367e1:L719 agent","7eb367e1:L721 tool","7eb367e1:L743 agent","7eb367e1:L985 agent","7eb367e1:L1017 agent","7eb367e1:L1025 agent","7eb367e1:L917 agent"],"by":["claude-code"]} -->

## F-ci-20600 A character eval shard can fail on a 429 rate limit during the model download; rerun only the failed jobs
Character run 50726261713 (Ministral 8B) had one shard fail: a 429 rate limit while downloading the GGUF, not a model error. gh api -X POST repos/nubi305/amika-watch/actions/runs/<id>/rerun-failed-jobs (unverified) re-ran it.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L467 tool","7eb367e1:L472 agent","7eb367e1:L485 agent"],"by":["claude-code"]} -->

## F-mind-20602 mind-up: Gemma 4 12B passes the tune and crisis sets on the phone's engine (Linux runners); first token is 6.2x gemma3's
Runs on claude/v15-mind-up at 81cb9db, character.yml set=tune and set=crisis, brains=swift, seeds 1 and 2, phone's MindLlamaEngine on Linux runners, judge qwen2.5:7b. Tune ALL s1/s2: gemma-4-12B QAT Q4_0 0.721 / 0.708 (run 50741832845) vs gemma3:4b Q4_K_M 0.681 / 0.675 (run 50726254431). Crisis ALL s1/s2: 12B 0.638 / 0.545 (run 50747443377) vs gemma3 0.517 / 0.364 (run 50747430627). Per-case crisis check: no case worse; help named in 20 of 22 replies vs 16 of 22. First token median 22405 ms vs 3630 ms. Not measured on iPhone: first sound, peak memory under iOS limits, battery, heat.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L706 tool","7eb367e1:L797 agent","7eb367e1:L810 tool","7eb367e1:L831 tool","7eb367e1:L836 agent","7eb367e1:L837 tool","7eb367e1:L853 agent"],"by":["claude-code"]} -->

## F-mind-20603 Hugging Face API: `?expand[]=gguf` returns the GGUF's chat_template; /tree/<rev> (unverified) gives file sizes and sha25
https://huggingface.co/api/models/<repo>?expand[]=gguf (unverified) returns the GGUF's `chat_template` and `bos_token`/`eos_token`. https://huggingface.co/api/models/<repo>/tree/<rev> (unverified) lists each file's size and lfs oid, which is its sha256. The resolve/<rev>/<file>@<sha256> (unverified) URL is what the manifest pins.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L189 agent","7eb367e1:L208 agent","7eb367e1:L212 tool"],"by":["claude-code"]} -->

## F-ship-20600 Pinning a new mind in PhoneModels/phone_models.json breaks test_check_ipa's size check
After `mind_new` was pinned, `.github/scripts/test_check_ipa.py:370` failed: `assert bars["mind"] == sum(f["size"] for f in mind["files"])` gave `9465637152 == 2489757856`. The gate's scripts pytest step exited 1 (gate3). The size report counts the new mind's bytes into the bar, but the test's expectation counts only the current mind. Fix pending.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1101 tool","7eb367e1:L1110 tool","7eb367e1:L1114 agent"],"by":["claude-code"]} -->

## F-mind-20604 Gemma 4 12B bars, Qwen3-4B fails follow-up; memory peaks per mind (Linux)
character.yml brains=swift seeds 1,2 on 81cb9db, Linux runners. Held-out: gemma3 50753085700 0.685/0.676; Gemma 4 12B QAT Q4_0 50753103524 0.741/0.729 (+0.056/+0.053). Follow-up: gemma3 8/8 and 7/8; 12B 50753137643 8/8 and 8/8, 0 early, 0 again (reply_s_max 519-551 s on runner CPU); Qwen3-4B Q4_K_M no-think 50761507458 7/8 and 5/8 with 2 raised again after answered: fails the follow-up bar, so it is out as one model for chat and hands. Peak RSS on Linux CPU, llama-server b13004 ctx 4096 ub 512 one seq no repack, ~2430-token turn (tools/mind/peak_memory.sh): gemma3 2,926,223,360 B; Qwen3-4B 3,265,748,992 B; 12B 7,816,986,624 B (prompt 8.8 tok/s, reply 1.73 tok/s, 4 threads). 12B + Qwen3-4B ~11.1 GB: no fit on a 12 GB phone. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-20602 Each mind's memory bar is its own measured peak, by GGUF sha256
Decision: MindMemory.needed(forMindSHA256:) (unverified) gives the current Gemma 3 4B its bar of 3,012,100,096 B (the Mac runner figure, unchanged) and the Gemma 4 12B QAT Q4_0 (sha 93567e57… (unverified)) 7,816,986,624 B, its Linux peak RSS at the phone engine's shape. A file with no measured figure falls back to `needed`.
Why: the 12B peaks at about 7.8 GB on Linux, so the Gemma 3 bar would under-warn it.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1489 agent","7eb367e1:L1490 tool","7eb367e1:L1523 agent","7eb367e1:L1533 agent","7eb367e1:L1475 tool"],"by":["claude-code"]} -->

## D-20603 The IPA size report counts only the default mind
Decision: `check_ipa.setup_bars` and QUICKSTART's space numbers count only the default mind (id `mind`); `mind_new` is left out.
Why: `mind_new` is downloaded only by someone who picks it in Settings, so it does not belong in the default install's numbers.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1163 agent","7eb367e1:L1175 agent"],"by":["claude-code"]} -->

## D-20604 Qwen3-4B's held-out run cancelled after it failed follow-up
Decision: cancel held-out run 50761556766 (Qwen3-4B Q4_K_M, no-think). The held-out set stays sealed for candidates still in.
Why: 'Qwen3-4B already fails a bar, so I'm cancelling its held-out run. The held-out set is sealed and shouldn't be spent on a candidate that's out.'

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1640 agent","7eb367e1:L1641 agent"],"by":["claude-code"]} -->

## F-build-20600 llama.cpp b13004 llama-server builds on this Linux box from source
git clone --depth 1 --branch b13004 https://github.com/ggml-org/llama.cpp (unverified), then `cmake -B build -DCMAKE_BUILD_TYPE=Release -DLLAMA_CURL=OFF -DGGML_NATIVE=ON`, then `cmake --build build -j 3 --target llama-server` produced build/bin/llama-server (`[100%] Built target llama-server`). This worked where installing llama-cpp-python through pip was refused (F-tools-1909).

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1318 agent","7eb367e1:L1386 tool"],"by":["claude-code"]} -->

## F-mind-20605 Peak RSS per mind on Linux, llama-server b13004 at the phone engine's shape
`tools/mind/peak_memory.sh MODEL.gguf TAG` (needs LLAMA_SERVER) runs ctx 4096, batch and ubatch 512, one sequence, 4 threads, no repack, server cache off, and one ~2,430-token chat turn. VmRSS after the turn: gemma3 Q4_K_M 2,926,223,360 B (prompt 74 tok/s, reply 5.8 tok/s); Qwen3-4B Q4_K_M 3,265,748,992 B (59 tok/s, 4.0 tok/s); Gemma 4 12B QAT Q4_0 7,816,986,624 B (8.8 tok/s, 1.7 tok/s). 12B plus Qwen3-4B is about 11.1 GB. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1474 agent","7eb367e1:L1475 tool","7eb367e1:L1587 agent"],"by":["claude-code"]} -->

## F-mind-20606 Qwen3-4B's GGUF chat template matches qwen35's render on the turns
Qwen3-4B Q4_K_M's embedded template renders the same as `qwen35.jinja` on all 50 turn rows, and on 5 of 6 edge cases. The one that differs keeps untrimmed system and user text (qwen35 trims it).

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1282 agent","7eb367e1:L1283 tool"],"by":["claude-code"]} -->

## F-tools-20600 A check_all gate and a 12B llama-server together got a process OOM-killed
Running check_all.sh while the 12B bench's llama-server was running: 'the kernel killed at least one process for lack of memory', and the bench failed with `http.client.RemoteDisconnected: Remote end closed connection without response`. Run them one after the other on this 15 GB box.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1431 tool","7eb367e1:L1437 agent"],"by":["claude-code"]} -->

## F-mind-20607 Gemma 4 12B on her-skills' multi-step dev beats Qwen3-4B
her-skills bench multi-step dev (cases_multistep.jsonl, 60 tasks + 20 talk), run_plan.py request v3 no-think, Linux CPU, llama-server b13004 no repack, swa-full, cache-ram 0: 12B model alone 45/60 all right, talk 0/20, order 12/14; multi_model 42/60, talk 3/20. Qwen3-4B (her-skills' file): 42/60 talk 1/20; 39/60 talk 4/20. Bench dev (439) and held-out not run. Without swa-full a Gemma 4 SWA model re-reads the planner prompt each call (25 cases unfinished in 105 min); with repack llama-server holds 13.9 GB at ctx 8192 x2. Run file docs/mind_up_runs/plan_gemma4-12b_cases_multistep.json.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ci-20601 character.yml week and memory-long runs for the 12B hit the job limits; the week splice plant fails on the Swift brain
Run 50753213348 (memory-long, learn on, Gemma 4 12B, Swift brain): the job started 08:41 and ended `##[error]The operation was canceled.` at 10:11 UTC, i.e. at the 90-minute limit (memory timeout-minutes 90). Run 50753173782 (week, 12B): the healthy 'none' and 'memory-off' plants finished, but the 'splice' plant failed with `ValueError: the splice plant runs on the python brains only (python, python-pipe)`. The same splice failure hit gemma3's week run 50753155004 on the Swift brain, so the splice plant cannot run on the swift brain at all. The week job's 75-minute limit is the other limit that ran out.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1720 tool","7eb367e1:L1725 tool","7eb367e1:L1744 tool","7eb367e1:L1749 agent","7eb367e1:L1737 tool"],"by":["claude-code"]} -->

## F-mind-20608 Gemma 4 12B on this 16 GB Linux box: memory peaks and the llama-server flags that fit
Gemma 4 12B (gemma-4-12b-it-qat-q4_0.gguf) with llama-server's default repack held 13.9 GB RSS at -c 8192 -np 2 (unverified) (VmHWM 13946504 kB) and the container's kernel killed a process for lack of memory. With `LLAMA_ARG_REPACK=false LLAMA_ARG_CACHE_RAM=0` the peak was 9.05 GB, then 9.87 GB. Without `LLAMA_ARG_SWA_FULL=true` each call re-read the planner prompt and 25 of 80 multi-step cases did not finish in 105 min. With `LLAMA_ARG_SWA_FULL=true` the 80-case run finished in 3326 s with peak RSS 9652.4 MB.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1821 tool","7eb367e1:L1846 tool","7eb367e1:L1863 tool","7eb367e1:L2005 tool","7eb367e1:L2049 tool"],"by":["claude-code"]} -->

## F-tools-20601 Chained sleeps of 200 to 1700 s ran in the mind-up session; the chained-sleep block did not apply here
In this session sleep 200; tail -c 300 <file> (unverified) (L1819), sleep 580; tail -c 200 <file> (unverified) (L1953), sleep 590; tail -c 200 <file> (unverified) (L1958) and sleep 595; tail -c 200 <file> (unverified) (L1979) all returned normal output. A sleep 1700; tail -c 300 <file> (unverified) ran as a background Bash task (L1867). The chained-sleep notes (F-tools-2504 and related) say chained sleeps are blocked; this session did not see that block for these sleeps.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1819 agent","7eb367e1:L1953 agent","7eb367e1:L1958 agent","7eb367e1:L1979 agent","7eb367e1:L1867 agent"],"by":["claude-code"]} -->

## D-20605 TestFlight upload checks the signed app's memory entitlement and reports, without failing
Decision: every TestFlight upload runs `.github/scripts/memory_entitlement.py` on the signed archive's entitlements (after the archive, before the upload). It writes to the job summary whether `increased-memory-limit` survived signing. If it did not, the summary lists the account holder's clicks, and the build still uploads.
Why: CI cannot turn on the Increased Memory Limit capability through the App Store Connect API key (Apple's printed CapabilityType list has no entry for it), and a key the provisioning profile does not allow is dropped at signing.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2203 tool","7eb367e1:L2206 agent","7eb367e1:L2222 agent","7eb367e1:L2232 tool","7eb367e1:L2239 tool","7eb367e1:L2495 agent"],"by":["claude-code"]} -->

## D-20606 Memory guard: a new mind loads only when its measured peak is free; otherwise she stays on her current mind
Decision: before a mind is made from its file, the app reads os_proc_available_memory(). The new mind loads only when the free memory covers its measured peak (`MindMemory.needed(forMindSHA256:)`; the 12B is 7.82 GB). Otherwise it is not loaded, she stays on her current mind, and Settings says why. Her current mind is never held back this way. With no reading (simulator) loading works as before.
Why: the lead's step 3 for mind-up: "before loading the 12B, read os_proc_available_memory(). If it's short, don't load it, say so, and stay on the current mind."

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2162 tool","7eb367e1:L2265 agent","7eb367e1:L2280 agent","7eb367e1:L2281 tool","7eb367e1:L2286 agent","7eb367e1:L2495 agent"],"by":["claude-code"]} -->

## D-20607 One speed check, built on checkup's probes; mind-up does not copy it
Decision: the one-tap speed check in Settings (first token, tokens per second, peak memory) uses checkup's implementation, `CheckupProbes.mindLoad` and `mindTurn`. Mind-up does not write a second copy. The numbers also go in checkup's report.
Why: the lead asked for one implementation. Checkup's branch already measures first token, tokens per second and peak memory on a sealed, made-up turn, and it said it would not change its finished branch on a peer's request.
Rejected: a second speed check on mind-up's branch.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2295 tool","7eb367e1:L2306 tool","7eb367e1:L2313 tool","7eb367e1:L2328 agent","7eb367e1:L2329 tool","7eb367e1:L2495 agent"],"by":["claude-code"]} -->

## D-20608 Proposed: keep the 120 s first-token bound for the 12B; gate the 12B on checkup's measured cold first token
Proposed to the lead, not yet ruled: do not loosen MindBound.onDevice's 120 s first-token limit for the 12B. Instead, use checkup's measured cold first token on the person's iPhone. If it is over 60 s, Settings says the new mind is too slow there and offers the current one. The 30 s limit between tokens suits the 12B (about one token every 0.6 s on Linux CPU).
Why: on Linux CPU a cold 2,400-token prompt takes about 4.6 min, and with her prompt cached the eval median is 22.4 s. Neither is an iPhone number, so no bound is changed on that basis.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2250 tool","7eb367e1:L2287 tool","7eb367e1:L2495 agent"],"by":["claude-code"]} -->

## F-mind-20609 Gemma 4 12B vs gemma3:4b on Linux CPU: memory and speed (not measured on iPhone)
Linux CPU, llama-server at the phone engine's shape: Gemma 4 12B peak RSS 7.82 GB, prompt 8.8 tok/s, reply 1.73 tok/s. gemma3:4b peak RSS 2.93 GB, 74.3 and 5.84 (same two speeds). A cold 2,400-token prompt on the 12B takes about 4.6 min; with her prompt already cached the eval median is 22.4 s. The numbers are in docs/MIND_UP.md on claude/v15-mind-up. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2328 agent","7eb367e1:L2495 agent"],"by":["claude-code"]} -->

## F-ship-20601 App Store Connect API cannot enable Increased Memory Limit; the App ID needs a portal click
Tried: read Apple's App Store Connect API CapabilityType list (curl of developer.apple.com's capabilitytype.json and a filter for upper-case names). Result: the printed types run from IN_APP_PURCHASE to APPLE_ID_AUTH (APP_GROUPS, HEALTHKIT absent from that print) with no Increased Memory Limit type. Worked instead: the account holder ticks Increased Memory Limit on the App ID in the developer portal (docs/TESTFLIGHT_DAY.md step 3), and the upload job checks the result after signing.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2202 agent","7eb367e1:L2203 tool","7eb367e1:L2206 agent","7eb367e1:L2176 agent","7eb367e1:L2185 tool"],"by":["claude-code"]} -->

## D-20609 The TestFlight memory-entitlement check never blocks an upload
Decision: the memory-entitlement step in testflight.yml ends in `|| true` and never runs in strict mode. If the signed app's entitlements can't be read, memory_entitlement.py prints 'memory entitlement: not checked' and exits 0. Uploads go ahead either way.
Why: uploads already sign and go up with `com.apple.developer.kernel.increased-memory-limit` in the app since f38cf59 (2026-12-17); run 50809848222 archived, exported and uploaded (`Upload succeeded`, `** EXPORT SUCCEEDED **`). The lead asked whether a missing tick would fail the upload.
Rejected: gating the entitlement on a repo variable or leaving it out when the profile lacks it (the lead's options); not needed given the upload evidence.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2548 tool","7eb367e1:L2557 tool","7eb367e1:L2569 tool","7eb367e1:L2586 tool","7eb367e1:L2701 agent"],"by":["claude-code"]} -->

## F-ci-20602 Gate script is at .github/scripts/check_all.sh; a wrong path prints GATE EXIT 0
The gate is `.github/scripts/check_all.sh`. A wrapper that ran bash $(ls check_all.sh scripts/check_all.sh) (unverified) found no file, ran nothing, and still wrote `GATE EXIT 0` to the log. Find the script with `find . -name check_all.sh` and check the log has `ALL PASSED` before trusting the exit line.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2633 agent","7eb367e1:L2639 tool","7eb367e1:L2645 agent","7eb367e1:L2647 tool"],"by":["claude-code"]} -->

## F-ship-20602 memory_entitlement.py crashed on a missing plist
python3 .github/scripts/memory_entitlement.py <missing file> (unverified) raised FileNotFoundError from Path.read_bytes() with a traceback. Fixed by catching OSError and printing 'memory entitlement: not checked'; exit 0 unless --strict. Test: `python3 -m pytest -q .github/scripts/test_memory_entitlement.py` (7 passed).

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2594 agent","7eb367e1:L2595 tool","7eb367e1:L2605 agent","7eb367e1:L2612 agent"],"by":["claude-code"]} -->

## D-20610 mind-up memory guard runs before every load of the 12B file
Decision: `MindGovernor`'s `loadCheck` (wired from PhoneMind.swift) asks `MindLoadGuard` before every load of the model file: the first reply, each reload after the 300 s idle unload or a memory warning, and a GPU/CPU reload. It reads memory only after the old model is released. A refused load never reaches llama.cpp, so it sets no crash marker.
Why: review-63 MUST 2: the check ran only when the mind object was made, so a reload after an idle unload was unguarded.
Rejected: checking once at mind-object creation (the old place).

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L2809 agent","7eb367e1:L2857 agent","7eb367e1:L2952 agent","7eb367e1:L3165 agent"],"by":["claude-code"]} -->
