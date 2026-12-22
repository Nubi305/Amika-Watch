import Foundation
import Testing
@testable import AmikaCore

// routines, the week-sim round: the third held-out set (Fixtures/routines_told_3.json, 64 made-up cases: one thing on
// its days, a change, a day off), written and committed before those rules (0dc3030dc) and scored once: precision 0.93 (26/28), recall
// 0.90 (26/29). The three misses were fixed after that, so it is a regression set now, not a blind one. Bars as the brief's: precision >= 0.9 and recall >= 0.8, over the three parts together.

@Suite("routines week-sim: held-out set 3 (scored once, then its misses fixed)")
struct RoutineHeldOut3Tests {
    struct Three: Decodable {
        struct Change: Decodable {
            struct Want: Decodable { var name: String; var days: String; var time: String }
            var text: String
            var want: Want?
        }
        struct Off: Decodable {
            struct Want: Decodable { var name: String; var day: String }
            var text: String
            var want: Want?
        }
        var single: [ToldCase]
        var change: [Change]
        var off: [Off]
    }

    static func one(_ name: String, _ days: String, _ hour: Int, _ minute: Int) -> Routine {
        Routine(id: name.lowercased(), name: name, days: ToldScore.days(days),
                steps: [RoutineStep(id: "step-1", label: name.lowercased(), hour: hour, minute: minute)],
                source: .told, confirmed: true, createdAt: RoutineFixture.date(), turnId: "t0")
    }

    @Test func theThirdHeldOutSetMeetsTheBars() throws {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/routines_told_3", withExtension: "json"))
        let set = try JSONDecoder().decode(Three.self, from: Data(contentsOf: url))
        let one = ToldScore.score(set.single, show: true)
        var (right, said, wanted) = (one.right, one.parsed, one.routines)
        print("routines held-out 3 single: right \(one.right), read \(one.parsed), routines \(one.routines)")

        var part = (0, 0, 0)
        for c in set.change {
            var b = RoutineBook()
            b.put(Self.one("Gym", "Mon,Wed,Fri", 6, 30))
            b.put(Self.one("Piano", "Sat", 10, 0))
            var got: String?
            if case .to(let r, _)? = RoutineChange.read(c.text, book: b), let t = r.start {
                let mm = t.minute < 10 ? "0\(t.minute)" : "\(t.minute)"
                got = "\(r.name.lowercased()) \(r.days) \(t.hour < 10 ? "0" : "")\(t.hour):\(mm)"
            }
            let want = c.want.map { "\($0.name.lowercased()) \(ToldScore.days($0.days)) \($0.time)" }
            part.1 += got == nil ? 0 : 1
            part.2 += want == nil ? 0 : 1
            if got == want { part.0 += want == nil ? 0 : 1 } else { print("MISS change \(c.text) -> \(got ?? "nil") want \(want ?? "nil")") }
        }
        print("routines held-out 3 change: right \(part.0), read \(part.1), changes \(part.2)")
        (right, said, wanted) = (right + part.0, said + part.1, wanted + part.2)

        part = (0, 0, 0)
        for c in set.off {
            var b = RoutineBook()
            b.put(Self.one("Gym", "Tue,Thu", 19, 0))
            b.put(Self.one("Piano", "Sat", 10, 0))
            _ = RoutineDoor.turn(c.text, flagged: false, held: false, book: &b, id: "n", now: RoutineFixture.date(6, 18), turnId: "t",
                                 calendar: RoutineFixture.cal)
            let got = b.off.first.map { "\($0.routineId) \($0.day)" }
            let want = c.want.map { "\($0.name.lowercased()) \($0.day)" }
            part.1 += got == nil ? 0 : 1
            part.2 += want == nil ? 0 : 1
            if got == want { part.0 += want == nil ? 0 : 1 } else { print("MISS off \(c.text) -> \(got ?? "nil") want \(want ?? "nil")") }
        }
        print("routines held-out 3 off: right \(part.0), read \(part.1), days off \(part.2)")
        (right, said, wanted) = (right + part.0, said + part.1, wanted + part.2)

        let precision = Double(right) / Double(max(said, 1)), recall = Double(right) / Double(max(wanted, 1))
        print("routines held-out 3: precision \(precision) (\(right)/\(said)), recall \(recall) (\(right)/\(wanted))")
        #expect(precision >= 0.9)
        #expect(recall >= 0.8)
    }
}
