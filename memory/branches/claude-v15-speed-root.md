---
title: Notes from branch claude/v15-speed-root
type: branch-notes
branch: claude/v15-speed-root
---
# Notes from branch `claude/v15-speed-root`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-speed-40100 Her turn adds nothing to the engine's write speed on Linux; other work on her cores halves it, and the Macs' 'alone' fig
speed-root, measured 2026-12-23 on a Linux cloud container (4 x86 cores, llama.cpp b13004 CPU, Qwen2.5-0.5B q4_0 the probe's file, her real persona prefix, MindSampling.her, same request and seed), with AmikaCore/PhoneEval `mind-speed`. No Mac number is in this note.
1. Her turn adds nothing to the engine's write speed. Tokens a second, (a) MindLlamaEngine.reply / (b) MindGovernor.reply / (c) her whole turn as PhoneHerMind builds it: 3 cores (taskset) 2 threads 17.2 / 17.8 / 18.5; 1 thread 10.8 / 10.5 / 11.0; 4 cores 3 threads, six runs of (c) against (a): 103, 89, 85, 102, 97, 98 % (median 97.5; the two low runs were not repeatable). Tokens go into an unbounded stream (BrainMindModel.swift:69-75): the engine never waits on a reader, and nothing in the turn runs per token over the whole reply (the whole-reply rescans in BrainScaffold and BrainReply run about once a sentence).
2. What slows her is other work on her cores. 3 cores, 2 threads: with 1 other spinning thread 17.0 (no loss); with 2, 9.6 (halved, all three modes). 1 thread with 2 or 3 spinning threads: 10.6 / 10.4. Threads equal to cores: 4 of 4: engine 34.6, whole turn 19.2 (56%); 3 of 3: 26.2 and 18.8 (72%). MindPolicy's cores less one is what keeps (c) at (a).
3. A persistent ggml thread pool (llama_attach_threadpool, poll 0, 50, 100) changed none of this on Linux (2 threads + 2 spinning: 10.9 / 10.0 / 11.2 against 9.2 without; 4 cores 3 threads: 103% against 97-98%). Not adopted.
4. The "44 to 47 alone" of F-general-27800 is storm_machine.py: the macOS llama-bench at -t 4, the app terminated. The app on a 3-core runner writes on 2 threads, in the simulator's slice, beside its main thread, the XCTest runner (StormRealPathUITests snapshots the accessibility tree every 0.3 s) and the simulator. So the 4x holds a thread-count half and a contention half; these are Linux ratios, and only a Mac probe proves them there: read the stage log's `wrote` line (tokens, the engine's own tokens a second, threads, cores, the longest gap, the caller's time) against storm_machine.py's STORM-MACHINE-APP line.
5. Fault found by reading and fixed: the first loader's thread count stuck until unload (the governor's short circuits compared compute only): the pocket's cores less two (1 of 3) for every phone turn after a Watch turn; a hot load's 2 after it cooled; 4 once hot. Now set in place per reply (llama_set_n_threads). On 3 cores, first loaded with 1 thread: the next turns 10.8 before, 21 after.
Not measured: any Mac, the simulator slice's own speed, an iPhone's CPU or GPU, the engine thread's QoS on iOS.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-speed-40101 speed-root: the full gate exits 0 at eed740d on Linux
check_all.sh at eed740d (claude/v15-speed-root), 2026-12-23, Linux cloud container, Swift 6.2.4: exit 0, 30 steps, ALL PASSED. AmikaCore swift test 5,731 tests in 912 suites with 1 known issue; Bridge pytest 4,479 passed, 24 skipped; amika-brain 6,198 passed; MindLlama on the real engine 44 tests in 5 suites (run apart from the gate). No macOS job was run or asked for: the app files were only parsed.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-40100 Her thread count follows the governor's policy on every reply, set in place
Decision: her engine's thread count follows MindPolicy on each reply, changed in place with llama.cpp's llama_set_n_threads through MindEngine.setThreads (AmikaCore Mind.swift, MindGovernor.swift, MindLlamaEngine.swift; GuardedMindEngine forwards it). Before this, the count fixed by the first load stuck until an unload.
Why: measured on Linux (4 cores, 3 busy): a model first loaded with 1 thread wrote 10.8 tokens/s on the next turn; with the fix it writes 20.9 to 21.6 tokens/s at policy 2.

