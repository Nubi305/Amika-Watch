---
title: State
type: state
through: "2026-12-05T13:02:32.684Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Two of the four CI failures are fixed locally; none of this is pushed yet. A full local check (`check_all`) is running, and I'm waiting on the lead's test run (probe 47522393927) for evidence on the rest. | Failure from run 47514814572 | Cause | Fix | |---|---|---| | Two footer contrast failures (Her Mind: art footer; Moments footer measured 3.33:1) | The default grey that iOS gives section footers | Every Settings section footer now uses the app's palette text colour (`.amikaText`), as Delete All's footer already did. That touches files other workers own (Moments, Lite, Her mind, Your day,…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-150 Lead: send the evidence from probe run 47522393927 (the failing lines and the Settings root screenshot), promised about 40 minutes after 12:58 UTC; the agent's fixes for the Settings failures wait on it (also D-290, D-248, D-265, D-260, D-266)
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-151 [in progress] check_all is running in the background on the local commit 4209c86 (checkall log: /tmp/claude-0/s/415220326351/scratchpad/checkall.log; exit code is written to /tmp/claude-0/s/415220326351/scratchpad/checkall.exit). Uncommitted: AmikaPhoneUITests/MindDownloadUITests.swift (reach() now searches below then above; prints on-screen elements and adds a screenshot when text is clipped). When check_all passes: commit the test file, push claude/v15-phone-amika with `[skip ci]`, confirm with git ls-remote origin claude/v15-phone-amika, and report the commits to the lead.
- [ ] T-154 Read the lead's probe run 47522393927 log and screenshots once they arrive. Name the clipped text on the Settings root list at the largest text size and the element-less clips in the Her Mind download test; fix each at its cause, widen no audit rule (D-210), and use palette colours for contrast.
- [ ] T-155 The lead's bar: run a probe on claude/v15-phone-amika that runs the four failing tests green (apple dynamic and apple rest failures, wc-pair failure, and the Her Mind download test's failures in run 47514814572). Report the probe run ids and the commit list in the final message. The wc-pair failure has not been examined yet.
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
- AmikaPhoneUITests/MindDownloadUITests.swift: reach() searches below, then above; prints on-screen elements and adds describeElementless shot when text is clipped. Uncommitted, swiftc -parse OK (L3165).
- Shared/CrisisCardView.swift: CrisisSettingsRows shows the Helpline country title above the picker so the picker gets the full row width; committed in 4209c86 (L3101, L3118).
- AmikaPhone/Views/PhoneBrainViews.swift: Her mind footer draws .amikaText; committed in 4209c86 (L3088-L3098).
- AmikaPhone/Interaction/HeartRelay.swift, AmikaPhone/Views/DayContextViews.swift, AmikaPhone/Views/LiteViews.swift, AmikaPhone/Views/ModelDownloadViews.swift, AmikaPhone/Views/PresenceSettingsSection.swift, AmikaPhone/Views/SettingsGroupViews.swift, AmikaPhone/Views/VoiceSettingsViews.swift: every Settings section footer uses .amikaText (palette text, not system grey); committed in 4209c86 (L3083).
- AmikaPhone/Services/Notifications.swift: AppNavigator gains settingsPath and openDeleteAll(); the storage banner's Delete All uses it. Pushed in 5bd74e9 (L2930, L2946).
- AmikaPhoneUITests/ResilienceUITests.swift: storage banner test checks the Settings tab is selected, Privacy & Data opens, and the Delete All row is tappable; pushed in 5bd74e9 (L2939).
- docs/PHONE_HOME.md: documents the banner's direct Delete All path (AppNavigator.openDeleteAll, settingsPath); pushed in 5bd74e9 (L2943).
- memory/.records.jsonl, memory/STATE.md: notes commits; last pushed as 5eb19a0 (L2984).

