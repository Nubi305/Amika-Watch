---
title: State
type: state
through: "2026-12-05T11:17:58.765Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I've hand-read every reply that scored lower under the Swift brain in the held-out run. Most of the drops come from the judge; about 14 are her, meaning the model wrote a worse reply. The long stop-h4 reply is not a gap in the turn rules. Results are reported to the lead, and the branch is pushed after check_all passed (exit 0). **The judge:** - All 140 first-turn prompts are byte-identical between the two brains, so a first-turn drop comes from the model's sampling or from the judge, not from the turn logic. - Of the 66 lower-scoring replies (36 on seed 1, 30 on seed 2), six have the same…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-157 Round 2 (lead's step 4), not started: learn=on for swift via MemoryStore.learnInferred / MemoryLearnCall (not implemented yet, not measured), then memory-long, follow-up, week (healthy plant) and crisis, each python vs swift in one window; any bar not run is reported as 'not measured' by name.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145. After that: T-143 heart B5 follow-up and the talkloop name-memory failure, then T-005 (M2b Look from Watch with the iPhone locked, real-device check) and T-006 (M3 WidgetKit complication, hourly notifications, spoken time).

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session ca86516d, 2026-12-05._
- [in progress] #5 Get macOS CI green (xcodebuild iOS + watchOS + UI tests)
- [in progress] #9 Alive Amika: blink/breath/sway preview from the locked look, then the full living set
- [in progress] #10 Integrate session branches (review each, merge, CI green, ff main)
- [in progress] #13 Mac install path: build/install with Xcode on the user's Mac; OpenAmika on Mac
- [in progress] #15 Merge open branches as reviews pass (desktop, ci-guards, design, alive-art-b); fast-forward main on green
- [in progress] #18 iPhone 17 Pro Max on iOS 27: phone-brain and device-day workers (review and merge)
- [in progress] #19 Wave 3: memory-life, trust-care, look-her, own-voice (review and merge each)
- [in progress] #20 Wave 4: install-week, mail-truth, intel-waits, wrist (review and merge each)
- [in progress] #22 Wave 6: device-truth, watch-reply open; first-word, mouth-everywhere, phone-amika, her-tone (b23d9384, early deep_done not shipped) merged
- [in progress] #27 listen-ahead: brief committed (4835c23c, pushed), sent to fast-mind (session_01E2FzvjmoRQ44FwZv6ezC5v); review on report
- [done] #24 Deciding run 47457820967 on 8ea4dc20: RED on wiring-thread only (content moves 42 pt during audit); Home AX5 and Onboarding green; sent to phone-amika; main not moved
- [done] #26 her-day rounds 4+5 merged and pushed (31415634, [skip ci]); deciding run waits for phone-amika's wiring-thread fix
- [done] #25 Wave 8 done: fast-mind (not shipped, tools merged 04c156f3), her-day rounds 4+5 merged; lead pushed at 4835c23c
- … 14 done earlier

## Files
- `memory/findings/phone.md`: F-phone-22 saved (hand-read of held-out run 47508063289: 66 lower Swift replies, about 14 her, the rest the judge; stop-h4 is no gate gap), L2241; F-phone-21 saved earlier.
- `memory/ARCHIVE.md`, memory/INDEX.md (unverified): F-phone-20 retired as covered by F-build-73, L2108 to L2109.
- `memory/decisions.md`: note-id citations removed from decision lines during the comment cleanup, L2093; D-338 to D-343 numbers are the librarian's and will be renumbered by the lead at merge.
- `AmikaCore/Sources/AmikaCore/BrainMemoryStore.swift`, `AmikaCore/Tests/AmikaCoreTests/BrainMemoryStoreTests.swift`, `AmikaCore/Sources/AmikaPhoneTurnKit/Core.swift`, `AmikaCore/Tests/AmikaPhoneTurnTests/CoreTests.swift`, `.github/scripts/test_mind_phone_eval.py`: comments and test names changed to 'the lead's decision' and 'they' for the user, with no note ids, L2093 (local merge 9ff88838,…
- `memory/findings/tools.md`, `memory/findings/build.md`, `memory/findings/merge.md`, `memory/decisions.md`: merge conflict markers from the lead's 0578bd73 removed (both sides kept) and the librarian's sync run, L2072.
- `memory/.records.jsonl`: librarian's notes file pushed as a notes-only commit, L2052.
- /tmp/claude-0/s/718606403280/scratchpad/drops.txt (unverified): hand-read input, the 66 Swift-lower replies in run 47508063289 by item, L2128.
- `/tmp/claude-0/s/718606403280/scratchpad/check10.log`: check_all on 9ff88838, exit 0 (L2261).
- `/tmp/claude-0/s/718606403280/scratchpad/check9.log`: check_all #9 on fa2a4930, exit 0, 1638 tests in 266 suites (L2027).

