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

    @Test func itNeverAsksHerMindOrStartsALiveActivity() throws {
        let code = try wake().split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .joined(separator: "\n")
        for never in ["PhoneReminderCountdown", "SpeaksFirstPhone.writeAhead", "PhoneOpenGreeting",
                      "readyAhead", "PhoneHerMind", "PhoneLockVisit"] {
            #expect(!code.contains(never), "the hourly wake must not call \(never)")
        }
    }

    private func leaveTime() throws -> String {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneLeaveTime.swift"), encoding: .utf8)
        let from = try #require(source.range(of: "static func refresh(settings: AmikaSettings, front: Bool = true,"))
        let rest = source[from.upperBound...]
        let end = try #require(rest.range(of: "\n    }\n"))
        return String(rest[..<end.lowerBound])
    }

    /// awake-2 step 1: the wake plans leave times too, as a background plan (it says it is not in front).
    @Test func itPlansLeaveTimesAsABackgroundPlan() throws {
        #expect(try wake().contains("await PhoneLeaveTime.refresh(settings: model.settings, front: false)"))
    }

    /// The planner keeps the place it sees, plans through LeaveAway (which withdraws nothing for a missing place),
    /// and asks iOS for a fix in the background only when LeaveAway says so. The rule that withdrew nudges (planning
    /// from no events when no fix came) is gone from it.
    @Test func theLeaveTimePlannerKeepsThePlaceAndPlansThroughLeaveAway() throws {
        let body = try leaveTime()
        var at = body.startIndex
        for call in ["LeaveAway.asksForFix(front: front, always:", "PhoneWhereabouts.saw(", "LeaveAway.origin(place: PhoneWhereabouts.kept.place",
                     "await LeaveAway.plan(on: isOn, care: care, events: events, origin: origin, booked: kept",
                     "LeaveAway.notification(nudge"] {
            let found = try #require(body.range(of: call, range: at..<body.endIndex), "missing or out of order: \(call)")
            at = found.upperBound
        }
        #expect(!body.contains("LeaveTime.plan(") && !body.contains("care ? [] : events") && !body.contains("if here != nil {"))
    }

    /// The place is in the private folder (Delete All removes it), never in UserDefaults, a log line or a note.
    @Test func thePlaceIsKeptInThePrivateFolderOnly() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Services/PhoneWhereabouts.swift"), encoding: .utf8)
        #expect(source.contains("PhonePrivateFiles.write(PrivateFiles.whereabouts"))
        for never in ["UserDefaults", "Logger", "print(", "os_log", "NSLog"] { #expect(!source.contains(never), "\(never)") }
        #expect(PrivateFiles.all.contains(PrivateFiles.whereabouts) && PrivateFiles.all.contains(PrivateFiles.keptLines))
    }
}
