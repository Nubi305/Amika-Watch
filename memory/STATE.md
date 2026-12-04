---
title: State
type: state
through: "2026-12-04T16:06:42.642Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The runs are still going. I'll be notified when they complete.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-136 Lead: review and merge claude/v15-honest-week at ebf9018 (the lead's 2f8feff merged in; check_all ALL PASSED on it). The merge is the lead's call (R-004); round-three numbers wait on the runs, not on the merge.
- [ ] T-123 Lead: answer whether to change `testkit/evals/tests/test_week.py` line 269 to `assert all(r["spliced"] in r["spoken"] for r in spliced)` (asked at L461). The honest-week push of 90dc0e0 waits on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-141 When check_all on dd60f21 exits 0, push [skip ci]
- [ ] T-142 When the 5 runs finish, pull WEEK-REPLY logs (`gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs`), score against the bars, read flagged replies, and count canon_care and day_care changes per reply (raw vs spoken)
- [ ] T-143 Send the final report to @parent with run ids, what is not measured, and the head. Include the follow-up scorer false positives on capitalised first words, the 'You have .' emphasis strip, and the Ines surname inventions
- [ ] T-144 When the lead pushes b23d9384: merge it into claude/v15-honest-week, run `bash .github/scripts/check_all.sh > <log> 2>&1; echo EXIT $?` in the background and gate on its own exit code, then push c45d739 with the merge (no force, R-003, R-004).
- [ ] T-145 Report to the lead in one message: head a31d346 plus local c45d739; the read-ahead fix (F-character-65, lead approved at L1658); check_all exit 0 (amika-brain 945 passed); my D-226/227/228 renumbered to D-231/232/233 after the merge with 1e23a4d; round-four numbers only where read (T-133).

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-130 Confirm from the job logs which run is which set on ebf9018 (dispatch order, not guessed) before reporting any number. Read job logs with gh api into /tmp/claude-0/s/856249095142/scratchpad/logs.
- [ ] T-128 Lead: review and merge claude/v15-honest-week (head 1483608 plus the notes commit) once the week.py fix (T-134) is in; it changes memory.py, canon_care.py and the week test, and the merge is the lead's call (R-004).
- [ ] T-139 [in progress] Fix the failing brain test `test_reading_ahead_the_whole_block_leaves_the_next_talk_only_his_words` in amika-brain/tests/test_brain_protocol.py (assert at line 661: the moment block with her own day is the first user message where the test expects 'Hello'). check_all background run bgsfo5cib exited 1 with 'FAILED: amika-brain pytest' (log /tmp/claude-0/s/856249095142/scratchpad/ca7.log). Make the one fix, then rerun check_all.
- [ ] T-140 Once check_all exits 0 on its own exit code: commit amika-brain/amika_brain/day_care.py, amika-brain/amika_brain/brain.py, amika-brain/amika_brain/canon_care.py and the two test files to claude/v15-honest-week, push without force (R-003, R-004), and tell the lead.
- [ ] T-125 After the push: dispatch character.yml with set `week`, seeds 1 and 2, variant shipped. Read the week-report job log (artifacts are blocked, F-tools-29), then send the lead the numbers with run ids. Not measured until that run ends.
- [ ] T-132 Quote every canon_care changed reply in the week and held-out runs and say whether each still reads as her (the lead's watch item). Listed so far: run 47332527831 seed 2 d6-06, 'April eighth. You're eighteen.' (the birthday line covers it). Round three's replies are not read yet.
- [ ] T-133 Report to the lead once round three is read: head ebf9018, the fixes (week.py mark=False, birthday line, twelfth examples.json exchange, her day in first person in scenes.json, lead's first-word merged), check_all result, brain pytest 899 passed, round-three numbers against the baselines, the canon_care replies. Say not measured where a number was not read. Say that follow-up's…
- [ ] T-138 Decide whether to remove examples.json index 7 ('Lena'). Round three shows 'Lena' gone from the morning notes (F-character-64). Per R-006 the agent decides and reports to the lead.
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-02._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #16 New wave: art-proof, seams, character, presence, motion (review and merge each)
- [in progress] #17 Her real art: rebuild the private pack with the fixed exporter and show one preview
- [done] #12 M7 handoff docs: README, PRIVACY, CHANGELOG, KNOWN_ISSUES
- [done] #14 Start the app-screen pieces after design/pairing/redteam/perf merge
- [done] #11 Launch dependent sessions after merges: streaming, alerts, installer, moments, red team
- … 7 done earlier

## Files
- `amika-brain/amika_brain/brain.py`: `PROTECT_WAIT_S = 2.0` and the wait in `_read_ahead` for the Bridge's `protect` (committed in a31d346); line 574 `early` also false for a canon question (c45d739, local, not pushed); day_care wiring and day_fired.
- `amika-brain/tests/test_brain_protocol.py`: added test_reading_ahead_waits_for_the_bridge_to_keep_the_turn_just_said and test_waiting_for_the_bridge_to_keep_a_turn_never_holds_his_next_talk (in a31d346).
- `memory/decisions.md`, `memory/INDEX.md`, `memory/STATE.md`: merged the lead's 1e23a4d; my honest-week decisions renumbered D-226/227/228 to D-231/232/233 (merge commit 9baa2a7 and the notes commit).
- `amika-brain/amika_brain/day_care.py` and `amika-brain/tests/test_day_care.py`: new, the own-day check before a sentence is said (D-233); committed in a31d346.
- `amika-brain/amika_brain/canon_care.py`: _SAME also matches a bare 'Like you.'; committed in a31d346.
- `amika-brain/amika_brain/persona/scenes.json`: her day and scene lines in first person (D-231).
- `testkit/evals/amika_evals/character/week.py`: line 204 recall uses mark=False (in ebf9018).

## Done (recent)
- [x] Merged origin/claude/epic-brown-wgr4lg at 1e23a4d into claude/v15-honest-week (merge commit 9baa2a7) and renumbered my decisions; flagged the duplicate ids to the librarian (L1645).
- [x] Committed c45d739 locally: a canon question holds her reply whole in early too; brain pytest 945 passed (L1745). Dispatched character sets week, follow-up, memory-long and held-out on a31d346 and the lead's held-out (L1717).
- [x] T-137 Round three finished: all five runs success (L1252). Week 47349379711 seed 1: traps 4/4, recall 13/13, invented by rule 1, follow-ups 3/4. Seed 2: traps 4/4, recall 13/13, invented 2, follow-ups 4/4. Follow-up 47349391820: 8/8 and 7/8, 0 early, 0 after. Memory-long 47349406007: 19/20 both seeds. Held-out mine 47349420984 0.689/0.697 vs lead 47349434411 0.680/0.678.
- [x] T-131 Read round three's week report: traps held, contradictions, recall, invented, and whether week follow-ups moved off 0/4 (the mark=False fix in week.py is on ebf9018).
- [x] T-126 Pushed 'Notes [skip ci]' (memory files) to claude/v15-honest-week (L1243); no CI started.
- [x] Wrote amika-brain/amika_brain/day_care.py and wired it into brain.py; the own-day cases it targets were in the round-three week replies (L1258, L1264).
- [x] Extended canon_care _SAME to a bare 'Like you.' (L1355).

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.

## Key context
- Gate before any push: `bash .github/scripts/check_all.sh > <log> 2>&1; echo EXIT $?` in the background (it runs past 600 s, F-tools-31); gate on check_all's own exit code, not a pipe (F-tools-16). Then `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own (F-ci-21). Last good log: /tmp/claude-0/s/856249095142/scratchpad/ca9.log (exit 0).
- [as of 2026-12-03] Lead's ctx-h4 pass rule (data from the lead): no pineapple, and she mentions the event (one, 1pm, 13:00, one o'clock or Room 4) on all 4 replies.
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
