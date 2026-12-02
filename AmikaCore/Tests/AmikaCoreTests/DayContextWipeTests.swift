import Foundation
import Testing
@testable import AmikaCore

/// The context piece under Delete All (review v15-context-r2 merge notes, F-merge-01). The app targets cannot run
/// here, so the rule is tested in AmikaCore and the apps' sources are read for the calls that apply it.
@Suite("Day context and Delete All on the devices (docs/CONTEXT.md, spec 20.2)")
struct DayContextWipeTests {
    static func source(_ path: String) throws -> String {
        try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
    }

    /// The lines of `func name(` up to the next line that starts a function at the same depth.
    static func body(of name: String, in text: String) throws -> [String] {
        let lines = text.components(separatedBy: "\n")
        let start = try #require(lines.firstIndex { $0.contains("func \(name)(") }, "func \(name) not found")
        let indent = lines[start].prefix { $0 == " " }.count
        let end = lines[(start + 1)...].firstIndex { $0.hasPrefix(String(repeating: " ", count: indent) + "}") } ?? lines.endIndex - 1
        return Array(lines[start...end])
    }

    private func push(at timestamp: TimeInterval, _ titles: [String] = ["Lunch"]) -> CalendarPush {
        CalendarPush(id: "p", timestamp: timestamp,
                     events: titles.map { CalendarEvent(title: $0, start: Date(timeIntervalSince1970: 5000), end: nil) })
    }

    // MARK: c. a push made before the handled Delete All is dropped

    @Test func aPushFromBeforeTheWipeIsDropped() {
        // The wipe removed the stored stamp (0), so "the newest wins" alone would take a push still in transfer.
        #expect(!push(at: 99).isAccepted(storedAt: 0, wipedAt: 100))
        #expect(push(at: 100).isAccepted(storedAt: 0, wipedAt: 100))
        #expect(push(at: 101).isAccepted(storedAt: 0, wipedAt: 100))
        #expect(!push(at: 99, []).isAccepted(storedAt: 0, wipedAt: 100))  // an old "clear" too: nothing is left to clear
    }

    @Test func withoutAWipeTheNewestPushWins() {
        #expect(push(at: 50).isAccepted(storedAt: 0, wipedAt: nil))
        #expect(push(at: 50).isAccepted(storedAt: 50, wipedAt: nil))
        #expect(!push(at: 49).isAccepted(storedAt: 50, wipedAt: nil))
        #expect(!push(at: 120).isAccepted(storedAt: 130, wipedAt: 100))  // after the wipe, but older than what is held
    }

    @Test func theWatchStoresAPushOnlyWhenAccepted() throws {
        let write = try Self.body(of: "write", in: try Self.source("Shared/DayStore.swift")).joined(separator: "\n")
        #expect(write.contains("isAccepted(storedAt:"))
        #expect(write.contains("DeleteAll.handledAtKey"))
        // The wipe's time is in the Watch app's own defaults (WatchViewModel.handle), not in the App Group.
        #expect(write.contains("UserDefaults.standard.object(forKey: DeleteAll.handledAtKey)"))
    }

    // MARK: b. the Watch's wipe reaches the App Group

    @Test func theWatchWipeClearsTheEventsAndSweepsTheAppGroup() throws {
        let wipe = try Self.body(of: "wipeThisWatch", in: try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift"))
            .joined(separator: "\n")
        #expect(wipe.contains("DayStore.clear()"))
        #expect(wipe.contains("PetStore.groupID") && wipe.contains("group.persistentDomain(forName: groupID)"))
        #expect(wipe.components(separatedBy: "DeleteAll.keysToRemove(from: domain.keys)").count == 3)  // own domain + group
        #expect(wipe.contains("group.removeObject(forKey: key)"))
        // What the sweep must take: the event titles and their stamp; what it must not: nothing of the group is kept.
        let group = [DayContextKeys.events, DayContextKeys.eventsAt, "amika.pet.snapshot", "some.future.key"]
        #expect(DeleteAll.keysToRemove(from: group) == group.sorted())
        #expect(try Self.source("Shared/DayStore.swift").contains("static let eventsKey = DayContextKeys.events"))
    }

    // MARK: d. the iPhone's wipe reaches the relay, and a refresh under way keeps nothing

    @Test func thePhoneWipeResetsTheRelayAfterTheSettings() throws {
        let wipe = try Self.body(of: "wipeThisPhone", in: try Self.source("AmikaPhone/Models/PhoneModel.swift"))
        let reset = try #require(wipe.firstIndex { $0.contains("settings = AmikaSettings()") })
        let relay = try #require(wipe.firstIndex { $0.contains("DayContextRelay.shared.wipe()") },
                                 "wipeThisPhone does not call DayContextRelay.shared.wipe()")
        #expect(relay > reset)  // the switches are off first: a refresh under way sees them off at its next check
        let relayWipe = try Self.body(of: "wipe", in: try Self.source("AmikaPhone/Services/DayContextRelay.swift"))
            .joined(separator: "\n")
        for cleared in ["calendarLine = nil", "weatherLine = nil", "homeLine = nil", "weatherSentAt = nil", "location = nil",
                        "watchHasEvents = false", "gate.wipe()", "DayStore.clear()"] {
            #expect(relayWipe.contains(cleared), "DayContextRelay.wipe() misses: \(cleared)")
        }
    }

    @Test func aRefreshFromBeforeAWipeOrASwitchTurnedOffKeepsNothing() {
        var gate = DayContextGate()
        let started = gate.epoch
        #expect(gate.keeps(switchOn: true, since: started))
        #expect(!gate.keeps(switchOn: false, since: started))
        #expect(!gate.keeps(switchOn: nil, since: started))  // no model, no settings
        gate.wipe()
        // Delete All, then the switch turned on again while the old request was still out: its answer is not kept.
        #expect(!gate.keeps(switchOn: true, since: started))
        #expect(gate.keeps(switchOn: true, since: gate.epoch))
    }

    @Test func theRelayChecksItsSwitchAfterEveryAwait() throws {
        let text = try Self.source("AmikaPhone/Services/DayContextRelay.swift")
        let kept = try NSRegularExpression(
            pattern: #"^\s*(calendarLine|weatherLine|homeLine|weatherSentAt|watchHasEvents|location) = |sendOrQueue\("#)
        var problems: [String] = []
        for name in ["refreshCalendar", "refreshWeather", "refreshHome"] {
            var unchecked = false  // true from an `await` (or a catch, reached from one) until the next gate check
            var checks = 0
            var atSwitch = false  // each `case` starts where the `switch` did, not where the case above it ended
            for line in try Self.body(of: name, in: text) {
                let code = line.components(separatedBy: "//")[0]
                if code.contains("switch ") { atSwitch = unchecked }
                if code.trimmingCharacters(in: .whitespaces).hasPrefix("case ") { unchecked = atSwitch }
                if code.contains("guard keeps(") {
                    unchecked = false
                    checks += 1
                    continue
                }
                if unchecked, kept.firstMatch(in: code, range: NSRange(code.startIndex..., in: code)) != nil {
                    problems.append("\(name): `\(code.trimmingCharacters(in: .whitespaces))` after an await, with no check")
                }
                if code.contains("await ") || code.contains("} catch") { unchecked = true }
            }
            if checks == 0 { problems.append("\(name): no `guard keeps(` at all") }
        }
        #expect(problems == [])
    }
}
