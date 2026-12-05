# Compile request

Changing this file alone, in a push without `[skip ci]`, starts `.github/workflows/compile.yml` on that branch:
the iPhone and Watch apps are built for testing (every unit and UI test target compiled, nothing run). Use it before
reporting a round that touches AmikaPhone, AmikaWatch or their test targets (F-build-75). ci.yml ignores a docs-only
push, so no deciding run starts. Write one line below with the branch and why.

- lead: first request (compile.yml added)
- lead 831f580b: F-build-78 fix, phone-ship round 3, phone-turn round 2, before the next deciding run
- phone-turn round 3 (claude/v15-phone-turn 3de40a7): PhoneHerMind, answerOnIPhone on her mind, turnVerdict, PhoneHands screened, Delete All memory
- crisis-reach (claude/v15-crisis-reach): round 3, the crisis screen's Settings line in AmikaPhone/Views/SettingsGroupViews.swift
- lead 520a1625: first probe (D-364), run 47514814572's iPhone failures with the Pair Bridge fix and the DT clip evidence probe: AmikaPhoneUITests/DynamicTypeUITests/testKeyTextsAtAccessibilityXXXL AmikaPhoneUITests/PairingUITests/testSettingsPairBridgeOpensTheScanner AmikaPhoneUITests/SettingsGroupsUITests AmikaPhoneUITests/MindDownloadUITests AmikaPhoneUITests/PocketUITests
- phone-turn round 4 (claude/v15-phone-turn 9a1ebfb): TurnVerdicts in PhoneModel, PhoneProtectedFolders + HerMemoryFiles in PhoneHerMind
- lead b4a63919: second probe (D-364), PocketUITests with reveal() (58b85d3d) after run 47522393927 ran the old test code probe: AmikaPhoneUITests/PocketUITests
- phone-turn round 5 (claude/v15-phone-turn 2d062f6): BrainLearner in PhoneHerMind and PhoneModel (heard/replied), reprotect non-fatal
- lead e0197ea6: third probe (D-364), phone-amika round 5 (c6b876a: footers, helpline country row, MindDownload reach, inline Settings title, DT -902 retry) probe: AmikaPhoneUITests/DynamicTypeUITests/testKeyTextsAtAccessibilityXXXL AmikaPhoneUITests/MindDownloadUITests AmikaPhoneUITests/SettingsGroupsUITests AmikaPhoneUITests/CrisisUITests AmikaPhoneUITests/PairingUITests
- phone-turn round 7 (claude/v15-phone-turn 3af9a7e): async onPhone + verdict on every ending, MacPresence routing, BridgePairing in client(), TurnOverlap busy line, PhoneHerMind learn queue file + foreground observers, WipeFence Chat guard
- phone-amika 497793a: probe 47550242118 round (ask and Bonjour help one paragraph per row, Settings key = first row D-97201, inline Lab/group titles, Bridge field per text size), lead 1ab2bb7 merged probe: AmikaPhoneUITests/DynamicTypeUITests/testKeyTextsAtAccessibilityXXXL AmikaPhoneUITests/MindDownloadUITests/testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit
- phone-hands (claude/v15-phone-hands 9a92756): DeleteAllUITests field wait 20 s + alert asked again (run 47537418155 flake) probe: AmikaPhoneUITests/DeleteAllUITests
- phone-amika ac01739: probe again (47561575276 stopped at build-for-testing on DeviceDayUITests:52, fixed by the lead's 827491c) probe: AmikaPhoneUITests/DynamicTypeUITests/testKeyTextsAtAccessibilityXXXL AmikaPhoneUITests/MindDownloadUITests/testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit
- phone-amika 824ee15: probe 2 (Lab audit, Settings groups dark, onboarding fresh install, helpline country, MindDownload ask one audit per position); no clip rule (D-97202 awaits the user) probe: AmikaPhoneUITests/PhoneLabUITests/testLabPassesTheAccessibilityAudit AmikaPhoneUITests/SettingsGroupsUITests/testAccessibilityAuditOnEveryGroupInDark AmikaPhoneUITests/OnboardingUITests/testAFreshInstallWalksEveryStepAndEveryStepPassesTheAudit AmikaPhoneUITests/CrisisUITests/testHelplineCountryIsChosenOnItsOwnScreen AmikaPhoneUITests/MindDownloadUITests/testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit
- phone-amika d8d7927a: evidence probe for D-97202 (Voice dark and Pair XXXL audited at two positions, all printed) and the MindDownload ask with the fast reach probe: AmikaPhoneUITests/AuditEvidenceUITests AmikaPhoneUITests/MindDownloadUITests/testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit
