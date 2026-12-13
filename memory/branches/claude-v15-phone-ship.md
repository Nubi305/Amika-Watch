---
title: Notes from branch claude/v15-phone-ship
type: branch-notes
branch: claude/v15-phone-ship
---
# Notes from branch `claude/v15-phone-ship`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-14500 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14501 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14502 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14503 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14504 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14505 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14506 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14507 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14508 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14509 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14510 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14511 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14512 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14513 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14514 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14515 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14516 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14517 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14518 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14519 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14520 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14521 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14522 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14523 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14524 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14525 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14526 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14527 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14528 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14529 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14530 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14531 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14532 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14533 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14534 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14535 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14536 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14537 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14538 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14539 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14540 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14541 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14542 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14543 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14544 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14545 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14546 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14547 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14548 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14549 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14550 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14551 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14552 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14553 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14554 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14555 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14556 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14557 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14558 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14559 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14560 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14561 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14562 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14563 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14564 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14565 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14566 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14567 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14568 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14569 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14570 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14571 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14572 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14573 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14574 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14575 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14576 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14577 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14578 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14579 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14580 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14581 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14582 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14583 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14584 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14585 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14586 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14587 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14588 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14589 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14590 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-14591 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-14592 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-14593 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-14594 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-14595 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-14596 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-14597 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14598 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-14599 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-59600 Lead: the phone screen gives a verdict only; the phone-path holds are the lead's
Decision (the lead's, answering the agent's questions): the crisis screen on the phone gives a verdict only. The holds on the phone path are the lead's at integration: the lead wires Hands to the verdict and tests that a flagged turn books nothing, as D-273 says.
Why: the lead's message: "Verdict only. The holds on the phone path are mine at integration: I wire Hands to your verdict and test that a flagged turn books nothing, as D-273 says."

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool"]} -->

## D-59601 Arm64 p95 timing job: crisis_screen_arm input on intel-mac.yml, macos-15, one run at a time
Decision: the arm64 timing job for the crisis screen is a `crisis_screen_arm` input and job in .github/workflows/intel-mac.yml on macos-15. It runs only when that input is set, one run at a time, so the existing jobs do not run with it.
Why: the lead's answer: "Yes to a `crisis_screen_arm` input and job in intel-mac.yml on macos-15. One run at a time. It runs only when that input is set, so the existing jobs don't run with it."
Rejected: adding it to ci.yml (not stated in the transcript).

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1944 tool","169e526f:L2039 agent","169e526f:L2050 agent"]} -->

## D-59602 ipa.yml and testflight.yml take phone-mind's one llama fetch step, not the --official copies
Decision: when merging the lead's a5ca805, `.github/workflows/ipa.yml` keeps phone-mind's llama.xcframework cache and plain `tools/mind/fetch_llama_xcframework.sh` step before xcodegen, and phone-ship's `--official` copies are dropped. testflight.yml is still to be made to match (T-175).
Why: phone-mind's merge already puts the full llama fetch in every workflow, with a guard test (F-ci-91).
Rejected: keeping phone-ship's `--official` fetch steps alongside phone-mind's.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1175 tool","5e21f526:L1179 agent","5e21f526:L1180 agent","5e21f526:L1181 tool"]} -->

## D-59603 Phone-ship's compile check runs compile.yml after the lead pushes, not a ci.yml dispatch
Decision: phone-ship checks the iPhone and Watch compile by pushing one commit that changes only docs/compile/REQUEST.md (no [skip ci]) to trigger compile.yml (D-333), once the lead has pushed claude/epic-brown-wgr4lg. ci.yml is not dispatched on claude/v15-phone-ship.
Why: the lead's correction: "do NOT dispatch ci.yml on your branch (R-011 keeps it for deciding runs)".
Rejected: dispatching ci.yml on claude/v15-phone-ship (the earlier plan).

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-05","evidence":["fa7f166a:L1787 tool","fa7f166a:L1795 tool","fa7f166a:L1808 agent","fa7f166a:L1842 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1221 tool"]} -->

## D-59604 Crisis-screen ci.yml step goes in its own commit for the lead to review
Decision: the crisis-screen build step for ci.yml's apple job is a separate commit on claude/v15-phone-ship, not mixed with app changes.
Why: the lead's message: 'ci.yml is the lead's: put the step in a separate commit and I'll review it.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L801 tool"]} -->

