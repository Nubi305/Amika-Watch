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

    @Test func aTalkTurnMadeOnTheWatchIsSpokenOnTheWatchUnlessItCharges() {
        // D-57, the reviewer's probe: report {charging: false, 7500 s old}, Watch paired and installed, Voice on,
        // outside quiet hours. The hourly's rule gives the iPhone; the Talk rule must not.
        let cal = newYork()
        let noon = at(2026, 12, 1, 12, 0)
        let s = AmikaSettings()
        let old = WatchStateReport(id: "r", timestamp: noon.timeIntervalSince1970 - 7500, charging: false, batteryLevel: 0.5)
        #expect(HourlyRuntime.speaker(watchPaired: true, watchAppInstalled: true, lastReport: old, now: noon) == .phone)
        #expect(TalkVoice.speaker(turnCharging: nil, lastReport: old) == .watch)
        let onPhone = TalkVoice.phoneSpeaks(turnCharging: nil, lastReport: old, settings: s, now: noon, calendar: cal)
        #expect(!onPhone)
        #expect(ReplyVoice(voiceSetting: true, spokenOnPhone: onPhone).speaks)
        // No report at all: the Watch.
        #expect(!TalkVoice.phoneSpeaks(turnCharging: nil, lastReport: nil, settings: s, now: noon, calendar: cal))
        // The last report says charging: the iPhone, however old the report.
        var charging = old
        charging.charging = true
        #expect(TalkVoice.phoneSpeaks(turnCharging: nil, lastReport: charging, settings: s, now: noon, calendar: cal))
        // What the turn itself says wins over the report, both ways.
        #expect(!TalkVoice.phoneSpeaks(turnCharging: false, lastReport: charging, settings: s, now: noon, calendar: cal))
        #expect(TalkVoice.phoneSpeaks(turnCharging: true, lastReport: old, settings: s, now: noon, calendar: cal))
        // Quiet hours and Voice off still silence the iPhone.
        #expect(!TalkVoice.phoneSpeaks(turnCharging: true, lastReport: nil, settings: s, now: at(2026, 12, 1, 23, 30), calendar: cal))
    }

    @Test func aTurnSaysWhetherTheWatchIsOnItsCharger() {
        for charging in [true, false, nil] as [Bool?] {
            let chunk = TalkChunk(id: "t", sessionId: "s", audioData: Data([1, 2]), chunkIndex: 0, totalChunks: 1, isFinal: true,
                                  timestamp: 5, context: WatchContext(charging: charging))
            guard case .talkRequest(let back)? = WCMessage(dictionary: WCMessage.talkRequest(chunk).dictionary()) else {
                Issue.record("talk_request did not round-trip")
                return
            }
            #expect(back.context.charging == charging)
        }
    }

    @Test func stopOnTheWatchCutsOnlyItsOwnTurnOnTheIPhone() {
        var q = PhoneReplyQueue<String>()
        let startsIdle = q.add("one", turnId: "a")          // idle: start saying
        let first = q.next()
        #expect(startsIdle && first == "one" && q.speakingTurn == "a")
        let queued = [q.add("two", turnId: "b"), q.add("two more", turnId: "b"), q.add("three", turnId: "c")]
        #expect(queued == [false, false, false])             // they wait their turn
        // A late Stop for an old turn (not being said, nothing waiting): nothing is cut, nothing dropped.
        let cutOld = q.stop(turnId: "old")
        #expect(!cutOld && q.waiting.count == 3)
        // Stop for a waiting turn: its replies go, the one being said goes on.
        let cutWaiting = q.stop(turnId: "b")
        #expect(!cutWaiting && q.waiting.map(\.turnId) == ["c"] && q.speakingTurn == "a")
        // Stop for the turn being said: cut her voice; the next turn's reply is still said.
        let cutSpeaking = q.stop(turnId: "a")
        let third = q.next()
        #expect(cutSpeaking && third == "three" && q.speakingTurn == "c")
        // A Stop for "a" arriving late, while "c" is said: "c" is not cut.
        let cutLate = q.stop(turnId: "a")
        let none = q.next()
        #expect(!cutLate && none == nil && q.speakingTurn == nil)
        let idleAgain = q.add("four", turnId: "d")
        #expect(idleAgain)
    }

    @Test func onlyOneLoopSaysTheRepliesEvenBeforeItTookTheFirst() {
        var q = PhoneReplyQueue<String>()
        let first = q.add("one", turnId: "a")
        let second = q.add("two", turnId: "b")   // before the loop's first next(): no second loop
        #expect(first && !second && q.started)
        // Stop empties the queue before the loop ran: the loop finds nothing and the next add starts a new one.
        _ = q.stop(turnId: "a")
        _ = q.stop(turnId: "b")
        let none = q.next()
        #expect(none == nil && !q.started)
        let again = q.add("three", turnId: "c")
        #expect(again)
    }

    @Test func aPlaybackNumberIsReadFromTheObjectWhileItLives() {
        final class Thing {}
        let numbers = PlaybackNumbers()
        let old = Thing(), new = Thing()
        numbers.set(1, for: old)
        #expect(numbers.number(for: old) == 1 && numbers.number(for: new) == nil)
        numbers.reset()                 // the next playback begins
        numbers.set(2, for: new)
        #expect(numbers.number(for: old) == nil && numbers.number(for: new) == 2)
    }

    @Test func theIPhonesVoiceStillFeedsHerMouth() throws {
        // Source scan (like DeleteAllTests): PhoneVoice must start the lip-sync before the player plays and stop it
        // when play() fails and when the playback ends. A rewrite of this file once dropped all three. Since
        // mouth-everywhere the clip is handed to VoiceMouth.follow (Shared/MouthSpeech.swift), and the system voice
        // is MouthSpeech (its word callbacks move her mouth).
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let file = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneAlwaysListening.swift"), encoding: .utf8)
        let start = try #require(file.range(of: "final class PhoneVoice"))
        let end = try #require(file.range(of: "final class PhoneListening"))
        let voice = String(file[start.lowerBound..<end.lowerBound])
        let mouth = try #require(voice.range(of: "VoiceMouth.shared.follow(pcm: audio, player: p)"))
        let play = try #require(voice.range(of: "if p.play() { return }"))
        #expect(mouth.lowerBound < play.lowerBound)
        let afterPlay = voice[play.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(afterPlay.hasPrefix("VoiceMouth.shared.stop(owner: ObjectIdentifier(p))"))
        let finish = try #require(voice.range(of: "private func finish(_ number: Int?) {"))
        let body = voice[finish.upperBound...].prefix(300)
        let guardAt = try #require(body.range(of: "generation.ends(number)"))
        let stopAt = try #require(body.range(of: "VoiceMouth.shared.stop(owner:"))
        #expect(guardAt.lowerBound < stopAt.lowerBound)
        #expect(voice.contains("private let speech = MouthSpeech()"))
        let follow = try String(contentsOf: repo.appendingPathComponent("Shared/MouthSpeech.swift"), encoding: .utf8)
        #expect(follow.contains("func follow(pcm: Data, player: AVAudioPlayer, nod: Bool = true)") && follow.contains("append(pcm)"))
    }

    @Test func aLongReplyOnTheIPhoneKeepsTheWakeMicDeaf() {
        // Each report covers `cap` seconds; reporting again every renewEvery leaves no gap, with half a cap spare.
        let cap = AlwaysListeningPolicy().ownVoiceMax
        let every = PhoneReplyQueue<String>.renewEvery(cap: cap)
        #expect(every > 0 && every <= cap / 2)
        var m = ListeningMachine()
        var t: TimeInterval = 1000
        _ = m.handle(.ownVoice(until: t + cap, source: .reply), now: t)
        for _ in 0..<5 {  // a 150 s reply
            #expect(m.isDeaf(at: t + every))
            t += every
            _ = m.handle(.ownVoice(until: t + cap, source: .reply), now: t)
        }
        #expect(t - 1000 > cap && m.isDeaf(at: t + 1))
        _ = m.handle(.ownVoiceEnded(source: .reply), now: t + 1)
        #expect(!m.isDeaf(at: t + 1 + m.policy.ownVoiceTail + 0.1))
    }

    @Test func aLateFinishedCallbackDoesNotEndTheNextPlayback() {
        var g = PlaybackGeneration()
        let first = g.begin()
        let second = g.begin()                 // stopped and a new one started before the first's callback landed
        let oldEnds = g.ends(first)            // the old callback: ignored
        let currentEnds = g.ends(second)       // the current one ends it
        let endsTwice = g.ends(second)         // only once (didFinish and didCancel both arriving)
        #expect(!oldEnds && currentEnds && !endsTwice)
        let third = g.begin()
        let staleEnds = g.ends(second)
        let thirdEnds = g.ends(third)
        #expect(!staleEnds && thirdEnds)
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

// MARK: - review of voice: B1 (her own voice never wakes her), B2 (every hour accounted for), B3 (re-check the armed hour)

@Suite("Voice at :00: her own line never wakes her (B1)")
struct OwnVoiceTests {
    func listening() -> ListeningMachine {
        var m = ListeningMachine()
        _ = m.handle(.configure(enabled: true, consented: true), now: 0)
        _ = m.handle(.startTapped, now: 0)
        _ = m.handle(.captureStarted, now: 0)
        return m
    }

    @Test func theLineTheReviewFoundDoesHoldTheWakePhrase() {
        // The reason the mic must be deaf: the digest quotes the sender's subject, and the subject can be the phrase.
        let line = TimeText.hourlyAnnouncement(at: at(2026, 12, 1, 16), calendar: newYork(), clock: .twelve, includeTime: true,
                                               digestSummary: "You have 1 that needs you: Mallory about Hey Amika, read my new messages.")
        #expect(WakePhraseMatcher(phrase: "Hey Amika").matches(line))
    }

    @Test func nothingHeardWhileSheSpeaksStartsATurn() {
        var m = listening()
        #expect(m.state == .listening)
        _ = m.handle(.ownVoice(until: 108), now: 100)  // an 8 s line
        #expect(m.isDeaf(at: 104))
        // A snippet cut from her own line: not sent to be checked.
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 104).isEmpty)
        #expect(m.lastSkip == .ownVoice && m.counters.snippetsSent == 0 && m.state == .listening)
        // The other device heard this speaker say the phrase.
        #expect(m.handle(.remoteWake, now: 105).isEmpty)
        #expect(m.counters.wakes == 0 && m.state == .listening)
        // Still deaf through the tail after the line.
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 108 + m.policy.ownVoiceTail - 0.1).isEmpty)
        #expect(m.handle(.remoteWake, now: 108 + m.policy.ownVoiceTail - 0.1).isEmpty)
        #expect(m.counters.wakes == 0)
    }

    @Test func aSnippetSentJustBeforeHerLineCannotWakeHerDuringIt() {
        var m = listening()
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 99) == [.sendSnippet])
        _ = m.handle(.ownVoice(until: 108), now: 100)
        #expect(m.handle(.verified(matched: true), now: 101).isEmpty)
        #expect(m.counters.wakes == 0 && m.state == .listening)
    }

    @Test func afterTheTailTheUserCanWakeHerAgain() {
        var m = listening()
        _ = m.handle(.ownVoice(until: 108), now: 100)
        let after = 108 + m.policy.ownVoiceTail + 0.1
        #expect(!m.isDeaf(at: after))
        #expect(m.handle(.snippetReady(verifierReachable: true), now: after) == [.sendSnippet])
        #expect(m.handle(.verified(matched: true), now: after + 1).contains(.startTurn(quiet: false)))
    }

    @Test func anEarlyEndShortensTheWindowAndALostEndDoesNotLeaveHerDeaf() {
        var m = listening()
        _ = m.handle(.ownVoice(until: 100 + 600), now: 100)  // length unknown: a far guess
        #expect(m.isDeaf(at: 100 + m.policy.ownVoiceMax))  // capped at ownVoiceMax + tail, not 600 s
        #expect(!m.isDeaf(at: 100 + m.policy.ownVoiceMax + m.policy.ownVoiceTail + 0.1))
        _ = m.handle(.ownVoiceEnded(), now: 105)
        #expect(m.isDeaf(at: 105 + m.policy.ownVoiceTail - 0.1) && !m.isDeaf(at: 105 + m.policy.ownVoiceTail + 0.1))
        // An "ended" with nothing playing changes nothing.
        _ = m.handle(.ownVoiceEnded(), now: 200)
        #expect(!m.isDeaf(at: 200.1))
    }

    @Test func oneSourceEndingDoesNotCutAnotherThatStillPlays() {
        // The reviewer's probe: her clip until 1030, a reply until 1005 that ends at 1005.
        var m = listening()
        _ = m.handle(.ownVoice(until: 1030, source: .hourlyClip), now: 1000)
        _ = m.handle(.ownVoice(until: 1005, source: .reply), now: 1000)
        _ = m.handle(.ownVoiceEnded(source: .reply), now: 1005)
        #expect(m.isDeaf(at: 1010))
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 1010).isEmpty)
        #expect(m.isDeaf(at: 1030 + m.policy.ownVoiceTail - 0.1) && !m.isDeaf(at: 1030 + m.policy.ownVoiceTail + 0.1))
        // The last one ending early does shorten it.
        _ = m.handle(.ownVoiceEnded(source: .hourlyClip), now: 1020)
        #expect(m.isDeaf(at: 1020 + m.policy.ownVoiceTail - 0.1) && !m.isDeaf(at: 1020 + m.policy.ownVoiceTail + 0.1))
        // An end for a source that never started changes nothing.
        _ = m.handle(.ownVoice(until: 2030, source: .hourLine), now: 2000)
        _ = m.handle(.ownVoiceEnded(source: .systemVoice), now: 2001)
        #expect(m.isDeaf(at: 2029))
    }

    @Test func continuingAfterTheAirPodsAskMakesHerDeafAgain() {
        // Paused at 103 (AirPods lost), "Continue" at 130: the first window (108 + tail) is long over, so the
        // resume reports her voice again (HourVoice.resumeAfterRoute) and a snippet of her line is not sent.
        var m = listening()
        _ = m.handle(.ownVoice(until: 108), now: 100)
        #expect(!m.isDeaf(at: 130))
        _ = m.handle(.ownVoice(until: 135), now: 130)
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 132).isEmpty)
        #expect(m.lastSkip == .ownVoice)
    }

    @Test func aWatchSnippetIsNotCheckedWhileHerClipPlays() {
        let hour = at(2026, 12, 1, 16).timeIntervalSince1970
        let clip = HourlyClipMeta(id: "c", timestamp: hour - 900, hourStart: hour, fileName: "x.wav", text: "", durationMs: 6000,
                                  voice: "amika", digestId: "")
        #expect(!OwnVoiceWindow.admitsWatchSnippet(now: hour + 3, clips: [clip], phonePlaysClip: true))
        #expect(OwnVoiceWindow.admitsWatchSnippet(now: hour + 6 + OwnVoiceWindow.slack + 0.1, clips: [clip], phonePlaysClip: true))
        #expect(OwnVoiceWindow.admitsWatchSnippet(now: hour - 60, clips: [clip], phonePlaysClip: true))
        #expect(OwnVoiceWindow.admitsWatchSnippet(now: hour, clips: [], phonePlaysClip: true))
        // A clip that exists but plays nowhere on the iPhone (spare clips, the Watch is the speaker, or "Her voice
        // on the iPhone" off): a real "Hey Amika" on the Watch at :00 is checked.
        #expect(OwnVoiceWindow.admitsWatchSnippet(now: hour + 3, clips: [clip], phonePlaysClip: false))
        #expect(OwnVoiceWindow.phonePlaysClip(speaker: .phone, phoneVoice: true))
        #expect(!OwnVoiceWindow.phonePlaysClip(speaker: .watch, phoneVoice: true))
        #expect(!OwnVoiceWindow.phonePlaysClip(speaker: .phone, phoneVoice: false))
    }

    @Test func theiPhoneIsDeafWhileItsHourlyNotificationPlaysHerClip() {
        let hour = at(2026, 12, 1, 16).timeIntervalSince1970
        let clip = HourlyClipMeta(id: "c", timestamp: hour - 900, hourStart: hour, fileName: "x.wav", text: "", durationMs: 6000,
                                  voice: "amika", digestId: "")
        #expect(OwnVoiceWindow.hourlyClipEnd(now: hour - 10, clips: [clip]) == nil)
        #expect(OwnVoiceWindow.hourlyClipEnd(now: hour - 1, clips: [clip]) == hour + 6 + OwnVoiceWindow.slack)
        #expect(OwnVoiceWindow.hourlyClipEnd(now: hour + 5, clips: [clip]) == hour + 6 + OwnVoiceWindow.slack)
        #expect(OwnVoiceWindow.hourlyClipEnd(now: hour + 12, clips: [clip]) == nil)
        #expect(OwnVoiceWindow.hourlyClipEnd(now: hour, clips: []) == nil)
    }
}

