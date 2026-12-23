import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/awake-2.md step 2: wakes when they move. The rule on Linux, the Apple glue by its source. Fixed clock
// (R-024), invented coordinates (D-009).

private let now = Date(timeIntervalSince1970: 1_796_300_000)

@Suite("Wakes when they move: the rule")
struct MoveWakesTests {
    @Test func offByDefaultAndOnlyWithAlways() {
        #expect(!MoveWakes.enabled(nil) && MoveWakes.enabled(true) && !MoveWakes.enabled(false))
        #expect(MoveWakes.services(on: false, always: true).isEmpty)
        #expect(MoveWakes.services(on: true, always: false).isEmpty)
        #expect(MoveWakes.services(on: true, always: true) == [.significantChanges, .visits])
    }

    @Test func theStatusSaysWhatToDo() throws {
        #expect(MoveWakes.status(on: false, always: true, denied: false) == nil)
        #expect(try #require(MoveWakes.status(on: true, always: true, denied: false)).hasPrefix("On."))
        #expect(try #require(MoveWakes.status(on: true, always: false, denied: false)).contains("choose Always"))
        #expect(try #require(MoveWakes.status(on: true, always: false, denied: true)).hasPrefix("Location is off"))
    }

    @Test func onePlainSentenceSaysWhatItIsFor() {
        #expect(MoveWakes.purpose.filter { $0 == "." }.count == 1 && MoveWakes.purpose.contains("leave-time nudges"))
        #expect(MoveWakes.keeps.contains("on this iPhone only") && MoveWakes.whyAlways.contains(MoveWakes.title))
    }

    @Test func aFixMustBeAPlaceNearEnoughAndRecent() {
        func fix(_ lat: Double = 1, acc: Double = 65, ago: TimeInterval = 10) -> MoveFix {
            MoveFix(latitude: lat, longitude: 2, at: now.addingTimeInterval(-ago), accuracy: acc)
        }
        #expect(MoveWakes.accepts(fix(), now: now))
        #expect(!MoveWakes.accepts(fix(.nan), now: now) && !MoveWakes.accepts(fix(91), now: now))
        #expect(!MoveWakes.accepts(fix(acc: -1), now: now) && !MoveWakes.accepts(fix(acc: 20_001), now: now))
        #expect(MoveWakes.accepts(fix(acc: 20_000), now: now))
        #expect(!MoveWakes.accepts(fix(ago: LeaveAway.usable + 1), now: now))  // the cached place a restart gives first
        #expect(!MoveWakes.accepts(fix(ago: -120), now: now))
    }

    @Test func aWakeGivenTwicePlansOnce() {
        let a = KnownPlace(latitude: 1, longitude: 2, at: now)
        #expect(MoveWakes.plans(before: nil, after: a, lastPlan: nil, now: now))
        let again = LeaveAway.seen(a, latitude: 1, longitude: 2, at: now.addingTimeInterval(20))
        #expect(!MoveWakes.plans(before: a, after: again, lastPlan: now, now: now.addingTimeInterval(20)))
        #expect(MoveWakes.plans(before: a, after: again, lastPlan: now, now: now.addingTimeInterval(MoveWakes.settle)))
        let moved = LeaveAway.seen(a, latitude: 1.1, longitude: 2, at: now.addingTimeInterval(20))
        #expect(MoveWakes.plans(before: a, after: moved, lastPlan: now, now: now.addingTimeInterval(20)))
        #expect(MoveWakes.plans(before: a, after: again, lastPlan: now.addingTimeInterval(900), now: now))  // the clock went back
    }
}

