import Foundation

/// soul.py `_TEXT` (the lead's review 8, MUST 2-4): AmikaCore's Resources/soul_text.json, made by tools/soul_text.py,
/// the one file soul.py, this port and the Bridge read for what each character is and which words are names. Its classes
/// ("L" a letter, "M" dropped, "D" a digit, "W" a mark inside a word, "O" anything else) and lookalikes (Unicode's
/// confusables, UTS #39, read as a-z) replace the platform's own Unicode tables, so the ports agree on every code
/// point, unassigned and Unicode 16 ones included; its dictionary and given names tell a name from a word.
/// It fails closed: a file that cannot be found or read is nil, and then no edit by talking is proposed and Settings
/// saves no edit (`Soul.askedLine`, `Soul.settingsRefusal`).
struct SoulText: Sendable {
    let starts: [UInt32]
    let kinds: [UInt8]
    let confusables: [UInt32: String]
    let dictionary: Set<String>
    let givenNames: Set<String>
    let petNames: Set<String>

    static let shared: SoulText? = load(from: url())

    static func load(from url: URL?) -> SoulText? {
        guard let url, let data = try? Data(contentsOf: url),
              let doc = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let classes = doc["classes"] as? [[Any]], let pairs = doc["confusables"] as? [[Any]],
              let dictionary = doc["dictionary"] as? [String], let names = doc["given_names"] as? [String],
              let pets = doc["pet_names"] as? [String] else { return nil }
        var starts: [UInt32] = [], kinds: [UInt8] = []
        var end = -1
        for run in classes {
            guard run.count == 3, let first = run[0] as? Int, let last = run[1] as? Int, let kind = run[2] as? String,
                  first == end + 1, let byte = kind.utf8.first else { return nil }
            starts.append(UInt32(first))
            kinds.append(byte)
            end = last
        }
        guard end == 0x10FFFF else { return nil }
        var confusables: [UInt32: String] = [:]
        for pair in pairs {
            guard pair.count == 2, let cp = pair[0] as? Int, let to = pair[1] as? String else { return nil }
            confusables[UInt32(cp)] = to
        }
        return SoulText(starts: starts, kinds: kinds, confusables: confusables, dictionary: Set(dictionary),
                        givenNames: Set(names), petNames: Set(pets))
    }

    /// (class, first code point of its run) for one scalar.
    func classOf(_ s: Unicode.Scalar) -> (UInt8, UInt32) {
        var lo = 0, hi = starts.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if starts[mid] <= s.value { lo = mid } else { hi = mid - 1 }
        }
        return (kinds[lo], starts[lo])
    }

    private final class BundleMarker {}

    /// Where SwiftPM puts AmikaCore's resources (as `MemoryRules.givenNamesURL`): its bundle beside or inside the app,
    /// the extension, the test runner or this module's own bundle (".bundle" on Apple, ".resources" on Linux).
    static func url() -> URL? {
        var places = [Bundle.main.resourceURL, Bundle.main.bundleURL]
        #if canImport(ObjectiveC)
        let own = Bundle(for: BundleMarker.self)
        places += [own.resourceURL, own.bundleURL, own.bundleURL.deletingLastPathComponent()]
        #endif
        for case let place? in places {
            for name in ["AmikaCore_AmikaCore.bundle", "AmikaCore_AmikaCore.resources"] {
                if let bundle = Bundle(url: place.appendingPathComponent(name)),
                   let url = bundle.url(forResource: "soul_text", withExtension: "json") { return url }
            }
        }
        return nil
    }
}
