---
title: State
type: state
through: "2026-12-05T09:16:43.423Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The adapter between my pocket code and phone-mind's `MindGovernor` is pushed (head 48d8672) and reported to the lead. The full `check_all.sh` passed after merging the lead's latest branch, which already included phone-mind's code: 1,638 AmikaCore tests. - **What it does:** it runs the governor's blocking calls off the main thread. It reports which engine actually loaded, because the governor gives the CPU when the GPU isn't allowed. It also passes the phone's heat through and remembers the model's memory size from llama.cpp. - **Tested:** 5 tests use a stand-in shaped like the governor. 5…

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
- [ ] T-156 [blocked] Wire `PocketMindHost` into AmikaPhone/Services or PhonePocket.swift (a few lines, behind a nil check): waits on the lead's answer to the question sent at L899. The app has no `PhoneMind` until the model download lands, so nothing calls the adapter yet.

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
- [ ] T-149 Lead: confirm the 'Pocket day' link added to the existing Lab screen (a file outside phone-pocket's owned list, reported at L558); nothing waits on it beyond confirmation.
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
- `AmikaCore/Sources/AmikaCore/PocketMindGovernor.swift`: moved here from AmikaCore/Integration/phone-mind/ in merge 48d8672; the MindGovernor conformance is now in the build.
- `AmikaCore/Tests/AmikaCoreTests/PocketMindGovernorTests.swift`: moved here from Integration in 48d8672; 5 tests pass on the real MindGovernor.
- `AmikaCore/Integration/phone-mind/README.md`: removed in 48d8672 (the Integration folder is no longer needed).
- `AmikaCore/Sources/AmikaCore/PocketMindAdapter.swift`: committed in e5f290b; PocketMindHost over PocketGovernorPort, runs the governor on a background queue.
- `AmikaCore/Sources/AmikaCore/PocketReload.swift`: committed in e5f290b; load made async throws.
- `AmikaCore/Tests/AmikaCoreTests/PocketTests.swift`: committed in e5f290b; FakeGovernor and 5 adapter tests.
- `AmikaPhone/Models/PhoneModel.swift`: wipeThisPhone keeps both PhonePocket.shared.deleteAll() and PhoneMindFiles.deleteAll() (merge 48d8672).
- `memory/STATE.md`, `memory/decisions.md`, `memory/findings/build.md`, `memory/findings/merge.md`, `memory/findings/mind.md`: lead's version taken, with this branch's lines unioned back in (48d8672). Pocket decisions D-279 to D-282 are the lead's numbering.
- `AmikaPhone/Services/PhoneMind.swift`: read-only here (lead's file, under #if canImport(MindLlama)); not yet connected to the adapter. (checked 2026-12-05: `AmikaPhone/Services/PhoneMind.swift` exists on disk)

## Done (recent)
- [x] T-151 phone-pocket round 2, item 2: PocketMindHost adapter committed and pushed as e5f290b with [skip ci] after check_all.sh exited 0 (1536 tests in 249 suites) (also T-150)
- [x] Merged the lead's branch (110 commits ahead, phone-mind's MindGovernor included) into claude/v15-phone-pocket as 48d8672, pushed with [skip ci]; check_all.sh exited 0 on the merged tree (1638 tests in 266 suites); 5 PocketMindGovernor tests pass.
- [x] Reported round 2 item 2 to the lead (L899) with the not-measured list: B7, B8, B9, B10 peak, the memory limit and tokens/s on his phone.
- [x] T-150 phone-mind's `Mind` code is on origin at 5692162 (fetched at L678; fd0979b is an ancestor), so the Mind code is no longer missing (also T-151, T-149)
- [x] Phone-pocket round 2, item 1 (Delete All stops a running pocket day and clears it from memory, with a test): pushed to claude/v15-phone-pocket at 1c962d2 with [skip ci]. `.github/scripts/check_all.sh` exited 0 (ALL PASSED, 1530 AmikaCore tests in 248 suites). Reported to the lead.
- [x] Scratch merge of claude/v15-phone-mind 5692162 into phone-pocket: 1,566 AmikaCore tests passed (L756). The worktree was removed; nothing from the merge was pushed.
- [x] Notes for phone-pocket pushed in 89082f2 (`[skip ci]`).
- [x] T-147 phone-pocket pushed at 885d2e3 after `check_all.sh` exited 0 (ALL PASSED, 1529 AmikaCore tests in 248 suites); reported to the lead at L558.

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr)? It is the only route for the increased-memory-limit and background-inference entitlements for phone-pocket; free versus paid stays his decision (lead's message, L432). Also the route for TestFlight (way 3) for the Watch app.

## Key context
- macOS runner jam (R-011): `[skip ci]` on intermediate pushes; ci.yml dispatch only for a deciding run.
- phone-mind: origin claude/v15-phone-mind at 5692162; its `MindGovernor` wraps a `MindEngine` (load(compute:threads:), unload, cancel, reply(_:onToken:), residentBytes). `MindCompute` is {gpu, cpu} only.
- Apple's capability table has no Increased Memory Limit or background-inference row; both are treated as absent (F-phone-06).
- Stop hook refuses to end a turn with unpushed commits (F-git-01).
- Account weekly usage limit reached about 17:40 UTC 2026-12-02; reset Dec 5 01:00 UTC. Opus sessions stopped; D-264 moved stopped work to Fable -b branches (E104, E177).
- Phone-pocket branch: claude/v15-phone-pocket. Head 89082f2 (notes) on top of 1c962d2 (Delete All round 2). Working tree has an uncommitted `memory/.records.jsonl` change as of L655.
- Merge conflict in a scratch merge: AmikaPhone/Models/PhoneModel.swift in wipeThisPhone. Keep both `PhonePocket.shared.deleteAll()` and `PhoneMindFiles.deleteAll()`.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)
- Lead branch claude/epic-brown-wgr4lg at 4835c23c (pushed, [skip ci]); main was last fast-forwarded to 2ed4045e (E153). Other branches: claude/v15-phone-brain at 3d74b75; claude/v15-art-proof at a56191f; claude/v15-mac-brain at 3ababe6; claude/v15-phone-amika head a4ee68a; claude/v15-design at af0b2bb0.
- macos-15 runner image has only the 26.2 SDK (F-ci-83). The daily ci.yml schedule runs on the lead and can cancel a dispatched run (F-ci-66); don't dispatch a deciding run on the lead between about 06:00 and 07:00 UTC.
- shellcheck is not on the PATH; installed with `uv tool install shellcheck-py` at /root/.local/bin/shellcheck (0.11.0.1).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
