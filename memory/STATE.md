---
title: State
type: state
through: "2026-12-05T00:23:16.595Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: check_all is running on the round: - the chips fix and its guard; - the opt-in bisect; - the Onboarding evidence changes; - the DynamicType race fix. I'll push and report when it exits 0.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-125 [as of 2026-12-04] Wait for the lead's deciding run on 7106be9; read AUDIT-HOME-DRIFT, AUDIT-HOME-BISECT(-ISSUE) and AUDIT-DT-CLIPPED auditType/detail lines in the apple job; fix from that evidence; check_all; push [skip ci]; report
- [ ] T-148 [in progress] check_all is running in the background (task b9dw65h8i, log /tmp/claude-0/s/415220326351/scratchpad/ca3.log, exit line `exit=`) on this round: chips moved off ViewThatFits with a guard (no_view_that_fits_on_iphone), the bisect made opt-in (TEST_RUNNER_AMIKA_HOME_BISECT=1), Onboarding evidence (AUDIT-EVIDENCE-SHIFT, AUDIT-MEASURED, AuditFailed in place of XCTSkip), and the DynamicType scrollIntoReach snapshot via MainActor.assumeIsolated. Gate on the exit code, not a pipe; do not start a second copy.
- [ ] T-149 [blocked] Once check_all exits 0: push with [skip ci] and send the lead the head with what each fix rests on. Blocked on the check_all exit code.
- [ ] T-147 Push the one notes-only commit on claude/v15-phone-amika (memory/.records.jsonl, ahead of origin by 1) together with the push above, with [skip ci]. The lead's run 47437996197 has ended and its results arrived, so the hold has lifted.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-144 Lead: the lead merged 4e3f80a as 4223b525 and dispatched deciding run 47437996197 on it; the lead must send the bisect table and drift lines when it ends. Until then the agent does not push (the lead asked for no pushes), and the PhoneHome AX5 fix waits on that evidence.
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-146 [as of 2026-12-04] Then run `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own (F-ci-21).
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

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
- `docs/PHONE_HOME.md`: documents the status chips laid out once by text size (not ViewThatFits), the opt-in bisect with TEST_RUNNER_AMIKA_HOME_BISECT=1, and run 47437996197's bisect result (2 issues at accessibilityXXXL with the chips, 0 with only the chips hidden).
- `.github/scripts/test_check_guards.py`: added tests for no_view_that_fits_on_iphone and for ui_snapshot_on_main_actor passing inside MainActor.assumeIsolated; 69 pass.
- `.github/scripts/check_guards.py`: new guard no_view_that_fits_on_iphone, added to CHECKS; 15 guards, no problems.
- `AmikaPhone/Views/PhoneViews.swift`: status chips are an if/else on typeSize.isAccessibilitySize (stacked at xLarge and up, side by side below), replacing the ViewThatFits that left an unchosen copy in the tree.
- `AmikaPhoneUITests/PhoneHomeUITests.swift`: testBisectTheElementlessClippedTextAtTheLargestTextSize now opt-in via TEST_RUNNER_AMIKA_HOME_BISECT=1 (swiftc -parse ok).
- `AmikaPhoneUITests/AuditRules.swift`: describeElementless also calls printShiftAll after a failed audit; syntax-checked.
- `AmikaPhoneUITests/OnboardingUITests.swift`: audit stops with a private AuditFailed error after a recorded failure (replacing a wrong XCTSkip); syntax-checked.
- `AmikaPhoneUITests/DynamicTypeUITests.swift`: scrollIntoReach reads existence and frame in one main-actor snapshot to fix the lazy-row race (D-170 retry still covers it); syntax-checked, check_guards clean.
- `memory/.records.jsonl`: notes-only commit on claude/v15-phone-amika, one commit ahead of origin and not pushed; goes out with the next push.

## Done (recent)
- [x] Read run 47437996197's apple job evidence: bisect pinned the element-less clipped text at AX5 to the status chips (ViewThatFits copy in the tree); Onboarding 'Test Connection' contrast measured 17.00:1 and still failed the element-less audit.
- [x] Lead merged 4e3f80a as 4223b525; deciding run 47437996197 finished and its results were sent.
- [x] T-145 check_all on the three evidence probes exited 0: ALL PASSED, 1489 tests in 242 suites, 14 guards (log /tmp/claude-0/s/415220326351/scratchpad/ca2.log).
- [x] Pushed 7106be9 (code 6eb0a4c): Home AX5 evidence round (drift watch, section bisect under -AmikaHideHomeSection, issue type and detail prints).
- [x] T-123 [as of 2026-12-04] check_all.sh on the three Home fixes: exit 0, ALL PASSED (run bup7w5075, log /tmp/claude-0/s/415220326351/scratchpad/check_all.log). Committed b99f71b and pushed d209387 (also F-tools-16).
- [x] T-143 Merged lead 0d20f325 (honest-week); check_all exit 0 (AmikaCore 1486 tests in 241 suites; Bridge 3587 passed, 19 skipped).
- [x] #12 M7 handoff docs: README, PRIVACY, CHANGELOG, KNOWN_ISSUES.
- [x] [as of 2026-12-04] Merged lead 6b4f1d6 into claude/v15-phone-amika as 303fcd5 [skip ci]; the lead's run 47417221050 (7ac16341) was green except PhoneHome AX5.

## Open questions
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-04] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not decided (T-057).
- [as of 2026-12-04] Lead: T-003 vision route V1 or V2 (D-06) is still unasked of the user; the agent must ask the user, per the notes.
- Lead: T-030 decide whether an Intel Mac sets TALK_TIMEOUT_S=20.

## Key context
- Branch claude/v15-phone-amika: origin head d209387 (last push); local commits include the notes-only commit on memory/.records.jsonl and the current round's changes. Lead's run 47437996197 was on 4223b525.
- [as of 2026-12-04] Gate before any push: `.github/scripts/check_all.sh > <log> 2>&1; echo exit=$?` and gate on that exit code, not a pipe (F-tools-16). Run in the background if it passes 600 s (F-tools-31, F-ci-21).
- Lead's rule: keep the fix to one test so the run stays affordable. Push with [skip ci]; send the lead the head with what each fix rests on.
- [as of 2026-12-04] Do not push while a macOS run is in progress (R-010). macOS jam rules R-011: [skip ci] on intermediate pushes, dispatch ci.yml only for deciding runs.
- [as of 2026-12-04] Toolchain: `/opt/swift/usr/bin/swift`, toolchain 6.2.4; PATH=/opt/swift/usr/bin:$PATH used for AmikaCore tests. Full AmikaCore run passed 1239 tests in 192 suites before the lead merge (F-ci-21).
- [as of 2026-12-04] Bash tool limit is about 120 s before a command is moved to background (F-tools-34); check_all is about 600 s (F-tools-31).
- Run 47437996197 screenshots: scripts .github/scripts/screens_from_log.py output in /tmp/claude-0/s/415220326351/scratchpad/r47437996197/shots.
- [as of 2026-12-04] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Branches: claude/v15-design pushed at af0b2bb0; claude/epic-brown-wgr4lg lead at 53eb4f0d; claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain pushed at 3ababe6 (lead merged b5abfdee, pushed 06a9143d); claude/v15-art-proof includes lead motion merge d801745 (also T-036).
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is in `claude/v15-art-proof`.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
