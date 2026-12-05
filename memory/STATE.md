---
title: State
type: state
through: "2026-12-05T08:25:30.219Z"
newest: 2026-12-05
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I merged the lead's latest head (30e0f524), and the merge commit is `006e3a9`. Nothing is pushed yet: the repository checks (`check_all`) are running on the merged code, and I push only if they pass. - **Her mind's download section:** the lead's new Settings section now sits in the Her Mind group. - **Three new tests from the lead:** they opened the Settings tab directly. They now go through the shared helper: two open Her Mind, and the Pocket test opens About & Debug. - **Fix found by the checks:** the earlier run failed one test that searched PhoneViews.swift for the Watch link rows. That…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-150 Lead: send the verdict on deciding run 47485494026 (iPhone UI suite split into 'dynamic' and 'rest' shards, commit 0cc07275), and push the phone wave (hands, turn, pocket, ship, D-290 Settings section, memory, crisis-reach) to claude/v15-phone-amika. The DynamicType split waits on the agent's push; the agent merges the wave after the split (also D-248, D-265, D-260, D-266)
- [ ] T-051 [as of 2026-12-03] Lead: choose one option for the Touch Bar 'Element has no description' finding in run 47051041042 (dbb0d99): (1) skip Touch Bar elements narrowly, logged (the agent recommends this); (2) keep focus off the text field when the window opens; (3) keep failing. The agent then makes one change, runs once and reports; the lead merges claude/v15-desktop-c only at 18 of 18.
- [ ] T-063 [as of 2026-12-03] Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-087 [as of 2026-12-03] Lead: say when the macOS runner jam has cleared (lead's message, L6085). Until then ci.yml is dispatched only for a deciding run and the Intel runner only for a measurement needed now.
- [ ] T-030 [as of 2026-12-03] Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.

## Next
- [ ] T-151 [in progress] check_all is running in the background on the merged head 006e3a9 (ID bidde0l4w; output /tmp/claude-0/-home-user-Amika-Watch/01e77706-d0a1-5e07-8157-1aee4e54da80/tasks/bidde0l4w.output; log /tmp/claude-0/s/415220326351/scratchpad/checkall.log). When it prints EXIT=0: push claude/v15-phone-amika with `[skip ci]`, confirm the remote head with git ls-remote origin claude/v15-phone-amika (unverified), and send the lead the head and what each change rests on. If it fails, fix one thing, rerun, and report.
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
- `AmikaPhone/Views/SettingsGroupViews.swift`: `MindDownloadSection()` added after `LiteSettingsSection` so the lead's D-290 download section sits in the Her Mind group (L2832).
- `AmikaPhone/Views/PhoneViews.swift`: took the agent's side in the merge of 30e0f524 (`git checkout --ours`); the Settings root is the 7-group list (L2832).
- `AmikaCore/Tests/AmikaCoreTests/ResilienceAuditTests.swift`: line 136 now points at SettingsGroupViews.swift; the fix was committed before the merge (L2813).
- `AmikaPhoneUITests/PocketUITests.swift`: opens Settings via `SettingsNav.open(.about, in: app)` at line 10 (L2851).
- `AmikaPhoneUITests/MindDownloadUITests.swift`: opens Settings via `SettingsNav.open(.mind, in: app)` at line 48 (L2851).
- `AmikaPhoneUITests/LiteUITests.swift`: opens Settings via `SettingsNav.open(.mind, in: app)` at line 59 (L2851).
- `memory/decisions.md`: the agent's Settings decision saved as D-325 after its D-273 clashed with the lead's D-273 (L2859); the lead's version of this file was kept in the merge (L2832).
- `memory/STATE.md`, `memory/findings/apps.md`, `memory/findings/build.md`, `memory/findings/ci.md`: merge conflicts resolved in favour of the lead's and the agent's sides; `memory/findings/ci.md` had a conflict (L2815).
- local commit 006e3a9 on claude/v15-phone-amika: merge of lead head 30e0f524 with the Settings split; `[skip ci]`; not pushed (L2865).

## Done (recent)
- [x] T-153 Lead's D-290 MindDownloadSection merged into the Settings Her Mind group (AmikaPhone/Views/SettingsGroupViews.swift), L2832.
- [x] Merged origin/claude/epic-brown-wgr4lg head 30e0f524 into claude/v15-phone-amika locally as 006e3a9 (not pushed), L2865.
- [x] ResilienceAuditTests line 136 path fix committed before the merge (L2813). The earlier check_all run b8n3cmty8 was stopped with pkill (L2813).
- [x] Lead's three new UI tests (LiteUITests, MindDownloadUITests, PocketUITests) switched from app.tabBars.buttons["Settings"] to SettingsNav (L2851).
- [x] `swiftc -parse` on AmikaPhoneUITests and AmikaPhone/Views files passed; `python3 .github/scripts/check_guards.py` reported 15 guards, no problems (L2856).
- [x] D-325 saved for the Settings root and SettingsNav decision (L2859).
- [x] T-144 PhoneHome AX5 fix confirmed by run 47457820967 (Home AX5 passed).
- [x] 0f71ec1 (local, not pushed): 'iPhone Settings: a root list of groups that push sub-screens; DynamicType split by size with a 90 s reach budget [skip ci]'. Swift parse OK on touched files; check_guards: 15 guards, no problems.

## Open questions
- User: buy the paid Apple Developer account ($99/yr) for way 3 (TestFlight)? Without it the Watch app has no free install route found yet on iOS 27. [as of 2026-12-03]
- User: should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in the notes) has her never deny it; the user confirms or changes that. [as of 2026-12-03]
- Lead: is 'No, I'm an AI. Your AI companion, and still me.' the right repair for an are-you-human question? Not decided (T-057). [as of 2026-12-04]
- User: T-003 vision route V1 or V2 (D-06) is still unasked; the agent must ask the user, per the notes. [as of 2026-12-04]

