---
title: State
type: state
newest: 2026-12-02
---
# State

> About 2,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I'm still trying to reproduce the lead's intermittent failure. That test is `test_delete_all_with_a_reader_held_answers_fast_and_does_not_hold_up_other_requests`, and I haven't found the cause yet. So far: - **Merged the lead's branch** (`ff7c595`); the only conflict was `memory/STATE.md`, and I kept the lead's version. - **No reproduction yet.** The test file passed 5 times on its own and 25 times with 6 extra CPU hogs running. - **What I've ruled out by reading:** neither the storage nor the Delete All code changed in the lead's merge. `GET /ideas` reads entirely under the storage lock. No store's wipe step contains a sleep, a join or a timed wait. - **What I've ruled out by testing:** a small SQLite experiment with a reader held showed no wait for delete, VACUUM or the zero-wait checkpoint. - **Not ruled out:** the lead's two times are equal (both 6.2 s). That suggests the GET was queued behind the DELETE, which held the storage lock for about 5 s plus load. So something inside the wipe likely did hit SQLite's 5 s busy wait (the lead's case a), but I haven't seen which statement. - **Test now names the statement that waited.** On failure it lists every SQL statement slower than 0.25 s and dumps every thread's stack at 1.5 s. I checked this by putting the old bug back for one run: the failure named `PRAGMA wal_checkpoint(TRUNCATE)` at 5.01 s, with the stack from Delete All down to the checkpoint. The test change isn't committed yet. - **Running now:** the whole Bridge suite, 8 times in a row, with 4 CPU hogs running. A monitor will tell me when the first results are in. If a run fails, the new failure message should show which statement waited, and I'll fix that. If all 8 pass, I'll report case (a) or (b) as not measured to the lead. I'd still push the instrumented test, so the next failure, on the lead or in CI, points at the cause. Before pushing I'll run the judges (pytest, Swift, bandit).

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- (none)

## Next
- [ ] T-021 Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-007 After the usage reset (Dec 5 01:00 UTC): re-review story (3144dae) and lite (3133679) whose reviewers died; alive pushes 96c9aa5+26e582f; perf (skip clock + D-47), voice (3 blocking), context, alive-art, watch-interaction, crisis, studio, bridge-ops, ci-guards report; heart B5 follow-up; talkloop name-memory failure on the lead
- [ ] T-013 Then start phone-wiring, onboarding, watch-screens, resilience (briefs bffccd5) and streaming

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session 0f3b7068, 2026-12-02._
- [in progress] #1 RT fixes round 2

## Files
- (none)

## Done (recent)
- (none)

## Open questions
- (none)

## Key context
- (none)
