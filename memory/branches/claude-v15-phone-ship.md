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
