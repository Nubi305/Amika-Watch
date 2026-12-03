---
title: State
type: state
through: "2026-12-03T16:53:19.937Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I committed and pushed the latest project-note updates; my branch head is now 100cebb. The commit holds notes only and carries `[skip ci]`, so it started no CI run. The Watch badge is still waiting on the lead: their Watch fix isn't pushed to their branch yet, and they'll send me the pushed head when it is.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.

## Next
- [ ] T-083 mail-truth: after the lead says the Watch Talk/stall fix landed, merge the lead, add the Digest badge/emptyNote to WatchViews.swift and the -AmikaUITestGmailDisconnected seed (sourceStatus gmail disconnected) to WatchViewModel.swift, check_all, push, dispatch ci.yml, read MailStatusUITests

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

## Files
- memory/ (notes): claude/v15-mail-truth head 100cebb, a notes-only commit with [skip ci] on top of 1c0783d; the two earlier notes commits (999c281, 2b7fe62) are also there.
- `setup-mac.sh`: mail_step rewritten in facb321 so the `&&`/`||` short-circuit lines are plain if/then. CI's shellcheck 0.9.0 flags SC2015 on the old line, which failed run 47123461781's bridge job.
- `bridge/moments.py` (in amika-watch-bridge/): morning brief template, context_line and _in_her_voice take a mail flag; with no mail connected it says 'No mail connected yet.' and her context says 'no mail account connected yet'. Committed as cc53a12; pushed with c86f80d.
- `tests/test_moments.py` (in amika-watch-bridge/): new test test_with_no_mail_connected_the_brief_claims_nothing_about_mail; file passes 35 tests; committed in cc53a12, pushed with c86f80d.
- `AmikaCore/Sources/AmikaCore/MailModels.swift`: DigestPush sourceStatus badges and noMailConnected; committed in 2112afc.
- `AmikaWatchUITests/MailStatusUITests.swift`: committed in 2112afc; expects 'Gmail disconnected' and no 'All caught up'; not compiled on Linux. Fails until the Watch badge is wired.
- amika-watch-bridge/bridge/config.py, messages.py, schemas.py: DIGEST_MODES is ("none", "mock", "live"), default none; NoMailFeed added; mock only when named (mail-truth, 1658342).
- amika-watch-bridge/.env.example and amika-watch-bridge/README.md: DIGEST_MODE=none default; 'Connect your mail' steps (1658342).

## Done (recent)
- [x] T-notes-100cebb mail-truth: notes committed and pushed as 100cebb with [skip ci] (no CI run). Lead's Watch fix was still unpushed at L783 (origin head 299253d).
- [x] AmikaCore `swift test` run directly on 2b7fe62 (Swift at /opt/swift/usr/bin): rc=0, 'Test run with 1392 tests in 219 suites passed', no failing lines. Sent to the lead.
- [x] Pushed claude/v15-mail-truth at c86f80d (morning brief cc53a12 plus notes) after check_all exit 0. Lead told.
- [x] T-084 mail-truth: pushed claude/v15-mail-truth at 90b9dfe after check_all.sh exit 0 (Bridge 2817 passed, 17 skipped; amika-brain 400 passed, 1 skipped; AmikaCore passed). Report sent to the lead.
- [x] T-SC2015 mail-truth: CI run 47123461781 failed at the bridge job's test_shellcheck_clean (SC2015 on setup-mac.sh line 920), so the apple and apple-watch jobs were skipped and MailStatusUITests never ran. Fixed in facb321 and pushed (head 999c281 then 1c0783d after notes). Lead told. check5 exit=0 with CI's shellcheck 0.9.0 on PATH: Bridge 2818 passed, 17 skipped; amika-brain 400 passed, 1…
- [x] Morning brief honesty (cc53a12, local): with no mail connected it says 'No mail connected yet.' instead of 'Nothing needs you yet.' The lead confirmed the wording (L630). check4 exit 0: Bridge 2818 passed, 17 skipped; amika-brain 400 passed, 1 skipped.
- [x] The lead asked for the SC2015 failure in CI run 47123461781 (setup-mac.sh line 920) to be fixed as an if/then/else and checked with shellcheck 0.9.0. Fixed in facb321 and pushed; the run's failure was not the expected Watch badge test, which never ran.
- [x] mail-truth committed locally as 1658342 on claude/v15-mail-truth (from detached HEAD at 69c3898), not pushed: default mail mode is none; setup-mac.sh mail step; README; fixtures; Swift mock and no-mail text. Then check runs: Bridge 2817 passed, amika-brain 400 passed, swift test passed (C1).

## Open questions
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? It is the user's decision; without it the Watch app has no free route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided.
- User: choose the vision route for Look, V1 or V2 (D-06).

## Key context
- Before a push: run `.github/scripts/check_all.sh` with `PATH=/tmp/claude-0/sc9/bin:$PATH` prepended (CI's shellcheck 0.9.0 venv, which has pyyaml). Save the output to a file and gate on the script's own `exit=`, not on a tail of it.
- check_all's Swift step can pass when `swift test` fails (it grepped the last 3 lines). Run the AmikaCore tests directly: `PATH=/opt/swift/usr/bin:$PATH swift test` from AmikaCore/, and read its exit code.
- Branch claude/v15-mail-truth: head 100cebb, pushed. Commits: 1658342 (mail-truth), cc53a12 (morning brief), c86f80d, facb321 (SC2015 fix), 999c281, 2b7fe62, 1c0783d (notes), 100cebb (notes, [skip ci]).
- Lead branch: origin/claude/epic-brown-wgr4lg head 299253d (merge of claude/v15-trust-care) at L783; the Watch fix 90abb8a7 is not on origin yet.
- The user's Mac is an Intel 2019 MacBook Pro with no Tahoe and Xcode 26.3 at most. The Intel runner (GitHub macos-15-intel) is not the user's Mac.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f. Lead motion merge d801745 is in it.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "The lead said to leave CI run 47123461781 alone; its MailStatusUITests failure is expected until the Watch badge is wired (L630)." became "The lead asked for the SC2015 failure in CI run 47123461781 (setup-mac.sh line 920) to be fixed as an if/then/else and checked with shellcheck 0.9.0. Fixed in facb321 and pushed; the run's failure was not the expected Watch badge test, whi…" (self-check, L671, L701: "Rewrite line 920 as an if/then/else. Then run the test with the same shellcheck CI uses")
- 2026-12-03: "mail-truth check1 and check2 exited 1 only at lint_plists: the python3 on PATH had no pyyaml. Fixed by installing pyyaml into /tmp/claude-0/sc/bin; check3 (bda5apeh2) started to confirm exit 0." became "Fixed by installing pyyaml into /tmp/claude-0/sc/bin; check3 finished with exit 0." (self-check, L556, L558: "exit=0")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
