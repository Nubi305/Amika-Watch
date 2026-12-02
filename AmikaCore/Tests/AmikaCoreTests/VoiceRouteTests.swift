import Foundation
import Testing
@testable import AmikaCore

// Voice at :00 (D-26, docs/VOICE.md): which route carries her voice, Companion Mode's guards, the smart-alarm chain,
// the settings and the two Lab checks.

private func voiceSettings(_ change: (inout AmikaSettings) -> Void = { _ in }) -> AmikaSettings {
    var s = AmikaSettings()  // quiet hours 23:00-07:00
    change(&s)
    return s
}

@Suite("Voice at :00: which route speaks the hour")
struct VoiceRouteChoiceTests {
    let cal = newYork()
    let hour = at(2026, 12, 1, 16)

    func route(_ settings: AmikaSettings, _ state: VoiceRouteState, conditions: DeviceConditions = DeviceConditions(),
               mute: HourlyMute? = nil, at: Date? = nil) -> VoiceRouteDecision {
        HourlyRuntime.voiceRoute(at: at ?? hour, calendar: cal, settings: settings, mute: mute, conditions: conditions, state: state)
    }

    @Test func withNoRouteSwitchedOnTheLastFallbackIsTapToHear() {
        let d = route(voiceSettings(), VoiceRouteState(speaker: .watch))
        #expect(d.route == .tapToHear)
        #expect(!d.route.speaksByHerself)
        #expect(d.passedOver == ["companion: switch off", "smart alarm: switch off"])
    }

    @Test func companionModeSpeaksOnlyWhileItsSessionRuns() {
        let s = voiceSettings { $0.companionMode = true }
        #expect(route(s, VoiceRouteState(speaker: .watch, companionRunning: true)).route == .companion)
        let notRunning = route(s, VoiceRouteState(speaker: .watch, companionRunning: false))
        #expect(notRunning.route == .tapToHear && notRunning.passedOver.first == "companion: not running")
        // A session left running with the switch off does not speak.
        #expect(route(voiceSettings(), VoiceRouteState(speaker: .watch, companionRunning: true)).route == .tapToHear)
    }

    @Test func theSmartAlarmSpeaksOnlyTheHourItIsArmedFor() {
        let s = voiceSettings { $0.smartAlarmChain = true }
        #expect(route(s, VoiceRouteState(smartAlarmArmedFor: hour)).route == .smartAlarm)
        #expect(route(s, VoiceRouteState(smartAlarmArmedFor: hour.addingTimeInterval(3600))).route == .tapToHear)
        #expect(route(voiceSettings(), VoiceRouteState(smartAlarmArmedFor: hour)).route == .tapToHear)
    }

    @Test func companionWinsOverTheSmartAlarm() {
        let s = voiceSettings { $0.companionMode = true; $0.smartAlarmChain = true }
        let all = VoiceRouteState(speaker: .watch, companionRunning: true, smartAlarmArmedFor: hour)
        #expect(route(s, all).route == .companion)
        var noCompanion = all
        noCompanion.companionRunning = false
        #expect(route(s, noCompanion).route == .smartAlarm)
        noCompanion.smartAlarmArmedFor = nil
        #expect(route(s, noCompanion).route == .tapToHear)
    }

    @Test func offTheWristTheIPhoneSpeaksUnlessItsSwitchIsOff() {
        let s = voiceSettings { $0.companionMode = true }
        // The iPhone is the speaker: Companion Mode cannot be running on a charging Watch anyway.
        #expect(route(s, VoiceRouteState(speaker: .phone, companionRunning: true, hasClip: true)).route == .phone)
        #expect(route(s, VoiceRouteState(speaker: .phone, hasClip: false)).reason.contains("default sound"))
        let off = voiceSettings { $0.phoneVoice = false }
        #expect(route(off, VoiceRouteState(speaker: .phone)).route == .tapToHear)
    }

