import Foundation
import Testing
@testable import AmikaCore

/// Runs a planner over `seconds` at `fps`, from `start` (the caller's clock; never the real date, R-024), and returns
/// each beat as it starts, with its time.
private func plan(seed: UInt64 = 7, seconds: Double, fps: Double = 30, start: Double = 1_000, mood: BuddyMood = .neutral,
                  hour: Double? = 14, idle: BuddyIdle = .full) -> [(beat: BuddyBeat, at: Double)] {
    var planner = BuddyBeatPlanner(seed: seed)
    var starts: [(BuddyBeat, Double)] = []
    let n = Int64(seconds * fps)
    for i in 0..<n {
        let t = start + Double(i) / fps
        if let now = planner.beat(at: t, mood: mood, hour: hour, idle: idle), now.progress == 0 {
            starts.append((now.beat, t))
        }
    }
    return starts
}

@Suite("Buddies: idle beats")
struct BuddyBeatsTests {
    @Test func thePoolHasTwelveToTwentyBeats() {
        #expect((12...20).contains(BuddyBeat.allCases.count))
    }

    @Test func everyBeatStartsAndEndsAtRestAndStaysSmall() {
        for beat in BuddyBeat.allCases {
            for p in [0.0, 1.0] {
                let pose = beat.pose(p)
                #expect(abs(pose.offsetX) < 1e-9 && abs(pose.offsetY) < 1e-9 && abs(pose.rotation) < 1e-9, "\(beat) at \(p)")
                #expect(abs(pose.scaleX - 1) < 1e-9 && abs(pose.scaleY - 1) < 1e-9, "\(beat) at \(p)")
                #expect(pose.picture == nil, "\(beat) at \(p)")
            }
            for i in 0...100 {
                let pose = beat.pose(Double(i) / 100)
                #expect(abs(pose.offsetX) <= 0.06 && pose.offsetY >= -0.15 && pose.offsetY <= 0.03, "\(beat)")
                #expect(abs(pose.rotation) <= 8, "\(beat)")
                #expect((0.9...1.1).contains(pose.scaleX) && (0.9...1.1).contains(pose.scaleY), "\(beat)")
            }
        }
    }

