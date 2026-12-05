---
title: Notes from branch claude/v15-phone-mind
type: branch-notes
branch: claude/v15-phone-mind
---
# Notes from branch `claude/v15-phone-mind`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-17800 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17801 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17802 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17803 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17804 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17805 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17806 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17807 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17808 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17809 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17810 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17811 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17812 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17813 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17814 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17815 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17816 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17817 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17818 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17819 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17820 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17821 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17822 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17823 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17824 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-17825 Linux parity job prints logit gaps to its log and fails on swift test failure
Decision: mind.yml's linux job prints each turn's logit gaps and restore time into the job log, and its swift test step runs with `set -o pipefail`.
Why: artifacts can't be downloaded from this session ("The logit gaps are only written to the artifact, which I can't download here"), and the `swift test 2>&1 | tail -40` step hid swift test's exit code.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2030 agent","fa7f166a:L2031 agent","fa7f166a:L2047 agent"]} -->

## D-17826 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-17827 Proxy job runs MindBench chat (reuse off, then on) in place of the speed runs
Decision: the proxy job in .github/workflows/mind.yml runs `MindBench chat` twice on a made-up 14-turn chat, reuse off then reuse on, each process with its own time limit. tools/mind/chat_reuse_report.py prints the per-turn table and the three bars.
Why: T-178's bars need the first token, tokens read and the LCP across turns, including turn 12. Run 47519931896's repack 1 hit its 600 s limit with no output, so the old cold-plus-five-restored speed runs could not show later turns.
Rejected: keeping the speed step alongside it (not stated).

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3843 agent","fa7f166a:L3853 agent","fa7f166a:L3709 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"]} -->

## D-17828 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17829 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17830 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17831 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17832 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-17833 Linux parity job prints logit gaps to its log and fails on swift test failure
Decision: mind.yml's linux job prints each turn's logit gaps and restore time into the job log, and its swift test step runs with `set -o pipefail`.
Why: artifacts can't be downloaded from this session ("The logit gaps are only written to the artifact, which I can't download here"), and the `swift test 2>&1 | tail -40` step hid swift test's exit code.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2030 agent","fa7f166a:L2031 agent","fa7f166a:L2047 agent"]} -->

## D-17834 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-17835 Proxy job runs MindBench chat (reuse off, then on) in place of the speed runs
Decision: the proxy job in .github/workflows/mind.yml runs `MindBench chat` twice on a made-up 14-turn chat, reuse off then reuse on, each process with its own time limit. tools/mind/chat_reuse_report.py prints the per-turn table and the three bars.
Why: T-178's bars need the first token, tokens read and the LCP across turns, including turn 12. Run 47519931896's repack 1 hit its 600 s limit with no output, so the old cold-plus-five-restored speed runs could not show later turns.
Rejected: keeping the speed step alongside it (not stated).

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3843 agent","fa7f166a:L3853 agent","fa7f166a:L3709 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"]} -->

## D-17836 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17837 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17838 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17839 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17840 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-17841 Linux parity job prints logit gaps to its log and fails on swift test failure
Decision: mind.yml's linux job prints each turn's logit gaps and restore time into the job log, and its swift test step runs with `set -o pipefail`.
Why: artifacts can't be downloaded from this session ("The logit gaps are only written to the artifact, which I can't download here"), and the `swift test 2>&1 | tail -40` step hid swift test's exit code.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2030 agent","fa7f166a:L2031 agent","fa7f166a:L2047 agent"]} -->

## D-17842 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-17843 Proxy job runs MindBench chat (reuse off, then on) in place of the speed runs
Decision: the proxy job in .github/workflows/mind.yml runs `MindBench chat` twice on a made-up 14-turn chat, reuse off then reuse on, each process with its own time limit. tools/mind/chat_reuse_report.py prints the per-turn table and the three bars.
Why: T-178's bars need the first token, tokens read and the LCP across turns, including turn 12. Run 47519931896's repack 1 hit its 600 s limit with no output, so the old cold-plus-five-restored speed runs could not show later turns.
Rejected: keeping the speed step alongside it (not stated).

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3843 agent","fa7f166a:L3853 agent","fa7f166a:L3709 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"]} -->