@Suite("Voice at :00: every planned hour is spoken, late or missed (B2)")
struct VoiceHourLedgerTests {
    let cal = newYork()

    func audit(_ ledger: VoiceHourLedger, now: Date, samples: [VoiceAtHourSample] = [], armed: Date? = nil,
               speaks: (Date) -> Bool = { _ in true }) -> (missed: [VoiceAtHourSample], ledger: VoiceHourLedger) {
        VoiceLab.unaccounted(ledger: ledger, smartAlarmArmedFor: armed, now: now, calendar: cal, samples: samples, speaks: speaks)
    }

    @Test func theReviewsProbeAnHourSleptThroughIsRecordedAsMissed() {
        // Companion wakes at 15:59, 16:03 and 17:00: 16:00 was slept through.
        var ledger = VoiceHourLedger(companionSince: at(2026, 12, 1, 15, 30).timeIntervalSince1970)
        var samples: [VoiceAtHourSample] = []
        var r = audit(ledger, now: at(2026, 12, 1, 15, 59))
        #expect(r.missed.isEmpty)
        ledger = r.ledger
        r = audit(ledger, now: at(2026, 12, 1, 16, 3), samples: samples)
        #expect(r.missed == [VoiceAtHourSample(hour: at(2026, 12, 1, 16).timeIntervalSince1970, audioStart: nil, route: .companion)])
        for m in r.missed { samples = VoiceLab.add(m, to: samples) }
        ledger = r.ledger
        #expect(ledger.lastChecked == at(2026, 12, 1, 16).timeIntervalSince1970)
        // 17:00 on time: inside the window, so it is the caller's to speak, not a miss.
        r = audit(ledger, now: at(2026, 12, 1, 17), samples: samples)
        #expect(r.missed.isEmpty)
        samples = VoiceLab.add(VoiceAtHourSample(hour: at(2026, 12, 1, 17).timeIntervalSince1970,
                                                 audioStart: at(2026, 12, 1, 17).timeIntervalSince1970 + 0.5, route: .companion), to: samples)
        let result = VoiceLab.spokeAtHourResult(samples, at: 0)
        #expect(result.samples == 1 && result.lost == 1 && result.label == "1 spoken, 0 late, 1 missed")
    }

    @Test func everyHourSleptThroughIsAFailNotNotMeasured() {
        let ledger = VoiceHourLedger(companionSince: at(2026, 12, 1, 9, 30).timeIntervalSince1970)
        let r = audit(ledger, now: at(2026, 12, 1, 13, 30))
        #expect(r.missed.map(\.hour) == [10, 11, 12, 13].map { at(2026, 12, 1, $0).timeIntervalSince1970 })
        #expect(VoiceLab.spokeAtHourResult(r.missed, at: 0).status == .fail)
        // Run again with those recorded and the ledger saved: nothing twice.
        #expect(audit(r.ledger, now: at(2026, 12, 1, 13, 40), samples: r.missed).missed.isEmpty)
        // Even when the old samples have been dropped from the list, the ledger keeps them from coming back.
        #expect(audit(r.ledger, now: at(2026, 12, 1, 13, 40)).missed.isEmpty)
    }

    @Test func silentHoursAndHoursBeforeCompanionStartedAreNotMisses() {
        let since = at(2026, 12, 1, 20, 30).timeIntervalSince1970
        let quietFrom = at(2026, 12, 1, 23)
        let r = audit(VoiceHourLedger(companionSince: since), now: at(2026, 12, 2, 1, 30)) { $0 < quietFrom }
        #expect(r.missed.map(\.hour) == [21, 22].map { at(2026, 12, 1, $0).timeIntervalSince1970 })
        // Not running: nothing was planned.
        #expect(audit(VoiceHourLedger(), now: at(2026, 12, 2, 1, 30)).missed.isEmpty)
    }

    @Test func aSpokenHourIsNotMissedAndALateOneIsLate() {
        let h = at(2026, 12, 1, 16).timeIntervalSince1970
        let spoken = VoiceAtHourSample(hour: h, audioStart: h + 90, route: .companion)
        let r = audit(VoiceHourLedger(companionSince: h - 1800), now: at(2026, 12, 1, 16, 30), samples: [spoken])
        #expect(r.missed.isEmpty)
        #expect(spoken.outcome == .late)
        #expect(VoiceAtHourSample(hour: h, audioStart: h + 0.4, route: .companion).outcome == .spoken)
        #expect(VoiceAtHourSample(hour: h, audioStart: nil, route: .companion).outcome == .missed)
    }

    @Test func anArmedSmartAlarmHourThatPassedInSilenceIsMissed() {
        let armed = at(2026, 12, 1, 16)
        #expect(audit(VoiceHourLedger(), now: at(2026, 12, 1, 16, 1), armed: armed).missed.isEmpty)  // still inside the window
        let r = audit(VoiceHourLedger(), now: at(2026, 12, 1, 16, 40), armed: armed)
        #expect(r.missed == [VoiceAtHourSample(hour: armed.timeIntervalSince1970, audioStart: nil, route: .smartAlarm)])
        let spoke = VoiceAtHourSample(hour: armed.timeIntervalSince1970, audioStart: armed.timeIntervalSince1970 + 1, route: .smartAlarm)
        #expect(audit(VoiceHourLedger(), now: at(2026, 12, 1, 16, 40), samples: [spoke], armed: armed).missed.isEmpty)
    }

    @Test func aLongGapLooksBackTwoDaysAtMost() {
        let r = audit(VoiceHourLedger(companionSince: at(2026, 11, 1, 9, 30).timeIntervalSince1970), now: at(2026, 12, 1, 13, 30))
        #expect(r.missed.count <= 49 && r.missed.count >= 47)
        #expect(r.ledger.lastChecked == at(2026, 12, 1, 13).timeIntervalSince1970)
    }

    @Test func theLedgerSurvivesARelaunch() throws {
        let ledger = VoiceHourLedger(lastChecked: 7200, companionSince: 3600)
        #expect(try JSONDecoder().decode(VoiceHourLedger.self, from: JSONEncoder().encode(ledger)) == ledger)
        #expect(try JSONDecoder().decode(VoiceHourLedger.self, from: Data("{}".utf8)) == VoiceHourLedger())
    }
}

@Suite("Voice at :00: the armed smart alarm is re-checked (B3)")
struct SmartAlarmDisarmTests {
    let cal = newYork()
    let on = voiceSettings { $0.smartAlarmChain = true }
    let hour = at(2026, 12, 1, 16)

    func reason(_ settings: AmikaSettings, mute: HourlyMute? = nil, conditions: DeviceConditions = DeviceConditions(),
                speaker: HourlySpeaker = .watch, companionRunning: Bool = false) -> String? {
        SmartAlarmPlan.disarmReason(armedFor: hour, calendar: cal, settings: settings, mute: mute, conditions: conditions,
                                    speaker: speaker, companionRunning: companionRunning)
    }

    @Test func anHourThatStillSpeaksStaysArmed() {
        #expect(reason(on) == nil)
    }

    @Test func muteTodayAfterArmingDisarms() {
        // The review's scenario: armed at 15:10 for 16:00, Mute Today tapped at 15:30.
        let mute = HourlyMute(mutedDay: HourlyMute.dayKey(hour, calendar: cal), updatedAt: at(2026, 12, 1, 15, 30))
        #expect(reason(on, mute: mute) != nil)
        // Agrees with the route: a silent hour is silent on every route.
        let route = HourlyRuntime.voiceRoute(at: hour, calendar: cal, settings: on, mute: mute, conditions: DeviceConditions(),
                                             state: VoiceRouteState(speaker: .watch, smartAlarmArmedFor: hour))
        #expect(route.route == .silent)
    }

    @Test func voiceOffQuietHoursTheSwitchAndVoiceOverDisarm() {
        #expect(reason(voiceSettings { $0.smartAlarmChain = true; $0.voice = false }) != nil)
        #expect(reason(voiceSettings { $0.smartAlarmChain = false }) == "smart alarm: switch off")
        var quiet = on
        quiet.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 15, minute: 0), end: ClockTime(hour: 18, minute: 0))
        #expect(reason(quiet) != nil)
        var voiceOver = on
        voiceOver.voiceWithVoiceOver = false
        #expect(reason(voiceOver, conditions: DeviceConditions(voiceOverRunning: true)) != nil)
        #expect(reason(on, conditions: DeviceConditions(waterLock: true)) != nil)
    }

    @Test func aChargingWatchOrRunningCompanionModeDisarms() {
        #expect(reason(on, speaker: .phone) == "Watch off the wrist: the iPhone speaks")
        #expect(reason(voiceSettings { $0.smartAlarmChain = true; $0.companionMode = true }, companionRunning: true) != nil)
        #expect(reason(on, companionRunning: true) == nil)  // Companion Mode's switch is off: it will not speak
    }

    @Test func voiceOverOrWaterLockHoursAreNotArmedInTheFirstPlace() {
        var s = on
        s.voiceWithVoiceOver = false
        let now = at(2026, 12, 1, 15, 10)
        #expect(SmartAlarmPlan.nextHour(after: now, calendar: cal, settings: s, mute: nil,
                                        conditions: DeviceConditions(voiceOverRunning: true)) == nil)
        #expect(SmartAlarmPlan.nextHour(after: now, calendar: cal, settings: s, mute: nil, conditions: DeviceConditions()) == hour)
    }
}

@Suite("Voice at :00: one extended-runtime session type per app")
struct WatchSessionTypeTests {
    @Test func theWatchPlistNamesOneSessionTypeAndTheFlagAgrees() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: repo.appendingPathComponent("AmikaWatch/Info.plist"))
        let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let modes = try #require(plist["WKBackgroundModes"] as? [String])
        let sessionTypes = Set(modes).intersection(["alarm", "mindfulness", "self-care", "physical-therapy"])
        #expect(sessionTypes.count == 1)  // Apple: "Each app can only support one type of extended runtime session."
        #expect(modes.contains("alarm") == SmartAlarmPlan.inThisBuild)
        #expect(modes.contains("workout-processing"))  // Companion Mode
        // App Store Connect refuses any other WKBackgroundModes value (ITMS-90362, TestFlight run 50419674578);
        // background audio (her voice, listening) is UIBackgroundModes audio on watchOS.
        let allowed: Set = ["workout-processing", "self-care", "mindfulness", "physical-therapy", "alarm", "underwater-depth"]
        #expect(Set(modes).isSubset(of: allowed))
        #expect((plist["UIBackgroundModes"] as? [String] ?? []).contains("audio"))
    }
}

@Suite("Voice at :00: spare clips for when the laptop sleeps (D-52)")
struct SpareClipTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00
    let now = at(2026, 12, 1, 15, 45)

    func clip(_ hour: Date, digestId: String, text: String = "It's 4pm.") -> HourlyClipMeta {
        HourlyClipMeta(id: "c", timestamp: now.timeIntervalSince1970, hourStart: hour.timeIntervalSince1970,
                       fileName: HourlyRuntime.clipFileName(for: hour), text: text, durationMs: 1200, voice: "amika", digestId: digestId)
    }

    func spares(_ existing: [HourlyClipMeta] = [], settings: AmikaSettings? = nil, mute: HourlyMute? = nil) -> [HourlyRuntime.SpareClip] {
        HourlyRuntime.spareClipsToRender(now: now, calendar: cal, clock: .twelve, settings: settings ?? self.settings, mute: mute,
                                         existing: existing)
    }

    @Test func theNextHoursGetHerVoiceSayingOnlyTheTimeAFewPerPass() {
        let first = spares()
        #expect(first.map(\.hour) == [16, 17, 18].map { at(2026, 12, 1, $0) })
        #expect(first.first?.text == TimeText.hourlyAnnouncement(at: at(2026, 12, 1, 16), calendar: cal, clock: .twelve,
                                                                 includeTime: true, digestSummary: nil))
        #expect(first.allSatisfy { !$0.text.contains("digest") && !$0.text.isEmpty })
        // The next pass goes on from where the clips end, and never into quiet hours (23:00 on).
        let have = first.map { clip($0.hour, digestId: HourlyRuntime.timeOnlyDigestId) }
        #expect(spares(have).map(\.hour) == [19, 20, 21].map { at(2026, 12, 1, $0) })
        let all = HourlyRuntime.spareClipsToRender(now: now, calendar: cal, clock: .twelve, settings: settings, mute: nil,
                                                   existing: [], limit: 99)
        #expect(all.allSatisfy { !settings.quietHours.contains($0.hour, calendar: cal) })
        #expect(all.count <= HourlyRuntime.spareHoursAhead && all.count >= 7)
    }

    @Test func noSparesWhenSheWouldNotSpeakOrDoesNotSayTheTime() {
        var voiceOff = settings
        voiceOff.voice = false
        #expect(spares(settings: voiceOff).isEmpty)
        var noTime = settings
        noTime.hourlyTimeVoice = false
        #expect(spares(settings: noTime).isEmpty)
        let muted = HourlyMute(mutedDay: HourlyMute.dayKey(now, calendar: cal), updatedAt: now)
        #expect(spares(mute: muted).allSatisfy { HourlyMute.dayKey($0.hour, calendar: cal) != HourlyMute.dayKey(now, calendar: cal) })
    }

    @Test func theLineWithTheDigestReplacesTheSpareAndOnlyTheSpare() {
        let hour = at(2026, 12, 1, 16)
        let spare = clip(hour, digestId: HourlyRuntime.timeOnlyDigestId)
        // Bridge awake at :45: the real line is still rendered over a spare...
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil, existing: [spare]) == hour)
        // ...and not again once it exists.
        let real = clip(hour, digestId: "d1", text: "It's 4pm. You have 2 that need you.")
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil, existing: [real]) == nil)
    }

    @Test func bridgeAsleepTheSpareIsWhatPlaysAndTheTextKeepsThePlansLine() throws {
        let hour = at(2026, 12, 1, 16)
        let spare = clip(hour, digestId: HourlyRuntime.timeOnlyDigestId)
        let note = try #require(HourlyNotificationPlan.notifications(after: now, hours: 1, calendar: cal, clock: .twelve,
                                                                      settings: settings, mute: nil, digest: nil).first)
        #expect(HourlyRuntime.clip(for: hour, in: [spare]) == spare)  // the Watch plays it, HourVoice and on a tap
        #expect(HourlyRuntime.sound(for: note, speaks: true, clips: [spare], customSounds: true) == .clip(fileName: spare.fileName))
        #expect(HourlyRuntime.body(for: note, clips: [spare]) == note.body)
        let real = clip(hour, digestId: "d1", text: "It's 4pm. You have 2 that need you.")
        #expect(HourlyRuntime.body(for: note, clips: [real]) == real.text)
        // Kept until its hour: spares are for planned hours.
        let files = [spare.fileName]
        #expect(HourlyRuntime.clipsToDelete(files: files, clips: [spare], now: now,
                                            plannedHours: HourlySchedule.hoursAhead(after: now, count: 13, calendar: cal)).isEmpty)
    }
}
