---
title: State
type: state
through: "2026-12-05T07:09:58.834Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Item 1 is done but not pushed yet: `check_all.sh` is still running, and I'll push when it exits 0. Item 2 is waiting on phone-mind, whose branch has only notes so far and no `Mind` code to adapt to. Delete All now stops a running pocket day at once and clears it from memory, not just from storage. The changes: - `AmikaPhone/Services/PhonePocket.swift`: a new `deleteAll()`. - `AmikaPhone/Models/PhoneModel.swift`: one call to it inside `wipeThisPhone`. - A new test, `deleteAllStopsThePocketDay`, in the Pocket tests. It fails when that call is removed and passes with it, and all 28 Pocket tests…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-148 User: run the signing check in docs/LAB.md ('Pocket entitlements') on his Mac and report what a refusal says; the 'Not measured' entitlement row stays open until then.
- [ ] T-149 Lead: confirm the 'Pocket day' link added to the existing Lab screen (a file outside phone-pocket's owned list, reported at L558); nothing waits on it beyond confirmation.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-150 Lead: push phone-mind's `Mind` code with signatures to claude/v15-phone-mind. origin has only notes at fd7be72 (checked L588, L608); T-149 (the PocketMindHost adapter) is blocked until it lands.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.

## Next
- [ ] T-151 [blocked] phone-pocket round 2, item 2: write `PocketMindHost` adapter to phone-mind's real `Mind` API. Blocked on T-150. Once the branch has code: fetch claude/v15-phone-mind read-only, shape the adapter to its real API, test against a fake of that shape, do not merge their branch. Until then, report and stand by.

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
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).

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
- `AmikaPhone/Models/PhoneModel.swift`: wipeThisPhone now calls `PhonePocket.shared.deleteAll()` (one line, after the DeviceDiagnostics line), so Delete All stops a running pocket day. Uncommitted; in the check_all run bo6bmya66.
- `AmikaPhone/Services/PhonePocket.swift`: new `deleteAll()` stops the running pocket day at once and clears it from memory, not only the saved copy. Uncommitted.
- `AmikaCore/Tests/AmikaCoreTests/PocketTests.swift`: new test `deleteAllStopsThePocketDay` (source scan that wipeThisPhone contains `PhonePocket.shared.deleteAll()`). It fails with the call removed and passes with it; 28 Pocket tests pass. Uncommitted.
- `memory/` (notes): committed in c6d2ed9 on claude/v15-phone-pocket, pushed with [skip ci].
- `AmikaPhone/Views/PocketLabView.swift`: pocket-day JSON shared as text, no temp file (committed 885d2e3, because the DeleteAll audit failed on `.write(to:`).
- `AmikaPhone/Services/PhonePocket.swift`: records the memory limit at each launch (os_proc_available_memory plus footprint) for the pocket day (committed f29b97e / 885d2e3).
- `AmikaCore/Sources/AmikaCore/PocketLab.swift`: launch memory-limit fields (lowest and highest MB seen) in the pocket-day summary.
- `docs/LAB.md`: 'Pocket entitlements' section with the Mac signing check in plain steps; 'Not measured' line stays.

## Done (recent)
- [x] T-147 phone-pocket pushed at 885d2e3 after `check_all.sh` exited 0 (ALL PASSED, 1529 AmikaCore tests in 248 suites); reported to the lead at L558.
- [x] Notes for phone-pocket pushed in c6d2ed9 (`[skip ci]`).
- [x] Lead's round 2, item 1 (Delete All stops a running pocket day, with a test) written and checked locally: 28 Pocket tests pass; check_all running (bo6bmya66).
- [x] phone-pocket AmikaCore (PocketPolicy, PocketWake, PocketReload, PocketLab): `swift test --filter Pocket` passed 27 tests in 4 suites (L449).
- [x] Apple capability check: Background modes, Data protection and Extended Virtual Addressing listed; no Increased Memory Limit or background inference row (F-phone-06).
- [x] T-051 T-051, T-072, T-127: desktop-c reached 18 of 18 Mac UI tests in run 47052876123; Mac app Touch Bar item closed; only its notes commit f6978657 is not merged.
- [x] Lead's request handled: launch memory-limit recording in the pocket day and the Mac signing check written in docs/LAB.md (L435 to L448); committed f29b97e.
- [x] First full check_all run failed on AmikaCore swift test: everyStoringCallInTheAppsIsAListedStore flagged PocketLabView's write; fixed by sharing the JSON as text (L498, L508). Rerun started (bvx68dn0c).

## Open questions
- User: vision route V1 or V2 (D-06)?
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr)? It is the route for the Watch app on iOS 27 (way 3, TestFlight) and the only signing that can add increased-memory-limit and background inference for phone-pocket; without it both are absent and the policy treats them as absent. Free versus paid stays his decision (lead's message, L432).

## Key context
- Phone-pocket branch: claude/v15-phone-pocket. Pushed head c6d2ed9 (notes) on top of 885d2e3; round-2 Delete All edits are uncommitted in the working tree.
- phone-mind: branch claude/v15-phone-mind, origin head fd7be72 (notes only, 'Notes filed by context-librarian after the last turn of session fa7f166a', L609).
- Tests: `cd AmikaCore && PATH=/opt/swift/usr/bin:$PATH swift test --filter Pocket` (Linux). Filter by type name; alternations run only one suite (F-build-03). Full check: `.github/scripts/check_all.sh > <log> 2>&1; echo exit=$?` in the background, about 10 minutes; gate the push on its own exit code (F-tools-16).
- Full check: `.github/scripts/check_all.sh > <log> 2>&1; echo exit=$?`, about 10 minutes; run in the background (F-tools-31, F-tools-16); gate the push on its own exit code (also F-build-03)
- Phone-pocket bars (docs/PHONE_FIRST.md): B7 Talk answered with the app not in front; B9 battery at most 5% for 60 Talks and no `.serious` thermal state in 10 minutes; B10 static memory budget at most 4.5 GB (CI) and peak footprint on the phone. All phone-only bars are not measured yet.
- Intel run 47062525164 (61db26e, gemma3:4b): first word after a plain Talk 9.63 to 10.84 s. Crisis run 47130666201: CRISIS_NOTE alone named help in 0 to 2 of 10 lines on shipped and trust.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Mac: setup-mac.sh (D-023) picks B-hybrid at 16 GB+, B-lite under 16 GB or on Intel; never installs Ollama; not measured on a real Mac.
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
