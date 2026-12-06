import Foundation
import Testing
@testable import AmikaCore

/// Round 17 (lead, 2026-12-06): every line of Fixtures/round17.json gives in Swift what memory.py and about_him.py
/// gave ("got", recorded by tools/round17_sets.py; the counts are held by amika-brain/tests/test_round17.py). Made-up
/// text only.
@Suite(.serialized)
struct MemoryRound17Tests {
    static let at = 1796032800.0

    static func sets() throws -> [String: [String: [[String: Any]]]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/round17", withExtension: "json"))
        let raw = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
        return raw
    }

    static func store() throws -> MemoryStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("round17-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try MemoryStore(path: folder.appendingPathComponent("m.sqlite3"), clock: { at }, zone: TimeZone(identifier: "UTC")!)
    }

    /// tools/round17_sets.py `got`, in Swift, as JSON-shaped values.
    static func got(_ cls: String, _ item: [String: Any]) throws -> Any {
        let said = item["said"] as! String
        switch cls {
        case "floor":
            let fact = item["fact"] as! String
            guard !MemoryLearnCall.empty(fact), let his = MemoryLearnCall.aboutHim(fact, said: said) else { return false }
            return try store().learnInferred([.string(his)], said: said) > 0
        case "called":
            return MemoryLearnCall.aboutHim(item["fact"] as! String, said: said) ?? NSNull()
        case "onames":
            return MemoryRules.peopleFrom(said, known: [:]).map { [$0.name, $0.relation] }
        case "keys":
            let s = try store()
            _ = try s.learnFrom(said, at: at)
            return try s.facts().filter { $0.kind == "person" }.map(\.key).sorted()
        default:
            return ["facts": MemoryRules.factsFrom(said).map { [$0.key, $0.kind, $0.text] }, "name": MemoryRules.statedName(said)]
        }
    }

    /// A JSON-shaped value as one comparable form: true and false as 1 and 0 (Linux Foundation reads JSON's false as the
    /// number 0), nil and null as null.
    static func canon(_ v: Any) -> String {
        switch v {
        case let b as Bool: return b ? "1" : "0"
        case let n as NSNumber: return n.stringValue
        case let s as String: return "\"" + s + "\""
        case let a as [Any]: return "[" + a.map(canon).joined(separator: ",") + "]"
        case let d as [String: Any]: return "{" + d.keys.sorted().map { $0 + ":" + canon(d[$0]!) }.joined(separator: ",") + "}"
        default: return "null"
        }
    }

    static func same(_ mine: Any, _ python: Any) -> Bool { canon(mine) == canon(python) }

    @Test(arguments: ["floor", "called", "places", "onames", "keys", "quotes", "callme"])
    func eachLineGivesWhatPythonGave(_ cls: String) throws {
        let sides = try #require(try Self.sets()[cls])
        for (side, items) in sides {
            for item in items {
                let mine = try Self.got(cls, item)
                #expect(Self.same(mine, item["got"]!), "\(cls) \(side): \(item["said"]!) gave \(Self.canon(mine)), Python \(Self.canon(item["got"]!))")
            }
        }
    }
}