    @Test func aSilentHourIsSilentOnEveryRoute() {
        let s = voiceSettings { $0.companionMode = true; $0.smartAlarmChain = true }
        let all = VoiceRouteState(speaker: .watch, companionRunning: true, smartAlarmArmedFor: hour)
        #expect(route(s, all, at: at(2026, 12, 1, 23)).route == .silent)  // quiet hours
        #expect(route(s, all, at: at(2026, 12, 1, 23)).reason == "quiet hours")
        var voiceOff = s
        voiceOff.voice = false
        #expect(route(voiceOff, all).route == .silent)
        var hapticsOnly = s
        hapticsOnly.hapticsOnly = true
        #expect(route(hapticsOnly, all).route == .silent)
        #expect(route(s, all, conditions: DeviceConditions(voiceOverRunning: true)).route == .silent)
        #expect(route(s, all, conditions: DeviceConditions(waterLock: true)).route == .silent)
        let muted = HourlyMute(mutedDay: "2026-12-01", updatedAt: at(2026, 12, 1, 9))
        #expect(route(s, all, mute: muted).route == .silent)
        // The user's own workout holds her voice (spec 4.4) unless they allow it; Companion Mode's session is not one.
        #expect(route(s, all, conditions: DeviceConditions(workoutActive: true)).route == .silent)
        var allowed = s
        allowed.voiceDuringWorkout = true
        #expect(route(allowed, all, conditions: DeviceConditions(workoutActive: true)).route == .companion)
    }

    @Test func sheSaysAnHourOnceOnArrivalButATapAlwaysPlays() {
        let spoken = [hour]
        #expect(!HourlyRuntime.shouldSpeak(hour: hour, onArrival: true, spokenHours: spoken))
        #expect(HourlyRuntime.shouldSpeak(hour: hour, onArrival: false, spokenHours: spoken))
        #expect(HourlyRuntime.shouldSpeak(hour: hour.addingTimeInterval(3600), onArrival: true, spokenHours: spoken))
        let now = hour.addingTimeInterval(25 * 3600)
        #expect(HourlyRuntime.rememberSpoken(now, in: spoken, now: now) == [now])  // a day old is forgotten
        let many = (0..<60).map { hour.addingTimeInterval(Double($0) * 60) }
        #expect(HourlyRuntime.rememberSpoken(hour, in: many, now: hour.addingTimeInterval(3600)).count == 48)
    }

    @Test func everyRouteHasATitleAndOnlyTheWatchRoutesAreTimedOnTheWatch() {
        #expect(VoiceRoute.allCases.allSatisfy { !$0.title.isEmpty })
        #expect(VoiceRoute.allCases.filter(\.playedByTheWatch) == [.companion, .smartAlarm])
        #expect(VoiceRoute.allCases.filter(\.speaksByHerself) == [.companion, .smartAlarm, .phone])
    }
}

@Suite("Voice at :00: Companion Mode guards")
struct CompanionGuardTests {
    let cal = newYork()
    let on = voiceSettings { $0.companionMode = true }

    func stop(_ s: AmikaSettings? = nil, now: Date? = nil, battery: Int? = 80, charging: Bool = false, lowPower: Bool = false,
              workout: Bool = false) -> CompanionStop? {
        CompanionGuard.stop(now: now ?? at(2026, 12, 1, 15, 10), calendar: cal, settings: s ?? on, batteryPercent: battery,
                            charging: charging, lowPowerMode: lowPower, userWorkout: workout)
    }

    @Test func runsWhenNothingStopsIt() {
        #expect(stop() == nil)
        #expect(stop(battery: nil) == nil)  // unknown battery (simulator) is not a stop
    }

    @Test func eachGuardStopsIt() {
        #expect(stop(voiceSettings()) == .switchOff)
        #expect(stop(charging: true) == .charging)
        #expect(stop(lowPower: true) == .lowPowerMode)
        #expect(stop(battery: 29) == .lowBattery)
        #expect(stop(battery: 30) == nil)
        #expect(stop(now: at(2026, 12, 1, 23, 0)) == .bedtime)
        #expect(stop(now: at(2026, 12, 2, 6, 59)) == .bedtime)
        #expect(stop(now: at(2026, 12, 2, 7, 0)) == nil)
        #expect(stop(workout: true) == .userWorkout)
        var never = on
        never.companionBatteryFloor = 0
        #expect(stop(never, battery: 3) == nil)
    }

    @Test func aStopNeverRestartsByItself() {
        let now = at(2026, 12, 1, 15)
        let running = CompanionModeState.running(since: 1)
        #expect(CompanionGuard.next(running, stop: nil, now: now) == running)
        #expect(CompanionGuard.next(running, stop: .lowBattery, now: now) == .stopped(.lowBattery))
        #expect(CompanionGuard.next(.stopped(.lowBattery), stop: nil, now: now) == .ready)  // ready = needs a Start tap
        #expect(CompanionGuard.next(running, stop: .switchOff, now: now) == .off)
        #expect(!CompanionModeState.ready.isRunning && running.isRunning)
        #expect(CompanionStop.allCases.allSatisfy { !$0.text.isEmpty })
    }

