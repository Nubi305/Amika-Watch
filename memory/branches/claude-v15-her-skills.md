---
title: Notes from branch claude/v15-her-skills
type: branch-notes
branch: claude/v15-her-skills
---
# Notes from branch `claude/v15-her-skills`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-22000 Multi-step held-out set sealed before any tuning
Decision: the multi-step held-out set (cases_multistep_heldout.jsonl: 40 tasks + 15 talk lines, sha256 047019513e178474d86564b81aa351ec61b99fa762dae7199dca82402a48b8f1) is recorded in SEAL and scored once, at the end. Pushed in 69907b0.
Why: the commit says it was sealed 'before any tuning on the multi-step set; scored once', the same practice as cases_heldout.jsonl.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L498 agent","7874e387:L504 tool","7874e387:L509 agent","7874e387:L515 agent"],"by":["claude-code"]} -->

## D-22001 Apple's on-device planner is a probe in compile.yml core-mac, not a scored run
Decision: Apple's on-device model is not scored in this container. A probe step in compile.yml core-mac (continue-on-error, gates nothing) prints `APPLE-PLAN not measured: <reason>` when Apple Intelligence is absent, else runs tools/skills_bench/apple_plan.swift on evals/real_tasks/apple_inputs_multistep.json. The probe is not committed yet.
Why: the Linux container has no Foundation Models, and core-mac is macos-15; GitHub's macOS VMs report deviceNotEligible (F-phone-03).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L345 agent","7874e387:L388 agent","7874e387:L560 agent"],"by":["claude-code"]} -->

## D-22002 Planner guards in the bench scorer (plan_score.py)
Decision: plan_score.py applies guards to the model's plan: a buy or book ask goes only through the deed gate (amika-brain deed_care.gate); a Home thing must exist; a calendar move needs an event on their calendar, else nothing happens; the model's own follow-up questions are not acted on.
Why: talk taken on the bench dev set fell to 0/102 with the v3 run (L687: 'Guards ... brought talk taken to 0/102 on the bench dev set'). The calendar guard was added because 'a move whose event isn't on the calendar must do nothing' (L693).

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L661 agent","7874e387:L670 agent","7874e387:L687 agent","7874e387:L693 agent","7874e387:L694 agent"],"by":["claude-code"]} -->

## D-22003 Planner request check uses REQUEST_PROMPT_V4
Decision: run_plan.py's request check uses REQUEST_PROMPT_V4 (tool-mind's v3 is not used).
Why: the comment in run_plan.py says tool-mind's v3 named only the bench's skills and read most asks as requests; v4 was tuned on the multi-step and bench dev sets. Effect on the bench dev set: model alone 208/309 to 224/309 right tool, talk taken 0/102 to 1/102.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L522 agent","7874e387:L526 tool","7874e387:L671 tool","7874e387:L753 tool"],"by":["claude-code"]} -->

## F-build-22000 Swift 6.2.4 fetched into a fresh container without a refusal
In this container /opt/swift did not exist and `swift` was not on PATH (`/bin/bash: line 1: swift: command not found`). Fetched swift-6.2.4-RELEASE-ubuntu24.04.tar.gz and its .sig from download.swift.org, imported keys from https://www.swift.org/keys/all-keys.asc, gpg said 'Good signature', then extracted with tar xzf ... -C /opt/swift --strip-components=1 (unverified). `/opt/swift/usr/bin/swift --version` printed Swift version 6.2.4. The extraction ran without the auto-mode refusal recorded in F-build-114. run_swift.sh on cases_dev and cases_heldout took 8m35s.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L100 agent","7874e387:L101 tool","7874e387:L121 agent","7874e387:L122 tool","7874e387:L125 agent","7874e387:L126 tool","7874e387:L130 agent","7874e387:L310 tool"],"by":["claude-code"]} -->

## F-hands-22000 Multi-step planner numbers for her-skills step 1 (Linux CPU)
Multi-step dev set (cases_multistep.jsonl, 60 tasks + 20 talk lines), scored by plan_score.py. The rules alone get 7/60 all right. Qwen3-4B-Q4_K_M planning alone, with request prompt v3 and threshold 0.0 / request 0.5: 39/60 (65%), talk taken 1/20. After request prompt v4 and the guards: 44/60 (73%), talk taken 2/20. Gemma 3 4B it Q4_K_M, model alone: 26/60 (43%), talk taken 11/20. Granite 4.0 1B (tool-mind's shortlist router): 5/60 (8%). Bench dev set (439 cases), Qwen3-4B with v4: model alone 224/309 right tool (72%), talk taken 1/102; rules_model 291/309 (94%), talk taken 1/102. With v3 the model alone was 208/309 and talk taken 0/102. Qwen3-4B on Linux CPU, 4 threads: median 5.94 s, p90 9.09 s a turn; peak RSS 13.1 to 13.5 GB of 15 GB; the 439-case run took 3436 s. The scorer changed during the session, so compare numbers only within one run.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L480 tool","7874e387:L624 tool","7874e387:L639","7874e387:L670 agent","7874e387:L671 tool","7874e387:L714 agent","7874e387:L753 tool","7874e387:L767 tool","7874e387:L811 tool","7874e387:L546 tool"],"by":["claude-code"]} -->

## F-tools-22000 run_plan.py needs the bridge's Python requirements (httpx)
Running run_plan.py with the system `python3` fails: `ModuleNotFoundError: No module named 'httpx'` from amika-watch-bridge/bridge/crisis.py (run_router.py imports it). What worked: a venv in the scratchpad, pip install -r amika-watch-bridge/requirements.txt (unverified) plus pytest, then running everything with that venv's python.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L282 tool","7874e387:L288 agent","7874e387:L289 tool"],"by":["claude-code"]} -->

## F-tools-22001 llama.cpp b13004 built directly with cmake in the background, no refusal
llama.cpp b13004 was built here by hand: `git clone -q --depth 1 --branch b13004 https://github.com/ggml-org/llama.cpp src` (commit a105b192467c08611c1a00aec4f322bb947275ee), then `cmake -B build -DGGML_NATIVE=ON -DLLAMA_CURL=OFF -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF` and `cmake --build build -j2 --target llama-server`, run in the background. llama-server appeared in build/bin. The auto-mode refusal in F-tools-1909 was for tools/mind/build_llama_linux.sh and llama-cpp-python, not this build. The GGUFs came by curl from huggingface.co resolve URLs at pinned commit hashes.

<!-- librarian {"since":"2026-12-21","evidence":["7874e387:L142 agent","7874e387:L153 agent","7874e387:L247 tool","7874e387:L275 tool","7874e387:L468 agent"],"by":["claude-code"]} -->