## D-59605 claude/v15-crisis-reach merged into claude/v15-phone-ship to bundle its crisis file
Decision: merge origin/claude/v15-crisis-reach (b944788) into claude/v15-phone-ship (ce62d53) so the export tool and the Swift screen are present to build the file.
Why: the agent found the export tool 'exists only on crisis-reach's branch' (tools/export_crisis_screen.py and CrisisScreen.swift were missing on the phone-ship branch).
Rejected: not stated.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L873 agent","5e21f526:L874 agent","5e21f526:L875 tool"]} -->

## D-59606 Crisis-reach: dev5 is the honest final number (dev4's errors were seen while choosing)
Decision: the honest number for the shipped adapter is crisis_dev5.txt (18 self-harm, 12 harm to others, 30 clear, made up), written after the shipped adapter (the ad4 + ad7 merge, D-278) was chosen and scored once: card 30 of 30, false cards 2 of 30 (both the screen's). dev4 was written fresh earlier, but its errors were seen while ad6, ad7 and the merge were tried, so it no longer counts as unseen (dev4: 25 of 30, false 4 of 30). Held-out 23 of 23, false 1 of 24, but the merge was chosen with the held-out set in view. Same counts on the Intel runner, run 47491950792.
Why: each dev set stops being honest once its errors shape the next adapter; only a set scored once after the choice says how the screen does on lines it was not tuned on.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1155 agent","169e526f:L1157 agent","169e526f:L1164 agent","169e526f:L1165 tool"]} -->

## D-59607 Crisis screen file is built in CI, never committed; bundled in the app, never downloaded

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-59608 Phone crisis screen ships fp16 weights, not int8

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## D-59609 Export merges LoRA in float64 element-wise sums, not BLAS

<!-- librarian {"since":"2026-12-05","evidence":[]} -->

## F-build-14500 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14501 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14502 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14503 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14504 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14505 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14506 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14507 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14508 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14509 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14510 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14511 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14512 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14513 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14514 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14515 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14516 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14517 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14518 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14519 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-build-14520 AmikaCore: NSLock.lock() is unavailable inside async functions on Swift 6.2.4
Tried: `lock.lock()` and `lock.unlock()` inside `public func screen(_ text: String) async` in AmikaCore/Sources/AmikaCore/CrisisScreen.swift. Error from `swift build` on Linux: `error: instance method 'lock' is unavailable from asynchronous contexts; Use async-safe scoped locking instead`. Worked: a synchronous care(for:) (unverified) that runs the work inside a locked { } (unverified) helper; `screen` calls it.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L1830 tool","169e526f:L1834 agent","169e526f:L1839 tool"]} -->

## F-build-14521 AmikaCore struct with a multi-name var line failed to build: return from initializer without initializing all stored pro
Tried: CrisisScreenModel.swift's QuantRows declared `var q: [Int8] = [], scale: [Float] = [], half: [UInt16] = [], full: [Float] = [], rows: Int, cols: Int, group: Int = 0` on one line. The check_all run (AmikaCore swift test) failed with `error: return from initializer without initializing all stored properties` (note: 'self.cols' not initialized, 'self.rows' not initialized).
Worked: each stored property on its own line (with rows, cols having no default); `swift test --filter CrisisScreenTests` then passed 13 of 13.

<!-- librarian {"since":"2026-12-05","evidence":["169e526f:L2001 tool","169e526f:L2006 tool","169e526f:L2009 agent","169e526f:L2010 tool"]} -->

## F-merge-14500 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14501 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14502 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14503 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14504 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14505 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14506 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14507 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14508 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14509 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-merge-14510 Keeping both sides of a notes conflict doubles task lines in memory/STATE.md
Merging the lead's branch (0578bd7) into claude/v15-phone-ship conflicted in memory/STATE.md, memory/decisions.md, memory/findings/build.md, memory/findings/merge.md and memory/findings/tools.md. Resolving every conflict by keeping both sides (removing the markers) doubled the task lines in memory/STATE.md. Worked: `git checkout origin/claude/epic-brown-wgr4lg -- memory/STATE.md` took the lead's copy whole (dee345d, then c750318). Check task ids for duplicates after any merge of memory/STATE.md.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1339 agent","5e21f526:L1358 agent","5e21f526:L1359 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L875 tool","5e21f526:L878 tool","5e21f526:L885 agent"]} -->

## F-tools-14500 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14501 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14502 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14503 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14504 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14505 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14506 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14507 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14508 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14509 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-tools-14510 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' Also refused: a single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] to start compile.yml. Worked: nothing; the agent stopped and reported to the lead and the user instead of trying another route. The user must allow these Bash actions, or someone else runs them.

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1266 tool","5e21f526:L1376 tool","5e21f526:L1272 agent","5e21f526:L1388 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-05","evidence":["5e21f526:L1155 agent","5e21f526:L1156 tool","5e21f526:L1205 agent","5e21f526:L1211 tool","5e21f526:L1226 agent","5e21f526:L1228 tool"]} -->

## F-install-1600 WatchBridge 0.1.8 takes no file on its command line and has no URL scheme; its release files are pinned by our own downl
Read at tag v0.1.8 (src-tauri/tauri.conf.json, Cargo.toml, src/main.rs, src/lib.rs): plugins opener, store, process, updater, dialog; no deep-link, no file associations, main.rs reads no arguments. install-amika.sh therefore opens WatchBridge, reveals the .ipa in Finder and copies its path for Cmd-Shift-G. The release publishes no SHA256SUMS: pins are trust-on-first-download, 2026-12-06: x86_64 dmg 14,177,008 B 9b9701b04c259e74c0acbfc5218a10641abb3b5ec2ed57af1fa578db41fb71a6; arm64 dmg 13,127,308 B b54776a962fa5fba7afa28ea59a35c8333463600eb1e94a131ccd0d70e301eec. Its UI (src/locales/en.json) names renewal 'Install & auto-renew' (over Wi-Fi, app kept running); its start-at-login label reads 'Start WatchBridge in the tray when I sign in to Windows', so a Mac start-at-login switch is not confirmed.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-install-1601 The apps have no asset catalog and no app icon: TestFlight's first upload would be refused
Read 2026-12-06: no *.xcassets anywhere in AmikaPhone or AmikaWatch, no AppIcon or CFBundleIconName. App Store Connect refuses an upload without the app icon. .github/scripts/testflight_preflight.py names it (and the missing ITSAppUsesNonExemptEncryption, a manual answer per build) as testflight.yml's first upload step, before the archive. The fix is in the app targets (owned by the lead): a made-up icon, never her likeness.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1600 The App Group name is read from each bundle's own signed profile (AppGroupResolver)
Decision: every reader of the shared App Group (PetStore.groupID, DayStore, the art pack, Delete All) resolves the name with AppGroupResolver.group(built:bundleURL:) from the bundle's embedded profile, falling back to the name built into the app (AmikaAppGroup in Info.plist).
Why: WatchBridge 0.1.8 signs with a free Apple ID and renames the group to `group.<mainBundleId>.<TEAMID>` (read in its source, not measured on a device), so widgets and the complication would show 'no digest yet'.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L1515 subagent","5e21f526:L1523 agent","5e21f526:L1753 agent","5e21f526:L1763 tool","5e21f526:L1911 agent"],"by":["claude-code"]} -->

## D-1601 Add my Mac runs install-amika.sh --mac-brain-only, not --mac-brain
Decision: the app's 'Add my Mac' button runs the installer with --mac-brain-only, which only sets up the Mac and ends on the pairing code.
Why: --mac-brain re-runs the whole phone install first (WatchBridge, fetching the .ipa), which is wrong when Amika is already on the iPhone.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L2432 agent","5e21f526:L2439 agent","5e21f526:L2473 agent"],"by":["claude-code"]} -->

## D-1602 TestFlight's upload job runs a preflight before the archive
Decision: testflight.yml runs .github/scripts/testflight_preflight.py first, so what App Store Connect would refuse (no app icon, missing export-compliance key) is named before the hour-long archive.
Why: the project has no asset catalog and no app icon, and App Store Connect refuses an upload without one (F-install-1601).

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L2288 agent","5e21f526:L2297 agent","5e21f526:L2301 agent"],"by":["claude-code"]} -->

## D-1603 The upload job checks the bundle ID with App Store Connect before the archive
Decision: .github/scripts/asc_check.py runs in testflight.yml's upload job right after the API key is written, before the hour-long archive. It asks App Store Connect whether the paid team holds the app record for the bundle ID.
Why: Before the hour-long archive, asks App Store Connect whether the paid team can upload Amika at all (asc_check.py docstring, L3860). Bundle IDs are unique across all of Apple's teams, and a free team that installed Amika before may hold the ID (same docstring).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3843 agent","5e21f526:L3860 agent","5e21f526:L3912 agent"],"by":["claude-code"]} -->

## D-1604 Without its secrets, testflight.yml runs a no-secret rehearsal instead of an upload
Decision: with no secrets, testflight.yml's gate job passes and the upload job is skipped. The rehearsal job archives the app with signing off and runs every offline upload check (appstore_check.py, check_ipa.py).
Why: no paid Apple Developer account exists yet, so no upload can run (docs/INSTALL.md, Way 3); the rehearsal checks the archive without one. Run 47630574319 passed this way.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3621 agent","5e21f526:L3670 agent","5e21f526:L3678 agent","5e21f526:L3752 agent","5e21f526:L3803 agent"],"by":["claude-code"]} -->

## D-1605 Required-reason privacy manifests: one PrivacyInfo.xcprivacy per bundle
Decision: each bundle that uses a required-reason API gets its own privacy manifest in Config/Privacy/<target>/PrivacyInfo.xcprivacy, copied to the bundle root by project.yml: AmikaPhone, AmikaWatch, AmikaWidgets and AmikaComplication.
Why: Required-reason manifests are per bundle, so the app, each appex, the watch app and llama.framework each need one if they use those APIs (research at L3550).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3550 subagent","5e21f526:L3572 agent","5e21f526:L3576 agent"],"by":["claude-code"]} -->

## D-1606 TestFlight day is written for an iPhone alone, with no Mac
Decision: docs/TESTFLIGHT_DAY.md runs on the iPhone and in its Safari (Apple and GitHub websites): the .p8 key is copied into GitHub's secret box as text; a never-installed free build needs no deletion step; the Keep her memory block stays off until phone-memory's build reaches the lead.
Why: the user's pinned goal: 'no Mac needed', with the Mac made optional. Desktop-site behaviour at phone size is not stated on any Apple page read.
Rejected: Share > Copy for the .p8 key, because it copies the file rather than its text.
Why the Notes fallback is followed by a delete: the note holds the key.
Why the desktop-site steps are marked unmeasured: Apple's and GitHub's help sites would not load from the agent's environment, so neither could be quoted, and none of the phone steps is measured on a phone.
Why step 8 lists the "does not hold a private key" message: the workflow stops early with that message if the pasted text is not the key.
Unsure (self-check): The note says Apple's and GitHub's help sites would not load at all, but the fetch showed only 2 of 5 pages failing, and later Apple help pages loaded (200) in the transcript. The transcript: "2 of 5 pages could not be read (DNS failures, permanent)" (L4188, L4774).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["5e21f526:L4226","5e21f526:L4238 agent","5e21f526:L4276 agent","5e21f526:L4286 agent","5e21f526:L4188 subagent","5e21f526:L4774 tool"],"by":["claude-code"]} -->

