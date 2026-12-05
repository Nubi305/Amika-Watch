---
title: State
type: state
through: "2026-12-05T14:06:16.775Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The lead accepted the week run (47522913764). I traced their two questions about swift's seed-2 results: - **The Inkwell answer (d7-03)** is a sampling miss on one seed. When I replayed that seed's turns through memory.py, both brains get the same recall block, and it includes the Halden interview facts. It is not the memory problem from the earlier q20 misses. The job logs keep only a fingerprint of each prompt, not its text, and my replay used Python memory.py, not the Swift memory store from that run. In that seed swift had also started calling him "Halden" as if it were his name; no…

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
- [ ] T-168 User: allow phone-memory's memory.py edit (the employer-versus-interview-company recall slot, F-phone-33). phone-memory is waiting on this before it can fix that slot. Not decided by the agent.

## Next
- [ ] T-166 When memory-long 47527457310 (6daaed01, learn with MindSampling.json) ends: report to the lead, python vs swift per seed, facts kept, answers that parse (LEARN RAW lines), learn call time; compare with 47522868723 (no grammar); give the like-for-like learn-on contradicted counts and recall

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus if they fail on Fable.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-169 [in progress] Background `.github/scripts/check_all.sh` (task b9sq2ma2z) runs on the branch after merging the lead's d047b645 (merge 139beddf, then the notes sync commit). Its log is /tmp/claude-0/s/718606403280/scratchpad/check_all.log and ends with `rc=`. Do not start a second copy. Only if rc=0 is it safe to push with `[skip ci]` (R-003); if it fails, report to the lead and do not push.
- [ ] T-164 Anger dodge on held-out: answered<=2 on anger replies was Python 8 of 12, Swift 7 of 12 (both seeds). Keep measuring; her-warmth owns the fix (lead's message).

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
- `memory/findings/phone.md`: F-phone-33 saved for week run 47522913764 (swift s2 d7-03 'Inkwell' is a one-seed sampling miss; 'Boil' invented is a name-rule false positive). Pending commit with the merge.
- `memory/decisions.md`: merge of the lead's d047b645 committed as 139beddf [skip ci], conflicts resolved as a union (D-365 to D-367 from both sides). Then `node .context-librarian/cli.mjs sync` imported hand edits (D-365 to D-367, F-build-90, F-build-91, F-ci-94, D-379 to D-381) and re-rendered; the sync commit is pending.
- `memory/INDEX.md`, `memory/.field.jsonl`, `memory/.records.jsonl`: re-rendered by the librarian sync after the merge (uncommitted at the time, committed with the sync commit).
- `replay_d703.py` (in /tmp/claude-0/s/718606403280/scratchpad/): one-off replay of the week's turns through amika-brain memory.py to check whether Halden was in her recall for d7-03. Not part of the project.

## Done (recent)
- [x] T-162 Week run 47522913764 finished (all jobs success; week-report job 145697631961). Read the python and swift results for seed 1 and seed 2 in one window (the log read so far showed only the seed 1 header), report to the lead. The learn-call bar stays 'not measured' until T-166 is counted (also F-phone-31)
- [x] d7-03 traced: swift s2 'Inkwell' for Halden is a sampling miss on one seed (Halden was in her recall); 'Boil' invented is a name-rule false positive, scorer unchanged (D-243). Recorded as F-phone-33; lead told.
- [x] Merged the lead's d047b645 (compile request, PocketUITests reveal probe) into the branch as 139beddf [skip ci]; notes conflict resolved; librarian sync run.
- [x] T-160 PhoneMindTests and GovernorTests passed (L3352, L3363). Still to confirm that `.github/scripts/swift_brain.sh` and character.yml point at amika-phone-turn-mind.
- [x] T-165 phone-mind's JSON grammar (ea6d2431) cherry-picked to claude/v15-phone-eval and wired into learnCall; pushed as 6daaed01 (L3370, L3383). Also T-161 held-out and round 2 read earlier (F-phone-27, F-phone-31) (also T-166)
- [x] Round 2 at c2345a4f read and reported (F-phone-31): follow-up met, memory-long 19/20 met, crisis 3 extra rule breaks on swift (lead's call), swift learn call kept 0 of 60.
- [x] T-161 Held-out on the app's path, run 47520861050 (1557e39a): both seeds within 0.04 (s1 python 0.674 swift 0.686; s2 python 0.668 swift 0.694). Reported to lead and accepted (F-phone-27).
- [x] Memory-long misses checked: q20 'boss at the new job' is 'Priya' on every brain, seed and learn setting (F-memory-01); mem-h5 'No olives' is a different cause (the fact was in her prompt, one seed); reported to lead (L3304).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- User: allow phone-memory's memory.py edit so the employer-versus-interview-company recall slot can be fixed (F-phone-33).
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Found in both brains' her-h5 and her-h2 replies (T-057).
- Lead: are Swift's three extra crisis rule breaks (crisis-8 and crisis-3 many_questions, crisis-6#1 repeats) acceptable under 'no case worse', given the crisis gate and help line never regressed? The lead said style breaks are listed but don't decide the bar.

## Key context
- Branch claude/v15-phone-eval: head is the merge 139beddf plus the pending notes sync commit. Last pushed head before this session's merge was 6daaed01. Do not push until check_all passes (R-003).
- Runs: memory-long with grammar 47527457310 (in progress); memory-long without grammar 47522868723; follow-up 47522876068; crisis 47522889642; week 47522913764 (done, read). Week job logs: 145683052308 (swift, prompt_sha 4d74948275b4079b) and 145683052300 (python, prompt_sha 64aec14f7663a1ab). Job logs: `gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs` (also F-tools-43)
- Learn call: 60 per seed per brain. Without grammar: python kept 139 and 147 facts; swift kept 0 (all 60 answers per seed ```json fenced, 234 facts offered). Learn time mean/max without grammar: python 7.0/12.7 s and 9.8/13.4 s; swift 10.3/14.3 s and 8.7/12.0 s (runner CPU).
- Swift: run `export PATH=/opt/swift/usr/bin:$PATH` first (F-build-65). Run swift in AmikaCore/. A foreground swift test past 600 s moves to background; read the output file, never start a second copy.
- Python tests: `amika-watch-bridge/.venv/bin/python -m pytest`. Plain `python3 -m pytest` fails with `ModuleNotFoundError: No module named 'aiohttp'`.
- macos-15 runner has only the 26.2 SDK (F-ci-83). Daily ci.yml schedule runs on the lead and can cancel a dispatched run (F-ci-66); don't dispatch a deciding run on the lead between about 06:00 and 07:00 UTC.
- Stop hook refuses to end a turn with unpushed commits (F-git-01). Several commits are unpushed now.
- Branch claude/v15-phone-eval: pushed head 6daaed01 (includes ea6d2431 cherry-pick, the learnCall grammar edit, and the lead's fb088c10 merge at 617059af earlier). Notes pushed after it.
- phone-mind's grammar: `MindSampling.json(maxTokens:)` uses llama.cpp b13004's json.gbnf; a grammar it can't parse throws MindError.badGrammar. Keep the maxTokens cap (F-phone-32).
- Lead branch claude/epic-brown-wgr4lg at fb088c10 (per lead). main last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-phone-mind at 540888c9; claude/v15-phone-amika at a4ee68a.
- shellcheck: `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1); not on the PATH by default.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
