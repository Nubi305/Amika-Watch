---
title: Mac
type: findings
---
# Mac

## F-mac-01 The user's Mac: Intel 2019 MacBook Pro, no Tahoe, Xcode 26.3 at most
User, 2026-12-02 (About This Mac): 15-inch 2019 MacBook Pro, Intel Core i7 6-core 2.6 GHz, 16 GB, Radeon Pro 555X 4 GB + Intel UHD 630, macOS Sequoia 15.4. Apple's Tahoe list omits the 15-inch 2019 model; Xcode 26.4+ needs Tahoe 26.2; Xcode 26.3 runs on Sequoia 15.6+ with iOS/watchOS/macOS 26.2 SDKs (Apple's Xcode requirements table, via search). Ollama docs: x86 Macs CPU only. PyTorch: last macOS x86_64 wheels 2.2.2 (PyPI, checked 2026-12-02). onnxruntime: 1.23.2 has a macOS 13+ build (PyPI, checked 2026-12-02); amika-brain's Intel set uses it. Whether Xcode 26.3 installs on devices running 26.4+ or 27: not measured. Led to D-61.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","claude-code"]} -->

## F-mac-05 Fresh install on an Intel Mac: her first three Talks time out at 20 s (persona prefill, no re-warm)
Run 46991146148 (macos-15-intel, 4 cores, setup-mac.sh for real, Ollama installed after her brain, as the docs order it): three POST /talk each 503 openamika_timeout after 20.0 s, brain_ms about 19990, no sound. Her brain logged 'model not loaded yet: Ollama is not answering' at start and never warmed later. The first reply pays her persona's prefill (105.9 s in run 46958678644). Fix in amika-brain (f706844, 1ed5f57, ecf0b95): Talks during the warm-up are answered at once with the waking-up line, and /api/evo/health gives mind_state. Not measured on the user's 6-core Mac. The Intel runner's first-evening results are in F-mac-10 and F-mac-12.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","claude-code","person"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","claude-code","person"]} -->

## F-mac-06 Intel runner numbers for amika-brain (run 46958678644, 5ebc293)
Runner: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. Not the user's Mac.
gemma3:4b: load 16.6 s; first turn 112.4 s (1819 prompt tokens, 1.4 tokens/s); later turns 7.7 to 11.6 s; one reply missed the format. Talk turns with speech run past the Bridge's 10 s limit.
qwen3:4b wrote its reasoning as the reply on every turn (cause not found). qwen3:8b: first turn 191.2 s, later turns 32 to 40 s.
Voice and ears: see the Intel decisions. Source: the run's log and the measure JSON.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L1215 agent","984b05f9:L1222 tool","984b05f9:L1335 tool","984b05f9:L1385 agent"]} -->

## F-intel-keep-alive-01 Bridge Ollama calls on her model can undo keep_alive -1 (D-71)
From reading the code, not measured on a Mac. On Intel, setup-mac.sh sets the Bridge's OLLAMA_MODEL to her model. Before D-72 the Bridge's bridge/triage_llm.py and journal.py sent no keep_alive and no num_ctx, and crisis.py sent keep_alive 30m. Per Ollama's documentation each request sets the loaded model's expiry (the server default is 5 minutes or OLLAMA_KEEP_ALIVE). A num_ctx different from hers (4096) reloads the model and loses her read persona. Ollama also reloads a loaded model when a request's runner options differ ('runner options changed', server/sched.go, reloadReason); num_thread and num_ctx are among them, so every call to her model must send her values. Done: her brain side at 6d2419c; the Bridge side at 84762c0 (D-72): on b-lite (MAC_TIER) every call to her model sends -1 and num_ctx 4096. Mac-setup was asked to set OLLAMA_KEEP_ALIVE=-1 and OLLAMA_CONTEXT_LENGTH=4096 on the Intel Ollama server and MAC_TIER=b-lite in the Bridge .env (L2812). Measured on the Intel runner (run 47012242010, num_thread 4 on both sides): no model reload during the slot check (Talks, mail sorting, journal); one slot (OLLAMA_NUM_PARALLEL=1) is kept for B-lite.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2596 agent","984b05f9:L2668 agent","984b05f9:L2812 agent","984b05f9:L2821 agent"],"by":["agent","claude-code","person"]} -->

## F-intel-keep-alive-02 Linux test runners count as Intel, so tests that expected "30m" failed
Linux test runners report chip x86_64, so the Intel tier's keep_alive -1 applies there. The check in tests/test_main.py asserted `"keep_alive 30m" in items["model"]["detail"]` and failed with detail 'qwen3:8b is pulled (num_ctx 4096, keep_alive -1)'. Fixed by comparing with the test machine's tier keep_alive instead (6d2419c). Later (8b26da9) the same test compares wire_keep_alive(tier keep_alive), the value Ollama accepts (see the JSON-number decision).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2468 tool","984b05f9:L2477 agent","984b05f9:L2481 agent"],"by":["claude-code","person"]} -->

## F-intel-keep-alive-03 Ollama's pinned llama.cpp keeps a prompt cache and picks slots by prompt similarity (read from so
Read from Ollama source at commit 0f111826dd6d09d6c69d2e8f937a48b567bd5d1d (2026-12-02): the llama-server launch sets -np from OLLAMA_NUM_PARALLEL (0 selects the backend default). Pinned llama.cpp is b12910 (commit 6d0716cff4966cb587c758b1c1baec13ee950fcd): its prompt cache is on by default (cache_ram_mib 8192), slot_prompt_similarity is 0.1, and a request takes a slot whose prompt is at least 10% similar; otherwise the free slots are sorted empty first, then least recently used. Measured on the Intel runner with Ollama 0.40.19 (run 47012242010, amika-brain/tools/slot_check.py): a Bridge call does take her slot, but her conversation is restored from the prompt cache in about 60 ms and her persona was not read again. The cache held 1.1 GB after five calls; growth over a whole evening is not measured.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2617 tool","984b05f9:L2623 tool","984b05f9:L2637 tool","984b05f9:L2641 tool","984b05f9:L2643 tool","984b05f9:L2645 tool","984b05f9:L2648 tool","984b05f9:L2653 agent"],"by":["claude-code","person"]} -->

## F-mac-09 Ollama 0.40 counts cached prompt tokens in its prompt count
Ollama 0.40 runs llama-server (llm/llama_server.go). Its promptEvalCount is cache_n + prompt_n (PromptEvalCount in the code), so a turn's prompt count includes tokens that were already cached. The per-turn tokens re-read were therefore not measured by the earlier numbers. amika_brain/measure.py and tools/slot_check.py now report the read seconds and estimate re-read tokens from the cold rate, and say so.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2847 tool","984b05f9:L2851 tool","984b05f9:L2861 agent","984b05f9:L3062 agent"],"by":["claude-code"]} -->

## F-mac-10 Intel runner run 46999575919 (on 1ed5f57): persona read, threads, first evening
Run 46999575919 (green, 00:00 to 00:40Z) on macos-15-intel, i7-8700B, 4 logical CPUs (4 physical), 14 GB, Ollama 0.40.19. gemma3:4b: load 51.8 s; persona read cold 140.9 s at Ollama's default threads (1748 tokens, 12 tokens/s, 80.4 ms per persona token); with 4 threads 60.1 s (34.3 ms per token), first word 6.8 s vs 8.7 s; 6 threads did not finish within 900 s. First evening: three Talks sent while she warmed were answered at once; her three replies after she was ready took 8.6, 7.0 and 12.5 s. Not the user's Mac. Table in amika-brain/README.md under Measured.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2844 tool","984b05f9:L2839 agent","984b05f9:L2947 agent","984b05f9:L3062 agent"],"by":["claude-code"]} -->

## F-mac-12 Intel runner run 47012242010 on 3ababe6: her first evening is ready in 172.5 s; whole replies 7.6 to 10.1 s
Run 47012242010 (3ababe6; keep_alive -1 sent as a number; num_thread 4, the physical cores; Ollama 0.40.19; macos-15-intel): every step passed. Her brain was ready 172.5 s after it started. Warm-up 158.5 s: load 92.8 s, persona read 65.4 s for 1748 tokens (37.4 ms per token). Talks during the warm-up got 'warming' at once (0.01 s or less). Whole replies after ready: 7.57, 9.16 and 10.05 s, inside the 20 s Intel timeout but the last one is over the Bridge's 10 s limit. Not measured: a Talk sent during mail sorting (about 20 s, holds her one slot), and RAM over a whole evening. Numbers: amika-brain/README.md Measured and docs/OPENAMIKA_ON_MAC.md.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1813 agent","e2f266b5:L1820 agent"],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3416 agent","984b05f9:L3417 tool","984b05f9:L3423 agent","984b05f9:L3457 agent"],"by":["claude-code","person"]} -->

