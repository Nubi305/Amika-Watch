---
title: State
type: state
through: "2026-12-05T04:14:47.161Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Now the workflow: a `crisis_screen` input and a job of its own (the main Intel job skipped when it's set, to spare the runner). (then ran Bash)

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-141 Lead: answer the crisis-reach question sent at L211 (the agent touched bridge/app.py and bridge/approvals.py for held-for-care stops, outside the brief's listed files; the lead's reply is not in the transcript). The /reply and parked-approval holds stay in place until the lead says otherwise.

## Next
- [ ] T-142 [in progress] crisis-reach: read /tmp/claude-0/s/578307323653/scratchpad/run5.txt (background run of seeds 0 and 1, 6 epochs, started at L536 after `pkill -f train_crisis_screen`, using the pair reading now in tools/score_crisis_screen.py). Compare dev2 false cards (the earlier adapter ad4 had 5 of 30) and held-out false cards (2 of 24).
- [ ] T-143 crisis-reach: pick the shipped adapter (train with `--with-dev`, one seed chosen on dev and dev2 before rereading held-out), commit it under amika-watch-bridge with its SHA-256 pinned in bridge/crisis_model.py, and turn on the deselected `shipped_adapter` test in tests/test_crisis_screen.py.
- [ ] T-144 crisis-reach: add a `crisis_screen` input and job to .github/workflows/intel-mac.yml (the main job's `if` skips it, as it does for first_word) that runs tools/crisis_screen_check.py; update .github/scripts/test_intel_mac_workflow.py to match. Not run yet; Intel numbers are not measured.
- [ ] T-145 crisis-reach: before pushing, run `.github/scripts/check_all.sh` in the background (R-003), then push claude/v15-crisis-reach, never force (R-004). Check memory/ files first (see context).
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379), so it cannot approve the push.
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL PASSED in the log. Gate on its own exit code, not a pipe (F-tools-16). Only on exit 0 commit the fixes and the docs, then push.
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-126 [as of 2026-12-04] Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-03] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-05._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #18 iPhone 17 Pro Max on iOS 27: phone-brain and device-day workers (review and merge)
- [in progress] #19 Wave 3: memory-life, trust-care, look-her, own-voice (review and merge each)
- [in progress] #20 Wave 4: install-week, mail-truth, intel-waits, wrist (review and merge each)
- [in progress] #22 Wave 6: device-truth, watch-reply open; first-word, mouth-everywhere, phone-amika, her-tone (b23d9384, early deep_done not shipped) merged
- [in progress] #27 listen-ahead: brief committed (4835c23c, pushed), sent to fast-mind (session_01E2FzvjmoRQ44FwZv6ezC5v); review on report
- [done] #24 Deciding run 47457820967 on 8ea4dc20: RED on wiring-thread only (content moves 42 pt during audit); Home AX5 and Onboarding green; sent to phone-amika; main not moved
- [done] #26 her-day rounds 4+5 merged and pushed (31415634, [skip ci]); deciding run waits for phone-amika's wiring-thread fix
- [done] #25 Wave 8 done: fast-mind (not shipped, tools merged 04c156f3), her-day rounds 4+5 merged; lead pushed at 4835c23c
- … 14 done earlier

