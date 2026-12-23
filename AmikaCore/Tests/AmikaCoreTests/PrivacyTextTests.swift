import Foundation
import Testing
@testable import AmikaCore

/// HIG pass (hig-audit finding 4, App Review 5.1.1): the privacy policy is reachable inside the app. PRIVACY.md is
/// bundled and read as plain paragraphs: its source-file comments go, and each table row reads as labelled lines.
@Suite("Privacy policy screen: PRIVACY.md as plain paragraphs")
struct PrivacyTextTests {
    @Test func sourceCommentsGo() {
        let md = "# Privacy\n\n- **Nothing** leaves. <!-- made/up/File.swift -->\n"
        #expect(PrivacyText.paragraphs(md) == [
            .init(text: "Privacy", heading: true),
            .init(text: "• Nothing leaves.", heading: false),
        ])
    }

    @Test func eachTableRowReadsAsLabelledLines() {
        let md = """
        ## On your iPhone

        | Data | Where it lives | How long | How to delete |
        |---|---|---|---|
        | Made-up notes | iPhone: `notes.json` | 7 days | Delete All | <!-- made/up/Notes.swift -->
        """
        #expect(PrivacyText.paragraphs(md) == [
            .init(text: "On your iPhone", heading: true),
            .init(text: "Made-up notes\nWhere it lives: iPhone: notes.json\nHow long: 7 days\nHow to delete: Delete All",
                  heading: false),
        ])
    }

    @Test func noFileSaysSo() {
        #expect(PrivacyText.paragraphs(nil) == [.init(text: PrivacyText.missing, heading: false)])
    }

    /// The repository's own policy reads whole: its sections, no comment, no table mark.
    @Test func theRepositorysPolicyReads() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../PRIVACY.md")
        let paragraphs = PrivacyText.paragraphs(try String(contentsOf: url, encoding: .utf8))
        let headings = paragraphs.filter(\.heading).map(\.text)
        for heading in ["Privacy", "What leaves your iPhone", "On your iPhone and Watch", "Delete All", "If you pair a Mac"] {
            #expect(headings.contains(heading), "\(heading)")
        }
        let all = paragraphs.map(\.text).joined(separator: "\n")
        #expect(!all.contains("<!--") && !all.contains("-->") && !all.contains("|---") && !all.contains("| "))
        #expect(all.contains("Where it lives: "))
    }

    /// The first-run disclaimer offers it beside the terms, which stay as they are (TECH-11: AI disclosed at first run).
    @Test func theDisclaimerOffersItAndKeepsTheTerms() {
        #expect(OnboardingText.privacyLink == "Read the privacy policy")
        #expect(OnboardingText.terms.first == "Amika is an AI. She is not a human, a therapist or a doctor.")
        #expect(OnboardingText.terms.contains("Nothing she says is medical advice."))
    }

    /// The app bundles the file, the disclaimer opens the screen, and the screen reads the bundled file.
    @Test func theAppBundlesItAndTheDisclaimerOpensIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../..")
        let project = try String(contentsOf: root.appendingPathComponent("project.yml"), encoding: .utf8)
        #expect(project.contains("- path: PRIVACY.md"))
        let onboarding = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Onboarding/OnboardingViews.swift"),
                                    encoding: .utf8)
        let disclaimer = try #require(onboarding.components(separatedBy: "private struct DisclaimerStep").last)
            .components(separatedBy: "// MARK:").first ?? ""
        #expect(disclaimer.contains("PrivacyPolicyScreen()"))
        #expect(disclaimer.contains("\"onboardingPrivacy\""))
        let screen = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Views/PrivacyPolicyScreen.swift"),
                                encoding: .utf8)
        #expect(screen.contains("forResource: \"PRIVACY\", withExtension: \"md\""))
        #expect(screen.contains("PrivacyText.paragraphs("))
    }
}