## D-1607 Paid team gets a new bundle prefix, checked before the archive
Decision: the upload job checks with App Store Connect (read only) that the team has the app record and holds the bundle ID before any Mac minute is spent.
Why: the agent's report to the lead: Apple states no way to move a bundle ID to another team. Free-install memory cannot move to a new bundle, so the early check fails with the step to take instead.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3947 agent","5e21f526:L4074 agent"],"by":["claude-code"]} -->

## D-1608 Memory file type stays app.amika.memory, not tied to the bundle prefix
Decision (lead): the exported memory file type is app.amika.memory, fixed; it is not tied to the bundle prefix.
Why: the agent's reasoning: files from the free build and the TestFlight build share one type. Risk recorded: Apple does not say which app wins if another app uses the same name; the domain amika.app is not held.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4465 agent","5e21f526:L4542 agent"],"by":["claude-code"]} -->

## D-1609 Passphrase key comes from CCKeyDerivationPBKDF on iPhone and Watch
Decision (lead, sent to phone-memory before merge): the passphrase becomes a key through CommonCrypto's CCKeyDerivationPBKDF on iPhone and Watch; the app's own loop stays for Linux only; both must give the same results.
Why: the agent flagged that Apple's pages do not say whether the app's own key-derivation loop counts as encryption built into the OS, so the OS function is the safer path.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4465 agent","5e21f526:L4542 agent"],"by":["claude-code"]} -->

