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

## F-build-17800 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17801 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17800 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17801 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17802 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

## F-ci-17803 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17804 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml
On 0757177 a single push, which merged the lead's b797eff and changed MindLlama code and RUN.md, started five workflows: Mind 47519931896, CI 47519931862, Compile 47519931833, Swift coverage 47519931873 and amika-brain 47519931852. `[skip ci]` would have stopped Mind too, so it could not be used. CI and Compile are macOS runs, so they went against R-011 and the one-macOS-run rule; both were cancelled within a minute. Next time, push the code with `[skip ci]` first, then push a commit that changes only docs/mind/RUN.md (ci.yml's paths-ignore skips docs).

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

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

## F-build-17802 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17803 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17805 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17806 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17807 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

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

## F-build-17804 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17805 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17808 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17809 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17810 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->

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

## F-build-80400 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-80401 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-80400 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-80401 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-80402 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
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

## F-build-17806 check_all's 'app files parse' step fails on a lead file the tree lacks; lead's fix b4a63919 skips missing files
check_all's 'app files parse' step fails whenever a Swift file in the lead's diff is not yet in the worker's tree. The lead changed it in b4a63919: a file the tree lacks is skipped; one that does not parse still fails.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3581 agent","fa7f166a:L3602 agent"]} -->

## F-build-17807 The mind.yml linux job's llama.cpp build failed with cc: error: unrecognized command-line option…

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17811 A push that starts mind.yml and carries code changes also starts ci.yml and compile.yml

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-ci-17812 mind.yml's concurrency group is mind-${{ github.ref }} with cancel-in-progress: false
mind.yml's concurrency group is `mind-${{ github.ref }}` with `cancel-in-progress: false`. A new run on the same branch waits for the running one to finish, so a Linux run in progress is not cancelled when the app job is triggered.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L2184 tool","fa7f166a:L2189 tool"]} -->

## F-ci-17813 amika-brain.yml's tests job has no pydantic, so test_context_vectors_are_current fails
Run 47519931852 (head 07571773) failed its `tests` job (145673768418) with `ModuleNotFoundError: No module named 'pydantic'` from record_context.py, under amika-brain/tests/test_brain_swift.py:32 (`test_context_vectors_are_current`); result `1 failed, 1084 passed, 5 skipped`. The job's install line (`pip install -r amika-brain/requirements.txt pytest==9.2.0 httpx==0.28.1 pillow==13.0.0`) does not add pydantic, which record_context.py needs. The two other amika-brain jobs passed.

<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L3920 tool","fa7f166a:L3922 tool","fa7f166a:L3931 agent","fa7f166a:L3932 tool"]} -->