## D-17844 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17845 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17846 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17847 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17848 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-17849 Linux parity job prints logit gaps to its log and fails on swift test failure
Decision: mind.yml's linux job prints each turn's logit gaps and restore time into the job log, and its swift test step runs with `set -o pipefail`.
Why: artifacts can't be downloaded from this session ("The logit gaps are only written to the artifact, which I can't download here"), and the `swift test 2>&1 | tail -40` step hid swift test's exit code.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2030 agent","fa7f166a:L2031 agent","fa7f166a:L2047 agent"]} -->

## D-17850 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-17851 Proxy job runs MindBench chat (reuse off, then on) in place of the speed runs
Decision: the proxy job in .github/workflows/mind.yml runs `MindBench chat` twice on a made-up 14-turn chat, reuse off then reuse on, each process with its own time limit. tools/mind/chat_reuse_report.py prints the per-turn table and the three bars.
Why: T-178's bars need the first token, tokens read and the LCP across turns, including turn 12. Run 47519931896's repack 1 hit its 600 s limit with no output, so the old cold-plus-five-restored speed runs could not show later turns.
Rejected: keeping the speed step alongside it (not stated).

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3843 agent","fa7f166a:L3853 agent","fa7f166a:L3709 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"]} -->

## D-17852 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-17853 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-17854 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-17855 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-17856 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-17857 Linux parity job prints logit gaps to its log and fails on swift test failure
Decision: mind.yml's linux job prints each turn's logit gaps and restore time into the job log, and its swift test step runs with `set -o pipefail`.
Why: artifacts can't be downloaded from this session ("The logit gaps are only written to the artifact, which I can't download here"), and the `swift test 2>&1 | tail -40` step hid swift test's exit code.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2030 agent","fa7f166a:L2031 agent","fa7f166a:L2047 agent"]} -->

## D-17858 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-17859 Proxy job runs MindBench chat (reuse off, then on) in place of the speed runs
Decision: the proxy job in .github/workflows/mind.yml runs `MindBench chat` twice on a made-up 14-turn chat, reuse off then reuse on, each process with its own time limit. tools/mind/chat_reuse_report.py prints the per-turn table and the three bars.
Why: T-178's bars need the first token, tokens read and the LCP across turns, including turn 12. Run 47519931896's repack 1 hit its 600 s limit with no output, so the old cold-plus-five-restored speed runs could not show later turns.
Rejected: keeping the speed step alongside it (not stated).

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3843 agent","fa7f166a:L3853 agent","fa7f166a:L3709 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"]} -->

## D-80400 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-80401 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-80402 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-80403 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-80404 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-80405 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-80406 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-80407 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-80408 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-80409 Linux parity job prints logit gaps to its log and fails on swift test failure
Decision: mind.yml's linux job prints each turn's logit gaps and restore time into the job log, and its swift test step runs with `set -o pipefail`.
Why: artifacts can't be downloaded from this session ("The logit gaps are only written to the artifact, which I can't download here"), and the `swift test 2>&1 | tail -40` step hid swift test's exit code.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2030 agent","fa7f166a:L2031 agent","fa7f166a:L2047 agent"]} -->

## D-80410 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-80411 Proxy job runs MindBench chat (reuse off, then on) in place of the speed runs
Decision: the proxy job in .github/workflows/mind.yml runs `MindBench chat` twice on a made-up 14-turn chat, reuse off then reuse on, each process with its own time limit. tools/mind/chat_reuse_report.py prints the per-turn table and the three bars.
Why: T-178's bars need the first token, tokens read and the LCP across turns, including turn 12. Run 47519931896's repack 1 hit its 600 s limit with no output, so the old cold-plus-five-restored speed runs could not show later turns.
Rejected: keeping the speed step alongside it (not stated).

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3843 agent","fa7f166a:L3853 agent","fa7f166a:L3709 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["mcp-2026:C1 agent"]} -->

## F-build-17800 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17801 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17802 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17803 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17804 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17805 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17806 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17807 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17808 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17809 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17810 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17811 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17812 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-17813 MindBench on Linux: getrusage needs RUSAGE_SELF.rawValue, and a long output dictionary literal does not type-check
Building MindBench on Linux (Swift 6.2.4) with `getrusage(RUSAGE_SELF, &usage)` failed with `cannot convert value of type '__rusage_who' to expected argument type '__rusage_who_t' (aka 'Int32')`. Fix: under `#if os(Linux)` call `getrusage(RUSAGE_SELF.rawValue, &usage)`.
A single try write([...]) (unverified) dictionary literal with many nested `??` terms failed with `the compiler is unable to type-check this expression in reasonable time`. Fix: build the output dictionary in several statements.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3758 tool","fa7f166a:L3764 tool","fa7f166a:L3769 agent","fa7f166a:L3773 tool"]} -->