/// The app's part is Apple-only: what it must and must not do is read from its source.
@Suite("Wakes when they move: no continuous location, and a switch they control")
struct MoveWakeSourceTests {
    private var repo: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }
    private func read(_ path: String) throws -> String { try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }
    private func code(_ source: String) -> String {
        source.split(separator: "\n", omittingEmptySubsequences: false)
            .map { line in line.range(of: "//").map { String(line[..<$0.lowerBound]) } ?? String(line) }.joined(separator: "\n")
    }
    /// What continuous location is made of, on iOS.
    static let continuous = ["startUpdatingLocation", "allowsBackgroundLocationUpdates", "liveUpdates", "CLBackgroundActivitySession",
                             "startUpdatingHeading", "showsBackgroundLocationIndicator", "allowDeferredLocationUpdates"]

    @Test func noAppFileStartsContinuousLocation() throws {
        var read = 0
        for folder in ["AmikaPhone", "AmikaWatch", "AmikaWidgets", "AmikaShare", "AmikaComplication", "Shared"] {
            let root = repo.appendingPathComponent(folder)
            guard let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { continue }
            for case let file as URL in files where file.pathExtension == "swift" {
                let text = code(try String(contentsOf: file, encoding: .utf8))
                read += 1
                for word in Self.continuous { #expect(!text.contains(word), "\(file.lastPathComponent) uses \(word)") }
            }
        }
        #expect(read > 100)
    }

    /// The guard bites: the same reading finds each word in code, and not in a comment.
    @Test func theReadingFindsThemInCodeOnly() {
        for word in Self.continuous { #expect(code("manager.\(word)()").contains(word)) }
        #expect(!code("let a = 1  // never startUpdatingLocation").contains("startUpdatingLocation"))
    }

    @Test func theAppHasNoLocationBackgroundMode() throws {
        let plist = try Data(contentsOf: repo.appendingPathComponent("AmikaPhone/Info.plist"))
        let keys = try #require(PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any])
        let modes = try #require(keys["UIBackgroundModes"] as? [String])
        #expect(!modes.contains("location") && modes.contains("fetch"))
        #expect(keys["NSLocationAlwaysAndWhenInUseUsageDescription"] as? String == MoveWakes.whyAlways)
        #expect(!(try read("project.yml")).contains("- location"))
    }

    @Test func theServicesFollowTheSwitchAndNothingAsksAtLaunch() throws {
        let source = code(try read("AmikaPhone/Services/PhoneMoveWakes.swift"))
        #expect(source.contains("MoveWakes.services(on: on, always: always)"))
        #expect(source.contains("startMonitoringSignificantLocationChanges()") && source.contains("startMonitoringVisits()"))
        #expect(source.contains("stopMonitoringSignificantLocationChanges()") && source.contains("stopMonitoringVisits()"))
        // "Always" is asked for in one place: the switch being turned on
        #expect(source.components(separatedBy: "requestAlways()").count == 2)
        let set = try #require(source.range(of: "func set(_ value: Bool) async {"))
        let ask = try #require(source.range(of: "requestAlways()"))
        let wipe = try #require(source.range(of: "func wipe() {"))
        #expect(ask.lowerBound > set.upperBound && ask.lowerBound < wipe.lowerBound)
        #expect(!source.contains("requestWhenInUseAuthorization") && !source.contains("requestAlwaysAuthorization"))
        // a wake: accepted by the rule, kept, then both plans
        var at = try #require(source.range(of: "private func woke(_ fix: MoveFix) async {")).upperBound
        for call in ["guard on, MoveWakes.accepts(fix, now: now), !PhoneIntentDoor.deleting", "PhoneWhereabouts.saw(",
                     "MoveWakes.plans(before: before, after: after, lastPlan: lastPlan, now: now)",
                     "await PhoneLeaveTime.refresh(settings: settings, front: false, fix:", "PhonePlaceReminders.shared.start()"] {
            let found = try #require(source.range(of: call, range: at..<source.endIndex), "missing or out of order: \(call)")
            at = found.upperBound
        }
        for never in ["Logger", "print(", "NSLog"] { #expect(!source.contains(never)) }  // a place is never logged
    }

    @Test func theSwitchIsInSettingsAndDeleteAllTurnsItOff() throws {
        let view = try read("AmikaPhone/Views/AwakeViews.swift")
        #expect(view.contains("Toggle(MoveWakes.title") && view.contains("await PhoneMoveWakes.shared.set(value)"))
        #expect(view.contains("MoveWakes.purpose"))
        #expect(try read("AmikaPhone/Views/PlaceRemindViews.swift").contains("AwakeSections {"))
        #expect(try read("AmikaPhone/AmikaPhoneApp.swift").contains("PhoneMoveWakes.shared.start()"))
        #expect(try read("AmikaPhone/Models/PhoneModel.swift").contains("PhoneMoveWakes.shared.wipe()"))
    }
}
