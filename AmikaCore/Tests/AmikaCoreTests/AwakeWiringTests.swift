import Foundation
import Testing
@testable import AmikaCore

// awake, first part (the lead, D-27834): the hourly background wake books again what an opening books ahead. The
// app's files are not built on Linux: what the wake must and must not run is read from its source.
@Suite("What she books ahead is booked again at the hourly wake")
struct AwakeWiringTests {
    private func wake() throws -> String {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let app = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/AmikaPhoneApp.swift"), encoding: .utf8)
        let from = try #require(app.range(of: ".backgroundTask(.appRefresh(HourlyClipRenderer.refreshIdentifier)) {"))
        let rest = app[from.upperBound...]
        let end = try #require(rest.range(of: "\n        }\n"))
        return String(rest[..<end.lowerBound])
    }

    @Test func itRunsThePassesThatNeedNoPlaceAndNoMind() throws {
        let body = try wake()
        var at = body.startIndex
        // After the hour's own work, in the order an opening runs them; the Watch's list last.
        for call in ["await HourlyClipRenderer.shared.backgroundRefresh()", "await PhoneBirthdays.pass()",
                     "await PhoneHerNotes.pass()", "await PhoneHabits.shared.pass()", "await PhoneHabits.shared.pushToWatch()"] {
            let found = try #require(body.range(of: call, range: at..<body.endIndex), "missing or out of order: \(call)")
            at = found.upperBound
        }
    }

    @Test func itNeverPlansLeaveTimesAsksHerMindOrStartsALiveActivity() throws {
        let code = try wake().split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        for never in ["PhoneLeaveTime.refresh", "PhoneReminderCountdown", "SpeaksFirstPhone.writeAhead", "PhoneOpenGreeting",
                      "readyAhead", "PhoneHerMind", "PhoneLockVisit"] {
            #expect(!code.contains(never), "the hourly wake must not call \(never)")
        }
    }

    /// The reason leave times stay out: their planner asks for a place first and, with none, plans from no events.
    @Test func theLeaveTimePlannerStillAsksForAPlaceFirst() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneLeaveTime.swift"), encoding: .utf8)
        let from = try #require(source.range(of: "static func refresh(settings: AmikaSettings) async {"))
        let body = String(source[from.upperBound...].prefix(1_400))
        #expect(body.contains("await finder.fix()") && body.contains("if here != nil {"))
    }
}
