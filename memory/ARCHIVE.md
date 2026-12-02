---
title: Archive
type: archive
---
# Archive

Superseded decisions and retired entries, kept for reference.

## D-002 Look vision route waits for the user's approval
OpenAmika has no describe-one-photo call. Options: V1 mimic its browser camera client (/ws/camera + poll vision /api/latest), V2 a separate Ollama vision model called by the Bridge. Look stays mocked until the user picks. docs/DECISIONS.md D-06.
Why: spec section 9 M0 says a fallback for a missing OpenAmika endpoint needs the user's approval.

**Superseded 2026-12-02:** replaced by D-004

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["person","agent"]} -->

## D-006 Amika art: code-drawn vector Amika with all pet states for now
User's answer 2026-12-02: drawn vector Amika (idle, listening, thinking, talking, working, waiting for you, happy, sad, sleeping), replaceable by real PNGs later. No image generation (Higgsfield not authorized). If image generation is used later: make ONE image, show it, wait for the user's verdict.
Why: the user picked the recommended option.

**Superseded 2026-12-02:** replaced by D-008

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-003 Swift: logic in AmikaCore tested here; app code pushed to branch, main waits for Mac xcodebuild
User's answer 2026-12-02. Swift 6.2.4 (signature verified) is installed in /opt/swift in the cloud container; AmikaCore (pure Foundation logic) is built and tested here with swift test before each push. App-target code (SwiftUI, WatchConnectivity, HealthKit, AVFoundation, WidgetKit) cannot compile on Linux: it is kept thin and pushed to the work branch marked 'not compiled yet'; main is not fast-forwarded past it until the user runs xcodebuild test on their Mac and says it passed.
Why: the user chose this over attaching their Mac or keeping code unpushed; it keeps R-003 for everything that can be tested here.

**Superseded 2026-12-02:** replaced by D-010

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## D-021 ipa.yml gate: branch pushes build only when ipa.yml/check_ipa.py change
A push paths filter would also filter main, so a Linux gate job decides: main and workflow_dispatch always build; a claude/** push builds only when it changes .github/workflows/ipa.yml or .github/scripts/check_ipa.py (workflow_dispatch works only for workflows on the default branch).

**Superseded 2026-12-02:** replaced by D-022

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## D-025 voice-b: smart alarm not in this build (mindfulness keeps the one session type); wake detection deaf during her own voic
2026-12-02, branch claude/v15-voice-b. (1) AmikaWatch/Info.plist keeps mindfulness, drops alarm: SmartAlarmPlan.inThisBuild=false, the chain never arms, Settings say 'Not in this build'; WatchSessionTypeTests ties plist and flag. Rejected: keeping alarm (breaks heart's breathing session), listing both (Apple: one type; behaviour not measured). Needs the lead's D-number; user may reverse. (2) B1: ListeningMachine .ownVoice(until)/.ownVoiceEnded, tail 3 s, cap 60 s; Watch and iPhone captures drop audio while her voice plays. (3) B2: VoiceHourLedger + VoiceLab.unaccounted record every Companion/smart-alarm hour as spoken, late (>10 s) or missed when the app next runs. (4) B3: SmartAlarmPlan.disarmReason re-checked on mute, settings, foreground, session start and :00. (5) AudioDisruptionPolicy named in the brief does not exist on the lead; SpeechRouteChange stays the one policy.

**Removed 2026-12-02:** deleted from decisions.md by hand

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[]} -->
