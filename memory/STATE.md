---
title: State
type: state
through: "2026-12-04T14:18:26.393Z"
newest: 2026-12-04
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: check_all is running in the background. I'll be notified when it exits, then commit, push with [skip ci], and send the lead the head.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-117 User: verdict on docs/samples/her-tone/happy.wav and sad.wav (sent via the lead); whether the tones sound like her feelings is not measured until then.

## Next
- [ ] T-124 [in progress] Background `.github/scripts/check_all.sh` (task bwpim63wg, started at L1505 with `> /tmp/claude-0/s/622558895517/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the revert. Do not start a second copy. Read its EXIT line from /tmp/claude-0/-home-user-Amika-Watch/7b272c4d-69dc-5c1a-ad57-f976ed7ce3ee/tasks/bwpim63wg.output and grep -a for ALL PASSED in the log. Gate on its own exit code, not a pipe (F-tools-16).
- [ ] T-136 Run .github/scripts/check_all.sh > <log> 2>&1 and gate on its own exit code, not a pipe (F-tools-16). Push claude/v15-her-tone with [skip ci] only when no macOS run is in progress (R-010). Dispatch nothing. Then send the lead the final head.
- [ ] T-135 Mark docs/VOICE.md section 2e 'not shipped' with the reason. The section still says 'Now (brain.py `_run`)' and describes the early change as current. Keep run 47347853827's numbers there (model speed is about speech speed on the 4-core Intel; overlap slows both by 16-19%) (also R-010).
- [ ] T-038 [as of 2026-12-03] T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-060 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-127 [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-125 Push claude/v15-phone-amika with `[skip ci]` once check_all exits 0. Do not dispatch ci.yml (R-011; the lead's deciding run decides).
- [ ] T-126 Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-132 Lead: when merging claude/v15-her-tone, check memory/ARCHIVE.md, memory/STATE.md, memory/decisions.md, memory/findings/build.md and memory/findings/ci.md against both sides. The D-226 renumber is moot: D-226 is archived as superseded (D-228 records the revert) (also D-230)
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379), so it cannot approve the push.
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL PASSED in the log. Gate on its own exit code, not a pipe (F-tools-16). Only on exit 0 commit the fixes and the docs, then push.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 [as of 2026-12-03] watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)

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
- amika-brain/tests/test_bridge_live.py (unverified): test renamed to test_her_streamed_turn_is_voiced_sentence_by_sentence_in_order, docstring says her first sentence goes early and the rest in deep_done (L1471).
- `amika-brain/tests/test_early_segments.py`: module docstring and the send-guard assertion reworded to the held and early wording; the early-only tests and the gate test kept (L1461).
- `amika-brain/tools/voice_gaps.py`: docstring now labels the old way as shipped and the new way as tried and not shipped (docs/VOICE.md 2e, run 47347853827) (L1504).
- `docs/OPENAMIKA_API.md`: lines 228-229 now say amika-brain and OpenAmika's brain send one deep_done, and that sending later segments as written was not shipped (L1486).
- `amika-watch-bridge/tests/fakes/brain.py`: the 'in pieces' comment reworded to several deep_done (L1499). The same edit targeted test docstrings in amika-watch-bridge/tests/test_openamika_live.py, amika-watch-bridge/tests/test_streaming.py, amika-watch-bridge/tests/test_talk_loop_evals.py and testkit/evals/tests/test_character.py (L1499).
- `amika-brain/amika_brain/brain.py`: checked out from origin/claude/epic-brown-wgr4lg and staged, removing the early deep_done for later segments (T-133, L1446). The lead's early flag and barge-in turn.said come with that origin version.
- `amika-brain/tests/test_brain_protocol.py`: checked out from origin/claude/epic-brown-wgr4lg and staged, so test_her_first_sentence_goes_out_before_her_first_quote_closes expects the old sequence again (L1446).
- `docs/VOICE.md`: section 2e holds Intel run 47347853827's numbers (old vs new, all bars failed); pushed in 11ea0e0. Still needs the 'not shipped' mark (T-135).
- `memory/STATE.md`: removed the duplicate T-130 and T-131 lines (414e300, pushed in f142a40..11ea0e0).
- `memory/decisions.md`, `memory/ARCHIVE.md`, `memory/findings/build.md`, `memory/findings/ci.md`: union of both sides of the lead merge 5fa551c8 (f142a40); the lead asked to check them when merging (T-132).
- `memory/INDEX.md`: D-190 reference renamed to D-226 for the gaps decision (f142a40); that decision is now archived as superseded by D-228.
- `.github/workflows/intel-mac.yml`: `voice_gaps` dispatch input and `voice-gaps` job (runs tools/voice_gaps.py); kept under the revert.
- `amika-brain/tests/test_voice_gaps.py`, `amika-brain/tools/voice_gaps.py`, `amika-brain/amika_brain/voice.py`: gap measurement tool and tests from 27e5cec; they stay under the revert.

## Done (recent)
- [x] T-133 Reverted the early deep_done for later segments in amika-brain/amika_brain/brain.py and amika-brain/tests/test_brain_protocol.py to origin/claude/epic-brown-wgr4lg (lead's option a, L1407-L1410; staged at L1446). The lead's early flag stays (also R-010)
- [x] T-134 Tests on the reverted brain: `python -m pytest -q tests/test_early_segments.py tests/test_bridge_live.py tests/test_brain_protocol.py tests/test_voice_gaps.py` gave 90 passed in 51.57s (L1472). The Bridge-live test was renamed and reworded; the gate test and the several-deep_done reader tests kept (also R-010)
- [x] T-120 Lead chose option (a): revert only the early deep_done change; keep the tests and the tool; mark the run 'not shipped' (lead's message, L1407-L1410). Recorded as D-228.
- [x] Intel run 47347853827 (voice-gaps job, head f142a40, i7-8700B 4 cores, gemma3:4b, Kokoro ONNX, 24 Talks each way, old and new in turn) finished. Every bar failed; new is worse than old (medians: gaps >0.1 s 13 vs 16 of 24; worst gap 2.06 vs 2.36 s; first sound 16.5 vs 17.0 s; model 3.23 vs 2.71 tokens/s). Numbers in docs/VOICE.md 2e, pushed 11ea0e0. Reported to the lead (L1399).
- [x] T-121 Pushed claude/v15-her-tone f142a40 (notes fix, [skip ci]) and 11ea0e0 (VOICE.md), plus 414e300 (duplicate task cleanup) in the same push (also R-010).
- [x] T-119 Merged origin/claude/epic-brown-wgr4lg at 5fa551c8 into claude/v15-her-tone as 63b675d; amika-brain pytest 871 passed, 1 skipped (before the revert).
- [x] T-118 check_all.sh on the merged tree: ALL PASSED, exit 0 (L1285). AmikaCore swift test and Bridge pytest included (also F-build-25)
- [x] Notes after the lead merge: five files (ARCHIVE, STATE, decisions, findings/build, findings/ci) had come out empty in the merge commit; rebuilt as union of both sides and synced (f142a40). Lead told (L1326).

## Open questions
- User: does the happy/sad pair (docs/samples/her-tone) sound like her feelings? (Tender's +0.15 s extra synth is one run only; the lead said do not re-run for it.)
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).

## Key context
- Gate before any push: run `.github/scripts/check_all.sh > <log> 2>&1` and take its own exit code, not a pipe (F-tools-16). Then run `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own (F-ci-21).
- Do not push while a macOS run is in progress (R-010); push intermediate commits with [skip ci] under the macOS jam (R-011). Linux workflows (character, amika-brain) are not affected.
- Revert decision: D-228 (Intel run 47347853827 was worse on every bar: gaps >0.1 s 13 vs 16 of 24; worst gap 2.06 vs 2.36 s; first sound 16.5 vs 17.0 s; model 3.23 vs 2.71 tokens/s). Rejected: option (b), one more Intel run.
- Bash heredoc edits to amika-brain files can be denied by the auto-mode classifier (F-tools-33); the edits this session went through.
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f. Lead motion merge d801745 is in it.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