    @Test func noBeatRepeatsBeforeItsCooldownOrTwiceRunning() {
        for seed: UInt64 in [1, 2, 3, 99] {
            let starts = plan(seed: seed, seconds: 1_800)
            #expect(starts.count > 100)
            var last: [BuddyBeat: Double] = [:]
            for (i, s) in starts.enumerated() {
                if let before = last[s.beat] { #expect(s.at - before >= s.beat.cooldown, "\(s.beat) seed \(seed)") }
                if i > 0 { #expect(starts[i - 1].beat != s.beat) }
                last[s.beat] = s.at
            }
        }
    }

    @Test func manyDifferentBeatsShowInAnHour() {
        let kinds = Set(plan(seconds: 3_600).map(\.beat))
        #expect(kinds.count >= 12)
    }

    @Test func theSameSeedPlansTheSameBeats() {
        let a = plan(seed: 42, seconds: 300).map(\.beat), b = plan(seed: 42, seconds: 300).map(\.beat)
        #expect(a == b)
        #expect(a != plan(seed: 43, seconds: 300).map(\.beat))
    }

    @Test func theNightIsSleepier() {
        let day = plan(seconds: 7_200, hour: 14), night = plan(seconds: 7_200, hour: 23)
        func share(_ s: [(beat: BuddyBeat, at: Double)], _ f: (BuddyBeat) -> Bool) -> Double {
            Double(s.filter { f($0.beat) }.count) / Double(max(1, s.count))
        }
        let sleepy: (BuddyBeat) -> Bool = { [.yawn, .slowBlink, .snuggle, .stretch].contains($0) }
        #expect(share(night, sleepy) > share(day, sleepy) * 1.5)
        #expect(share(night, \.lively) < share(day, \.lively))
        #expect(BuddyBeat.yawn.weight(mood: .neutral, night: true) > BuddyBeat.yawn.weight(mood: .neutral, night: false))
    }

    @Test func listeningNeverHopsAndCareHasNoBeats() {
        #expect(plan(seconds: 1_800, mood: .listening).allSatisfy { !$0.beat.lively && $0.beat != .yawn })
        #expect(plan(seconds: 1_800, mood: .caring).isEmpty)
        for beat in BuddyBeat.allCases { #expect(beat.weight(mood: .caring, night: false) == 0) }
    }

    @Test func gentleBeatsLessOftenAndStillNever() {
        let full = plan(seconds: 3_600, idle: .full).count, gentle = plan(seconds: 3_600, fps: 12, idle: .gentle).count
        #expect(Double(gentle) < Double(full) * 0.6)
        #expect(plan(seconds: 3_600, idle: .still).isEmpty)
        #expect(BuddyIdle.gentle.framesPerSecond < BuddyIdle.full.framesPerSecond)
        #expect(BuddyIdle.still.framesPerSecond == 0)
    }

    @Test func aPauseLeavesNoBacklogAndCalmEndsABeat() {
        var planner = BuddyBeatPlanner(seed: 5)
        var t = 0.0
        var playing: BuddyBeatNow?
        while playing == nil && t < 60 {
            playing = planner.beat(at: t, mood: .neutral, hour: 14, idle: .full)
            t += 1.0 / 30
        }
        #expect(playing != nil)
        #expect(planner.beat(at: t, mood: .neutral, hour: 14, idle: .full, calm: true) == nil)
        #expect(planner.beat(at: t + 0.04, mood: .neutral, hour: 14, idle: .full) == nil)  // ended, not resumed
        // An hour away (the screen off): the next frame starts nothing at once.
        #expect(planner.beat(at: t + 3_600, mood: .neutral, hour: 14, idle: .full) == nil)
        // The clock going back (a new monotonic base) does the same.
        #expect(planner.beat(at: 1, mood: .neutral, hour: 14, idle: .full) == nil)
    }

    @Test func aBeatMovesTheFrameButNeverInCareStillOrSpeech() {
        let hop = BuddyBeatNow(beat: .hop, progress: 0.5)
        let moving = BuddyMotion.frame(at: 10, mood: .neutral, beat: hop)
        #expect(moving.bobY < BuddyMotion.frame(at: 10, mood: .neutral).bobY - 0.05)
        let tilt = BuddyMotion.frame(at: 10, mood: .neutral, beat: BuddyBeatNow(beat: .tiltLeft, progress: 0.5))
        #expect(tilt.rotation < -5)
        let bounce = BuddyBeatNow(beat: .happyBounce, progress: 0.5)
        #expect(BuddyMotion.frame(at: 10, mood: .neutral, beat: bounce).picture == .happy)
        let care = BuddyMotion.frame(at: 10, mood: .neutral, conditions: BuddyConditions(care: true), beat: bounce)
        #expect(care.picture != .happy && care.rotation == 0 && care.offsetX == 0)
        let still = BuddyMotion.frame(at: 10, mood: .neutral, conditions: BuddyConditions(reduceMotion: true), beat: hop)
        #expect(still.bobY == 0 && still.scaleY == 1)
        let talking = BuddyMotion.frame(at: 10, mood: .neutral, voice: .open(0.9), beat: bounce)
        #expect(talking.picture == .talk && talking.bobY == BuddyMotion.frame(at: 10, mood: .neutral).bobY)
        let aod = BuddyMotion.frame(at: 10, mood: .neutral, conditions: BuddyConditions(luminanceReduced: true), beat: hop)
        #expect(aod.picture == .neutral && aod.dimmed && aod.still)
    }

    @Test func stillIdleMovesOnlyHerMouth() {
        let still = BuddyConditions(idleStill: true)
        let hop = BuddyBeatNow(beat: .hop, progress: 0.5)
        for t in stride(from: 0.0, to: 20, by: 0.05) {
            let f = BuddyMotion.frame(at: t, mood: .neutral, conditions: still, beat: hop)
            #expect(f.picture == .neutral && f.bobY == 0 && f.scaleY == 1 && f.rotation == 0 && f.still)
        }
        #expect(BuddyMotion.frame(at: 3, mood: .neutral, voice: .open(0.8), conditions: still).picture == .talk)
        #expect(!BuddyMotion.frame(at: 3, mood: .neutral, voice: .open(0.1), conditions: still).still)
        // Care still wins: caring, never a playful picture.
        let care = BuddyConditions(care: true, idleStill: true)
        #expect(BuddyMotion.frame(at: 3, mood: .happy, conditions: care).mood == .caring)
    }

    @Test func aYawnOpensHerMouthAndABlinkBeatClosesHerEyes() {
        #expect(BuddyBeat.yawn.pose(0.5).picture == .talk)
        #expect(BuddyBeat.slowBlink.pose(0.5).picture == .blink)
        #expect(BuddyBeat.doubleBlink.pose(0.2).picture == .blink && BuddyBeat.doubleBlink.pose(0.65).picture == .blink)
        #expect(BuddyBeat.doubleBlink.pose(0.45).picture == nil)
    }
}

@Suite("Buddies: the idle setting")
struct BuddyIdleSettingTests {
    @Test func eachDeviceHasItsDefaultAndAChoiceIsKept() {
        #expect(BuddyIdle(stored: "", watch: false) == .full)
        #expect(BuddyIdle(stored: "", watch: true) == .gentle)
        #expect(BuddyIdle(stored: "still", watch: false) == .still)
        #expect(BuddyIdle(stored: "full", watch: true) == .full)
        #expect(BuddyIdle(stored: "zoom", watch: true) == .gentle)
        #expect(BuddyIdle.allCases.map(\.title) == ["Full", "Gentle", "Still"])
    }

    @Test func itSyncsToTheWatchAndAnUnknownValueIsTheDefault() {
        var s = AmikaSettings()
        #expect(s.buddyIdle == "")
        s.buddyIdle = BuddyIdle.still.stored
        let wire = s.wcDictionary()
        #expect(wire["buddy_idle"] as? String == "still")
        #expect(AmikaSettings(wc: wire).idle(watch: true) == .still)
        #expect(AmikaSettings.watchOnlyKeys.contains("buddy_idle"))
        #expect(AmikaSettings(wc: ["buddy_idle": "zoom"]).buddyIdle == "")
        #expect(AmikaSettings(wc: [:]).idle(watch: true) == .gentle)
    }
}

@Suite("Buddies: clips, later")
struct BuddyClipsTests {
    static let json = """
    {"clips": [
      {"name": "happy", "own_head": true, "canvas": {"width": 512, "height": 512}, "fade_in": 2, "fade_out": 2,
       "frames": [{"file": "seal_happy_00.webp", "hold": 2}, {"file": "seal_happy_01.webp", "hold": 3},
                  {"file": "seal_happy_02.webp", "hold": 2}]},
      {"name": "talk", "own_head": true, "canvas": {"width": 512, "height": 512},
       "frames": [{"file": "seal_talk_00.webp", "hold": 2}]},
      {"name": "sleepy", "canvas": {"width": 512, "height": 512}, "frames": [{"file": "seal_sleepy_00.webp", "hold": 2}]}
    ]}
    """

    @Test func aMoodsClipDecodesInAmikasClipShapeAndPlaysLikeHers() throws {
        let clips = try #require(BuddyClips.decode(Data(Self.json.utf8)))
        let happy = try #require(clips.clip(for: .happy))
        #expect(happy.length == 7.0 / 24)
        #expect(happy.play(elapsed: 0)?.frame == 0)
        #expect(happy.play(elapsed: 0)?.opacity == 0.5)  // fading in over 2 frames
        #expect(happy.play(elapsed: 2.5 / 24)?.frame == 1)
        #expect(happy.play(elapsed: 2.5 / 24)?.opacity == 1)
        #expect(happy.play(elapsed: 6.5 / 24)?.frame == 2)
        #expect(happy.play(elapsed: 7.5 / 24) == nil)
        #expect(clips.files.count == 5)
    }

    @Test func aBuddyClipDrawsItsOwnHeadAndIsAMood() throws {
        let clips = try #require(BuddyClips.decode(Data(Self.json.utf8)))
        #expect(clips.clip(for: .talk) == nil)  // talk is a frame of the still, not a mood
        #expect(clips.clip(for: .sleepy) == nil)  // no own_head: it would wait for a live head
        #expect(clips.clip(for: .neutral) == nil)
        let bad = BuddyClip(name: "happy", frames: [.init(file: "../x.webp", hold: 2)], canvas: .init(width: 1, height: 1))
        #expect(bad.problem() != nil)
        let long = BuddyClip(name: "happy", frames: [.init(file: "x.webp", hold: 9)], canvas: .init(width: 1, height: 1))
        #expect(long.problem() != nil)
        #expect(BuddyClips.maxFilesPerTarget == 512)
    }
}
