---
title: State
type: state
through: "2026-12-03T19:23:49.514Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The Intel run's guard numbers are gone, so the guard is still not measured. The crisis step itself succeeded, but I had cancelled the rest of the run 47178126725 afterwards. GitHub then never stored that job's log: 20 tries over 10 minutes came back empty. To keep that from happening again, the crisis step now writes its output to a file. A new step after it uploads that file and the JSON results as a `crisis-guard` artifact, which survives a cancelled run. The workflow checks pass (208 tests). The lead has nothing new to merge. The full `check_all.sh` is running in the background now. When…
- **Next action** (the librarian's reading at 2026-12-03 19:23): [in progress] Full `check_all.sh` run (check3, background task b62hjpj67) after the workflow edit that uploads the `crisis-guard` artifact. Done so far: the crisis step writes its JSON and log to `$RUNNER_TEMP`, and the artifact step is in `.github/workflows/intel-mac.yml`. Remaining, in order: if it passes, commit, push with `[skip ci]`, dispatch the Intel run with `crisis=true`, cancel only after the artifact upload finishes, read the numbers from the artifact, then do the held-out score, write `docs/CRISIS.md`, and report to the lead.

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
- [ ] T-100 [in progress] Watch `check_all.sh` run in the background (task b62hjpj67), output in `/tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51ed/scratchpad/check3.log`, which ends with `exit=`. It gates the uncommitted `.github/workflows/intel-mac.yml` change.
- [ ] T-101 When check3 prints exit=0: commit intel-mac.yml, push `claude/v15-crisis-guard` with [skip ci], then dispatch intel-mac.yml with crisis=true on that branch. If the exit code is not 0, fix and rerun `.github/scripts/check_all.sh` with output to a log file, gating on its own exit code.
- [ ] T-102 Cancel the Intel run only after the crisis-guard artifact upload step has finished; then download the artifact and read the guard numbers from crisis-guard.json and crisis-guard.log.
- [ ] T-099 Then: score held-out at the end, write numbers into docs/CRISIS.md (guard section, two turns, open issues), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA
- [ ] T-103 Do not push while an Intel or macOS run is in progress (R-010); intermediate pushes carry [skip ci].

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
- `.github/workflows/intel-mac.yml`: the crisis step now tees its output to `$RUNNER_TEMP/crisis-guard.log` and writes `$RUNNER_TEMP/crisis-guard.json`, and a step after it uploads them as the crisis-guard artifact, because a cancelled run lost the log. Uncommitted.
- `tests/care_fakes.py` (in amika-watch-bridge): FakeScreen.start gained session=None, matching crisis.start's two-turn key, so test_streaming's stand-in screen does not raise. Uncommitted.
- `memory/STATE.md` and `memory/.records.jsonl`: notes checkpoint commits 964a5b6 and 2546b8a (memory only, [skip ci]) pushed to claude/v15-crisis-guard.
- `amika-watch-bridge/bridge/crisis.py`, `amika-watch-bridge/bridge/app.py`, `amika-watch-bridge/bridge/streaming.py`, `amika-watch-bridge/bridge/backstop.py`, `amika-watch-bridge/tools/crisis_guard_check.py`, `docs/CRISIS.md` (pushed 73d8cec with [skip ci]): two-turn screening via crisis.start(session=), reminder/note/quote/message framing, Intel crisis step.
- `amika-watch-bridge/tests/data/crisis_heldout.json` and `amika-watch-bridge/tools/score_heldout.py`: held-out set of 47 made-up lines (23 card, 24 not), committed alone as ba7d4a2 before any rule change.
- `amika-watch-bridge/tests/test_crisis_turns.py`, `amika-watch-bridge/tests/test_crisis_guard_check.py`, `amika-watch-bridge/tests/test_backstop.py`: tests for two-turn screening, held-out scoring, framed lines, and the crisis guard check tool.
- `AmikaCore/Sources/AmikaCore/CrisisBackstop.swift` (regenerated from bridge/backstop.py) and `AmikaCore/Tests/AmikaCoreTests/CrisisBackstopTests.swift`, `Fixtures/crisis_backstop.json` (framed_card 24, framed_no_card 24).
- `amika-watch-bridge/tools/get_guard_model.py`: handles SMALL_GUARD_MODEL and SMALL_GUARD_PIN; modelfile takes the pin.
- `amika-watch-bridge/tools/gen_backstop_swift.py`: also writes frameReplacement and framePatterns into the Swift copy.
- `runlogs/l.zip`: written (L450)

## Done (recent)
- [x] T-098 Intel run 47178126725 (gemma3:4b, crisis=true): the crisis step finished success, then the run was cancelled. Its log is gone (GitHub returned HTTP 404 `BlobNotFound`), so the guard's numbers are not measured.
- [x] Pushed 73d8cec with [skip ci] after check_all passed on the second run (exit=0, 1425 Swift tests, Bridge pytest green). It holds the backstop frames, two-turn screening, and the Intel crisis step.
- [x] Fixed the first check_all failure: `test_streaming.py::test_care_rides_on_the_last_event_with_and_without_a_screen` failed because the stand-in screen in tests/care_fakes.py still had the old start signature.
- [x] Pushed notes commits 964a5b6 and 2546b8a with [skip ci] (memory only) to claude/v15-crisis-guard.
- [x] Crisis step now saves its output to a file and uploads it as an artifact (uncommitted). .github/scripts pytest: 208 passed.
- [x] Intel crisis run 47178126725 dispatched with crisis=true (gemma3:4b); its result is not in yet.
- [x] Held-out crisis set (47 made-up lines) committed alone as ba7d4a2 before any rule change; first score card 6 of 23, false cards 3 of 24.
- [x] Framed reminder, note, quote and message wording now screened as his own words: framed card set 4 of 24 before, 24 of 24 after.

## Open questions
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question (T-057)?

## Key context
- Branch `claude/v15-crisis-guard`: pushed at 2546b8a, with 73d8cec, 964a5b6 and 2546b8a on it. The intel-mac.yml and tests/care_fakes.py edits are uncommitted.
- Intel run 47178126725 (gemma3:4b, crisis=true): crisis job 144509564572; cancelled after its crisis step; the job log and the run log zip are both empty.
- Dispatch: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/intel-mac.yml/dispatches -f ref=claude/v15-crisis-guard -f 'inputs[models]=gemma3:4b' -F 'inputs[crisis]=true'`.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