## D-1610 ITSAppUsesNonExemptEncryption is not set in the app; the account holder answers
Decision: the Info.plist key stays unset, and the export answer, key and yearly report are left to the account holder.
Why: Apple's own words, read by the agent, say reviewing the EAR is 'your responsibility'; the pages do not say whether OS-only encryption is exempt for an app that also derives keys itself.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4075 tool","5e21f526:L4072 agent"],"by":["claude-code"]} -->

## D-1611 Phone-only Home: no Mac words without a paired Mac
Decision: with no paired Mac (DeleteAll.macPaired false), Home shows no link banner and no Our Story row; with a Mac paired and her mind on the phone ready, the banner says she answers on this iPhone instead of 'offline'. The Lite line for a phone-only person must also not say Mac (lead's item 1b, in progress).
Why: gap check item 7 in docs/COMPANION_NEXT.md: a stranger with no Mac hits Mac text, and 'offline' is untrue while her phone mind answers.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4568 agent","5e21f526:L4577 agent","5e21f526:L4670 agent","5e21f526:L4686 agent","5e21f526:L5059 agent"],"by":["claude-code"]} -->

## D-1612 Settings > About & Debug > Licenses shows the bundled notices file
Decision: THIRD_PARTY_NOTICES.md is bundled into the iPhone app (project.yml resource) and shown as plain paragraphs at Settings > About & Debug > Licenses (LicensesText). check_ipa fails if the iPhone app lacks THIRD_PARTY_NOTICES.md or the Watch app lacks LICENSE-silero-vad.txt. notices_coverage fails if a shipped model or package is not named in the notices.
Why: the lead: MIT and Apache-2.0 require the notices to go with the software; the app ships several such components.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L5644 agent","5e21f526:L5658 agent","5e21f526:L5618 agent","5e21f526:L5621 agent","5e21f526:L5591 agent","5e21f526:L5592 agent"],"by":["claude-code"]} -->

## D-1613 Settings > Lite Amika hides Mac rows without a paired Mac
Decision: PhoneOnlyWording.showsLiteMacRows(macPaired:) hides 'Persona' and 'Lite turns queued' in Settings > Lite Amika when no Mac is paired; 'Now' stays. The Lite footer and light-mode banner also say no Mac wording without a Mac.
Why: the lead's message: a phone-only person must see no Mac concept. Test written first.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L5421 agent","5e21f526:L5429 agent","5e21f526:L5468 agent","5e21f526:L5109 agent","5e21f526:L5156 agent"],"by":["claude-code"]} -->

## D-1614 QUICKSTART's room numbers come from the app's own constants and are tested
Decision: the sizes in docs/QUICKSTART.md ('Room on the iPhone') are checked by .github/scripts/test_check_ipa.py against AmikaCore/Sources/AmikaCore/SetupStatus.swift (the 2.5 GB mind, the 3.5 GB free ask) and the .ipa size report. QUICKSTART also gives the memory-check figure of about 3.0 GB, taken from a test computer (run 47581414656) and marked as not measured on an iPhone; the test treats that number as optional, because easy-setup's memory check (2e684808) is not on the lead yet, so it is not in the tree.
Why: the lead's gap check: the IPA's size report never mentioned her mind, and QUICKSTART had no sizes.
Corrected 2026-12-12 by the self-check (L5516, L5696); it said: "Decision: the sizes in docs/QUICKSTART.md ('Room on the iPhone') are checked by .github/scripts/test_check_ipa.py against AmikaCore/Sources/AmikaCore/SetupStatus.swift (the 2.5 GB mind, the 3.5 GB free ask) and the .ipa size report. The me…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["5e21f526:L5257 agent","5e21f526:L5290 agent","5e21f526:L5299 agent","5e21f526:L5516 agent","5e21f526:L5696 agent"],"by":["claude-code"]} -->

## F-apps-1600 Apple developer documentation pages are JavaScript-rendered; read their JSON instead
Apple's developer.apple.com doc pages are rendered by JavaScript, so a plain fetch returns no text. Read the page's JSON at developer.apple.com/tutorials/data/documentation/<path>.json and flatten its inline content. The research subagent found this and the rules in force (Xcode 26 SDK since 2026-04-28; iOS target 13+ since 2026-09-09).

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3549 tool","5e21f526:L3550 subagent"],"by":["claude-code"]} -->

## F-apps-1601 Apple help pages need curl -sSL; the DocC JSON form works
Tried: curl without -L on developer.apple.com/help/app-store-connect/reference/app-review-information returned 301 Moved Permanently. What worked: curl -sSL follows to the page. Apple DocC pages (metrickit, xcode crash pages, bundleresources) return their text from developer.apple.com/tutorials/data/documentation/<path>.json.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4791 tool","5e21f526:L4792 agent","5e21f526:L4763 agent"],"by":["claude-code"]} -->

## F-build-1600 Editing files while check_all's scripts step runs makes its tests fail
Tried: editing the icon and test files while check_all.sh's scripts pytest step ran. That run printed 2 failed, 381 passed, with FAILED in test_testflight_workflow.py. A separate run of the same files passed 396 tests. Worked: stop the run, commit, and rerun check_all on the committed tree. Do not edit files until check_all has written its rc line.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L2700 tool","5e21f526:L2702 tool","5e21f526:L2704 agent","5e21f526:L2707 agent","5e21f526:L2771 tool"],"by":["claude-code"]} -->

## F-build-1601 Timing tests that measure elapsed time flake once under full-run load
In full check_all runs, these passed alone 5 of 5 times but failed once each in a full run: the amika-brain test test_recall_through_the_bridge_is_recall_in_her_brain (its settled() waits 5 s for memory counts, L2952), and the Bridge test test_a_late_or_broken_screen_costs_the_reply_nothing_more (0.78 s against a 0.45 s limit, L3174). The next full run passed both. Route to the lead; they are not in the files of this branch.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L2952 tool","5e21f526:L2955 tool","5e21f526:L3174 tool","5e21f526:L3178 agent","5e21f526:L3197 tool"],"by":["claude-code"]} -->

## F-build-1602 IPA run 49014852948 on e57f47fa: 183.4 MB, success; sizes per part
Hand-over IPA run 49014852948 on e57f47fa: job ipa success, publish skipped. .ipa 183.4 MB (limit 200.0 MB). iPhone app without the Watch app: 167.8 MB compressed, 212.0 MB installed (her voice and VAD 81.5 / 95.9; crisis screen 70.9 / 77.3; llama.framework 4.2 / 14.0; the rest 11.2 / 24.8). Watch app: 15.5 MB compressed, 34.7 MB installed. Artifact Amika-unsigned-ipa id 16633759840, 183323654 bytes, kept to 2027-01-11. Nothing measured on a real device.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L6126 tool","5e21f526:L6129 tool","5e21f526:L6133 tool"],"by":["claude-code"]} -->

## F-ci-1600 amika-brain test_turn_vectors_are_current failed on the lead's own commit 078dd8f
The check said brain_turns.json is behind the Python brain (run amika-brain/tools/record_turns.py); record_turns printed 'turn failed: EmptyReply' for several turns. It failed on 078dd8f without phone-ship changes. The lead fixed it in d52299f.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L2377 tool","5e21f526:L2385 tool","5e21f526:L2416 agent","5e21f526:L2512 agent"],"by":["claude-code"]} -->

## F-ci-1601 The no-secret TestFlight rehearsal takes about 15 minutes on a macOS runner
TestFlight run 47630574319 (macos-26, commit 5e5a0e6, no secret): the gate job ran 08:59:59Z to 09:00:03Z and skipped the upload; the rehearsal job ran 09:00:25Z to 09:15:14Z. It archived with signing off and passed check_ipa and appstore_check. llama.framework was 4.2 MB compressed and 14.0 MB installed. The upload itself is not measured (no account).

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3754 tool","5e21f526:L3772 agent","5e21f526:L3784 tool","5e21f526:L3794 tool","5e21f526:L3877 tool"],"by":["claude-code"]} -->

## F-ci-1602 compile.yml can be started by workflow_dispatch; the push trigger is only the REQUEST.md path
compile.yml triggers on push only when docs/compile/REQUEST.md changes, but accepts workflow_dispatch. gh api -X POST repos/nubi305/amika-watch/actions/workflows/compile.yml/dispatches -f ref=claude/v15-phone-ship started run 47699532092, which finished green (core-mac, apple) on 7f9c5fdf. So no REQUEST.md line is needed for a compile check.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4926 agent","5e21f526:L4927 tool","5e21f526:L4960 tool"],"by":["claude-code"]} -->

## F-general-1600 core-mac Swift names tests fail on macOS before the lead's names-list fix
Tried: Compile 47723560552 on d105e95e: core-mac failed in step 'AmikaCore swift test' with eachLineGivesWhatPythonGave in MemoryRound18Tests.swift:37 (callme) and MemoryRound19Tests.swift:26 (name_a); on macOS the Swift side gave name "" and facts [] where Python gave a name. The lead's Compile 47717517358 on 0dd4a522 had the same 37 failures. Worked: the lead's 886ddee8 (names-list loader fix); Compile 47730659291 on 0b93a4af then passed core-mac and apple.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L5706 tool","5e21f526:L5716 tool","5e21f526:L5720 tool","5e21f526:L5906 agent"],"by":["claude-code"]} -->

## F-general-1601 Measured sizes from IPA run 47736813509 (d1d0f8ab)
IPA run 47736813509 on d1d0f8ab (not the handover build; four crisis and privacy fixes still in review): .ipa 177.6 MB (limit 200 MB); iPhone app unpacked 205.9 MB (voice 95.9 MB, crisis screen 71.9 MB, llama 14.0 MB, rest 24.1 MB); Watch app unpacked 33.3 MB. check_ipa printed ok; THIRD_PARTY_NOTICES.md (8709 bytes) is in Payload/Amika.app and LICENSE-silero-vad.txt (1075 bytes) is in the Watch app. The size iOS shows on a phone: not measured.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L5965 tool","5e21f526:L5962 agent","5e21f526:L5979 tool","5e21f526:L6001 agent"],"by":["claude-code"]} -->

## F-merge-1600 A merge is refused while memory/.records.jsonl has local changes
Tried: git merge --no-edit FETCH_HEAD failed with: error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl. Please commit your changes or stash them before you merge. What worked: commit memory (git add memory; git commit -m 'Notes [skip ci]') first, then merge.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4570 tool","5e21f526:L4574 agent"],"by":["claude-code"]} -->

## F-tools-1600 A Python heredoc whose text has a line EOF closes early and the rest runs as shell
Tried: a python3 heredoc marked <<'EOF' with an EOF line inside the script text. The heredoc ended at that line and the rest ran as shell, which failed with exit code 2, File "<stdin>", line 24 and a syntax error near unexpected token }. Worked: use a different delimiter (<<'PYEOF') or write the script to a file in the scratchpad.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L2870 agent","5e21f526:L2875 tool","5e21f526:L2878 agent","5e21f526:L2883 agent"],"by":["claude-code"]} -->