## F-build-17814 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17815 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17816 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-17817 MindBench on Linux: getrusage needs RUSAGE_SELF.rawValue, and a long output dictionary literal does not type-check
Building MindBench on Linux (Swift 6.2.4) with `getrusage(RUSAGE_SELF, &usage)` failed with `cannot convert value of type '__rusage_who' to expected argument type '__rusage_who_t' (aka 'Int32')`. Fix: under `#if os(Linux)` call `getrusage(RUSAGE_SELF.rawValue, &usage)`.
A single try write([...]) (unverified) dictionary literal with many nested `??` terms failed with `the compiler is unable to type-check this expression in reasonable time`. Fix: build the output dictionary in several statements.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3758 tool","fa7f166a:L3764 tool","fa7f166a:L3769 agent","fa7f166a:L3773 tool"]} -->

## F-build-17818 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17819 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17820 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-17821 MindBench on Linux: getrusage needs RUSAGE_SELF.rawValue, and a long output dictionary literal does not type-check
Building MindBench on Linux (Swift 6.2.4) with `getrusage(RUSAGE_SELF, &usage)` failed with `cannot convert value of type '__rusage_who' to expected argument type '__rusage_who_t' (aka 'Int32')`. Fix: under `#if os(Linux)` call `getrusage(RUSAGE_SELF.rawValue, &usage)`.
A single try write([...]) (unverified) dictionary literal with many nested `??` terms failed with `the compiler is unable to type-check this expression in reasonable time`. Fix: build the output dictionary in several statements.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3758 tool","fa7f166a:L3764 tool","fa7f166a:L3769 agent","fa7f166a:L3773 tool"]} -->

## F-build-17822 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17823 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17824 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-17825 MindBench on Linux: getrusage needs RUSAGE_SELF.rawValue, and a long output dictionary literal does not type-check
Building MindBench on Linux (Swift 6.2.4) with `getrusage(RUSAGE_SELF, &usage)` failed with `cannot convert value of type '__rusage_who' to expected argument type '__rusage_who_t' (aka 'Int32')`. Fix: under `#if os(Linux)` call `getrusage(RUSAGE_SELF.rawValue, &usage)`.
A single try write([...]) (unverified) dictionary literal with many nested `??` terms failed with `the compiler is unable to type-check this expression in reasonable time`. Fix: build the output dictionary in several statements.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3758 tool","fa7f166a:L3764 tool","fa7f166a:L3769 agent","fa7f166a:L3773 tool"]} -->

## F-build-17826 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17827 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-17828 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-17829 MindBench on Linux: getrusage needs RUSAGE_SELF.rawValue, and a long output dictionary literal does not type-check
Building MindBench on Linux (Swift 6.2.4) with `getrusage(RUSAGE_SELF, &usage)` failed with `cannot convert value of type '__rusage_who' to expected argument type '__rusage_who_t' (aka 'Int32')`. Fix: under `#if os(Linux)` call `getrusage(RUSAGE_SELF.rawValue, &usage)`.
A single try write([...]) (unverified) dictionary literal with many nested `??` terms failed with `the compiler is unable to type-check this expression in reasonable time`. Fix: build the output dictionary in several statements.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3758 tool","fa7f166a:L3764 tool","fa7f166a:L3769 agent","fa7f166a:L3773 tool"]} -->

