---
title: State
type: state
through: "2026-12-04T07:17:11.888Z"
newest: 2026-12-04
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Barge-in worker. Intel run 47284581160 (225380c): history 8/8, answer 7/8 (round 4 continued story), idle ≤1 s 7/8 (round 8 late Stop 2.30 s); thinking cuts 3/3 dropped, model busy at cut 3/3 (2.9-4.0 cores), idle ≤1 s 0/3 (1.06, 1.8, >3 s) - llama-server finishes the 512-token batch under way (D-175 limit; num_batch 32 rejected F-mac-brain-04). Cut note tightened (fb9a286); Intel run 47287942131 in flight (waiter bgn5o5nr8). Next: read it, then dispatch mac-app.yml once (T-114), then report to lead (T-115).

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
- [ ] T-117 [in progress] Intel barge-in run 47287942131 (barge_in=true, the re-run after the cut-note fix, fb9a286) is in flight, watched by background waiter bgn5o5nr8. When it ends, read the barge-in job with gh api repos/nubi305/amika-watch/actions/runs/47287942131/jobs, then `gh api repos/nubi305/amika-watch/actions/jobs/$J/logs` and grep the history, answer and model idle lines, plus the think-round lines. Any bar short of 8 of 8 on the voice cuts: fix and re-run. Think-round idle is not yet 3 of 3 (run 47284581160 gave 0 of 3). Not measured until then.
- [ ] T-114 Then dispatch mac-app.yml once on claude/v15-barge-in (UI test testTalkCutsHerOffWhileSheIsThinking); at most twice
- [ ] T-115 Report to the lead (send_message @parent) with run ids and what is not measured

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
- `testkit/barge_check.py`: a round whose reply ends within 1 s of her voice still gets its 1 s Stop (round 8 of run 47281991485 printed 'not cut'); added the think-round cuts with her model's CPU; committed 225380c [skip ci]. Cut note tightened in fb9a286 (later commit, push not confirmed).
- .github/workflows/intel-mac.yml: barge step runs `--rounds 8 --think-rounds 3`; the barge_in boolean input (commit 258dd36) is what dispatch sets; committed in 225380c; runs 47284581160 and 47287942131 dispatched on it.
- .github/scripts/test_intel_mac_workflow.py: pins the Intel job list and the barge_in input; 7 passed at L586.
- amika-watch-bridge/tests/test_streaming.py: committed in 258dd36 with a test that an OpenAmika brain without the interrupt event still gets my_partial; 24 passed earlier.
- amika-watch-bridge/bridge/streaming.py and amika-watch-bridge/bridge/openamika_live.py: /talk/stop state 'placed' (cut placed by played_ms up to 10 s after the stream closed); interrupt sent to the brain.
- amika-brain/amika_brain/barge.py, amika-brain/amika_brain/memory.py, amika-brain/amika_brain/brain.py: interrupt handling, cut_turn/drop_turn on disk, cut counters; amika-brain/tests/test_barge.py has 10 barge-in tests.
- AmikaMacUITests/AmikaMacUITests.swift: new UI test testTalkCutsHerOffWhileSheIsThinking; not yet run (mac-app.yml not dispatched). (checked 2026-12-04: the file exists on disk)
- AmikaMac/MacStub.swift, AmikaMac/MacMainView.swift, AmikaMac/MacVoice.swift, AmikaMac/MacModel.swift: Mac Talk and Stop work while thinking, typed send cuts her, cutHer() sends played_ms; parse-checked only.
- AmikaCore/Sources/AmikaCore/MacCompanion.swift and AmikaCore/Tests/AmikaCoreTests/MacCompanionTests.swift: press table (stopHerThenListen while thinking) and MacPlayedClock; MacTalkTests 10 tests pass.
- memory/STATE.md, memory/INDEX.md, memory/.records.jsonl: notes checkpoint 0f53efb pushed to claude/v15-barge-in earlier (8a4a831..0f53efb).