<!-- librarian {"since":"2026-12-23","evidence":["ca81eade:L503 tool","ca81eade:L511 agent","ca81eade:L513 tool"],"by":["claude-code"]} -->

## D-40101 storm_machine.py's Mac speed also at the app's thread count (STORM-MACHINE-APP)
Decision: .github/scripts/storm_machine.py prints the old STORM-MACHINE line at 4 threads and a new STORM-MACHINE-APP line at the app's own thread count (MindPolicy: 2 on 3 cores). The docstring's 'the app's own thread count (4)' was stale.
Why: the 'alone' figure ran at 4 threads while the app runs 2 on 3 cores, so 'alone' and 'in the app' were not like for like. Not measured on any Mac yet.

<!-- librarian {"since":"2026-12-23","evidence":["ca81eade:L326 agent","ca81eade:L470 agent","ca81eade:L536 agent"],"by":["claude-code"]} -->

## F-speed-40102 A persistent ggml threadpool gave no reliable gain; linking it needs the ggml libraries
Tried: a persistent ggml threadpool (llama_attach_threadpool with poll 0, 50 and 100) in MindLlamaEngine, to see whether it helps under contention. Linking failed with `undefined reference to 'ggml_threadpool_params_default'` and `undefined reference to 'ggml_threadpool_new'` until the build added -Xlinker -lggml-base -Xlinker -lggml-cpu -Xlinker -lggml. Results (Linux, 4 cores, 3 threads): no pool 30.0 then 28.5 tokens/s; poll 50 29.0. Under 2 busy workers on 3 cores the readings were noisy with no consistent gain. The experiment was reverted (git checkout of MindLlamaEngine.swift).

<!-- librarian {"since":"2026-12-23","evidence":["ca81eade:L357 tool","ca81eade:L363 tool","ca81eade:L524 tool","ca81eade:L550 agent"],"by":["claude-code"]} -->

## F-speed-40103 Speed bench model: Qwen2.5-0.5B-Instruct q4_0 from the compile probe, checked by SHA-256
The bench (AmikaCore/PhoneEval mind-speed) uses qwen2.5-0.5b-instruct-q4_0.gguf in AmikaCore/MindLlama/.models, SHA-256 7671c0c304e6ce5a7fc577bcb12aba01e2c155cc2efd29b2213c95b18edaf6ed. It is the same file compile.yml pins for the probe (Qwen/Qwen2.5-0.5B-Instruct-GGUF at revision 9217f5db79a29953eb74d5343926648285ec7e67). On this 4-core Linux container at 3 threads it writes about 25 to 30 tokens/s with no contention. These are not Mac numbers.

<!-- librarian {"since":"2026-12-23","evidence":["ca81eade:L112 tool","ca81eade:L116 agent","ca81eade:L291 agent","ca81eade:L513 tool"],"by":["claude-code"]} -->

## D-40102 When send_message to the lead is refused, the report goes in the commit and the notes
Decision: when send_message to the lead is refused, the speed-root report goes in the commit subjects and bodies, in F-speed-40100, and in the worker's final reply; the lead's questions are answered there.
Why: send_message failed with `elevated_session_untrusted_device` and nothing was sent.

<!-- librarian {"since":"2026-12-23","evidence":["ca81eade:L762 tool","ca81eade:L697 agent","ca81eade:L715 agent"],"by":["claude-code"]} -->