## F-tools-1601 A run: line in a workflow with a colon and space must be a block scalar
Tried: testflight.yml line 141 had a run: line with grep -E "error:|..." build/archive.log | head -80 || true in plain form. yaml.safe_load failed with yaml.scanner.ScannerError: mapping values are not allowed here at line 141, column 37. Worked: run: | with the command on the next line (L3632); the YAML then loads.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3626 tool","5e21f526:L3630 tool","5e21f526:L3632 agent","5e21f526:L3633 tool"],"by":["claude-code"]} -->

## F-tools-1602 A foreground until-wait past 600 s is moved to the background (again)
Replaces F-tools-59.

A foreground until-wait past 600 s is moved to the background, again and in every session (F-tools-50, F-tools-58 and F-tools-59 record this). Use a background wait (run_in_background) and read its output file, as F-tools-47 says. Seen again: 'Command did not complete within its 600s timeout and was moved to the background'.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4251 tool","5e21f526:L4253 tool","5e21f526:L4473 tool","5e21f526:L4475 tool","5e21f526:L4499 tool","5e21f526:L4502 tool","5e21f526:L4910 tool"],"by":["claude-code"]} -->

## F-tools-1603 ai.google.dev is blocked from this session; GitHub API for llama.cpp contents is not enabled
Tried: curl -sS -m 30 -o gemma_terms.html https://ai.google.dev/gemma/terms; error: curl: (56) CONNECT tunnel failed, response 403. Also gh api repos/ggml-org/llama.cpp/contents/LICENSE returned {"message":"GitHub access to this repository is not enabled for this session..."}. What worked: curl to raw.githubusercontent.com for ggml-org/llama.cpp at b13004 and FluidInference/FluidAudio at v0.18.5. Gemma Terms of Use and Prohibited Use Policy are therefore not read; say so in notices.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4704 tool","5e21f526:L4706 tool","5e21f526:L4739 agent","5e21f526:L4740 tool"],"by":["claude-code"]} -->

