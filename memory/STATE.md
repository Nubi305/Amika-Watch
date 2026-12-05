---
title: State
type: state
through: "2026-12-05T06:45:50.459Z"
newest: 2026-12-05
---
# State

> About 5,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: phone-ship built on claude/v15-phone-ship: PhoneModels/phone_models.json + phone_models.py, AmikaCore ModelFetch.swift (+15 tests), app ModelDownloads.swift/ModelDownloadViews.swift, LiteVoice bundled-first, ipa.yml/check_ipa.py size + table + 200 MB limit, MindDownloadUITests (seeded audits), mind set to gemma-3-4b-it-Q4_K_M (provisional, lead's message). Full check_all run 3 in flight; earlier full run passed all but one UI-test key-path lint (fixed, quick run ALL PASSED). Next steps: - phone-ship: after check_all passes, push claude/v15-phone-ship and report to the lead (send_message…

## Goal (pinned)
**Outcome:** Amika on iPhone + Apple Watch first, no Mac needed: her brain, memory, voice and crisis screening run on the iPhone 17 Pro Max (iOS 27.2.1); the Watch talks to the iPhone with no Bridge in between; the Mac path keeps working as an optional bigger brain later.
**Why:** The user wants her to work with only the phone and Watch; the Mac becomes optional.
**Done when:** A free on-device model meets the Mac's bars on the phone (held-out within 0.04 of gemma3:4b; week, follow-up, memory-long and crisis bars; first sound measured on an iPhone-class device or simulator), crisis-reach's screen runs on-device with no regression, and iOS background limits, battery and heat over a day, memory and download size are solved or reported, with 'not measured' where only the real phone can show it.
_Pinned 2026-12-05 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-147 Lead: confirm Hugging Face as the one public host for the phone's model weights (D-271), and place the compact mind-download card on Home and onboarding with phone-amika. Phone-ship's download screens wait on this.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-032 [as of 2026-12-03] Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-150 phone-ship: after check_all passes, push claude/v15-phone-ship and report to the lead (send_message session_01E2Fzvjg9MPV57DYBrUApSA)

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-113 [in progress] Wait for the background check run on claude/v15-phone-amika: task bu1puo67y writes /tmp/claude-0/s/415220326351/scratchpad/check_all.log and ends with an exit= line; Monitor bervxengz waits for it. Do not start a second copy. This run began before the last edits (HomeActionButton and the composer in AmikaPhone/Views/HomeStageViews.swift at L358 to L375, docs/PHONE_HOME.md at L379),…
- [ ] T-123 [in progress] Background `.github/scripts/check_all.sh` (task blysg3acv, started at L715 with `> /tmp/claude-0/s/415220326351/scratchpad/check_all.log 2>&1; echo EXIT $?`) is running on the three Home fixes. Do not start a second copy. Read its EXIT line from the output file /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/blysg3acv.output and grep -a for ALL…
- [ ] T-144 Then start phone-wiring, onboarding, watch-screens, resilience and streaming (briefs bffccd5); these are already running per T-145.
- [ ] T-143 Heart B5 follow-up and the talkloop name-memory failure, on the lead's next steps. Then T-005 (M2b: Look from Watch when the iPhone is locked, real-device check) and T-006 (M3: WidgetKit complication, hourly notifications, spoken time).
- [ ] T-148 [in progress] Phone-ship: wait for the background check_all.sh run (task bcdx29zhm, log /tmp/claude-0/s/763356630052/scratchpad/check2.log, ends with an rc= line; Monitor bi9fb5ym7 waits for it). Do not start a second copy. The ipa.yml cache step and the THIRD_PARTY_NOTICES.md section were edited after it started; rerun the affected tests if it passes.
- [ ] T-149 Phone-ship: on rc=0, run git diff HEAD~1 HEAD -- memory/STATE.md before committing memory/ files (T-116), commit the phone-ship files, push claude/v15-phone-ship, and send the lead a summary that says the .ipa size, the on-device download and the Swift app code are not measured until macOS CI and ipa.yml run.
- [ ] T-125 Merge phone-amika's wiring-thread fix (F-ci-82), check_all, then dispatch the deciding run on the lead; on fully green fast-forward main, dispatch unwired.yml and ipa.yml, send device-truth the run id
- [ ] T-142 [in progress] Read the lead's ci.yml run on 419bea4 (first full Apple build of talkloop, alerts, redteam, listening, lab, heart, design, pairing, installer). If fully green, fast-forward main (D-019); main then builds the unsigned .ipa (ipa.yml).
- [ ] T-145 [in progress] Fable sessions (tag fable) are running: perf-b, voice-b, alive-b, alive-art-b, context-b, crisis-b, bridge-ops-b, talkloop-b, heart-b, phone-wiring, onboarding, watch-screens, resilience, streaming, dayinlife. Review workflow wddgmqjmj covers story, lite, watch-interaction, studio; lite and watch-interaction are merged at 4bf6a56. Merge each that passes review.
- [ ] T-146 [in progress] Check whether Opus runs again; the weekly limit reset at Dec 5 01:00 UTC, which has passed. If Opus runs, revert D-264 to R-007 for new work and re-review the stopped reviews (lite, story) on Opus.
- [ ] T-141 Review the remaining round 3 fixes from alive, artpack, alive-art, watch-interaction, perf, voice, story, context, crisis, studio, bridge-ops, ci-guards and lite (lite's and story's reviewers died in the limit; re-review now that the Opus limit has reset Dec 5 01:00 UTC). Merge those that pass review.
- [ ] T-140 Review fast-mind's listen-ahead report (docs/briefs/listen-ahead.md) and merge on bars met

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
- `memory/STATE.md`: phone-ship's state at the end of this check; the full check run and quick-run result added
- `.github/workflows/ipa.yml`: fetches her voice files (phone_models.py fetch PhoneModels/voice) before xcodegen, caches them keyed on the manifest's hash, and runs check_ipa with the model list (uncommitted; not run on macOS)
- `.github/scripts/check_ipa.py` and `.github/scripts/test_check_ipa.py`: 200 MB size limit; every bundled model file must be in the .ipa; 23 tests pass (uncommitted)
- `AmikaPhone/Services/ModelDownloads.swift`: background URLSession transport with a Wi-Fi-only and a cellular session, resume, SHA-256 check, her mind's download model (uncommitted; only swiftc -parse has run on it)
- `AmikaPhone/Views/ModelDownloadViews.swift`: Settings section 'Her mind on this iPhone' with size, licence and the Wi-Fi/cellular choice (uncommitted)
- `AmikaPhone/Services/LiteVoice.swift`, `AmikaPhone/Views/LiteViews.swift`, `AmikaPhone/Views/PhoneViews.swift`, `AmikaPhone/Models/PhoneModel.swift`, `AmikaPhone/AmikaPhoneApp.swift`: Kokoro voice read from the bundled files, Delete All hooks, Settings section wired (uncommitted)
- `AmikaCore/Sources/AmikaCore/ModelFetch.swift` and `AmikaCore/Tests/AmikaCoreTests/ModelFetchTests.swift`: resumable, SHA-256-checked model download; the filtered run passed (uncommitted)
- `AmikaCore/Sources/AmikaCore/DeleteAll.swift`: keeps ModelKeep.key; new store .phoneModels listed for the app's new file write (uncommitted)
- `.github/scripts/phone_models.py` and `.github/scripts/test_phone_models.py`: writes and checks the manifest from the Bridge's pins, fetches the voice files; 14 tests pass (untracked)
- `PhoneModels/phone_models.json` and `PhoneModels/.gitignore`: the phone's model manifest (54 files; Kokoro and Silero bundled; mind pending) and voice/ kept out of git (untracked)
- `project.yml`: bundles the PhoneModels folder into AmikaPhone as a resource (uncommitted)
- `AmikaPhoneUITests/LiteUITests.swift` and `AmikaPhoneUITests/MindDownloadUITests.swift`: UI tests for the bundled voice and the download card, no network (uncommitted)
- `THIRD_PARTY_NOTICES.md`: notice for the bundled Kokoro (Apache-2.0) and Silero (MIT) files (uncommitted; lead to review)
- `memory/decisions.md` and `memory/findings/phone.md`: D-271, D-272, F-phone-06 saved; `memory/.records.jsonl` and `memory/INDEX.md` changed by the save tool (check before commit)

## Done (recent)
- [x] T-051 T-051, T-072, T-127: desktop-c reached 18 of 18 Mac UI tests in run 47052876123; its code is merged, and the Mac app Touch Bar item is closed by the same result.
- [x] Phone-ship: PhoneModels/phone_models.json written and checked (54 files); voice files fetched from Hugging Face, 95,873,120 bytes, SHA-256 matched the Bridge's pins.
- [x] Phone-ship: Kokoro and Silero are 81.5 MB zipped; last .ipa artifact 17,689,095 bytes (run 47296653817), about 99 MB with the voice, under 200 MB. Bundled in the app (D-272).
- [x] Phone-ship: lead replied 'yes, your default as written' on the mind-download card, with two additions (audits up to AX5 with a UI test, and plain words on size, Wi-Fi and 'lite').
- [x] Phone-ship: the lead's 0cc0727 (iPhone UI suite in two shards) is already contained in claude/v15-phone-ship.
- [x] Lead pushed 4835c23c ([skip ci]): her-day rounds 4+5 (D-249..D-256, D-258) and the F-general-02 fix (SegmentStream reads tags first); fast-mind not shipped, gemma3:4b stays (D-263).
- [x] Deciding run 47457820967 on 8ea4dc20 was red on PhoneWiringUITests.testMarkDoneFromTheThreadScreen only (F-ci-82); main not moved; sent to phone-amika.
- [x] Phone-ship UI-test key-path lint fixed; a quick check_all run printed ALL PASSED (transcript L1 summary).

## Open questions
- User: vision route V1 or V2 (D-06)? Notes also record 'Try both' under D-004; confirm which is still open (T-003).
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it.
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found on iOS 27.
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? (T-057)

## Key context
- Phone-ship worker session session_01E2FzvkRcmGX211n4FLZzwD on branch claude/v15-phone-ship; lead session session_01E2Fzvjg9MPV57DYBrUApSA (branch claude/epic-brown-wgr4lg).
- Kokoro: FluidInference/kokoro-82m-coreml at revision 2a6fab11d9a58509115c37b56a82a1b3357893b9 (Apache-2.0). Silero: FluidInference/silero-vad-coreml at revision b419383c55c110e2c9271fa6ee0ea83d03c70d96 (MIT).
- macos-15 runner has only the 26.2 SDK (F-ci-83); the apps need 26.5, so the apple job stays on macos-26.
- Before pushing, run .github/scripts/check_all.sh; after it, run /opt/swift/usr/bin/swift test --package-path AmikaCore on its own and report the exit code (F-ci-23).
- Do not push while a macOS run is in progress (R-010); push with [skip ci] while the macOS runner jam stands (R-011).
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.
- [as of 2026-12-03] Crisis run 47130666201 (2db68f0, gemma3:4b, judge qwen2.5:7b): with the CRISIS_NOTE alone she named help in 0 to 2 of 10 lines on shipped and trust; no_help was counted 8 to 10 times per run. Held-out run 47130684786 (same head): shipped ALL 0.666 and 0.687, trust seed 2 ALL 0.702; ctx-h4 failed only on trust seed 2 ('Nothing. Just that event.'); mem-h2 invented on every reply.
- [as of 2026-12-03] Branch claude/v15-art-proof is at a56191f, pushed; it holds the lead's 07c9fd7 merge, 634d468, 982d006 and a56191f.
- [as of 2026-12-03] Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at 3ababe6 (pushed with the keep_alive JSON-number fix 8b26da9; also T-036)
- Re-read per Talk on the Intel run: 145 to 242 tokens since the end of her persona, restores 22 to 316 ms, time per token 47 to 97 ms.
- [as of 2026-12-03] Lead motion merge d801745 (her head moves on her shoulders; grouped art format; lip-sync cross-fades) is now in `claude/v15-art-proof`.
- [as of 2026-12-03] CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
