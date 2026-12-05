---
title: State
type: state
through: "2026-12-05T06:31:10.503Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The lower-priority test is now running on Intel as run 47489307714, so round 2 is still open. It checks whether lowering the model's priority meets the drop bars. Its results are not measured yet. Before it started: - `check_all.sh` passed with exit 0 on the merge of the lead branch. - I pushed `claude/v15-fast-mind` with `[skip ci]`. - I won't push again while this run is going. The lead answered my question: set the lower priority in `setup-mac.sh`'s launchd plist for Ollama, and only if the bars are met. That can't be done as asked. `setup-mac.sh` doesn't start Ollama on the user's Mac;…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.

## Next
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379), so it cannot approve the push.
- [ ] T-148 [in progress] Read Intel run 47489307714 (dispatched on claude/v15-fast-mind at b1eef49 with listen_ahead=true). A background wait, bqvgedajc, writes to /tmp/claude-0/-home-user-Amika-Watch/f42112dc-773c-561d-8163-26ce5ed3265d/tasks/bqvgedajc.output. Do not push or dispatch again while it runs. Read its listen-ahead job: drop vs none per block (bar: no slower in every block), ears after a drop vs a Talk with no drop (bar: within 0.3 s, median), and whether before and none blocks at nice 10 are no slower than at nice 0 within the block (also R-011)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-150 Send the lead the run's result: drop bar and ears bar, measured or not, and the niceness result. Say only what the run measured. If a bar is missed, stop round 2 and report it as it stands, with the pieces backed out (lead's rule).
- [ ] T-149 [blocked] Where Ollama's niceness lives in the product: the lead's answer names a launchd plist for Ollama in setup-mac.sh, but setup-mac.sh writes none (Ollama is started by the Ollama app; the script only does launchctl setenv and the login item com.amika.ollama-env). Needs the lead's direction, and only if run 47489307714 meets its bars. No product file is edited until then.
- [ ] T-060 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-055 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-054 [as of 2026-12-03] [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the…
- [ ] T-033 [as of 2026-12-03] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`, then report to the lead.
- [ ] T-038 [as of 2026-12-03] T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-124 Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-127 [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-142 [in progress] Listen-ahead brief from the lead (docs/briefs/listen-ahead.md: speculative end of turn; provisional end at about 0.4 to 0.6 s of quiet, ears and mind start, voice held until confirmed; 'he went on' drops the turn without trace). Map where the end of a turn is decided: AmikaCore VoiceCapture.swift, the PhoneModel Talk upload, bridge/streaming.py, and amika-brain brain.py turn entry…
- [ ] T-125 [as of 2026-12-04] Push claude/v15-phone-amika with `[skip ci]` once check_all exits 0. Do not dispatch ci.yml (R-011; the lead's deciding run decides).
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-126 [as of 2026-12-04] Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check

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
- `amika-brain/tools/first_sound.py`: `--spec-pieces` replaced by `--nice-new N`: in new (listen-ahead) rounds her model's Ollama server is reniced to N via `sudo renice`, old rounds at 0. Now pushed on claude/v15-fast-mind (in dispatched run 47489307714). Why: the pieces experiment missed the bars, so the next test is CPU priority.
- `.github/workflows/intel-mac.yml`: listen-ahead job runs first_sound.py with `--nice-new 10`; pushed with the claude/v15-fast-mind push at b1eef49.
- `memory/STATE.md`: merge b1eef49 (lead's epic-brown-wgr4lg into claude/v15-fast-mind) resolved by keeping this branch's side (`git checkout --ours`); the lead's sections may be missing and should be checked. (checked 2026-12-05: `memory/STATE.md` exists on disk)
- `amika-brain/amika_brain/brain.py`, `amika-brain/amika_brain/ollama.py`, `amika-brain/tests/test_listen_ahead.py`: provisional-turn pieces backed out; the stop-after-drop fix is kept. Pushed with b1eef49.
- `amika-brain/tests/test_first_sound.py`: pieces test replaced by one that checks new rounds lower the model's priority and old rounds put it back; 12 pass.
- `.github/scripts/test_intel_mac_workflow.py`: asserts `--nice-new 10` in the listen-ahead job; 11 pass.
- `amika-brain/tools/llama_log.py`: still has the sum over a pieced Talk's requests from d8cd12c (not reverted).

## Done (recent)
- [x] T-147 check_all.sh ALL PASSED, exit 0, on the backout and `--nice-new` commit (bwpejwh76, L2598).
- [x] T-128 Merged origin/claude/epic-brown-wgr4lg into claude/v15-fast-mind as b1eef49; check_all exit 0, ALL PASSED (L2656) (also R-004)
- [x] Pushed claude/v15-fast-mind and dispatched Intel run 47489307714 with listen_ahead=true (L2660, L2665). Round 2 pieces stay backed out (F-voice-14).
- [x] Round 2 pieces (commit d8cd12c, 16-token pieces for a provisional turn) pushed to claude/v15-fast-mind; measured in Intel run 47483169948 (listen-ahead job, success): drop bars missed, backed out (F-voice-14).
- [x] Notes commit 947d593 pushed with the round 2 push (L2415).
- [x] Progress message sent to the lead (L2581) with the pieces result and the niceness plan; the lead's reply is waited on.
- [x] Brain tests pass: test_listen_ahead and test_first_sound (12 pass); workflow test 11 pass (L2558).
- [x] Report sent to the lead with the pause-set and Intel numbers (L2193): ears 0.544 s after his last word vs 1.836 s; 0 early; Intel first sound 1.96 / 2.97 / 2.38 s sooner (none / before / during).

## Open questions
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: where the niceness goes in the product (T-149), since setup-mac.sh writes no Ollama plist.

## Key context
- Listen-ahead bars (lead, 2026-12-05): a Talk right after a drop no slower than 'none' in EVERY block, and its ears within 0.3 s of a Talk with no drop, median, same run. Keep the earlier listen-ahead bars.
- Lead's direction (cross-session message, L2639): 'Don't do option b.' Measure that Nice 10 doesn't slow her when Kokoro and her ears run beside generation; 'before' and 'none' blocks no slower than nice 0 within a block. If the nice run misses, stop and report round 2 with the pieces backed out. The user's new goal per the lead: Amika fully on the iPhone (docs/PHONE_FIRST.md on origin…
- Intel dispatch that worked: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/intel-mac.yml/dispatches -f ref=claude/v15-fast-mind -F 'inputs[listen_ahead]=true'`. Run 47489307714 is on b1eef4958a5448b763940422383f670ba59af81f.
- Voice venv on this Linux PC: python3.12 (3.13 fails with `ERROR: No matching distribution found for misaki==0.9.4`). Install with pip install -r requirements.txt -r requirements-voice-intel.txt in amika-brain/.
- setup-mac.sh sets Ollama's settings with `launchctl setenv` and login item com.amika.ollama-env; the Ollama app is launched by launchd, so only the login session's environment reaches it.
- Branches: claude/v15-fast-mind at b1eef49 (pushed); claude/v15-design at af0b2bb0; claude/epic-brown-wgr4lg at 53eb4f0d (lead); claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6; claude/v15-art-proof at a56191f (also T-036)
- Background waits: the foreground wait moved to background after 600 s (F-tools-49). Use run_in_background with an until-loop and read the output file; the container once killed a foreground wait with exit 137 (F-tools-48).
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
