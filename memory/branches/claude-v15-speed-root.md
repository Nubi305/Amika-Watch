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
