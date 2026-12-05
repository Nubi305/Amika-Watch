---
title: State
type: state
through: "2026-12-05T02:02:54.947Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Round 5 (lead's task, F-general-02): fix SegmentStream so stream == parse_reply. Asked lead (send_message @parent) whether persona.py may change (brief lists persona/ folder); waiting, persona.py NOT edited. Draft ready in scratchpad r5/amika_brain/persona.py: tag-first reading (_read/_part), quotes only inside one tag's part, clean_spoken drops brackets. New tests/test_segment_stream.py (uncommitted): 19 fail before, 0 after with draft; draft passes test_persona 93. Replay tools/stream_replay.py over 1531 stored raws: 4 differ before (d3-04 47449961731, d7-04 47384609642, heldout med-h5 and…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-141 Lead: decide on merging claude/v15-her-day at 568c6de (round 4 report sent at L1293; held-out and memory-long are round 3 numbers, not re-run on round 4).
- [ ] T-143 Lead: say whether persona.py may change for the SegmentStream fix (round 5, F-general-02). The draft is in the agent's scratchpad at r5/amika_brain/persona.py; nothing goes into the repo until the lead says yes.
- [ ] T-069 [as of 2026-12-03] Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-144 [blocked] Round 5 (F-general-02): on the lead's yes, copy r5/amika_brain/persona.py into the repo, run full pytest and check_all.sh, push with [skip ci] (R-011), then report. Blocked on the lead's answer above.
- [ ] T-055 [as of 2026-12-03] [in progress] mac-setup-c on branch claude/v15-mac-setup-c: a background check_all.sh is running (its output is in /tmp/claude-0/-home-user-Amika-Watch/e4cc6b9c-b824-51a7-9953-43b2401d3ee1/tasks/bdx94jmot.output; the earlier run is bhtjb2anb). Do not start a second copy. When it prints ALL PASSED, commit setup-mac.sh, the test file, the Intel workflow and docs/INSTALL.md.
- [ ] T-060 [as of 2026-12-03] [in progress] device-day-c on claude/v15-device-day-c: the auto-way commit (`resideload.sh --auto-way`, tests, docs/INSTALL.md) and the notes commit e60b1ac are local, not pushed. Background `.github/scripts/check_all.sh` is running (output b5uo5dj2r; a Monitor bf5qc8pxu waits on scratchpad/check3.log for ALL PASSED or FAILED). When it prints ALL PASSED, push (R-003) and tell the lead; do not…
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-038 [as of 2026-12-03] T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-054 [as of 2026-12-03] [in progress] Wait for background test run b42t5f83x (swift test on AmikaCore, bridge pytest, CI script tests, unwrapped-self lint) to finish. Its output is in /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/b42t5f83x.output. Then push claude/v15-design (commits c3abc055 and the notes commit) to origin, send the lead the results, and note the next CI run is the…
- [ ] T-142 Her day (claude/v15-her-day): held-out and memory-long have not been re-run on round 4 (568c6de); dispatch them only if the lead asks.
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-123 [as of 2026-12-04] [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-113 [as of 2026-12-04] [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-125 [as of 2026-12-04] Push claude/v15-phone-amika with `[skip ci]` once check_all exits 0. Do not dispatch ci.yml (R-011; the lead's deciding run decides).
- [ ] T-126 [as of 2026-12-04] Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-001 [as of 2026-12-03] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-03] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.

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
- /tmp/claude-0/s/011616487721/scratchpad/r5/amika_brain/persona.py (unverified): round 5 draft of the SegmentStream fix (tag-first reading, quotes only inside one tag's part, clean_spoken drops brackets). Not in the repo; waits on the lead's yes.
- `tests/test_segment_stream.py`: new, uncommitted; 19 tests fail before the draft and pass after.
- /tmp/claude-0/s/011616487721/scratchpad/tools/stream_replay.py (unverified): replay over 1531 stored raws; 4 differ before the draft, 0 after.
- `amika-brain/amika_brain/day_care.py`: round 4 adds `_ASKS_HIM`. Pushed at 2dd0823 with the lead's 8ea4dc2 merged.
- `amika-brain/tests/test_day_care.py`: round 4 cases. Pushed.
- `memory/decisions.md`: merged lead 8ea4dc2 and resolved the D-247/D-256 id collision. D-257 retired to ARCHIVE.md. Head 568c6de.
- `memory/findings/general.md`: F-general-01, F-general-02 (SegmentStream bug, round 5 draft status added), F-general-03. Pushed.
- `amika-brain/amika_brain/persona.py` and `persona/scenes.json`: unchanged from the lead's text (no 'for tea' line).

## Done (recent)
- [x] T-140 Round 4 pushed and measured: claude/v15-her-day at 568c6de (code 2dd0823, lead 8ea4dc2 merged). check_all.sh ALL PASSED exit 0 on the merge (1489 tests in 242 suites). Follow-up 47460074922: seed 1 raised 8 of 8, seed 2 7 of 8, 0 early, 0 after. Week 47460079175 (plant none): traps 4 of 4 and recall 13 of 13 on both seeds, contradictions 0 (also R-003, R-011, T-140)
- [x] Round 4 report sent to the lead (L1293, delivered), with the bars met, the gate changes per reply, F-general-02 and the duplicate ids.
- [x] Round 5 SegmentStream draft (C1): tests and replay run, draft NOT applied to the repo; the agent asked the lead whether persona.py may change.
- [x] T-129 Round 3 runs read (follow-up 47449958319, week 47449961731, held-out 47449964736 and 47449967690, memory-long 47449970508); numbers given in the final message to the user. Not yet sent to the lead (also R-003)
- [x] Round 3 (afebb8b) pushed as 0df49b9 on claude/v15-her-day after check_all exit 0 (1489 tests, ALL PASSED).
- [x] Round 3 measured: follow-up seed 1 8 of 8, seed 2 7 of 8; held-out mine 0.687 and 0.685 vs lead 0.687 and 0.688; week traps 4 of 4, recall 13 of 13, contradictions 0; memory-long 19 of 20 in all four jobs.
- [x] Round 4 day_care change written and tests pass (118 passed), committed locally, not pushed.
- [x] [as of 2026-12-04] (partly): round 3 committed locally as afebb8b. scenes.json is back to the lead's text; day_care counts 'tea' and 'coffee' from boiling water. Tests: 1008 passed, 1 skipped (L795). Replay over 576 replies: 13 cuts, all real echoes (L805). Follow-up prompts from the agent's branch are byte-identical to the lead's (`cmp` IDENTICAL, L811) (also T-140)

## Open questions
- [as of 2026-12-04] Lead (T-057): is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided.
- [as of 2026-12-03] User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- [as of 2026-12-03] User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- [as of 2026-12-04] User: the lead did not merge the memory_long.unknown_words scorer change made by honest-week; it stays out until the user decides. Round 5 numbers were scored with the held rule.
- Not measured: does an 8 GB Mac with Metal drop her persona cache between Talks?

## Key context
- Round 4 run ids (2dd0823): follow-up 47460074922, week 47460079175. Round 3 (0df49b9): follow-up 47449958319, week 47449961731, held-out mine 47449964736, lead 47449967690, memory-long 47449970508.
- Lead branch claude/epic-brown-wgr4lg at 8ea4dc2 (merged into claude/v15-her-day).
- Still open, not in next: T-001 to T-005 (M1 Bridge, M2 Swift, vision route V1/V2, BUILD_ON_MAC, M2b Look from locked iPhone); T-113 (phone-amika background check, task bu1puo67y, check_all.log, ends with exit=; do not start a second copy); T-125 (push claude/v15-phone-amika with [skip ci] once check_all exits 0; do not dispatch ci.yml); T-126 (send the lead the fix commit as the final message);…
- F-tools-01: a foreground sleep chained with another command is blocked by the harness; use Monitor with an until-loop or run_in_background.
- F-tools-31: check_all.sh runs past the Bash 600 s timeout and moves to the background; do not start a second copy.
- Duplicate-id history: D-246, F-general-01 and D-247 were each used twice after merges and renumbered. D-256 is Name care; D-257 retired as a duplicate of D-255.
- Intel run 47062525164 (61db26e, gemma3:4b): first word after a plain Talk 9.63 to 10.84 s; the Bridge's limit is 10 s (see T-030).
- Branches: claude/v15-design pushed at af0b2bb0; claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with 8b26da9).
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
