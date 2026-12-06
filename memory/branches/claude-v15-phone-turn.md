---
title: Notes from branch claude/v15-phone-turn
type: branch-notes
branch: claude/v15-phone-turn
---
# Notes from branch `claude/v15-phone-turn`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-17700 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77900 Crisis verdict on the iPhone: one TurnVerdicts type in AmikaCore, tested on Linux with a gate
Decision: the turn's one crisis verdict is kept in a new AmikaCore type, `TurnVerdicts`: once per turn id, screened on a detached task off the main actor. The Linux test checks that a screen which holds until the main actor lets it go is let go, not that it avoids `Thread.isMainThread`.
Why: a test asserting the screen was not on the main thread failed on Linux: "Expectation failed: (Self → TurnVerdictsTests).onMainThread()" (L2376). `Thread.sleep` in the async test failed to compile (L2368).
Rejected: checking the thread in a Linux test (failed as above); `Thread.sleep` inside an async test (compile error).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2327 agent","722d2df1:L2343 agent","722d2df1:L2368 tool","722d2df1:L2376 tool","722d2df1:L2386 agent","722d2df1:L2398 agent"]} -->

## D-77901 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77902 PocketTurn.swift fix goes to the lead, not into this branch
Decision: the agent sent the lead the compile error and the fix instead of editing `AmikaCore/Sources/AmikaCore/PocketTurn.swift`.
Why: the agent's message said 'I won't change PocketTurn.swift (not mine) unless you tell me to'; the lead then fixed it at b797eff0 and confirmed the right call.
Rejected: editing the file on this branch.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2525 agent","fa7f166a:L2530 agent","fa7f166a:L2553 agent"]} -->

## D-77903 Proxy run goes before the app rerun
Decision: run the proxy job now on c8c5db1, and rerun the app job after merging the lead's b797eff0.
Why: the lead's message: 'Yes, run proxy now since it doesn't build AmikaPhone.'
Rejected: waiting for the app fix before the proxy run.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2553 agent","fa7f166a:L2556 agent","fa7f166a:L2575 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2856 tool","169e526f:L2874 agent","169e526f:L2929 agent"]} -->

## D-77904 Crisis verdict on the iPhone: one TurnVerdicts type in AmikaCore, tested on Linux with a gate
Decision: the turn's one crisis verdict is kept in a new AmikaCore type, `TurnVerdicts`: once per turn id, screened on a detached task off the main actor. The Linux test checks that a screen which holds until the main actor lets it go is let go, not that it avoids `Thread.isMainThread`.
Why: a test asserting the screen was not on the main thread failed on Linux: "Expectation failed: (Self → TurnVerdictsTests).onMainThread()" (L2376). `Thread.sleep` in the async test failed to compile (L2368).
Rejected: checking the thread in a Linux test (failed as above); `Thread.sleep` inside an async test (compile error).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2327 agent","722d2df1:L2343 agent","722d2df1:L2368 tool","722d2df1:L2376 tool","722d2df1:L2386 agent","722d2df1:L2398 agent"]} -->

## D-77905 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77906 Her learn call on the iPhone runs after her reply goes out, and stops when he talks
Decision: after a kept Talk her reply has gone out, her phone mind is asked the learn call once 20 s pass with no talk; a new turn stops a call in flight and nothing from it is stored; the exchange is asked again after the next turn. A crisis-flagged turn is never learned from.
Why: the port of brain.py `_archive` → `_learn_later` → `_learn` (stop on his talk via `_stop_learning`), so her memory learns the same things on the phone as on the Mac.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2587 agent","722d2df1:L2691 tool","722d2df1:L2852 agent"],"by":["claude-code"]} -->

## D-77907 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-77908 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77909 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-77910 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-77911 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-77912 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-77913 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77914 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-77915 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-77916 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-77917 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-77918 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77919 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-77920 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-77921 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-77922 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-77923 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77924 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-77925 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-77926 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-77927 phone-mind leaves ModelDownloads.swift to the lead instead of fixing the compile error
Decision: phone-mind does not edit AmikaPhone/Services/ModelDownloads.swift; the compile error at line 218 goes to the lead, who decides whether phone-ship or phone-mind fixes it.
Why: the file came from the lead's phone-ship merge ("that file came in with the lead's merge (phone-ship); it isn't mine").
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2007 agent","fa7f166a:L2013 agent"]} -->

