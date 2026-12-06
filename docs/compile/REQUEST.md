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
- phone-hands (claude/v15-phone-hands 9a92756): DeleteAllUITests field wait 20 s + alert asked again (run 47537418155 flake) probe: AmikaPhoneUITests/DeleteAllUITests
- phone-turn rounds 8-9 (claude/v15-phone-turn 634594e): careFirst + herReady, onPhone verdict bounded 2 s, MacAway never-paired line, Deadline.value #isolation + GCD timer (PhoneModel, PhoneHands, PhoneBrain callers), StreamingRelay started-words count + heardWords, PhoneModel heardKept after Stop, PhoneHerMind.wipe comment
- phone-turn round 10 (claude/v15-phone-turn def35e7): Watch Stop heard_words (WatchViewModel.stop, VoicePlayer.playedFrames/readsText, ReplyVoiceQueue sentenceWords), PhoneModel WatchStops + heardKept nonisolated(nonsending) (fixes 47566985901 'sending herTurn'), PhoneHerMind heardCut + learnsAtKeep false
- phone-turn hold items 1-2 + review rounds 6/8 (claude/v15-phone-turn 396846b): merge of the lead 3b1a4ea, PhoneModel bounded verdict on her own path + MacAway herReady + await herTurn.settled before the Stop cut, StreamingRelay newTurn/speakingHere (Stop with nothing played records 0), BrainPhoneTurn.settled nonisolated(nonsending), Watch VoicePlayer.playedFrames Int64 (arm64_32)
- phone-turn head (claude/v15-phone-turn 2537017): the lead 2f250ae2 merged into hold items 1-2 and review rounds 6/8; compile of the head itself (the lead's ask)
- phone-turn head (claude/v15-phone-turn d1bc04f): the lead d52299f0 merged; app review round 6 (PhoneModel verdict re-read in care + before replied, heardAtStop, MacNeed reach), Watch AudioManager framesAtPause, core rounds 9-10 (forget unrecorded, owed in order, readAlone removed)
- phone-turn head (claude/v15-phone-turn 4b91932): app review round 7 (MacNeed clause reach; AmikaCore only), core round 11-1 (BrainLearn pairedOut), TurnVerdicts.timing; compile of the head
- phone-turn head (claude/v15-phone-turn afce077): the lead 40cb9b5 merged (phone-mind, phone-pocket, phone-ship); PhonePocket.shared.screened wired in answerOnIPhone; app round 7 Stop/broken-stream re-read; core 11-3 TurnVerdicts order of first asks; app round 8 MacNeed by who does the verb
- phone-pocket (claude/v15-phone-pocket): the lead 051e78f7 merged (phone-turn's PhonePocket.screened); Device day UI: a Watch Talk's crisis screen time in the report's pocket lines, script.tN.screen_ms on every scripted turn probe: AmikaPhoneUITests/DeviceDayUITests