## F-setup-mac-01 Intel run 47023882878 (7f1557a): launchctl setenv reaches a launchd-started Ollama; brain ready 109 s after setup; three
macos-15-intel, workflow_dispatch on claude/v15-mac-setup-c. launchctl getenv after setup-mac.sh: OLLAMA_KEEP_ALIVE -1, OLLAMA_CONTEXT_LENGTH 4096, OLLAMA_NUM_PARALLEL 1. Ollama started by brew services (launchd) logged server config OLLAMA_CONTEXT_LENGTH:4096 OLLAMA_KEEP_ALIVE:2562047h47m16.854775807s OLLAMA_NUM_PARALLEL:1; setup's 'Ollama setup' line read ok. /api/ps: gemma3:4b expires_at 2319, context_length 4096. setup-mac.sh's health line then said 'warming reading her persona, 93 s so far'; no restart was needed (no 'started again' line). Ready 109 s after setup finished; persona_read seconds 203.9 (load 104.2, read 99.3, 1748 tokens, 56.8 ms/token). Talks with TALK_TIMEOUT_S=20: 17.9 s, 15.6 s, 16.4 s, all HTTP 200, fallback False, sound 3.4/4.5/3.4 s. Not measured: the Ollama Mac app (only brew services), the user's Mac. The Talks sit 2 to 4 s under the 20 s limit on this 4-core runner.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

## F-mac-15 Talk first measured on the Intel runner (run 47021183940)
Run 47021183940 at 8ae0365 (macos-15-intel, i7-8700B, gemma3:4b, OLLAMA_NUM_PARALLEL=1, 4 threads; all steps passed). Scene: a Talk is sent 2 s into one of the Bridge's mail-sorting calls. The Talk goes to Ollama directly, not through the Bridge's /talk; the gate is told the Talk started, as its middleware does for /talk. Talk first off: her first word 9.52 s, whole reply 11.45 s, mail sorting done 13.45 s, not cancelled. Talk first on: first word 3.73 s, whole reply 5.13 s, mail sorting done 14.78 s; mail sorting cancelled, then asked again and answered. Ollama logged `stop: cancel task` and gave the slot to the Talk. One run each, so indicative. Not the user's Mac. The agent also reported her first evening ready at 62.9 s in this run, against 172.5 s in run 47012242010; cause not known. Tables: amika-brain/README.md Measured, docs/OPENAMIKA_ON_MAC.md.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L3677 tool","984b05f9:L3681 tool","984b05f9:L3683 agent","984b05f9:L3719 agent"]} -->

## F-mac-16 A slow GET /api/ps on a busy Mac made the brain send the persona read again
Tried: on a busy Mac a GET /api/ps answered later than the brain's 5 s check. That marked her not ready, so keep_warm sent her persona read again (art-proof run 47033987450 showed a 1748-token read; the agent's reading of the code, not measured on a Mac).
Worked: commit 81fe0d3 in amika-brain/amika_brain/ollama.py: OllamaSlow no longer marks her not ready, and a second warm-up is refused while one is running. Tested with the ps_s delay in tests/conftest.py (amika-brain/).

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L3884 agent","984b05f9:L3837 agent","984b05f9:L3838 agent"],"by":["claude-code"]} -->

## F-mac-17 A Talk cancels her idle learn call; the 171 s drop on the Apple Silicon runner did not reproduce on Intel
Art-proof run 47033987450 (Apple Silicon runner, no Metal, iPhone simulator booting, 7 GiB memory, Ollama stopped answering once): a learn call was dropped after 171 s; the next Talk read about 1870 prompt tokens again (85 s), while a later Talk with the cache whole read 1922 tokens in 7.8 s. Which call it was is not confirmed. Reading the code: a Talk cancels learn by design (`_drop_unprotected` stops learning, sets the stop event and cancels the task), so the drop is likely that. The mac-brain session reads it the same way (not a fault), and its Intel runs could not reproduce a cache loss: her conversation came back from the cache in 16 to 61 ms after a call in between. Not reproduced on the Intel runner: 52 to 61 ms after a Bridge call (run 47012242010), 16 to 35 ms after a cancelled call (run 47021183940). Their decision: learn stays on for the 8 GB Apple Silicon tier until a log shows the cache was dropped. Open: art-proof was asked for Ollama's debug log next run; if the cache was dropped without a restart, idle fact-finding goes off for 8 GB Macs. Not measured on an 8 GB Mac with Metal.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3761 agent","984b05f9:L3772 agent","984b05f9:L3778 agent"],"by":["claude-code","person"]} -->

## F-mac-18 Apple Silicon first reply 60.8 s: the lead's report, not measured here
Reported by the lead's session in a cross-session message (2026-12-03), not measured here: a macos-15 (Apple Silicon) runner with setup-mac.sh for real and gemma3:4b was ready after 117 s, and the first /talk/stream reply's first words came at 60.8 s (whole 71.9 s). The Intel runner's replies were 7.6 to 10.1 s after ready (F-mac-12). Two suspects, not checked: (1) a model reload: the agent's reading is that on Apple Silicon the Bridge's calls to her model send no num_ctx, num_thread or keep_alive, so a call with different runner options reloads her model (F-mac-08) and her persona is read again (about 60 s); (2) her warm-up prompt differs from the stream path's, so the first reply reads more from scratch. The brain's timing lines from the next art-proof run will settle it.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3657 agent","984b05f9:L3660 agent","984b05f9:L3662 agent"],"by":["claude-code"]} -->

