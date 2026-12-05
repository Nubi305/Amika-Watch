---
title: State
type: state
through: "2026-12-05T00:55:39.932Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I committed the notes change but haven't pushed it. The lead asked for no pushes while their CI run 47457820967 is going, which wins over the hook's request to push. The branch is one notes-only commit ahead of GitHub. I'll push it once the lead sends the result.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-150 Lead: deciding run 47457820967 on 8ea4dc20 (the lead merged ac2a13e, which has the Home chips and DynamicType fixes, check_all exit 0). The agent does not push until the lead sends the result; the next Home AX5 and Onboarding fix waits on it.
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-125 Wait for the lead's deciding run on a6b4f04; read Home AX5 (chips fix), DynamicType pairBridge, and AUDIT-EVIDENCE-SHIFT-ALL / AUDIT-SYSTEM for Onboarding 'Test Connection'; fix from that evidence; check_all; push [skip ci]; report

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-144 Lead: the lead merged 4e3f80a as 4223b525 and dispatched deciding run 47437996197 on it; the lead must send the bisect table and drift lines when it ends. Until then the agent does not push (the lead asked for no pushes), and the PhoneHome AX5 fix waits on that evidence.
- [ ] T-147 Push the one notes-only commit on claude/v15-phone-amika (memory/.records.jsonl, ahead of origin by 1) together with the push above, with [skip ci]. The lead's run 47437996197 has ended and its results arrived, so the hold has lifted.
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-146 [as of 2026-12-04] Then run `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own (F-ci-21).
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check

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
- `memory/.records.jsonl`: notes-only commit made after a6b4f04 (local, ahead of origin by 1, not pushed) per the lead's no-push request.
- `memory/findings/apps.md`: merge 663f353 of the lead's 330770c. The lead's F-apps-29 (PhoneHome AX5 chips bisect) is kept; this session's XCTSkip note is renumbered F-apps-30 by hand.
- `AmikaPhoneUITests/DynamicTypeUITests.swift`: scrollIntoReach reads existence and frame in one main-actor snapshot (MainActor.assumeIsolated) to fix the lazy-row race; pushed in a6b4f04, not compiled here.
- `AmikaPhoneUITests/OnboardingUITests.swift`: after a recorded audit failure, prints the before and after element positions, then stops with a private AuditFailed error (not XCTSkip); pushed in a6b4f04.
- `AmikaPhoneUITests/AuditRules.swift`: describeElementless also calls printShiftAll after a failed audit; pushed in a6b4f04.
- `AmikaPhone/Views/PhoneViews.swift`: status chips are an if/else on typeSize.isAccessibilitySize (stacked at xLarge and up, side by side below), replacing the ViewThatFits; pushed in a6b4f04.
- `.github/scripts/check_guards.py`: new guard no_view_that_fits_on_iphone (15 guards, no problems); pushed in a6b4f04.
- `.github/scripts/test_check_guards.py`: tests for no_view_that_fits_on_iphone and for ui_snapshot_on_main_actor inside MainActor.assumeIsolated (69 pass); pushed in a6b4f04.
- `AmikaPhoneUITests/PhoneHomeUITests.swift`: testBisectTheElementlessClippedTextAtTheLargestTextSize is opt-in via TEST_RUNNER_AMIKA_HOME_BISECT=1; pushed in a6b4f04.
- `docs/PHONE_HOME.md`: documents the chips layout, the opt-in bisect and run 47437996197's bisect result (2 issues at accessibilityXXXL with chips, 0 with chips hidden).

## Done (recent)
- [x] T-144 Lead: the lead merged 4e3f80a as 4223b525 and dispatched deciding run 47437996197 on it; the lead must send the bisect table and drift lines when it ends. Until then the agent does not push (the lead asked for no pushes), and the PhoneHome AX5 fix waits on that evidence.
- [x] T-148 Round pushed as a6b4f04 (code d64c7ff): chips laid out once with guard no_view_that_fits_on_iphone, bisect opt-in, scrollIntoReach single snapshot, Onboarding audit continues to its evidence plus AUDIT-EVIDENCE-SHIFT-ALL.
- [x] T-149 Notes pushed and head report sent to the lead (a6b4f04).
- [x] Merged the lead's 330770c into claude/v15-phone-amika as 663f353 (notes only on the lead's side); the note-id clash F-apps-29 was renumbered to F-apps-30.
- [x] Lead merged ac2a13e as 8ea4dc20 and dispatched deciding run 47457820967 (check_all exit 0 on the lead's side).
- [x] T-143 Merged lead 0d20f325 (honest-week); check_all exit 0 (AmikaCore 1486 tests in 241 suites; Bridge 3587 passed, 19 skipped).
- [x] #12 M7 handoff docs: README, PRIVACY, CHANGELOG, KNOWN_ISSUES.
- [x] Read run 47437996197's apple job evidence: bisect pinned the element-less clipped text at AX5 to the status chips (ViewThatFits copy in the tree); Onboarding 'Test Connection' contrast measured 17.00:1 and still failed the element-less audit.

## Open questions
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-04] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not decided (T-057).
- [as of 2026-12-04] Lead: T-003 vision route V1 or V2 (D-06) is still unasked of the user; the agent must ask the user, per the notes.
- Lead: T-030 decide whether an Intel Mac sets TALK_TIMEOUT_S=20.

## Key context
- [as of 2026-12-04] Gate before any push: `.github/scripts/check_all.sh > <log> 2>&1; echo exit=$?` and gate on that exit code, not a pipe (F-tools-16). Run in the background if it passes 600 s (F-tools-31, F-ci-21).
- [as of 2026-12-04] Do not push while a macOS run is in progress (R-010). macOS jam rules R-011: [skip ci] on intermediate pushes, dispatch ci.yml only for deciding runs.
- Lead's rule: keep the fix to one test so the run stays affordable. Push with [skip ci]; send the lead the head with what each fix rests on.
- [as of 2026-12-04] Toolchain: `/opt/swift/usr/bin/swift`, toolchain 6.2.4; PATH=/opt/swift/usr/bin:$PATH used for AmikaCore tests. Full AmikaCore run passed 1239 tests in 192 suites before the lead merge (F-ci-21).
- [as of 2026-12-04] Bash tool limit is about 120 s before a command is moved to background (F-tools-34); check_all is about 600 s (F-tools-31).
- Run 47437996197 screenshots: .github/scripts/screens_from_log.py output in /tmp/claude-0/s/415220326351/scratchpad/r47437996197/shots.
- [as of 2026-12-04] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Branches: claude/v15-phone-amika is the working branch (origin at a6b4f04 plus one local notes commit). Lead's run 47457820967 is on 8ea4dc20 (lead merged ac2a13e). claude/v15-design pushed at af0b2bb0; claude/v15-mac-brain pushed at 3ababe6 (lead merged b5abfdee, pushed 06a9143d); claude/v15-art-proof includes lead motion merge d801745 (also T-036).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is in `claude/v15-art-proof`.
- Branch claude/v15-phone-amika: origin head d209387 (last push); local commits include the notes-only commit on memory/.records.jsonl and the current round's changes. Lead's run 47437996197 was on 4223b525.

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
