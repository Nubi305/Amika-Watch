import Foundation
import Testing
@testable import AmikaCore

/// Heart & rituals (Moments.swift, docs/MOMENTS.md): trigger rules, toggles, quiet hours, Focus, workouts, cooldowns,
/// the Bridge's cap answer, injected clocks across midnight and DST, the breathing pattern, and the WC payloads.
@Suite("Moments: stress check-in, morning, bedtime, breathing")
struct MomentsTests {
    let ny = m3Cal("America/New_York")
    /// Health Context on: a stress check-in is claimed through the Bridge (D-49).
    var healthOn: AmikaSettings { var s = AmikaSettings(); s.healthContext = true; return s }

    func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, cal: Calendar? = nil) -> Date {
        let c = cal ?? ny
        return c.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
    }

    func conditions(_ now: Date, settings: AmikaSettings = AmikaSettings(), focus: Bool = false, workout: Bool = false,
                    cal: Calendar? = nil) -> MomentConditions {
        MomentConditions(now: now, calendar: cal ?? ny, settings: settings, focus: focus, workoutActive: workout)
    }

    /// High readings every 2 minutes over the last 10 minutes.
    func highSamples(until now: Date, bpm: Double = 112) -> [HeartSample] {
        stride(from: 600.0, through: 0, by: -120).map { HeartSample(at: now.addingTimeInterval(-$0), bpm: bpm) }
    }

    // MARK: stress rule

    @Test func stressRuleMatchesSustainedHighWhileStill() {
        let now = at(2026, 12, 1, 15, 0)
        let rule = StressRule.standard
        #expect(rule.matches(samples: highSamples(until: now), stepsInWindow: 12, workoutActive: false, now: now))
        // In a workout: never.
        #expect(!rule.matches(samples: highSamples(until: now), stepsInWindow: 12, workoutActive: true, now: now))
        // Walking (steps over the limit), or steps unknown: not "still".
        #expect(!rule.matches(samples: highSamples(until: now), stepsInWindow: 400, workoutActive: false, now: now))
        #expect(!rule.matches(samples: highSamples(until: now), stepsInWindow: nil, workoutActive: false, now: now))
        // One normal reading in the window: not sustained.
        var mixed = highSamples(until: now)
        mixed[2].bpm = 80
        #expect(!rule.matches(samples: mixed, stepsInWindow: 0, workoutActive: false, now: now))
        // High only for the last 4 minutes: the window is not covered.
        let short = highSamples(until: now).filter { now.timeIntervalSince($0.at) <= 240 }
        #expect(!rule.matches(samples: short, stepsInWindow: 0, workoutActive: false, now: now))
        // The newest reading is 8 minutes old: stale.
        let stale = highSamples(until: now.addingTimeInterval(-480))
        #expect(!rule.matches(samples: stale, stepsInWindow: 0, workoutActive: false, now: now))
        // Two readings only.
        let two = [HeartSample(at: now.addingTimeInterval(-590), bpm: 120), HeartSample(at: now, bpm: 120)]
        #expect(!rule.matches(samples: two, stepsInWindow: 0, workoutActive: false, now: now))
        // Junk readings are ignored, not counted as high.
        var junk = highSamples(until: now)
        junk.append(HeartSample(at: now.addingTimeInterval(-60), bpm: .nan))
        #expect(rule.matches(samples: junk, stepsInWindow: 0, workoutActive: false, now: now))
        #expect(!rule.matches(samples: highSamples(until: now), stepsInWindow: -1, workoutActive: false, now: now))
        // Cycling: no steps, but energy burned: not still. Unknown energy: steps decide.
        #expect(!rule.matches(samples: highSamples(until: now), stepsInWindow: 0, workoutActive: false, now: now, activeKcalInWindow: 80))
        #expect(rule.matches(samples: highSamples(until: now), stepsInWindow: 0, workoutActive: false, now: now, activeKcalInWindow: 12))
        #expect(!rule.matches(samples: highSamples(until: now), stepsInWindow: 0, workoutActive: false, now: now, activeKcalInWindow: .nan))
    }

    // MARK: toggles, Focus, workout, quiet hours, cooldown

    @Test func everyMomentHasItsOwnToggleDefaultOn() {
        let s = AmikaSettings()
        #expect(s.momentMorning && s.momentStress && s.momentBedtime)
        let now = at(2026, 12, 1, 15, 0)
        for kind in MomentKind.allCases {
            var off = AmikaSettings()
            switch kind {
            case .morning: off.momentMorning = false
            case .stress: off.momentStress = false
            case .bedtime: off.momentBedtime = false
            }
            #expect(MomentPolicy.localBlock(kind, conditions(now, settings: off), ledger: MomentLedger()) == .off)
            // The other two are not switched off by it.
            for other in MomentKind.allCases where other != kind {
                #expect(MomentPolicy.isEnabled(other, off))
            }
        }
    }

    @Test func stressCheckInRules() {
        let now = at(2026, 12, 1, 15, 0)
        var ledger = MomentLedger()
        #expect(MomentPolicy.localBlock(.stress, conditions(now), ledger: ledger) == nil)
        #expect(MomentPolicy.localBlock(.stress, conditions(now, focus: true), ledger: ledger) == .focus)
        #expect(MomentPolicy.localBlock(.stress, conditions(now, workout: true), ledger: ledger) == .workout)
        #expect(MomentPolicy.localBlock(.stress, conditions(at(2026, 12, 1, 23, 30)), ledger: ledger) == .quietHours)
        #expect(MomentPolicy.localBlock(.stress, conditions(at(2026, 12, 2, 6, 59)), ledger: ledger) == .quietHours)
        ledger.record(.stress, at: now)
        // Health Context on (claimed through the Bridge): a 3-hour cooldown. Off: one a day (D-49, tested below).
        #expect(MomentPolicy.localBlock(.stress, conditions(now.addingTimeInterval(3600), settings: healthOn), ledger: ledger) == .cooldown)
        #expect(MomentPolicy.localBlock(.stress, conditions(now.addingTimeInterval(3 * 3600), settings: healthOn), ledger: ledger) == nil)
        #expect(MomentPolicy.localBlock(.stress, conditions(now.addingTimeInterval(3 * 3600)), ledger: ledger) == .capReached)
        // Recovery after a workout is not a reason to ask.
        let afterRun = MomentConditions(now: now, calendar: ny, settings: AmikaSettings(), lastWorkoutEnded: now.addingTimeInterval(-600))
        #expect(MomentPolicy.localBlock(.stress, afterRun, ledger: MomentLedger()) == .workout)
        let later = MomentConditions(now: now, calendar: ny, settings: AmikaSettings(), lastWorkoutEnded: now.addingTimeInterval(-1900))
        #expect(MomentPolicy.localBlock(.stress, later, ledger: MomentLedger()) == nil)
        // A clock set back before the last check-in does not lock the moment out for good: a record more than a day
        // ahead is ignored. Within a day it still counts, so a set-back cannot skip the daily limit (review r5;
        // this line expected nil at -60 s before, see aClockSetBackDoesNotSkipTheDailyLimit).
        #expect(MomentPolicy.localBlock(.stress, conditions(now.addingTimeInterval(-60)), ledger: ledger) == .capReached)
        #expect(MomentPolicy.localBlock(.stress, conditions(now.addingTimeInterval(-3 * 86400)), ledger: ledger) == nil)
    }

    @Test func theCapAnswerIsTheBridgesOnly() {
        #expect(MomentPolicy.decide(local: nil, capAllowed: true) == nil)
        #expect(MomentPolicy.decide(local: nil, capAllowed: false) == .capReached)
        // No answer (iPhone or Bridge away): no moment.
        #expect(MomentPolicy.decide(local: nil, capAllowed: nil) == .unreachable)
        // A local block wins and the cap is not consulted.
        #expect(MomentPolicy.decide(local: .quietHours, capAllowed: true) == .quietHours)
    }

    // MARK: morning

    @Test func morningIsTheFirstWristRaiseAfterQuietHours() {
        var ledger = MomentLedger()
        // Quiet hours 23:00-07:00 (default).
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 2, 6, 50)), ledger: ledger) == .quietHours)
        let first = at(2026, 12, 2, 7, 12)
        #expect(MomentPolicy.localBlock(.morning, conditions(first), ledger: ledger) == nil)
        ledger.record(.morning, at: first)
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 2, 8, 0)), ledger: ledger) == .cooldown)
        // After the morning window: not a morning any more.
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 2, 11, 30)), ledger: ledger) == .notNow)
        // Next morning, again.
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 3, 7, 1)), ledger: ledger) == nil)
        // Quiet hours off: 05:00-09:00.
        var s = AmikaSettings()
        s.quietHours.enabled = false
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 2, 4, 59), settings: s), ledger: MomentLedger()) == .notNow)
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 2, 5, 30), settings: s), ledger: MomentLedger()) == nil)
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 2, 7, 12), focus: true), ledger: MomentLedger()) == .focus)
    }

    @Test func morningAfterQuietHoursThatEndAfterMidnightOrBefore() {
        // Quiet hours 01:00-09:30 (all after midnight) and 20:00-23:59 (all before).
        var late = AmikaSettings()
        late.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 1, minute: 0), end: ClockTime(hour: 9, minute: 30))
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 2, 9, 0), settings: late), ledger: MomentLedger()) == .quietHours)
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 2, 9, 31), settings: late), ledger: MomentLedger()) == nil)
        var early = AmikaSettings()
        early.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 20, minute: 0), end: ClockTime(hour: 23, minute: 59))
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 3, 0, 30), settings: early), ledger: MomentLedger()) == nil)
        #expect(MomentPolicy.localBlock(.morning, conditions(at(2026, 12, 3, 4, 0), settings: early), ledger: MomentLedger()) == .notNow)
    }

    // MARK: bedtime: the one moment inside quiet hours, only at their start

    @Test func bedtimeOnlyInTheFirstMinutesOfQuietHours() {
        var ledger = MomentLedger()
        #expect(MomentPolicy.localBlock(.bedtime, conditions(at(2026, 12, 1, 22, 59)), ledger: ledger) == .notNow)
        let start = at(2026, 12, 1, 23, 0)
        #expect(MomentPolicy.localBlock(.bedtime, conditions(start), ledger: ledger) == nil)
        #expect(MomentPolicy.localBlock(.bedtime, conditions(at(2026, 12, 1, 23, 14)), ledger: ledger) == nil)
        #expect(MomentPolicy.localBlock(.bedtime, conditions(at(2026, 12, 1, 23, 15)), ledger: ledger) == .notNow)
        // After midnight it is still quiet hours, and not bedtime.
        #expect(MomentPolicy.localBlock(.bedtime, conditions(at(2026, 12, 2, 0, 5)), ledger: ledger) == .notNow)
        ledger.record(.bedtime, at: start)
        #expect(MomentPolicy.localBlock(.bedtime, conditions(at(2026, 12, 1, 23, 5)), ledger: ledger) == .cooldown)
        #expect(MomentPolicy.localBlock(.bedtime, conditions(at(2026, 12, 2, 23, 1)), ledger: ledger) == nil)
        #expect(MomentPolicy.localBlock(.bedtime, conditions(start, focus: true), ledger: MomentLedger()) == .focus)
        var off = AmikaSettings()
        off.quietHours.enabled = false
        #expect(MomentPolicy.localBlock(.bedtime, conditions(start, settings: off), ledger: MomentLedger()) == .notNow)
        #expect(MomentPolicy.nextBedtime(after: start, settings: off, calendar: ny) == nil)
    }

    @Test func bedtimeAcrossMidnight() {
        var s = AmikaSettings()
        s.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 0, minute: 30), end: ClockTime(hour: 7, minute: 0))
        #expect(MomentPolicy.localBlock(.bedtime, conditions(at(2026, 12, 1, 23, 59), settings: s), ledger: MomentLedger()) == .notNow)
        #expect(MomentPolicy.localBlock(.bedtime, conditions(at(2026, 12, 2, 0, 31), settings: s), ledger: MomentLedger()) == nil)
        #expect(MomentPolicy.nextBedtime(after: at(2026, 12, 1, 23, 59), settings: s, calendar: ny) == at(2026, 12, 2, 0, 30))
        #expect(MomentPolicy.nextBedtime(after: at(2026, 12, 2, 0, 30), settings: s, calendar: ny) == at(2026, 12, 3, 0, 30))
    }

    /// Scans a night minute by minute, recording each allowed bedtime: exactly one per night, DST or not.
    func bedtimes(_ settings: AmikaSettings, from: Date, minutes: Int, cal: Calendar) -> [Date] {
        var ledger = MomentLedger()
        var out: [Date] = []
        for m in 0..<minutes {
            let now = from.addingTimeInterval(Double(m) * 60)
            if MomentPolicy.localBlock(.bedtime, conditions(now, settings: settings, cal: cal), ledger: ledger) == nil {
                ledger.record(.bedtime, at: now)
                out.append(now)
            }
        }
        return out
    }

    @Test func bedtimeOncePerNightAcrossDST() {
        var s = AmikaSettings()
        // Fall back (Nov 1, 2026, New York): 01:30 happens twice.
        s.quietHours = QuietHours(enabled: true, start: ClockTime(hour: 1, minute: 30), end: ClockTime(hour: 7, minute: 0))
        let fall = bedtimes(s, from: at(2026, 10, 31, 22, 0), minutes: 8 * 60, cal: ny)
        #expect(fall.count == 1)
        #expect(fall.first == at(2026, 11, 1, 1, 30))
        // Spring forward (Mar 8, 2026): 02:30 does not exist; she still comes once, right after the jump.
        s.quietHours.start = ClockTime(hour: 2, minute: 30)
        let spring = bedtimes(s, from: at(2026, 3, 7, 22, 0), minutes: 8 * 60, cal: ny)
        #expect(spring.count == 1)
        let springFirst = try? #require(spring.first)
        #expect(springFirst.map { ny.component(.hour, from: $0) } == 3)
        // An ordinary 23:00 start over both DST nights: once a night.
        s.quietHours.start = ClockTime(hour: 23, minute: 0)
        #expect(bedtimes(s, from: at(2026, 10, 31, 12, 0), minutes: 48 * 60, cal: ny).count == 2)
        #expect(bedtimes(s, from: at(2026, 3, 7, 12, 0), minutes: 48 * 60, cal: ny).count == 2)
        // The next bedtime is 24 hours of wall clock, not 24 hours of seconds, across the change.
        let before = at(2026, 10, 31, 23, 30)
        let next = try? #require(MomentPolicy.nextBedtime(after: before, settings: s, calendar: ny))
        #expect(next == at(2026, 11, 1, 23, 0))
        let gap = next.map { $0.timeIntervalSince(at(2026, 10, 31, 23, 0)) } ?? 0
        #expect(abs(gap - 25 * 3600) < 1)
    }

    @Test func morningOnceAcrossDSTNights() {
        for start in [at(2026, 3, 7, 20, 0), at(2026, 10, 31, 20, 0)] {
            var ledger = MomentLedger()
            var mornings: [Date] = []
            for m in 0..<(18 * 60) {
                let now = start.addingTimeInterval(Double(m) * 60)
                if MomentPolicy.localBlock(.morning, conditions(now), ledger: ledger) == nil {
                    ledger.record(.morning, at: now)
                    mornings.append(now)
                }
            }
            #expect(mornings.count == 1)
            #expect(mornings.first.map { ny.component(.hour, from: $0) } == 7)
        }
    }

    @Test func otherTimeZones() {
        let tokyo = m3Cal("Asia/Tokyo")
        let start = at(2026, 12, 1, 23, 0, cal: tokyo)
        #expect(MomentPolicy.localBlock(.bedtime, conditions(start, cal: tokyo), ledger: MomentLedger()) == nil)
        // The same instant in New York is 9am: a morning, not a bedtime.
        #expect(MomentPolicy.localBlock(.bedtime, conditions(start), ledger: MomentLedger()) == .notNow)
        #expect(MomentPolicy.localBlock(.morning, conditions(start), ledger: MomentLedger()) == nil)
    }

    // MARK: words

    @Test func sheNoticesSheDoesNotDiagnose() {
        for line in [MomentText.stressCheckIn, MomentText.bedtime, MomentText.breathingDone] {
            for word in MomentText.diagnosisWords {
                #expect(!line.lowercased().contains(word), "\(line) contains \(word)")
            }
        }
        #expect(MomentText.stressCheckIn.contains("heart rate has been high for a while"))
        #expect(MomentText.stressCheckIn.contains("still"))
        #expect(MomentText.healthDisclaimer.contains("not medical advice"))
        #expect(MomentText.healthDisclaimer.contains("not a medical professional"))
        #expect(HealthDisclaimer.shouldShow(alreadyShown: false, kind: .stress))
        #expect(!HealthDisclaimer.shouldShow(alreadyShown: true, kind: .stress))
        #expect(!HealthDisclaimer.shouldShow(alreadyShown: false, kind: .morning))
        #expect(MomentText.morningFallback(at: at(2026, 12, 2, 7, 5), calendar: ny, clock: .twelve) == "Good morning. It's 7:05am.")
    }

    // MARK: breathing

    @Test func oneMinuteBreathing() throws {
        let p = BreathingPattern.standard
        #expect(p.total == 60 && p.cycleLength == 10 && p.cycles == 6)
        let cues = p.cues
        #expect(cues.count == 13)
        #expect(cues.first == BreathCue(at: 0, phase: .inhale, haptic: .directionUp))
        #expect(cues[1] == BreathCue(at: 4, phase: .exhale, haptic: .directionDown))
        #expect(cues.last == BreathCue(at: 60, phase: nil, haptic: .success))
        let mid = try #require(p.moment(at: 2))
        #expect(mid.phase == .inhale && abs(mid.progress - 0.5) < 1e-9 && abs(mid.ringScale - 0.75) < 1e-9)
        let out = try #require(p.moment(at: 7))
        #expect(out.phase == .exhale && abs(out.ringScale - 0.75) < 1e-9 && out.cycle == 0)
        #expect(p.moment(at: 54)?.cycle == 5)
        #expect(p.moment(at: 60) == nil && p.moment(at: -1) == nil)
        #expect(BreathPhase.inhale.label == "Breathe in" && BreathPhase.exhale.label == "Breathe out")
    }

    @Test func breathingWithHoldAndShortSessions() throws {
        let box = BreathingPattern(steps: [BreathStep(.inhale, 4), BreathStep(.hold, 2), BreathStep(.exhale, 4)], total: 25)
        #expect(box.cycles == 3)
        // The last cycle is cut at 25 s; the closing cue is at 25.
        #expect(box.cues.map(\.at) == [0, 4, 6, 10, 14, 16, 20, 24, 25])
        let held = try #require(box.moment(at: 5))
        #expect(held.phase == .hold && held.ringScale == 1.0)
        #expect(BreathingPattern.uiTest.total == 6 && BreathingPattern.uiTest.cues.count == 5)
        #expect(BreathingPattern(steps: [], total: 60).cues.isEmpty)
        #expect(BreathingPattern(steps: [], total: 60).moment(at: 1) == nil)
    }

    @Test func breathingWorksWithVoiceOffAndReduceMotion() {
        var s = AmikaSettings()
        s.voice = false
        let still = BreathingPresentation(reduceMotion: true, settings: s)
        #expect(still == BreathingPresentation(reduceMotion: true, settings: AmikaSettings()))
        #expect(!still.animate && still.haptics && !still.speaks)
        #expect(BreathingPresentation(reduceMotion: false, settings: s).animate)
        s.haptics = false
        #expect(!BreathingPresentation(reduceMotion: false, settings: s).haptics)
    }

    // MARK: WatchConnectivity and the Bridge

    @Test func momentMessagesRoundTrip() throws {
        let ask = WCMessage.momentRequest(MomentAsk(id: "m1", kind: .morning, timestamp: 10, sleepMinutes: 432))
        let d = ask.dictionary()
        #expect(d["type"] as? String == "moment_request" && d["sleep_minutes"] as? Int == 432)
        #expect(WCMessage(dictionary: d) == ask)
        #expect(ask.fitsInSendMessage())
        let push = WCMessage.momentPush(MomentPush(id: "m1", kind: .stress, allowed: false, reason: "cap_reached", text: "", timestamp: 11))
        #expect(WCMessage(dictionary: push.dictionary()) == push)
        if case .momentPush(let p)? = WCMessage(dictionary: push.dictionary()) { #expect(p.block == .capReached) }
        #expect(MomentPush(id: "x", kind: .stress, allowed: true, reason: "", text: "hi", timestamp: 0).block == nil)
        #expect(MomentPush(id: "x", kind: .stress, allowed: false, reason: "who knows", text: "", timestamp: 0).block == .capReached)
        // Required keys missing: dropped. An unknown kind: dropped. A sleep value out of range: left out.
        #expect(WCMessage(dictionary: ["type": "moment_request", "kind": "morning"]) == nil)
        #expect(WCMessage(dictionary: ["type": "moment_push", "id": "a", "kind": "nap"]) == nil)
        let odd = WCMessage(dictionary: ["type": "moment_request", "id": "a", "kind": "morning", "sleep_minutes": 9000])
        #expect(odd == .momentRequest(MomentAsk(id: "a", kind: .morning, timestamp: 0, sleepMinutes: nil)))
        let onDemand = WCMessage.momentRequest(MomentAsk(id: "b", kind: .morning, timestamp: 1, onDemand: true))
        #expect(WCMessage(dictionary: onDemand.dictionary()) == onDemand)
    }

    @Test func claimRequestSendsSleepOnlyForMorning() throws {
        let morning = MomentClaimRequest(MomentAsk(id: "a", kind: .morning, timestamp: 0, sleepMinutes: 400))
        #expect(morning.sleepMinutes == 400)
        let stress = MomentClaimRequest(MomentAsk(id: "b", kind: .stress, timestamp: 0, sleepMinutes: 400))
        #expect(stress.sleepMinutes == nil)
        let json = try #require(String(data: JSONEncoder().encode(morning), encoding: .utf8))
        #expect(json.contains("\"sleep_minutes\":400"))
        let answer = MomentClaimResponse(id: "a", kind: "morning", allowed: true, reason: "", text: "Good morning.")
        #expect(answer.push(at: 5) == MomentPush(id: "a", kind: .morning, allowed: true, reason: "", text: "Good morning.", timestamp: 5))
        #expect(MomentClaimResponse(id: "a", kind: "nap", allowed: true, reason: "", text: "").push(at: 0) == nil)
        // r2 N5: every moment is counted under one neutral kind on the Bridge (bridge/moments.py CLAIM_KIND), so the
        // Watch has no per-kind cap name; health_off was never sent.
        #expect(MomentBlock(rawValue: "health_off") == nil)
    }

    @Test func momentTogglesSyncAndOldSettingsDecodeAsOn() throws {
        var s = AmikaSettings()
        s.momentStress = false
        let d = s.wcDictionary()
        #expect(d["moment_stress_enabled"] as? Bool == false && d["moment_morning_enabled"] as? Bool == true)
        #expect(AmikaSettings(wc: d) == s)
        #expect(AmikaSettings(wc: [:]).momentBedtime)
        // Saved before the moments existed: the keys are missing, the moments are on.
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(AmikaSettings())) as? [String: Any])
        json.removeValue(forKey: "momentMorning")
        json.removeValue(forKey: "momentStress")
        json.removeValue(forKey: "momentBedtime")
        let old = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.momentMorning && old.momentStress && old.momentBedtime)
        #expect(try JSONDecoder().decode(AmikaSettings.self, from: JSONEncoder().encode(s)) == s)
        // The Bridge's copy carries them too, under the same keys.
        let bridge = s.bridgeSettings
        #expect(!bridge.momentStressEnabled && bridge.momentMorningEnabled)
        #expect(AmikaSettings(bridge: bridge).momentStress == false)
        for key in AmikaSettings.momentKeys { #expect(d[key] != nil) }
    }

    // MARK: contract with bridge/moments.py (fixtures written by tests/test_contract.py)

    @Test func bridgeMomentFixturesDecode() throws {
        let request = try JSONDecoder().decode(MomentClaimRequest.self, from: fixture("moment_claim_request.json"))
        #expect(request == MomentClaimRequest(MomentAsk(id: "7A0E1C2B-0000-4000-8000-0000000000B1", kind: .morning,
                                                        timestamp: 0, sleepMinutes: 432)))
        #expect(try jsonObject(JSONEncoder().encode(request)) == jsonObject(fixture("moment_claim_request.json")))
        let answer = try JSONDecoder().decode(MomentClaimResponse.self, from: fixture("moment_claim_response.json"))
        #expect(answer.allowed && answer.kind == "morning" && answer.text.hasPrefix("Good morning."))
        let brief = try JSONDecoder().decode(MorningBrief.self, from: fixture("morning_brief.json"))
        #expect(brief.needsReplyCount == 2 && brief.firstItem == "Sarah Lee about dinner" && !brief.voiced)
        #expect(brief.sleepMinutes == nil && brief.firstApproval == nil)
    }

    @Test func clientClaimsAMoment() async throws {
        let base = try #require(URL(string: "http://192.168.1.10:8000"))
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("moment_claim_response.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let answer = try await client.claimMoment(MomentClaimRequest(MomentAsk(id: "a", kind: .morning, timestamp: 0)))
        #expect(answer.allowed)
        let sent = try #require(transport.sent.first)
        #expect(sent.method == "POST" && sent.url.path == "/moments/claim")
        // The iPhone gives up before the Watch does (review of 4bd540c, blocking 2).
        #expect(sent.timeout == BridgeClient.momentTimeout && BridgeClient.momentTimeout < MomentPolicy.watchWait)
    }

    @Test func openingMorningSendsLastNightsSleep() async throws {
        let base = try #require(URL(string: "http://192.168.1.10:8000"))
        let body = try fixture("morning_brief.json")
        let transport = FakeTransport([HTTPResponse(status: 200, body: body), HTTPResponse(status: 200, body: body)])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        _ = try await client.morningBrief(sleepMinutes: 432)
        _ = try await client.morningBrief(sleepMinutes: nil)
        #expect(transport.sent.map { $0.url.query } == ["sleep_minutes=432", nil])
        #expect(transport.sent.allSatisfy { $0.url.path == "/moments/morning" && $0.timeout == BridgeClient.momentTimeout })
    }

    @Test func sleepMinutesCountOverlapsOnce() {
        let night = at(2026, 12, 1, 23, 30)
        let h = 3600.0
        #expect(SleepTotal.minutes([]) == nil)
        #expect(SleepTotal.minutes([(night, night.addingTimeInterval(7 * h))]) == 420)
        // Watch and iPhone both recorded the night, overlapping: counted once.
        #expect(SleepTotal.minutes([(night, night.addingTimeInterval(4 * h)), (night.addingTimeInterval(3 * h), night.addingTimeInterval(7 * h)),
                                    (night.addingTimeInterval(7.5 * h), night.addingTimeInterval(8 * h))]) == 450)
        #expect(SleepTotal.minutes([(night, night.addingTimeInterval(-h))]) == nil)
        #expect(SleepTotal.minutes([(night, night.addingTimeInterval(30 * h))]) == 1440)
    }

    // MARK: - iPhone relay

    struct Down: Error {}

    @Test func relayPassesTheBridgesAnswerAndFailsClosed() async throws {
        let now = at(2026, 12, 2, 14, 0)
        let ask = MomentAsk(id: "m-1", kind: .stress, timestamp: now.timeIntervalSince1970)
        let brief = try JSONDecoder().decode(MorningBrief.self, from: try fixture("morning_brief.json"))
        var sent: MomentClaimRequest?
        let yes = await MomentRelay.answer(ask, now: now, settings: healthOn, claim: { request in
            sent = request
            return MomentClaimResponse(id: request.id, kind: "stress", allowed: true, reason: "", text: MomentText.stressCheckIn)
        }, morning: { brief })
        #expect(sent == MomentClaimRequest(ask))
        #expect(yes.allowed && yes.text == MomentText.stressCheckIn && yes.kind == .stress)
        // Cap reached: not allowed, and no text reaches the Watch.
        let no = await MomentRelay.answer(ask, now: now, settings: healthOn, claim: { _ in
            MomentClaimResponse(id: "m-1", kind: "stress", allowed: false, reason: "cap_reached", text: "something")
        }, morning: { brief })
        #expect(!no.allowed && no.text.isEmpty && no.block == .capReached)
        // Bridge down, or an answer for another id or kind: unreachable, nothing shows.
        for claim: (MomentClaimRequest) async throws -> MomentClaimResponse in [
            { _ in throw Down() },
            { _ in MomentClaimResponse(id: "other", kind: "stress", allowed: true, reason: "", text: "x") },
            { _ in MomentClaimResponse(id: "m-1", kind: "morning", allowed: true, reason: "", text: "x") },
        ] {
            let down = await MomentRelay.answer(ask, now: now, settings: healthOn, claim: claim, morning: { brief })
            #expect(!down.allowed && down.block == .unreachable && down.text.isEmpty)
        }
    }

    @Test func relayOnDemandMorningSkipsTheClaim() async throws {
        let now = at(2026, 12, 2, 7, 5)
        let brief = try JSONDecoder().decode(MorningBrief.self, from: try fixture("morning_brief.json"))
        let ask = MomentAsk(id: "m-2", kind: .morning, timestamp: now.timeIntervalSince1970, sleepMinutes: 432, onDemand: true)
        var claimed = false
        let push = await MomentRelay.answer(ask, now: now, settings: healthOn, claim: { _ in
            claimed = true
            throw Down()
        }, morning: { brief })
        #expect(!claimed)
        #expect(push.allowed && push.text == brief.text)
        let down = await MomentRelay.answer(ask, now: now, settings: healthOn, claim: { _ in throw Down() }, morning: { throw Down() })
        #expect(!down.allowed && down.block == .unreachable)
    }

    @Test func healthUpdateGoesOnOnlyWithHealthContext() {
        let update = HealthUpdate(id: "h", timestamp: 0, heartRate: 72, stepsToday: 4000, workoutActive: false, workoutType: nil)
        var s = AmikaSettings()
        s.healthContext = false
        #expect(MomentRelay.healthContext(update, settings: s) == nil)
        s.healthContext = true
        #expect(MomentRelay.healthContext(update, settings: s) == HealthContextRequest(heartRate: 72, stepsToday: 4000))
    }

    // MARK: - Companion Mode is not exercise

    @Test func companionModeIsNotExercise() {
        #expect(ExerciseSignal.exercising(workoutSessionActive: true, companionModeActive: false))
        #expect(!ExerciseSignal.exercising(workoutSessionActive: true, companionModeActive: true))
        #expect(!ExerciseSignal.exercising(workoutSessionActive: false, companionModeActive: true))
        let end = at(2026, 12, 2, 14, 0)
        #expect(ExerciseSignal.workoutEnd(end, savedByAmika: false) == end)
        #expect(ExerciseSignal.workoutEnd(end, savedByAmika: true) == nil)
        // End to end through the rule and the gate: Companion Mode running, heart high, still: the check-in may come.
        let now = at(2026, 12, 2, 14, 30)
        let samples = (0...10).map { HeartSample(at: now.addingTimeInterval(Double(-$0) * 60), bpm: 110) }
        let exercising = ExerciseSignal.exercising(workoutSessionActive: true, companionModeActive: true)
        #expect(StressRule.standard.matches(samples: samples, stepsInWindow: 0, workoutActive: exercising, now: now))
        let conditions = MomentConditions(now: now, calendar: ny, settings: AmikaSettings(), workoutActive: exercising,
                                          lastWorkoutEnded: ExerciseSignal.workoutEnd(now.addingTimeInterval(-600), savedByAmika: true))
        #expect(MomentPolicy.localBlock(.stress, conditions, ledger: MomentLedger()) == nil)
        // A real workout still blocks it.
        #expect(!StressRule.standard.matches(samples: samples, stepsInWindow: 0, workoutActive: true, now: now))
    }

    /// Review of 4bd540c: background delivery is hourly, so a workout is often seen more than 15 minutes after it
    /// ended. It still blocks check-ins for its 30 minutes; only the iPhone update is for a fresh one.
    @Test func aLateSeenWorkoutStillBlocks() {
        let ended = at(2026, 12, 2, 14, 0)
        let seen = ended.addingTimeInterval(25 * 60)
        let saved = ExerciseSignal.saved(ended, previous: nil, now: seen)
        #expect(saved.lastEnded == ended && !saved.tellPhone)
        #expect(ExerciseSignal.saved(ended, previous: nil, now: ended.addingTimeInterval(60)).tellPhone)
        // An older workout seen later never moves the block back.
        #expect(ExerciseSignal.saved(ended.addingTimeInterval(-3600), previous: ended, now: seen).lastEnded == ended)
        let conditions = MomentConditions(now: seen, calendar: ny, settings: AmikaSettings(), lastWorkoutEnded: saved.lastEnded)
        #expect(MomentPolicy.localBlock(.stress, conditions, ledger: MomentLedger()) == .workout)
    }

    /// A refused morning claim is not asked again on every foreground: the cap, quiet hours or the toggle answered
    /// for today. Unreachable (the Bridge was not asked) may be asked again; a refused stress check-in may too.
    /// r2: the bedtime wind-down's link opens the moment on the Watch (and Amika's tab on the iPhone).
    @Test func theBedtimeLinkOpensTheMoment() throws {
        #expect(MomentLink.bedtime == "amika://moment/bedtime")
        #expect(MomentLink.kind(for: try #require(URL(string: MomentLink.bedtime))) == .bedtime)
        #expect(MomentLink.kind(for: try #require(URL(string: "AMIKA://moment/morning"))) == .morning)
        #expect(MomentLink.kind(for: try #require(URL(string: "amika://moment/nap"))) == nil)
        #expect(MomentLink.kind(for: try #require(URL(string: "amika://chat"))) == nil)
        #expect(MomentLink.kind(for: try #require(URL(string: "https://moment/bedtime"))) == nil)
        let opened = MomentLink.push(for: .bedtime, at: 3)
        #expect(opened?.allowed == true && opened?.text == MomentText.bedtime && opened?.kind == .bedtime)
        #expect(MomentLink.push(for: .stress, at: 3) == nil)  // a stress check-in is never opened from a link
    }

    /// r2 N1: a moment_push lost on the way (wrist down) must not let the next raise claim again under a new id: the
    /// same id is sent again within the moment's window, and the Bridge answers it from its memory, uncounted.
    @Test func anUnansweredMomentIsAskedAgainUnderTheSameId() {
        let t = at(2026, 12, 2, 7, 30)
        var ids = MomentAskIds()
        var made = 0
        func make() -> String { made += 1; return "id\(made)" }
        let first = ids.id(for: .morning, now: t, make: make)
        #expect(ids.id(for: .morning, now: t.addingTimeInterval(600), make: make) == first)
        #expect(ids.pending(first, now: t) == .morning)
        #expect(ids.id(for: .stress, now: t, make: make) != first)  // per kind
        ids.answered(first)
        #expect(ids.pending(first, now: t) == nil)
        #expect(ids.id(for: .morning, now: t.addingTimeInterval(700), make: make) != first)
        // Past the window, a new id.
        let late = ids.id(for: .stress, now: t.addingTimeInterval(MomentPolicy.resendWindow(.stress) + 1), make: make)
        #expect(late == "id4")
        #expect(MomentPolicy.resendWindow(.morning) == MomentPolicy.morningWindow)
    }

    // MARK: - re-review 3 of 947180f (docs/reviews/v15-heart-r3.md)

    /// B1(a): a stress check-in the Bridge refused (the cap, quiet hours, Focus) is not asked again that local day: a
    /// claim every 5 minutes would tell by its cadence when the heart rate was high. Unreachable may be asked again.
    @Test func aRefusedStressCheckInWaitsForTomorrow() {
        let refusedAt = at(2026, 12, 2, 14, 3)
        var ledger = MomentLedger()
        let refused = MomentPush(id: "s", kind: .stress, allowed: false, reason: "cap_reached", text: "", timestamp: 0)
        #expect(MomentPolicy.recordsRefusal(refused))
        #expect(!MomentPolicy.recordsRefusal(MomentPush(id: "s", kind: .stress, allowed: false, reason: "unreachable", text: "", timestamp: 0)))
        #expect(!MomentPolicy.recordsRefusal(MomentPush(id: "s", kind: .stress, allowed: true, reason: "", text: "x", timestamp: 0)))
        ledger.refuse(.stress, at: refusedAt)
        func block(_ now: Date) -> MomentBlock? {
            MomentPolicy.localBlock(.stress, MomentConditions(now: now, calendar: ny, settings: AmikaSettings()), ledger: ledger)
        }
        #expect(block(refusedAt.addingTimeInterval(5 * 60)) == .capReached)
        #expect(block(at(2026, 12, 2, 23, 59)) == .capReached)
        #expect(block(at(2026, 12, 3, 9, 0)) == nil)  // a new local day
        // Codable with the old ledger: a saved one without refusals still decodes.
        let old = try? JSONDecoder().decode(MomentLedger.self, from: Data(#"{"last":{"stress":0}}"#.utf8))
        #expect(old != nil)
    }

    /// B2: a push that comes back long after its ask (the wrist was down for hours) is not shown: only within the
    /// moment's resend window. A stress push 5 h late is dropped.
    @Test func aLatePushIsTakenOnlyWithinItsWindow() {
        let asked = at(2026, 12, 2, 14, 3)
        var ids = MomentAskIds()
        let id = ids.id(for: .stress, now: asked, make: { "s1" })
        #expect(ids.pending(id, now: asked.addingTimeInterval(60)) == .stress)
        #expect(ids.pending(id, now: asked.addingTimeInterval(5 * 3600)) == nil)
        let morning = ids.id(for: .morning, now: asked, make: { "m1" })
        #expect(ids.pending(morning, now: asked.addingTimeInterval(3 * 3600)) == .morning)
        #expect(ids.pending(morning, now: asked.addingTimeInterval(5 * 3600)) == nil)
    }

    /// r3 N1: the Watch's own fallback says good morning only in the morning window.
    @Test func theFallbackSaysGoodMorningOnlyInTheMorning() {
        let s = AmikaSettings()  // quiet hours 23:00-07:00: morning is 07:00-11:00
        #expect(MomentText.briefFallback(at: at(2026, 12, 2, 7, 5), calendar: ny, clock: .twelve, settings: s) == "Good morning. It's 7:05am.")
        #expect(MomentText.briefFallback(at: at(2026, 12, 2, 21, 5), calendar: ny, clock: .twelve, settings: s) == "Hi. It's 9:05pm.")
    }

    /// r3 N3 and the bedtime link from a notification tap: the Watch's moment notifications are found by id for
    /// Forget moments; a tapped notification's deep_link opens the moment.
    @Test func momentNotificationsAndTheirLinks() {
        #expect(MomentNotifications.identifier(for: "abc") == "amika-moment-abc")
        #expect(MomentNotifications.ours(["amika-moment-abc", "amika-hourly-9", "amika-moment-x"]) == ["amika-moment-abc", "amika-moment-x"])
        #expect(MomentLink.url(fromUserInfo: ["deep_link": "amika://moment/bedtime"]).flatMap(MomentLink.kind(for:)) == .bedtime)
        #expect(MomentLink.url(fromUserInfo: ["deep_link": "amika://chat"]).flatMap(MomentLink.kind(for:)) == nil)
        #expect(MomentLink.url(fromUserInfo: ["deep_link": 3]) == nil)
        #expect(MomentLink.url(fromUserInfo: [:]) == nil)
    }

    @Test func aRefusedMorningIsNotAskedAgainToday() {
        func push(_ kind: MomentKind, _ allowed: Bool, _ reason: String) -> MomentPush {
            MomentPush(id: "a", kind: kind, allowed: allowed, reason: reason, text: "", timestamp: 0)
        }
        #expect(MomentPolicy.recordsAnswer(push(.morning, true, "")))
        #expect(MomentPolicy.recordsAnswer(push(.morning, false, "cap_reached")))
        #expect(MomentPolicy.recordsAnswer(push(.morning, false, "no_scheduler")))
        #expect(!MomentPolicy.recordsAnswer(push(.morning, false, "unreachable")))
        #expect(MomentPolicy.recordsAnswer(push(.stress, true, "")))
        #expect(!MomentPolicy.recordsAnswer(push(.stress, false, "cap_reached")))
        let now = at(2026, 12, 2, 7, 30)
        var ledger = MomentLedger()
        ledger.record(.morning, at: now)
        let later = MomentConditions(now: now.addingTimeInterval(600), calendar: ny, settings: AmikaSettings())
        #expect(MomentPolicy.localBlock(.morning, later, ledger: ledger) != nil)
    }

    // MARK: - re-review 4 (docs/reviews/v15-heart-r4.md, D-49)

    /// D-49: with Health Context off a stress check-in stays on the Watch: the fixed text, once a local day, and the
    /// iPhone sends nothing to the Bridge. With it on, it is claimed as before.
    @Test func withHealthContextOffAStressCheckInNeverReachesTheBridge() async {
        var off = AmikaSettings()
        off.healthContext = false
        #expect(MomentPolicy.watchOnly(.stress, off))
        #expect(!MomentPolicy.watchOnly(.stress, healthOn))
        #expect(!MomentPolicy.watchOnly(.morning, off) && !MomentPolicy.watchOnly(.bedtime, off))
        let push = MomentPolicy.watchOnlyPush(.stress, at: at(2026, 12, 2, 14, 3))
        #expect(push?.allowed == true && push?.text == MomentText.stressCheckIn && push?.kind == .stress)
        #expect(MomentPolicy.watchOnlyPush(.morning, at: Date()) == nil)
        // The iPhone relays nothing for it, even from a Watch that asks.
        let ask = MomentAsk(id: "s", kind: .stress, timestamp: 0)
        var claimed = false
        let answer = await MomentRelay.answer(ask, now: Date(), settings: off, claim: { _ in
            claimed = true
            throw Down()
        }, morning: { throw Down() })
        // "watch_only", not "off": the Watch shows its own check-in for it (review of 86a9451, N4).
        #expect(!claimed && !answer.allowed && answer.block == .watchOnly && answer.text.isEmpty)
        let on = await MomentRelay.answer(ask, now: Date(), settings: healthOn, claim: { request in
            claimed = true
            return MomentClaimResponse(id: request.id, kind: "stress", allowed: true, reason: "", text: MomentText.stressCheckIn)
        }, morning: { throw Down() })
        #expect(claimed && on.allowed)
    }

    @Test func aWatchOnlyStressCheckInHasItsOwnLimitOfOneADay() {
        var off = AmikaSettings()
        off.healthContext = false
        var ledger = MomentLedger()
        func block(_ now: Date, _ s: AmikaSettings) -> MomentBlock? {
            MomentPolicy.localBlock(.stress, MomentConditions(now: now, calendar: ny, settings: s), ledger: ledger)
        }
        #expect(block(at(2026, 12, 2, 10, 0), off) == nil)
        ledger.record(.stress, at: at(2026, 12, 2, 10, 0))
        #expect(block(at(2026, 12, 2, 14, 0), off) == .capReached)  // past the 3 h cooldown, same day: no
        #expect(block(at(2026, 12, 2, 22, 59), off) == .capReached)
        #expect(block(at(2026, 12, 3, 10, 0), off) == nil)  // the next local day
        // Health Context on: the 3 h cooldown, then the Bridge's shared count decides.
        #expect(block(at(2026, 12, 2, 14, 0), healthOn) == nil)
    }

    /// r4 note 1: a refusal is recorded for any id the Watch asked, however late (not shown); note 3: a morning push is
    /// shown at most 10 minutes after its ask (its text says the time it was claimed).
    @Test func aLateAnswerIsRecordedButShownOnlyInTime() {
        let asked = at(2026, 12, 2, 7, 30)
        var ids = MomentAskIds()
        let s = ids.id(for: .stress, now: asked, make: { "s1" })
        let m = ids.id(for: .morning, now: asked, make: { "m1" })
        #expect(ids.asked(s)?.kind == .stress && ids.asked(m)?.at == asked)
        #expect(ids.asked("never") == nil)
        let refused = MomentPush(id: s, kind: .stress, allowed: false, reason: "cap_reached", text: "", timestamp: 0)
        let hoursLater = asked.addingTimeInterval(6 * 3600)
        #expect(ids.pending(s, now: hoursLater) == nil)  // past its window, yet still known as asked
        let late = MomentPolicy.handling(refused, askedAt: ids.asked(s)?.at, waiting: false, now: hoursLater)
        #expect(late?.refuse == true && late?.present == false)
        #expect(MomentPolicy.handling(refused, askedAt: nil, waiting: false, now: hoursLater) == nil)
        let morning = MomentPush(id: m, kind: .morning, allowed: true, reason: "", text: "Good morning. It's 7:30am.", timestamp: 0)
        let soon = MomentPolicy.handling(morning, askedAt: asked, waiting: false, now: asked.addingTimeInterval(9 * 60))
        #expect(soon?.present == true && soon?.record == true)
        let lateMorning = MomentPolicy.handling(morning, askedAt: asked, waiting: false, now: asked.addingTimeInterval(11 * 60))
        #expect(lateMorning?.present == false && lateMorning?.record == true)  // the slot is spent: not asked again
        #expect(MomentPolicy.handling(morning, askedAt: asked, waiting: true, now: asked.addingTimeInterval(20))?.present == true)
        ids.answered(s)
        #expect(ids.asked(s) == nil)  // a second copy of the answer does nothing
        // Bounded memory.
        var many = MomentAskIds()
        var n = 0
        for i in 0..<40 { _ = many.id(for: .stress, now: asked.addingTimeInterval(Double(i) * 3600), make: { n += 1; return "x\(n)" }) }
        #expect(many.asked("x1") == nil && many.asked("x40") != nil)
    }

    /// The Watch's app-wide Delete All wipes the moments (RT-13): ledger, disclaimer, asks, amika-moment-* notifications.
    @Test func theWatchDeleteAllWipesTheMoments() throws {
        let source = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaWatch/ViewModels/WatchViewModel.swift"),
                                encoding: .utf8)
        let body = try #require(source.range(of: "private func wipeThisWatch()"))
        let end = try #require(source.range(of: "\n    }\n", range: body.upperBound..<source.endIndex))
        #expect(source[body.lowerBound..<end.lowerBound].contains("MomentsWatch.shared.wipe()"))
    }

    // MARK: - re-review 5 (docs/reviews/v15-heart-r5.md)

    /// B5: Health Context switched off while a stress ask is out. The Watch shows its own check-in (D-49); the answer
    /// to the ask then comes back allowed. It is recorded (the id is done) but not shown: one check-in, not two.
    @Test func aStressAnswerIsNotShownOnTopOfACheckInShownSinceItsAsk() {
        let asked = at(2026, 12, 2, 14, 3)
        let push = MomentPush(id: "s1", kind: .stress, allowed: true, reason: "", text: MomentText.stressCheckIn, timestamp: 0)
        var ledger = MomentLedger()
        ledger.record(.stress, at: at(2026, 12, 2, 9, 0))  // an earlier one, before the ask: no bar
        let now = asked.addingTimeInterval(8 * 60)
        let alone = MomentPolicy.handling(push, askedAt: asked, waiting: false, now: now, lastShown: ledger.lastShown(.stress))
        #expect(alone?.present == true)
        // The Watch-only check-in 5 minutes after the ask (Health Context went off in between).
        ledger.record(.stress, at: asked.addingTimeInterval(5 * 60))
        for waiting in [true, false] {
            let second = MomentPolicy.handling(push, askedAt: asked, waiting: waiting, now: now, lastShown: ledger.lastShown(.stress))
            #expect(second?.present == false && second?.record == true)
        }
        // A refusal is still a refusal; a morning greeting is not held back by a check-in.
        let refused = MomentPush(id: "s1", kind: .stress, allowed: false, reason: "cap_reached", text: "", timestamp: 0)
        #expect(MomentPolicy.handling(refused, askedAt: asked, waiting: true, now: now, lastShown: ledger.lastShown(.stress))?.refuse == true)
        let morning = MomentPush(id: "m1", kind: .morning, allowed: true, reason: "", text: "Good morning.", timestamp: 0)
        #expect(MomentPolicy.handling(morning, askedAt: asked, waiting: true, now: now, lastShown: ledger.lastShown(.stress))?.present == true)
        // And the other order holds too: shown through the Bridge, then Health Context off the same day: no second.
        var off = AmikaSettings()
        off.healthContext = false
        #expect(MomentPolicy.localBlock(.stress, MomentConditions(now: now, calendar: ny, settings: off), ledger: ledger) == .capReached)
    }

    /// NB1: the ids of asks still out survive a relaunch of the Watch app (saved as JSON): the next ask of that kind
    /// resends the same id, and a late answer is still known.
    @Test func askIdsSurviveARelaunch() throws {
        let t = at(2026, 12, 2, 7, 30)
        var ids = MomentAskIds()
        let m = ids.id(for: .morning, now: t, make: { "m1" })
        let s = ids.id(for: .stress, now: t.addingTimeInterval(60), make: { "s1" })
        let done = ids.id(for: .bedtime, now: t, make: { "b1" })
        ids.answered(done)
        let relaunched = try JSONDecoder().decode(MomentAskIds.self, from: JSONEncoder().encode(ids))
        #expect(relaunched == ids)
        var again = relaunched
        #expect(again.id(for: .morning, now: t.addingTimeInterval(900), make: { "new" }) == m)
        #expect(again.pending(s, now: t.addingTimeInterval(120)) == .stress)
        #expect(again.asked(s)?.at == t.addingTimeInterval(60) && again.asked(done) == nil)
        // Saved data from a broken or older build never stops the app: unknown kinds are dropped.
        let odd = try JSONDecoder().decode(MomentAskIds.self, from: Data(#"{"open":{"nap":{"id":"n","kind":"nap","at":0}},"asked":[{"id":"n","kind":"nap","at":0},{"id":"s9","kind":"stress","at":10}]}"#.utf8))
        #expect(odd.asked("n") == nil && odd.asked("s9")?.kind == .stress)
        // The Watch saves them, loads them at launch and removes them on its wipe.
        let source = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaWatch/Services/MomentsWatch.swift"),
                                encoding: .utf8)
        #expect(source.contains("decode(MomentAskIds.self") && source.contains("removeObject(forKey: Keys.askIds)"))
        #expect(DeleteAll.keysToRemove(from: ["amika.moments.askIds"]) == ["amika.moments.askIds"])
    }

    /// NB3: a morning answer says the time it was made ("It's 7:05am"). An old copy that turns up while a resend of
    /// the same id is waiting (the iPhone's queue) is not shown and not taken as the answer: the fresh one is.
    @Test func anOldMorningAnswerIsNotShownForAResend() {
        let asked = at(2026, 12, 2, 7, 5)
        let resent = asked.addingTimeInterval(85 * 60)  // 8:30, the same id (the morning window)
        let old = MomentPush(id: "m1", kind: .morning, allowed: true, reason: "", text: "Good morning. It's 7:05am.",
                             timestamp: asked.timeIntervalSince1970 + 4)
        let fresh = MomentPush(id: "m1", kind: .morning, allowed: true, reason: "", text: "Good morning. It's 8:30am.",
                               timestamp: resent.timeIntervalSince1970 + 2)
        let now = resent.addingTimeInterval(3)
        #expect(MomentPolicy.staleAnswer(old, waiting: true, now: now))
        #expect(MomentPolicy.handling(old, askedAt: asked, waiting: true, now: now)?.present == false)
        #expect(!MomentPolicy.staleAnswer(fresh, waiting: true, now: now))
        #expect(MomentPolicy.handling(fresh, askedAt: asked, waiting: true, now: now)?.present == true)
        // Not waiting any more: the old copy is the answer (recorded, the slot is spent), still not shown.
        #expect(!MomentPolicy.staleAnswer(old, waiting: false, now: now))
        let late = MomentPolicy.handling(old, askedAt: asked, waiting: false, now: now)
        #expect(late?.record == true && late?.present == false)
        // A refusal has no time in it, a stress check-in neither; an iPhone that sends no time is taken as before.
        let refused = MomentPush(id: "m1", kind: .morning, allowed: false, reason: "cap_reached", text: "", timestamp: asked.timeIntervalSince1970)
        #expect(!MomentPolicy.staleAnswer(refused, waiting: true, now: now))
        let stress = MomentPush(id: "s1", kind: .stress, allowed: true, reason: "", text: MomentText.stressCheckIn, timestamp: asked.timeIntervalSince1970)
        #expect(!MomentPolicy.staleAnswer(stress, waiting: true, now: now))
        let unstamped = MomentPush(id: "m1", kind: .morning, allowed: true, reason: "", text: "Good morning.", timestamp: 0)
        #expect(!MomentPolicy.staleAnswer(unstamped, waiting: true, now: now))
        // The Watch keeps waiting for the fresh answer when an old copy comes.
        let source = (try? String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaWatch/Services/MomentsWatch.swift"),
                                  encoding: .utf8)) ?? ""
        #expect(source.contains("MomentPolicy.staleAnswer("))
    }

    /// A Watch clock set back (the record is then ahead of the clock) must not open the day's limit again: a record up
    /// to a day ahead counts as now. Further ahead it is taken as a wrong clock at the time, and ignored as before.
    @Test func aClockSetBackDoesNotSkipTheDailyLimit() {
        var off = AmikaSettings()
        off.healthContext = false
        let shown = at(2026, 12, 2, 14, 0)
        var ledger = MomentLedger()
        ledger.record(.stress, at: shown)
        func block(_ now: Date, _ s: AmikaSettings, _ l: MomentLedger) -> MomentBlock? {
            MomentPolicy.localBlock(.stress, MomentConditions(now: now, calendar: ny, settings: s), ledger: l)
        }
        #expect(block(at(2026, 12, 2, 13, 0), off, ledger) == .capReached)   // back one hour
        #expect(block(at(2026, 12, 1, 15, 0), off, ledger) == .capReached)   // back to yesterday afternoon
        #expect(block(at(2026, 12, 2, 13, 0), healthOn, ledger) == .cooldown)  // the 3 h cooldown too
        #expect(block(at(2026, 11, 20, 13, 0), off, ledger) == nil)  // days ahead: that clock was wrong, not this one
        // A refusal held until the end of the day holds across a set-back too.
        var refusedLedger = MomentLedger()
        refusedLedger.refuse(.stress, at: shown)
        #expect(block(at(2026, 12, 2, 13, 0), healthOn, refusedLedger) == .capReached)
        #expect(block(at(2026, 12, 3, 9, 0), healthOn, refusedLedger) == nil)
        // Morning: shown at 7:30, the clock goes back to 7:10: not asked again.
        var morning = MomentLedger()
        morning.record(.morning, at: at(2026, 12, 2, 7, 30))
        #expect(MomentPolicy.localBlock(.morning, MomentConditions(now: at(2026, 12, 2, 7, 10), calendar: ny, settings: AmikaSettings()),
                                        ledger: morning) == .cooldown)
    }

    /// The limit as the user reads it: 2 a day in all, and with Health Context off one heart check-in on top, kept on
    /// the Watch (D-49). The iPhone's Settings footer and docs/MOMENTS.md say so.
    @Test func theSettingsTextSaysTheWatchOnlyCheckInComesOnTop() throws {
        // D-62: bedtime comes from the device, so 3 moments a day in all (this test read "At most 2 a day" before).
        #expect(MomentText.limitFooter.contains("At most 3 moments a day") && MomentText.limitFooter.contains("Health Context off"))
        // Review NB5: what holds the check-in back is said as it is (movement, 30 minutes after a workout).
        #expect(MomentText.limitFooter.contains("30 minutes after a workout") && !MomentText.limitFooter.contains("in Focus or a workout"))
        let relay = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhone/Interaction/HeartRelay.swift"), encoding: .utf8)
        #expect(relay.contains("Text(MomentText.limitFooter)") && !relay.contains("At most 2 a day in all, never"))
        let morning = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaWatch/Views/MorningView.swift"), encoding: .utf8)
        #expect(!morning.contains("Until the Watch has a Delete All"))
    }

    // MARK: - D-54: Health Context on, the Bridge unreachable

    /// D-54: with Health Context on and the Bridge unreachable (the Mac asleep: the claim answers "unreachable", or
    /// nothing answers), a stress check-in falls back to the Watch-only one: D-49's fixed message, the Watch's own
    /// limit of one a local day. Not for a refusal, not for another kind.
    @Test func anUnreachableBridgeFallsBackToTheWatchOnlyCheckIn() {
        let now = at(2026, 12, 2, 14, 10)
        let unreachable = MomentPush(id: "s1", kind: .stress, allowed: false, reason: "unreachable", text: "", timestamp: 0)
        #expect(MomentPolicy.fallsBackToWatch(unreachable))
        #expect(!MomentPolicy.fallsBackToWatch(MomentPush(id: "s1", kind: .stress, allowed: false, reason: "cap_reached", text: "", timestamp: 0)))
        #expect(!MomentPolicy.fallsBackToWatch(MomentPush(id: "s1", kind: .stress, allowed: true, reason: "", text: "x", timestamp: 0)))
        #expect(!MomentPolicy.fallsBackToWatch(MomentPush(id: "m1", kind: .morning, allowed: false, reason: "unreachable", text: "", timestamp: 0)))
        var ledger = MomentLedger()
        let push = MomentPolicy.watchFallback(.stress, conditions(now, settings: healthOn), ledger: ledger)
        #expect(push?.allowed == true && push?.kind == .stress && push?.text == MomentText.stressCheckIn)
        #expect(MomentPolicy.watchFallback(.morning, conditions(now, settings: healthOn), ledger: ledger) == nil)
        #expect(MomentPolicy.watchFallback(.bedtime, conditions(now, settings: healthOn), ledger: ledger) == nil)
        // Health Context off never gets here (nothing was asked: D-49 showed it already).
        #expect(MomentPolicy.watchFallback(.stress, conditions(now), ledger: ledger) == nil)
        // What changed during the wait still counts: the toggle, Focus, a workout, quiet hours.
        var toggledOff = healthOn
        toggledOff.momentStress = false
        #expect(MomentPolicy.watchFallback(.stress, conditions(now, settings: toggledOff), ledger: ledger) == nil)
        #expect(MomentPolicy.watchFallback(.stress, conditions(now, settings: healthOn, focus: true), ledger: ledger) == nil)
        #expect(MomentPolicy.watchFallback(.stress, conditions(now, settings: healthOn, workout: true), ledger: ledger) == nil)
        #expect(MomentPolicy.watchFallback(.stress, conditions(at(2026, 12, 2, 23, 30), settings: healthOn), ledger: ledger) == nil)
        // The Watch's own limit: one a local day, whoever showed the first (the fallback or a claimed one).
        ledger.record(.stress, at: now)
        #expect(MomentPolicy.watchFallback(.stress, conditions(at(2026, 12, 2, 18, 0), settings: healthOn), ledger: ledger) == nil)
        #expect(MomentPolicy.watchFallback(.stress, conditions(at(2026, 12, 3, 14, 10), settings: healthOn), ledger: ledger) != nil)
        // A check-in the Bridge refused today is not replaced by the Watch's own.
        var refused = MomentLedger()
        refused.refuse(.stress, at: at(2026, 12, 2, 9, 0))
        #expect(MomentPolicy.watchFallback(.stress, conditions(now, settings: healthOn), ledger: refused) == nil)
    }

    /// D-54 with r5 B5: the Bridge comes back and the answer to the ask arrives late, allowed. The fallback was shown
    /// since the ask, so the answer is recorded and not shown: one check-in. A resend of the id is not made either
    /// (the 3-hour cooldown), and a later "unreachable" for it brings no second fallback.
    @Test func aLateAnswerAfterTheFallbackIsNotShownAgain() {
        let asked = at(2026, 12, 2, 14, 10)
        var ids = MomentAskIds()
        let id = ids.id(for: .stress, now: asked, make: { "s1" })
        var ledger = MomentLedger()
        // "unreachable" comes 15 s later: nothing recorded by the answer itself, the id is kept, the fallback shows.
        let shownAt = asked.addingTimeInterval(15)
        let unreachable = MomentPush(id: id, kind: .stress, allowed: false, reason: "unreachable", text: "", timestamp: 0)
        let first = MomentPolicy.handling(unreachable, askedAt: ids.asked(id)?.at, waiting: true, now: shownAt, lastShown: ledger.lastShown(.stress))
        #expect(first?.present == false && first?.record == false && first?.refuse == false)
        #expect(MomentPolicy.watchFallback(.stress, conditions(shownAt, settings: healthOn), ledger: ledger) != nil)
        ledger.record(.stress, at: shownAt)
        // The Mac wakes; the iPhone's queued answer to the same id arrives, allowed, in or out of the 30 s wait.
        let allowed = MomentPush(id: id, kind: .stress, allowed: true, reason: "", text: MomentText.stressCheckIn, timestamp: 0)
        for (waiting, later) in [(true, 25.0), (false, 120.0), (false, 20 * 60.0)] {
            let late = MomentPolicy.handling(allowed, askedAt: ids.asked(id)?.at, waiting: waiting, now: asked.addingTimeInterval(later),
                                             lastShown: ledger.lastShown(.stress))
            #expect(late?.present == false && late?.record == true)
        }
        // No new ask in the cooldown, and no second fallback that day.
        let soon = conditions(asked.addingTimeInterval(10 * 60), settings: healthOn)
        #expect(MomentPolicy.localBlock(.stress, soon, ledger: ledger) == .cooldown)
        #expect(MomentPolicy.watchFallback(.stress, soon, ledger: ledger) == nil)
        // The Watch falls back on an "unreachable" answer and on no answer at all.
        let source = (try? String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaWatch/Services/MomentsWatch.swift"),
                                  encoding: .utf8)) ?? ""
        #expect(source.contains("MomentPolicy.fallsBackToWatch(push)") && source.components(separatedBy: "fallBack(").count >= 4)
    }

    // MARK: - review of 86a9451 (N1-N4, N6)

    /// N1/N2: "shown since its ask" is the ask's own mark, not a comparison of clock times. The clock steps back 60 s
    /// during the wait: the fallback is recorded at 14:09:30, before the ask's 14:10:00, and the allowed answer that
    /// comes later must still not be shown.
    @Test func anAskTheWatchAnsweredItselfIsMarkedNotTimed() throws {
        let asked = at(2026, 12, 2, 14, 10)
        var ids = MomentAskIds()
        let id = ids.id(for: .stress, now: asked, make: { "s1" })
        let morning = ids.id(for: .morning, now: asked, make: { "m1" })
        #expect(!ids.shownByWatch(id))
        var ledger = MomentLedger()
        let shownAt = asked.addingTimeInterval(-30)  // the clock went back 60 s, then 30 s passed
        ledger.record(.stress, at: shownAt)
        ids.markShownByWatch(.stress)
        #expect(ids.shownByWatch(id) && !ids.shownByWatch(morning) && !ids.shownByWatch("never"))
        let allowed = MomentPush(id: id, kind: .stress, allowed: true, reason: "", text: MomentText.stressCheckIn, timestamp: 0)
        for waiting in [true, false] {
            let late = MomentPolicy.handling(allowed, askedAt: ids.asked(id)?.at, waiting: waiting, now: asked.addingTimeInterval(60),
                                             lastShown: ledger.lastShown(.stress), shownByWatch: ids.shownByWatch(id))
            #expect(late?.present == false && late?.record == true)
        }
        // The mark survives a relaunch and goes with the answer; an ask made after the mark is not marked.
        var relaunched = try JSONDecoder().decode(MomentAskIds.self, from: JSONEncoder().encode(ids))
        #expect(relaunched.shownByWatch(id) && relaunched == ids)
        relaunched.answered(id)
        #expect(!relaunched.shownByWatch(id))
        let next = relaunched.id(for: .stress, now: asked.addingTimeInterval(4 * 3600), make: { "s2" })
        #expect(!relaunched.shownByWatch(next))
        // Saved before the mark existed: decodes, nothing marked.
        let old = try JSONDecoder().decode(MomentAskIds.self, from: Data(#"{"open":{},"asked":[{"id":"s9","kind":"stress","at":10}]}"#.utf8))
        #expect(!old.shownByWatch("s9") && old.asked("s9") != nil)
        // The Watch marks on both paths (Watch-only with an ask out, and the fallback) and passes the mark on.
        let source = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaWatch/Services/MomentsWatch.swift"), encoding: .utf8)
        #expect(source.components(separatedBy: "askIds.markShownByWatch(").count == 3 && source.contains("shownByWatch: askIds.shownByWatch(push.id)"))
    }

    /// N3: a ledger record is never replaced by an earlier time (a late answer recorded after the clock went back
    /// would move "today's check-in" to yesterday and open the day again). A record far ahead (a wrong clock when it
    /// was written) is still replaced.
    @Test func theLedgerNeverMovesBackwards() {
        var off = AmikaSettings()
        off.healthContext = false
        off.quietHours.enabled = false
        let shown = at(2026, 12, 3, 0, 29)
        var ledger = MomentLedger()
        ledger.record(.stress, at: shown)
        ledger.record(.stress, at: shown.addingTimeInterval(-3600 + 60))  // the clock back 1 h: 23:30 the day before
        #expect(ledger.lastShown(.stress) == shown)
        let later = MomentConditions(now: at(2026, 12, 3, 2, 40), calendar: ny, settings: off)  // 3 h 10 min after 23:30
        #expect(MomentPolicy.localBlock(.stress, later, ledger: ledger) == .capReached)
        ledger.record(.stress, at: shown.addingTimeInterval(60))
        #expect(ledger.lastShown(.stress) == shown.addingTimeInterval(60))  // forwards as ever
        ledger.refuse(.stress, at: shown)
        ledger.refuse(.stress, at: shown.addingTimeInterval(-7200))
        #expect(ledger.refused(.stress, sameDayAs: shown.addingTimeInterval(60), calendar: ny))
        // Written under a clock days ahead: the next real record replaces it.
        var wrong = MomentLedger()
        wrong.record(.stress, at: shown.addingTimeInterval(30 * 86400))
        wrong.record(.stress, at: shown)
        #expect(wrong.lastShown(.stress) == shown)
    }

    /// N4: the iPhone's Health Context is off and the Watch has not got that setting yet, so the Watch asked. The
    /// answer is "watch_only": not a refusal (it must not block the day), and the Watch shows its own check-in.
    /// A toggle that is off on the iPhone answers "off": nothing is shown, and that is no refusal for the day either.
    @Test func anAnswerOfWatchOnlyIsNotARefusal() async {
        var phone = AmikaSettings()
        phone.healthContext = false
        let now = at(2026, 12, 2, 14, 10)
        let ask = MomentAsk(id: "s1", kind: .stress, timestamp: 0)
        let answer = await MomentRelay.answer(ask, now: now, settings: phone, claim: { _ in throw Down() }, morning: { throw Down() })
        #expect(answer.reason == "watch_only" && answer.block == .watchOnly && !answer.allowed)
        #expect(!MomentPolicy.recordsRefusal(answer) && !MomentPolicy.recordsAnswer(answer))
        #expect(MomentPolicy.fallsBackToWatch(answer))
        // The Watch still believes Health Context is on: the fallback shows, under the Watch-only limit.
        #expect(MomentPolicy.watchFallback(.stress, conditions(now, settings: healthOn), ledger: MomentLedger()) != nil)
        // The heart check-in switched off on the iPhone, not yet on the Watch: "off", nothing claimed, nothing shown.
        var toggledOff = healthOn
        toggledOff.momentStress = false
        var claimed = false
        let off = await MomentRelay.answer(ask, now: now, settings: toggledOff, claim: { _ in claimed = true; throw Down() }, morning: { throw Down() })
        #expect(!claimed && off.block == .off && !MomentPolicy.fallsBackToWatch(off) && !MomentPolicy.recordsRefusal(off))
        phone.momentStress = false
        let both = await MomentRelay.answer(ask, now: now, settings: phone, claim: { _ in throw Down() }, morning: { throw Down() })
        #expect(both.block == .off)
        // A real refusal still holds for the day.
        #expect(MomentPolicy.recordsRefusal(MomentPush(id: "s1", kind: .stress, allowed: false, reason: "cap_reached", text: "", timestamp: 0)))
    }

    /// N6: how old a morning answer is, is measured on the Watch's clock alone: the iPhone sends back the time of the
    /// request it answers (the Watch's). An iPhone clock 20 minutes off must not hide every morning greeting.
    @Test func aMorningAnswerCarriesTheWatchsRequestTime() async {
        let watchNow = at(2026, 12, 2, 7, 5)
        let phoneNow = watchNow.addingTimeInterval(20 * 60)  // the iPhone's clock is 20 minutes ahead
        let ask = MomentAsk(id: "m1", kind: .morning, timestamp: watchNow.timeIntervalSince1970)
        let push = await MomentRelay.answer(ask, now: phoneNow, settings: healthOn, claim: { request in
            MomentClaimResponse(id: request.id, kind: "morning", allowed: true, reason: "", text: "Good morning. It's 7:05am.")
        }, morning: { throw Down() })
        #expect(push.timestamp == watchNow.timeIntervalSince1970)
        let seen = watchNow.addingTimeInterval(4)
        #expect(MomentPolicy.handling(push, askedAt: watchNow, waiting: true, now: seen)?.present == true)
        #expect(!MomentPolicy.staleAnswer(push, waiting: true, now: seen))
        // The same answer, delivered 85 minutes later while a resend waits: old, by the Watch's clock.
        #expect(MomentPolicy.staleAnswer(push, waiting: true, now: watchNow.addingTimeInterval(85 * 60)))
        // A request with no time (an older Watch): the iPhone's own time, as before.
        let unstamped = await MomentRelay.answer(MomentAsk(id: "m2", kind: .morning, timestamp: 0), now: phoneNow, settings: healthOn,
                                                 claim: { request in
            MomentClaimResponse(id: request.id, kind: "morning", allowed: true, reason: "", text: "x")
        }, morning: { throw Down() })
        #expect(unstamped.timestamp == phoneNow.timeIntervalSince1970)
    }

    // MARK: - D-62: the bedtime wind-down is the devices' own local notification

    /// The notice: the fixed text, the Breathe link, at the start of quiet hours, every night. None (cancel) with the
    /// switch off, quiet hours off or empty.
    @Test func theBedtimeNoticeFollowsQuietHoursAndItsSwitch() {
        var s = AmikaSettings()
        let notice = BedtimeSchedule.notice(settings: s, device: .watch)
        #expect(notice?.hour == s.quietHours.start.hour && notice?.minute == s.quietHours.start.minute)
        #expect(notice?.body == MomentText.bedtime && notice?.title == "Amika" && notice?.deepLink == MomentLink.bedtime)
        #expect(notice?.userInfo == ["deep_link": MomentLink.bedtime])
        #expect(BedtimeNotice.identifier == "amika-moment-bedtime")
        s.quietHours.start = ClockTime(hour: 21, minute: 30)
        #expect(BedtimeSchedule.notice(settings: s, device: .watch)?.hour == 21)   // re-planned when quiet hours change
        #expect(BedtimeSchedule.notice(settings: s, device: .watch)?.minute == 30)
        var off = s
        off.momentBedtime = false
        #expect(BedtimeSchedule.notice(settings: off, device: .watch) == nil)
        var noQuiet = s
        noQuiet.quietHours.enabled = false
        #expect(BedtimeSchedule.notice(settings: noQuiet, device: .watch) == nil)
        var empty = s
        empty.quietHours.end = empty.quietHours.start
        #expect(BedtimeSchedule.notice(settings: empty, device: .watch) == nil)
        // The other moments' switches and Health Context do not matter.
        var others = s
        others.momentMorning = false
        others.momentStress = false
        others.healthContext = false
        #expect(BedtimeSchedule.notice(settings: others, device: .watch) != nil)
    }

    /// One sender, never both: the Watch when its app is installed, the iPhone only when it is not.
    @Test func oneDeviceSendsTheBedtimeNotice() {
        let s = AmikaSettings()
        #expect(BedtimeSchedule.sends(.watch))
        #expect(!BedtimeSchedule.sends(.phone(paired: true, watchAppInstalled: true)))
        #expect(BedtimeSchedule.sends(.phone(paired: true, watchAppInstalled: false)))
        #expect(BedtimeSchedule.sends(.phone(paired: false, watchAppInstalled: false)))
        #expect(BedtimeSchedule.sends(.phone(paired: false, watchAppInstalled: true)))  // a stale flag without a paired Watch
        #expect(BedtimeSchedule.notice(settings: s, device: .phone(paired: true, watchAppInstalled: true)) == nil)
        #expect(BedtimeSchedule.notice(settings: s, device: .phone(paired: false, watchAppInstalled: false)) != nil)
        for paired in [true, false] {
            for installed in [true, false] {
                let phone = BedtimeSchedule.sends(.phone(paired: paired, watchAppInstalled: installed))
                let watchRuns = paired && installed  // the Watch app can only plan when it is there
                #expect(phone != watchRuns)
            }
        }
    }

    /// Once a night across the DST nights, as a daily calendar trigger on hour and minute fires. A start inside the
    /// missing hour (02:30 on the spring-forward night) moves to the next valid time, still once.
    @Test func theBedtimeNoticeFiresOnceANightAcrossDST() throws {
        var s = AmikaSettings()
        for (y, mo, d) in [(2026, 3, 6), (2026, 10, 30), (2026, 12, 30)] {
            for start in [ClockTime(hour: 23, minute: 0), ClockTime(hour: 1, minute: 30), ClockTime(hour: 2, minute: 30), ClockTime(hour: 0, minute: 5)] {
                s.quietHours.start = start
                s.quietHours.end = ClockTime(hour: 7, minute: 0)
                let notice = try #require(BedtimeSchedule.notice(settings: s, device: .watch))
                let from = at(y, mo, d, 12, 0)
                let dates = BedtimeSchedule.fireDates(notice, after: from, count: 4, calendar: ny)
                #expect(dates.count == 4)
                var days = Set<DateComponents>()
                for (i, date) in dates.enumerated() {
                    days.insert(ny.dateComponents([.year, .month, .day], from: date))
                    if i > 0 {
                        let gap = date.timeIntervalSince(dates[i - 1])
                        #expect(gap >= 23 * 3600 - 1800 && gap <= 25 * 3600 + 1800)
                    }
                    // It is the start of quiet hours as the Watch's own rule sees it: the wind-down's window is open.
                    let c = MomentConditions(now: date, calendar: ny, settings: s)
                    #expect(MomentPolicy.bedtimeStart(atOrBefore: date, c) == date)
                }
                #expect(days.count == 4)
            }
        }
        // Another zone, another hemisphere's DST.
        let santiago = m3Cal("America/Santiago")
        s.quietHours.start = ClockTime(hour: 23, minute: 30)
        let notice = try #require(BedtimeSchedule.notice(settings: s, device: .watch))
        let dates = BedtimeSchedule.fireDates(notice, after: at(2026, 9, 4, 12, 0, cal: santiago), count: 3, calendar: santiago)
        #expect(Set(dates.map { santiago.dateComponents([.day], from: $0).day }).count == 3)
    }

    /// Delete All and the wiring: the Watch's wipe removes every amika-moment-* request (this one too), the iPhone's
    /// removes all pending requests; both apps plan through AmikaCore and the Watch plans when settings arrive.
    @Test func theBedtimeNoticeIsWipedAndWired() throws {
        #expect(MomentNotifications.ours([BedtimeNotice.identifier, "hourly-1"]) == [BedtimeNotice.identifier])
        func read(_ path: String) throws -> String {
            try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
        }
        let watch = try read("AmikaWatch/Services/MomentsWatch.swift")
        #expect(watch.contains("BedtimeSchedule.plan(settings:") && watch.contains("device: .watch"))
        // Review NB3: the listed wipe leaves the bedtime requests out; they go by name and are planned again.
        #expect(watch.contains("removePendingNotificationRequests(withIdentifiers: MomentNotifications.listed(pending))"))
        #expect(watch.contains("removePendingNotificationRequests(withIdentifiers: BedtimeNotice.allIdentifiers)"))
        let model = try read("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(model.components(separatedBy: "MomentsWatch.shared.planBedtime(").count >= 3)  // at launch and on a settings sync
        let phone = try read("AmikaPhone/Interaction/HeartRelay.swift")
        #expect(phone.contains("BedtimeSchedule.plan(settings:") && phone.contains(".phone(paired:"))
        let phoneModel = try read("AmikaPhone/Models/PhoneModel.swift")
        #expect(phoneModel.contains("BedtimePhone.plan(") && phoneModel.contains("center.removeAllPendingNotificationRequests()"))
        let services = try read("AmikaPhone/Services/PhoneServices.swift")
        #expect(services.contains("sessionWatchStateDidChange") && services.contains("BedtimePhone.plan("))
        #expect(DeleteAll.knownStoringCalls["AmikaPhone/Interaction/HeartRelay.swift .add(UNNotificationRequest"] == .notifications)
    }

    /// Review NB2: right after Delete All the defaults (bedtime on, quiet hours 23:00) are planned at once, on the
    /// device that sends; both apps call it at the end of their wipe.
    @Test func deleteAllPlansTheDefaultsAtOnce() throws {
        let now = at(2026, 12, 2, 15, 0)
        let alone = BedtimeSchedule.afterDeleteAll(device: .phone(paired: false, watchAppInstalled: false), now: now, calendar: ny)
        #expect(alone.requests == [BedtimeNotice(hour: 23, minute: 0)])
        #expect(alone.requests.first?.requestIdentifier == BedtimeNotice.identifier)
        #expect(alone.memory == BedtimeMemory(hour: 23, minute: 0, since: now))  // nothing remembered from before
        #expect(!alone.remove.contains(BedtimeNotice.identifier) && alone.remove.count == 7)
        let withWatch = BedtimeSchedule.afterDeleteAll(device: .phone(paired: true, watchAppInstalled: true), now: now, calendar: ny)
        #expect(withWatch.requests.isEmpty && withWatch.remove == BedtimeNotice.allIdentifiers)
        // review-67: the Watch waits for the word of the iPhone's gate, sent after its own wipe
        #expect(BedtimeSchedule.afterDeleteAll(device: .watch, now: now, calendar: ny).requests.isEmpty)
        func read(_ path: String) throws -> String {
            try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
        }
        // After the stores are gone, so the plan is the last thing a wipe does.
        let phone = try read("AmikaPhone/Models/PhoneModel.swift")
        let wipe = try #require(phone.range(of: "private func wipeThisPhone()"))
        let reset = try #require(phone.range(of: "settings = AmikaSettings()", range: wipe.upperBound..<phone.endIndex))
        let planned = try #require(phone.range(of: "BedtimePhone.planAfterDeleteAll()", range: wipe.upperBound..<phone.endIndex))
        let removeAll = try #require(phone.range(of: "center.removeAllPendingNotificationRequests()", range: wipe.upperBound..<phone.endIndex))
        #expect(removeAll.lowerBound < reset.lowerBound && reset.lowerBound < planned.lowerBound)
        let watch = try read("AmikaWatch/ViewModels/WatchViewModel.swift")
        let watchWipe = try #require(watch.range(of: "private func wipeThisWatch()"))
        let momentsWipe = try #require(watch.range(of: "MomentsWatch.shared.wipe()", range: watchWipe.upperBound..<watch.endIndex))
        let plan = try #require(watch.range(of: "MomentsWatch.shared.planBedtimeAfterDeleteAll()", range: watchWipe.upperBound..<watch.endIndex))
        let keys = try #require(watch.range(of: "DeleteAll.keysToRemove(from: domain.keys)", range: watchWipe.upperBound..<watch.endIndex))
        #expect(momentsWipe.lowerBound < keys.lowerBound && keys.lowerBound < plan.lowerBound)
    }

    /// Review NB3: a wipe that has to list pending requests first never touches the bedtime requests; those have
    /// known names, so they are removed without waiting and a plan made meanwhile stays.
    @Test func theListedWipeLeavesTheBedtimeRequestsToTheirNames() {
        let pending = [BedtimeNotice.identifier, BedtimeNotice.identifier + "-w3", "amika-moment-abc", "hourly-1"]
        #expect(MomentNotifications.listed(pending) == ["amika-moment-abc"])
        #expect(MomentNotifications.ours(pending).count == 3)
        #expect(BedtimeNotice.allIdentifiers.count == 8 && Set(BedtimeNotice.allIdentifiers).count == 8)
        #expect(BedtimeNotice.allIdentifiers.allSatisfy { $0.hasPrefix(MomentNotifications.prefix) })
        var weekly = BedtimeNotice(hour: 23, minute: 0)
        weekly.weekday = 3
        #expect(BedtimeNotice.allIdentifiers.contains(weekly.requestIdentifier))
        // Every plan names all eight between what it adds and what it removes.
        let plan = BedtimeSchedule.plan(settings: AmikaSettings(), device: .phone(paired: false, watchAppInstalled: false), memory: BedtimeMemory(), now: at(2026, 12, 2, 15, 0), calendar: ny)
        #expect(Set(plan.remove + plan.requests.map(\.requestIdentifier)) == Set(BedtimeNotice.allIdentifiers))
    }

    /// review-67: the iPhone's wind-down asks the proactive gate.
    @Test func theBedtimeWindDownGoesThroughTheGate() throws {
        let now = at(2026, 12, 2, 15, 0)
        func plan(_ hold: ProactiveHold?, _ memory: BedtimeMemory = BedtimeMemory()) -> BedtimePlan {
            BedtimeSchedule.plan(settings: AmikaSettings(), device: .phone(paired: false, watchAppInstalled: false), memory: memory, now: now, calendar: ny) { item in
                #expect(item.kind == .bedtime && item.at == at(2026, 12, 2, 23, 0))
                return ProactiveVerdict(decision: hold.map { .skip($0) } ?? .pass(at: item.at, interruption: .active, voice: false), replaces: [])
            }
        }
        #expect(plan(nil).requests == [BedtimeNotice(hour: 23, minute: 0)])
        // a care episode: none at all, and the pending one goes; a later plan brings it back
        let care = plan(.careEpisode, plan(nil).memory)
        #expect(care.requests.isEmpty && care.remove == BedtimeNotice.allIdentifiers)
        #expect(plan(nil, care.memory).requests.count == 1)
        // a snooze: tonight (a Wednesday, weekday 4) is left out
        let snoozed = plan(.snoozed)
        #expect(snoozed.requests.count == 6 && !snoozed.requests.contains { $0.weekday == 4 })
        func read(_ path: String) throws -> String { try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8) }
        let phone = try read("AmikaPhone/Interaction/HeartRelay.swift")
        #expect(phone.contains("gate: { PhoneProactive.judge($0, settings: settings) }") && phone.contains("PhoneProactive.mark(content, .bedtime)"))
        #expect(try read("AmikaPhone/Services/PhoneHands.swift").contains("BedtimePhone.plan()"))
    }

    /// The Watch books one night, and only the one the iPhone's gate passed: no word, no wind-down.
    @Test func theWatchsWindDownNeedsTheGatesWord() throws {
        let now = at(2026, 12, 2, 15, 0), eleven = at(2026, 12, 2, 23, 0)
        func word(_ hold: ProactiveHold? = nil, focus: FocusVoice = .all, settings s: AmikaSettings = AmikaSettings(),
                  at made: Date? = nil, flagged: Date? = nil) -> WindDownWord {
            WindDownWord.make(settings: s, now: made ?? now, calendar: ny, focus: focus, flagged: flagged) { item in
                ProactiveVerdict(decision: hold.map { .skip($0) } ?? .pass(at: item.at, interruption: .active, voice: false), replaces: [])
            }
        }
        func plan(_ word: WindDownWord?, _ when: Date? = nil, memory: BedtimeMemory = BedtimeMemory(), start: Int = 23, careAt: Date? = nil) -> BedtimePlan {
            var s = AmikaSettings()
            s.quietHours.start = ClockTime(hour: start, minute: 0)
            return BedtimeSchedule.plan(settings: s, device: .watch, memory: memory, now: when ?? now, calendar: ny, word: word, careAt: careAt)
        }
        let passed = plan(word())
        #expect(passed.requests.map(\.once) == [eleven] && passed.requests.first?.requestIdentifier == BedtimeNotice.identifier)
        // nothing known, a care episode, a snooze, a Focus: quiet, and what was pending goes
        for quiet in [nil, word(.careEpisode), word(.snoozed), word(focus: .remindersOnly), word(focus: .nothing)] {
            let p = plan(quiet, memory: passed.memory)
            #expect(p.requests.isEmpty && p.remove == BedtimeNotice.allIdentifiers)
        }
        // a word is for its own night and hour only
        #expect(plan(word(), at(2026, 12, 3, 15, 0)).requests.isEmpty)
        #expect(plan(word(), start: 22).requests.isEmpty)
        // a crisis card on the Watch: quiet until a later word that knows of it, or a day later
        let card = at(2026, 12, 2, 14, 0)
        #expect(plan(word(), careAt: card).requests.isEmpty)  // the iPhone never heard of it
        #expect(plan(word(flagged: at(2026, 11, 20, 9, 0)), careAt: card).requests.isEmpty)  // it knows of an older one only
        #expect(plan(word(at: at(2026, 12, 2, 13, 0), flagged: card), careAt: card).requests.isEmpty)  // said before the card
        #expect(plan(word(flagged: card - 60), careAt: card).requests.count == 1)  // it knows, and its gate passed
        #expect(plan(word(.careEpisode, flagged: card - 60), careAt: card).requests.isEmpty)
        #expect(plan(word(), careAt: at(2026, 12, 1, 23, 1)).requests.isEmpty && plan(word(), careAt: at(2026, 12, 1, 23, 0)).requests.count == 1)
        // quiet hours moved later after it rang: no second one the same evening
        var ten = AmikaSettings()
        ten.quietHours.start = ClockTime(hour: 22, minute: 0)
        let early = plan(word(settings: ten), start: 22)
        #expect(plan(WindDownWord(at: at(2026, 12, 2, 22, 30), ring: eleven), at(2026, 12, 2, 22, 30), memory: early.memory).requests.isEmpty)
        // over the wire and back; the newer one counts, and a word to stay quiet always does
        let go = word(flagged: card), stop = word(.careEpisode)
        #expect(WindDownWord(dictionary: go.dictionary()) == go && go.flagged == card && WindDownWord(dictionary: stop.dictionary()) == stop && stop.ring == nil)
        #expect(WindDownWord(dictionary: ["type": "settings", "timestamp": 1.0]) == nil)
        let old = WindDownWord(at: go.at - 60, ring: go.ring), oldStop = WindDownWord(at: go.at - 60, ring: nil)
        #expect(old.kept(over: stop) == stop && go.kept(over: oldStop) == go && oldStop.kept(over: go) == oldStop && go.kept(over: nil) == go)
    }

    @Test func bothAppsKeepTheWatchsWindDownToTheWord() throws {
        func read(_ path: String) throws -> String { try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8) }
        let watch = try read("AmikaWatch/Services/MomentsWatch.swift")
        #expect(watch.contains("word: windDownWord()") && watch.contains("word.kept(over: windDownWord())") && watch.contains("repeats: notice.once == nil"))
        #expect(try read("AmikaWatch/Services/WatchConnectivityManager.swift").contains("MomentsWatch.shared.heard(word)"))
        // every card on the Watch goes up through its one store: a reply's, a late flag's, an idea's, an errand's
        #expect(try read("AmikaWatch/Interaction/WristCardStore.swift").contains("if case .flagged = moment { MomentsWatch.shared.careShown() }"))
        #expect(try read("AmikaWatch/Interaction/QuickIdea.swift").contains("WristCardStore.shared.after(.flagged(notice))"))
        for line in ["if let lastCare { cardMoment(.flagged(lastCare)) }", "if let lateCare { cardMoment(.flagged(lateCare)) }", "WristCardStore.shared.after(moment)"] {
            #expect(try read("AmikaWatch/ViewModels/WatchViewModel.swift").contains(line), "\(line)")
        }
        #expect(try read("AmikaPhone/Interaction/HeartRelay.swift").components(separatedBy: "if paired, installed { tellWatch(").count == 3)
        #expect(try read("AmikaPhone/Interaction/HeartRelay.swift").contains("flagged: SpeaksFirstPhone.book.ledger.lastFlaggedAt,"))
        for file in ["PhoneProactive", "PhoneTomorrow", "PhoneHands"] { #expect(try read("AmikaPhone/Services/\(file).swift").contains("BedtimePhone.plan()"), "\(file)") }
    }

    /// Review NB4: quiet hours moved later after tonight's notice fired: no second wind-down the same evening.
    @Test func movingQuietHoursLaterDoesNotBringASecondWindDownTonight() {
        func settings(_ hour: Int, _ minute: Int = 0) -> AmikaSettings {
            var s = AmikaSettings()
            s.quietHours.start = ClockTime(hour: hour, minute: minute)
            return s
        }
        func plan(_ s: AmikaSettings, _ memory: BedtimeMemory, _ now: Date) -> BedtimePlan {
            BedtimeSchedule.plan(settings: s, device: .phone(paired: false, watchAppInstalled: false), memory: memory, now: now, calendar: ny)
        }
        // Wednesday 2 December 2026. Planned at 15:00 for 22:00.
        let first = plan(settings(22), BedtimeMemory(), at(2026, 12, 2, 15, 0))
        #expect(first.requests == [BedtimeNotice(hour: 22, minute: 0)] && first.memory.shown == nil)
        // 22:30: it fired at 22:00; quiet hours now start at 23:00. Tonight (a Wednesday, weekday 4) is left out.
        let moved = plan(settings(23), first.memory, at(2026, 12, 2, 22, 30))
        #expect(moved.memory.shown == at(2026, 12, 2, 22, 0))
        #expect(moved.memory.skipped == at(2026, 12, 2, 23, 0))
        #expect(moved.requests.count == 6 && moved.requests.allSatisfy { $0.hour == 23 && $0.weekday != nil && $0.weekday != 4 })
        #expect(moved.remove.contains(BedtimeNotice.identifier) && moved.remove.contains(BedtimeNotice.identifier + "-w4"))
        // Asked again before 23:00 (a wrist raise): the same plan, nothing new remembered.
        let again = plan(settings(23), moved.memory, at(2026, 12, 2, 22, 45))
        #expect(again.requests == moved.requests && again.memory == moved.memory)
        // After 23:00 the same night: the left-out time did not fire; the nightly request is back, first tomorrow.
        let late = plan(settings(23), moved.memory, at(2026, 12, 2, 23, 10))
        #expect(late.requests == [BedtimeNotice(hour: 23, minute: 0)])
        #expect(late.memory.shown == at(2026, 12, 2, 22, 0) && late.memory.skipped == nil)
        // No re-plan until Thursday 23:30: Thursday's weekly request fired, and that is remembered.
        let thursday = plan(settings(23), moved.memory, at(2026, 12, 3, 23, 30))
        #expect(thursday.memory.shown == at(2026, 12, 3, 23, 0) && thursday.requests.count == 1)
        // Moved earlier, or later before it fired: one wind-down tonight, nothing left out.
        let earlier = plan(settings(21), first.memory, at(2026, 12, 2, 20, 0))
        #expect(earlier.requests == [BedtimeNotice(hour: 21, minute: 0)] && earlier.memory.shown == nil)
        // A time set after it had passed today did not fire today.
        let setLate = plan(settings(22), BedtimeMemory(), at(2026, 12, 2, 22, 30))
        let then = plan(settings(23), setLate.memory, at(2026, 12, 2, 22, 40))
        #expect(then.memory.shown == nil && then.requests == [BedtimeNotice(hour: 23, minute: 0)])
        // Past midnight is the same evening: 23:30 fired, moved to 00:15.
        let night = plan(settings(23, 30), BedtimeMemory(), at(2026, 12, 2, 15, 0))
        let past = plan(settings(0, 15), night.memory, at(2026, 12, 2, 23, 45))
        #expect(past.memory.skipped == at(2026, 12, 3, 0, 15) && past.requests.count == 6)
        #expect(past.requests.allSatisfy { $0.weekday != 5 })  // Thursday is left out
        // The next evening is not: an unchanged plan stays nightly, night after night.
        let nextDay = plan(settings(22), first.memory, at(2026, 12, 3, 9, 0))
        #expect(nextDay.requests == [BedtimeNotice(hour: 22, minute: 0)] && nextDay.memory.shown == at(2026, 12, 2, 22, 0))
        // Switched off: everything is removed; what fired stays remembered, so off-and-on does not bring a second.
        var off = settings(23)
        off.momentBedtime = false
        let none = plan(off, first.memory, at(2026, 12, 2, 22, 30))
        #expect(none.requests.isEmpty && none.remove == BedtimeNotice.allIdentifiers && none.memory.shown == at(2026, 12, 2, 22, 0))
        #expect(plan(settings(23), none.memory, at(2026, 12, 2, 22, 35)).requests.count == 6)
        // Both apps plan through this and keep the memory.
        for path in ["AmikaWatch/Services/MomentsWatch.swift", "AmikaPhone/Interaction/HeartRelay.swift"] {
            let source = (try? String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)) ?? ""
            #expect(source.contains("BedtimeSchedule.plan(settings:") && source.contains("parts.weekday = notice.weekday"))
            #expect(source.contains("\"amika.moments.bedtime\""))
        }
    }

    /// Review r7. B-N2: Forget moments re-plans with the memory it kept, so tonight's notice is still known; Delete
    /// All starts from an empty one. B-N3: the Watch's Delete All resets its settings in memory before it plans.
    /// B-N4: the iPhone re-plans when the app comes to the front.
    @Test func aWipeAndTonightsWindDown() throws {
        var ten = AmikaSettings()
        ten.quietHours.start = ClockTime(hour: 22, minute: 0)
        var eleven = AmikaSettings()
        eleven.quietHours.start = ClockTime(hour: 23, minute: 0)
        let planned = BedtimeSchedule.plan(settings: ten, device: .phone(paired: false, watchAppInstalled: false), memory: BedtimeMemory(), now: at(2026, 12, 2, 15, 0), calendar: ny)
        // 22:10, Forget moments (memory kept), then quiet hours moved to 23:00: tonight stays left out.
        let forgot = BedtimeSchedule.plan(settings: ten, device: .phone(paired: false, watchAppInstalled: false), memory: planned.memory, now: at(2026, 12, 2, 22, 10), calendar: ny)
        #expect(forgot.memory.shown == at(2026, 12, 2, 22, 0) && forgot.requests == [BedtimeNotice(hour: 22, minute: 0)])
        let moved = BedtimeSchedule.plan(settings: eleven, device: .phone(paired: false, watchAppInstalled: false), memory: forgot.memory, now: at(2026, 12, 2, 22, 20), calendar: ny)
        #expect(moved.requests.count == 6 && moved.memory.skipped == at(2026, 12, 2, 23, 0))
        // Had the memory been dropped, a second would come at 23:00: what Delete All (a fresh start) does.
        let fresh = BedtimeSchedule.afterDeleteAll(device: .phone(paired: false, watchAppInstalled: false), now: at(2026, 12, 2, 22, 20), calendar: ny)
        #expect(fresh.requests == [BedtimeNotice(hour: 23, minute: 0)] && fresh.memory.shown == nil)
        func read(_ path: String) throws -> String {
            try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
        }
        let moments = try read("AmikaWatch/Services/MomentsWatch.swift")
        #expect(!moments.contains("removeObject(forKey: Keys.bedtime)"))
        let watch = try read("AmikaWatch/ViewModels/WatchViewModel.swift")
        let wipe = try #require(watch.range(of: "private func wipeThisWatch()"))
        let reset = try #require(watch.range(of: "settings = AmikaSettings()", range: wipe.upperBound..<watch.endIndex))
        let plan = try #require(watch.range(of: "MomentsWatch.shared.planBedtimeAfterDeleteAll()", range: wipe.upperBound..<watch.endIndex))
        let keys = try #require(watch.range(of: "DeleteAll.keysToRemove(from: domain.keys)", range: wipe.upperBound..<watch.endIndex))
        #expect(keys.lowerBound < reset.lowerBound && reset.lowerBound < plan.lowerBound)
        let app = try read("AmikaPhone/AmikaPhoneApp.swift")
        let front = try #require(app.range(of: "if phase == .active, !ProcessInfo.processInfo.arguments.contains(\"-AmikaUITest\") {"))
        #expect(app.range(of: "BedtimePhone.plan()", range: front.upperBound..<app.endIndex) != nil)
    }

    /// At most 3 moments a day: the Bridge's 2 shared slots plus the device's bedtime. For that, a check-in the Watch
    /// showed by itself (Health Context off, or the Bridge unreachable) is the day's check-in: none is claimed from
    /// the Bridge later that day, whatever Health Context says then.
    @Test func aWatchOwnCheckInIsTheDaysCheckIn() {
        let shown = at(2026, 12, 2, 10, 0)
        var ledger = MomentLedger()
        ledger.recordWatchOwn(.stress, at: shown)
        #expect(ledger.lastShown(.stress) == shown)
        func block(_ now: Date) -> MomentBlock? {
            MomentPolicy.localBlock(.stress, MomentConditions(now: now, calendar: ny, settings: healthOn), ledger: ledger)
        }
        #expect(block(at(2026, 12, 2, 11, 0)) == .cooldown)
        #expect(block(at(2026, 12, 2, 14, 0)) == .capReached)  // past the 3 h cooldown, Health Context on: still no ask
        #expect(block(at(2026, 12, 3, 14, 0)) == nil)
        // A check-in claimed from the Bridge does not do this (the Bridge's own count decides the next).
        var claimed = MomentLedger()
        claimed.record(.stress, at: shown)
        #expect(MomentPolicy.localBlock(.stress, MomentConditions(now: at(2026, 12, 2, 14, 0), calendar: ny, settings: healthOn),
                                        ledger: claimed) == nil)
        let source = (try? String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaWatch/Services/MomentsWatch.swift"), encoding: .utf8)) ?? ""
        #expect(source.components(separatedBy: "ledger.recordWatchOwn(").count == 3)
    }
}
