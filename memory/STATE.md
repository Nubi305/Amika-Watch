---
title: State
type: state
through: "2026-12-05T10:11:08.867Z"
through: "2026-12-05T06:07:05.748Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I've answered crisis-reach's path question. The check is on its last step (Swift tests). I'll wait for it.
- **Last step**: Phone-first goal: report and plan in docs/PHONE_FIRST.md (F-phone-01..05); user said Ok; 8 workers started 06:06 UTC from 48498344. Deciding run 47474147288 timed out on the iPhone UI step; suite sharded (F-ci-84), deciding run 47485494026 running. Next steps: - Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC):…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-169 Lead: review the round 3 ci.yml crisis-screen step (its own commit on claude/v15-phone-ship) and say whether the ipa.yml run passes the 200 MB bar (lead's round 3 message, T-170).
- [ ] T-174 Lead: tell phone-ship when claude/epic-brown-wgr4lg is pushed; phone-ship then merges it and runs compile.yml. Held: the compile run (lead's correction, L1221).
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-170 [in progress] Wait for the background check_all run on the merged tree (task bdy2oo0yv; output /tmp/claude-0/-home-user-Amika-Watch/5e21f526-ba3e-5eef-9fb5-e0cc5268721b/tasks/bdy2oo0yv.output, ends with an `rc=` line; log /tmp/claude-0/s/763356630052/scratchpad/check5.log). Pytest part passed (3659 passed, 21 skipped); the AmikaCore swift test was still running at the end. Do not start a second copy. Do not push unless rc is 0. Wait with run_in_background, not a foreground until-loop (F-tools-50).
- [ ] T-167 Lead: score the round 2 blind set once more on the phone's fp16 file, after the vectors export in T-163 (the round 2 bar; the lead scores, the agent doesn't).
- [ ] T-172 After check5 rc=0: confirm memory/STATE.md changes (T-116), push claude/v15-phone-ship (HEAD 45cad49 with notes; use [skip ci] on intermediate pushes per R-011), confirm the push with `git ls-remote`.
- [ ] T-175 [blocked] On the lead's 'pushed' message: merge claude/epic-brown-wgr4lg, then push one commit that changes only docs/compile/REQUEST.md (add one line), WITHOUT [skip ci], to run compile.yml (D-333). It build-for-testing's AmikaPhone and AmikaWatch with every test target. Give the lead the run id, or say 'not compiled'. Do not dispatch ci.yml on this branch.
- [ ] T-173 Report to the lead: commits e5d37cc, the ci.yml crisis-step commit, merge 45cad49, and the check result. Give each part's size (voice 95,873,120 bytes; crisis 66,605,760 bytes; llama.framework; the .ipa total) against the 200 MB bar, and say 'not measured' for anything no run has shown. Also ask whether the earlier ipa.yml dispatch still stands, since the lead's correction only covered…
- [ ] T-166 Paste the drafted phone section (scratchpad /tmp/claude-0/s/578307323653/scratchpad/crisis_phone.md) into docs/CRISIS.md under 'On the iPhone'; then run check_all.sh to exit 0 before any push.
- [ ] T-176 Check testflight.yml after the merge: line 108 still runs `tools/mind/fetch_llama_xcframework.sh --official`, and a second `llama.xcframework` step is at line 122. Make it match the plain fetch in ipa.yml, with one fetch step per job.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus if they fail on Fable.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-164 Conform the phone screen to BrainCrisisScreen (BrainPhoneTurn.swift on origin claude/v15-phone-turn, read-only). The agent gives the verdict only; the lead wires Hands and tests that a flagged turn books nothing.
- [ ] T-162 Update the pinned SHA-256 in the Swift code to 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef (the rebuilt fp16 file; not yet shown as done), then re-run `swift test --filter CrisisScreenTests` in the background.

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
- `.github/workflows/ci.yml`: apple job has the crisis-screen step (`.github/scripts/build_crisis_screen.sh`, cached by its inputs) before xcodegen; its own commit for the lead's review (D-332); not pushed.
- `.github/scripts/test_check_ipa.py`: new test that the ci.yml crisis step runs before xcodegen; committed with the ci.yml step.
- `.github/workflows/ipa.yml`: merge 45cad49 keeps phone-mind's plain llama fetch (no --official) before xcodegen, plus phone-ship's voice and crisis-screen cache and build steps.
- `memory/decisions.md`: lead's merge conflict resolved by keeping both sides (45cad49).
- `memory/STATE.md`: Done lines restored; committed in the `Notes [skip ci]` commit.
- `.github/workflows/testflight.yml`: not changed yet; still has the `--official` fetch at line 108 and a second llama.xcframework step at line 122 (T-175).
- docs/CRISIS.md: 'The screen' section done; 'On the iPhone' still to write (draft in scratchpad).
- `.github/scripts/build_crisis_screen.sh`: builds the fp16 crisis file from the pinned bge base and the adapter, checks size and SHA-256, never commits the file.
- AmikaPhone/Services/PhoneCrisisScreen.swift: the app's loader for the crisis file; warmUp() reads it off main and logs the status only.
- AmikaPhone/AmikaPhoneApp.swift: calls PhoneCrisisScreen.warmUp() at launch.
- AmikaCore/Sources/AmikaCore/ModelFetch.swift: the crisis file is built in CI and never downloaded.
- AmikaCore/Tests/AmikaCoreTests/ModelFetchTests.swift: expects all bundled files but the crisis screen to be downloaded.
- PhoneModels/phone_models.json: crisis_screen entry bundled, built_by build_crisis_screen.sh, 66605760 bytes; 55 files.
- `.github/scripts/phone_models.py` and `.github/scripts/check_ipa.py`: built_by support; per-file size and SHA-256 check; part sizes printed.
- THIRD_PARTY_NOTICES.md and PRIVACY.md: crisis screen notice; model files row; Delete All keeps them by default.

## Done (recent)
- [x] T-171 Crisis-screen step added to ci.yml's apple job before xcodegen, in its own commit with test_check_ipa.py; scripts pytest 287 passed (L1132), 290 passed after the merge (L1186).
- [x] check_all run on the round 3 tree (b4tzp2hvz): rc=0, ALL PASSED, 1643 Swift tests in 266 suites (L1116).
- [x] check_all run 4 with the ci.yml step: rc=0, ALL PASSED, 1643 tests in 266 suites (L1163).
- [x] Merged lead a5ca805 into claude/v15-phone-ship at 45cad49: ipa.yml kept phone-mind's llama fetch and dropped the agent's --official copies; decisions.md kept both sides (L1168 to L1186).
- [x] check5 on the merged tree: pytest 3659 passed, 21 skipped (L1234); Swift tests still running at the end.
- [x] T-168 Crisis-reach branch at b944788 merged into claude/v15-phone-ship at ce62d53.
- [x] Round 3 committed at e5d37cc (crisis screen bundled, PhoneCrisisScreen, ModelFetch, phone_models, check_ipa, ipa.yml, build_crisis_screen.sh).
- [x] Answered crisis-reach's question on the screen file's bundle path (L1224).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open.
- `docs/briefs/listen-ahead.md`: brief for fast-mind's speculative end-of-turn work; sent to fast-mind, report pending (T-140)
- `docs/DECISIONS.md`: decisions log; D-06 vision route still open
- `docs/PLAN.md`: milestone plan (M1 Bridge done, M2 code complete, M2b and M3 next)
- `docs/BUILD_ON_MAC.md`: steps for the user to run swift test, xcodegen and xcodebuild test for both schemes on the Mac (T-004)
- `docs/briefs/mac-app.md`: brief for the native Mac app the desktop session builds under D-52
- `docs/briefs/CONTINUATIONS.md`: lists the stopped work restarted as -b branches on Fable
- `docs/briefs/dayinlife.md`: brief for the end-to-end day with Amika; Fable session dayinlife
- `docs/OPENAMIKA_ON_MAC.md`: study of OpenAmika on a Mac (done; findings in F-setup-02)
- `AmikaPhone/Views/HomeStageViews.swift`: Home header grouped in one padded container; composer placeholder its own wrapping Text (local, not pushed)
- `AmikaPhone/Views/PhoneViews.swift`: HomeStage minHeight so status chips start under the tab bar (local, not pushed)
- `AmikaPhoneUITests/PhoneHomeUITests.swift`: scrolls to top before look-window audits; HOME-CHIP check (local, not pushed)
- `docs/PHONE_HOME.md`: Home docs updated for the composer changes (local, not pushed)

## Done (recent)
- [x] T-051 desktop-c reached 18 of 18 Mac UI tests in run 47052876123 and its code is merged; only its notes commit f6978657 is not.
- [x] T-072 and T-127: Mac app Touch Bar item closed by the same desktop-c result (no longer blocked).
- [x] Lead pushed 4835c23c ([skip ci]): her-day rounds 4+5 (D-249..D-256, D-258) and the F-general-02 fix (SegmentStream reads tags first); fast-mind not shipped, gemma3:4b stays (D-263).
- [x] Deciding run 47457820967 on 8ea4dc20 was red on PhoneWiringUITests.testMarkDoneFromTheThreadScreen only (F-ci-82); main not moved; sent to phone-amika.
- [x] listen-ahead brief committed (4835c23c) and sent to fast-mind (session_01E2FzvjmoRQ44FwZv6ezC5v).
- [x] Lead at 419bea4 holds talkloop, alerts, redteam, listening, lab, heart, design, pairing and installer; the lead merged heart (D-49 verified; B5 follow-up), design f248378 with pairing 22904fb, installer c8870e9 and lab 698eb8f during the account limit (E178).
- [x] Lead merged lite and watch-interaction at 4bf6a56.
- [x] C1: OpenAmika-on-Mac study finished (docs/OPENAMIKA_ON_MAC.md); D-53 and D-54 recorded.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Branch claude/v15-phone-ship: HEAD 45cad49 (merge of lead a5ca805) on top of the ci.yml commit and e5d37cc; not pushed. Push only after check5 exits rc=0.
- Crisis file in the app: Amika.app/PhoneModels/voice/crisis/crisis-screen-5c38ec7c-3ad3fbaa-fp16.bin (folder reference from project.yml, built before xcodegen). 66,605,760 bytes; SHA-256 6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef. Parity on Linux release: 366 lines, 0 decisions differ, largest P(card) gap 0.0009.
- Voice 95,873,120 bytes plus crisis 66,605,760 bytes = 162,478,880 bytes before llama.framework. The .ipa size is not measured.
- Lead session: session_01E2Fzvjg9MPV57DYBrUApSA. Crisis-reach session: session_01E2FzvkFbWcPMVeTej6HUA2 (answered on the file path, L1224).
- Swift toolchain at /opt/swift/usr/bin (Swift 6.2.4), not on PATH. Python: `amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider .github/scripts/` (also F-build-03)
- Account weekly usage limit reset Dec 5 01:00 UTC; Opus runs again only if the notes show it (T-146, F-git-01).
- Account weekly usage limit reached about 17:40 UTC 2026-12-02; reset Dec 5 01:00 UTC. Opus sessions stopped; D-264 moved stopped work to Fable -b branches (E104, E177).
- Lead branch claude/epic-brown-wgr4lg at 4835c23c (pushed, [skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-phone-amika head a4ee68a; claude/v15-design at af0b2bb0.
- macos-15 runner image has only the 26.2 SDK (F-ci-83). The daily ci.yml schedule runs on the lead and can cancel a dispatched run (F-ci-66); don't dispatch a deciding run on the lead between about 06:00 and 07:00 UTC.
- Stop hook refuses to end a turn with unpushed commits (F-git-01).
- shellcheck is not on the PATH; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Account weekly usage limit reached about 17:40 UTC 2026-12-02; reset Dec 5 01:00 UTC. Opus sessions stopped; D-264 moved stopped work to Fable -b branches (E104, E177).
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