## Done (recent)
- [x] Storage banner's Delete All opens Settings > Privacy & Data directly (commit 5bd74e9, pushed with notes 5eb19a0), as the lead decided (L2922, L2946).
- [x] Pushed claude/v15-phone-amika to f1590af: Settings root of seven groups, the merge of the lead's 30e0f524 as 006e3a9, and the three UI test files switched to SettingsNav (L2895).
- [x] Notes commit e859946 pushed (L2916).
- [x] Read run 47514814572: apple (dynamic) and apple (rest) failed, and so did wc-pair; the first Settings-group CI run (L3139).
- [x] Merged the lead's origin/claude/epic-brown-wgr4lg (fb088c1) into claude/v15-phone-amika (L3028).
- [x] Local commit 4209c86 (not pushed): Settings footers in palette text, and the Helpline country title above its picker (L3118).
- [x] T-153 Lead's D-290 MindDownloadSection merged into the Settings Her Mind group (AmikaPhone/Views/SettingsGroupViews.swift), L2832.
- [x] ResilienceAuditTests line 136 path fix committed before the merge (L2813). The earlier check_all run b8n3cmty8 was stopped with pkill (L2813).

## Open questions
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27. [as of 2026-12-03]
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that. [as of 2026-12-03]
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not decided (T-057). [as of 2026-12-04]
- User: T-003 vision route V1 or V2 (D-06) is still unasked; the agent must ask the user, per the notes. [as of 2026-12-04]

## Key context
- Branches: lead's origin/claude/epic-brown-wgr4lg (fb088c1 merged in). Working claude/v15-phone-amika; push only that branch. Lead's rules: push only `[skip ci]` while the lead runs (R-010: do not push while a macOS run is in progress; R-011: runner jam limits).
- Lead's bar for the four failing tests (cross-session message, L2922-L3023 window): fix at the cause, widen no audit rule (D-210), contrast uses palette colours (as DeleteAllSection does), every change gets its tests (R-003).
- Run 47514814572 (first CI run of Settings groups, head 5eb19a0 era): apple (dynamic) failure 145657982010, apple (rest) failure 145657982025, wc-pair failure 145657982027. Settings footers measured 3.33:1 contrast in the Her Mind screen (AUDIT-MEASURED AUDIT-MIND-ASK-default, L3142). Clipped text in MindDownloadUITests with no element name (AUDIT-MIND-ASK-default 'Text clipped').
- Lead's probe run 47522393927 (compile.yml probe step, D-364; a push that changes docs/compile/REQUEST.md without [skip ci] starts compile.yml). Its probe runs only the iPhone UI tests the request names, once, after the build.
- check_all: `bash .github/scripts/check_all.sh`; check_guards: `python3 .github/scripts/check_guards.py`; parse: `/opt/swift/usr/bin/swiftc -parse`. Linux Swift toolchain: `/opt/swift/usr/bin`, not on PATH (F-build-65).
- Settings root: PhoneSettingsView (AmikaPhone/Views/PhoneViews.swift); 7 group rows with ids settingsGroup.<bridge|hourly|voice|mind|privacy|appearance|about>, each pushing SettingsGroupScreen in AmikaPhone/Views/SettingsGroupViews.swift. UI tests open a group with `SettingsNav.open(.group, in:)` (AmikaPhoneUITests/SettingsNav.swift); do not tap app.tabBars.buttons["Settings"] directly.
- DynamicType reach budget 90 s; test testAReachForAMissingIdentifierGivesUpWithinTheBudget. The Settings reach test has failed about 10 runs: F-ci-37, F-ci-39, F-ci-48, F-ci-53, F-apps-19, F-apps-32.
- Lead's deciding run 47485494026 ran the 'dynamic' shard (DynamicType, PhoneWiring, Pairing) and the 'rest' shard from commit 0cc07275. Run 47474147288 hit its 115-minute iOS step limit; DynamicTypeUITests alone took 42 min in an earlier run.
- Bash tool moves commands past about 120 s to background (F-tools-31, F-tools-39); foreground waits past 600 s are moved too (F-tools-47, F-tools-50). Use a background run and read its output file (also F-tools-42, F-tools-34)
- Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min [as of 2026-12-03].
- Pinned goal and done-when are in the project's GOAL section; the librarian does not change it.
- Branches: lead origin/claude/epic-brown-wgr4lg; working claude/v15-phone-amika. Lead pushed 30e0f524 (phone wave incl. D-290, memory, mind, eval, bake-off, crisis-reach r1).

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