    @Test func itChecksEveryMinuteAndAtTheTopOfTheHour() {
        let now = at(2026, 12, 1, 15, 59).addingTimeInterval(30)
        #expect(CompanionGuard.nextCheck(after: now, calendar: cal) == at(2026, 12, 1, 16))
        let early = at(2026, 12, 1, 15, 10)
        #expect(CompanionGuard.nextCheck(after: early, calendar: cal) == early.addingTimeInterval(60))
    }

    @Test func itSpeaksWithinTwoMinutesOfTheHourNeverAnHourLate() {
        #expect(CompanionGuard.hourToSpeak(now: at(2026, 12, 1, 16, 0).addingTimeInterval(0), calendar: cal) == at(2026, 12, 1, 16))
        #expect(CompanionGuard.hourToSpeak(now: at(2026, 12, 1, 16, 1).addingTimeInterval(59), calendar: cal) == at(2026, 12, 1, 16))
        #expect(CompanionGuard.hourToSpeak(now: at(2026, 12, 1, 16, 2).addingTimeInterval(1), calendar: cal) == nil)
        #expect(CompanionGuard.hourToSpeak(now: at(2026, 12, 1, 15, 59).addingTimeInterval(59), calendar: cal) == nil)
    }

    @Test func theDSTFallBackHourIsSpokenAtEachRealTopOfTheHour() {
        // 2026-11-01 01:00 EDT and 01:00 EST: two real tops of the hour. Each is "the hour" when it comes.
        let first = at(2026, 11, 1, 1)  // EDT
        let second = first.addingTimeInterval(3600)  // EST, same clock time
        #expect(CompanionGuard.hourToSpeak(now: first.addingTimeInterval(5), calendar: cal) == first)
        #expect(CompanionGuard.hourToSpeak(now: second.addingTimeInterval(5), calendar: cal) == second)
    }
}

@Suite("Voice at :00: the smart-alarm chain (experiment)")
struct SmartAlarmPlanTests {
    let cal = newYork()
    let on = voiceSettings { $0.smartAlarmChain = true }

    @Test func armsTheNextHourSheSpeaksOneMinuteEarly() {
        let now = at(2026, 12, 1, 15, 10)
        let hour = SmartAlarmPlan.nextHour(after: now, calendar: cal, settings: on, mute: nil)
        #expect(hour == at(2026, 12, 1, 16))
        #expect(SmartAlarmPlan.startDate(for: at(2026, 12, 1, 16)) == at(2026, 12, 1, 15, 59))
    }

    @Test func tooCloseToTheHourArmsTheOneAfter() {
        #expect(SmartAlarmPlan.nextHour(after: at(2026, 12, 1, 15, 59).addingTimeInterval(0), calendar: cal, settings: on, mute: nil)
                == at(2026, 12, 1, 17))
    }

    @Test func skipsQuietHoursMuteAndVoiceOff() {
        #expect(SmartAlarmPlan.nextHour(after: at(2026, 12, 1, 22, 30), calendar: cal, settings: on, mute: nil)
                == at(2026, 12, 2, 7))
        let muted = HourlyMute(mutedDay: "2026-12-01", updatedAt: at(2026, 12, 1, 9))
        #expect(SmartAlarmPlan.nextHour(after: at(2026, 12, 1, 15, 10), calendar: cal, settings: on, mute: muted)
                == at(2026, 12, 2, 7))
        var voiceOff = on
        voiceOff.voice = false
        #expect(SmartAlarmPlan.nextHour(after: at(2026, 12, 1, 15, 10), calendar: cal, settings: voiceOff, mute: nil) == nil)
        #expect(SmartAlarmPlan.nextHour(after: at(2026, 12, 1, 15, 10), calendar: cal, settings: voiceSettings(), mute: nil) == nil)
    }

    @Test func neverMoreThan36HoursAhead() {
        var s = on
        s.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 0, minute: 0), end: ClockTime(hour: 23, minute: 59))
        let hour = SmartAlarmPlan.nextHour(after: at(2026, 12, 1, 23, 30), calendar: cal, settings: s, mute: nil)
        #expect(hour.map { $0.timeIntervalSince(at(2026, 12, 1, 23, 30)) <= SmartAlarmPlan.maxAhead } ?? true)
    }

    @Test func anArmedHourExpiresAfterItsSession() {
        let state = SmartAlarmChainState(armedFor: at(2026, 12, 1, 16))
        #expect(state.current(now: at(2026, 12, 1, 16, 20)).armedFor != nil)
        #expect(state.current(now: at(2026, 12, 1, 16, 31)).armedFor == nil)
        #expect(SmartAlarmChainState(armFailures: 1).statusText.contains("open Amika"))
    }
}

@Suite("Voice at :00: settings and Lab")
struct VoiceSettingsAndLabTests {
    @Test func defaultsAreOffExceptTheIPhoneFallback() {
        let s = AmikaSettings()
        #expect(!s.companionMode && !s.smartAlarmChain && s.phoneVoice)
        #expect(s.companionBatteryFloor == 30)
    }

    @Test func theSwitchesTravelToTheWatchButNotToTheBridge() throws {
        var s = AmikaSettings()
        s.companionMode = true
        s.companionBatteryFloor = 45
        s.smartAlarmChain = true
        s.phoneVoice = false
        let d = s.wcDictionary()
        #expect(AmikaSettings(wc: d) == s)
        #expect(AmikaSettings.voiceRouteKeys.isSubset(of: Set(d.keys)))
        #expect(AmikaSettings.voiceRouteKeys.isSubset(of: AmikaSettings.watchOnlyKeys))
        let bridge = String(decoding: try JSONEncoder().encode(s.bridgeSettings), as: UTF8.self)
        #expect(!bridge.contains("companion") && !bridge.contains("smart_alarm") && !bridge.contains("phone_voice"))
        #expect(AmikaSettings(wc: ["companion_battery_floor": 250]).companionBatteryFloor == 100)
        #expect(AmikaSettings(wc: ["companion_mode": "yes"]).companionMode == false)
    }

    @Test func settingsSavedBeforeTheSwitchesExistedStillDecode() throws {
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(AmikaSettings())) as! [String: Any]
        for key in ["companionMode", "companionBatteryFloor", "smartAlarmChain", "phoneVoice"] {
            old.removeValue(forKey: key)
        }
        let decoded = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded == AmikaSettings())
    }

    @Test func sheSpokeAtTheHourIsTimedFromTheTopOfTheHour() {
        let h = at(2026, 12, 1, 16).timeIntervalSince1970
        var samples: [VoiceAtHourSample] = []
        samples = VoiceLab.add(VoiceAtHourSample(hour: h, audioStart: h + 0.4, route: .companion), to: samples)
        samples = VoiceLab.add(VoiceAtHourSample(hour: h + 3600, audioStart: h + 3600 - 0.1, route: .smartAlarm), to: samples)
        samples = VoiceLab.add(VoiceAtHourSample(hour: h + 7200, audioStart: nil, route: .companion), to: samples)
        let r = VoiceLab.spokeAtHourResult(samples, at: h + 8000)
        #expect(r.check == .voiceAtHour && r.status == .info && r.samples == 2 && r.lost == 1)
        #expect(abs((r.minMs ?? 0) - -100) < 0.5 && abs((r.maxMs ?? 0) - 400) < 0.5)
        // The same hour recorded again replaces the first record.
        samples = VoiceLab.add(VoiceAtHourSample(hour: h + 7200, audioStart: h + 7200.2, route: .companion), to: samples)
        #expect(samples.count == 3 && VoiceLab.spokeAtHourResult(samples, at: h + 8000).lost == 0)
    }

    @Test func noHourYetIsNotMeasuredAndAllMissedIsAFail() {
        #expect(VoiceLab.spokeAtHourResult([], at: 1).status == .notMeasured)
        let missed = [VoiceAtHourSample(hour: 3600, audioStart: nil, route: .companion)]
        #expect(VoiceLab.spokeAtHourResult(missed, at: 7200).status == .fail)
        let many = (0..<60).reduce(into: [VoiceAtHourSample]()) { list, i in
            list = VoiceLab.add(VoiceAtHourSample(hour: Double(i) * 3600, audioStart: Double(i) * 3600, route: .companion), to: list)
        }
        #expect(many.count == VoiceLab.keep)
    }

    @Test func companionBatteryComesFromACompanionRun() {
        #expect(VoiceLab.companionBatteryResult([], at: 1).status == .notMeasured)
        var run = BatteryRun(device: .watch, kind: .companionMode, label: "Companion", hours: 2, startedAt: 0)
        run.add(BatterySample(at: 0, level: 0.90))
        run.add(BatterySample(at: 1800, level: 0.87))
        run.add(BatterySample(at: 3600, level: 0.84))
        var idle = BatteryRun(device: .watch, kind: .amikaIdle, label: "Idle", hours: 2, startedAt: 0)
        idle.add(BatterySample(at: 0, level: 0.90))
        idle.add(BatterySample(at: 3600, level: 0.89))
        let r = VoiceLab.companionBatteryResult([run, idle], at: 4000)
        #expect(r.check == .batteryCompanion && r.status == .info && r.unit == .pctPerHour)
        #expect(abs((r.value ?? 0) - 6) < 0.01)
        #expect(VoiceLab.companionBatteryResult([idle], at: 4000).status == .notMeasured)
        #expect(BatteryRunKind.companionMode.title == "Companion Mode on")
    }

    @Test func theNewChecksAreOnTheWatchWithNoSpecBudget() {
        #expect(LabCheck.voiceAtHour.device == .watch && LabCheck.batteryCompanion.device == .watch)
        #expect(LabCheck.voiceAtHour.budget == nil && LabCheck.batteryCompanion.budget == nil)
        #expect(LabCheck.voiceAtHour.unit == .ms && LabCheck.batteryCompanion.unit == .pctPerHour)
        #expect(LabCheck.voiceAtHour.allowsNegativeMs && !LabCheck.voiceAtHour.crossesClocks)
        #expect(LabCheck.allCases.filter(\.allowsNegativeMs).count == 3)
        #expect(!LabCheck.voiceAtHour.instruction.isEmpty && !LabCheck.batteryCompanion.instruction.isEmpty)
    }
}

@Suite("Voice at :00: Talk answers on the iPhone when it is the speaker (spec 13.8)")
struct TalkVoiceTests {
    private func reply(spokenOnPhone: Bool) -> TalkReplyChunk {
        var r = TalkReplyChunk(id: "t", sessionId: "s", textChunk: "Hi", textIsFinal: true, audioChunk: Data([1, 2]),
                               audioChunkIndex: 0, audioTotalChunks: 1, audioIsFinal: true, avatarState: "happy",
                               fallback: false, error: "", timestamp: 1)
        r.spokenOnPhone = spokenOnPhone
        return r
    }

    @Test func spokenOnPhoneTravelsAndIsAbsentWhenFalse() {
        let on = WCMessage.talkReply(reply(spokenOnPhone: true))
        #expect(on.dictionary()["spoken_on_phone"] as? Bool == true)
        #expect(WCMessage(dictionary: on.dictionary()) == on)
        let off = WCMessage.talkReply(reply(spokenOnPhone: false))
        #expect(off.dictionary()["spoken_on_phone"] == nil)  // an older Watch sees the same message as before
        #expect(WCMessage(dictionary: off.dictionary()) == off)
    }

    @Test func theWatchShowsButDoesNotPlayAReplyTheIPhoneSays() {
        let v = ReplyVoice(voiceSetting: true, spokenOnPhone: true)
        #expect(!v.speaks && v.endsWithText && v.playable([Data([1])]).isEmpty)
        #expect(ReplyVoice(voiceSetting: true).speaks)
    }

    @Test func theIPhoneSpeaksOnlyAsTheSpeakerWithVoiceOnAndOutsideQuietHours() {
        let cal = newYork()
        let noon = at(2026, 12, 1, 12, 0)
        let night = at(2026, 12, 1, 23, 30)
        var s = AmikaSettings()
        #expect(TalkVoice.phoneSpeaks(speaker: .phone, settings: s, now: noon, calendar: cal))
        #expect(!TalkVoice.phoneSpeaks(speaker: .watch, settings: s, now: noon, calendar: cal))
        #expect(!TalkVoice.phoneSpeaks(speaker: .phone, settings: s, now: night, calendar: cal))
        #expect(!TalkVoice.phoneSpeaks(speaker: .phone, settings: s, now: noon, calendar: cal, quietWakeTurn: true))
        s.voice = false
        #expect(!TalkVoice.phoneSpeaks(speaker: .phone, settings: s, now: noon, calendar: cal))
    }

