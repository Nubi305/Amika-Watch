---
title: State
type: state
through: "2026-12-05T14:05:03.693Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The round-5 fixes are pushed to `claude/v15-phone-amika` (head `c6b876a`), and the lead has the full report. The full local check (`check_all`) passed first. None of this has run on macOS yet; the lead's next probe will judge it. **Fixes with a known cause (should pass in the probe):** - **Footer contrast:** every Settings footer now uses the app's palette text colour instead of the system grey (the Moments footer had measured 3.33:1). Same cause in other workers' files, so I fixed those too. - **"United States (default)" cut off:** the "Helpline country" title now sits above the country…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-156 Lead: merge claude/v15-phone-amika at c6b876a (pushed with [skip ci]; it merges the lead's fb088c10) and send one probe on DynamicType, MindDownload and SettingsGroups; the deciding run waits until that probe is green on all of them.
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-154 [in progress] Settle the Settings root clip from the lead's next probe on c6b876a: if the clip is gone, the large title was the clipped text; if it stays, the first row (Voice & Listening) under the bar is the cause and is fixed next. Also check the 'Wrong IP?' contrast failure: if it still fails, read the AUDIT-EVIDENCE-SHIFT-ALL lines for what moved. Fix at the cause, widen no audit rule (D-210), use palette colours.
- [ ] T-155 [blocked] Run the four failing tests green (apple dynamic and rest, wc-pair, and the Her Mind download test) on claude/v15-phone-amika. Blocked on the lead's merge and probe of c6b876a. wc-pair has not been examined yet. Report probe run ids and the commit list in the final message.
- [ ] T-125 Wait for the lead's deciding run on 9b7191e; read AUDIT-THREAD-REPLY, AUDIT-EVIDENCE-SHIFT-ALL for wiring-thread and DynamicType timing/Pair reach; fix from that evidence; check_all; push [skip ci]; report
- [ ] T-152 If run 47485494026's 'dynamic' shard runs long, tune the drags as the agent told the lead: fast drags with a slow final approach, or a shorter hold. The slow-drag cost (about 43 drags to reach the bottom of Settings at accessibilityXXXL) is an estimate, not measured.

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-127 [as of 2026-12-04] [blocked] Mac app (T-072): the one Touch Bar change in AmikaMacUITests/MacAuditRules.swift waits on the lead's choice in T-051.
- [ ] T-116 [as of 2026-12-04] Before committing memory/ files, check git diff HEAD~1 HEAD -- memory/STATE.md (F-tools-14).
- [ ] T-146 [as of 2026-12-04] Then run `/opt/swift/usr/bin/swift test --package-path AmikaCore` on its own (F-ci-21).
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
- `AmikaPhone/Views/PhoneViews.swift`: PhoneSettingsView uses an inline navigation title at accessibility text sizes (experiment to name the clipped text on the Settings root); pushed in c6b876a.
- `AmikaPhone/Views/SettingsGroupViews.swift`: BridgeSettingsSection's address field is rebuilt per text size with .id(typeSize) (guess for the 'Wrong IP?' contrast failure); pushed in c6b876a.
- `AmikaPhoneUITests/DynamicTypeUITests.swift`: auditClipped logs whether the app is in front and any system alerts, activates the app and retries once on a -902 error; pushed in c6b876a.
- `AmikaPhoneUITests/SettingsGroupsUITests.swift`: continueAfterFailure is set so each failed group audit prints its evidence; every group is audited; pushed in c6b876a.
- `AmikaPhoneUITests/MindDownloadUITests.swift`: reach() searches below then above and prints on-screen elements when text is clipped; pushed in c6b876a.
- `memory/` (notes): committed and pushed with c6b876a [skip ci]; a further notes commit was made at L3436, its push result not shown.
- Shared/CrisisCardView.swift, AmikaPhone/Views/PhoneBrainViews.swift and the palette-footer views: Settings footers in palette text (D-366) and the Helpline country title above its picker (D-367); pushed in c6b876a.
- AmikaPhone/Services/Notifications.swift, AmikaPhoneUITests/ResilienceUITests.swift, docs/PHONE_HOME.md: pushed in 5bd74e9.