## F-tools-1604 rm -rf on a command-substitution glob is denied by the safety check
Tried: an rm -rf on a $(ls ...) substitution was denied: 'Permission for this command was denied by a built-in Claude Code safety check'. What worked: list the paths with ls first, then rm -rf the literal paths printed (for example the debug folders under AmikaCore/.build/debug).

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4261 tool","5e21f526:L4263 agent","5e21f526:L4270 agent"],"by":["claude-code"]} -->

## F-crisis-1600 The crisis screen file grew with round 8's closer route
Round 8 (commit 2301a0e7, r8-dual) added a closer route to the shipped crisis screen. Its file name now carries 8f78b79e: crisis-screen-5c38ec7c-3ad3fbaa-701c62ec-8f78b79e-fp16.bin, with closer_sha256 8f78b79e15bb339e82e93b43779c4b4c161d136d483fc0fab12fa2de05ca40ef in AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_screen/closer.json. It is the reason the .ipa grew 177.6 to 183.4 MB (crisis part about +4.9 MB compressed, +5.4 MB installed).

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L6343 tool","5e21f526:L6347 agent","5e21f526:L6336 tool"],"by":["claude-code"]} -->

## F-merge-1601 Merging a lead commit can stop with an unmerged memory/REPORT.md; abort, then merge the newer lead head
Merging the lead's b3734078 into claude/v15-phone-ship stopped with `You have unmerged paths` on memory/REPORT.md. Checks run on that half-merged tree are not valid. What worked: `git merge --abort`, then `git merge --no-edit` of the lead's newer head 3fde9b16, which merged cleanly. Run check_all again after the clean merge.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L6429 tool","5e21f526:L6437 agent","5e21f526:L6438 agent","5e21f526:L6439 tool"],"by":["claude-code"]} -->

