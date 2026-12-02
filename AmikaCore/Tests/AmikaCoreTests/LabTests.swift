import Foundation
import Testing
@testable import AmikaCore

@Suite("Amika Lab: statistics")
struct LabStatsTests {
    @Test func noSamplesIsNothingNotZero() {
        #expect(LabStats([]) == nil)
        #expect(LabStats([.nan, .infinity]) == nil)
        #expect(LabStats.percentile([], 50) == nil)
    }

    @Test func percentilesInterpolateBetweenRanks() throws {
        let s = try #require(LabStats([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]))
        #expect(s.count == 10 && s.min == 1 && s.max == 10 && s.mean == 5.5)
        #expect(s.p50 == 5.5)
        #expect(abs(s.p95 - 9.55) < 1e-9)
        #expect(LabStats.percentile([5, 1, 3], 0) == 1 && LabStats.percentile([5, 1, 3], 100) == 5)
        #expect(LabStats.percentile([42], 95) == 42)
    }

    @Test func hundredPingsGiveTheExpectedP95() throws {
        let s = try #require(LabStats((1...100).map(Double.init)))
        #expect(abs(s.p95 - 95.05) < 1e-9 && s.p50 == 50.5 && s.max == 100)
    }

    @Test func histogramPutsEverySampleInOneBin() {
        let h = LabHistogram([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10], binCount: 5)
        #expect(h.bins.count == 5)
        #expect(h.bins.map(\.count).reduce(0, +) == 11)
        #expect(h.bins.last?.count == 3)  // 8, 9 and the maximum 10
        #expect(LabHistogram([]).bins.isEmpty)
        #expect(LabHistogram([7, 7, 7], binCount: 3).bins.map(\.count) == [3, 0, 0])
    }
}

@Suite("Amika Lab: budgets and results")
struct LabResultTests {
    @Test func everyCheckStartsNotMeasured() {
        let report = LabReport.merged([])
        #expect(report.count == LabCheck.allCases.count)
        #expect(report.allSatisfy { $0.status == .notMeasured && $0.summary == "not measured" && $0.p50Ms == nil && $0.value == nil })
    }

    @Test func timingsAreJudgedOnTheMeanAsSpec232Says() {
        let fast = LabResult.timings(.talkTotal, [2_000, 2_500, 3_400], at: 1)  // mean 2,633 < 3,000; p95 above
        #expect(fast.status == .pass && fast.budget == 3_000 && fast.budgetSource == "23.2")
        let slow = LabResult.timings(.talkTotal, [3_100, 3_200], at: 1)
        #expect(slow.status == .fail && !slow.missesBudgetByHalf)
        let awful = LabResult.timings(.lookEndToEnd, [13_000], at: 1)
        #expect(awful.status == .fail && awful.missesBudgetByHalf)  // 13 s > 8 s * 1.5
    }

    @Test func checksWithoutASpecBudgetAreInfoNeverPass() {
        let r = LabResult.timings(.wcRoundTrip, [40, 60], lost: 3, at: 1)
        #expect(r.status == .info && r.budget == nil && r.lost == 3)
        #expect(r.summary == "p50 50 ms · p95 59 ms · max 60 ms · n=2 · 3 lost")
        #expect(LabResult.timings(.wcRoundTrip, [], lost: 0, at: 1).status == .notMeasured)  // never run
    }

    // Review non-blocking 1: every try made and none came back is a failure, not "not measured".
    @Test func everyTryLostIsAFailureNotNotMeasured() {
        let look = LabResult.timings(.lookEndToEnd, [], lost: 5, at: 1)
        #expect(look.status == .fail && look.summary == "all 5 lost" && look.samples == 0)
        #expect(LabResult.timings(.wcRoundTrip, [], lost: 100, at: 1).status == .fail)
        #expect(LabResult.timings(.digestFetch, [], lost: 5, at: 1).status == .fail)
        // A Talk stage the Bridge did not report is still not measured.
        #expect(LabResult.timings(.talkTTS, [], lost: 10, at: 1).status == .notMeasured)
    }

    // Review finding B2: a cross-device leg can be negative within the offset's error; it is kept, signed.
    @Test func aNegativeCrossDeviceLegIsKeptNotClamped() throws {
        let watch = LabTalkWatchMarks(talkId: "t", recordEnd: 100.000, firstAudio: 101.900, playbackStart: 102.000)
        let phone = LabTalkPhoneMarks(talkId: "t", received: 100.050, bridgeSent: 100.060, bridgeReplied: 101.800, replySent: 101.850)
        let turn = LabTalkTurn(watch: watch, phone: phone, offset: 0.08)
        let watchToPhone = try #require(turn.watchToPhone)
        #expect(abs(watchToPhone + 30) < 1e-6)
        #expect(LabCheck.talkWatchToPhone.crossesClocks && LabCheck.talkPhoneToWatch.crossesClocks)
        #expect(LabCheck.allCases.filter(\.crossesClocks).count == 2)
        let leg = try #require(LabTalkTurn.results([turn], at: 1).first { $0.check == .talkWatchToPhone })
        let json = try #require(String(data: try JSONEncoder().encode(leg), encoding: .utf8))
        #expect(json.contains("\"min_ms\":-30"))  // what the Bridge now accepts for this check (test_diagnostics.py)
    }

    @Test func spec232BudgetsAreTheSpecNumbers() {
        #expect(LabCheck.talkTotal.budget?.limit == 3_000)
        #expect(LabCheck.talkBridge.budget?.limit == 2_000)
        #expect(LabCheck.digestFetch.budget?.limit == 2_000)
        #expect(LabCheck.lookEndToEnd.budget?.limit == 8_000)
        #expect(LabCheck.batteryWatch.budget?.limit == 5)
        #expect(LabCheck.batteryPhone.budget?.limit == 3)
        #expect(LabCheck.batteryWatchExtra4h.budget?.limit == 15 && LabCheck.batteryWatchExtra4h.budget?.source == "8.2")
        #expect(LabCheck.batteryPhoneExtra4h.budget?.limit == 10)
        #expect(LabCheck.batteryWatch8h.budget?.atLeast == true)
    }

    @Test func mcpReadIsAManualCountOnTheIPhone() {
        #expect(LabCheck.mcpRead.device == .phone && LabCheck.mcpRead.budget == nil && LabCheck.mcpRead.unit == .count)
        let invented = LabResult.manual(.mcpRead, passed: 2, tries: 3, at: 1)
        #expect(invented.status == .fail && invented.summary == "2 of 3")
        #expect(LabResult.manual(.mcpRead, passed: 1, tries: 1, at: 1).status == .pass)
    }

    @Test func manualChecksFailOnAnyMiss() {
        #expect(LabResult.manual(.haptics, passed: 6, tries: 6, at: 1).status == .pass)
        let missed = LabResult.manual(.haptics, passed: 5, tries: 6, at: 1)
        #expect(missed.status == .fail && missed.lost == 1 && missed.summary == "5 of 6")
        #expect(LabResult.manual(.speaker, passed: 0, tries: 0, at: 1).status == .notMeasured)
    }

    @Test func everyCheckHasATitleAnInstructionAndADevice() {
        for check in LabCheck.allCases {
            #expect(!check.title.isEmpty && !check.instruction.isEmpty)
        }
        #expect(Set(LabCheck.runOn(.phone)) == [.digestFetch, .batteryPhone, .batteryPhoneExtra4h, .mcpRead, .crisisGuard, .aliveFramePhone,
                                                        .aliveCPUPhone, .wakeFalseAnalyzer, .wakeFalseSFSpeech, .kokoroSynthesisMs])
        #expect(LabCheck.runOn(.watch).count + LabCheck.runOn(.phone).count == LabCheck.allCases.count)
    }
}

@Suite("Amika Lab: clocks and Talk timing")
struct LabTimingTests {
    @Test func offsetComesFromTheTightestPing() throws {
        // The iPhone clock runs 5 s ahead of the Watch's.
        let pings = [
            LabPingSample(sentAt: 100, phoneAt: 105.2, receivedAt: 100.4),  // 400 ms round trip
            LabPingSample(sentAt: 200, phoneAt: 205.03, receivedAt: 200.06),  // 60 ms, the best
        ]
        let clock = try #require(LabClock.phoneMinusWatch(pings))
        #expect(abs(clock.offset - 5.0) < 1e-9)
        #expect(abs(clock.uncertaintyMs - 30) < 1e-6)
        #expect(LabClock.phoneMinusWatch([]) == nil)
        let rt = LabRoundTrip.result(pings, sent: 3, at: 1)
        #expect(rt.lost == 1 && rt.samples == 2 && rt.check == .wcRoundTrip)
    }

    @Test func talkTurnSplitsIntoLegsAcrossClocks() throws {
        let offset = 5.0  // iPhone = Watch + 5 s
        let watch = LabTalkWatchMarks(talkId: "t", recordEnd: 10.0, firstAudio: 12.6, playbackStart: 12.65)
        let phone = LabTalkPhoneMarks(talkId: "t", received: 15.1, bridgeSent: 15.15, bridgeReplied: 17.35, replySent: 17.4)
        let turn = LabTalkTurn(watch: watch, phone: phone, offset: offset)
        #expect(abs(try #require(turn.watchToPhone) - 100) < 1e-6)
        #expect(abs(try #require(turn.phoneWait) - 50) < 1e-6)
        #expect(abs(try #require(turn.bridge) - 2_200) < 1e-6)
        #expect(abs(try #require(turn.phoneToWatch) - 200) < 1e-6)
        #expect(abs(try #require(turn.playbackStart) - 50) < 1e-6)
        #expect(abs(try #require(turn.total) - 2_650) < 1e-6)
    }

    @Test func serverTimingParsesTheBridgeStagesOnly() {
        // The exact form bridge/timing.py header_value writes.
        #expect(ServerTiming.parse("stt;dur=812.4, brain;dur=2301.0, tts;dur=640.2") == ["stt": 812.4, "brain": 2301, "tts": 640.2])
        #expect(ServerTiming.parse("brain;desc=\"x\";dur=\"12.5\"") == ["brain": 12.5])
        #expect(ServerTiming.parse("db;dur=5, stt;dur=-1, tts;dur=abc, brain") == [:])
        #expect(ServerTiming.parse(nil) == [:] && ServerTiming.parse("") == [:])
    }

    @Test func bridgeStagesComeFromServerTimingNotGuessed() throws {
        let watch = LabTalkWatchMarks(talkId: "t", recordEnd: 10.0, firstAudio: 12.6, playbackStart: 12.65)
        let phone = LabTalkPhoneMarks(talkId: "t", received: 15.1, bridgeSent: 15.15, bridgeReplied: 17.35, replySent: 17.4,
                                      serverTiming: ["stt": 700, "brain": 1_100])
        let turn = LabTalkTurn(watch: watch, phone: phone, offset: 5)
        #expect(turn.stt == 700 && turn.brain == 1_100 && turn.tts == nil)  // no tts in the header: not measured
        let results = LabTalkTurn.results([turn], at: 1)
        let tts = try #require(results.first { $0.check == .talkTTS })
        #expect(tts.status == .notMeasured && tts.lost == 1)
        let stt = try #require(results.first { $0.check == .talkSTT })
        #expect(stt.status == .info && stt.p50Ms == 700)  // no spec budget for a single stage
    }

    @Test func missingMarksLeaveLegsEmptyNeverGuessed() {
        let watch = LabTalkWatchMarks(talkId: "t", recordEnd: 10, firstAudio: nil, playbackStart: 13)
        let noPhone = LabTalkTurn(watch: watch, phone: nil, offset: 5)
        #expect(noPhone.bridge == nil && noPhone.watchToPhone == nil && noPhone.playbackStart == nil)
        #expect(noPhone.total == 3_000)
        let phone = LabTalkPhoneMarks(talkId: "t", received: 1, bridgeSent: 1, bridgeReplied: 2, replySent: 2)
        let noOffset = LabTalkTurn(watch: watch, phone: phone, offset: nil)
        #expect(noOffset.bridge == 1_000 && noOffset.watchToPhone == nil && noOffset.phoneToWatch == nil)
    }

    @Test func turnsBecomeOneResultPerLeg() {
        let watch = LabTalkWatchMarks(talkId: "t", recordEnd: 0, firstAudio: 2, playbackStart: 2.1)
        let turns = [LabTalkTurn(watch: watch, phone: nil, offset: nil), LabTalkTurn(watch: watch, phone: nil, offset: nil)]
        let results = LabTalkTurn.results(turns, at: 9)
        #expect(results.map(\.check) == [.talkWatchToPhone, .talkPhoneWait, .talkBridge, .talkSTT, .talkBrain, .talkTTS,
                                            .talkPhoneToWatch, .talkPlaybackStart, .talkTotal])
        #expect(results[0].status == .notMeasured && results[0].lost == 2)
        #expect(results[8].status == .pass && results[8].samples == 2)
        #expect(results.allSatisfy { $0.device == .watch })
    }
}

@Suite("Amika Lab: audio, haptics, wake word")
struct LabAudioTests {
    @Test func levelsOfSilenceAndATone() throws {
        let silence = Data(count: 4_800)
        #expect(LabAudioLevel.peakDBFS(silence) == -120 && LabAudioLevel.rmsDBFS(silence) == -120)
        #expect(LabAudioLevel.peakDBFS(Data()) == nil)
        let tone = LabAudioLevel.tone(volume: 0.5)
        #expect(tone.count == 24_000 * 6 / 10 * 2)
        let peak = try #require(LabAudioLevel.peakDBFS(tone))
        #expect(abs(peak - (-6.02)) < 0.1)  // half of full scale
        let rms = try #require(LabAudioLevel.rmsDBFS(tone))
        #expect(rms < peak && rms > peak - 3.5)  // sine RMS is 3 dB under its peak (fades cost a little)
        #expect(LabAudioLevel.result(tone, at: 1).status == .pass)
        #expect(LabAudioLevel.result(silence, at: 1).status == .fail)
        #expect(LabAudioLevel.result(Data(), at: 1).status == .notMeasured)
    }

    @Test func everyHapticOfSpec192IsPlayed() {
        #expect(LabHaptics.patterns.count == 6)
        #expect(Set(LabHaptics.patterns.map(\.kind)) == [.notification, .alert, .success, .failure, .click])
    }

    // Review non-blocking 4: Pass needs 20 of 20 (docs/LAB.md); 3 of 3 is measured, not a pass.
    @Test func wakeTestPassesOnlyWithAllTwenty() {
        var short = WakeWordTally()
        for i in 0..<3 {
            let opened = short.startTry(now: Double(i) * 10)
            #expect(opened)
            short.wake(now: Double(i) * 10 + 1)
        }
        #expect(short.results(at: 99)[0].status == .info)
        var full = WakeWordTally()
        for i in 0..<WakeWordTally.tries {
            _ = full.startTry(now: Double(i) * 10)
            full.wake(now: Double(i) * 10 + 1)
        }
        #expect(full.results(at: 999)[0].status == .pass && full.testFinished)
    }

    @Test func wakeTrialsCountHitsMissesAndFalseWakes() {
        var t = WakeWordTally()
        #expect(t.results(at: 0).allSatisfy { $0.status == .notMeasured })
        let first = t.startTry(now: 0)
        let second = t.startTry(now: 1)  // one window at a time
        #expect(first && !second)
        t.wake(now: 2)  // hit
        let third = t.startTry(now: 10)
        #expect(third)
        t.tick(now: 14)
        t.tick(now: 15.5)  // window passed: miss
        t.wake(now: 30)  // outside any window: a wake, not a hit
        t.markFalseWake()
        #expect(t.hits == 1 && t.misses == 1 && t.wakes == 2 && t.falseWakes == 1 && t.trial == 2)
        let results = t.results(at: 40)
        #expect(results[0].summary == "1 of 2" && results[0].status == .fail)
        #expect(results[1].summary == "1 false wakes" && results[1].status == .info)
    }

    @Test func wakeTestStopsAfterTwenty() {
        var t = WakeWordTally()
        for i in 0..<WakeWordTally.tries {
            let started = t.startTry(now: Double(i * 10))
            #expect(started)
            t.wake(now: Double(i * 10) + 1)
        }
        let extra = t.startTry(now: 1_000)
        #expect(!extra && t.testFinished)
        #expect(t.results(at: 1).first?.status == .pass)
    }
}

@Suite("Amika Lab: battery")
struct LabBatteryTests {
    func run(_ kind: BatteryRunKind, device: LabDevice = .watch, perHour: Double, hours: Double, start: Double = 1.0) -> BatteryRun {
        var r = BatteryRun(device: device, kind: kind, label: kind.rawValue, hours: hours, startedAt: 0)
        for i in 0...Int(hours * 6) {
            let t = Double(i) * 600
            r.add(BatterySample(at: t, level: start - perHour / 100 * t / 3_600))
        }
        return r
    }

    @Test func drainIsTheSlopeInPercentPerHour() throws {
        let r = run(.amikaIdle, perHour: 4, hours: 2)
        #expect(abs(try #require(r.drainPerHour) - 4) < 1e-6)
        #expect(r.result(at: 1).status == .pass)
        #expect(run(.amikaIdle, perHour: 6, hours: 1).result(at: 1).status == .fail)  // 23.2: < 5% per hour
        #expect(run(.amikaIdle, device: .phone, perHour: 2.5, hours: 1).result(at: 1).check == .batteryPhone)
    }

    @Test func tooFewSamplesOrAChargeIsNotMeasured() {
        var r = BatteryRun(device: .watch, kind: .amikaIdle, label: "x", hours: 4, startedAt: 0)
        #expect(r.drainPerHour == nil && r.result(at: 1).status == .notMeasured)
        r.add(BatterySample(at: 0, level: 0.9))
        r.add(BatterySample(at: 600, level: 0.89))
        #expect(r.drainPerHour == nil)  // under 30 minutes of span
        r.add(BatterySample(at: 2_400, level: 0.95))  // went up: on the charger
        #expect(r.chargedDuringRun && r.drainPerHour == nil)
        var c = run(.baseline, perHour: 1, hours: 1)
        c.add(BatterySample(at: 9_999, level: 0.1, charging: true))
        #expect(c.drainPerHour == nil)
    }

    @Test func samplesAreDueEveryTenMinutesUntilTheRunEnds() {
        var r = BatteryRun(device: .watch, kind: .custom, label: "Always Listening on", hours: 1, startedAt: 0)
        #expect(r.sampleDue(now: 0))
        r.add(BatterySample(at: 0, level: 1))
        #expect(!r.sampleDue(now: 599) && r.sampleDue(now: 600))
        #expect(!r.sampleDue(now: 3_600) && r.isFinished(now: 3_600))
    }

    @Test func customAndBaselineRunsAreInfoNotJudged() {
        let r = run(.custom, perHour: 9, hours: 1)
        let result = r.result(at: 1)
        #expect(result.status == .info && result.budget == nil && result.label == "custom")
    }

    @Test func extraDrainOverFourHoursAgainstABaseline() throws {
        let base = run(.baseline, perHour: 1, hours: 4)
        let amika = run(.amikaIdle, perHour: 4, hours: 4)
        let extra = BatteryRun.extraOver4h(run: amika, baseline: base, at: 1)
        #expect(abs(try #require(extra.value) - 12) < 1e-6 && extra.status == .pass && extra.check == .batteryWatchExtra4h)
        let heavy = BatteryRun.extraOver4h(run: run(.custom, perHour: 5.5, hours: 4), baseline: base, at: 1)
        #expect(heavy.status == .fail)  // 18% > 15%
        let phone = BatteryRun.extraOver4h(run: run(.amikaIdle, device: .phone, perHour: 3, hours: 4),
                                           baseline: run(.baseline, device: .phone, perHour: 1, hours: 4), at: 1)
        #expect(phone.check == .batteryPhoneExtra4h && phone.status == .pass)
        // Mixed devices or a non-baseline reference: no number.
        #expect(BatteryRun.extraOver4h(run: amika, baseline: run(.baseline, device: .phone, perHour: 1, hours: 4), at: 1).status == .notMeasured)
        #expect(BatteryRun.extraOver4h(run: amika, baseline: amika, at: 1).status == .notMeasured)
    }

    // Review finding B3: spec 23.3 is "Run Amika for 8h with hourly ON, no Talk": only an Amika idle run is judged.
    @Test func eightHourRuleJudgesOnlyAmikaIdleRuns() {
        #expect(run(.baseline, perHour: 2, hours: 8.5).eightHourResult(at: 1).status == .notMeasured)
        #expect(run(.custom, perHour: 2, hours: 8.5).eightHourResult(at: 1).status == .notMeasured)
        #expect(run(.amikaIdle, perHour: 2, hours: 8.5).eightHourResult(at: 1).status == .pass)
    }

    // Re-review B2: the app's own loop (one step a second, samples 600 s apart) must cover 8 hours. Without a final
    // sample at the end the last one landed at 7 h 50 min and "Watch after 8 h" stayed not measured.
    @Test func anEightHourRunSampledByTheAppLoopCoversEightHours() {
        var run = BatteryRun(device: .watch, kind: .amikaIdle, label: "8 h", hours: 8, startedAt: 0)
        var finishedAt: TimeInterval?
        for t in stride(from: 0.0, through: 9 * 3_600, by: 1) {
            let level = 1 - 0.05 * t / 3_600
            if run.step(now: t, reading: { (level, false) }) == .finished { finishedAt = t; break }
        }
        #expect(finishedAt.map { abs($0 - 28_800) < 0.5 } == true, "finished at \(String(describing: finishedAt?.bitPattern))")
        #expect(run.coveredHours >= 8)
        #expect(run.samples.count == 49)
        let result = run.eightHourResult(at: 1)
        #expect(result.status == .pass)
        #expect(abs((result.value ?? 0) - 60) < 0.01)
        // A further step after the end adds nothing.
        #expect(run.step(now: 8 * 3_600 + 5, reading: { (0.1, false) }) == .finished)
        #expect(run.samples.count == 49)
    }

    @Test func aRunWithNoReadingAtTheEndStillFinishes() {
        var run = BatteryRun(device: .watch, kind: .amikaIdle, label: "x", hours: 1, startedAt: 0)
        #expect(run.step(now: 0, reading: { (1, false) }) == .sampled)
        #expect(run.step(now: 300, reading: { (1, false) }) == .waiting)
        #expect(run.step(now: 3_600, reading: { nil }) == .finished)
        #expect(run.samples.count == 1)
    }

    // Re-review non-blocking: the Bridge caps labels in code points, so the cut counts scalars, on whole characters.
    @Test func theLabelCutCountsScalarsAndAppliesToSavedRuns() throws {
        let marks = "e" + String(repeating: "\u{301}", count: 600)
        #expect(BatteryRun(device: .watch, kind: .custom, label: marks, hours: 1, startedAt: 0).label == "")
        let family = String(repeating: "\u{1F469}\u{1F3FD}\u{200D}\u{1F4BB}", count: 30)
        let cut = BatteryRun(device: .watch, kind: .custom, label: family, hours: 1, startedAt: 0).label
        #expect(cut.unicodeScalars.count <= BatteryRun.labelMax && cut.count == 15)
        var saved = BatteryRun(device: .watch, kind: .custom, label: "x", hours: 1, startedAt: 0)
        saved.label = String(repeating: "a", count: 200)
        let decoded = try JSONDecoder().decode(BatteryRun.self, from: JSONEncoder().encode(saved))
        #expect(decoded.label.count == 60)
    }

    // Review non-blocking 2: starting below 95% the level at 8 h says nothing about the 23.3 rule.
    @Test func eightHourRuleNeedsAFullStart() {
        #expect(run(.amikaIdle, perHour: 5, hours: 8, start: 0.6).eightHourResult(at: 1).status == .notMeasured)
        #expect(run(.amikaIdle, perHour: 5, hours: 8, start: 0.96).eightHourResult(at: 1).status == .pass)
    }

    // Review non-blocking 3: the battery lines do not depend on the order the runs were made in.
    @Test func batteryLinesAreTheSameWhateverTheRunOrder() throws {
        let base = run(.baseline, perHour: 1, hours: 8.5)
        let amika = run(.amikaIdle, perHour: 4, hours: 4)
        let first = BatteryRun.results([amika, base], device: .watch, at: 1)
        let second = BatteryRun.results([base, amika], device: .watch, at: 1)
        #expect(first == second)
        let drain = try #require(first.first { $0.check == .batteryWatch })
        let drainValue = try #require(drain.value)
        #expect(drain.status == .pass && abs(drainValue - 4) < 1e-6)  // the Amika run, not the baseline
        let extra = try #require(first.first { $0.check == .batteryWatchExtra4h })
        let extraValue = try #require(extra.value)
        #expect(abs(extraValue - 12) < 1e-6)
        #expect(first.first { $0.check == .batteryWatch8h }?.status == .notMeasured)  // the 8 h run was the baseline
        let onlyBase = BatteryRun.results([base], device: .watch, at: 1)
        #expect(onlyBase[0].status == .info && onlyBase[1].status == .notMeasured)
        let phone = BatteryRun.results([amika], device: .phone, at: 1)
        #expect(phone.map(\.check) == [.batteryPhone, .batteryPhoneExtra4h] && phone.allSatisfy { $0.status == .notMeasured })
    }

    // Review non-blocking 6: the Bridge refuses labels over 500 characters; the run keeps the 60 it stores.
    @Test func aLongLabelIsCutToSixty() {
        let r = BatteryRun(device: .phone, kind: .custom, label: String(repeating: "x", count: 501), hours: 1, startedAt: 0)
        #expect(r.label.count == BatteryRun.labelMax && BatteryRun.labelMax == 60)
    }

    @Test func eightHourRuleOfSpec233() {
        #expect(run(.amikaIdle, perHour: 5, hours: 8).eightHourResult(at: 1).status == .pass)  // 60% left
        #expect(run(.amikaIdle, perHour: 11, hours: 8).eightHourResult(at: 1).status == .fail)  // 12% left
        #expect(run(.amikaIdle, perHour: 5, hours: 7).eightHourResult(at: 1).status == .notMeasured)
    }
}

@Suite("Amika Lab: report and wire")
struct LabReportTests {
    static let report = LabReport(
        runId: "run-1", createdAt: "2026-12-02T10:00:00-05:00", appVersion: "0.1.0", phoneOS: "iOS 26.5", watchOS: "watchOS 26.5",
        results: LabReport.merged([
            LabResult.timings(.wcRoundTrip, [40, 50, 60], at: 5),
            LabResult.timings(.lookEndToEnd, [13_000], at: 5),
            LabResult.number(.batteryWatch, 4, samples: 13, label: "Always | Listening", at: 5),
        ]))

    @Test func markdownListsEveryCheckAndKnownIssues() {
        let md = Self.report.markdown()
        for check in LabCheck.allCases { #expect(md.contains("| \(check.title)")) }
        #expect(md.contains("not measured"))
        #expect(md.contains("## Known issues") && md.contains("- Look end to end"))
        #expect(md.contains("Always / Listening"))  // a | in a label cannot break the table
        #expect(Self.report.headline == "3 of \(LabCheck.allCases.count) measured · 1 pass · 1 fail")
    }

    @Test func mergeKeepsTheNewestMeasuredResult() {
        let old = LabResult.timings(.digestFetch, [3_000], at: 1)
        let new = LabResult.timings(.digestFetch, [900], at: 2)
        let blank = LabResult.notMeasured(.digestFetch)
        #expect(LabReport.merged([new, old, blank]).first { $0.check == .digestFetch }?.status == .pass)
    }

    @Test func jsonIsSnakeCaseAndRoundTrips() throws {
        let data = try Self.report.json()
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == ["run_id", "created_at", "app_version", "phone_os", "watch_os", "results"])
        let first = try #require((object["results"] as? [[String: Any]])?.first)
        #expect(first["check"] as? String == "speaker" && first["status"] as? String == "not_measured")
        #expect(try JSONDecoder().decode(LabReport.self, from: data) == Self.report)
    }

    @Test func decodesTheBridgesDiagnosticsFixtures() throws {
        let stored = try JSONDecoder().decode(DiagnosticsStored.self, from: try fixture("diagnostics_post_response.json"))
        #expect(stored.ok && stored.runId == "lab-run-1" && stored.stored == 3)
        let list = try JSONDecoder().decode(DiagnosticsList.self, from: try fixture("diagnostics_list.json"))
        let run = try #require(list.runs.first)
        #expect(run.runId == "lab-run-1" && run.results.count == 3)
        #expect(run.results.map(\.check) == [.wcRoundTrip, .batteryWatch, .speaker])
        #expect(run.results[1].label == "Always Listening on" && run.results[1].unit == .pctPerHour)
        // What the iPhone sends is what the Bridge accepts (same file the Bridge validates).
        let request = try JSONDecoder().decode(LabReport.self, from: try fixture("diagnostics_request.json"))
        #expect(request.runId == "lab-run-1" && request.results[0].p95Ms != nil)
    }

    @Test func labWireRoundTripsAndStaysOutOfWCMessage() throws {
        let marks = LabTalkPhoneMarks(talkId: "t", received: 1, bridgeSent: 2, bridgeReplied: 3, replySent: 4)
        let timed = LabTalkPhoneMarks(talkId: "u", received: 1, bridgeSent: 2, bridgeReplied: 3, replySent: 4,
                                      serverTiming: ["stt": 300.5, "brain": 450, "tts": 120])
        let all: [LabWire] = [.ping(id: "p", seq: 3, sentAt: 1.5), .pong(id: "p", seq: 3, sentAt: 1.5, phoneAt: 9.25),
                              .armTalk(id: "a", on: true), .talkMarks(marks), .talkMarks(timed), .result(id: "r", json: Data("{}".utf8)),
                              .result(id: "w", json: Data("{}".utf8), watchOS: "watchOS 26.1")]
        for wire in all {
            let d = wire.dictionary(now: 7)
            #expect(LabWire(dictionary: d) == wire)
            #expect(d["protocol_version"] as? Int == wcProtocolVersion && d["timestamp"] as? Double == 7)
            #expect(WCMessage(dictionary: d) == .unknown(type: wire.type))  // the old decoder ignores it, never crashes
        }
        #expect(LabWire(dictionary: WCMessage.talkTimeout(id: "x", timestamp: 1).dictionary()) == nil)
        #expect(LabWire(dictionary: ["type": "lab_ping", "id": "p"]) == nil)
    }
}