## F-mac-19 Mac UI audits: the failing element is the Touch Bar (type 81), not the menu bar
Runs 47049006218 (97a2bb9) and 47051041042 (dbb0d99) fail the Home, desk and dark-mode audits on 'Element has no description' for an element with label '', id '', type 81, frame (80.0, 0.0, 685.0, 30.0). In XCUIElement.ElementType, 81 is touchBar and the menu bar is 55. The agent first reported it as the menu bar, and the menu-bar skip the lead approved did not fire. The Touch Bar is the bar the runner simulates; its 'Emoji & Symbols' item (type 14, popUpButton) appears because Home's text field has focus when the window opens. Check element types against XCUIElement.ElementType before naming an element in a report.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["claude-code"]} -->

## F-mac-21 keep_warm lost a Talk's nudge as its wait ran out (fixed in 070d532b)
Symptom: Intel run 47050625025 (on b5abfde) failed amika-brain's tests on macOS x86_64 at test_where_a_warm_up_is_slow_a_model_unloaded_after_keep_alive_waits_for_the_next_talk (assert False: after mind.nudge.set(), she never became ready within 5 s). Cause: keep_warm cleared the nudge at the top of each loop pass, so a Talk that set it just after the wait timed out was erased, and she stayed cold until the next Talk. Fix: the nudge is cleared only where it is read (070d532b). The new test makes that moment happen every time: it fails on the old code and passes on the fix; amika-brain 358 passed, 1 skipped. Not reproduced under CPU load here: 0 of 60 runs failed, so this is a real way to get the CI failure but not proven to be its only cause.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L4323 tool","984b05f9:L4329 agent","984b05f9:L4330 tool","984b05f9:L4342 tool","984b05f9:L4348 tool","984b05f9:L4355 tool","984b05f9:L4359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L3657 agent","984b05f9:L3660 agent","984b05f9:L3662 agent"]} -->

## F-mac-22 Learn call before a Talk: persona first overwrites Ollama's slot; the old body keeps the prompt cache
Run 47055945729 (d896acc, Intel runner, one slot): llama-server's logs showed that after a learn call with the old body, the slot's state was saved to the RAM prompt cache and restored for the next Talk in 5 to 48 ms. With her persona first, the learn call took slot 0 by prompt similarity (LCP f_sim_best above 0.1) and overwrote the conversation, so the next Talk read more of it again.
Run 47062525164 (61db26e, same runner, DEBUG lines): the Talk after a learn call with the old body re-read 212 tokens in 9.91 s after a restore of 127 ms; the Talk after a plain Talk re-read 175 tokens in 10.74 s. So the learn call does not explain the 1 to 2 s gap in slot_check's table. slot_check adds each round's Talks to the history, so the Talk after a learn call had one more exchange (about 37 tokens) to re-read, and the runner's speed varied. Not measured on the user's Mac.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L4425 tool","984b05f9:L4430 agent","984b05f9:L4448 tool","984b05f9:L4486 agent","984b05f9:L4580 tool","984b05f9:L4605 agent"],"by":["claude-code"]} -->

## F-mac-24 every Talk re-reads its history on the Intel runner (145 to 242 tokens)
Run 47062525164 (61db26e, Intel runner, gemma3:4b, 4 threads, one slot), from llama-server's DEBUG lines: each Talk re-read 145 to 242 tokens since the end of her persona, about 7 to 15 s on that runner. Checkpoints are saved at the end of her persona and of each prompt; restores took 22 to 316 ms. Agent's reading, not measured on the user's Mac: gemma3 uses sliding-window attention, so llama-server resumes only from a checkpoint. The next prompt differs from the last one partway through, because the history keeps only his plain words while the time-and-context block goes in front of the newest message. `_history_for` in amika_brain/brain.py already drops the older half at once when the window overflows. Time per token ran 47 to 97 ms in the same run.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L4580 tool","984b05f9:L4586 tool","984b05f9:L4589 tool","984b05f9:L4605 agent"],"by":["claude-code"]} -->

