import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/awake-2.md step 3: home and work learned from visits. Made-up days and invented coordinates (D-009);
// the clock is the test's (R-024).

private let zone = TimeZone(identifier: "America/Chicago")!
private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = zone; return c }
/// Monday 2026-11-02 00:00 local, plus days and hours.
private func t(_ day: Int, _ hour: Double) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 11, day: 2))!.addingTimeInterval(Double(day) * 86_400 + hour * 3600)
}
private let home = (1.0, 2.0), office = (1.05, 2.0), cafe = (1.2, 2.2)

private func week(_ b: inout PlaceBaselines, days: Range<Int> = 0..<5) {
    for d in days {
        b.visited(latitude: home.0, longitude: home.1, arrived: t(d - 1, 19), left: t(d, 8), calendar: cal)
        b.visited(latitude: office.0, longitude: office.1, arrived: t(d, 9), left: t(d, 17.5), calendar: cal)
    }
}

@Suite("Home and work, learned from visits")
struct PlaceBaselinesTests {
    @Test func threeNightsMakeHomeAndThreeWeekdaysMakeWork() throws {
        var b = PlaceBaselines()
        week(&b, days: 0..<2)
        #expect(b.home(now: t(2, 12), calendar: cal) == nil && b.work(now: t(2, 12), calendar: cal) == nil)
        week(&b, days: 2..<3)
        let h = try #require(b.home(now: t(3, 12), calendar: cal)), w = try #require(b.work(now: t(3, 12), calendar: cal))
        #expect(h.latitude == home.0 && w.latitude == office.0 && h.id != w.id)
        #expect(b.nights(h, now: t(3, 12), calendar: cal) == 3 && b.workdays(w, now: t(3, 12), calendar: cal) == 3)
        #expect(PlaceBaselines.homeLine(nights: 3) == "Home: where you slept on 3 of the last 14 nights.")
        #expect(PlaceBaselines.workLine(days: 3) == "Work: where you spent 3 of the last 14 weekdays.")
    }

    @Test func aShortStopIsNeverKept() {
        var b = PlaceBaselines()
        b.visited(latitude: cafe.0, longitude: cafe.1, arrived: t(0, 12), left: t(0, 12.75), calendar: cal)  // 45 minutes
        b.visited(latitude: cafe.0, longitude: cafe.1, arrived: t(5, 10), left: t(5, 16), calendar: cal)  // a Saturday
        b.visited(latitude: cafe.0, longitude: cafe.1, arrived: t(1, 19), left: t(1, 23), calendar: cal)  // an evening
        #expect(b.places.isEmpty)
    }

    @Test func aWeekendAtHomeIsNotWork() {
        var b = PlaceBaselines()
        week(&b)
        b.visited(latitude: home.0, longitude: home.1, arrived: t(4, 18), left: t(7, 8), calendar: cal)  // Friday evening to Monday
        #expect(b.work(now: t(7, 12), calendar: cal)?.latitude == office.0)
        #expect(b.home(now: t(7, 12), calendar: cal)?.latitude == home.0)
        #expect(b.places.count == 2)
    }

    @Test func workingFromHomeLearnsNoWork() {
        var b = PlaceBaselines()
        for d in 0..<5 { b.visited(latitude: home.0, longitude: home.1, arrived: t(d - 1, 19), left: t(d, 18), calendar: cal) }
        #expect(b.home(now: t(5, 12), calendar: cal) != nil && b.work(now: t(5, 12), calendar: cal) == nil)
    }

    @Test func thisIsNotHomeIsNeverOfferedAgainAndForgetStartsOver() throws {
        var b = PlaceBaselines()
        week(&b)
        let h = try #require(b.home(now: t(5, 12), calendar: cal))
        b.notHome(h.id)
        #expect(b.home(now: t(5, 12), calendar: cal) == nil)
        week(&b, days: 7..<12)
        #expect(b.home(now: t(12, 12), calendar: cal) == nil)  // more nights there change nothing
        let w = try #require(b.work(now: t(12, 12), calendar: cal))
        b.notWork(w.id)
        #expect(b.work(now: t(12, 12), calendar: cal) == nil)
        b.forget(h.id)
        #expect(!b.places.contains { $0.id == h.id })
        week(&b, days: 14..<17)
        #expect(b.home(now: t(17, 12), calendar: cal)?.latitude == home.0)  // learned again, from nothing
    }

    @Test func oldDaysStopCountingAndAPlaceLeftIsForgotten() {
        var b = PlaceBaselines()
        week(&b)
        #expect(b.home(now: t(5, 12), calendar: cal) != nil)
        #expect(b.home(now: t(20, 12), calendar: cal) == nil)  // none of the last 14 nights
        b.tidy(now: t(40, 12), calendar: cal)
        #expect(b.places.isEmpty)
    }

    @Test func atMostSixPlacesAndNonsenseIsRefused() {
        var b = PlaceBaselines()
        for i in 0..<9 {
            b.visited(latitude: 3 + Double(i), longitude: 3, arrived: t(i, 0), left: t(i, 7), calendar: cal)
        }
        #expect(b.places.count == PlaceBaselines.limit)
        let before = b
        b.visited(latitude: .nan, longitude: 3, arrived: t(1, 0), left: t(1, 7), calendar: cal)
        b.visited(latitude: 3, longitude: 3, arrived: t(1, 7), left: t(1, 0), calendar: cal)  // left before arriving
        b.visited(latitude: 95, longitude: 3, arrived: t(1, 0), left: t(1, 7), calendar: cal)
        b.visited(latitude: 3, longitude: 3, arrived: t(1, 0), left: t(30, 7), calendar: cal)  // a month: a lost phone
        #expect(b == before)
    }

    @Test func whereaboutsFromStepOneStillDecodesAndCarriesTheBaselines() throws {
        let old = try JSONDecoder().decode(Whereabouts.self, from: Data(#"{"place":{"latitude":1,"longitude":2,"at":0,"since":0}}"#.utf8))
        #expect(old.baselines == nil && old.place?.latitude == 1)
        var b = PlaceBaselines()
        week(&b)
        let round = try JSONDecoder().decode(Whereabouts.self, from: JSONEncoder().encode(Whereabouts(place: old.place, baselines: b)))
        #expect(round.baselines == b)
    }

    /// The glue, by source: visits feed the baselines, Settings shows them with the three buttons, never a coordinate.
    @Test func theAppLearnsFromVisitsAndShowsWhatItLearned() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        func read(_ path: String) throws -> String { try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }
        let wakes = try read("AmikaPhone/Services/PhoneMoveWakes.swift")
        #expect(wakes.contains("PhoneWhereabouts.visited(latitude: spot.0, longitude: spot.1, arrived: arrived, left: left)"))
        let store = try read("AmikaPhone/Services/PhoneWhereabouts.swift")
        #expect(store.contains("book.baselines = learned") && store.contains("kept.baselines?.home(now:"))
        let view = try read("AmikaPhone/Views/AwakeViews.swift")
        for word in ["This is not home", "This is not work", "PhoneWhereabouts.forget(", "PlaceBaselines.homeLine(", "PlaceBaselines.workLine("] {
            #expect(view.contains(word), "\(word)")
        }
        // never where: no line that shows text or builds a string holds a coordinate
        for line in view.split(separator: "\n") where line.contains("Text(") || line.contains("\\(") && !line.contains("accessibilityIdentifier") {
            #expect(!line.contains("latitude") && !line.contains("longitude"), "\(line)")
        }
        #expect("Text(\"\\(home.latitude)\")".contains("latitude"))  // the reading would see one
    }
}