## Done (recent)
- [x] T-159 Hand-read of the Swift replies that scored lower in run 47508063289 finished (F-phone-22). The judge drives most drops; her own drops are listed in that note. Reported to the lead (L2244).
- [x] Lead's 0578bd73 merged into claude/v15-phone-eval as 9ff88838 (L2063 to L2112). F-phone-20 retired as covered by F-build-73.
- [x] T-158 check_all #9 exit 0 (1638 tests in 266 suites, L2027); fa2a4930 and the F-phone-21 notes pushed to claude/v15-phone-eval with [skip ci] (L2031) (also R-011)
- [x] check_all #10 on 9ff88838: exit 0 (L2261); notes commit with F-phone-22 pushed to claude/v15-phone-eval with [skip ci] (L2266).
- [x] Lead's items 1 to 3 answered to the parent session (L2244): hand-read, stop-h4 checked (no gate gap, nothing sent to phone-turn), F-phone-20 covered and merged.
- [x] T-154 check_all #8 exit 0 (1637 tests in 266 suites, L1886). Committed and pushed 30c96e21 to claude/v15-phone-eval with `[skip ci]`: MemoryStoreBrainMemory in AmikaCore, plus the phone-eval job in mind.yml.
- [x] T-156 Held-out run 47508063289 (on adf03c7f) read and reported to the lead (L2010). Shipped brain, judge qwen2.5:7b x2, 84 replies per seed. Seed 1: python 0.692, swift 0.687, gap -0.005. Seed 2: python 0.685, swift 0.696, gap +0.011. Rules ok seed 1 0.833 to 0.869 (python to swift), seed 2 0.810 to 0.833.
- [x] T-155 phone-mind (session_01E2FzvkGMu3TTHLq54NUN8D) and the lead were messaged: mind.yml has a phone-eval job; the lead's D-335 steps 1 and 2 are done (L2010, L2011).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057). Hand-read of run 47508063289 found it in both brains' her-h5 and her-h2 replies.

## Key context
- check_all: `.github/scripts/check_all.sh` with `export PATH=/opt/swift/usr/bin:$PATH`. It runs past 10 minutes: run it in the background with run_in_background and read the log; never start a second copy. Last exit 0 at check #10 on 9ff88838 (L2261).
- Foreground waits over 600 s move to the background (F-tools-50 / E176): use a background wait and read its output file.
- Held-out run 47508063289 on adf03c7f: heldout, seeds 1,2, models gemma3:4b, brains python and swift, gguf phone. Report at /tmp/claude-0/s/718606403280/scratchpad/report.log. Swift brain = llama.cpp b13004, MindLlamaEngine, BrainSession, MemoryStore; CPU, 4 threads, ctx 4096. Both brains cap a reply at 220 tokens (ANSWER_TOKENS in amika-brain/amika_brain/ollama.py).
- Hand-read facts: all 140 first-turn prompts are byte-identical between python and swift (prompt_sha); first turns identical across seeds: python 9/70, swift 7/70. Swift's stop-h4 reply is 326 characters, cut at MAX_SEGMENT_CHARS 320 by SegmentStream(split_first=True), the same as Python's; no gate gap.
- Lead's branch merged: claude/epic-brown-wgr4lg at 0578bd73 (merged into claude/v15-phone-eval as 9ff88838). Lead renumbers D-332..D-343 and F-ci-/F-build- notes at merge; the lead's convention is that the user is 'they' in notes, comments and docs (D-337).
- MindGovernorTests.resignActiveCutsAGPUReplyAndNoGPUWorkFollows: the race is F-build-73 (retired F-phone-20 points there); it passed 3/3 alone.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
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