## F-build-40100 Linux-written lock files pin swift-asn1 differently from the core
`AmikaCore/MindLlama/Package.resolved` and `AmikaCore/PhoneEval/Package.resolved`, written by the Linux build and committed at 494e35a, pin swift-asn1 1.8.1. `AmikaCore/Package.resolved` pins 1.7.6. Not reconciled; the lead decides.

<!-- librarian {"since":"2026-12-23","evidence":["ca81eade:L708 agent","ca81eade:L712 tool","ca81eade:L715 agent"],"by":["claude-code"]} -->

## F-speed-40104 prefillMs leaves out the prefix build on a cold turn
On a turn that builds her prefix (`prefixUse` built), the `prefillMs` record field times only the prompt tokens after the prefix (MindLlamaEngine.swift:586-589), so reading the prefix itself is in no field. The lead saw 41 s unnamed on a cold turn. Read in code; not measured on a phone. Being fixed on claude/v15-speed-root: the prefix build and save times go into the turn record and the `prompt-read` line (uncommitted at L803).

<!-- librarian {"since":"2026-12-23","evidence":["ca81eade:L756 agent","ca81eade:L771 agent","ca81eade:L783 agent","ca81eade:L787 tool","ca81eade:L792 agent"],"by":["claude-code"]} -->

## F-speed-40105 speed-root: the 41 unnamed seconds on a cold turn are her prefix read inside the turn; checkup whole-turn rows; report i
On a prefix=built reply prefillMs times only the tokens after her prefix; the prefix's own read, save and read-back were untimed until bc74398 (buildMs, saveMs, restoreMs on the prompt-read line). The product bar's cold turns: 45,510 - 3,733 = 41.8 s for 2,466 tokens = 59 tokens/s, its own cold read speed. Linux (4 cores, Qwen2.5-0.5B, her real prefix): cold with no saved prefix 17.3 s to first word (2,468 tokens at 144 tokens/s), cold restoring 0.54 s, primed and warm 0.22-0.25 s. The checkup gained whole-turn rows (CheckupHerTurn: cold, primed, warm, after 5 s away), bars provisional, PhoneCheckup.swift parsed only. Read in code, not measured: 'Her mind is ready' can only show again in a new process (PhoneSetup.swift keeps it in memory only); Apple's model answering for her carries her 'on iPhone' badge and has a 60 s first-token bound. The burst-of-messages proposal and the return-from-background reading are in docs/reviews/speed-root-report.md; nothing of the burst is built.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-build-40101 Thread.sleep is unavailable inside async code on Swift 6.2 Linux; use Task.sleep
Tried: `Thread.sleep(forTimeInterval: CheckupHerStage.awaySeconds)` in AmikaCore/PhoneEval/Sources/mind-speed/main.swift. Error from `swift build -c release --product mind-speed`: `error: class method 'sleep' is unavailable from asynchronous contexts`. Worked: `try await Task.sleep(nanoseconds: UInt64(CheckupHerStage.awaySeconds * 1_000_000_000))`, then the build completed and `--her-turn 1` ran.

<!-- librarian {"since":"2026-12-23","evidence":["ca81eade:L962 tool","ca81eade:L967 agent"],"by":["claude-code"]} -->

## F-speed-40106 speed-root: the full gate exits 0 at c9dc973 on a clean build; the incremental build died on signal 11
check_all.sh at c9dc973 (claude/v15-speed-root), 2026-12-23, Linux, Swift 6.2.4. First run on the incremental AmikaCore/.build: FAILED, the core's swift test died on signal 11 (null pointer on a new thread) with no failing test, after MindTurnRecord, CheckupResult and the CheckupProbes protocol changed (as F-build-103). After rm -rf AmikaCore/.build: exit 0, ALL PASSED, 30 steps; AmikaCore 5,740 tests in 913 suites with 1 known issue; Bridge 4,479 passed, 24 skipped; amika-brain 6,198 passed. MindLlama on the real engine 46 tests in 5 suites, run apart from the gate. No macOS job run: PhoneCheckup.swift and PhoneMind.swift were parsed, not compiled.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->