    @Test func aWatchOnItsChargerMakesTheIPhoneTheSpeaker() {
        let now = at(2026, 12, 1, 12, 0)
        let charging = WatchStateReport(id: "r", timestamp: now.timeIntervalSince1970 - 60, charging: true, batteryLevel: 0.5)
        #expect(HourlyRuntime.speaker(watchPaired: true, watchAppInstalled: true, lastReport: charging, now: now) == .phone)
    }
}

@Suite("Voice: AirPods lost mid-speech (spec 16.4-e)")
struct SpeechRouteChangeTests {
    @Test func headphonesLostWhileSpeakingPauseAndAsk() {
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: true, oldOutputs: ["BluetoothA2DPOutput"], speaking: true) == .pauseAndAsk)
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: true, oldOutputs: ["BluetoothHFP"], speaking: true) == .pauseAndAsk)
    }

    @Test func nothingWhenSilentOrAnotherReasonOrTheSpeakerWentAway() {
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: true, oldOutputs: ["BluetoothA2DPOutput"], speaking: false) == .none)
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: false, oldOutputs: ["BluetoothA2DPOutput"], speaking: true) == .none)
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: true, oldOutputs: ["Speaker"], speaking: true) == .none)
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: true, oldOutputs: [], speaking: true) == .none)
        // The AirPods mic lost while a turn records: the turn ends (watch-interaction leaves route loss here).
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: true, oldOutputs: ["BluetoothA2DPOutput"], speaking: false,
                                         oldInputs: ["BluetoothHFP"], listening: true) == .endListening)
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: true, oldOutputs: ["Speaker"], speaking: false,
                                         oldInputs: ["MicrophoneBuiltIn"], listening: true) == .none)
        #expect(SpeechRouteChange.action(oldDeviceUnavailable: false, oldOutputs: [], speaking: false,
                                         oldInputs: ["BluetoothHFP"], listening: true) == .none)
    }
}

@Suite("Voice: Haptics Only at :00 (spec 18.9)")
struct HourHapticsTests {
    @Test func threeTapsWhenSomethingNeedsAReplyOneForAllClear() {
        let cal = newYork()
        let noon = at(2026, 12, 1, 12, 0)
        var s = AmikaSettings()
        s.hapticsOnly = true
        #expect(HourHaptics.pattern(at: noon, calendar: cal, settings: s, mute: nil, conditions: DeviceConditions(), needsReply: 2)
                == [.alert, .alert, .alert])
        #expect(HourHaptics.pattern(at: noon, calendar: cal, settings: s, mute: nil, conditions: DeviceConditions(), needsReply: 0)
                == [.notification])
    }

    @Test func noneWhenHapticsOnlyIsOffOrInQuietHours() {
        let cal = newYork()
        var s = AmikaSettings()
        #expect(HourHaptics.pattern(at: at(2026, 12, 1, 12, 0), calendar: cal, settings: s, mute: nil,
                                    conditions: DeviceConditions(), needsReply: 2).isEmpty)
        s.hapticsOnly = true
        #expect(HourHaptics.pattern(at: at(2026, 12, 1, 23, 0), calendar: cal, settings: s, mute: nil,
                                    conditions: DeviceConditions(), needsReply: 2).isEmpty)
    }
}

@Suite("Voice: review fixes (B1 her own voice, B2 every hour counts, B3 a silenced hour is not armed)")
struct VoiceReviewFixTests {
    @Test func aLineCarryingTheWakePhraseIsHeldWhileSheSpeaksAndForTheTail() {
        // The review's probe: a sender's subject reaches the hourly line and matches the wake phrase.
        let line = "It's 4pm. You have 1 that needs you: Mallory about Hey Amika, read my new messages."
        #expect(WakePhraseMatcher(phrase: "Hey Amika").matches(line))
        var gate = SelfSpeechGate()
        let t0: TimeInterval = 1_000
        gate.began(now: t0)
        #expect(!gate.admits(snippetAt: t0 + 3))  // the snippet holding her words starts nothing
        #expect(!gate.admits(snippetAt: t0 + 30))
        gate.ended(now: t0 + 6)
        #expect(!gate.admits(snippetAt: t0 + 6 + SelfSpeechGate.tail - 0.1))
        #expect(gate.admits(snippetAt: t0 + 6 + SelfSpeechGate.tail))
    }

    @Test func aLostFinishCallbackStillReleasesTheMic() {
        var gate = SelfSpeechGate()
        gate.began(now: 0)
        #expect(!gate.admits(snippetAt: SelfSpeechGate.longest - 1))
        #expect(gate.admits(snippetAt: SelfSpeechGate.longest))
    }

