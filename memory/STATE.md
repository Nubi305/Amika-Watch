---
title: State
type: state
through: "2026-12-03T03:38:20.634Z"
newest: 2026-12-03
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.
> About 6,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.
> About 7,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Talk first works on the Intel Mac runner. When a Talk is sent 2 s into one of the Bridge's mail-sorting calls, her first word now comes in 3.73 s, down from 9.52 s. | Talk first | Her first word (s) | Her whole reply (s) | Mail sorting finished (s) | Mail sorting cancelled | |---|---|---|---|---| | off | 9.52 | 11.45 | 13.45 | no | | on | 3.73 | 5.13 | 14.78 | yes, then asked again and answered | - **Ollama really stops:** closing the request stopped the work inside Ollama; its server logged `stop: cancel task` and gave the slot to her Talk. - **Little cost:** mail sorting finished only 1.3…
- **Last step**: The notes are committed. The push waits for `check_all.sh` to pass (R-003); it is still running.
- **Next action** (the librarian's reading at 2026-12-03 03:58): [in progress] Waiting for the check_all 3 run (Monitor bf5qc8pxu) to report ALL PASSED or FAILED. The notes commit e60b1ac is done; the push to claude/v15-device-day-c follows only if the check passes (R-003).
- **Last step**: Stage 2 run 47029648006 got further than the last one but stopped at the model download, so I still have no brain timings. I fixed the cause, and stage 2 is running again as run 47033987450, waiting for a Mac runner. **What broke:** the pass-through I put in front of Ollama (`ollama_tap.py`, which records each model call) had no handler for `HEAD` requests. The `ollama pull` command checks the server with `HEAD /` first. The tap answered "not supported", and the download stopped with "something went wrong". **The fix (pushed as 982d006):** - The tap now passes `HEAD` requests straight…
- **Next action** (the librarian's reading at 2026-12-03 04:16): [in progress] Waiting for stage 2 run 47033987450 (background wait bs6a2dr04) to finish. Done so far: the HEAD fix in ollama_tap.py and its test, the logging on failed pulls, the merge of the lead's branch, check_all.sh passing, and the push as 982d006. Next, once the run ends, read the tap's per-call report (brain tier and Ollama options), then send the timings to the lead and mac-brain, and check pairing, the three Chat turns and the audio.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-051 User: on the iPhone 17 Pro Max (iOS 27.2.1) with the Watch on the wrist, connect the iPhone, unlock it and run `./resideload.sh --check`; its verdict (way 1 or way 1b) is needed before any install on the user's devices.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-053 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS (the macOS swift test job is skipped on the mac-brain branch), and review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there (this also covers the former T-032).
- [ ] T-042 mac-setup session: set `OLLAMA_NUM_PARALLEL=1` explicitly in setup-mac.sh next to OLLAMA_KEEP_ALIVE=-1 for B-lite, with a test; asked in a message on 2026-12-03, not yet confirmed.
- [ ] T-049 Lead: review Talk first (commit 1f2df08, merged with the lead's latest as fbfe57b on claude/v15-mac-brain) before main is fast-forwarded; its Intel before/after numbers are in (run 47021183940, recorded in amika-brain/README.md and docs/OPENAMIKA_ON_MAC.md).

## Next
- [ ] T-054 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-052 Lead: renumber one of the two notes numbered F-mac-12 (the Intel run 47012242010 note and the iOS 27 install-ways note); both use the same number.

## Next
- [ ] T-054 [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the first to build the new Watch code.
- [ ] T-049 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-050 Push claude/v15-mac-setup-c, then dispatch the setup-mac-intel workflow on that branch and report the three Talks after ready with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-053 [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not push during a macOS run.
- [ ] T-055 [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md; decide whether the memory/ files that show as modified belong in the commit.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-033 Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-056 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-057 [in progress, other session] Background task bn4pcc3gp (AmikaCore swift test and Bridge pytest -x) on claude/v15-design. Do not start a second copy; when both pass, push claude/v15-design (R-003) and tell the lead.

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
- `amika-watch-bridge/tests/test_setup_mac_sh.py`: 113 tests pass; new tests for her brain's readiness from GET /api/evo/health (replacing the /api/ps restart), Ollama's launchd settings and the server.log check on Intel, and the Intel workflow's launchd start and wait for ready; fakes on Linux.
- `setup-mac.sh`: on Intel sets OLLAMA_KEEP_ALIVE=-1, OLLAMA_CONTEXT_LENGTH=4096 and OLLAMA_NUM_PARALLEL=1 with launchctl setenv plus a run-once login item (com.amika.ollama-env); the 'Ollama setup' health line reads server.log; her brain is restarted only when health says waiting twice; MAC_TIER=b-lite goes in the Bridge .env on Intel. shellcheck clean.
- `.github/workflows/setup-mac-intel.yml`: starts Ollama through launchd, waits up to 300 s for her brain to report ready, and has an on-demand 'one Talk through the Bridge and her brain' step (continue-on-error, never fails the run).
- `docs/INSTALL.md`: Mac section gains the Intel Ollama settings and the 'Her brain' line form 'ready (read her persona in N s; model ...)'.
- `memory/` (rules.md, INDEX.md, STATE.md, .records.jsonl): show as modified in the working tree after the save tool wrote D-045; not reviewed.
- `amika-watch-bridge/bridge/talk_first.py`: new Talk-first gate (TalkFirst) and TalkFirstMiddleware; on B-lite a background call to her model waits for a Talk, and a Talk that starts during one closes its request (commit 1f2df08, merged as 8ae0365).
- `amika-watch-bridge/tests/test_talk_first.py`: 13 tests with fakes: a Talk arriving mid-triage closes the triage request, the Talk is answered, the triage is asked again; long-Talk case; other setups; wiring into the live feed and journal.
- `amika-watch-bridge/tests/test_ollama_options.py`: the guard test walks _outermost_functions(tree), so a post() nested in a function that builds the body is seen (1f2df08).
- amika-watch-bridge/bridge/triage_llm.py (unverified), `amika-watch-bridge/bridge/journal.py`, amika-watch-bridge/bridge/messages.py (unverified), amika-watch-bridge/bridge/app.py (unverified): take the Talk-first gate (mail sorting, journal, live feed, app middleware).
- `amika-brain/tools/slot_check.py` and `amika-brain/tests/test_slot_check.py`: new talk-during-sorting mode (a Talk 2 s into one mail-sorting call, without and with Talk first; reports her first word and sorting_cancelled).
- `.github/workflows/intel-mac.yml`: with one slot, runs the talk-during-sorting check before and after Talk first, and greps llama-server's log for 'cancel'.
- `amika-brain/README.md`: Measured section has run 47012242010 (3ababe6) numbers and the one-slot vs two-slot table; the Talk-first numbers from run 47021183940 go here when it ends.
- `docs/OPENAMIKA_ON_MAC.md`: one bullet on run 47012242010 (515dad1).
- `amika-watch-bridge/bridge/ollama_options.py`: ollama_body converts keep_alive through wire_keep_alive whichever caller passes it (402e5f0).
- `amika-brain/amika_brain/ollama.py`: wire_keep_alive sends keep_alive as a JSON number (-1 stays -1) and other values as duration strings (8b26da9).

## Done (recent)
- [x] T-051 Talk first measured on the Intel runner: run 47021183940 (8ae0365) showed her first word at 3.73 s with Talk first on, against 9.52 s off, during a mail-sorting call (F-mac-13). Docs in amika-brain/README.md and docs/OPENAMIKA_ON_MAC.md (19c56de).
- [x] Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (fbfe57b, pushed). check_all.sh passed on the merged tree: Bridge 2761 passed, 19 skipped; amika-brain 349 passed, 1 skipped. Lead told (L3706, L3717).
- [x] D-045 saved to memory/decisions.md (L222); first_evening now fails when she never becomes ready (D-044).
- [x] Intel run 47021183940 on 8ae0365: Talk first measured. A Talk 2 s into mail sorting had her first word in 3.73 s with it, 9.52 s without; llama-server logged `stop: cancel task`; mail sorting finished 1.3 s later. In amika-brain/README.md Measured and docs/OPENAMIKA_ON_MAC.md (19c56de), merged with the lead as fbfe57b (check_all ALL PASSED: Bridge 2761, amika-brain 349), pushed, lead told.
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (merge commit 3ababe6); Bridge suite 2732 passed, amika-brain suite 348 passed; pushed. Intel run 47012242010 was queued on 3ababe6 (other session).
- [x] keep_alive fix in 8b26da9: Ollama 0.40.19 answered HTTP 400 to the string "-1" on every load; now a JSON number.
- [x] T-036 Home face fix pushed as 7897cfec; lead merged it as 53eb4f0d; regular CI run 47007130930 passed.
- [x] mac-setup-c: Ollama settings for Intel, brain readiness via /api/evo/health, workflow and docs updated; test file 113 passed; shellcheck clean (L136, L141, L179, L192).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.
- Lead: does an Intel Mac get TALK_TIMEOUT_S=20 (T-030)? Passed to the lead, not decided here.
- memory/: notes committed with [skip ci] (after the merge of origin/claude/epic-brown-wgr4lg, memory/ files taken from the lead with `git checkout --theirs`); a STATE.md Done line ('Settings scroll fix pushed as 3d6403fb') is in no commit and cannot be restored from git; flagged to the librarian
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift`: fittedAvatarSize now takes the screen height instead of the scroll view's visible height (c3abc055, local, not pushed)
- `AmikaWatch/Views/WatchViews.swift`: AmikaHomeView passes the WKInterfaceDevice screen height, once the time line is measured, as the height for her face (c3abc055)
- `AmikaWatchUITests/DesignUITests.swift`: scrolls Home with the Digital Crown first; checks a 240 pt+ screen keeps the 120 pt face; probe reports screen, timeTop, time and hint (c3abc055)
- `amika-watch-bridge/tests/test_setup_mac_sh.py`: 113 tests pass; covers her brain's readiness from GET /api/evo/health, Ollama launchd settings, and the Intel workflow's launchd start and wait
- `setup-mac.sh`: on Intel sets OLLAMA_KEEP_ALIVE=-1, OLLAMA_CONTEXT_LENGTH=4096, OLLAMA_NUM_PARALLEL=1 via launchctl setenv plus run-once login item com.amika.ollama-env; TALK_TIMEOUT_S=20 on Intel (commit e7b3a4b, branch claude/v15-mac-setup-c); shellcheck clean
- `.github/workflows/setup-mac-intel.yml`: starts Ollama through launchd, waits up to 300 s for her brain to report ready, on-demand 'one Talk through the Bridge and her brain' step (continue-on-error)
- `docs/INSTALL.md`: Mac section gains Intel Ollama settings and the 'Her brain' line form 'ready (read her persona in N s; model ...)'
- `memory/.records.jsonl`: modified in merge 106922e9; committed with the notes
- `.github/scripts/ollama_tap.py`: HEAD now passes through to Ollama with no body, because `ollama pull` starts with HEAD /; committed in 982d006.
- `.github/scripts/test_ollama_tap.py`: new test_head_passes_through_with_no_body (fake Ollama gets a do_HEAD); fails without the fix, passes with it.
- `.github/workflows/art-proof.yml`: a failed `ollama pull gemma3:4b` now prints the tap's and Ollama's logs; stage 2 (evening) dispatched on 982d006 as run 47033987450.
- `memory/`: notes commit 982d006 [skip ci]. The lead's merge d801745 dropped the art-proof decisions from memory/decisions.md (flagged, see F-merge-04).
- `setup-mac.sh`, `amika-watch-bridge/tests/test_setup_mac_sh.py`, `.github/workflows/setup-mac-intel.yml`, `docs/INSTALL.md`: mac-setup-c changes, uncommitted until T-049's check_all passes.

## Done (recent)
- [x] Stage 2 run 47033987450 (982d006) ended: paired in 4.7 s; "Are you an AI?" answered by her own model, not denied (Send to first words 141.7 s); crisis card shown; audio 297600 bytes; the hello and crisis Talks timed out (Bridge 10 s talk_fallback timeout). Cause: the runner's GPU has no Metal, so the model ran on the CPU (60 to 212 ms a token). The tier line failed (fixed). Recorded in docs/ALIVE.md.
- [x] Art-proof stage 2 tap fix pushed as 982d006; check_all.sh passed on the merged tree (Bridge 2790 passed, 19 skipped; AmikaCore ALL PASSED).
- [x] mac-setup-c: Ollama settings for Intel, brain readiness via /api/evo/health, workflow and docs updated; test file 113 passed; shellcheck clean.
- [x] D-045 saved to memory/decisions.md.
- [x] 982d006 pushed: the Ollama tap passes HEAD through (run 47029648006 stopped at `ollama pull`: HEAD / got 501); lead d801745 merged; check_all.sh ALL PASSED. Stage 2 rerun: run 47033987450.
- [x] 0f208ac pushed to claude/v15-art-proof: build fix for run 47020459526 (`.map(\.label)` changed to a closure), a guard test, and the lead's latest merged; check_all.sh passed on the merged tree (Bridge 2748 passed, 19 skipped; AmikaCore ALL PASSED), scripts tests 179 passed.
- [x] Run 47020459526 (0cbb94d) failed at the iPhone build (FirstEveningUITests.swift:59:66), so no Ollama calls or tier line were recorded.
- [x] Run 47029648006 dispatched at 0f208ac with stage=evening; queued.
- [x] Sent the lead the stage 2 build-fix report (L1975; delivered L1977). The per-Talk numbers are not sent yet.
- [x] memory/: notes committed with [skip ci] (after the merge of origin/claude/epic-brown-wgr4lg, memory/ files taken from the lead with `git checkout --theirs`); a STATE.md Done line ('Settings scroll fix pushed as 3d6403fb') is in no commit and cannot be restored from git; flagged to the librarian
- [x] `AmikaCore/Sources/AmikaCore/WatchScreens.swift`: fittedAvatarSize now takes the screen height instead of the scroll view's visible height (c3abc055, local, not pushed)
- [x] `AmikaWatch/Views/WatchViews.swift`: AmikaHomeView passes the WKInterfaceDevice screen height, once the time line is measured, as the height for her face (c3abc055)
- [x] `AmikaWatchUITests/DesignUITests.swift`: scrolls Home with the Digital Crown first; checks a 240 pt+ screen keeps the 120 pt face; probe reports screen, timeTop, time and hint (c3abc055)
- [x] `amika-watch-bridge/tests/test_setup_mac_sh.py`: 113 tests pass; covers her brain's readiness from GET /api/evo/health, Ollama launchd settings, and the Intel workflow's launchd start and wait
- [x] `setup-mac.sh`: on Intel sets OLLAMA_KEEP_ALIVE=-1, OLLAMA_CONTEXT_LENGTH=4096, OLLAMA_NUM_PARALLEL=1 via launchctl setenv plus run-once login item com.amika.ollama-env; TALK_TIMEOUT_S=20 on Intel (commit e7b3a4b, branch claude/v15-mac-setup-c); shellcheck clean
- [x] `.github/workflows/setup-mac-intel.yml`: starts Ollama through launchd, waits up to 300 s for her brain to report ready, on-demand 'one Talk through the Bridge and her brain' step (continue-on-error)
- [x] `docs/INSTALL.md`: Mac section gains Intel Ollama settings and the 'Her brain' line form 'ready (read her persona in N s; model ...)'
- [x] `memory/.records.jsonl`: modified in merge 106922e9; committed with the notes
- [x] Notes committed with [skip ci] after the merge; flagged to the librarian that STATE.md lost 8 Done lines in the merge (the agent took the lead's copy of the memory/ conflicts).
- [x] T-037 Both test runs passed (Swift 1,248; Bridge pytest 2,732 passed, 19 skipped); claude/v15-design was pushed at 315303d1 and the lead was told via send_message (delivered).
- [x] Pushed 315303d1 to claude/v15-design: Watch face check and Digital Crown scroll for the Home tests. Before c3abc055: swift 1248 passed; Bridge pytest 2732 passed, 19 skipped; .github/scripts 137 passed.
- [x] Merged origin/claude/epic-brown-wgr4lg into claude/v15-design (106922e9, local, not pushed); memory/ conflicts taken from the lead.
- [x] c3abc055 (local, not pushed): Watch Home sizes her face from the screen's height less where the time line ends.
- [x] T-041 Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (merge 3ababe6); Bridge suite 2732 passed, amika-brain 348 passed; pushed. Intel run 47012242010 queued on 3ababe6 (other session).
- [x] keep_alive fix in 8b26da9: Ollama 0.40.19 answered HTTP 400 to the string "-1"; now a JSON number.
- [x] T-036 Home face fix pushed as 7897cfec; lead merged as 53eb4f0d; regular CI run 47007130930 passed.
- [x] `memory/STATE.md`: restored the 'Tasks (the agent's own list)' section from the last commit after the librarian's rewrite dropped it; committed as e60b1ac [skip ci].
- [x] `resideload.sh`: added --auto-way; the every-6-days agent's ProgramArguments run `/bin/sh` on resideload.sh with --auto-way; --help prints the whole header. Committed locally on claude/v15-device-day-c, not pushed.
- [x] `amika-watch-bridge/tests/test_install_resideload.py`: 37 pass; the agent test expects --auto-way; new tests for the way the agent picks. Committed locally, not pushed.
- [x] `docs/INSTALL.md`: the every-6-days agent picks its way through ./resideload.sh --auto-way; its log says which way. Committed locally, not pushed.
- [x] `setup-mac.sh`: --check prints an 'Install way' line with the same verdict as resideload.sh --check; on Intel sets OLLAMA_KEEP_ALIVE=-1, OLLAMA_CONTEXT_LENGTH=4096, OLLAMA_NUM_PARALLEL=1 via launchctl setenv plus a run-once login item (com.amika.ollama-env); TALK_TIMEOUT_S=20 on Intel (commit e7b3a4b on claude/v15-mac-setup-c); shellcheck clean.
- [x] `.github/workflows/setup-mac-intel.yml`: starts Ollama through launchd, waits up to 300 s for her brain to report ready, has an on-demand 'one Talk through the Bridge and her brain' step (continue-on-error).
- [x] `amika-watch-bridge/tests/test_setup_mac_sh.py`: 113 tests pass; covers her brain's readiness from GET /api/evo/health, Ollama's launchd settings and the server.log check on Intel.
- [x] `.github/workflows/testflight.yml`: way 3 (TestFlight, paid account); does nothing without its secrets, a test confirms that. Pushed in eb4ebec.
- [x] `memory/findings/mac.md`: F-mac-12 (install ways for iOS 27) saved, replacing F-mac-04, which moved to memory/ARCHIVE.md. Committed in eb4ebec.
- [x] `memory/` (rules.md, INDEX.md, decisions.md, .records.jsonl): librarian records; the lead's memory/ files were merged in as 07e8d0d.
- [x] device-day-c: ipa.yml run 47024591756 on eb4ebec succeeded with Xcode 26.3 (17C529): ARCHIVE SUCCEEDED, unsigned Amika-unsigned.ipa, 37 files, 36,540,803 bytes, sha256 8e338952…3a9c41; check_ipa ok. Nothing measured on the user's devices.
- [x] device-day-c merged by the lead as 07e8d0d9 (one conflict in test_setup_mac_sh.py, both tests kept); shellcheck passed in the lead's run 47031428070 for install.sh, uninstall.sh and resideload.sh.
- [x] device-day-c report sent to the lead: resideload.sh --check, way 1b, way 3 TestFlight, docs/INSTALL.md order of tries.
- [x] Merged origin/claude/epic-brown-wgr4lg into claude/v15-mac-brain (merge commit 3ababe6); Bridge suite 2732 passed, amika-brain suite 348 passed; pushed. Intel run 47012242010 was queued on 3ababe6 (other session).
- [x] Home face fix pushed as 7897cfec; lead merged it as 53eb4f0d; regular CI run 47007130930 passed.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? It is the user's decision; without it the Watch app has no free route found yet on iOS 27.

## Key context
- Art-proof stage 2 layout: Ollama on 11435; ollama_tap.py on 11434 writes one line per model call to $RUNNER_TEMP/ollama-calls.jsonl, with its log in $RUNNER_TEMP/ollama-tap.log.
- Background wait for run 47033987450: /tmp/claude-0/-home-user-Amika-Watch/e2f266b5-1fe8-5273-8fc8-202fc2dadc0e/tasks/bs6a2dr04.output.
- Previous stage 2 run 47029648006 (0f208ac) stopped at the step 'Ollama and gemma3:4b, as setup-mac.sh expects them' (the pull); first-evening also failed the Talk and verdict steps.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- shellcheck is not on this PC; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Bridge tests from amika-watch-bridge/: `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests; full gate `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`. Half-filled venv: `uv pip install -q --python…
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4); run it with run_in_background, since a foreground run under timeout 115 is killed with Exit code 143.
- Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm). Lead run 47019368397 left her face at the 72 pt floor on both Watches.
- Watch Home sizing: probe frame was 84 pt on both Watches (72 pt floor). The scroll-view approach gave 82 pt on the Ultra and 94 pt on the 40 mm (commit message c3abc055). Lead run 47019368397 showed the floor again.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Check before a push: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Last full runs: Bridge 2762 passed, 19 skipped; amika-brain 348 passed, 1 skipped; AmikaCore ALL PASSED (also F-ci-11)
- Install commands: `./resideload.sh --check` (read-only verdict); `./resideload.sh --way-1b` (build and sign, make build/Amika.ipa); `./resideload.sh --auto-way` (what the agent runs); `AMIKA_TEAM_ID=... AMIKA_BUNDLE_PREFIX=... ./resideload.sh --install-agent`.
- IPA workflow ipa.yml has workflow id 438497007; it was dispatched by hand on the branch with input xcode=26.3. Run 47024591756 is the success on eb4ebec.
- Bridge tests: use the venv in amika-watch-bridge/. `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests. Half-filled venv: `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt`. System python3 has no fastapi.
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f).
- Branch claude/v15-device-day-c: pushed at a4009f3; the lead's 07e8d0d9 is merged in; the auto-way commit and notes commit e60b1ac sit on top, not pushed.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: review Talk first (commit 1f2df08, merged with the lead's latest as 8ae0365 on claude/v15-mac-brain) before main is fast-forwarded; its Intel before/after numbers wait on run 47021183940." became "Lead: review Talk first (commit 1f2df08, merged with the lead's latest as fbfe57b on claude/v15-mac-brain) before main is fast-forwarded; its Intel before/after numbers are in (run 47021183940, recorded in amika-brain/README.md and docs/OP…" (self-check, L3717, L3706: "The branch head with your latest merged is fbfe57b, and it is pushed.")
- 2026-12-03: "[in progress] Intel run 47021183940 (intel-mac.yml, dispatched by hand on 8ae0365, models gemma3:4b, threads 4) is running; background watcher brgz360kp reports when it ends. When it ends: read the talk-during-sorting rows (her first word …" was dropped (self-check, L3719, L3676, L3683: "Talk first works on the Intel Mac runner.")
- 2026-12-03: "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs)." became "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on 7897cfec completed and was read (WATCH-FACE passed on both Watches; FirstRun failed on the 40 mm; PhoneBrain.swift iPhone build error an…" (self-check, L2582: "findings from my dispatched run 47008121945 (on 7897cfec code), with fixes pushed.")
- 2026-12-03: "Branch claude/v15-mac-setup-c was created from origin/claude/v15-mac-setup (c55e95f) at L40; origin/claude/epic-brown-wgr4lg is at 2d4e4dff." became "Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff." (self-check, L28, L37, L40: "git checkout -q -b claude/v15-mac-setup-c")
- 2026-12-03: "Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied)." became "Bridge turn limit is 10 s; setup-mac.sh sets TALK_TIMEOUT_S=20 on an Intel Mac (commit e7b3a4b, branch claude/v15-mac-setup-c); not run on a Mac yet." (self-check, L41, L115: "setup-mac.sh: an Intel Mac gives her 20 s to answer (TALK_TIMEOUT_S, once) and says how to measure")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L3163, L3164: "3ababe6 Merge branch 'claude/epic-brown-wgr4lg' of https://github.com/Nubi305/Amika-Watch into claude/v15-mac-brain")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
- 2026-12-03: "Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl." became "Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; after the merge, 1255 tests in 196 suites passed." (self-check, L3626: "✔ Test run with 1255 tests in 196 suites passed after 66.329 seconds.")
