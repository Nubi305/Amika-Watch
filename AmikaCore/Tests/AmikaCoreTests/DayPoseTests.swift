import Testing
@testable import AmikaCore

// Steal sweep #4: her day. Hours are made up and injected (R-024).
@Suite("Her day: the hour picks what she is doing and the moves she draws from")
struct DayPoseTests {
    @Test func theTableCoversTheDay() {
        #expect(DayPose.of(hour: 5.5) == .waking)
        #expect(DayPose.of(hour: 8) == .morning)
        #expect(DayPose.of(hour: 12) == .midday)
        #expect(DayPose.of(hour: 15) == .afternoon)
        #expect(DayPose.of(hour: 21) == .evening)
        #expect(DayPose.of(hour: 23.5) == .asleep)
        #expect(DayPose.of(hour: 2) == .asleep)
        #expect(DayPose.of(hour: 24) == .asleep)
        for pose in DayPose.allCases { #expect(!pose.title.isEmpty) }
    }

    @Test func noHourKeepsThePlainVariants() {
        #expect(DayPose.fidgets(hour: nil) == BodyFidget.variants)
        #expect(DayPose.asleep.fidgets.isEmpty)
    }

    /// An hour of idle: every move she makes comes from the hour's pool, and she rotates among them.
    private func moves(hour: Double, seed: UInt64) -> [BodyFidget] {
        var life = BodyLife(seed: seed, start: 0)
        var seen: [BodyFidget] = []
        var t = 0.0
        while t < 3600 {
            _ = life.pose(at: t, state: .idle, breath: 0.5, headX: 0, headRoll: 0, hour: hour)
            if let f = life.fidgetNow(at: t)?.fidget, seen.last != f || (t > 0 && life.fidgetNow(at: t - 1)?.fidget == nil) {
                seen.append(f)
            }
            t += 1
        }
        return seen
    }

    @Test func anAfternoonDrawsOnlyFromTheAfternoonPool() {
        for seed: UInt64 in [1, 7, 42] {
            let seen = moves(hour: 15, seed: seed)
            #expect(seen.count >= 10)
            #expect(Set(seen).isSubset(of: Set(DayPose.afternoon.fidgets)))
            #expect(Set(seen) == Set(DayPose.afternoon.fidgets))
        }
    }

    @Test func theMorningStretchesAndMidnightDozes() {
        #expect(moves(hour: 8, seed: 3).contains(.stretch))
        #expect(!moves(hour: 12, seed: 3).contains(.stretch))
        #expect(moves(hour: 2, seed: 3).isEmpty)
    }
}
