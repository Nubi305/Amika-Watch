---
title: State
type: state
through: "2026-12-04T00:33:03.512Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The fourth Intel run, 47220818431, finished but still gave no guard numbers: - **Small guard:** Ollama answered its first judgement with an error (HTTP 500) and gave no reason. - **llama-guard3:1b:** about 8 minutes in, one judgement took longer than 120 s. That timeout ended the whole check and lost the turns it had already measured. - **granite3-guardian:2b:** never started. I've changed the check tool so the next run can't lose everything that way: - An error now carries Ollama's reason with it. - If Ollama errors on the request for log-probabilities, the judgement is tried once without…
- **Next action** (the librarian's reading at 2026-12-04 00:33): [in progress] Running the full `check_all.sh` suite in background (task bbhr7whhm, log check6.log) on the new commit that hardens `tools/crisis_guard_check.py`, its tests, and the workflow's Ollama log tail. Finished: the commit, and 9 passing tests. Remaining, in order: read the check6 result; if it passes, push `claude/v15-crisis-guard` with `[skip ci]`, including the unpushed notes commits 3992726 and e71883d; then dispatch a fifth Intel run (`intel-mac.yml`, crisis=true) and watch its crisis step.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-099 [as of 2026-12-03] Then: write the guard numbers into docs/CRISIS.md (guard section and the not-measured line), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA
- [ ] T-104 Dispatch the fifth Intel run (intel-mac.yml, ref claude/v15-crisis-guard, models gemma3:4b, crisis=true). Read each guard's notices as they appear (gh api repos/nubi305/amika-watch/check-runs/$J/annotations) and judge them against the bar. Run 47220818431 posted only the small guard's notice, so the other two guards are not measured yet. Cancel a run only once its annotations are readable…
- [ ] T-105 [as of 2026-12-03] Still open, off this list (see context): T-001, T-002, T-003, T-004, T-005, T-006, T-007, T-008, T-010, T-011, T-012, T-013.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-03] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 [as of 2026-12-03] Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 [as of 2026-12-03] Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 [as of 2026-12-03] Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 [as of 2026-12-03] Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-007 [as of 2026-12-03] After the usage reset (Dec 5 01:00 UTC): re-review story (3144dae) and lite (3133679) whose reviewers died; alive pushes 96c9aa5+26e582f; perf (skip clock + D-47), voice (3 blocking), context, alive-art, watch-interaction, crisis, studio, bridge-ops, ci-guards report; heart B5 follow-up; talkloop name-memory failure on the lead
- [ ] T-013 [as of 2026-12-03] Then start phone-wiring, onboarding, watch-screens, resilience (briefs bffccd5) and streaming

