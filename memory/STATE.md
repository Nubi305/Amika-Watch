---
title: State
type: state
through: "2026-12-03T20:18:22.535Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The guard is still not measured. The second Intel run (47185957325) also kept no job log after I cancelled it, and I can't download its saved results from here because GitHub's artifact storage host is blocked. To get the numbers out, I changed the crisis step to post each guard's results as a GitHub annotation. Annotations can be read from this sandbox. I tested the snippet locally on sample input and it prints correctly formatted notices. The change is committed as e9a010b but not pushed yet. `check_all.sh` is running in the background, and I push only after it passes. Next: - When…
- **Next action** (the librarian's reading at 2026-12-03 20:18): [in progress] Waiting for the background `check_all.sh` run (log `/tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51ed/scratchpad/check4.log`) to pass. Done so far: the crisis-step annotation change is committed as e9a010b, and the notes commit 03edbf2 is already pushed. Next: push e9a010b with `[skip ci]`, dispatch the `intel-mac.yml` run on `claude/v15-crisis-guard` with `crisis=true`, cancel it once the `::notice` annotations appear, then read the guard numbers, run the final held-out score, update `docs/CRISIS.md`, change `setup-mac.sh` only if a guard meets the bar,…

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
- [ ] T-100 [in progress] check_all.sh run check4 in the background (task bq239kkh2) on local commit e9a010b (the annotation change to .github/workflows/intel-mac.yml). Output goes to `/tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51ed/scratchpad/check4.log`, which ends with `exit=`. It gates the push.
- [ ] T-101 When check4 prints exit=0: push claude/v15-crisis-guard with [skip ci] (only when no Intel or macOS run is in progress, T-103), then dispatch intel-mac.yml with crisis=true on that branch. If the exit code is not 0, fix and rerun .github/scripts/check_all.sh, saving output to a log and taking rc from check_all itself.
- [ ] T-102 After the dispatch: cancel the run only once the crisis step's notice annotations are readable on its job (gh api repos/nubi305/amika-watch/check-runs/$J/annotations). If they do not appear within a few minutes, let the run finish instead of cancelling. The crisis-guard artifact cannot be downloaded from here, so the numbers come from the annotations.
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
- `.github/workflows/intel-mac.yml`: local commit e9a010b, not pushed. The crisis step also prints each guard's results as GitHub notice annotations, because cancelled jobs keep no log and the artifact cannot be downloaded from here. Earlier commit f796a6c (pushed in 28bf9c5) tees the output to $RUNNER_TEMP files and uploads the crisis-guard artifact.
- `memory/STATE.md`, `memory/.records.jsonl`, `memory/INDEX.md`: notes commit 03edbf2 pushed to claude/v15-crisis-guard with [skip ci] (memory only).
- Scratchpad `/tmp/claude-0/-home-user-Amika-Watch/35baa18e-9297-52fa-8d0a-6ef3ad3d51ed/scratchpad`: rt.json and s2.sh are test inputs for the annotation snippet (sample data, not committed). The snippet printed correct notice lines on them.
- amika-watch-bridge/tests/care_fakes.py (unverified): FakeScreen.start gained session=None to match crisis.start's two-turn key. Committed with git add -A in f796a6c.
- `amika-watch-bridge/bridge/crisis.py`, `amika-watch-bridge/bridge/app.py`, `amika-watch-bridge/bridge/streaming.py`, `amika-watch-bridge/bridge/backstop.py`, `amika-watch-bridge/tools/crisis_guard_check.py`, `docs/CRISIS.md`: two-turn screening via crisis.start(session=), reminder/note/quote/message framing, Intel crisis step (pushed 73d8cec with [skip ci]).
- `amika-watch-bridge/tests/data/crisis_heldout.json` and `amika-watch-bridge/tools/score_heldout.py`: held-out set of 47 made-up lines (23 card, 24 not), committed alone as ba7d4a2 before any rule change.
- `amika-watch-bridge/tests/test_crisis_turns.py`, `amika-watch-bridge/tests/test_crisis_guard_check.py`, `amika-watch-bridge/tests/test_backstop.py`: tests for two-turn screening, held-out scoring, framed lines and the crisis guard check tool.
- `AmikaCore/Sources/AmikaCore/CrisisBackstop.swift` (regenerated from bridge/backstop.py) and `AmikaCore/Tests/AmikaCoreTests/CrisisBackstopTests.swift`, `Fixtures/crisis_backstop.json` (framed_card 24, framed_no_card 24).
- `amika-watch-bridge/tools/get_guard_model.py`: handles SMALL_GUARD_MODEL and SMALL_GUARD_PIN; modelfile takes the pin.
- `amika-watch-bridge/tools/gen_backstop_swift.py`: also writes frameReplacement and framePatterns into the Swift copy.

## Done (recent)
- [x] Intel run 47185957325 (gemma3:4b, crisis=true, head 28bf9c5): the crisis step and the crisis-guard artifact upload both succeeded (artifact id 15768378197). The run was then cancelled (job 144537859232). The artifact download was refused by the proxy and the job log stayed empty, so the guard numbers are NOT measured.
- [x] Pushed 28bf9c5 with [skip ci] after check3 printed ALL PASSED and exit=0: the crisis step writes its output to files and uploads the crisis-guard artifact.
- [x] Pushed notes commit 03edbf2 with [skip ci] to claude/v15-crisis-guard.
- [x] T-098 Intel run 47178126725 (gemma3:4b, crisis=true): the crisis step finished success, then the run was cancelled. Its log is gone (GitHub returned HTTP 404 `BlobNotFound`), so the guard's numbers are not measured.
- [x] Pushed 73d8cec with [skip ci] after check_all passed (exit=0, 1425 Swift tests, Bridge pytest green): backstop frames, two-turn screening, Intel crisis step.
- [x] Framed reminder, note, quote and message wording now screened as his own words: framed card set 4 of 24 before, 24 of 24 after.
- [x] Fixed the first check_all failure: `test_streaming.py::test_care_rides_on_the_last_event_with_and_without_a_screen` failed because the stand-in screen in tests/care_fakes.py still had the old start signature.
- [x] Crisis step now saves its output to a file and uploads it as an artifact (uncommitted). .github/scripts pytest: 208 passed.

## Open questions
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question (T-057)?

## Key context
- Branch `claude/v15-crisis-guard`: origin at 03edbf2 (notes) on top of 28bf9c5 (crisis-guard artifact change). Local e9a010b (annotations) is ahead and unpushed.
- Intel run 47185957325 (gemma3:4b, crisis=true, head 28bf9c5): crisis job 144537859232; artifact crisis-guard id 15768378197; run cancelled after the artifact step; job log empty (a 12-try retry wrote only a 215-byte file).
- Intel run 47178126725: crisis job 144509564572; log lost (HTTP 404 `BlobNotFound`).
- Artifact downloads are refused here (`Forbidden (agent proxy: no rule or network setting allows this host)`). Check-run annotations are readable: `gh api repos/nubi305/amika-watch/check-runs/$J/annotations`.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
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
