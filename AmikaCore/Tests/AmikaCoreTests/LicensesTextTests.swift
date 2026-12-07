import Foundation
import Testing
@testable import AmikaCore

@Suite("Licenses screen: THIRD_PARTY_NOTICES.md as plain paragraphs")
struct LicensesTextTests {
    @Test func headingsLoseTheirMarksAndFencesGo() {
        let md = "# Third-party notices\n\n## Made-up kit\n\n```\nMIT License\n\nCopyright (c) 2026 Made Up\n```\n"
        #expect(LicensesText.paragraphs(md) == [
            .init(text: "Third-party notices", heading: true),
            .init(text: "Made-up kit", heading: true),
            .init(text: "MIT License", heading: false),
            .init(text: "Copyright (c) 2026 Made Up", heading: false),
        ])
    }

    @Test func wrappedLinesJoinAndEachListItemStartsItsOwnLine() {
        let md = "Prose wrapped\nat a hundred and twenty.\n\n- One item\n  that wraps.\n- Two"
        #expect(LicensesText.paragraphs(md) == [
            .init(text: "Prose wrapped at a hundred and twenty.", heading: false),
            .init(text: "• One item that wraps.\n• Two", heading: false),
        ])
    }

    @Test func noFileSaysSo() {
        #expect(LicensesText.paragraphs(nil) == [.init(text: LicensesText.missing, heading: false)])
    }

    /// The repository's own file reads as paragraphs, every component the apps ship among them.
    @Test func theRepositorysNoticesRead() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../THIRD_PARTY_NOTICES.md")
        let paragraphs = LicensesText.paragraphs(try String(contentsOf: url, encoding: .utf8))
        let all = paragraphs.map(\.text).joined(separator: "\n")
        for name in ["llama.cpp", "FluidAudio", "Kokoro", "Silero VAD", "bge-small-en-v1.5", "Given names list"] {
            #expect(all.contains(name), "\(name)")
        }
        #expect(!all.contains("```") && !all.contains("\n## "))
    }
}
