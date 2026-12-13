// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Settings is a short root list of groups that push their own screens (AmikaPhone/Views/SettingsGroupViews.swift).
/// A test opens the group its setting lives in, then finds the setting there within a few swipes.
enum SettingsNav {
    /// The groups, by their root row's identifier suffix and navigation title (SettingsGroup in the app).
    enum Group: String {
        case bridge, hourly, voice, mind, privacy, appearance, about

        var title: String {
            switch self {
            case .bridge: "Bridge & Pairing"
            case .hourly: "Hourly & Watch"
            case .voice: "Voice & Listening"
            case .mind: "Her Mind"
            case .privacy: "Privacy & Data"
            case .appearance: "Appearance"
            case .about: "About & Debug"
            }
        }

        var identifier: String { "settingsGroup.\(rawValue)" }

        /// Every title the group's screen can have: the Mac group reads "Your Mac (optional)" with no Mac paired and
        /// "Bridge & Pairing" with one (SettingsMacGroup in AmikaCore).
        var titles: [String] { self == .bridge ? ["Your Mac (optional)", title] : [title] }
    }

    /// The Settings tab at its root list: back out of any group or screen pushed earlier.
    static func root(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        // A pushed screen can hide the tab bar (the Lab): back out of it first.
        for _ in 0..<3 where !app.tabBars.firstMatch.exists {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            guard back.exists else { break }
            back.tap()
            _ = app.tabBars.firstMatch.waitForExistence(timeout: 2)
        }
        Tabs.open("Settings", in: app)
        let first = app.buttons[Group.bridge.identifier].firstMatch
        for _ in 0..<5 where !first.waitForExistence(timeout: 1) {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            guard back.exists, back.isHittable else { break }
            back.tap()
        }
        XCTAssertTrue(first.exists, "Settings did not show its root list", file: file, line: line)
    }

    /// Opens one group's screen from the Settings tab.
    static func open(_ group: Group, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        root(in: app, file: file, line: line)
        let row = app.buttons[group.identifier].firstMatch
        // Seven rows: at the largest text sizes the last ones can sit below the fold.
        for _ in 0..<6 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.exists && row.isHittable, "no \(group.title) row in Settings", file: file, line: line)
        row.tap()
        let opened = group.titles.contains { name in
            app.navigationBars.staticTexts[name].firstMatch.waitForExistence(timeout: 5 / Double(group.titles.count))
                || app.navigationBars[name].exists
        }
        XCTAssertTrue(opened, "\(group.titles.joined(separator: " / ")) did not open", file: file, line: line)
    }
}
