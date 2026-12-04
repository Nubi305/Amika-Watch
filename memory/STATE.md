---
title: State
type: state
through: "2026-12-04T02:23:54.922Z"
newest: 2026-12-04
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The full check script passed with the 16-token default: Bridge 3452 tests, AmikaCore 1429, ALL PASSED. I pushed `c98798e` with `[skip ci]` and started the final Intel run, 47251226029. It measures 16-token pieces over four rounds, with a 32-token pass beside them. It should take about 70 minutes, and I'll be notified when it finishes. Then I'll check the 16-token numbers against the bars, falling back to 32 if a bar misses at 16 but holds at 32. After that I'll send the lead the final report with the branch head.
- **Next action** (the librarian's reading at 2026-12-04 02:23): [in progress] Waiting on the final Intel run 47251226029 (head c98798e, 16-token pieces with 32 beside them, four rounds). When the background watcher reports, read the 16-token numbers against the bars, ship 32 if a bar misses at 16 but holds at 32, update docs/PERF.md, then send the lead the final report with the branch head.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-104 Lead: review the new websocket test (test_her_voice_over_the_websocket_holds_her_reading_ahead in amika-brain/tests/test_main.py); the lead has approved the voice_server change (commit 1ce9d9d).
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.

## Next
- [ ] T-103 [in progress] Final Intel run 47251226029 (gemma3:4b, at c98798e, started by workflow_dispatch of intel-mac.yml) is running in the background (task blnkxadni, output at /tmp/claude-0/-home-user-amika-watch/f81e0230-4e05-5aa7-8d79-46b1317f1917/tasks/blnkxadni.output). It measures 16-token pieces over 4 rounds with a 32-token pass beside it. When it completes, check the 16-token numbers against the bars: reading ahead finished 3.5 s sooner than none; his ears in a Talk during it no more than about 0.5 s over none; brain table first word 5.4 s. If a bar misses at 16 and holds at 32, ship…
- [ ] T-102 Final report to the lead with the head sha: the websocket voice test (fails without the voiced wrapper); D-169 (reading ahead may start once her voice is synthesized, the lead's decision); the merge of origin/claude/epic-brown-wgr4lg at 665b91b; the lead's flaky test (0 == 1 at tests/test_brain_protocol.py:629) and the whole_read fix to say so about; the lost lead entry D-145 Recall…
- [ ] T-110 After the final run: any follow-up commit gets check_all.sh passing first, then a push with [skip ci]. Do not push while run 47251226029 is in progress (R-010).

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
- `docs/PERF.md`: reading-ahead section now says pieces of 16 tokens are the default (32 until run 47236631356), with run 47236631356's table; the final run 47251226029 numbers go here (T-103).
- `amika-brain/amika_brain/ollama.py`: PREREAD_PIECE_TOKENS changed from 32 to 16 because his ears waited about 1.2 s longer with 32; committed and pushed in c98798e.
- `.github/workflows/intel-mac.yml`: second first-sound pass now uses 16-token pieces (first-sound-16.json, 4 rounds) with a 32-token pass beside it; pushed in c98798e and dispatched as run 47251226029.
- `memory/.records.jsonl`, `memory/.field.jsonl`, `memory/ARCHIVE.md`, `memory/INDEX.md`: notes committed and pushed with [skip ci]; the branch matches origin after c98798e.
- `amika-brain/tests/test_main.py`: test_her_voice_over_the_websocket_holds_her_reading_ahead (websocket, slow fake voice, fails without the voiced wrapper); committed in 1ce9d9d.
- `amika-brain/amika_brain/__main__.py`: voice wiring moved into voice_server, which builds the VoiceServer with brain.voiced(speaker), the guard middleware and the activity middleware; committed in 1ce9d9d; the lead approved it.
- `memory/decisions.md`: merge of origin/claude/epic-brown-wgr4lg at 665b91b resolved in d370cb4 keeping both sides; the lead's D-145 is archived in memory/ARCHIVE.md.

## Done (recent)
- [x] Intel run 47236631356 (af020c3) finished. Three 32-token runs pooled meet the bars (finished before 4.99 s sooner; his ears in a Talk during it 2.26 s against 1.02 s). The 16-token pass in the same run took his extra ear wait away (1.42 s against 1.41 s) at about the same finish time (20.2 s against 19.5 s). Saved as F-mac-brain-06.
- [x] T-093 check_all.sh ALL PASSED on the 16-token tree: Bridge pytest 3452 passed, 19 skipped; AmikaCore swift test 1429 tests in 231 suites passed; reading-ahead tests 92 passed (also R-011, F-tools-16)
- [x] Pushed c98798e to claude/v15-readahead with [skip ci]: PREREAD_PIECE_TOKENS = 16, the intel-mac.yml 16-token pass with 32 beside it, and PERF.md. Notes commits ebe5d94 and later pushed before it.
- [x] The lead replied (cross-session message): go with 16 as the judged default and 32 beside; if a bar misses at 16 and holds at 32, ship 32 and say why.
- [x] Interim report sent to the lead (send_message to @parent): voice test done, start-time call saved as D-169, lead's 665b91b merged, the lead's archived D-145 dropped in the merge.
- [x] T-101 Pushed af020c3 to claude/v15-readahead with [skip ci] at L631, after check_all.sh (task bgap85fgr) exited 0 and printed ALL PASSED (amika-brain 714 passed 1 skipped; Bridge pytest 3452 passed 19 skipped; a 306-test suite passed; AmikaCore swift test 1429 tests in 231 suites passed). No ci.yml run started.
- [x] Websocket voice test added (test_her_voice_over_the_websocket_holds_her_reading_ahead) and voice_server extracted in amika-brain/amika_brain/__main__.py, per the lead's one-line change request. Committed in 1ce9d9d.
- [x] Lead branch origin/claude/epic-brown-wgr4lg at 665b91b merged into claude/v15-readahead in d370cb4 [skip ci]; notes conflicts resolved keeping both sides.

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).

## Key context
- Branch claude/v15-readahead: head c98798e (code plus notes), matching origin/claude/v15-readahead. The remote is up to date.
- Full check: `.github/scripts/check_all.sh`; last log at /tmp/claude-0/-home-user-amika-watch/f81e0230-4e05-5aa7-8d79-46b1317f1917/scratchpad/check_all5.log. Run 47236631356 job log at /tmp/claude-0/-home-user-amika-watch/f81e0230-4e05-5aa7-8d79-46b1317f1917/scratchpad/run4.log.
- Three 32-token runs pooled (24 Talks per case): none 13.38 s, before 8.39 s (4.99 s sooner), during 13.26 s; ears 1.02 s none / 2.26 s during.
- Run 47236631356 with 16-token pieces (4 Talks per case): none 12.54 s, before 8.52 s, during 12.94 s; ears 1.41 s / 1.42 s; time to finish 20.17 s. The 32-token pass in the same run: none 13.59 s, before 10.20 s (3.39 s sooner), during 13.15 s; ears 0.96 s / 2.50 s.
- Bars the reading-ahead brief sets, as the agent reported them: finished 3.5 s sooner than none; his ears in a Talk during it about 0.5 s over none; brain table first word 5.4 s. Run 47236631356 brain table at default threads was 7.3 s / 8.3 s (persona read 215.7 s, a slow runner); at 4 threads 4.8 s / 6.5 s. 6 threads did not finish in 900 s.
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-04: "Lead: review amika-brain/amika_brain/__main__.py (voice_server function, commit 1ce9d9d; outside the reading-ahead brief's file list) and the new websocket test; the final report T-102 covers it." became "[state] Lead: review the new websocket test (test_her_voice_over_the_websocket_holds_her_reading_ahead in amika-brain/tests/test_main.py); the lead has approved the voice_server change (commit 1ce9d9d)." (self-check, L613: "The lead approved the one-line voice change and asked for a test. Both are done")
- 2026-12-04: "Write the reading-ahead section at the end of docs/PERF.md; save a finding; push [skip ci] after check_all" became "Push docs/PERF.md (reading-ahead section already written) and the 16-token workflow change with [skip ci] after check_all; the finding is already saved." (self-check, L469, L471: "cat >> docs/PERF.md")
- 2026-12-04: "Reading ahead in pieces pushed to claude/v15-readahead as 7873956 with [skip ci], after check_all.sh printed ALL PASSED (Bridge pytest 3452 passed, 19 skipped; AmikaCore swift test 1429 tests in 231 suites passed; amika-brain pieces tests …" became "Reading ahead in pieces pushed to claude/v15-readahead as 0c5e087 (code at 7873956) with [skip ci], after check_all.sh printed ALL PASSED (Bridge pytest 3452 passed, 19 skipped; AmikaCore swift test 1429 tests in 231 suites passed; amika-b…" (self-check, L435, L477: "pushed head 0c5e087 (code at 7873956)")
- 2026-12-03: "Intel run 47200257323 dispatched on claude/v15-readahead at 7873956 (gemma3:4b), in progress (also T-093, R-010)" became "Intel run 47200257323 dispatched on claude/v15-readahead at 7873956 (gemma3:4b); finished, results in F-mac-brain-04 (also T-093, R-010)" (self-check, C1: "Run 47200257323: stop 0.07 s")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
