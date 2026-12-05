---
title: State
type: state
through: "2026-12-05T03:14:13.384Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Pushed 9b7191e (code 71dfc45): thread Reply field .id(dynamicTypeSize) + height-held assertion; DynamicType drags slow with early stop. Home AX5 and Onboarding passed in run 47457820967. Sent to the lead. Next steps: - Wait for the lead's deciding run on 9b7191e; read AUDIT-THREAD-REPLY, AUDIT-EVIDENCE-SHIFT-ALL for wiring-thread and DynamicType timing/Pair reach; fix from that evidence; check_all; push [skip ci]; report

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-150 Lead: dispatch the deciding run on 9b7191e (code 71dfc45) and send the wiring-thread and DynamicType evidence; the next fix for wiring-thread 'Yes, 7 works.' and the Settings Pair Bridge reach waits on it.
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-125 Wait for the lead's deciding run on 9b7191e; read AUDIT-THREAD-REPLY, AUDIT-EVIDENCE-SHIFT-ALL for wiring-thread and DynamicType timing/Pair reach; fix from that evidence; check_all; push [skip ci]; report
- [ ] T-144 Lead: the lead merged 4e3f80a as 4223b525 and dispatched deciding run 47437996197 on it; the lead must send the bisect table and drift lines when it ends. Until then the agent does not push (the lead asked for no pushes), and the PhoneHome AX5 fix waits on that evidence.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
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
- `AmikaPhoneUITests/PhoneWiringUITests.swift`: testMarkDoneFromTheThreadScreen takes the Reply field's height before and after the audit and asserts it unchanged (pushed in 71dfc45).
- `AmikaPhoneUITests/DynamicTypeUITests.swift`: scroll drags are slow (press 0.05 s, velocity slow, hold 0.2 s); each direction capped at 64; a miss fails fast (pushed in 71dfc45; not measured at accessibilityXXXL).
- `AmikaPhoneUITests/AuditRules.swift`: the evidence step also records text field and text view frames before the audit, for AUDIT-EVIDENCE-SHIFT-ALL (pushed in 71dfc45).
- `AmikaPhone/Views/DigestWiringViews.swift`: ThreadScreen's Reply field is rebuilt on a dynamicTypeSize change (`.id(dynamicTypeSize)`), fixing the empty field growing during the audit (pushed in 71dfc45).
- `memory/.records.jsonl`: notes commits, pushed with 9b7191e.
- `memory/decisions.md`: lead merge 3141563 (as a8b7095) conflicted here; both sides' new decisions kept (D-248 to D-259 and the lead's), notes only.
- `memory/findings/apps.md`: merge 663f353 of the lead's 330770c; F-apps-30 is the XCTSkip note renumbered by hand.
- `docs/PHONE_HOME.md`: documents the chips layout, the opt-in bisect and run 47437996197's bisect result.

## Done (recent)
- [x] T-147 Pushed claude/v15-phone-amika to origin at 9b7191e (code 71dfc45, merged lead 3141563 as a8b7095) with [skip ci]; check_all exit 0 (ALL PASSED, 15 guards, AmikaCore 1489 tests in 242 suites). Head report sent to the lead.
- [x] Run 47457820967 (lead, on 8ea4dc20) passed Home AX5 and Onboarding; the PhoneHome AX5 fix is confirmed.
- [x] Run 47457820967 failed PhoneWiringUITests.testMarkDoneFromTheThreadScreen ('Contrast failed' on 'Yes, 7 works.', measured 6.66:1 yet still failing) and DynamicTypeUITests.testKeyTextsReachableAndNothingClippedAtLargestAccessibilitySize (iteration 1 failed after 1529.112 s with Pair Bridge unreached; iteration 2 passed in 1008.887 s).
- [x] T-148 Round pushed as a6b4f04 (code d64c7ff): chips laid out once with guard no_view_that_fits_on_iphone, bisect opt-in, scrollIntoReach single snapshot, Onboarding audit continues to its evidence plus AUDIT-EVIDENCE-SHIFT-ALL.
- [x] T-149 Notes pushed and head report sent to the lead (a6b4f04).
- [x] Merged the lead's 330770c into claude/v15-phone-amika as 663f353 (notes only on the lead's side); the note-id clash F-apps-29 was renumbered to F-apps-30.
- [x] Lead merged ac2a13e as 8ea4dc20 and dispatched deciding run 47457820967 (check_all exit 0 on the lead's side).
- [x] T-143 Merged lead 0d20f325 (honest-week); check_all exit 0 (AmikaCore 1486 tests in 241 suites; Bridge 3587 passed, 19 skipped).

## Open questions
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27. [as of 2026-12-03]
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that. [as of 2026-12-03]
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not decided (T-057). [as of 2026-12-04]
- User: T-003 vision route V1 or V2 (D-06) is still unasked; the agent must ask the user, per the notes. [as of 2026-12-04]
- Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20 (T-030).

## Key context
- [as of 2026-12-04] Gate before any push: `.github/scripts/check_all.sh > <log> 2>&1; echo exit=$?` and gate on that exit code, not a pipe (F-tools-16). Run in the background if it passes 600 s (F-tools-31, F-ci-21).
- Do not push while a macOS run is in progress (R-010). macOS jam rules (R-011): [skip ci] on intermediate pushes, dispatch ci.yml only for deciding runs.
- Lead's rule: keep the fix to one test so the run stays affordable. Push with [skip ci]; send the lead the head with what each fix rests on.
- Bash tool limit is about 120 s before a command moves to background (F-tools-34, F-tools-39) (also F-tools-31)
- Branch claude/v15-phone-amika: origin at 9b7191e (code 71dfc45); lead run 47457820967 was on 8ea4dc20. Lead merged 3141563 into this branch as a8b7095.
- Lead run 47437996197 was on 4223b525; its screenshots are in /tmp/claude-0/s/415220326351/scratchpad/r47437996197/shots (made by .github/scripts/screens_from_log.py).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Branches: claude/v15-phone-amika is the working branch (origin at a6b4f04 plus one local notes commit). Lead's run 47457820967 is on 8ea4dc20 (lead merged ac2a13e). claude/v15-design pushed at af0b2bb0; claude/v15-mac-brain pushed at 3ababe6 (lead merged b5abfdee, pushed 06a9143d); claude/v15-art-proof includes lead motion merge d801745 (also T-036).
- Lead's branch claude/epic-brown-wgr4lg was the source of the 3141563 merge (31 commits ahead when fetched).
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
