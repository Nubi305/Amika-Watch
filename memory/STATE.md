---
title: State
type: state
through: "2026-12-05T08:58:30.821Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I'll be notified when check_all finishes.

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-147 Watch the 8 phone-first workers (sessions in scratchpad phone_workers.txt: phone-mind GMu3, phone-turn mcdo, phone-memory YjMQ, phone-eval izg3, phone-bakeoff GptxM, phone-pocket miWY, phone-hands jtYi, phone-ship RcmG); crisis-reach round 2 = docs/briefs/phone-crisis.md after round 1; deciding run 47485494026 (check-in 07:02 UTC): green -> ff main 0cc07275, then push the lead (held commits up to 48498344)
- [ ] T-158 [in progress] Read the `check_all exit` line in /tmp/claude-0/-home-user-Amika-Watch/fa7f166a-1004-526b-a080-876235eb439e/tasks/bmw09uvq4.output (check_all of the merged tree; bek28cb1g is only the wait on it). Do not start a second copy. On exit 0: push the merge commit and ec11536 (R-003), not during a running macOS job (R-010); reply to the lead with the commit id; then rerun the…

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
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).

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
- `.github/workflows/mind.yml`: app job paths fixed. The simulator app is now `build/dd-sim/Build/Products/Debug-iphonesimulator/Amika.app`, and the device app is found under `build/dd-ios/Build/Products` as `*-iphoneos/Amika.app`, because the Watch app is also named Amika.app. Every embedded framework and the app are ad-hoc codesigned before `simctl install`. Uncommitted, not pushed.
- `tools/mind/hf_reference_tokens.py`: new. Writes the Hugging Face reference fixture from the MindBench output and the tokenizer.json. Re-running it reproduces the fixture byte for byte (L1693). Uncommitted.
- `AmikaCore/MindLlama/Tests/MindLlamaTests/MindLlamaTests.swift`: token test rewritten as `eachRecordedTurnRendersAsOllamaAndTokenizesAsTheReference`. Text must be byte-equal to Ollama's; ids must equal the reference. 16 tests in 4 suites pass. Uncommitted.

## Done (recent)
- [x] Token bar closed on the lead's decision: render byte-equal to Ollama on 50/50; llama.cpp ids equal the Hugging Face reference on 50/50, Ollama on 0/50 (26–50 more tokens a turn); the local Ollama-split commit 86f0b29 was reverted, never pushed (F-mind-15). Committed in ec11536.
- [x] App run 47498404082 (5692162): fetch 152 s uncached, xcframework 71,788 KiB (ios-arm64 14,044, simulator 28,848, macos 28,888 KiB); AmikaPhone simulator build succeeded; the check step picked the Watch's Amika.app, fixed in ec11536 with an ad-hoc sign before install. Launch and device build not measured yet.
- [x] Merged the lead (5800f0f) into phone-mind; ipa.yml keeps the llama fetch and phone-ship's voice files.
- [x] Committed ec11536 locally (not pushed): MindLlama token test `eachRecordedTurnRendersAsOllamaAndTokenizesAsTheReference`, hf_reference_tokens.py, mind.yml app-job fix.
- [x] Merged the lead's 5800f0f into the phone-mind branch locally (merge commit with [skip ci], not pushed). Lead's guard test `.github/scripts/test_xcodegen_fetches_llama.py` passes 3 of 3 on the merged workflows.
- [x] MindLlama swift test passes 16 tests in 4 suites on the merged tree (after clearing the stale AmikaCore build).
- [x] Background check_all killed at L1802 for the merge; its result does not count. A fresh check_all runs on the merged tree (bmw09uvq4).
- [x] Token bar closed on the lead's decision, and reported to the lead (L1763): llama.cpp equals the Hugging Face reference on 50/50 turns; Ollama equals it on 0/50 and reads 26 to 50 more tokens per turn (call 0: 2,469 vs 2,443).
- [x] Undid the unpushed local commit 86f0b29 (`git reset -q HEAD~1`) and reverted the engine and test files (L1673). The branch is back at origin 5692162 with uncommitted changes.
- [x] MindLlama token test rewritten to the reference bar; 16 tests in 4 suites pass (L1682).
- [x] First check_all after the mind edits: `check_all exit 0` with `ALL PASSED` (L1748).
- [x] 924d7b3 [skip ci]: llama.xcframework fetch before every xcodegen in six workflows, the guard test, and the Linux $ORIGIN rpath. Quick check_all printed ALL PASSED (L1422).
- [x] Verified the Linux rpath fix: libllama.so RUNPATH is [$ORIGIN]; `swift test` in AmikaCore/MindLlama passes the library load with LD_LIBRARY_PATH unset. One issue remains, in eachRecordedTurnTokenizesAsOllamaFedGemma3 (MindLlamaTests.swift:60), in the suite that needs the fixture (L1359).
- [x] Decoded Ollama's token ids from run 47497508108's log (sha256 matched, 67337 bytes, prefix 2363 ids). Ollama 0.40.21, gemma3:4b (L1441).
- [x] T-155 Pushed db3e66b [skip ci] after check_all ALL PASSED (1527 tests in 248 suites): Delete All her prefix state, PhoneMind.swift, the llama.xcframework script with project.yml and ci.yml wiring, and the `_debug_info` fix.
- [x] T-149 Fixtures/ollama_tokens.json is in place: copied from the decoded run 47497508108 file (L1574). `env -u LD_LIBRARY_PATH PATH=/opt/swift/usr/bin:/usr/bin:/bin swift test` in AmikaCore/MindLlama passes 16 tests in 4 suites (L1579).
- [x] Pushed 5692162 ('Mind: run app'). Run 47498404082 (app, macOS) queued on it.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Lead branch claude/epic-brown-wgr4lg at 5800f0f ([skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-design at af0b2bb0.
- Run 47498404082: AmikaPhone simulator build with MindLlama linked succeeded; the app job then failed on `find build/dd-sim -name "Amika.app"` matching the Watch app. Launch and device build not measured.
- Stale SwiftPM build error in AmikaCore/MindLlama: `cannot find 'ModelKeep' in scope` and `cannot find 'Hands' in scope` (symbols exist). Fixed by removing the cached AmikaCore build products in AmikaCore/MindLlama/.build.
- MindLlama tests: cd AmikaCore/MindLlama && env -u LD_LIBRARY_PATH PATH=/opt/swift/usr/bin:/usr/bin:/bin swift test (unverified). AmikaCore tests need PATH=/opt/swift/usr/bin:$PATH and a background run.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- shellcheck is not on the PATH; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