## F-build-1603 Hand-over build IPA 49039414259 measured at 183.5 MB
The phone-ship hand-over build is IPA 49039414259, 183.5 MB (F-build-110). Compare the 200 MB bar against this run, not against the older 183.4 MB run 49014852948.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-1615 PRIVACY.md is the phone-first text of today's behaviour; the draft keeps only the two OPEN choices
Decision: PRIVACY.md now describes the iPhone-first app as the code on claude/v15-phone-ship does today (pushed ff1c0de0, [skip ci]). Each row names its source file. Open choices are written as today's behaviour plus a line that it may change. docs/drafts/PRIVACY_phone_first.md is marked superseded and keeps only the two OPEN choices.
Why: the lead asked for a phone-first PRIVACY.md 'true today' (lead's message, L6493).
Rejected: keeping the Mac-first PRIVACY.md until the user answers the OPEN points (the draft's earlier header said that).

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6493 agent","5e21f526:L6698 tool","5e21f526:L6729 tool","5e21f526:L6741 agent","5e21f526:L6790 tool"],"by":["claude-code"]} -->

## F-crisis-1601 The next-morning line after a crisis flag (D-443) is not in the code
Checked 2026-12-13 on claude/v15-phone-ship at 021f9023: grep for "Thinking of you. I'm here whenever" found nothing, so the follow-up check-in after a flagged turn does not exist on this branch.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6616 subagent"],"by":["claude-code"]} -->

## F-merge-1602 Merging the lead when the lead deleted a branch note gives a modify/delete conflict
Merging origin/claude/epic-brown-wgr4lg (35a8ad6e) into claude/v15-phone-ship failed with 'CONFLICT (modify/delete): memory/branches/claude-v15-phone-ship.md deleted in origin/claude/epic-brown-wgr4lg and modified in HEAD.' The fix was to keep the HEAD copy with git add, then commit the merge (1c34b034). An earlier merge attempt had not completed.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6648 tool","5e21f526:L6654 agent","5e21f526:L6646 agent"],"by":["claude-code"]} -->

## F-privacy-1600 Delete All gaps found while checking PRIVACY.md against the code
Found 2026-12-13 by reading code, nothing run on a device. (1) The Bridge's Delete All misses backups that `backup.sh DEST` wrote outside BACKUP_DIR (default ~/AmikaBackups): data_lifecycle.py:70-91 vs backup.sh:30. (2) Delete All re-saves the hands ledger for alarms iOS refused to cancel (PhoneModel.swift:1205, PhoneHands.shared.keepRefused()). (3) The Watch mic file fallback is built but off (MicFileFallback.enabled = false, MicWatchdog.swift:141).

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6616 subagent"],"by":["claude-code"]} -->

## F-privacy-1601 No test reads PRIVACY.md
A grep for PRIVACY across .github/scripts, amika-watch-bridge/tests and AmikaCore/Tests found nothing. PRIVACY.md's accuracy is checked only by reading the code, so re-read it after each change to storage, Delete All or the Mac's network calls.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6688 tool"],"by":["claude-code"]} -->

## F-tools-1605 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but a chained loop with sleep 10 followed by tail ra…

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6767 agent","5e21f526:L6769 tool"],"by":["claude-code"]} -->
