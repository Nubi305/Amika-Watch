---
title: State
type: state
through: "2026-12-05T13:37:55.274Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I pushed the merge of the lead branch to `claude/v15-phone-memory`; the remote is now at eff5787. I added `[skip ci]` to the merge message first so the push wouldn't start the macOS CI. The 253 unpushed commits were the lead branch's history, not new work of mine. Round 2 is still stopped: my edit to `memory.py` was refused, and I'm waiting for you or the lead to choose how to proceed. (then ran ReadNotifications)

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-150 Lead: choose one for the round 2 memory-long q20 fix: (a) allow the edit to amika-brain/amika_brain/memory.py, (b) another session applies the Python side, or (c) Swift-only (breaks Python-Swift parity). The fix waits on this; any further push of claude/v15-phone-memory beyond eff5787 also waits on it.
- [ ] T-148 Lead: merge claude/v15-phone-memory at 6481080 after the lead's local checks, and add the Linux job `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"` to ci.yml (lead's file; suggested timeout-minutes 30). Until then the speed bar has no CI run id.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.

## Next
- [ ] T-151 [blocked] Round 2 memory-rules fix for memory-long q20 ("Who's my boss at the new job?", expects `marco`), waiting on T-150. Plan per the lead's message (L1052): resolve the current holder at recall, not at filing; the newest filing of a role wins; an "old", "former" or "ex-" marker kept at filing excludes that person. Steps 1, 2 and 4 stand; nothing stored changes after the fact. Role groups: boss/manager/lead/supervisor, coach/trainer, landlord/landlady, therapist/counsellor. Python in amika-brain/amika_brain/memory.py first, then the Swift mirror, re-record with…
- [ ] T-149 Phone-memory (claude/v15-phone-memory at 074fe1c): when the lead's run compiles the Memory*.swift files on macOS, check the Apple `import SQLite3` path and the release speed result. Wiring MemoryStore into the iPhone app was not done in this session.
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fifteen Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus.
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite; re-review the ones whose reviewers died in the limit. Merge those that pass review. T-143 Heart B5 follow-up and the talkloop name-memory failure; then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and…

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379), so it cannot approve the push.
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL PASSED in the log. Gate on its own exit code, not a pipe (F-tools-16). Only on exit 0 commit the fixes and the docs, then push.
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-126 [as of 2026-12-04] Send the lead the fix commit as the final message, as the lead asked; the lead puts it in the next deciding run. Say the three causes are not measured until that run.
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-003 [as of 2026-12-03] Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 [as of 2026-12-03] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-03] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-03] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time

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
- `memory/.records.jsonl`: librarian records; committed 5af7c86 and 9acd74e with `[skip ci]`.
- `AmikaCore/Sources/AmikaCore/MemoryStore.swift`: committed in 6481080. On iOS and watchOS each open sets `MemoryStore.fileProtection` (`.completeUntilFirstUserAuthentication`) on the store folder and on the .sqlite3, -wal and -shm files that exist.
- `AmikaCore/Tests/AmikaCoreTests/MemoryStoreTests.swift`: committed in 6481080. File-protection test: a source check on every platform; on an iOS or watchOS device it reads each file's attribute; on the simulator a missing class is only printed. (checked 2026-12-05: `AmikaCore/Tests/AmikaCoreTests/MemoryStoreTests.swift` exists on disk)
- `amika-brain/amika_brain/memory.py`: not changed. The round 2 edit was refused by the auto-mode check (L1017); the fix waits on T-150.

## Done (recent)
- [x] T-152 Pushed the lead's fb088c1 merge to claude/v15-phone-memory as eff5787 with `[skip ci]` added to the merge message (L1036 to L1040), so the push started no macOS run. This went ahead before T-150 was decided; origin was 5af7c86 before this push (also R-011)
- [x] Phone-memory file protection: MemoryStore sets completeUntilFirstUserAuthentication on iOS/watchOS at each open (lead's request); pushed 6481080 with [skip ci]; check_all.sh ALL PASSED (exit 0); MemoryStoreTests 7 passed; sent to the lead.
- [x] Phone-memory release timing sent to the lead: release filter 468 s wall (build 440 s, tests 27 s, 9 tests passed); recall p95 12.00 ms, filing p95 1.68 ms on this Linux container, not CI, not the phone; parity 0 mismatches (brain 1,233 calls, evals 2,364 calls).
- [x] T-147 Phone-memory parity fixed: MemoryParityTests has 0 mismatches (brain 1,233 calls, evals 2,364 calls, rows and returns identical); release speed p95 recall 10.74 ms, filing 1.61 ms; pushed claude/v15-phone-memory at 074fe1c with [skip ci]; check_all.sh exit 0 (1,510 AmikaCore tests pass); lead sent the report.
- [x] Lead pushed 4835c23c ([skip ci]): her-day rounds 4+5 (D-249..D-256, D-258) and the F-general-02 fix; fast-mind not shipped, gemma3:4b stays (D-263).
- [x] Deciding run 47457820967 on 8ea4dc20 was red on PhoneWiringUITests.testMarkDoneFromTheThreadScreen only (F-ci-82); main not moved; sent to phone-amika.
- [x] T-051 desktop-c reached 18 of 18 Mac UI tests in run 47052876123; T-072 and T-127 Mac app Touch Bar item closed by the same result.
- [x] Her-day rounds 4+5 merged and pushed (31415634, [skip ci]); the deciding run waited on phone-amika's wiring-thread fix.

## Open questions
- User: allow Bash edits (heredoc) to amika-brain/amika_brain/memory.py? The auto-mode check refused it at L1017; or the lead picks (a), (b) or (c) in T-150.
- Lead: T-030 decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).

## Key context
- Phone-memory branch `claude/v15-phone-memory`: origin is at eff5787 (merge of the lead's fb088c1 with `[skip ci]`, amended from local ff7583e at L1037). Earlier origin head was 5af7c86. Lead (L1052): keep the local ff7583e merge local for now; the lead moves again today.
- Linux Swift is at /opt/swift/usr/bin and is not on PATH: run `export PATH=/opt/swift/usr/bin:$PATH` from AmikaCore/.
- Release filter: `cd AmikaCore && swift test -c release --filter "MemoryStoreTests|MemoryParity"`; the lines printed are `MEMORY-SPEED` and `MEMORY-PARITY`. Wall time 468 s; build 440 s; tests 27 s.
- Memory-long case: testkit/evals/character/cases/memory-long.json; q20 is `Who's my boss at the new job?` expecting `marco`. The q20 recalled text already contains Marco as "Marco is his team lead".
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branch claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6; lead branch claude/epic-brown-wgr4lg at 53eb4f0d.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- [as of 2026-12-03] Re-read per Talk on that run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms (the runner was about twice as slow as the last one).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