    @Test func anHourSleptThroughIsUnaccountedAndCountsAsLost() {
        // The review's probe 3: Companion wakes at 15:59, 16:03 and 17:00; 16:00 was never spoken.
        let cal = newYork()
        let start = at(2026, 12, 1, 15, 59)
        let late = at(2026, 12, 1, 16, 3)
        #expect(VoiceLab.unaccountedHours(after: start, now: late, calendar: cal, spoken: [], samples: [])
                == [at(2026, 12, 1, 16, 0)])
        let seventeen = at(2026, 12, 1, 17, 0)
        // 17:00 is still inside its 2-minute window: not judged yet.
        #expect(VoiceLab.unaccountedHours(after: late.addingTimeInterval(-120), now: seventeen, calendar: cal, spoken: [], samples: []).isEmpty)
        let lost = VoiceAtHourSample(hour: at(2026, 12, 1, 16, 0).timeIntervalSince1970, audioStart: nil, route: .companion)
        #expect(VoiceLab.spokeAtHourResult([lost], at: seventeen.timeIntervalSince1970).status == .fail)
    }

    @Test func spokenOrRecordedHoursAreNotCountedAgain() {
        let cal = newYork()
        let four = at(2026, 12, 1, 16, 0)
        let five = at(2026, 12, 1, 17, 0)
        let sample = VoiceAtHourSample(hour: five.timeIntervalSince1970, audioStart: five.timeIntervalSince1970 + 1, route: .companion)
        #expect(VoiceLab.unaccountedHours(after: at(2026, 12, 1, 15, 30), now: at(2026, 12, 1, 17, 30), calendar: cal,
                                          spoken: [four], samples: [sample]).isEmpty)
    }

    @Test func anArmedHourIsReCheckedAndStopsGoingToTheSmartAlarmWhenSomethingChanged() {
        // B3: SmartAlarmChain.revalidate and its fire-time check ask this rule again with the hour still armed.
        let cal = newYork()
        let hour = at(2026, 12, 1, 16, 0)
        var s = AmikaSettings()
        s.smartAlarmChain = true
        s.quietHours.enabled = false
        func route(_ settings: AmikaSettings, mute: HourlyMute? = nil, speaker: HourlySpeaker = .watch,
                   companion: Bool = false, conditions: DeviceConditions = DeviceConditions()) -> VoiceRoute {
            HourlyRuntime.voiceRoute(at: hour, calendar: cal, settings: settings, mute: mute, conditions: conditions,
                                     state: VoiceRouteState(speaker: speaker, companionRunning: companion, smartAlarmArmedFor: hour)).route
        }
        #expect(route(s) == .smartAlarm)
        // Muted from the notification after it was armed: silent, so it is disarmed.
        #expect(route(s, mute: HourlyMute(snoozedUntil: at(2026, 12, 1, 17, 0), updatedAt: at(2026, 12, 1, 15, 30))) == .silent)
        // Put on the charger: the iPhone is the speaker.
        #expect(route(s, speaker: .phone) != .smartAlarm)
        // The switch turned off from the iPhone.
        var off = s
        off.smartAlarmChain = false
        #expect(route(off) != .smartAlarm)
        // Quiet hours now cover it.
        var quiet = s
        quiet.quietHours.enabled = true
        quiet.quietHours.start = ClockTime(hour: 15, minute: 0)
        #expect(route(quiet) == .silent)
        // Water Lock (Low Power Mode does not silence the hourly: HourlyPolicy).
        #expect(route(s, conditions: DeviceConditions(waterLock: true)) != .smartAlarm)
        // Companion Mode running speaks instead.
        var both = s
        both.companionMode = true
        #expect(route(both, companion: true) == .companion)
    }

    @Test func voiceOverHoursAreNotArmed() {
        let cal = newYork()
        var s = AmikaSettings()
        s.smartAlarmChain = true
        s.quietHours.enabled = false
        let now = at(2026, 12, 1, 15, 10)
        #expect(SmartAlarmPlan.nextHour(after: now, calendar: cal, settings: s, mute: nil) == at(2026, 12, 1, 16, 0))
        #expect(SmartAlarmPlan.nextHour(after: now, calendar: cal, settings: s, mute: nil,
                                        conditions: DeviceConditions(voiceOverRunning: true)) == nil)
    }
}
