import Foundation
import Testing
@testable import AmikaCore

@Suite("Privacy Policy row: the project's PRIVACY.md on the public repository (store-ready step 3)")
struct PrivacyPolicyTests {
    @Test func theLinkIsTheRepositorysPrivacyFileOverHTTPS() {
        let url = PrivacyPolicy.url
        #expect(url.scheme == "https")
        #expect(url.host == "github.com")
        #expect(url.path == "/nubi305/amika-watch/blob/HEAD/PRIVACY.md")
        #expect(url.lastPathComponent == PrivacyPolicy.file)
    }

    @Test func theFileItOpensIsAtTheRepositorysRoot() throws {
        // AmikaCore/Tests/AmikaCoreTests/<this file>: four levels up is the repository's root.
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        let policy = root.appendingPathComponent(PrivacyPolicy.file)
        let text = try String(contentsOf: policy, encoding: .utf8)
        #expect(text.contains("Privacy"), "PRIVACY.md at \(policy.path) does not read as a privacy policy")
    }

    @Test func theRowSaysWhatItIs() {
        #expect(PrivacyPolicy.title == "Privacy Policy")
        #expect(PrivacyPolicy.footer.contains("Safari"))
    }
}
