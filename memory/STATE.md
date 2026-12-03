---
title: State
type: state
through: "2026-12-03T18:30:54.075Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: check_all is still running in the background, so I'm holding off on file edits until it finishes. When it passes I'll push with `[skip ci]` and dispatch the Intel crisis step. Where things stand: - **Step 1 (done, committed alone as ba7d4a2):** I wrote a held-out set of 47 made-up lines (23 should get the card, 24 shouldn't). The backstop as it was, reading only the last turn, caught **6 of 23** and showed **3 cards by mistake out of 24**. With the reminder path added it catches 8 of 23. - **Step 2:** The backstop now reads reminders and to-do or calendar entries as his own words ("remind me…
- **Next action** (the librarian's reading at 2026-12-03 18:30): [in progress] Waiting for the background `check_all.sh` run (log at /tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51ed/scratchpad/check1.log, which ends in `exit=`) to finish, using Monitor with an until-loop since the `sleep` was blocked. Once it passes: commit the remaining edits (`bridge/crisis.py`, `bridge/app.py`, `bridge/streaming.py`, the new tests, `tools/crisis_guard_check.py`, `.github/workflows/intel-mac.yml`), push to `claude/epic-brown-wgr4lg` with `[skip ci]`, then dispatch `intel-mac.yml` with `crisis=true` for the three-guard measurement.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-087 Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-098 Wait for Intel run 47178126725 crisis step (crisis_guard_check.py); cancel the run after that step; no push while it runs
- [ ] T-099 Then: score held-out at the end, write numbers into docs/CRISIS.md (guard section, two turns, open issues), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA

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
- amika-watch-bridge/tests/test_crisis_turns.py: new; two-turn screening tests and held-out scoring tests with the backstop alone and a fake guard (50 passed, L323).
- amika-watch-bridge/tests/test_crisis_guard_check.py: new; tests tools/crisis_guard_check.py against a fake Ollama (4 passed, L254).
- amika-watch-bridge/tools/crisis_guard_check.py: new; the Intel crisis step's tool, 30 turns in pairs per guard with gemma3:4b, prints a markdown table.
- amika-watch-bridge/bridge/crisis.py: two-turn screening (PAIR_WINDOW_S, session=), SMALL_GUARD_PIN and its prompt, _SPECIAL also strips <start_of_...> and <end_of_...> tokens, Delete All clears the held pairs.
- amika-watch-bridge/bridge/backstop.py: framePatterns read reminder, note, quote and message wording as his own words via FRAME_AS; doctor-past and movie exceptions; curly-apostrophe goodbye fix.
- amika-watch-bridge/tests/test_backstop.py: framed-line tests and the iPhone-copy check (462 passed with test_crisis and test_reminders, L160).
- amika-watch-bridge/tools/gen_backstop_swift.py: also writes frameReplacement and framePatterns into the Swift copy.
- AmikaCore/Sources/AmikaCore/CrisisBackstop.swift: regenerated; 2 frames, 79 phrases, 17 exceptions (L149).
- AmikaCore/Tests/AmikaCoreTests/CrisisBackstopTests.swift: framePatterns count check and remindersNotesAndMessagesAreReadAsHisOwnWords test.
- AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_backstop.json: added framed_card (24) and framed_no_card (24); card and no_card unchanged.
- amika-watch-bridge/bridge/app.py and amika-watch-bridge/bridge/streaming.py: crisis.start now passes session= only (args only, per the brief; wrist is editing these files).
- amika-watch-bridge/tools/get_guard_model.py: handles SMALL_GUARD_MODEL and SMALL_GUARD_PIN; modelfile takes the pin.
- .github/workflows/intel-mac.yml: new crisis step (continue-on-error, 40 min timeout) and a crisis input default false; workflow tests 8 passed (L272, L276).
- amika-watch-bridge/tests/data/crisis_heldout.json and amika-watch-bridge/tools/score_heldout.py: committed alone as ba7d4a2, 47 made-up lines (23 card, 24 not).
- docs/CRISIS.md: held-out set section (ba7d4a2); the Intel guard section is not written yet.

## Done (recent)
- [x] Held-out crisis set (47 made-up lines) committed alone as ba7d4a2 before any rule change; first score card 6 of 23, false cards 3 of 24 (L102).
- [x] Framed reminder, note, quote and message wording now screened as his own words: framed card set 4 of 24 before, 24 of 24 after (L128, L135).
- [x] Backstop changes checked: test_backstop, test_crisis and test_reminders 462 passed, 1 skipped (L160); the original lists still pass (195 of 195, 0 of 152).
- [x] Two-turn screening in bridge/crisis.py; tests/test_crisis.py and test_backstop.py 453 passed, 1 skipped (L295); test_crisis_turns 50 passed (L323).
- [x] Intel crisis step added to .github/workflows/intel-mac.yml, input off by default; YAML parses and workflow tests 8 passed (L265, L272, L275).
- [x] Mid-way held-out score: card 13 of 23, false cards 0 of 24 (L160).
- [x] Answered: Lead: after T-085's numbers, does the reading-ahead ship? It depends on the Talk-mid-read-ahead timing and the held-out being within 0.04 of D-081. Measured: it ships (D-087 mac-brain, reported to the lead). The reading-ahead question is answered: the now-settled order and idle reading ahead were measured (Intel run 47140042458, character run 47140047956, held-out 0.667/0.663 within…
- [x] Filled the measured numbers into amika-brain/amika_brain/persona/README.md and docs/CHARACTER.md (1a33dca8, local).

## Open questions
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question (T-057)?

## Key context
- Gate before any push: run `.github/scripts/check_all.sh` to a log file and take its own exit code, not a pipe (F-tools-16). Then run `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own, because check_all's Swift step may pass a failing test (F-ci-21, the lead's fix a95a8e59 is not on origin yet).
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- Lead's ctx-h4 pass rule (data from the lead): no pineapple, and she mentions the event (one, 1pm, 13:00, one o'clock or Room 4) on all 4 replies.

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
