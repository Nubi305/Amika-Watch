---
title: State
type: state
through: "2026-12-05T09:42:04.587Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: phone-pocket round 3 (lead: wire the adapter behind a nil check; they not he/his): PocketTurn.swift + PocketTurnTests (nil path = today, non-nil uses the adapter) + PhonePocket attachMind/planNow + PocketLabView planLine done; pronouns fixed in pocket files and my notes (D-281, D-282, F-phone-06), R-012 and D-329 saved. Merged the lead's 7fe4485 (union for decisions.md, findings/build.md; my D-326 collides with the lead's D-326, for the lead). check_all run 1 failed only on phone-mind's MindGovernorTests resignActiveCutsAGPUReplyAndNoGPUWorkFollows (race: mark read after resign returns, the…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-148 User: run the signing check in docs/LAB.md ('Pocket entitlements') on his Mac and report what a refusal says; the 'Not measured' entitlement row stays open until then.
- [ ] T-154 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-153 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-152 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-155 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-156 [in progress] Phone-pocket round 3 on claude/v15-phone-pocket: the lead's 7fe4485 is merged in and PocketTurn/PocketTurnTests/PhonePocket wiring is committed locally. check_all run 1 failed only on phone-mind's MindGovernorTests resignActiveCutsAGPUReplyAndNoGPUWorkFollows (flake, see finding). Rerun `.github/scripts/check_all.sh` (log to the scratchpad, read the exit code, not a pipe); when it exits 0, push with `[skip ci]`, then report the commit id and the flake to @parent. Do not start a second copy of a running check.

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
- [ ] T-124 [as of 2026-12-04] Run .github/scripts/check_all.sh > <log> 2>&1; echo exit=$? (unverified) on the fixed code and gate on that exit code, not a pipe (F-tools-16).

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
- `AmikaCore/Sources/AmikaCore/PocketTurn.swift`: new. PocketTurn.conditions and PocketTurn.start run one Talk's engine from start to ready. With no mind attached, lite is the only engine and nothing is loaded; with a mind, PocketReload.prepare readies the chosen engine.
- `AmikaCore/Tests/AmikaCoreTests/PocketTests.swift`: PocketTurnTests appended: the nil path keeps today's behaviour, the non-nil path uses the adapter, plus a source check. `swift test --filter Pocket` gave 44 tests in 8 suites, passed (unverified as the final tree).
- `AmikaPhone/Services/PhonePocket.swift`: goes through PocketTurn; holds a PocketMindAdapter only after attachMind(PhoneMind.governor), nil until PhoneMind exists.
- `AmikaPhone/Views/PocketLabView.swift`, `AmikaCore/Sources/AmikaCore/PocketLab.swift`, `AmikaCore/Sources/AmikaCore/PocketPolicy.swift`, `AmikaPhoneUITests/PocketUITests.swift`: he/his changed to they in comments, per the lead's request.
- `memory/decisions.md`: D-329 and D-282 wording changed to they; the lead's branch union-merged in. Two `## D-326` headings exist (Delete All and iPhone Settings groups); renumber before push.
- `memory/findings/build.md`: the lead's branch union-merged; no conflict markers left.
- `memory/findings/phone.md`: line 38 now says their Apple ID instead of his.

## Done (recent)
- [x] T-151 T-150/T-151 phone-mind's `Mind` code is on origin at 5692162; phone-pocket round 2 item 2 (PocketMindHost adapter) pushed as e5f290b with [skip ci] after check_all exited 0 (1536 tests in 249 suites).
- [x] T-147 Phone-pocket round 2, item 1 (Delete All stops a running pocket day and clears it from memory, with a test): pushed to claude/v15-phone-pocket at 1c962d2 with [skip ci]. `.github/scripts/check_all.sh` exited 0 (ALL PASSED, 1530 AmikaCore tests in 248 suites). Reported to the lead.
- [x] Merged the lead's branch claude/epic-brown-wgr4lg (110 commits ahead, phone-mind's MindGovernor included) into claude/v15-phone-pocket as 48d8672, pushed with [skip ci]; check_all exited 0 (1638 tests in 266 suites).
- [x] Pronouns: he/his changed to they in pocket files and notes, per the lead's request (L1040); rule R-012 (E10) applies.
- [x] T-149 Lead confirmation of the 'Pocket day' link on the Lab screen is still pending (reported at L558).
- [x] PhonePocket wired through AmikaCore PocketTurn, adapter behind the nil check (L1016); the lead's answer at L969 was yes, so it is no longer blocked. Committed locally, not pushed yet.
- [x] Merged the lead's branch claude/epic-brown-wgr4lg (11 new commits) into claude/v15-phone-pocket in the working tree (L1078 to L1094); the merge commit is not pushed.
- [x] Reported round 2 item 2 to the lead (L899) with the not-measured list: B7, B8, B9, B10 peak, the memory limit and tokens/s on his phone.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr)? It is the only route for the increased-memory-limit and background-inference entitlements for phone-pocket, and the route for TestFlight (way 3) for the Watch app. Free versus paid stays their decision (lead's message, L432).
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Phone-pocket branch: claude/v15-phone-pocket. Last pushed head 48d8672 (merge) on origin; the round 3 commits (PocketTurn wiring and the 7fe4485 merge) are local only until check_all exits 0.
- Swift toolchain is not on PATH. Use `export PATH=/opt/swift/usr/bin:$PATH` before `swift test` in AmikaCore/ (F-build-65); a plain `swift test` returns `/bin/bash: line 1: swift: command not found`.
- Stop hook refuses to end a turn with unpushed commits (F-git-01).
- phone-mind: origin claude/v15-phone-mind at 5692162; its `MindGovernor` wraps a `MindEngine` (load(compute:threads:), unload, cancel, reply(_:onToken:), residentBytes). `MindCompute` is {gpu, cpu} only.
- Apple's capability table has no Increased Memory Limit or background-inference row; both are treated as absent (F-phone-06).
- Lead branch claude/epic-brown-wgr4lg at 4835c23c (pushed, [skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-phone-amika head a4ee68a; claude/v15-design at af0b2bb0.
- macos-15 runner image has only the 26.2 SDK (F-ci-83). The daily ci.yml schedule runs on the lead and can cancel a dispatched run (F-ci-66); don't dispatch a deciding run on the lead between about 06:00 and 07:00 UTC.
- Background checks from earlier sessions (task btbereeup, log /tmp/claude-0/s/723310578297/scratchpad/check.log; task bu1puo67y, log /tmp/claude-0/s/415220326351/scratchpad/check_all.log; task blysg3acv): their exit lines were not re-read in this session. Do not start a second copy; read the existing output first.
- Phone-pocket branch: claude/v15-phone-pocket. Head 89082f2 (notes) on top of 1c962d2 (Delete All round 2). Working tree has an uncommitted `memory/.records.jsonl` change as of L655.
- Merge conflict in a scratch merge: AmikaPhone/Models/PhoneModel.swift in wipeThisPhone. Keep both `PhonePocket.shared.deleteAll()` and `PhoneMindFiles.deleteAll()`.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
