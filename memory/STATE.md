---
title: State
type: state
through: "2026-12-04T02:48:04.894Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The fifth Intel run (47238028079) gave no guard numbers either. This time the cause is clear: the crisis step took 28 minutes, which pushed the job past GitHub's 2-hour limit. A job that times out keeps neither its log nor its notices; only a job that finishes keeps them, as run 4 did. I've pushed the notes. I also moved the crisis measurement into a job of its own in `intel-mac.yml`, with its own runner and a 75-minute limit. The main job goes back to exactly what it was before the crisis step was added. The full test suite is running on that change now. If it passes, I'll push with `[skip…
- **Next action** (the librarian's reading at 2026-12-04 02:48): [in progress] Waiting for the background full test run (task b6q2q05rr, check7.log) on the local commit that moves the crisis guard into its own `crisis-guard` job in `.github/workflows/intel-mac.yml`. The notes commits are already pushed. If the run passes, push the branch with `[skip ci]` and dispatch the sixth Intel run with `inputs[crisis]=true`; then save its annotations and log when it ends.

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
- [ ] T-104 [in progress] check_all is running in the background (task b6q2q05rr, log `/tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51ed/scratchpad/check7.log`) on the local commit that moves the crisis guard into its own `crisis-guard` job in `.github/workflows/intel-mac.yml`. If it passes: push with `[skip ci]`, then dispatch the sixth Intel run (`intel-mac.yml`, ref claude/v15-crisis-guard, models gemma3:4b, crisis=true). If it fails, fix the workflow first.
- [ ] T-106 After the sixth run dispatches, read each guard's notices on the crisis-guard job (gh api repos/nubi305/amika-watch/check-runs/$J/annotations) and judge them against the bar. Cancel a run only once its annotations are readable (D-143). Do not push while it runs (R-010).
- [ ] T-099 [as of 2026-12-03] Then: write the guard numbers into docs/CRISIS.md (guard section and the not-measured line), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA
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
- `.github/workflows/intel-mac.yml`: the crisis guard now runs as its own `crisis-guard` job (condition inputs.crisis, continue-on-error, timeout 75 minutes, its own runner). The main job is back to its steps from before the crisis step (main job timeout stays 120). Committed locally with [skip ci]; not pushed; check_all running.
- `memory/` (STATE.md, decisions.md, INDEX.md, .records.jsonl, ARCHIVE.md, findings): notes pushed to origin as a49ab36 after run 47238028079 ended; no code change in them.
- `tests/test_crisis_guard_check.py`: 9 tests, all pass; pushed at 11c3424 with run 47238028079.
- `amika-watch-bridge/tools/crisis_guard_check.py`: a judgement or first word over 30 s counts as late and the check goes on; a 500 on log probabilities is retried once without them; errors carry Ollama's reason; each guard has a 720 s budget (GUARD_BUDGET_S). Pushed at 11c3424.
- `docs/CRISIS.md`: committed earlier with the held-out score and framings; the guard section and the not-measured line still wait for a run with notices.
- `amika-watch-bridge/tests/care_fakes.py`: FakeScreen.start gained session=None to match crisis.start's two-turn key (f796a6c).

## Done (recent)
- [x] Intel run 47238028079 (head 11c3424, crisis=true) ended cancelled at GitHub's 2-hour job limit with no guard numbers. Its crisis step ran 28 minutes (00:44:07 to 01:12:06 UTC) inside the main job, which started 00:41:39; the run's only annotation was the timeout line, and the job log returned HTTP 404 BlobNotFound.
- [x] Notes pushed to origin as a49ab36 after run 5 ended (L1114).
- [x] check_all passed on 11c3424 (exit 0, L1070); branch pushed with [skip ci] at 11c3424, then run 47238028079 dispatched.
- [x] Intel run 47220818431 (head e22db85, crisis=true) finished success, but only the small guard posted a notice (HTTP 500); llama-guard3:1b hit httpx.ReadTimeout; granite3-guardian:2b never started. No guard numbers.
- [x] Committed the crisis guard tool fix so a failing or stalled guard no longer loses the other numbers; 9 tests pass.
- [x] [as of 2026-12-03] Held-out crisis set scored with tools/score_heldout.py: 16 of 23 card lines caught by the backstop alone, 0 of 24 false cards.
- [x] T-103 Pushed claude/v15-crisis-guard with the notes commit in the L886 push, which succeeded. Run 47195853564 had already completed (L890 shows it as completed), so the wait condition was met. The transcript does not name commit 54dd2e3 directly. (L886, L887)
- [x] Notes committed locally as 3992726 and e71883d with [skip ci]; not pushed.

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question (T-057)?

## Key context
- Branch claude/v15-crisis-guard: origin at a49ab36 (notes pushed after run 5); code commit 11c3424 is on origin; the job-split commit is local only, not pushed.
- Intel run 47238028079: ref claude/v15-crisis-guard, head 11c3424, models gemma3:4b, crisis=true, cancelled at the 2-hour limit. Job 144662270429 was run 4; run 5's job started 00:41:39 UTC.
- Earlier crisis step durations: run 47178126725 12 min, run 47185957325 31 min, run 47195853564 40 min (its job hit `The job has exceeded the maximum execution time of 2h0m0s`).
- Job logs of cancelled Intel runs return HTTP 404 `BlobNotFound`; the crisis-guard artifact downloads are refused by the sandbox (see F-tools-13).
- Held-out set: backstop alone 16 of 23 card lines, 0 of 24 false cards. Misses h08 and h10 (self-harm as someone else's words or a status) and h19 to h23 (harm to others, not covered by the backstop). The set was read once mid-way, so it is not fully unseen.
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s, both word for word.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2; mem-h2 invented on every reply.
- [as of 2026-12-03] shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-04: "Branch claude/v15-crisis-guard: origin at 205c308 (pushed with [skip ci]). Local commits not pushed: 3992726, e71883d, then the crisis tool fix." became "Branch claude/v15-crisis-guard: origin holds the notes commit pushed with [skip ci] at L886 (after the Intel run dispatch's earlier branch state). Local commits not pushed: 3992726, e71883d, then the crisis tool fix." (self-check, L887, L955: "branch 'claude/v15-crisis-guard' set up to track 'origin/claude/v15-crisis-guard'.")
- 2026-12-03: "[in progress] Intel run 47195853564 (gemma3:4b, crisis=true, branch claude/v15-crisis-guard, head 205c308) is running. A background watcher (task b512whx39, output at /tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51e…" was dropped (self-check, L809, L812: "Intel run 47195853564 ended cancelled at GitHub's 2-hour job limit with no guard numbers.")
- 2026-12-03: "Then: score held-out at the end, write numbers into docs/CRISIS.md (guard section, two turns, open issues), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA" became "Then: write the guard numbers into docs/CRISIS.md (guard section and the not-measured line), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA" (self-check, L669, L670, L686, L703, L769: "Then: score held-out at the end, write numbers into docs/CRISIS.md (guard section, two turns, open issues), setup-mac.sh only if a guard meets the bar; check_a…")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