## F-build-80400 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-80401 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-80402 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-80403 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-80404 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…
Removing `.build/x86_64-unknown-linux-gnu/debug/MindLlama.build` made `swift test` in AmikaCore/MindLlama fail with `error: unable to load output file map` (output-file-map.json noEntry), then `error: fatalError`. What worked: `rm -rf .build` in AmikaCore/MindLlama, then `swift test` passed 16 tests in 4 suites.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-80405 MindBench on Linux: getrusage needs RUSAGE_SELF.rawValue, and a long output dictionary literal does not type-check
Building MindBench on Linux (Swift 6.2.4) with `getrusage(RUSAGE_SELF, &usage)` failed with `cannot convert value of type '__rusage_who' to expected argument type '__rusage_who_t' (aka 'Int32')`. Fix: under `#if os(Linux)` call `getrusage(RUSAGE_SELF.rawValue, &usage)`.
A single try write([...]) (unverified) dictionary literal with many nested `??` terms failed with `the compiler is unable to type-check this expression in reasonable time`. Fix: build the output dictionary in several statements.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3758 tool","fa7f166a:L3764 tool","fa7f166a:L3769 agent","fa7f166a:L3773 tool"]} -->

## F-build-80406 Adding a requirement to a protocol (MindEngine) needs a clean AmikaCore build: incremental swift test crashes other modu
After MindEngine gained cancelLoad and clearCancel (requirements with default implementations), an incremental 'swift test' in AmikaCore left AmikaPhoneTurnTests' FakeEngine with a stale witness table: GovernorTests crashed in MindGovernor.reply with signal 4 or 11, and an earlier build failed to link on a stale MindCounts init symbol. 'rm -rf AmikaCore/.build' and a full rebuild: 80/80 passed. Clean the build after changing a public protocol's requirements or a public init's signature before reading a crash as a bug.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-ci-17800 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17801 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"],"by":["claude-code"]} -->

## F-ci-17802 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17803 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17804 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml
On 0757177 a single push, which merged the lead's b797eff and changed MindLlama code and RUN.md, started five workflows: Mind 47519931896, CI 47519931862, Compile 47519931833, Swift coverage 47519931873 and amika-brain 47519931852. `[skip ci]` would have stopped Mind too, so it could not be used. CI and Compile are macOS runs, so they went against R-011 and the one-macOS-run rule; both were cancelled within a minute. Next time, push the code with `[skip ci]` first, then push a commit that changes only docs/mind/RUN.md (ci.yml's paths-ignore skips docs).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-ci-17805 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17806 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17807 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17808 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17809 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17810 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17811 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17812 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17813 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17814 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17815 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17816 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17817 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17818 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17819 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17820 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17821 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17822 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17823 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17824 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17825 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17826 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17827 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17828 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17829 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17830 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17831 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-80400 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-80401 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-80402 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-80403 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-80404 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-80405 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-mind-80400 Reuse's slower prefill in run 47528450478 was the runner drifting between processes, not reuse; per-turn first token on
Run 47532186464 (proxy, 2 threads, gemma) ran MindBench reusecost: A (reuse) and B (restore) alternating six times in one process, then C (the reuse context forgotten and restored) alternating with B three times.
- keep plus seq_rm: 0.0 to 0.2 ms.
- Wall-clock prefill equals llama.cpp's own t_p_eval to the millisecond, so there is no Swift-side cost.
- A reads 112 tokens in 7.3 to 11.6 s (median about 8 s). B reads 190 tokens in 10.7 to 13.1 s. C is like B.
- Both fit about 1.5 s plus about 53 ms per token: one cost line, no extra for reuse. Rate (tok/s) rises with the tokens read, so a smaller read shows a lower tok/s.
- The same run's 14-turn chat flipped run 47528450478. Turn 1 (identical work) took 89 s with reuse against 112 s without. Reuse prefill was 21-23 tok/s and reuse-off 16-26. Turn 12 with reuse took 8.6 s against turn 2's 5.2 s (1.66x, bar NOT met here; met at 1.01x in 47528450478).
- So per-turn first token on this runner swings about ±40%, and a single-turn ratio bar is noise-bound.
- Greedy replies differed again on turns 3, 4, 5, 6, 10, 12, 13 and 14 (the same turns as before: deterministic). Peak RSS 0.997x.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-mind-80401 MindBench builds for and runs in the iOS simulator (simctl spawn), but 4x slower prefill and about 25x slower decode tha
Run 47536376540, mind.yml sim job, 10b75db7.
What worked:
- SwiftPM built MindBench for the iOS simulator against llama.xcframework's simulator slice: swift build -c release --triple arm64-apple-ios26.0-simulator --sdk iphonesimulator, 167 s. Mach-O arm64, LC_BUILD_VERSION platform 7, minos 26.0.
- Signed ad hoc, it ran inside the booted simulator with xcrun simctl spawn, reading the GGUF by its host path.
What it measured (gemma, 2 threads):
- Prefix build: 2,414 tokens in 494 s (4.9 tok/s; macOS proxy about 20).
- Turns 2 and 3: first token 24.5 s and 41.2 s, and about 4.5 min per turn for 32 tokens of decode.
- reusecost trial A: 112 tokens in 27.3 s (4.1 tok/s).
- The 1,500 s limit stopped it (exit 142). Medians not measured.
Suspected causes, not verified:
(1) llama.cpp's build-xcframework.sh builds the simulator slice for CMAKE_OSX_ARCHITECTURES arm64;x86_64, and ggml_get_system_arch (ggml/cmake/common.cmake) only matches when that is exactly arm64 or x86_64, so GGML_SYSTEM_ARCH is UNKNOWN. Against this: the release's macOS slice (also arm64_x86_64) runs at about 20 tok/s.
(2) simctl spawn's process priority.
MindBench now prints llama_print_system_info() so a run shows the compiled CPU features.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-mind-80400 B-7: the engine keeps room for her reply; long days trim the oldest exchanges, and reuse falls back to her prefix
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

