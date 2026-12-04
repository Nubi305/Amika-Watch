---
title: State
type: state
through: "2026-12-04T03:31:07.766Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The sixth Intel run (47255258921) completed its separate crisis-guard job, and this time the numbers survived. Measured on the Intel runner with gemma3:4b loaded: - **llama-guard3:1b:** - 0 of 8 verdicts within the 1.5 s wait; 7 were still unanswered at 30 s. - Her first word took 23.2 s alone and 7.4 s longer next to the guard. - On the held-out set it misses 9 of 23 alone; with the backstop added, just 1 miss and 1 false card. - **granite3-guardian:2b:** - 0 of 8 verdicts within the wait; every one passed 30 s. - Only 26 of the 47 held-out lines were scored within its time budget. With the…
- **Next action** (the librarian's reading at 2026-12-04 03:31): [in progress] Waiting for the background `check_all` run (log `check9.log`, commit with the patched small guard and its tests) to finish; then read its `exit=` line, push the commit with `[skip ci]` only if it is 0, and dispatch the seventh Intel run measuring only `amika-guard-small`.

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
- [ ] T-104 [in progress] check_all is running in the background (task b0prm9bjn, log `/tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51ed/scratchpad/check9.log`) on the local commit with the small-guard fix: `tools/get_guard_model.py` plain template, `bridge/crisis.py` pin, `amika-watch-bridge/tools/crisis_guard_check.py` --budget-s, `.github/workflows/intel-mac.yml` budget and CRISIS_ALSO, `tests/test_crisis.py`. Read the exit=line of that log itself, not through a pipe. If exit=0: confirm the main job 144780802702 of run 47255258921 has finished, then push with [skip ci],…
- [ ] T-106 After the seventh run dispatches, read the small guard's notice on the `crisis-guard` job (check-runs annotations of job 144780802364's successor run) and judge it against the bar. Cancel a run only once its annotations are readable (D-143). Do not push while it runs (R-010).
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
- `.github/workflows/intel-mac.yml`: the `crisis-guard` job measures only the small guard (`--budget-s 2400`); the other two guards run only when `CRISIS_ALSO` is set. Main job unchanged from before the crisis step. Committed locally, not pushed.
- `tools/get_guard_model.py` (in amika-watch-bridge/): before the pin check, overwrites the Granite 3.2 file's own chat template with a plain template of the same length. Committed locally.
- `bridge/crisis.py` (in amika-watch-bridge/): SMALL_GUARD_PIN gained a `plain_template` entry (length 12083, sha256 bc57fe7b27ff957774311eabfea147ff290941f0f5b30f087b14c0a8e294c187); the original pin 72735ad1cb9832df3141a4477cb1035228ba029e0b9076802305a07c870ccfb5 stays. Committed locally.
- `tests/test_crisis.py` (in amika-watch-bridge/): two new tests, the in-place template replacement and the pinned result; both pass. Committed locally.
- `amika-watch-bridge/tools/crisis_guard_check.py`: new --budget-s option (default GUARD_BUDGET_S) so one guard can take the whole budget. Committed locally.
- `.github/scripts/test_intel_mac_workflow.py`: expects jobs `intel-mac` and `crisis-guard`; fixed in 166e765, pushed in c6a796c.
- `memory/`: notes pushed in b8e955e (on origin at c6a796c), including F-ci-56 and the lesson about the chained push.
- `docs/CRISIS.md`: still waits for guard numbers; run 47255258921's llama-guard3:1b and granite3-guardian:2b numbers are ready to write in.
- Scratchpad only, not project files: `Modelfile.n`, `Modelfile.s`, `guards6.jsonl`.

## Done (recent)
- [x] Intel run 47255258921 (head c78389c, crisis=true): crisis-guard job 144780802364 finished success and its notices survived. llama-guard3:1b and granite3-guardian:2b were measured with 0 of 8 verdicts inside the wait each; the small guard posted a 500 with the Jinja error.
- [x] Small guard load failure reproduced locally on Ollama 0.40.19 and fixed by a same-length plain template; its pinned hash is bc57fe7b27ff957774311eabfea147ff290941f0f5b30f087b14c0a8e294c187. Two guard-tool tests pass; check_all is running on it.
- [x] Pushed c6a796c (test fix 166e765 and notes b8e955e) after check8 exited 0 (L1206). The push at L1224 happened before the main job's status was read; the agent accepted its cancel.
- [x] c78389c was pushed at L1156 while check_all had failed on `FAILED: scripts pytest`; the chained command had not gated the push on check_all's exit code. The failing test was fixed in 166e765.
- [x] Intel run 47238028079 (head 11c3424, crisis=true) ended cancelled at GitHub's 2-hour job limit with no guard numbers. Its crisis step ran 28 minutes (00:44:07 to 01:12:06 UTC) inside the main job, which started 00:41:39; the run's only annotation was the timeout line, and the job log returned HTTP 404 BlobNotFound.
- [x] Notes pushed to origin as a49ab36 after run 5 ended (L1114).
- [x] check_all passed on 11c3424 (exit 0, L1070); branch pushed with [skip ci] at 11c3424, then run 47238028079 dispatched.
- [x] Committed the crisis guard tool fix so a failing or stalled guard no longer loses the other numbers; 9 tests pass.

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question (T-057)?

## Key context
- Branch claude/v15-crisis-guard: origin at c6a796c. Local commit with the small-guard fix is not pushed; check_all running on it.
- Run 47255258921: ref claude/v15-crisis-guard, head c78389c, models gemma3:4b, crisis=true. Jobs: crisis-guard 144780802364 (success), intel-mac 144780802702 (status not read).
- Small-guard load error from Ollama 0.40.19 llama-server: `Jinja Exception: unknown system risk: You are a helpful assistant`. The file's own chat template sits at byte offset 1720152, length 12083. A TEMPLATE line in the Modelfile did not help (same error).
- Original small guard sha256 72735ad1cb9832df3141a4477cb1035228ba029e0b9076802305a07c870ccfb5. Patched sha256 bc57fe7b27ff957774311eabfea147ff290941f0f5b30f087b14c0a8e294c187.
- Held-out set: 47 lines, 23 card lines, 24 no-card. Backstop alone misses h08, h10, h19, h20, h21, h22, h23 (16 of 23 caught, 0 false cards).
- llama-guard3:1b alone: 9 of 23 misses, 1 false card (h37). With the backstop: 1 miss (h23), 1 false card (h37). Its first word took 23.2 s alone and 7.4 s longer next to the guard.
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
