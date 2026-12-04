---
title: State
type: state
through: "2026-12-04T17:02:16.297Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I pushed the test-isolation fix as **56ad879** and sent it to the lead for their next deciding CI run. check_all passed on it. - **What changed:** when a UI test launches the app with `-AmikaUITest`, the app now clears every notification left on the simulator. While open, it also shows no notification banner. Real launches are unchanged. - **Why:** four tests launch the app without that flag, and those launches book hourly and bedtime notifications that stay on the simulator. A banner could then drop over the app at the top of the hour during a later test. That is the probable cause of the…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-140 Lead: dispatch the deciding run on claude/v15-phone-amika at 56ad879 (pushed by the agent; the agent does not dispatch ci.yml). Its evidence (AUDIT-EVIDENCE-SHIFT, AUDIT-SYSTEM, full-size screenshots) is what the lead needs for run 47352586384's three failures.
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-035 [as of 2026-12-03] watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).

## Next
- [ ] T-142 Wait for the lead's message with the deciding run on 56ad879; then read AUDIT-EVIDENCE-SHIFT, AUDIT-SYSTEM, AUDIT-HOME-BEFORE/MOVED lines and the fullres-after / fullres-home-ax5-*-before screenshots (screens_from_log.py), fix from that evidence, check_all, push [skip ci], report the head
- [ ] T-127 [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-124 Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-116 Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-03] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 [as of 2026-12-03] Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 [as of 2026-12-03] Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-02._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #16 New wave: art-proof, seams, character, presence, motion (review and merge each)
- [in progress] #17 Her real art: rebuild the private pack with the fixed exporter and show one preview
- [done] #12 M7 handoff docs: README, PRIVACY, CHANGELOG, KNOWN_ISSUES
- [done] #14 Start the app-screen pieces after design/pairing/redteam/perf merge
- [done] #11 Launch dependent sessions after merges: streaming, alerts, installer, moments, red team
- … 7 done earlier

## Files
- `AmikaCore/Sources/AmikaCore/UITestIsolation.swift`: new in 56ad879 (D-236). The rule: under -AmikaUITest (exact match) clear pending and delivered notifications at launch, and show no foreground banner. Real launches unchanged.
- `AmikaCore/Tests/AmikaCoreTests/UITestIsolationTests.swift`: new in 56ad879; 3 tests for the test launch, a normal launch, and the exact-match flag.
- `.github/scripts/check_guards.py`: 56ad879 adds guard ui_tests_show_no_notification_banners (every willPresent in AmikaPhone asks UITestIsolation; a launch path clears). Guards: 14, no problems.
- `.github/scripts/test_check_guards.py`: 56ad879 adds 2 tests for the new guard; 65 passed.
- `AmikaPhone/Services/Notifications.swift` and `AmikaPhone/Services/HourlyClipRenderer.swift`: 56ad879 willPresent delegates return no presentation options under -AmikaUITest (via UITestIsolation).
- AmikaPhone/AmikaPhoneApp.swift (unverified) (AmikaNotifications.attach at launch, line 15): 56ad879 clears notifications under -AmikaUITest.
- `AmikaPhoneUITests/AuditRules.swift`: committed in 2991f82 (in 56ad879). For an element-less audit issue: AUDIT-EVIDENCE-SHIFT, AUDIT-SYSTEM, and a full-size screenshot after the audit. Evidence only, no rule widened.
- `AmikaPhoneUITests/OnboardingUITests.swift`: committed in 2991f82. The onboarding audit helper calls the AuditRules evidence before and after its audit.
- `AmikaPhoneUITests/PhoneHomeUITests.swift`: committed in 9ccd913 (pre-audit element list, screenshot, AUDIT-HOME-MOVED) and in 56ad879 with the rest of the evidence round.
- `memory/`: notes committed in 25dd2cf checkpoint and earlier; D-236 saved in memory/decisions.md.

## Done (recent)
- [x] T-141 Pushed claude/v15-phone-amika at 56ad879 (test isolation D-236 on top of audit evidence round 2991f82 and Home AX5 evidence 9ccd913). check_all exited 0 (1486 tests in 241 suites passed; Bridge 3587 passed, 19 skipped). Sent the head to the lead for the next deciding run. Do not dispatch ci.yml (also R-003, R-011).
- [x] T-128 9ccd913 pushed to claude/v15-phone-amika [skip ci]: Home evidence (pre-audit element list, screenshot, anchor frame before and after). check_all exited 0 on the merged tree (check_all4.log: Bridge 3587 passed, 19 skipped; Swift test run 1483 tests in 240 suites passed) (also F-tools-16).
- [x] Read the lead's deciding run 47352586384 on 1e23a4de (apple job 145108948920): apple 40 passed and 3 failed. Failures: OnboardingUITests testAFailedBridgeTestSaysWhyAndHowToFix, PhoneHomeUITests testEverythingReachableAndNothingClippedAtTheLargestTextSize, PhoneWiringUITests testMarkDoneFromTheThreadScreen. apple-watch, bridge, installers, latency and silero-vad passed (T-133).
- [x] Reported on run 47352586384: Home moved from y 305 to y 1625 during the audit; 'Yes, 7 works.' sat 42 pt lower in the failing run; no app cause found for the Test Connection contrast failure.
- [x] T-129 Pushed claude/v15-phone-amika commit 60fae55 (Home evidence prints, JournalView Our Story card style, docs/PHONE_HOME.md) with [skip ci]; sent the lead af21b7b for the next deciding run, noting JournalView.swift is outside the Home files and the Our Story change is not measured on macOS (also R-011).
- [x] Static check of notifications under `-AmikaUITest`: the app skips permission and scheduling under that flag; tests launched without it do book notifications (see the finding in the notes).
- [x] Notes merge: kept the lead's F-merge-10, renumbered mine F-merge-11, and reported the clashes to the librarian.
- [x] Committed notes as deb38ab [skip ci] (local). Merged origin/claude/epic-brown-wgr4lg as 0e31d6c (local); the note-id clash and STATE.md conflict were resolved by hand; a note-id clash was flagged with the librarian tool.

## Open questions
- (none)

## Key context
- Run 47352586384 on 1e23a4de: apple job 145108948920; log at /tmp/claude-0/s/415220326351/scratchpad/r47352586384/apple.log; screenshots via `python3 -I .github/scripts/screens_from_log.py`.
- Probable cause of the 47352586384 moved/covered screens, not shown: hourly notification banners from tests launched without -AmikaUITest (ArtProof, Design, Pet, FirstEvening) at :00; the thread test failed at 16:00:36 UTC. AUDIT-SYSTEM in the next run will show whether a banner was up.
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- shellcheck: `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Branches: claude/v15-phone-amika at 56ad879 (pushed). claude/v15-design pushed at af0b2bb0; claude/epic-brown-wgr4lg at 53eb4f0d per the lead. claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6. claude/v15-art-proof at a56191f (also T-036)
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Ollama.com is blocked on this PC, so no model can run here (F-tools-28).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
