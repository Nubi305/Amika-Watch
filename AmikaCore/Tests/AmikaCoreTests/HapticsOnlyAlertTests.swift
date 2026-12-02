import Foundation
import Testing
@testable import AmikaCore

/// D-59: the hourly alert taps count only known senders. The Watch's Haptics Only route (HourlyScheduler with the app
/// open, Companion Mode's silent route) must pass the alerting count, not the list's needs-reply count (review
/// v15-bridge-ops r3, N1). The app targets cannot run here, so their sources are read.
@Suite("Haptics Only alerts count known senders (D-59)")
struct HapticsOnlyAlertTests {
    @Test(arguments: ["AmikaWatch/Services/HourlyScheduler.swift", "AmikaWatch/Services/CompanionMode.swift"])
    func hapticsOnlyUsesTheAlertingCount(path: String) throws {
        let text = try DayContextWipeTests.source(path)
        let calls = text.components(separatedBy: ".playHapticsOnly(hour:").dropFirst()  // calls, not the declaration
        #expect(!calls.isEmpty, "no playHapticsOnly call in \(path)")
        for call in calls {
            let args = String(call.prefix(400))
            #expect(args.contains("alertingCount"), "\(path): playHapticsOnly must get the alerting count")
            #expect(!args.contains("needsReplyCount"), "\(path): playHapticsOnly must not get needsReplyCount")
        }
    }

    @Test func aStrangersMailAloneGivesNoAlert() {
        let digest = HourlyDigestInfo(summary: "You have 1 that needs you: a message from Account.", needsReplyCount: 1, receivedAt: Date(), alertCount: 0)
        #expect(digest.alertingCount == 0)
        let older = HourlyDigestInfo(summary: "x", needsReplyCount: 2, receivedAt: Date())
        #expect(older.alertingCount == 2)  // an older Bridge sends no alert_count: as before
    }
}