## Key context
- Pinned goal and done-when are in the project's GOAL section; the librarian does not change it.
- Branches: lead origin/claude/epic-brown-wgr4lg; working claude/v15-phone-amika. Lead pushed 30e0f524 (phone wave incl. D-290, memory, mind, eval, bake-off, crisis-reach r1).
- Lead's rules: push only `[skip ci]` to claude/v15-phone-amika while the lead runs (R-010: do not push while a macOS run is in progress; R-011: runner jam limits).
- AmikaPhone now links MindLlama; its XCFramework comes from tools/mind/fetch_llama_xcframework.sh, which phone-mind is wiring into every xcodegen workflow (lead's message).
- check_all: `bash .github/scripts/check_all.sh`; check_guards: `python3 .github/scripts/check_guards.py`; parse: `/opt/swift/usr/bin/swiftc -parse`.
- Linux Swift toolchain: `/opt/swift/usr/bin`; not on PATH (F-build-65).
- Settings root: PhoneSettingsView in AmikaPhone/Views/PhoneViews.swift; 7 group rows with ids settingsGroup.<bridge|hourly|voice|mind|privacy|appearance|about>, each pushing SettingsGroupScreen in AmikaPhone/Views/SettingsGroupViews.swift.
- UI tests open a Settings group with `SettingsNav.open(.group, in:)` (AmikaPhoneUITests/SettingsNav.swift). Do not use app.tabBars.buttons["Settings"].tap() directly.
- DynamicType reach budget 90 s; test testAReachForAMissingIdentifierGivesUpWithinTheBudget. Settings reach test has failed about 10 runs: F-ci-37, F-ci-39, F-ci-48, F-ci-53, F-apps-19, F-apps-32.
- Lead's deciding run 47485494026 runs the 'dynamic' shard (DynamicType, PhoneWiring, Pairing) and the 'rest' shard, from commit 0cc07275. Run 47474147288 hit its 115-minute iOS step limit; DynamicTypeUITests alone took 42 min in an earlier run.
- Bash tool moves commands past about 120 s to background (F-tools-31, F-tools-39); a foreground sleep chained with tail is blocked (F-tools-42) (also F-tools-34)
- [as of 2026-12-03] Intel run 47062525164 (61db26e, gemma3:4b, 4 threads, one slot): first word after a plain Talk 9.63 to 10.84 s; after learn with the old body 10.25 to 12.22 s; after learn with persona first 17.11 to 27.49 s. Its Measure step took 13.4 min; the persona/calls step took 19.6 min.

## Changed by the checks
- 2026-12-03: "Lead: review and merge claude/v15-trust-care. Origin has b226ac8 (the lead's own-voice and install-week merged in; check_all and standalone swift test passed). The tune gain is past noise (+0.045 and +0.051), but the crisis target (9 of 10…" was dropped (self-check, L6234: "299253d8 Merge claude/v15-trust-care: context orders withheld (event kept), honesty hedges repaired, crisis backstop misses carded, her words on a flagged turn…")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4301: "From the lead: merged b5abfdee (warm-up, flaky-test fix, learn with her persona prefix) into the lead and pushed (06a9143d)")
- 2026-12-03: "Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
- 2026-12-03: "Lead: merge claude/v15-mac-brain and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." became "Lead: merge claude/v15-mac-brain (head b5abfdee) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses." (self-check, L4253: "b5abfdee Merge the lead")