## Done (recent)
- [x] T-116 check_all.sh full run on claude/v15-barge-in after the intel-mac.yml edit: exit 0, Test run with 1432 tests in 231 suites passed; quick run exit 0 again after the barge_check.py edit.
- [x] Intel barge-in run 47284581160 (225380c, barge_in=true, 8 voice cuts + 3 think cuts): history 8 of 8; answer 7 of 8 (round 4 continued the story); model idle within 1 s 7 of 8 (round 8 late Stop at 2.30 s). Think cuts: dropped 3 of 3, but model idle within 1 s 0 of 3 (1.06 s, 1.8 s, over 3 s). Not 8 of 8, so the cut note was tightened (fb9a286) and run 47287942131 was dispatched.
- [x] Intel barge-in run 47281991485 (8a4a831, barge_in only): history 7 of 8, answer 7 of 8, model idle within 1 s 7 of 8. Not 8 of 8.
- [x] Fixed barge_check.py and added --think-rounds 3 to intel-mac.yml; committed 225380c with [skip ci]; dispatch of `-f barge_in=true` reported head_sha 225380cc99804ebdcafca29eea6dfd838a103ae6.
- [x] Commit 258dd36 (local, before 225380c): barge_in boolean input replaced the barge choice; 7 workflow tests passed.
- [x] T-113 barge-in pushed at 8a4a831 on claude/v15-barge-in: amika-brain interrupt event, Bridge placed state, Mac cut while thinking, Intel barge-in job; lead branch 2ed4045 merged in.
- [x] Notes checkpoint pushed as 0f53efb on claude/v15-barge-in at L462 with [skip ci]; the Intel run 47281991485 was queued, not running, so the push did not touch it.
- [x] Merge of origin/claude/epic-brown-wgr4lg: 'Already up to date.' No merge commit was needed.

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not decided (T-057).
- [as of 2026-12-03] Does an 8 GB Mac with Metal drop her persona cache between Talks? Not measured; the next art-proof stage-2 run should show it.

## Key context
- Barge judge `testkit/barge_check.py`: cuts 1 s into her voice, asks 'What were you saying?', checks history, answer and model idle. Model idle is Ollama's model process under half a core over 0.3 s (F-mac-brain-08). Think rounds cut her while she is thinking, and need Ollama's model process to show work first (F-mac-brain-10).
- Dispatch of run 47284581160 reported head_sha 225380cc99804ebdcafca29eea6dfd838a103ae6.
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- [as of 2026-12-03] shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-04: "Done-check: notes commit 23857c63 is local only; push it once no macOS run is in progress (R-010)." was dropped (self-check, L467: "I committed and pushed them, so the branch head is now `0f53efb`.")
- 2026-12-04: "Branch claude/v15-barge-in: pushed head 8a4a831 (merge of origin/claude/epic-brown-wgr4lg at 2ed4045). Intel run 47281991485 (barge: only) queued on 8a4a831." became "Branch claude/v15-barge-in: pushed head 0f53efb (notes commit on top of 8a4a831, the merge of origin/claude/epic-brown-wgr4lg at 2ed4045). Intel run 47281991485 (barge: only) queued on 8a4a831." (self-check, L456, L457, L461: "git add memory && git commit -q -m "Notes: barge-in checkpoint (D-188) [skip ci]")
- 2026-12-04: "Dispatch the Intel judge: gh api POST to repos/nubi305/amika-watch/actions/workflows/intel-mac.yml/dispatches with ref=claude/v15-barge-in and inputs[barge]=only." became "Intel judge dispatched on claude/v15-barge-in at 8a4a831 with inputs[barge]=only: run 47281991485, queued." (self-check, L427, L428: "gh api -X POST repos/nubi305/amika-watch/actions/workflows/intel-mac.yml/dispatches -f ref=claude/v15-barge-in -f 'inputs[barge]=only'")
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
