---
title: State
type: state
through: "2026-12-03T13:41:40.276Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The Pillow fix passed `check_all.sh` ("ALL PASSED") and is pushed, so the branch now matches the remote. The Intel run (47113700359) is still on its main "Measure" step, so the Look step hasn't started and there are no Intel Look numbers yet. When it finishes I'll send the lead the numbers, each marked measured or not measured. Then I'll set the Intel timeout from them (60 seconds is a placeholder until then), add the before/after numbers to `docs/PERF.md`, and start the one macOS app run.
- **Next action** (the librarian's reading at 2026-12-03 13:41): [in progress] Waiting for Intel Mac run 47113700359 to finish its Measure step and the Look step after it. Done: commit 2 (Look as her turn) and the Pillow CI fix are pushed to claude/v15-look-her, and check_all.sh passed. Next: collect the Intel Look numbers, send them to the lead, set the Intel VISION_TIMEOUT_INTEL from them, add before/after numbers to docs/PERF.md, then start one macOS app run.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-051 Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-076 [in progress] Intel run 47113700359 (intel-mac.yml on claude/v15-look-her) was on its Measure step at L721; the Look step runs after it. When the run ends, read the Look rows (first-word and look timings) with `gh api repos/nubi305/amika-watch/actions/runs/47113700359/jobs`, mark each number measured or not, and send the lead the numbers.
- [ ] T-081 Confirm the amika-brain and CI runs on the pushed head 47cfd6d pass; amika-brain run 47113686440 failed on commit 1 with `No module named 'PIL'`, and the Pillow install is the fix in 47cfd6d.
- [ ] T-082 After the Look numbers: set VISION_TIMEOUT_INTEL in setup-mac.sh (it is the placeholder "60") and the Swift .intelMac value from the measured numbers; add before/after numbers to docs/PERF.md; push; tell the lead.
- [ ] T-083 Dispatch ci.yml on claude/v15-look-her for the macOS app jobs, after the last push (push runs skip them, F-ci-19; a push cancels a dispatched run, F-ci-12). Wait for that run to finish before any push.
- [ ] T-064 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the…
- [ ] T-060 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the…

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
- `.github/workflows/amika-brain.yml`: line 39 now installs `pillow==13.0.0` (the Bridge's pin) for tools/look_check.py's test; pushed as 47cfd6d.
- `memory/STATE.md` and `memory/.records.jsonl`: notes checkpoint (49ab387) and the later notes commit, pushed with the branch.
- `amika-watch-bridge/bridge/schemas.py`: new `LookStreamRequest(LookRequest)` holds session_id and context for POST /look/stream; `LookRequest` is back to its original fields so /look's contract is unchanged; in 14041c4.
- `AmikaWatch/ViewModels/WatchViewModel.swift`: Look wiring (lookStillLooking replaces the old 10 s 'is it locked?' check). Compiled only in macOS CI; swiftc -parse passes.
- `AmikaPhone/Models/PhoneModel.swift`: lookAsHerTurn, calls only. swiftc -parse passes; not compiled.
- `AmikaCore/Sources/AmikaCore/LookTurn.swift`: LookTiming tooSlow line "I couldn't get a good look in time. Try again?" (matches the Bridge's LOOK_TOO_SLOW).
- `docs/LOOK.md`: explains Look as her turn (Watch to iPhone to POST /look/stream; her model sees the photo once, describer fallback; Watch waits longer than the Bridge).
- `setup-mac.sh`: VISION_TIMEOUT_INTEL="60" on Intel, a placeholder, not measured.

## Done (recent)
- [x] T-079 check_all.sh on amended commit 2 printed ALL PASSED, rc=0 (check3.log, L671) (also F-tools-16)
- [x] T-080 Pushed claude/v15-look-her: 14041c4 (Look as her turn, amended) and the notes commit at L692, while Intel run 47113700359 was still on Measure; then 47cfd6d (Pillow fix; check4 ALL PASSED rc=0) at L721 (also R-010)
- [x] amika-brain CI run 47113686440 on commit 1 failed with no PIL; fixed in 47cfd6d (see the Pillow finding).
- [x] Before the push: contract, look_turn and look_timing tests passed, 48 passed (L641); the first check_all run failed only on the contract test, then passed after the split.
- [x] Look step 1 (commit 1f0b526) pushed to claude/v15-look-her.
- [x] Intel run 47113700359 (intel-mac.yml, claude/v15-look-her, Look step included) dispatched after intel-look.yml returned 404.
- [x] docs/LOOK.md written.
- [x] T-077 Look as her turn, Watch and Phone side written and committed locally in 1241ff4 (not compiled; not pushed) (also F-voice-02)

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not yet decided.
- Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured.

## Key context
- Intel run 47113700359 (intel-mac.yml, claude/v15-look-her, dispatched by hand) runs on the GitHub macos-15-intel runner, not the user's Mac; its numbers are not measured on the user's Mac.
- intel-look.yml cannot be dispatched: `gh: Not Found (HTTP 404)`, because it is not on the default branch yet. intel-mac.yml runs the Look step instead (D-080) (also F-art-proof-01)
- Concurrency: intel-mac.yml uses group `intel-mac-${{ github.ref }}` and runs only on schedule and workflow_dispatch; ci.yml uses `ci-${{ github.ref }}` with cancel-in-progress true.
- amika-brain CI error: `ModuleNotFoundError: No module named 'PIL'` from tests/test_look_check.py (tools/look_check.py imports PIL).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Intel runner (GitHub macos-15-intel), not the user's Mac: run 46958678644 gave gemma3:4b load 16.6 s, first turn 112.4 s, later turns 7.7 to 11.6 s; all models on CPU.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" became "Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2796 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)" (self-check, L2219: "2796 passed, 19 skipped, 3 warnings in 249.69s (0:04:09)")
