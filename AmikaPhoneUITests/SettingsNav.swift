// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Settings is a short root list of groups that push their own screens (AmikaPhone/Views/SettingsGroupViews.swift).
/// A test opens the group its setting lives in, then finds the setting there within a few swipes.
enum SettingsNav {
    /// The groups, by their root row's identifier suffix and navigation title (SettingsGroup in the app).
    enum Group: String, CaseIterable {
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
        // Compile 51238146493: the tab was tapped, and 600 s later Settings had still not shown its list. What is there
        // instead is printed, and the tab is tapped again (on Settings already, that changes nothing); bounded.
        if !first.exists {
            state(app, "Settings' list not shown after its tab was tapped")
            let started = Date()
            var taps = 0
            while !first.waitForExistence(timeout: 5), Date().timeIntervalSince(started) < 600 {
                let tab = app.tabBars.buttons["Settings"].firstMatch
                if tab.exists, tab.isHittable { tab.tap(); taps += 1 }
            }
            state(app, "after \(taps) more tap(s) and \(Int(Date().timeIntervalSince(started))) s, list shown=\(first.exists)")
        }
        XCTAssertTrue(first.exists, "Settings did not show its root list", file: file, line: line)
    }

    /// What is on the screen, in one line of the run's log ("MEASURE " passes compile.yml's filter).
    private static func state(_ app: XCUIApplication, _ when: String) {
        let tabs = app.tabBars.buttons.allElementsBoundByIndex.map { "\($0.label)\($0.isSelected ? " (selected)" : "")" }
        let bars = app.navigationBars.allElementsBoundByIndex.map { $0.identifier }
        let texts = app.staticTexts.allElementsBoundByIndex.prefix(12).map { String($0.label.prefix(40)) }
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        print("MEASURE settings-nav \(when): app state \(app.state.rawValue), tabs \(tabs), bars \(bars), "
            + "alerts \(app.alerts.count), sheets \(app.sheets.count), system alert \(system.exists ? system.label : "none"), texts \(texts)")
    }

    /// Opens one group's screen from the Settings tab.
    static func open(_ group: Group, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        root(in: app, file: file, line: line)
        let row = app.buttons[group.identifier].firstMatch
        // Seven rows: at the largest text sizes some sit below the fold. Short drags either way (Reach), not swipes up:
        // nightly 49032989540 lost rows 3 and 4 above the top bar after six swipes up.
        let reached = Reach.element(row, in: app, below: { below(group, in: app) })
        if !reached { describe(app, looking: group) }
        XCTAssertTrue(reached, "no \(group.title) row in Settings", file: file, line: line)
        guard reached else { return }
        row.tap()
        let opened = group.titles.contains { name in
            app.navigationBars.staticTexts[name].firstMatch.waitForExistence(timeout: 5 / Double(group.titles.count))
                || app.navigationBars[name].exists
        }
        XCTAssertTrue(opened, "\(group.titles.joined(separator: " / ")) did not open", file: file, line: line)
    }

    /// Whether `group` lies below the root rows in the hierarchy now (true), above them (false), or neither is known.
    private static func below(_ group: Group, in app: XCUIApplication) -> Bool? {
        let shown = MainActor.assumeIsolated { shownOnMain(app) }
        let order = Group.allCases.map { $0.identifier }
        let indices = shown.compactMap { order.firstIndex(of: $0) }
        guard let target = order.firstIndex(of: group.identifier), let first = indices.min(), let last = indices.max()
        else { return nil }
        return target > last ? true : target < first ? false : nil
    }

    @MainActor
    private static func shownOnMain(_ app: XCUIApplication) -> [String] {
        guard let root = try? app.snapshot() else { return [] }
        var ids: [String] = []
        var stack = [root]
        while let node = stack.popLast() {
            if node.identifier.hasPrefix("settingsGroup.") { ids.append(node.identifier) }
            stack.append(contentsOf: node.children)
        }
        return ids
    }

    /// What the root showed when a row was not reached (the lead's ask after nightly 49032989540, F-ci-133's lesson:
    /// say where things are before adding waits): every row's label, frame and hittability, the list, the bars and
    /// the banners above the tab, and a screenshot.
    static func describe(_ app: XCUIApplication, looking group: Group) {
        let b = Reach.band(app)
        print("SETTINGS-NAV \(group.identifier) not reached; band y \(Int(b.top))...\(Int(b.bottom))")
        for g in Group.allCases {
            let row = app.buttons[g.identifier].firstMatch
            if let f = Reach.frame(of: row) {
                print("SETTINGS-NAV row \(g.identifier) label='\(row.label)' frame=\(f) hittable=\(row.exists && row.isHittable)")
            } else {
                print("SETTINGS-NAV row \(g.identifier) not in the hierarchy")
            }
        }
        for (name, list) in [("collectionView", app.collectionViews.firstMatch), ("table", app.tables.firstMatch)] {
            if let f = Reach.frame(of: list) { print("SETTINGS-NAV list (\(name)) frame=\(f)") }
        }
        for (name, element) in [("navigationBar", app.navigationBars.firstMatch), ("tabBar", app.tabBars.firstMatch),
                                ("liteBannerLine", app.staticTexts["liteBannerLine"].firstMatch),
                                ("liteBannerDownload", app.buttons["liteBannerDownload"].firstMatch),
                                ("demoModeBanner", app.descendants(matching: .any)["demoModeBanner"].firstMatch)] {
            print("SETTINGS-NAV \(name) " + (Reach.frame(of: element).map { "frame=\($0)" } ?? "absent"))
        }
        LiteLineReport.log(app, screen: "Settings root, \(group.identifier) not reached")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "settings-nav-\(group.rawValue)-not-reached"
        shot.lifetime = .keepAlways
        XCTContext.runActivity(named: "Settings root when \(group.identifier) was not reached") { $0.add(shot) }
    }
}
