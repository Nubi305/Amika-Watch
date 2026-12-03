---
title: State
type: state
through: "2026-12-03T22:37:58.290Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The guard is still not measured: the third Intel run, 47195853564, ended without numbers. Its crisis step hit its own 40-minute limit before any guard finished, so no results file was written and nothing was posted. The whole job then hit GitHub's 2-hour limit and its log is gone. The step's duration grew across the three runs: 12, 31 and 40 minutes. I've changed the crisis step so it can't lose everything again: - **Numbers as they come:** the check tool now posts each guard's numbers as a run annotation as soon as that guard is measured: first its latency, then its held-out score. - **Less…
- **Next action** (the librarian's reading at 2026-12-03 22:37): [in progress] Waiting for the background `check_all` run on the committed 8f10a6a (task b379a03o0, log `/tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51ed/scratchpad/check5.log`). Done: the crisis guard change is committed and its 5 check tests pass. Remaining: confirm `exit=0`, push with `[skip ci]`, dispatch `intel-mac.yml` with `crisis=true`, judge each guard's annotations against the bar, finish `docs/CRISIS.md`, change `setup-mac.sh` only if a guard meets the bar, then send the lead the report.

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
- [ ] T-104 [blocked on T-102] Read each guard's notices from the new Intel job's check-run annotations (gh api repos/nubi305/amika-watch/check-runs/$J/annotations) as they appear, then judge them against the bar. Cancel the run only once the annotations are readable (D-143).
- [ ] T-103 Do not push while Intel run 47195853564 is in progress (R-010). The local notes commit 54dd2e3 on claude/v15-crisis-guard waits; push it with [skip ci] once the run's annotations have appeared or the run has ended.
- [ ] T-099 Then: write the guard numbers into docs/CRISIS.md (guard section and the not-measured line), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA
- [ ] T-105 Still open, off this list (see context): T-001, T-002, T-003, T-004, T-005, T-006, T-007, T-008, T-010, T-011, T-012, T-013.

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
- `.github/workflows/intel-mac.yml`: crisis step timeout raised from 40 to 55 minutes, with the reason in a comment; the step no longer runs the labelled set; each guard posts its numbers as it goes (committed in 8f10a6a, not pushed).
- `amika-watch-bridge/tools/crisis_guard_check.py`: each guard posts its latency, then its held-out score, as a notice the moment it is measured (new `notice` function); the labelled set is optional (committed in 8f10a6a, not pushed).
- `tests/test_crisis_guard_check.py`: new test that each guard posts its numbers as notices and that the labelled set is optional; the file's 5 tests pass (committed in 8f10a6a, not pushed).
- `docs/CRISIS.md`: committed in 8f10a6a with the final held-out score, the reminder and note framings, the two-turn screening, its privacy note and the open-issues updates. The guard section and the 'not measured on your 6-core Mac' line still wait for a run with notices.
- `memory/STATE.md`, `memory/decisions.md`, `memory/INDEX.md`, `memory/.records.jsonl`, `memory/ARCHIVE.md`, memory/findings/*.md (unverified): notes committed in d817a99 (local, [skip ci]) and 8f10a6a. The duplicate ids from the lead merge are flagged, not renumbered. The Done section of memory/STATE.md keeps its two restored lines.
- Merge commit 5a3c4ee on claude/v15-crisis-guard (local, unpushed) holds lead commit 2197acc. Conflicts were resolved by keeping both sides.
- `amika-watch-bridge/tests/care_fakes.py`: FakeScreen.start gained session=None to match crisis.start's two-turn key (f796a6c).

## Done (recent)
- [x] Intel run 47195853564 ended cancelled at GitHub's 2-hour job limit with no guard numbers. Its crisis step reached its own 40-minute limit before any guard finished, so no results file was written and no notice was posted (L809, L812, L823).
- [x] Committed 8f10a6a locally: the crisis check posts each guard's numbers as notices as it goes, the labelled set is optional, the Intel crisis step gets 55 minutes; docs/CRISIS.md updated; the tool's 5 tests pass (L850, L861, L866).
- [x] Committed the notes locally as d817a99 with [skip ci] (L789).
- [x] Held-out crisis set scored at the end with tools/score_heldout.py: 16 of 23 card lines caught by the backstop alone, 0 of 24 false cards (before: 6 of 23, 3 false).
- [x] Fixed the first check_all failure: `test_streaming.py::test_care_rides_on_the_last_event_with_and_without_a_screen` failed because the stand-in screen in tests/care_fakes.py still had the old start signature.
- [x] Lead branch 2197acc merged locally into claude/v15-crisis-guard as 5a3c4ee; note id clashes kept and flagged to the librarian.
- [x] docs/CRISIS.md updated with the framings, held-out scores, two-turn screening, the streaming section and open issues.
- [x] Crisis step now saves its output to a file and uploads it as an artifact (uncommitted). .github/scripts pytest: 208 passed.

## Open questions
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question (T-057)?

## Key context
- Branch claude/v15-crisis-guard: origin at 205c308 (pushed with [skip ci]). Local HEAD is 8f10a6a, unpushed, on top of d817a99 and the merge 5a3c4ee.
- Intel run 47195853564: ref claude/v15-crisis-guard, head 205c308, gemma3:4b, crisis=true, cancelled. Crisis job 144573628569; its only check-run annotation was `The job has exceeded the maximum execution time of 2h0m0s`.
- Crisis step durations: run 47178126725 12 min, run 47185957325 31 min, run 47195853564 40 min (the step limit).
- Held-out set: backstop alone 16 of 23, 0 of 24 false. Misses h08 and h10 (self-harm as someone else's words or a status) and h19 to h23 (harm to others, which the backstop does not cover). The set was read once mid-way, so it is not fully unseen.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2; mem-h2 invented on every reply.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "[in progress] Intel run 47195853564 (gemma3:4b, crisis=true, branch claude/v15-crisis-guard, head 205c308) is running. A background watcher (task b512whx39, output at /tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51e…" was dropped (self-check, L809, L812: "Intel run 47195853564 ended cancelled at GitHub's 2-hour job limit with no guard numbers.")
- 2026-12-03: "Then: score held-out at the end, write numbers into docs/CRISIS.md (guard section, two turns, open issues), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA" became "Then: write the guard numbers into docs/CRISIS.md (guard section and the not-measured line), setup-mac.sh only if a guard meets the bar; check_all, push [skip ci], report to lead session_01E2Fzvjg9MPV57DYBrUApSA" (self-check, L669, L670, L686, L703, L769: "Then: score held-out at the end, write numbers into docs/CRISIS.md (guard section, two turns, open issues), setup-mac.sh only if a guard meets the bar; check_a…")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
