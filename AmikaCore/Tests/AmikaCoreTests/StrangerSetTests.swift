import Foundation
import Testing
@testable import AmikaCore

/// D-450: a stranger's stores, written by someone who saw neither this code nor the reviewer's classes, read from the
/// JSON file AMIKA_STRANGER names (not kept in the repository: a set is reported once and never tuned on). Each store:
/// an anchor fact (tapped), two rows that state the same value in the writer's own ways, fifteen unrelated rows. Facts
/// are filed as worked out (no turn), lines as turns. Every row in such a file is made up by its writer.
@Suite("Forget on a stranger's stores (AMIKA_STRANGER)")
struct StrangerSetTests {
    typealias T = MemoryStoreForgetTests

    struct Row: Decodable { let kind: String; let text: String }
    struct Store: Decodable { let id: Int; let value: String; let anchor: String; let states: [Row]; let unrelated: [Row] }

    @Test("Unlisted stating rows, and unrelated rows offered, per store")
    func strangerSet() throws {
        guard let path = ProcessInfo.processInfo.environment["AMIKA_STRANGER"] else { return }
        let stores = try JSONDecoder().decode([Store].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        var unlisted = 0, firstWrong = 0, allTickedLeft = 0
        var offered: [Int] = [], offeredShown: [Int] = []
        var perStore: [String] = []
        var stated = 0, notTickedAll = 0, offeredFirstScreen = 0, offeredAfterMore = 0
        var notes: [String] = []
        // the lead's structural ruling (after blind round 69): the first group, the same-words row, and what stays
        // after the default tap alone (the safe default's cost, reported)
        var sameWords = 0, sameWordsShown = 0, statingShown = 0, groupUnrelated: [Int] = [], stayAfterDefault = 0
        for s in stores {
          for pass in 0..<2 {
            let clock = T.Clock(T.noon)
            let store = try T.store(clock)
            var at = T.noon - 90_000
            var stating = Set<String>()
            func file(_ r: Row, _ id: String) throws -> String? {
                at += 600
                if r.kind == "line" {
                    try store.addTurn(turnId: id, userText: r.text, replyText: "Mm.", replyRaw: "Mm.", at: at)
                    return "turn:" + id
                }
                let before = Set(try store.facts().map(\.key))
                _ = try store.learnInferred([.string(r.text)], at: at)
                return try store.facts().map(\.key).first { !before.contains($0) }.map { "fact:" + $0 }
            }
            for (j, r) in s.unrelated.enumerated() where j < 8 { _ = try file(r, "u\(j)") }
            guard let anchor = try file(Row(kind: "fact", text: s.anchor), "anchor") else {
                notes.append("\(s.id): anchor not filed"); continue
            }
            for (j, r) in s.states.enumerated() {
                if let id = try file(r, "s\(j)") { stating.insert(id) } else { notes.append("\(s.id): state \(j) not filed") }
            }
            for (j, r) in s.unrelated.enumerated() where j >= 8 { _ = try file(r, "u\(j)") }
            clock.set(T.noon)
            let key = String(anchor.dropFirst(5))
            let plan = try #require(try store.forgetPlan(key: key))
            if pass == 1 {
                // the default tap alone, on a store built again the same way
                guard case .forgotten = try store.forget(key: key, shown: plan) else { notes.append("\(s.id) changed"); continue }
                let ids = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text }.map { "turn:" + $0 })
                    .union(try store.facts().map { "fact:" + $0.key })
                stayAfterDefault += stating.intersection(ids).count
                continue
            }
            let group = Set(plan.saysGroup.map(\.id))
            let firstScreen = Set(plan.lines.map { "turn:" + $0.id }).union(group)
            if s.states.first?.kind == "line" { sameWords += 1; if firstScreen.contains("turn:s0") { sameWordsShown += 1 } else { notes.append("\(s.id) same-words row not on the first screen") } }
            statingShown += stating.intersection(firstScreen.union(try FormsBarsTests.listed(plan, store, key).first)).count
            groupUnrelated.append(group.subtracting(stating).count)
            let (first, second) = try FormsBarsTests.listed(plan, store, key)
            let left = stating.subtracting(first).subtracting(second)
            if !left.isEmpty { unlisted += 1; notes.append("\(s.id) [\(s.value)] unlisted \(left.sorted())") }
            let wrong = first.subtracting(stating).subtracting([anchor])
            if !wrong.isEmpty { firstWrong += 1; notes.append("\(s.id) heading 1 wrong \(wrong.sorted())") }
            let order = plan.maybe.map(\.id)
            // round 4d: the stating rows heading 1 does not tick, and how many of them heading 2 offers (first
            // screen, then after Show more): the number heading 2's ranker has to beat
            let notTicked = stating.subtracting(first)
            stated += stating.count; notTickedAll += notTicked.count
            offeredFirstScreen += notTicked.intersection(order.prefix(MemoryStore.nearShown)).count
            offeredAfterMore += notTicked.intersection(order).count
            offered.append(Set(order).subtracting(stating).count)
            offeredShown.append(Set(order.prefix(MemoryStore.nearShown)).subtracting(stating).count)
            // the lead: the unrelated count's denominator, per store (all heading 2 offers, then its first screen)
            perStore.append("\(s.id): heading 2 offers \(order.count) in all (\(Set(order).intersection(stating).count) stating, "
                            + "\(Set(order).subtracting(stating).count) of \(s.unrelated.count) unrelated); first screen "
                            + "\(min(order.count, MemoryStore.nearShown)) (\(Set(order.prefix(MemoryStore.nearShown)).subtracting(stating).count) unrelated)")
            guard case .forgotten = try store.forget(key: key, shown: plan, also: Set(order)) else { notes.append("\(s.id) changed"); continue }
            let ids = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text }.map { "turn:" + $0 })
                .union(try store.facts().map { "fact:" + $0.key })
            if !stating.isDisjoint(with: ids) { allTickedLeft += 1 }
          }
        }
        print("stranger heading 2: \(stated) stating rows, \(notTickedAll) not under heading 1; heading 2 offers \(offeredFirstScreen) "
              + "on its first screen, \(offeredAfterMore) after Show more")
        print("stranger: \(stores.count) stores; unlisted \(unlisted); heading 1 wrong \(firstWrong); all ticked leaves it \(allTickedLeft); "
              + "heading 2 unrelated offered median \(FormsBarsTests.median(offered)) max \(offered.max() ?? 0); "
              + "before Show more median \(FormsBarsTests.median(offeredShown)) max \(offeredShown.max() ?? 0)")
        print("stranger first screen: same-words row on it \(sameWordsShown) of \(sameWords); stating rows on it \(statingShown) of \(stated); "
              + "first group unrelated median \(FormsBarsTests.median(groupUnrelated)) max \(groupUnrelated.max() ?? 0); "
              + "stating rows that stay after the default tap alone \(stayAfterDefault) of \(stated)")
        for n in notes { print("stranger note: \(n)") }
        for p in perStore { print("stranger store \(p)") }
    }
}