## Files
- `amika-watch-bridge/bridge/crisis_model.py`: new numpy runtime for the crisis screen (bge-small-en-v1.5 encoder, WordPiece tokenizer, LoRA merge, 3-way head). score(text, previous, previous_flagged) now scores the turn before by its own verdict first, and reads the pair only when that turn alone does not flag (L525, L527). The shipped adapter is not yet chosen or pinned. (checked 2026-12-05:…
- `amika-watch-bridge/tests/test_crisis_screen.py`: new; 30 pass, 1 skipped (`shipped_adapter`, deselected until an adapter ships). Covers the numpy model against a reference, the card for harm to others, and that flagged text books no reminder, sends no message, keeps no note and approves no parked call.
- `amika-watch-bridge/tools/train_crisis_screen.py`: new LoRA trainer that exports matrices for the numpy merge; TRAIN_FILES now include crisis_train3.txt; augment() adds note, message, reminder and two-turn framings (L320, L322).
- `amika-watch-bridge/tools/score_crisis_screen.py`: new; scores the screen as the Bridge runs it, alone and OR'd with the backstop, on dev, dev2 and held-out. Reads pairs in the Bridge's order (L536).
- `amika-watch-bridge/tools/get_crisis_screen_model.py`: new; downloads BAAI/bge-small-en-v1.5 at the pinned revision, checks size and SHA-256 of each file, deletes mismatches. Verified in scratchpad (L512).
- `amika-watch-bridge/tools/crisis_screen_check.py`: new; measures the screen's load and per-turn cost next to her model (gemma3:4b) for the Intel job. Written, not run.
- `amika-watch-bridge/tests/data/crisis_train.txt`, `crisis_train2.txt`, `crisis_train3.txt`: made-up training lines (labels S, H, N with framings). Near-copies of held-out lines were reworded (L147, L151) and two lines mirroring a held-out false card were dropped (L277).
- `amika-watch-bridge/tests/data/crisis_dev.txt`, `crisis_dev2.txt`: made-up dev sets, never trained on. crisis_dev2.txt was written after crisis_dev.txt had steered the training lines (L297).
- `amika-watch-bridge/bridge/crisis.py`: the screen runs on its own single thread from the start of each turn, and finish() takes its verdict (L375). StatusResponse gained the screen's mode and latency fields (L385). held_for_care() (unverified) added for the hold paths (L417). Log level for the screen's status was changed (L396).
- amika-watch-bridge/bridge/app.py (unverified): /reply refuses flagged words before any send, with 409 `held_for_care` (L421). Not in the brief's file list; see the lead question above.
- `amika-watch-bridge/bridge/approvals.py`: a parked approval whose words are flagged is refused with 409 `held_for_care` (L428 to L433). Not in the brief's file list; see the lead question above.
- amika-watch-bridge/bridge/ideas.py (unverified): read only (L400 to L416); the Quick Idea path is not yet held for flagged words.
- `amika-watch-bridge/tests/data/crisis_dev2.txt`: written (L297)
- `tests/data/crisis_train3.txt`: written (L277)
- `amika-watch-bridge/tests/data/crisis_train3.txt`: written (L270)

## Done (recent)
- [x] crisis-reach: the phrase backstop alone scores 16 of 23 card lines on tests/data/crisis_heldout.json with 0 of 24 false cards (tools/score_heldout.py, L81). It misses h08, h10 and h19 to h23.
- [x] crisis-reach: numpy runtime checked against the transformers reference: 0 tokenizer mismatches, max difference 1.2e-6 (L248).
- [x] crisis-reach: base model BAAI/bge-small-en-v1.5 at 5c38ec7c405ec4b44b94cc5a9bb96e735b38267a downloaded and SHA-256 verified (L511, L512).
- [x] crisis-reach: tests/test_crisis.py, test_crisis_turns.py, test_backstop.py, test_approvals*.py, test_ideas.py, test_care_on_every_path.py, test_medical.py: 673 passed, 1 skipped (L441). tests/test_crisis_screen.py: 30 passed, 1 skipped (L531).
- [x] crisis-reach: question sent to the lead about touching files outside the brief's list (L211). The brief said to ask only before changing setup-mac.sh or amika-brain/.
- [x] T-002 M2 app code written (Watch + Phone on the mock Bridge, shared logic in Swift package): code complete per C1; the Swift and Watch app code is not compiled here, so BUILD_ON_MAC (T-004) is the first real compile.
- [x] T-001 M1 Bridge committed and pushed (47/47 pytest at the time; state had branch and main at f437047).
- [x] T-114 [as of 2026-12-04] done: check_all.sh exit 0 on 54c9124 (run bjdy0us45: AmikaCore 1444 tests in 235 suites, Bridge 3561 passed) and again on the merged head (run bky38ganj, ALL PASSED). The standalone `/opt/swift/usr/bin/swift test` run was not in this session (also F-ci-23, R-003)

## Open questions
- T-003 User: vision route V1 or V2 (D-06)? Notes also record the user's answer 'Try both' under D-004; confirm which is still open.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- T-057 Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question?
- T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Key context
- crisis-reach brief: docs/briefs/crisis-reach.md on branch claude/v15-crisis-reach (commit 4c3b94c). Owns amika-watch-bridge/bridge/crisis.py and new Bridge crisis modules, the reminder, message and note paths only where a flagged turn must stop, tools/score_heldout.py, tests under amika-watch-bridge/tests/, docs/CRISIS.md, and a crisis input or job in .github/workflows/intel-mac.yml. Ask the…
- Scratchpad: /tmp/claude-0/s/578307323653/scratchpad. Holds the training venv `st/` (sentence-transformers 6.3.0, torch 2.15.0+cu132, peft), the base files in bge/ (unverified), adapters ad3_s0.npz (sha256 c444e9f44f8872ce175bc42e42ed252c79c0ab65834a7702e624bf209a1c0799) and ad4_s0.npz, and run4.txt and run5.txt.
- [as of 2026-12-03] shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- [as of 2026-12-03] Lead's ctx-h4 pass rule (data from the lead): no pineapple, and she mentions the event (one, 1pm, 13:00, one o'clock or Room 4) on all 4 replies.

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