## Files
- `.github/workflows/intel-mac.yml`: crisis step now prints the tail of Ollama's own log (`$RUNNER_TEMP/ollama-crisis.log`) before the process list, so a 500's reason is visible; timeout stays 55 minutes (commit made, unpushed).
- `amika-watch-bridge/tools/crisis_guard_check.py`: a judgement or first word over 30 s (JUDGE_LIMIT_S) counts as late and the check goes on; a 500 on log probabilities is retried once without them; errors carry Ollama's reason; each guard has a 720 s budget (GUARD_BUDGET_S), reporting what it measured; a timed-out judgement is no longer counted as within the wait (commit made, unpushed).
- `tests/test_crisis_guard_check.py`: 9 tests, all pass, including the 500 retry, the stalled guard and the budget (commit made, unpushed).
- `memory/STATE.md`, `memory/decisions.md`, `memory/INDEX.md`, `memory/.records.jsonl`, `memory/ARCHIVE.md`, memory/findings/*.md (unverified): notes committed locally as 3992726 and e71883d (`[skip ci]`), unpushed.
- `docs/CRISIS.md`: committed earlier with the held-out score and framings; the guard section and the not-measured line still wait for a run with notices.
- `amika-watch-bridge/tests/care_fakes.py`: FakeScreen.start gained session=None to match crisis.start's two-turn key (f796a6c).

## Done (recent)
- [x] T-103 Pushed claude/v15-crisis-guard with the notes commit in the L886 push, which succeeded. Run 47195853564 had already completed (L890 shows it as completed), so the wait condition was met. The transcript does not name commit 54dd2e3 directly. (L886, L887)
- [x] Intel run 47220818431 (head e22db85, crisis=true) finished success, but only the small guard posted a notice: its first judgement got HTTP 500. llama-guard3:1b hit httpx.ReadTimeout and ended the check; granite3-guardian:2b never started. No guard numbers.
- [x] Committed the crisis guard tool fix so a failing or stalled guard no longer loses the other numbers; 9 tests pass.
- [x] Notes committed locally as 3992726 and e71883d with [skip ci]; not pushed.
- [x] [as of 2026-12-03] Intel run 47195853564 ended cancelled at GitHub's 2-hour job limit with no guard numbers. Its crisis step reached its own 40-minute limit before any guard finished, so no results file was written and no notice was posted (L809, L812, L823).
- [x] [as of 2026-12-03] Committed 8f10a6a locally: the crisis check posts each guard's numbers as notices as it goes, the labelled set is optional, the Intel crisis step gets 55 minutes; docs/CRISIS.md updated; the tool's 5 tests pass (L850, L861, L866).
- [x] [as of 2026-12-03] Held-out crisis set scored at the end with tools/score_heldout.py: 16 of 23 card lines caught by the backstop alone, 0 of 24 false cards (before: 6 of 23, 3 false).
- [x] [as of 2026-12-03] Fixed the first check_all failure: `test_streaming.py::test_care_rides_on_the_last_event_with_and_without_a_screen` failed because the stand-in screen in tests/care_fakes.py still had the old start signature.
- [x] [as of 2026-12-03] Lead branch 2197acc merged locally into claude/v15-crisis-guard as 5a3c4ee; note id clashes kept and flagged to the librarian.

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question (T-057)?

## Key context
- Branch claude/v15-crisis-guard: origin holds the notes commit pushed with [skip ci] at L886 (after the Intel run dispatch's earlier branch state). Local commits not pushed: 3992726, e71883d, then the crisis tool fix.
- Intel run 47220818431: ref claude/v15-crisis-guard, head e22db85, gemma3:4b, crisis=true, success. Crisis step ran 12 min (22:50:01 to 23:01:54 UTC), job 144662270429. Its one notice: `crisis guard small` with error `HTTPStatusError: Server error '500 Internal Server Error' for url 'http://127.0.0.1:11434/api/generate'`. Ollama version 0.40.19.
- Intel run 47195853564 (earlier): crisis step hit its 40-minute limit, job hit `The job has exceeded the maximum execution time of 2h0m0s`. Crisis step durations: run 47178126725 12 min, run 47185957325 31 min, run 47195853564 40 min.
- Held-out set: backstop alone 16 of 23 card lines, 0 of 24 false cards. Misses h08 and h10 (self-harm as someone else's words or a status) and h19 to h23 (harm to others, which the backstop does not cover). The set was read once mid-way, so it is not fully unseen.
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2; mem-h2 invented on every reply.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Re-read per Talk on run 47008121945 era: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-04: "Branch claude/v15-crisis-guard: origin at 205c308 (pushed with [skip ci]). Local commits not pushed: 3992726, e71883d, then the crisis tool fix." became "Branch claude/v15-crisis-guard: origin holds the notes commit pushed with [skip ci] at L886 (after the Intel run dispatch's earlier branch state). Local commits not pushed: 3992726, e71883d, then the crisis tool fix." (self-check, L887, L955: "branch 'claude/v15-crisis-guard' set up to track 'origin/claude/v15-crisis-guard'.")
- 2026-12-03: "[in progress] Intel run 47195853564 (gemma3:4b, crisis=true, branch claude/v15-crisis-guard, head 205c308) is running. A background watcher (task b512whx39, output at /tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51e…" was dropped (self-check, L809, L812: "Intel run 47195853564 ended cancelled at GitHub's 2-hour job limit with no guard numbers.")
- 2026-12-03: "Then: score held-out at the end, write numbers into docs/CRISIS.md (guard section, two turns, open issues), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA" became "Then: write the guard numbers into docs/CRISIS.md (guard section and the not-measured line), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA" (self-check, L669, L670, L686, L703, L769: "Then: score held-out at the end, write numbers into docs/CRISIS.md (guard section, two turns, open issues), setup-mac.sh only if a guard meets the bar; check_a…")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
