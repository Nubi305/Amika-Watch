import Foundation
import Testing
@testable import AmikaCore

/// crisis-reach's "one gate" (docs/MEANING.md): meaning gives way only to the gate the crisis screen marks, so the app's
/// meaning encoder must be built on that screen's own gate. CrisisScreen's inits default to a fresh gate; a second
/// gate anywhere in the app would let meaning run beside a screening without giving way. These fail if one appears.
@Suite("Meaning vectors share the crisis screen's one gate")
struct MeaningOneGateTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    /// Every folder that goes into an app target or the core library.
    static let appFolders = ["AmikaPhone", "AmikaWatch", "AmikaMac", "AmikaWidgets", "AmikaComplication", "AmikaVoiceKit",
                             "Shared", "AmikaCore/Sources"]

    static func swiftFiles() -> [(path: String, text: String)] {
        var out: [(String, String)] = []
        for folder in appFolders {
            let base = root.appendingPathComponent(folder)
            guard let walk = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in walk where url.pathExtension == "swift" {
                let rel = String(url.path.dropFirst(root.path.count + 1))
                if let text = try? String(contentsOf: url, encoding: .utf8) { out.append((rel, text)) }
            }
        }
        return out
    }

    /// The code of a line, comments left out.
    static func code(_ line: Substring) -> Substring { line.range(of: "//").map { line[..<$0.lowerBound] } ?? line }

    @Test func theRankerForAScreenIsBuiltOnThatScreensOwnGate() throws {
        let (first, fixture) = try tinyMeaning()
        let screenURL = try meaningFixtureURL("crisis_screen/tiny", "bin")
        let factors = try meaningFixtureURL("meaning/tiny_factors", "bin")
        let follows = MeaningFollowsScreen { model, gate in
            try MeaningEncoder(model: model, screenFile: screenURL, factors: factors, expectedSHA256: fixture.factors_sha256,
                               gate: gate)
        }
        let screen = CrisisScreen(model: first.model)  // its own default gate, as PhoneCrisisScreen.shared has
        let near = try #require(follows.near(for: screen))
        #expect(near.encoder.gate === screen.gate)
        #expect(near.encoder.model === screen.loadedModel)
        let other = CrisisScreen(model: first.model)
        #expect(other.gate !== screen.gate)  // each screen made without one gets its own: the app must pass the screen's
        #expect(try #require(follows.near(for: other)).encoder.gate === other.gate)
        #expect(follows.near(for: CrisisScreen(model: nil)) == nil)  // no model read: word ranking
    }

    @Test func theAppBuildsMeaningOnlyFromTheSharedScreen() throws {
        let phone = try String(contentsOf: Self.root.appendingPathComponent("AmikaPhone/Services/PhoneMeaning.swift"),
                               encoding: .utf8)
        #expect(phone.contains("follows.near(for: PhoneCrisisScreen.shared)"))
        #expect(phone.contains("factors: factors, gate: gate)"))  // the gate handed over by the screen, nothing else
        var encoders: [String] = [], gates: [String] = []
        for (path, text) in Self.swiftFiles() {
            for (n, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let code = Self.code(line)
                if code.contains("MeaningEncoder(") { encoders.append("\(path):\(n + 1)") }
                let makesGate = code.contains("ScreenFirstGate()") || code.contains("ScreenFirstGate.init(")
                if makesGate, !path.hasSuffix("/CrisisScreen.swift") { gates.append("\(path):\(n + 1)") }
            }
        }
        #expect(encoders.allSatisfy { $0.hasPrefix("AmikaPhone/Services/PhoneMeaning.swift:") }, "\(encoders)")
        #expect(encoders.count == 1, "\(encoders)")
        #expect(gates.isEmpty, "a second ScreenFirstGate: \(gates)")
    }
}