## F-ci-80406 A merge pushed as the head commit carries no [skip ci]
GitHub reads [skip ci] from the head commit only. When the lead's merge is the newest commit and no notes commit goes on top, the push starts ci.yml (run 47576357415 on claude/v15-phone-mind, cancelled within a minute). Before pushing a merge, check `git log -1 --format=%s` has [skip ci]; if not, put an empty-free notes commit on top or amend the merge message.
Why: push 46ace43a started ci.yml (run 47576357415, cancelled)

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-mind-80401 Learn call in a side sequence on the M1 proxy: read tokens equal, peak RSS 1.0504x (bar 1.05x missed by 1.24 MB)
Mind run 47581414656 (proxy, M1 virtual, CPU 2 threads, gemma-3-4b Q4_K_M, 8 turns, reuse on). With a learn call after each turn in a second sequence: her next turn reads the same tokens as without (~105-113), and every reply is byte-identical. Peak RSS 3,163,947,008 vs today 3,012,100,096 = 1.0504x, just over the 1.05x bar (side sequence alone 1.009x; KV 266 MB -> 388 MB). Learn call 12.5-23.5 s (median 17.6 s) for ~180 read + 22-67 generated. Next turn's first token median 5,471 ms after a learn call vs 5,923 without (noise on a shared runner). One run only. Not measured: the iPhone (A19 Pro, Metal, jetsam headroom, battery, heat), background learn calls.
Why: Mind run 47581414656, proxy job

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-mind-80402 Learn call in a side context of its own (Linux preview): her replies and reads equal today's, peak RSS 1.031x vs 1.040x
Linux container preview (4 threads, not a CI run; scratchpad linuxprev), gemma-3-4b-it Q4_K_M, 8 chat turns, reuse on, learn call after each turn.
- llama.cpp b13004 cannot size one sequence apart from another: unified KV sizes SWA as min(n_ctx, n_swa*n_seq_max + n_ubatch) cells (llama-kv-cache-iswa.cpp:73); split KV gives n_ctx/n_seq_max each (llama-context.cpp:397). gemma3 4B KV: 5 global x 4096 + 29 SWA x 1536 cells x 4 KiB = 266,338,304 B; two sequences unified: SWA 2560 cells = 387,973,120 B.
- sideContextTokens 512 (learn call in its own context, hers left with one sequence): KV 337,641,472 B; every reply the same as today's (8/8 hashes) and the same tokens read from turn 2 on; peak RSS 3,022,532,608 / 2,930,937,856 = 1.0313x. Second sequence (unified): 1.0402x, and on Linux its replies differed from today's from turn 4 (on macOS run 47581414656 they did not).
- The side context's compute buffer is declared at ~564 MB (llama.cpp reserves for a batch of 512 outputs of the 262K vocabulary); with a 128 batch it is ~141 MB and RSS 1.0277x, but the learn call's JSON changed (batch size changes the order of sums), so the side batch stays at hers (512).
- Not measured: macOS runner (pending), the iPhone (Metal compute buffers, jetsam).
Why: Linux preview here, 4 threads, gemma-3-4b Q4_K_M, 8 turns; not a run id (container)

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
