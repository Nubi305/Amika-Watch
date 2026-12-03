---
title: State
type: state
through: "2026-12-03T22:37:16.019Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Run 47200257323 finished. Reading ahead in 32-token pieces stops fast, but two of the four bars miss. Both misses are in parts this change doesn't touch. | Case (median of 8 Talks) | Ears + first sound | Bar | Result | |---|---|---|---| | No reading ahead | 15.81 s | within 1 s of 12.9 s | **misses by 2.9 s** | | Reading ahead finished before he spoke | 9.13 s (6.68 s sooner) | at least 3.5 s sooner | passes | | He spoke while it was reading | 13.93 s | not more than "none" | passes | | Brain table, later turns' first word | default threads 5.5 s; 4 threads 4.9 s | at most 5.4 s | default…
- **Next action** (the librarian's reading at 2026-12-03 22:37): [in progress] Intel reading-ahead check: run 47200257323 is done and its numbers are in. Still running: the background `check_all.sh` (task bouzbc6x5, log at /tmp/claude-0/-home-user-amika-watch/f81e0230-4e05-5aa7-8d79-46b1317f1917/scratchpad/check_all2.log). Next, read that output (Monitor is not available). If it passes, push the notes commit with `[skip ci]` and start the second Intel run with the 64-token pieces leg. Then add the reading-ahead section to `docs/PERF.md` and send the report to the lead.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-087 Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-069 Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-063 Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-052 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner (run 47012242010) gemma3:4b whole replies took 7.6 to 10.1 s against the Bridge's 10 s limit.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-100 When Intel run 47220778751 (0c5e087) finishes: read both first-sound tables (32-token pieces, 64-token pieces) and the brain table; compare with bars and with run 47200257323 (F-mac-brain-04)
- [ ] T-101 Write the reading-ahead section at the end of docs/PERF.md; save a finding; push [skip ci] after check_all
- [ ] T-102 Report to the lead (send_message @parent): numbers, run ids 47172521947/47200257323/47220778751, not measured, the __main__.py line outside owned files, branch head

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
- `.github/workflows/intel-mac.yml`: the num_batch 32 leg is replaced by a pieces-of-64-tokens leg (ollama-sound-64.log, first-sound-64.json), because num_batch 32 made the persona read 2.9x as long; not yet committed or pushed. (checked 2026-12-03: `.github/workflows/intel-mac.yml` exists on disk)
- `memory/.records.jsonl`, `memory/STATE.md`: changed by the note tool; part of the notes commit that waits for the push.
- `amika-brain/amika_brain/__main__.py`: VoiceServer is built with brain.voiced(speaker), AMIKA_VOICE. Committed in 7873956, pushed. The lead should look at it: it is outside the brief's file list.
- `amika-brain/amika_brain/ollama.py`: OllamaMind.preread reads in pieces of PREREAD_PIECE_TOKENS = 32 (cut by CHARS_PER_TOKEN = 4), num_batch set, so a stop lands at the end of the piece under way. Committed in 7873956 and pushed to claude/v15-readahead.
- `amika-brain/amika_brain/brain.py`: activity() stops the reading ahead between pieces; brain.voiced(speaker) wraps her voice speaker; _preread_later reads the guarded line. Committed in 7873956 and pushed.
- `amika-brain/tests/test_brain_protocol.py`, `amika-brain/tests/test_first_sound.py`, `amika-brain/tests/test_slot_check.py`: piece, stop and timing tests; read_aheads filter excludes the warm-up by its "..." line. Committed in 7873956 and pushed.
- `amika-brain/tools/first_sound.py` and `amika-brain/tools/llama_log.py`: --piece-tokens option; stopped() marks calls with no prompt eval line. Committed in 7873956 and pushed.
- `docs/PERF.md`: no reading-ahead section yet; to be written after the second Intel run (T-095). (checked 2026-12-03: `docs/PERF.md` exists on disk)

## Done (recent)
- [x] T-094 Intel run 47200257323 on claude/v15-readahead at 7873956 finished with success. Reading ahead in pieces: stop lands 0.07 s median; ears 2.26 s in a Talk during it (against 6.61 s in run 47172521947); first sound 6.68 s sooner than none before he spoke. Bars: two of four miss (none 15.81 s; default later-turns first word 5.5 s). Saved as F-mac-brain-04 (also R-010, T-093)
- [x] num_batch 32 measured and dropped: persona read 169.0 s against 58.9 s, with reloads and full re-reads of 2400 to 2600 tokens (98 to 126 s).
- [x] T-093 Reading ahead in pieces pushed to claude/v15-readahead as 7873956 with [skip ci], after check_all.sh printed ALL PASSED (Bridge pytest 3452 passed, 19 skipped; AmikaCore swift test 1429 tests in 231 suites passed; amika-brain pieces tests passed) (also R-011, F-tools-16)
- [x] Intel run 47200257323 dispatched on claude/v15-readahead at 7873956 (gemma3:4b), in progress (also T-093, R-010)
- [x] Measured before this: F-mac-brain-03 saved (run 47172521947: stopped reading-ahead calls read their whole prompt, 161 to 204 tokens each).
- [x] Reading ahead in pieces written on claude/v15-readahead (local): the brain-protocol read-ahead tests pass (7 passed), tests/test_first_sound.py and tests/test_ollama.py pass (49 passed), and tests/test_slot_check.py passes (8 passed).
- [x] tools/llama_log.py marks the stopped reading-ahead calls (8 tests in test_slot_check.py pass).
- [x] Reading ahead now reads the guarded context line (D-101), merged into claude/v15-mac-brain as a658cf78 (local).

## Open questions
- Lead: should reading ahead start about 1.25 s before the Watch finishes playing her reply (the measured estimate, 24 of 24 Talks), or wait until her audio ends? The agent's view: a stop lands in 0.07 s, so starting early does not seem to hurt; the Watch's playback gaps are not measured.
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Proposed by the lead; not decided (T-057).

## Key context
- Gate before any push: run `.github/scripts/check_all.sh` to a log file and take its own exit code, not a pipe (F-tools-16). Then run `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own, because check_all's Swift step may pass a failing test (F-ci-21, the lead's fix a95a8e59 is not on origin yet).
- Intel run 47200257323 numbers (gemma3:4b, CPU, ears base.en, Kokoro ONNX, 4 rounds, 8 Talks per case): none 15.81 s (spread 8.9 to 20.76); before 9.13 s; during 13.93 s; ears in the during case 2.26 s vs 1.17 s none. Reading ahead took 21.41 s to finish, against 7.6 s as one request in run 47172521947.
- Intel run 47172521947 (lead b49bd711): none 12.9 s; reading ahead finished 8.53 s; during 14.27 s; ears 6.61 s in the during case. Stopped calls read their whole prompt (F-mac-brain-03).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Shell: shellcheck is at /root/.local/bin/shellcheck (0.11.0.1), installed with `uv tool install shellcheck-py`. Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain).
- Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f. Lead motion merge d801745 is in it.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
