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
- phone-amika a0f18bd: probe 47531554516 round (alert answered, download screen, country screen, Settings unstraddled) probe: AmikaPhoneUITests/DynamicTypeUITests/testKeyTextsAtAccessibilityXXXL AmikaPhoneUITests/MindDownloadUITests
- phone-amika 395571a: probe 47538123209 round (download row first, DT clears both bars, Pair searching row wraps) probe: AmikaPhoneUITests/DynamicTypeUITests/testKeyTextsAtAccessibilityXXXL AmikaPhoneUITests/MindDownloadUITests
- phone-amika 395571a again: run 47543231632 failed both tests at app.launch (background assertion timed out on the runner); MindDownload progress passed probe: AmikaPhoneUITests/DynamicTypeUITests/testKeyTextsAtAccessibilityXXXL AmikaPhoneUITests/MindDownloadUITests/testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit
- phone-amika 8897e33: probe 47545200417 round (DT clears the top bar moving down, MindDownload reach for a text taller than the gap) probe: AmikaPhoneUITests/DynamicTypeUITests/testKeyTextsAtAccessibilityXXXL AmikaPhoneUITests/MindDownloadUITests/testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit
