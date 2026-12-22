import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/float.md: her window over the iPhone's screen. The frame pipeline's logic: frames advance, the cadence
// holds, she pauses or slows on Low Power and heat, she is calm during care, she walks and comes back, she sleeps late
// at night. Every time and hour is made up (R-024).
@Suite("Float life")
struct FloatLifeTests {
    // MARK: cadence

    @Test func sixtyOnPowerThirtyOtherwiseCalmSlowerPausedOnCriticalHeatOrLowMemory() {
        #expect(FloatCadence.fps(FloatConditions(hour: 14)) == 30)
        #expect(FloatCadence.fps(FloatConditions(hour: 14, onPower: true)) == 60)
        #expect(FloatCadence.fps(FloatConditions(hour: 14, onPower: true, reduceMotion: true)) == 15)
        #expect(FloatCadence.fps(FloatConditions(lowPower: true, hour: 14, onPower: true)) == 5)
        #expect(FloatCadence.fps(FloatConditions(care: true, hour: 14, onPower: true)) == 15)
        #expect(FloatCadence.fps(FloatConditions(lowPower: true, hour: 14)) == 5)
        #expect(FloatCadence.fps(FloatConditions(heat: .fair, hour: 14)) == 30)
        #expect(FloatCadence.fps(FloatConditions(heat: .serious, hour: 14)) == 5)
        #expect(FloatCadence.fps(FloatConditions(heat: .critical, hour: 14)) == nil)
        #expect(FloatCadence.fps(FloatConditions(memoryLow: true, hour: 14)) == nil)
        #expect(FloatCadence.fps(FloatConditions(care: true, hour: 14)) == 15)
        #expect(FloatCadence.fps(FloatConditions(hour: 2)) == 15)
    }

    @Test func framesAdvanceOncePerSlotAndTheCadenceHolds() {
        var clock = FloatClock(start: 100)
        var times: [TimeInterval] = []
        // A driver that wakes far more often than the rate (every 10 ms for 4 s): 15 frames a second, no more.
        for i in 0..<400 {
            if let t = clock.due(at: 100 + Double(i) * 0.01, fps: 15) { times.append(t) }
        }
        #expect(times.count == 60)
        #expect(clock.drawn == 60)
        for (a, b) in zip(times, times.dropFirst()) {
            #expect(b > a)
            #expect(abs((b - a) - 1.0 / 15) < 1e-9)
        }
    }

    @Test func aLateWakeDrawsOneFrameNotABacklog() {
        var clock = FloatClock(start: 0)
        #expect(clock.due(at: 0, fps: 15) == 0)
        // Woken a whole second late: one frame, at the latest slot.
        let t = clock.due(at: 1.0, fps: 15)
        #expect(t == 1.0)
        #expect(clock.due(at: 1.0, fps: 15) == nil)
        #expect(clock.drawn == 2)
    }

    @Test func pausedDrawsNothingAndARateChangeReanchors() {
        var clock = FloatClock(start: 0)
        _ = clock.due(at: 0, fps: 15)
        for i in 1...100 { #expect(clock.due(at: Double(i) * 0.05, fps: nil) == nil) }
        #expect(clock.wait(after: 5) == 1)
        // Back at 5 fps: a frame at once, then every 0.2 s.
        #expect(clock.due(at: 6, fps: 5) == 6)
        #expect(clock.due(at: 6.1, fps: 5) == nil)
        #expect(clock.due(at: 6.2, fps: 5) == 6.2)
        #expect(abs(clock.wait(after: 6.25) - 0.15) < 1e-9)
    }

    // MARK: her walks

    @Test func sheRestsWalksAFewStepsWithinTheWindowAndComesBack() {
        var stroll = FloatStroll(seed: 7, start: 0)
        var frames: [FloatStrollFrame] = []
        for i in 0..<(120 * 15) { frames.append(stroll.frame(at: Double(i) / 15, still: false)) }
        #expect(frames.allSatisfy { abs($0.x) <= FloatStroll.reach + 1e-9 })
        #expect(frames.contains { $0.walking })
        #expect(frames.contains { !$0.walking })
        // She goes out and comes home: far from the middle at some point, back in it later.
        let far = frames.firstIndex { abs($0.x) >= FloatStroll.nearest - 1e-9 }
        #expect(far != nil)
        if let far { #expect(frames[far...].contains { abs($0.x) < 1e-9 && !$0.walking }) }
        // While walking her steps lift her and shift her weight; standing, neither.
        #expect(frames.filter(\.walking).contains { $0.lift > 1 && abs($0.weight) > 0.5 })
        #expect(frames.filter { !$0.walking }.allSatisfy { $0.lift == 0 && $0.weight == 0 })
        // She moves smoothly: no jump bigger than one frame's walk.
        for (a, b) in zip(frames, frames.dropFirst()) {
            #expect(abs(b.x - a.x) <= FloatStroll.speed / 15 + 1e-9)
        }
    }

    @Test func theSameSeedWalksTheSameWay() {
        var a = FloatStroll(seed: 42, start: 10), b = FloatStroll(seed: 42, start: 10)
        for i in 0..<900 {
            let t = 10 + Double(i) / 15
            #expect(a.frame(at: t, still: false) == b.frame(at: t, still: false))
        }
    }

    @Test func stillSheStopsWhereSheIsAndStartsNoWalk() {
        var stroll = FloatStroll(seed: 7, start: 0)
        var t = 0.0
        // Until she is mid-walk.
        while !stroll.frame(at: t, still: false).walking { t += 1.0 / 15 }
        t += 1
        let before = stroll.frame(at: t, still: false)
        #expect(before.walking)
        // Care (or asleep): from the next frame on, she stands there for minutes.
        var frames: [FloatStrollFrame] = []
        for i in 1...(300 * 5) { frames.append(stroll.frame(at: t + Double(i) / 5, still: true)) }
        #expect(frames.allSatisfy { !$0.walking && $0.lift == 0 })
        let x = frames[0].x
        #expect(abs(x - before.x) <= FloatStroll.speed / 5 + 1e-9)
        #expect(frames.allSatisfy { $0.x == x })
    }

    // MARK: calm, sleep

    @Test func careAndNightAreStillAndCareKeepsHerSoft() {
        #expect(FloatConditions(care: true, hour: 14).still)
        #expect(FloatConditions(care: true, hour: 14).alive.care)
        #expect(FloatConditions(hour: 23.5).still)
        #expect(FloatConditions(hour: 3).still)
        #expect(!FloatConditions(hour: 6).still)
        #expect(!FloatConditions(hour: 22.9).still)
        #expect(FloatConditions(lowPower: true, hour: 14).alive.lowPower)
        #expect(FloatConditions(heat: .serious, hour: 14).alive.lowPower)
        #expect(!FloatConditions(heat: .fair, hour: 14).still)
        #expect(!FloatSleep.asleep(hour: nil))
        #expect(FloatConditions(hour: 14, reduceMotion: true).still)
        #expect(FloatConditions(hour: 14, reduceMotion: true).alive.reduceMotion)
    }

    @Test func careMakesNoFidgetInHerLifeLayer() {
        // Her director in care (the life layer the window draws): breath and blinks, never a fidget or a clip.
        var director = AliveDirector(seed: 3, start: 0)
        let care = FloatConditions(care: true, hour: 14).alive
        for i in 0..<(120 * 5) {
            let f = director.frame(at: Double(i) / 5, state: .idle, conditions: care)
            #expect(f.body.fidget == nil || f.body.fidget == .lookAround)
            #expect(f.body.clip == nil)
        }
    }

    // MARK: words

    @Test func comeWithMeIsAClosedSetOfWholeSayings() {
        #expect(FloatAsk.matches("Amika, come with me"))
        #expect(FloatAsk.matches("come with me!"))
        #expect(FloatAsk.matches("  Hey Amika, come with me. "))
        #expect(!FloatAsk.matches("I wish you could come with me"))
        #expect(!FloatAsk.matches("come with me to the doctor tomorrow"))
        #expect(!FloatAsk.matches("I feel like I'm floating away"))
        #expect(!FloatAsk.matches(""))
    }
}

// docs/briefs/float.md steps 3 and 4: she waves and says a due line once, never in care or a flagged one, never a
// stale one; the frame budget slows her when drawing is slow. Every time is made up (R-024).
@Suite("Float attention")
struct FloatAttentionTests {
    static let t0 = Date(timeIntervalSinceReferenceDate: 10_000)
    static func at(_ s: Double) -> Date { t0.addingTimeInterval(s) }
    static let none: @Sendable (String) -> Bool = { _ in false }

    @Test func aDueLineIsSaidOnceWithAWaveThenTheBubbleGoes() {
        var a = FloatAttention()
        let lines = [FloatLine(id: "r1", text: "Time for your call with Sam.", at: Self.at(0))]
        #expect(a.next(lines, now: Self.at(-1), care: false, flagged: Self.none) == nil)
        #expect(a.next(lines, now: Self.at(0.5), care: false, flagged: Self.none)?.id == "r1")
        let b = a.bubble(at: Self.at(1), care: false)
        #expect(b?.text == "Time for your call with Sam.")
        #expect(b?.waving == true)
        #expect(a.bubble(at: Self.at(0.5 + FloatAttention.waveSeconds + 0.1), care: false)?.waving == false)
        #expect(a.bubble(at: Self.at(0.5 + FloatAttention.bubbleSeconds), care: false) == nil)
        // Said once: never again.
        #expect(a.next(lines, now: Self.at(20), care: false, flagged: Self.none) == nil)
    }

    @Test func oneLineAtATimeEarliestFirst() {
        var a = FloatAttention()
        let lines = [FloatLine(id: "b", text: "Second", at: Self.at(2)), FloatLine(id: "a", text: "First", at: Self.at(1))]
        #expect(a.next(lines, now: Self.at(3), care: false, flagged: Self.none)?.id == "a")
        #expect(a.next(lines, now: Self.at(4), care: false, flagged: Self.none) == nil, "the first bubble is still up")
        #expect(a.next(lines, now: Self.at(3 + FloatAttention.bubbleSeconds), care: false, flagged: Self.none)?.id == "b")
    }

    @Test func inCareNoWaveNoLineAndNotLaterEither() {
        var a = FloatAttention()
        let lines = [FloatLine(id: "r1", text: "Your reminder", at: Self.at(0))]
        #expect(a.next(lines, now: Self.at(1), care: true, flagged: Self.none) == nil)
        #expect(a.bubble(at: Self.at(1), care: true) == nil)
        #expect(a.next(lines, now: Self.at(60), care: false, flagged: Self.none) == nil, "passed over, not said late")
        // Care starting while a bubble is up takes it away at once.
        var b = FloatAttention()
        _ = b.next([FloatLine(id: "x", text: "Hello", at: Self.at(0))], now: Self.at(0), care: false, flagged: Self.none)
        #expect(b.bubble(at: Self.at(1), care: true) == nil)
        #expect(b.bubble(at: Self.at(1.5), care: false) == nil)
    }

    @Test func theCrisisScreenComesFirstAndStaleOrEmptyLinesAreNotSaid() {
        var a = FloatAttention()
        let lines = [FloatLine(id: "flag", text: "FLAGGED words", at: Self.at(0)),
                     FloatLine(id: "old", text: "An old one", at: Self.at(-FloatAttention.stale - 10)),
                     FloatLine(id: "empty", text: "   ", at: Self.at(0)),
                     FloatLine(id: "ok", text: "A fine one", at: Self.at(1))]
        let said = a.next(lines, now: Self.at(2), care: false, flagged: { $0.contains("FLAGGED") })
        #expect(said?.id == "ok")
    }

    @Test func aLongLineIsCut() {
        var a = FloatAttention()
        let long = String(repeating: "word ", count: 100)
        let said = a.next([FloatLine(id: "l", text: long, at: Self.at(0))], now: Self.at(0), care: false, flagged: Self.none)
        #expect((said?.text.count ?? 0) <= FloatAttention.textMax)
    }

    @Test func theBudgetSlowsHerWhenFramesAreSlowAndRecovers() {
        var b = FloatBudget()
        #expect(b.fps(60) == 60)
        func draw(_ seconds: Double) { for _ in 0..<FloatBudget.window { b.record(seconds) } }
        draw(0.008)
        #expect(b.fps(60) == 60)
        draw(0.012)  // too slow for 60, fine for 30
        #expect(b.fps(60) == 30)
        #expect(b.fps(30) == 30)
        draw(0.03)
        #expect(b.fps(60) == 15)
        #expect(b.fps(15) == 15)
        draw(0.2)
        #expect(b.fps(30) == 5)
        #expect(b.fps(nil) == nil)
        draw(0.004)
        #expect(b.fps(60) == 60)
    }
}

// Step 6 (review-61): the loop runs only when she can be seen, care is read from a cache, only her own lines reach the
// window and as the preview setting allows, fire times stay put, a pause is seen, "come with me" waits then says why.
@Suite("Float step 6")
struct FloatStep6Tests {
    @Test func theLoopRunsOnlyWhileFloatingOrWhileTheInlineLayerIsOnScreenInFront() {
        #expect(FloatRun.runs(switchOn: true, floating: true, inlineShown: false, appActive: false))
        #expect(FloatRun.runs(switchOn: true, floating: false, inlineShown: true, appActive: true))
        #expect(!FloatRun.runs(switchOn: true, floating: false, inlineShown: true, appActive: false))
        #expect(!FloatRun.runs(switchOn: true, floating: false, inlineShown: false, appActive: true))
        #expect(!FloatRun.runs(switchOn: false, floating: true, inlineShown: true, appActive: true))
    }

    @Test func careIsReadOncePerTenSecondsOrAfterADefaultsChange() {
        var cache = FloatCareCache()
        var reads = 0
        var stored = false
        let read: () -> Bool = { reads += 1; return stored }
        // 15 frames a second for 5 s: one read.
        for i in 0..<75 { _ = cache.care(at: 100 + Double(i) / 15, read: read) }
        #expect(reads == 1)
        stored = true
        #expect(cache.care(at: 105, read: read) == false)  // not yet seen
        cache.invalidate()
        #expect(cache.care(at: 105.1, read: read) == true)  // a write: read again now
        #expect(reads == 2)
        #expect(cache.care(at: 105.1 + FloatCareCache.fresh, read: read) == true)
        #expect(reads == 3)  // an episode can end with time alone
        // Uptime going backwards (a new boot) reads again.
        _ = cache.care(at: 1, read: read)
        #expect(reads == 4)
    }

    @Test func onlyHerRemindersAndBookedLinesAreHers() {
        let booked: Set<String> = ["recap-1"]
        #expect(FloatLineFilter.isHers(ReminderPlan.prefix + "abc", booked: booked))
        #expect(FloatLineFilter.isHers(ReminderPlan.prefix + "abc-again1", booked: booked))
        #expect(FloatLineFilter.isHers("recap-1", booked: booked))
        #expect(!FloatLineFilter.isHers("someone-else", booked: booked))
    }

    @Test func previewsOffHideHerWords() {
        #expect(FloatLineFilter.text(body: "Water the plants", title: "Amika", previews: .always) == "Water the plants")
        #expect(FloatLineFilter.text(body: "", title: "Amika", previews: .whenUnlocked) == "Amika")
        #expect(FloatLineFilter.text(body: "Water the plants", title: "Amika", previews: .never) == FloatLineFilter.hidden)
    }

    @Test func anIntervalTriggersFireTimeStaysPut() {
        var memo = FloatFireMemo()
        let first = Date(timeIntervalSinceReferenceDate: 1000)
        #expect(memo.fire(id: "a", next: first, fixed: false) == first)
        #expect(memo.fire(id: "a", next: first.addingTimeInterval(60), fixed: false) == first)
        // A calendar date is taken as it is.
        #expect(memo.fire(id: "c", next: first.addingTimeInterval(5), fixed: true) == first.addingTimeInterval(5))
        memo.keep([])
        #expect(memo.seen.isEmpty)
        #expect(memo.fire(id: "a", next: first.addingTimeInterval(60), fixed: false) == first.addingTimeInterval(60))
    }

    @Test func aPauseIsSeenOnceWhenTheRateGoes() {
        var clock = FloatClock(start: 0)
        #expect(!clock.pauses(to: nil))  // never drawing: nothing to clear
        _ = clock.due(at: 0, fps: 15)
        #expect(clock.pauses(to: nil))
        #expect(!clock.pauses(to: 5))
        _ = clock.due(at: 1, fps: nil)
        #expect(!clock.pauses(to: nil))  // already paused
    }

    @Test func comeWithMeWaitsForTheWindowThenSaysWhy() {
        #expect(FloatStartWait.outcome(possible: true, askedAt: 0, now: 1) == .start)
        #expect(FloatStartWait.outcome(possible: false, askedAt: 0, now: 1) == .wait)
        #expect(FloatStartWait.outcome(possible: false, askedAt: 0, now: FloatStartWait.seconds) == .giveUp)
    }

    /// Step 7: an old ask never opens the window, even once the window has become possible.
    @Test func anOldComeWithMeNeverOpensTheWindowLater() {
        #expect(FloatStartWait.outcome(possible: true, askedAt: 0, now: FloatStartWait.seconds) == .giveUp)
        #expect(FloatStartWait.outcome(possible: true, askedAt: 0, now: 600) == .giveUp)
        // Uptime going backwards (a new boot) is not a fresh ask either.
        #expect(FloatStartWait.outcome(possible: true, askedAt: 100, now: 1) == .giveUp)
    }
}

// Her checkup's float lines: what floating did on the person's phone, read where they can see it (Settings > About >
// Run her checkup). Every time and level here is made up (R-024).
@Suite("Float in her checkup")
struct FloatCheckupTests {
    @Test func theWindowCountsAsOpenedOnlyWithinFiveSecondsOfLeaving() {
        var r = FloatRecord(build: "51")
        r.left(floating: false, at: 100)
        r.windowOpened(at: 102)               // automatic start from inline: counts
        r.left(floating: false, at: 200)
        r.windowOpened(at: 200 + FloatRecord.openWithin + 1)  // too late to be the leave's
        r.left(floating: true, at: 300)       // already up ("come with me"): counts
        r.left(floating: false, at: 400)      // never opened
        r.windowOpened(at: 500)               // opened from the app later: no leave pending
        #expect(r.leaves == 4)
        #expect(r.opened == 2)
        #expect(r.openedShare == 0.5)
    }

    @Test func drawTimeAndBatteryAreAveragedAndShortStretchesSayNothing() {
        var r = FloatRecord(build: "51")
        #expect(r.averageDrawMs == nil)
        r.drew(ms: 10); r.drew(ms: 30); r.drew(ms: .nan)
        #expect(r.averageDrawMs == 20)
        r.floatedOnBattery(seconds: 300, from: 0.80, to: 0.79)
        #expect(r.batteryPerHour == nil, "under 10 minutes says nothing")
        r.floatedOnBattery(seconds: 900, from: 0.79, to: 0.77)
        // 3% of the battery over 20 minutes: 9% an hour.
        #expect(abs((r.batteryPerHour ?? -1) - 0.09) < 1e-9)
        r.floatedOnBattery(seconds: 60, from: 0.5, to: 0.9)  // charged meanwhile: no use counted
        #expect(r.batteryUsed <= 0.0300001)
    }

    @Test func theCheckupSaysWhatFloatingDidOrWhyNot() {
        let text = { (results: [CheckupResult]) in results.map(\.line).joined(separator: "\n") }
        let none = text(CheckupRunner.floatResults(nil))
        #expect(none.contains("float: window opened on leaving the app: - (bar >= 0.90 of 1) NOT MEASURED [not in this build]"))
        let off = text(CheckupRunner.floatResults(CheckupFloat(supported: false, record: FloatRecord(build: "51"))))
        #expect(off.contains("[no Picture in Picture on this phone]"))
        let fresh = text(CheckupRunner.floatResults(CheckupFloat(supported: true, record: FloatRecord(build: "51"))))
        #expect(fresh.contains("float: window opened on leaving the app: - (bar >= 0.90 of 1) NOT MEASURED [switch off or never left the app]"))
        #expect(fresh.contains("float: frame draw time, average: - (bar <= 17 ms) NOT MEASURED [she has not floated yet]"))
        #expect(fresh.contains("[under 10 minutes floated on battery]"))

        var r = FloatRecord(build: "51")
        for i in 0..<10 { r.left(floating: false, at: Double(i) * 100); if i > 0 { r.windowOpened(at: Double(i) * 100 + 1) } }
        for _ in 0..<15 { r.drew(ms: 12) }
        r.floatedOnBattery(seconds: 3600, from: 0.9, to: 0.84)
        let lines = CheckupRunner.floatResults(CheckupFloat(supported: true, record: r))
        #expect(text(lines).contains("float: window opened on leaving the app: 0.90 of 1 (bar >= 0.90 of 1) PASS"))
        #expect(text(lines).contains("float: frame draw time, average: 12 ms (bar <= 17 ms) PASS"))
        #expect(text(lines).contains("float: battery per hour while floating: 6.0% (bar <= 10.0%) PASS [the whole phone, not her alone]"))
        r.floatedOnBattery(seconds: 3600, from: 0.84, to: 0.60)
        let hot = CheckupRunner.floatResults(CheckupFloat(supported: true, record: r))
        #expect(hot.contains { $0.check == .floatBattery && $0.verdict == .fail })
    }

    /// The field report on build 51: the window and Home ask one source; the checkup says which look, and says so
    /// when Home's 3D model is one the window cannot draw.
    @Test func theCheckupNamesTheWindowsLookAndWhereItDiffersFromHome() {
        for model in [false, true] {
            for pack in [false, true] {
                let kept = HerLook.Kept(model3D: model, artPack: pack)
                let window = HerLook.pick(kept, on: .floatWindow), home = HerLook.pick(kept, on: .home)
                #expect((window == home) == !model, "only her 3D model may differ")
                var r = FloatRecord(build: "51")
                r.showed(window, home: home)
                let line = CheckupRunner.floatResults(CheckupFloat(supported: true, record: r)).first { $0.check == .floatLook }
                #expect(line?.verdict == (model ? .fail : .pass))
                #expect(line?.note == (model ? (pack ? .floatPackHome3D : .floatLightHome3D) : (pack ? .floatLookPack : .floatLookNone)))
            }
        }
    }

    /// A record kept by a build before the look was in it still reads.
    @Test func anOlderRecordStillDecodes() throws {
        let old = #"{"build":"51","leaves":2,"opened":1,"frames":3,"drawMs":30,"batterySeconds":0,"batteryUsed":0}"#
        let r = try JSONDecoder().decode(FloatRecord.self, from: Data(old.utf8))
        #expect(r.leaves == 2 && r.look == nil)
    }
}
