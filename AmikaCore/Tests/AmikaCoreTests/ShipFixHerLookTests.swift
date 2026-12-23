import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/ship-fix.md 5: her art's row is under Settings → Appearance, first in the group, and nowhere else;
/// the first-day walk asserts it there. Source pins: the Settings screens are Apple-only.
@Suite("ship-fix 5: her look is under Appearance, first in the group")
struct ShipFixHerLookTests {
    private func group(_ name: String, in source: String) throws -> Substring {
        let start = try #require(source.range(of: "            case .\(name):\n"))
        let rest = source[start.upperBound...]
        let end = rest.range(of: "            case .")?.lowerBound ?? rest.range(of: "\n            }")?.lowerBound ?? rest.endIndex
        return rest[..<end]
    }

    @Test("Appearance opens with her look; no other group holds it")
    func firstUnderAppearance() throws {
        let source = try AppReviewRound5FixTests.source("AmikaPhone/Views/SettingsGroupViews.swift")
        let appearance = try group("appearance", in: source)
        let firstLine = appearance.split(separator: "\n").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        #expect(firstLine.hasPrefix("HerLookSettingsSection()"))
        #expect(source.components(separatedBy: "HerLookSettingsSection()").count == 2, "her look's section is drawn once")
        #expect(!(try group("mind", in: source)).contains("HerLook"))
    }

    @Test("The first-day walk asserts the row under Appearance, above Theme, and imports from there")
    func theWalkAssertsIt() throws {
        let test = try AppReviewRound5FixTests.source("AmikaPhoneUITests/FirstDayUITests.swift")
        let start = try #require(test.range(of: "shot(\"look-home-before\")"))
        let end = try #require(test.range(of: "Remove Downloaded Art -> ", range: start.upperBound..<test.endIndex))
        let walk = test[start.upperBound..<end.lowerBound]
        #expect(walk.contains("SettingsNav.open(.appearance, in: app)"))
        #expect(!walk.contains("SettingsNav.open(.mind"))
        #expect(walk.contains("firstRow.frame.minY >= theme.frame.minY"))
        #expect(walk.contains("miss(\"her look\", expected: \"her art's row first in Appearance, above Theme\""))
        #expect(!test.contains("the row is under Settings → Her Mind"))
    }
}
