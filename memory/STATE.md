---
title: State
type: state
through: "2026-12-04T13:24:41.796Z"
newest: 2026-12-04
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Waiting for two things: the Bridge test run (it will notify on completion) and the lead's push of the merge.
- **Next action** (the librarian's reading at 2026-12-04 13:24): [in progress] Integrate session branches: the amika-brain "no gaps" commit 27e5cec is local and its 773 amika-brain tests pass. Waiting on the background Bridge pytest run (bs0xqvbjv) and the lead's push to origin/claude/epic-brown-wgr4lg; then check the Bridge result, merge the lead's work, and re-run CI before pushing.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-116 Lead: push claude/epic-brown-wgr4lg (currently 12aa76f) with the lead's her-tone merge 1700e11f and first-word's merge; the lead said it goes out when the scheduled macOS run ends (R-010). T-119 waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-052 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-117 User: verdict on docs/samples/her-tone/happy.wav and sad.wav (sent to the user via the lead); whether the user hears the tones as her feelings is not measured until then.

## Next
- [ ] T-118 [in progress] Gaps task: read the background Bridge pytest run bs0xqvbjv (`python -m pytest tests/ -q -p no:cacheprovider` in amika-watch-bridge; output /tmp/claude-0/-home-user-Amika-Watch/7b272c4d-69dc-5c1a-ad57-f976ed7ce3ee/tasks/bs0xqvbjv.output), fix any failure, then run `.github/scripts/check_all.sh` to a log file and take its own exit code (not a pipe) on commit 27e5cec.
- [ ] T-119 [blocked] Gaps task: merge origin/claude/epic-brown-wgr4lg (currently 12aa76f) into claude/v15-her-tone once the lead says it is pushed with first-word's merge; then re-run check_all.
- [ ] T-120 [blocked] Gaps task: add a dispatch-only job for amika-brain/tools/voice_gaps.py to .github/workflows/intel-mac.yml (held until the lead's push lands), then run it on Intel: real gemma3:4b, SegmentStream and ONNX Kokoro, old and new in turn, 24 Talks each. Report tokens/s, reply total time and first sound, old and new. Bars from the lead: dead time median new no worse than old; gap over…
- [ ] T-121 [blocked] Gaps task: push 27e5cec and its notes with `[skip ci]` once check_all exits 0; never dispatch ci.yml; do not push while a macOS run is in progress (R-010); then tell the lead the results.
- [ ] T-072 [as of 2026-12-03] [blocked] Mac app: once the lead picks a Touch Bar option, make the one change in AmikaMacUITests/MacAuditRules.swift (logged AUDIT-IGNORED, narrow), run .github/scripts/check_all.sh > log 2>&1 and grep -a for ALL PASSED, push claude/v15-desktop-c, dispatch mac-app.yml with `inputs[ui_tests]=true`, read the job log, and report counts and ratios to the lead.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-038 [as of 2026-12-03] T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-054 [as of 2026-12-03] [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the…
- [ ] T-055 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-060 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-033 [as of 2026-12-03] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.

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
- `amika-brain/amika_brain/brain.py`: later segments go to the Bridge as their own deep_done as soon as written on a turn no gate holds (flag `early` in `_run`); held turns go whole through their gate. Committed 27e5cec locally, not pushed.
- `amika-brain/amika_brain/voice.py`: AheadVoice (e972319) reverted in 27e5cec, back to the state before it.
- `amika-brain/tests/test_early_segments.py`: new; held turns, stopped turns, and test_every_gate_that_changes_her_words_after_writing_holds_the_turn, which fails when a gate is left out of `early`.
- `amika-brain/tests/test_bridge_live.py`: new test that the Bridge's own live client voices each deep_done in order.
- `amika-brain/tools/voice_gaps.py`: new; old way (sentences made when the Bridge asks) against new way in turn on the same runner, reporting gaps, first sound, tokens/s and dead time. Not run on Intel yet.
- `amika-brain/tests/test_voice_gaps.py`: new; tests for the tool on the fake Ollama and a stand-in voice.
- tests/test_voice_ahead.py and tests/test_voice_ahead_brain.py (in amika-brain): deleted in 27e5cec with AheadVoice.
- `amika-watch-bridge/tests/fakes/brain.py`: 'in pieces' mode, one deep_done per later segment (piece_s).
- `amika-watch-bridge/tests/test_openamika_live.py`, `amika-watch-bridge/tests/test_streaming.py`, `amika-watch-bridge/tests/test_talk_loop_evals.py`: tests for a turn in pieces (/talk, /talk/stream, Stop mid-reply, brain chat).
- `testkit/evals/tests/test_character.py`: a pieces test for the character eval harness.
- `docs/OPENAMIKA_API.md`: a turn may have several deep_done events, each with the segments after the last.
- `docs/VOICE.md`: new section 2e 'No gaps between her sentences'; Intel numbers pending the T-120 run.
- `tests/test_zz_dbg.py`: written (L861)

## Done (recent)
- [x] Sent the lead the change of approach (L881): AheadVoice could not cut the gap, because the Bridge learns later sentences only at deep_done. The lead replied with three conditions (L974): check the claim against every gate, a test for every gate that can change text, and the speed bars.
- [x] Committed 27e5cec locally (not pushed): later segments as written on turns no gate holds; amika-brain pytest 773 passed, 1 skipped (L1110).
- [x] T-114 Her tone (D-193 on the lead's branch; D-188 is device-truth there): Intel run 47283129574 on c156949 met every bar on the i7-8700B runner; numbers in docs/VOICE.md 2d; pushed at 8e5874b (also R-011)
- [x] T-115 Report to the lead: Kokoro tones and Genie per-tone clips, run ids, the Linux numbers (happy-sad d 2.75/5.79/2.68/7.97; calm-excited -1.93/-3.07/-2.60/-5.01), the sample pair in docs/samples/her-tone/, and what is not measured (Genie real clips, clip warm-up cost at start, Apple Silicon, whether the user hears the tones as her feelings).
- [x] Reported to the lead (T-115). The lead confirmed the run and said her-tone work is done unless a deciding run or the user's verdict sends something back.
- [x] Notes commit pushed to claude/v15-her-tone with [skip ci] (L543-544).
- [x] Pushed `claude/v15-her-tone` at 8e5874b after check_all.sh exit 0 (at 94281fd), commits [skip ci]. Nothing of the her-tone work is running now.
- [x] D-188 saved as the her-tone decision; Linux measurement passed (happy-sad d 2.75/5.79/2.68/7.97; calm-excited -1.93/-3.07/-2.60/-5.01).

## Open questions
- User: does the happy/sad pair sound like her feelings? Tender's +0.15 s extra synth is one run only; the lead said do not re-run for it.
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-03] Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).

## Key context
- Why the gap exists now: bridge/openamika_live.py `_on_brain` (about line 728, `turn.deep = data`) voices a later segment only when a `deep_done` arrives. Before 27e5cec amika-brain sent all later segments in one deep_done once the reply was whole.
- Lead's honest-week branch (origin/claude/v15-honest-week) adds canon_care to brain.py `_run` (the `canon` gate, around lines 538-577). When merged, that gate must sit under `early`, or test_every_gate_that_changes_her_words_after_writing_holds_the_turn fails.
- Fake-run gap numbers with AheadVoice (fake Ollama and stand-in voice, not Intel): old worst gap 0.599 s, new 0.57 s (L862). The deep_done version is not measured yet.
- Scratchpad venv: /tmp/claude-0/s/622558895517/scratchpad/venv. Plain pip did not install the Bridge's requirements into it. This worked: `uv pip install -q --python /tmp/claude-0/s/622558895517/scratchpad/venv/bin/python -r ../amika-watch-bridge/requirements.txt`.
- Bridge pytest takes no `-n` option (`python -m pytest: error: unrecognized arguments: -n 4`); run `python -m pytest tests/ -q -p no:cacheprovider` in amika-watch-bridge.
- Her tone numbers: docs/VOICE.md section 2d (Intel run 47283129574).
- [as of 2026-12-03] Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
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