## Done (recent)
- [x] T-151 Full local check on 8a974ba: `bash .github/scripts/check_all.sh` exited 0 (EXIT=0, L3420). Pushed claude/v15-phone-amika at c6b876a with [skip ci]; `git status` clean and rev-parse showed c6b876a.
- [x] Lead notified (L3424): commits 4209c86, d548ed9, 8a974ba and the notes; check_guards 15 of 15; swiftc -parse on touched files; none judged on macOS yet; asked for the probe on DynamicType, MindDownload and SettingsGroups.
- [x] T-150 Read the lead's probe run 47522393927 (apple job 145681414394) and its screenshots: pairing passed; failures named in context (also D-290, D-248, D-265, D-260, D-266)
- [x] Storage banner's Delete All opens Settings > Privacy & Data directly (commit 5bd74e9, pushed with notes 5eb19a0).
- [x] Pushed claude/v15-phone-amika to f1590af: Settings root of seven groups, merge of the lead's 30e0f524 as 006e3a9, and the three UI test files switched to SettingsNav.
- [x] Local commit 8a974ba on claude/v15-phone-amika (not pushed): the probe round fixes above.
- [x] Full check_all exited 0 on d548ed9 and 4209c86 (task bbe82vnof, L3389), after one earlier failure in an evals test that did not reproduce on rerun.
- [x] Local commit d548ed9 on claude/v15-phone-amika: MindDownloadUITests reach looks below and above and prints on-screen elements when text is clipped; notes committed with it. Not pushed.

## Open questions
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27. [as of 2026-12-03]
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that. [as of 2026-12-03]
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not decided (T-057). [as of 2026-12-04]
- User: T-003 vision route V1 or V2 (D-06) is still unasked; the agent must ask the user, per the notes. [as of 2026-12-04]

## Key context
- Branch claude/v15-phone-amika: pushed head c6b876a (L3420). Commits 8a974ba, d548ed9, 4209c86 are in it. Merging the lead's fb088c10 is the lead's job (T-156).
- check_all: `bash .github/scripts/check_all.sh`; check_guards: `python3 .github/scripts/check_guards.py` (15 guards, no problems on 8a974ba); parse: `/opt/swift/usr/bin/swiftc -parse`. Linux Swift toolchain at /opt/swift/usr/bin, not on PATH (F-build-65).
- Lead's probe run 47522393927 (apple job 145681414394): DynamicTypeUITests.swift:142 testKeyTextsAtAccessibilityXXXL failed with -902 'Invalid target app 16275'; MindDownloadUITests.swift:75 testTheProgressShowsOnTheCardAndPassesTheAudit 'Text clipped'; SettingsGroups dark 'Text clipped' on Settings-privacy 'United States (default)' (fixed in 4209c86, so the probe ran older code); light 'Contrast…
- Probe screenshots: at accessibility sizes the Settings root's large title and first row (Voice & Listening) scroll up under the DemoModeBanner (AmikaPhone/Views/DemoModeBanner.swift); which is clipped is not yet shown.
- Settings root: PhoneSettingsView (AmikaPhone/Views/PhoneViews.swift); 7 group rows with ids settingsGroup.<bridge|hourly|voice|mind|privacy|appearance|about>, each pushing SettingsGroupScreen (AmikaPhone/Views/SettingsGroupViews.swift). UI tests open a group with `SettingsNav.open(.group, in:)` (AmikaPhoneUITests/SettingsNav.swift); do not tap app.tabBars.buttons["Settings"] directly.
- Lead's rules: push only `[skip ci]` while the lead runs (R-010: do not push while a macOS run is in progress; R-011: runner jam limits). The lead's bar: fix at the cause, widen no audit rule (D-210), contrast uses palette colours, every change gets its tests (R-003).
- Run 47514814572 (first CI run of Settings groups, head 5eb19a0 era): apple (dynamic) failure 145657982010, apple (rest) failure 145657982025, wc-pair failure 145657982027. Settings footers measured 3.33:1 contrast in the Her Mind screen (AUDIT-MEASURED AUDIT-MIND-ASK-default, L3142). Clipped text in MindDownloadUITests with no element name (AUDIT-MIND-ASK-default 'Text clipped').
- Lead's deciding run 47485494026 ran the 'dynamic' shard (DynamicType, PhoneWiring, Pairing) and the 'rest' shard from commit 0cc07275. Run 47474147288 hit its 115-minute iOS step limit; DynamicTypeUITests alone took 42 min in an earlier run.
- Bash tool moves commands past about 120 s to background (F-tools-31, F-tools-39); foreground waits past 600 s are moved too (F-tools-47, F-tools-50). Use a background run and read its output file (also F-tools-42, F-tools-34)
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min [as of 2026-12-03].
- The first check_all run (d548ed9+4209c86) failed once in test_brains.py::test_the_swift_brain_answers_the_harness_on_every_flow; a rebuild and rerun passed, and the full rerun exited 0.
- The Settings root's Demo Mode banner is DemoModeBanner (AmikaPhone/Views/DemoModeBanner.swift), applied by demoModeBanner(_:) to each tab (D-129).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