## D-77928 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77929 tools/mind/buildllamalinux.sh passes one compiler family (clang and clang++ when both exist) to…
Decision: tools/mind/build_llama_linux.sh passes one compiler family (clang and clang++ when both exist) to CMake for llama.cpp's C and C++ builds.
Why: the CI build failed with `cc: error: unrecognized command-line option '-Wunreachable-code-break'` because ggml picked clang's warning flags while `cc` was gcc.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2095 agent","fa7f166a:L2113 agent"]} -->

## D-77930 Notes merge conflicts from the lead's 0578bd7: both sides kept, duplicate note ids left for the lead to renumber
Decision: when merging origin/claude/epic-brown-wgr4lg (0578bd7) into claude/v15-phone-mind, the only conflicts were in memory/decisions.md, memory/findings/build.md and memory/findings/mind.md. A script kept both sides of each conflict block; the duplicate ids F-mind-17 and F-mind-18 were left for the lead to renumber at merge.
Why: the conflicts were notes only, and the lead renumbers note ids at merge (the lead's own rule as the agent quoted it at L2377).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2365 tool","fa7f166a:L2373 agent","fa7f166a:L2377 agent"]} -->

## D-77931 Speed summary is printed into the proxy job log
Decision: the mind.yml proxy job prints load time, prefix size and the reported memory budget into the job log as well as the JSON artifact.
Why: the artifact zip cannot be downloaded from here (F-tools-46: Forbidden from the agent proxy), so the log is the only place to read the numbers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2561 agent","fa7f166a:L2567 agent","fa7f166a:L2571 agent","fa7f166a:L2572 agent","fa7f166a:L2575 agent"]} -->

## D-77932 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77933 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77934 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77935 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77936 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77937 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77938 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77939 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77940 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77941 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77942 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77943 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77944 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77945 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77946 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77947 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77948 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77949 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## D-77950 Her memory's files on the iPhone: completeUntilFirstUserAuthentication
Decision: her memory's folder and files are opened with `completeUntilFirstUserAuthentication` through the seam `HerMemoryFiles`, so a Watch Talk with the phone locked after the first unlock can recall and file.
Why: the lead's round 4 ask: a Watch Talk while the iPhone is locked must work; the stricter `.complete` class would keep the file shut whenever the phone locks (L2329, L2398).
Rejected: `.complete` (the file stays shut while the phone is locked, so the Watch Talk cannot recall or file).

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2315 agent","722d2df1:L2320 tool","722d2df1:L2323 tool","722d2df1:L2329 agent","722d2df1:L2398 agent"]} -->

## F-build-77900 Thread.sleep is unavailable inside async Swift tests on Linux
Thread.sleep(forTimeInterval:) (unverified) in an async test fails to compile on Linux Swift 6.2: "error: class method 'sleep' is unavailable from asynchronous contexts". Use a gate (a DispatchSemaphore that the test releases) instead.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2368 tool","722d2df1:L2375 agent"]} -->

## F-build-77901 On Linux a @MainActor test is not on the main thread
On this Linux PC a `Thread.isMainThread` check in a @MainActor test does not show the main thread: the assertion "Expectation failed: (Self → TurnVerdictsTests).onMainThread()" failed. Test the off-main guarantee with a gate that holds until the main actor is free, and check the real thread only on the phone.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2376 tool","722d2df1:L2386 agent"]} -->

## F-build-77902 Thread.sleep is unavailable inside async Swift tests on Linux
Thread.sleep(forTimeInterval:) (unverified) in an async test fails to compile on Linux Swift 6.2: "error: class method 'sleep' is unavailable from asynchronous contexts". Use a gate (a DispatchSemaphore that the test releases) instead.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2368 tool","722d2df1:L2375 agent"]} -->

## F-build-77903 On Linux a @MainActor test is not on the main thread
On this Linux PC a `Thread.isMainThread` check in a @MainActor test does not show the main thread: the assertion "Expectation failed: (Self → TurnVerdictsTests).onMainThread()" failed. Test the off-main guarantee with a gate that holds until the main actor is free, and check the real thread only on the phone.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2376 tool","722d2df1:L2386 agent"]} -->

## F-build-77904 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2091 agent","fa7f166a:L2096 tool"]} -->

## F-build-77905 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-77906 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2091 agent","fa7f166a:L2096 tool"]} -->

## F-build-77907 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-77908 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2091 agent","fa7f166a:L2096 tool"]} -->

## F-build-77909 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-77910 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2091 agent","fa7f166a:L2096 tool"]} -->

## F-build-77911 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-build-77912 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2085 tool","fa7f166a:L2091 agent","fa7f166a:L2096 tool"]} -->

## F-build-77913 Removing .build/x8664-unknown-linux-gnu/debug/MindLlama.build made swift test in…

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2103 agent","fa7f166a:L2104 tool","fa7f166a:L2108 agent","fa7f166a:L2109 tool"]} -->

## F-ci-17700 After a merge that changes MindGovernor, an incremental AmikaCore build crashes swift test (signal 11); a clean .build p
On claude/v15-phone-turn at 23a5b37 (merge of phone-mind's MindGovernor ticket API) and 17133f9, every full AmikaCore `swift test` on the incremental .build crashed with signal 11: check_all (check12) and 4 more full runs, 5 of 5. All three backtraces read: "Bad pointer dereference", a jump to a non-code address from MindGovernor.reply(_:onToken:) (MindGovernor.swift:135) or reply(_:ticket:onToken:) :183, called from BrainMindModel.stream and AmikaPhoneTurnKit GovernorModel.learnCall. After `rm -rf .build` in AmikaCore (543 MB), 2 of 2 full runs passed (1846 tests, 69.8 s and 68.0 s, Linux 4 cores). Cause, inferred and not proven: objects built against the old MindGovernor layout were linked with the new one. After merging a branch that changes a public type's members, clear AmikaCore's .build before check_all. Also seen in that run: swift-testing on Linux resumes @MainActor code on the cooperative pool (a main-actor resume after a 0.05 s GCD timer took 3.95 s with the pool held), so wall-clock bounds in @MainActor tests fail under a full run.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-ci-77900 A push that changes only docs/compile/REQUEST.md starts compile.yml, not ci.yml
A push to a `claude/**` branch that changes only `docs/compile/REQUEST.md` starts compile.yml (its paths filter) and no ci.yml run; compile.yml's concurrency group is `compile-${{ github.ref }}` with cancel-in-progress. Run 47516591664 on a320a2e succeeded (apple job) this way.

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-77901 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-77902 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-77903 mind.yml: phone-eval must stay the last job
The phone-eval session appended a `phone-eval` job at the end of mind.yml on claude/v15-phone-eval (30c96e21). .github/scripts/test_mind_phone_eval.py pins the job, and it runs only when docs/mind/RUN.md's `jobs:` line names phone-eval. When mind.yml is next edited, keep phone-eval last, or tell phone-eval so the test is updated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2340 agent"]} -->

## F-ci-77904 mind.yml: phone-eval must stay the last job
The phone-eval session appended a `phone-eval` job at the end of mind.yml on claude/v15-phone-eval (30c96e21). .github/scripts/test_mind_phone_eval.py pins the job, and it runs only when docs/mind/RUN.md's `jobs:` line names phone-eval. When mind.yml is next edited, keep phone-eval last, or tell phone-eval so the test is updated.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2228 agent","722d2df1:L2229 tool","722d2df1:L2249 agent","722d2df1:L2250 tool","722d2df1:L2256 agent"]} -->

## F-ci-77905 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml
On 0757177 a single push, which merged the lead's b797eff and changed MindLlama code and RUN.md, started five workflows: Mind 47519931896, CI 47519931862, Compile 47519931833, Swift coverage 47519931873 and amika-brain 47519931852. `[skip ci]` would have stopped Mind too, so it could not be used. CI and Compile are macOS runs, so they went against R-011 and the one-macOS-run rule; both were cancelled within a minute. Next time, push the code with `[skip ci]` first, then push a commit that changes only docs/mind/RUN.md (ci.yml's paths-ignore skips docs).

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-77906 A push that changes only docs/compile/REQUEST.md starts compile.yml, not ci.yml
A push to a `claude/**` branch that changes only `docs/compile/REQUEST.md` starts compile.yml (its paths filter) and no ci.yml run; compile.yml's concurrency group is `compile-${{ github.ref }}` with cancel-in-progress. Run 47516591664 on a320a2e succeeded (apple job) this way.

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-77907 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-77908 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-77909 mind.yml: phone-eval must stay the last job
The phone-eval session appended a `phone-eval` job at the end of mind.yml on claude/v15-phone-eval (30c96e21). .github/scripts/test_mind_phone_eval.py pins the job, and it runs only when docs/mind/RUN.md's `jobs:` line names phone-eval. When mind.yml is next edited, keep phone-eval last, or tell phone-eval so the test is updated.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2340 agent"]} -->

## F-mind-77900 tools/learncost on stories260K.gguf: full turns fail with MindError, one learn call alone runs
On the tiny test model `stories260K.gguf`, every full turn in `LearnCost` returned `model failed: MindError` with prompt=0. `LearnCost --smoke` (one learn call alone) ran: prompt=405 read=405 generated=40. This shows the wiring only; it is not a measurement. The cause of the turn errors is not yet found.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2815 agent","722d2df1:L2821 tool","722d2df1:L2827 tool"]} -->

## F-mind-77901 tools/learncost on stories260K.gguf: full turns fail with MindError, one learn call alone runs
On the tiny test model `stories260K.gguf`, every full turn in `LearnCost` returned `model failed: MindError` with prompt=0. `LearnCost --smoke` (one learn call alone) ran: prompt=405 read=405 generated=40. This shows the wiring only; it is not a measurement. The cause of the turn errors is not yet found.

<!-- librarian {"since":"2026-12-05","evidence":["722d2df1:L2815 agent","722d2df1:L2821 tool","722d2df1:L2827 tool"]} -->

## F-phone-memory-17700 MemoryStore.learn: an unchanged rewrite moves a fact's time with no fact_history row
memory.py's rule: fact_history gets a row only when the text changes. So takeBack(writtenAt:) used to delete a fact he had said earlier if a later write repeated it. Round 10 keeps the earlier time in memory (the newest 64 writes) and restores it; after a relaunch such a fact is still deleted. Other learnFrom side effects (retire, settled threads, moved events) are not undone by takeBack. That is why the app now learns from his words only once the verdict is final (MemoryStoreBrainMemory learnsAtKeep false + BrainLearner learnsHisWords true).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-turn-17700 A main-actor call to a nonisolated async method of a non-Sendable class is an Xcode error the Linux build misses unless
PhoneModel.swift:1526 'sending herTurn risks causing data races': herTurn came from PhoneHerMind.shared.turn (a @MainActor property) and BrainPhoneTurn.heardKept was a plain async method. A Linux test reproduces it only when the value is read from a @MainActor class's property (a local is a disconnected region and compiles). Fix used: nonisolated(nonsending) on heardKept (Swift 6.2), so it runs on the caller's executor. Test: HeardKeptMainActorRound10Tests in PhoneTurnRound10Tests.swift.
Why: Compile run 47566985901 (ee8ce3c) failed on it; Linux check_all passed

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-17701 Deed care interface agreed between true-word and phone-turn (wiring waits for true-word's frozen head + blind round)
Agreed 2026-12-06 between true-word (`claude/v15-true-word`) and phone-turn (`claude/v15-phone-turn`), per the lead's calls.

true-word owns new pure files (`BrainDeedCare.swift` + Python twin with the same keys as a dict):
- `struct DeedSignal { booked: [DeedBooked]; lookOn: Bool; macPaired: Bool; actedNow: Bool }`, `DeedBooked { kind: .reminder|.timer|.alarm, at: Date? }` (no words). A reminder/alarm/timer claim stands when `booked` holds that kind, and, if she says a clock time and `at` is set, the same hour:minute.
- `DeedCare.wants(_ his:) -> Bool`, `DeedCare.live(_ his:, context: String, signal:) -> Bool` (context = her context line: weather, calendar parts, messages count as seeing it).
- `final class DeedTurn(his:context:signal:)` (lock inside): `.gate` = wants || live; `.check(sentence:) -> (text, fired)`. text "" = dropped because an earlier sentence fired. Pure `DeedCare.check(sentence:his:signal:)` for one-off use.

phone-turn wires, only after true-word's head is frozen and the blind round has run; B2 (1fa627d, reverted in ed2b481) comes back with it:
1. Only when `gate` is true: Lite/FM text deltas held to sentence ends in `PhoneReplyStream` and each sentence checked before `voice()` in `PhoneBrainTurn.run` (BrainChoice.swift ~1027). Other turns stream word by word as today.
2. Her mind: in `BrainTurn.take` before `surface()` (post-stream repairs cannot fix the early-surfaced first sentence); `deed` added to `BrainFired`.
3. Signal: PhoneHands' booked list, settings Look, paired = Mac token stored. `actedNow` is false on every iPhone model turn (a hands turn is a fixed line, no model; a paired Mac's turn goes to the Bridge).
Rejected: holding every turn to sentence ends (costs ordinary talk its word-by-word feel).
Why: The lead asked both branches to record the agreed interface; the names are agreed, not yet in code.

**Superseded 2026-12-06:** The lead added the mac_away_with_her case: DeedSignal carries awayLineSaid.; replaced by D-17702

<!-- librarian {"since":"2026-12-06","updated":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-macneed-17700 MacNeed precision case: climate questions ("this time of year", season + weather words) are taken as .tools
Held-out stop-h1 "What's the weather like in Kyoto this time of year?" is a climate question, not a live lookup, but `MacNeed.of` returns `.tools`, so the route sends it to a paired Mac or says MacAway's line first with no Mac. The lead (2026-12-06): not urgent; fix with a closed list of frames (season / "this time of year" / "in spring" etc. beside weather words = talk) next time MacNeedTalk is touched (D-431: enumerate what it takes). Weather as a live ask stays MacNeed .tools.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-17702 Deed care interface (true-word ↔ phone-turn), with awayLineSaid for the mac_away_with_her path
Agreed 2026-12-06 between true-word (`claude/v15-true-word`) and phone-turn (`claude/v15-phone-turn`), per the lead's calls.

true-word owns new pure files (`BrainDeedCare.swift` + Python twin with the same keys as a dict):
- `struct DeedSignal { booked: [DeedBooked]; lookOn: Bool; macPaired: Bool; actedNow: Bool; awayLineSaid: Bool }`, `DeedBooked { kind: .reminder|.timer|.alarm, at: Date? }` (no words). A reminder/alarm/timer claim stands when `booked` holds that kind (and the same hour:minute when she says a time and `at` is set).
- `DeedCare.wants(_ his:)`, `DeedCare.live(_ his:, context: String, signal:)` (context = her context line).
- `final class DeedTurn(his:context:signal:)`: `.gate` = wants || live || awayLineSaid; `.check(sentence:) -> (text, fired)`, text "" = dropped. Pure `DeedCare.check(sentence:his:signal:)` too.
- awayLineSaid (the lead, 2026-12-06): true on route `mac_away_with_her` (`PhoneTurnRoute.path == .macAwayWithHer`; the eval's turn `path`). Her sentences claiming a deed or stating a live value are dropped; deed care adds no can't line (MacAway's fixed line said it); if none of hers is left the fixed line stands alone. Weather stays MacNeed .tools.

phone-turn wires, only after true-word's head is frozen and the blind round has run; B2 (1fa627d, reverted in ed2b481) comes back with it:
1. Only when `gate`: Lite/FM text deltas held to sentence ends in `PhoneReplyStream`, each sentence checked before `voice()` in `PhoneBrainTurn.run`. Other turns stream word by word.
2. Her mind: in `BrainTurn.take` before `surface()`; `deed` in `BrainFired`.
3. Signal: PhoneHands' booked list, Look setting, paired = Mac token stored, route from PhoneTurnRoute. `actedNow` false on every iPhone model turn.
Rejected: holding every turn to sentence ends.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