## F-mac-25 Exact-as-sent history is not faster on the Intel runner; stays off
Intel run 47074084807 (8d35235b, gemma3:4b, one slot, window 4 turns, 3 rounds each): plain history first word median 5.44 s, 166-183 tokens read a Talk; exact history 4.80 s, 145-162 tokens, but the Talk after the window drops read 455-462 tokens (11.5-12.1 s vs plain 5.9-7.1 s); over Talks 2-6 in rounds 2-3 exact took 31.4/30.7 s vs plain 26.9/27.9 s. Her persona checkpoint held across drops (resume at 2213/2214). Character held-out run 47074107463: shipped 0.682/0.667, exact-history 0.670/0.637 (noise 0.04); replies after a history 0.661/0.756 vs 0.723/0.708. exact_history stays False; only the measurement ships (slot_check --history-only, tools/llama_log.py, character variant exact-history).
Why: Lead asked to change the brain only if the measurement showed a gain and the character eval no loss

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-mac-26 Dropping unchanged now-block sections does not fit plain history
Finding: with plain history only his newest message carries the now block (the moment, the Bridge's line, what she remembers), so a section dropped as unchanged since the last turn would vanish from the prompt entirely. Seen by reading amika-brain/amika_brain/brain.py and persona.py; not measured.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L5233 agent"],"by":["claude-code"]} -->

## F-mac-27 keep_alive as a string in tools/slot_check.py broke the moment-block step
Intel run 47083959856 (bb7ab01d): the moment-block step printed 'not measured: moment block check failed' and the log shows "No such file or directory: '/Users/runner/work/_temp/slots-now.json'". Cause: tools/slot_check.py sent keep_alive as the string "-1" on /api/generate, which Ollama rejects (the agent's reading; the exact Ollama error text is not in the transcript). Fix: keep_alive -1 as a JSON number (cdf329fe). The FakeOllama in tests/conftest.py now refuses the string on /api/generate too; test_slot_check gave 1 failed, 5 passed without the fix and 6 passed with it.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L5251 tool","984b05f9:L5253 tool","984b05f9:L5256 agent","984b05f9:L5260 tool","984b05f9:L5289 agent"],"by":["claude-code"]} -->

## F-mac-28 Intel runner: the gemma3:4b pull can be cut off, so the run measures nothing
Intel run 47093047196 (attempt 1, on cdf329fe): the gemma3:4b pull from registry.ollama.ai was cut off at 851 MB with `read: connection reset by peer`. The runner then reported gemma3:4b as not pulled, and every measure step said not measured. Fix: re-run the failed job of the same run (attempt 2 measured fine). Not a code fault.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L5313 tool","984b05f9:L5317 tool"],"by":["claude-code"]} -->

## F-mac-29 Stage 2 on GitHub's macos-15 arm64 runner (7 GiB) runs her model on the CPU, no Metal
Run 47033987450 (982d006): the runner's GPU has no Metal. Its logs show "IOServiceMatchingfailed for: AppleM2ScalerParavirtDriver" and torch's "Skipping device Apple Paravirtual device that does not support Metal 2.0". Ollama ran gemma3:4b on the CPU: persona read 105.0 s for 1748 tokens (60.1 ms per token). After the iPhone simulator booted, Ollama stopped answering and her persona read took 370.9 s (212.2 ms per token). A Talk sent during warm-up was answered 'warming' in 0.1 s; she was ready after 122 s. Not measured with Metal; not the user's Mac.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["claude-code"]} -->

## F-mac-30 Intel runner: lean moment block first word not repeated (runs 47093047196 vs 47105380032)
Run 47093047196 (attempt 2) measured the lean block first word median 7.48 s against shipped 10.29 s. Confirming run 47105380032 on dfdc23c5 (18 Talks per block) measured the lean block 10.28 s and now-lean 10.21 s, both 245 tokens read per Talk; now-lean-noday 8.62 s. Same runner, same block: the 2.8 s gap did not show twice. Treat the speed gain as unconfirmed until another run shows it. Not measured on the user's Mac.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L5406 tool","984b05f9:L5409 tool"]} -->

## F-mac-31 First sound on Intel (run 47118876145): first token is ~75% of the wait; closing-quote handover saves 2.7 s
gemma3:4b, 4 threads, base.en, Kokoro ONNX, 18 Talks (tools/first_sound.py). Medians: ears 1.4 s; first token 16.0 s (prompt reading of the ~200 changing tokens: now block, previous turn, his words; 70 ms/token on this slow runner); first token to reply written 6.1 s (replies 8-19 tokens, nearly all one segment); Kokoro first sentence 1.4 s alone, 2.4-3.3 s while the model writes. First sound minus first token: segment (shipped) 7.83, quote 5.12, sentence 7.79 (Kokoro and the model share 4 cores). Watch wait 1.8 s is from code. Proposed next: idle pre-read of history + stable now lines with the clock moved last (estimate ~12 s at 70 ms/token, not yet measured) and release at the closing quote.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-mac-32 Look on the Intel runner: first sound by route and image size (run 47113700359)
Look on the GitHub macos-15-intel runner (gemma3:4b on CPU, three made-up images: shapes, desk objects, a sign; JPEG 70%) at 1024, 768 and 512 px long edge. Describer (Look today; its first sound equals its whole time): 46 to 72 s. Her turn: 65 to 79 s. No clear change with image size. Not measured on the user's Mac.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L5233 agent"],"by":["claude-code","person"]} -->

## F-mac-33 Learn call and recall on the Intel runner with the new memory (run 47148217937, on 8990373)
gemma3:4b, one slot, slot_check --after-learn, 3 rounds: first word after a plain Talk 8.21/14.5/7.34 s, after the learn call (shipped body, no persona) 9.26/8.13/8.14 s, after learn with persona first 9.11/14.29/14.64 s; learn call 13.24/13.95/9.02 s. Before (47062525164): after a plain Talk 9.63-10.84 s, after learn 10.25-12.22 s. memory_check over 423 facts: words only 13.6 ms median, 35.4 ms max; all-minilm 100.6/128.7 ms (load 62 s, embedding the facts 661 s this run; 193/521 ms in 47117477592); nomic-embed-text 187.9/260.2 ms. The runner is noisy (a 6-thread row did not finish in 900 s).

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-mac-34 First word on Intel, where the wait goes (run 47251226029): the Talk after a finished reading ahead still reads ~55 toke
From run 47251226029 (macos-15-intel, i7-8700B 4 vCPU, gemma3:4b num_thread 4, base.en, Kokoro ONNX, pieces of 16; first_sound.py table + llama_log.py), 8 Talks per way. 'before' (reading ahead finished): the Talk read 52-57 tokens after the cache (its clock line, what she remembers, [He says:], his words, the template's turn end) at 44-100 ms per token, first token median 3.45 s; first token to first segment handed over median about 2.3 s (0.8-4.2: the tag and her first quote written, at her closing quote); her voice for the first sentence 1.25 s median while the model writes on; ears 1.27 s median (0.76 typical, one 15.08 s outlier). 'none': the Talk read 192-254 tokens at 30-49 ms per token (6.3-12.1 s): her previous turn again (history keeps his plain words, the cache holds them as sent) plus the whole moment block. So for 'before' the tail read (~3.4 s) and the writing up to her closing quote (~2.3 s) are the biggest pieces; for 'none' the moment block and her last turn (~200 tokens). A one-shot read of 200+ tokens is about 30-40 ms per token; a read of 15-55 tokens 45-100 ms per token.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-35 First word Intel run 47284277246: runner 2-3x slower than 47251226029 and pass 2 slower again; old vs new not comparable
Run 47284277246 (macos-15-intel, first-word job, rounds 4, 8 Talks per way, two passes one after the other; the step timed out at 105 min after 2 of 5 passes). Pass 1 --tail old: persona read 160 ms/token (baseline 47251226029 about 30-40); ears + first sound medians none 39.03, before 26.47, during 36.14 s. Pass 2 --tail new (whole block read ahead, first sentence handed over inside her quote): persona read 103 ms/token but small Talk/reading-ahead reads 300-2400 ms/token (pass 1: 65-180); ears median 4.35 to 8.83 s (pass 1: 2.28 to 3.77; baseline 1.27); ears + first sound none 49.62, before 37.5, during 67.7 s. The runner was overloaded and its speed changed between passes, so new vs old from this run is not measured. Two things learned: (1) Ollama's prompt_eval_count on this runner reported the whole prompt (about 2541) for a Talk that llama-server's log shows read 11-27 tokens, so first_sound's 'tokens read' column was wrong; llama_log.py --first-sound now joins each Talk to its own llama-server task. (2) Her voice for the first sentence while the model writes on took 3.3-6.9 s median vs 1.6-3.0 s alone: the CPU split matters. Fix for the noise: --tail both alternates old and new rounds in one pass, so a slow runner falls on both alike; one pass per dispatch with rounds 4.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-36 First word Intel run 47305470034 (old and new tails in turn, 8 Talks each): new before 8.2 s, none 15.5 s, during 14.62
Run 47305470034 on c861fb8, macos-15-intel, first_sound.py --tail both --rounds 8 (old and new rounds in turn, 8 Talks per tail and way), healthy runner. Ears + first sound medians (spread): old none 16.36 (11.51-42.83), old before 10.09 (6.69-19.7), old during 15.81 (12.34-20.89); new none 15.5 (10.41-23.92), new before 8.2 (4.96-45.63), new during 14.62 (12.96-28.08). Bars: before <= 5.0 misses (8.2), none <= 11.0 misses (15.5), during not above none holds (old and new). llama-server's own reads per Talk (llama_log --first-sound, joined): old before 55 tokens (52-57) 4.36 s at 78 ms/token; new before 23 tokens (21-25) 1.72 s at 82 ms/token; none 244 tokens (207-254) about 10.3-10.8 s at 43-45 ms/token; during 216 tokens (173-235) 8.9-10 s. New before, where the wait goes: ears 1.96, read 1.72, first token to handover 1.94 s (8.5 tokens, 3.2 tokens/s), her voice for the first sentence 2.1 s while the model writes on vs 0.93 s alone. Old before handover 2.92 s (15 tokens, at her closing quote). So the new tail cut the read by 2.6 s and the first-sentence handover cut about 1 s; none and during are dominated by reading about 216-244 tokens (her last turn again and the whole moment block) at about 44 ms/token.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-37 First word Intel run 47305470034 read: now-tail's gain is the read, not the first sentence
Run 47305470034 on c861fb8: llama-server reads per Talk before the handover: old before 55 tokens (4.36 s), new before 23 tokens (1.72 s). Handover after the read: new 1.94 s (8.5 tokens) vs old 2.92 s (15 tokens). The read cut is about 2.6 s; the first-sentence handover cut about 1 s. Her voice for the first sentence while the model writes on: 2.1 s new vs 0.93 s alone.

<!-- librarian {"since":"2026-12-04","evidence":["mcp-2026:L1","mcp-2026:C1 agent"],"by":["agent"]} -->

## F-mac-38 First word Intel run 47312254431 (new tail, 8 Talks per way per pass): threads 3 + voice threads 1 meets both bars (befo
Run 47312254431 on 8771166 (now-tail shipped), macos-15-intel, first_sound.py rounds 4, 8 Talks per way, four passes one after the other. Ears + first sound medians (none / before / during, spread of none and before):
- pass 1 --first clause (threads 4): 12.02 / 7.6 / 10.13 (none 8.84-23.43, before 3.78-23.24); decode 4.8 tokens/s; handover 1.29-1.57 s, no better than the sentence. Persona read 25.8 ms/token.
- pass 2 --threads 3 --voice-threads 1: 10.72 / 4.68 / 9.77 (none 10.26-19.53, before 4.25-10.3, during 8.88-15.82); decode 5.8-7.1 tokens/s (4 threads: 3.4-4.8 in this run and 47305470034); her voice for the first sentence 1.29-1.39 s while the model writes (alone 1.08-1.23); Talk reads 30 ms/token for none (243.5 tokens, 7.37 s), before 23 tokens 1.2 s. Persona read 50.5 ms/token (the warm-up alone, while nothing else ran).
- pass 3 OLLAMA_FLASH_ATTENTION=1: 16.2 / 9.02 / 14.92, reads 46-99 ms/token: worse, dropped.
- pass 4 --lead 6 (he speaks 6 s into the reading ahead): 11.86 / 5.38 / 10.46; during read 147.5 tokens instead of about 197-217.
Only pass 2 meets the brief's bars (before <= 5.0, none <= 11.0, during not above none), one run so far. Passes are sequential, so runner drift between passes is not controlled; the decode speed gain with 3 threads is the largest and most consistent difference.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-39 First word Intel run 47320800498: the thread split did not hold (before 6.91, none 16.19, during 17.12); neither half al
Confirmation run 47320800498 on c9bbe8b (now-tail shipped), macos-15-intel, rounds 4, 8 Talks per way, three passes one after the other; a slower runner than 47312254431 (persona read 42.2 / 54.9 / 43.3 ms/token; none Talk reads 48-56 ms/token against 30-38). Ears + first sound medians (none / before / during; spread none, before, during):
- --threads 3 --voice-threads 1: 16.19 / 6.91 / 17.12 (12.33-39.04, 4.78-48.69, 11.51-21.24); decode 5.1-5.9 tokens/s; voice during 1.8-2.0 s, alone 1.4-1.6.
- --threads 3: 18.52 / 8.13 / 16.63 (12.59-27.13, 4.95-10.55, 11.94-25.54); decode 4.0-4.5.
- --voice-threads 1: 17.35 / 8.32 / 16.74 (15.65-32.32, 6.72-18.63, 16.03-19.73); decode 3.2-3.5.
The split met the brief's bars in 47312254431 (4.68 / 10.72 / 9.77) and missed all three here (during above none too). Per the lead's terms (ship only if it meets both bars again; neither half alone does the work), config.py, bridge/ollama_options.py and onnx_voice.py are unchanged. The split is still the fastest of the three in this run on before and decode speed, but none is dominated by reading about 244 tokens (11.7-13.9 s here), which no thread setting brings under 11 s on a slow runner.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-40 Intel first-word reads come from llama-server's log: Ollama's prompt_eval_count counts the whole prompt, cache included
On the Intel runner Ollama's prompt_eval_count reported the whole prompt, cache included, not only the tokens read again (run 47284277246, too noisy to use). tools/llama_log.py --first-sound takes each Talk's own read from llama-server's log instead.

<!-- librarian {"since":"2026-12-04","evidence":["fc50b39d:L1118 agent"],"by":["claude-code"]} -->

## F-mac-41 First word Intel run 47334186157: reading ahead from when her reply is written makes her voice choppy (18 of 24 Talks) a
Run 47334186157 on f7b1651, macos-15-intel, first_sound.py --ways next --start both --rounds 8 (he answers as soon as her audio ends; her last reply's later sentences made again in her voice while the Watch plays them; start voice (her brain today: after her voice is quiet 1 s) and start written (beside her voice) in turn by round, 24 Talks each; persona read 37.9 ms/token).
- Ears + first sound median (spread): voice 17.14 s (11.97-27.43), written 17.77 s (12.14-46.55); first token 10.46 vs 11.09 s.
- The Talk's own read (llama-server): voice 186 tokens (148-217) 10.36 s at 56 ms/token; written 178 tokens (161-229) 11.03 s at 60.5 ms/token. Reading ahead had 5.31 s (voice) vs 8.77 s (written) before his words, but sharing the CPU with her voice it read little more.
- Her voice: one later sentence took 1.57 s to make (voice) vs 2.69 s (written); gaps where the Watch waits for her next sentence: median total 0.0 vs 0.92 s, worst gap 0.0-1.17 vs 0.0-3.11 s; Talks with a gap over 0.1 s: 6 of 24 vs 18 of 24.
Verdict: choppy voice is a fail (the lead's rule) and the first word is no sooner, so brain.py's reading-ahead start is unchanged. Even today's start leaves a gap in 6 of 24 Talks (up to 1.17 s): her voice alone is sometimes slower than her audio on this runner.

<!-- librarian {"since":"2026-12-04","evidence":[],"by":["agent"]} -->

## F-mac-42 Desktop Mac app passed 18 of 18 Mac UI tests in run 47052876123
Run 47052876123 on the claude/v15-desktop-c branch passed 18 of 18 Mac UI tests. The code is merged; only the notes commit f6978657 is not. Not measured on the user's Mac.

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-mac-43 setup-mac.sh writes no Ollama launchd plist; niceness cannot be set there as the lead's answer assumed
setup-mac.sh does not start Ollama. The Ollama app is launched by macOS launchd. The script only runs `launchctl setenv` for Ollama's settings (OLLAMA_KEEP_ALIVE, OLLAMA_CONTEXT_LENGTH, OLLAMA_NUM_PARALLEL) and installs the login item com.amika.ollama-env. Tried: looking for an Ollama plist in setup-mac.sh (grep for plist, launchctl, Ollama.app) for the lead's 'launchd plist for Ollama' instruction. Found: only agent plists for the Amika services, no Ollama one. So a niceness setting needs a new place (the Ollama app's environment or a renice step), not an edit to an existing plist.

<!-- librarian {"since":"2026-12-05","evidence":["f42112dc:L2641 agent","f42112dc:L2642 tool","f42112dc:L2650 tool","f42112dc:L2671 agent"],"by":["claude-code"]} -->

## F-mac-44 Intel Mac Python wheels: voice and ears packages have no Intel build
Review of claude/v15-mac-brain (5e15021) found the voice and ears requirements cannot install on an Intel Mac: requirements-voice.txt (and testkit/requirements.txt, which it includes) pins torch==2.15.0, which has an arm64-only macOS cp312 wheel (the last x86_64 cp312 torch is 2.2.2), and onnxruntime==1.32.0. An Intel Mac must also get gemma3:4b as its tier, not an 8B model. The branch was sent back to fix these and prove them on the GitHub Intel runner (macos-15-intel).

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L7987 agent","ca86516d:L7995 agent"],"by":["claude-code"]} -->

## F-mac-45 The user's Mac is a 2019 Intel MacBook Pro
The user's Mac is a 2019 Intel MacBook Pro, not Apple Silicon, so the MPS path is never used there. The Mac setup script ran end to end on GitHub's Intel runner macos-15-intel (macOS 15.7): it installed the Bridge as a background service, which answered its health check, chose the light brain for Intel, and reported that the runner's Xcode was too old, printing the steps to get Xcode 26.3. Nothing has run on the user's own Mac yet.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L7925 agent","ca86516d:L8521 agent"],"by":["claude-code"]} -->

## F-mac-46 The user's Mac cannot run macOS Tahoe or the newest Xcode
The user's Mac is a 15-inch 2019 MacBook Pro running macOS 15.4. It cannot run macOS Tahoe, so Xcode 26.3 is the newest Xcode it runs. The agent's check was that Xcode 26.3 needs macOS 15.6 or later; the user is told to update to Sequoia 15.6+ and to download Xcode 26.3 from developer.apple.com (not the App Store).

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L9169 agent","ca86516d:L9207 agent"],"by":["claude-code"]} -->
