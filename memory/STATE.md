---
title: State
type: state
through: "2026-12-05T10:58:57.620Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I merged the lead's latest branch (0578bd7) and pushed (head c750318). The macOS compile check never ran, because this session refused it. That means the iPhone app, the Watch app and their test targets are still not compiled. - **Merge and tests:** only the notes conflicted. I took the lead's `memory/STATE.md` as it was, because merging both copies had doubled its task numbers. The full local check passed on the merged tree (1,661 Swift tests, all passed). The push used `[skip ci]`. - **Compile check refused:** to start it, the lead's method is a push that adds one line to…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-175 User: allow one push from this session (a commit changing only docs/compile/REQUEST.md, one added line, WITHOUT [skip ci]) or add that line on claude/v15-phone-ship yourself. Until then compile.yml never runs and the iPhone app, Watch app and their test targets stay not compiled (also D-333)
- [ ] T-173 User: say whether to dispatch ipa.yml on claude/v15-phone-ship at c750318 (the dispatch was refused by this session's permission check, L1266; the lead also declined to start it). Until then the .ipa size and its parts stay not measured against the 200 MB bar.
- [ ] T-169 Lead: review the round 3 ci.yml crisis-screen step (its own commit on claude/v15-phone-ship) and say whether the ipa.yml run passes the 200 MB bar (lead's round 3 message, T-170).
- [ ] T-178 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-180 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-177 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-179 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.

## Next
- [ ] T-181 [blocked] On the user's approval (or the REQUEST.md line added on claude/v15-phone-ship by someone else): push one commit that changes only docs/compile/REQUEST.md (add one line), WITHOUT [skip ci], to run compile.yml (D-333). It build-for-testings AmikaPhone and AmikaWatch with every test target. Give the lead and user the run id, or say 'not compiled'. Do not dispatch ci.yml on this branch. The file is unchanged; the write was refused at L1376.
- [ ] T-182 [blocked] Report the size of each part against the 200 MB bar once an ipa.yml run exists: voice 95,873,120 bytes; crisis 66,605,760 bytes; llama.framework; the .ipa total. Say 'not measured' for anything no run has shown. The dispatch on claude/v15-phone-ship at c750318 waits on the user (see Waiting on).
- [ ] T-166 Paste the drafted phone section (scratchpad /tmp/claude-0/s/578307323653/scratchpad/crisis_phone.md) into docs/CRISIS.md under 'On the iPhone'; then run .github/scripts/check_all.sh to exit 0 before any push.
- [ ] T-176 Check testflight.yml: line 108 still runs `tools/mind/fetch_llama_xcframework.sh --official`, and a second `llama.xcframework` step is at line 122. Make it match the plain fetch in ipa.yml, with one fetch step per job.
- [ ] T-167 Lead: score the round 2 blind set once more on the phone's fp16 file, after the vectors export in T-163 (the round 2 bar; the lead scores, the agent doesn't).
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-172 [in progress] Confirm memory/STATE.md changes (T-116) were pushed with the notes commit 7dc8e33 and the compile/merge commit c750318; confirm each push with git ls-remote origin claude/v15-phone-ship (unverified). Use [skip ci] on intermediate pushes per R-011.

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
- `docs/compile/REQUEST.md`: NOT changed. The one-line append and the push were refused at L1376; the file is the trigger for compile.yml (D-333) and needs one added line.
- `memory/STATE.md`: the lead's copy restored at c750318 (a union merge had doubled its task lines, L1358).
- `memory/decisions.md`, `memory/findings/build.md`, `memory/findings/merge.md`, `memory/findings/tools.md`: merged with the lead's 0578bd7 in dee345d, both sides kept (L1339); pushed.
- `memory/.records.jsonl` and the other notes: committed with [skip ci] at 7dc8e33 and c750318.
- `.github/workflows/ci.yml`: apple job has the crisis-screen step (`.github/scripts/build_crisis_screen.sh`, cached by its inputs) before xcodegen; its own commit for the lead's review (D-332); pushed in the branch, not dispatched.
- `.github/scripts/test_check_ipa.py`: test that the ci.yml crisis step runs before xcodegen; committed with the ci.yml step.
- `.github/workflows/ipa.yml`: keeps phone-mind's plain llama fetch (no --official) before xcodegen, plus phone-ship's voice and crisis-screen cache and build steps.
- `.github/workflows/testflight.yml`: not changed yet; still has the `--official` fetch at line 108 and a second llama.xcframework step at line 122 (T-176).
- docs/CRISIS.md: 'The screen' section done; 'On the iPhone' still to write (draft in scratchpad).
- `.github/scripts/build_crisis_screen.sh`: builds the fp16 crisis file from the pinned bge base and the adapter, checks size and SHA-256, never commits the file.
- AmikaPhone/Services/PhoneCrisisScreen.swift: the app's loader for the crisis file; warmUp() reads it off main and logs the status only. crisis-reach will use its shared instance (L1224, L1291).
- AmikaPhone/AmikaPhoneApp.swift: calls PhoneCrisisScreen.warmUp() at launch.
- PhoneModels/phone_models.json: crisis_screen entry bundled, built_by build_crisis_screen.sh, 66605760 bytes; 55 files.
- `.github/scripts/phone_models.py` and `.github/scripts/check_ipa.py`: built_by support; per-file size and SHA-256 check; part sizes printed.

## Done (recent)
- [x] T-170 check_all on the merged 45cad49 tree: rc=0, ALL PASSED, 1644 Swift tests in 266 suites (L1243); pytest 3659 passed, 21 skipped earlier (also F-tools-50)
- [x] Pushed claude/v15-phone-ship with the notes commit 7dc8e33 (L1250) (also T-116, R-011)
- [x] T-174 Lead pushed 0578bd7 (F-build-75 UI-test fix, compile.yml, crisis-reach and phone-pocket merged); merged into dee345d (L1340).
- [x] Merge of lead 0578bd7: check_all rc=0, 1661 Swift tests in 270 suites, ALL PASSED (L1383). Pushed c750318 with [skip ci] (L1386).
- [x] Round 3 reported to the lead (L1273, L1279); lead has round 3 and is merging 7dc8e33 into its branch (L1322).
- [x] T-168 Crisis-reach branch at b944788 merged into claude/v15-phone-ship at ce62d53.
- [x] T-171 Crisis-screen step added to ci.yml's apple job before xcodegen, in its own commit with test_check_ipa.py; scripts pytest 287 passed (L1132), 290 passed after the merge (L1186).
- [x] check_all run on the round 3 tree (b4tzp2hvz): rc=0, ALL PASSED, 1643 Swift tests in 266 suites (L1116).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)
- T-177 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- T-180 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Key context
- Branch claude/v15-phone-ship: head c750318 (merge dee345d of lead 0578bd7, then the lead's STATE.md). Pushed; nothing uncommitted. Earlier pushes: 7dc8e33 (notes), 45cad49 merge.
- Lead branch claude/epic-brown-wgr4lg at 0578bd7 (F-build-75; compile.yml added). Lead session session_01E2Fzvjg9MPV57DYBrUApSA; crisis-reach session session_01E2FzvkFbWcPMVeTej6HUA2.
- Stop hook refuses to end a turn with unpushed commits (F-git-01).
- Account weekly usage limit reached about 17:40 UTC 2026-12-02; reset Dec 5 01:00 UTC. Opus sessions stopped; D-264 moved stopped work to Fable -b branches (E104, E177).
- Lead branch claude/epic-brown-wgr4lg at 4835c23c (pushed, [skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-phone-amika head a4ee68a; claude/v15-design at af0b2bb0.
- shellcheck is not on the PATH; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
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
