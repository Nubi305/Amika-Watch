// TEMPORARY (removed once the cause is found): runs Apple's audit with one design modifier off at a time
// (-AmikaBisect, Shared/AmikaDesign.swift AmikaBisect) and logs what each variant flags. Never fails.
import XCTest

final class AuditBisectUITests: XCTestCase {
    private let variants = ["", "noPet", "noShimmer", "noPet,noShimmer", "all,noPet,noShimmer"]

    /// The lead's decisive experiment: stock SwiftUI rows, alone and inside a TabView.
    func testPlainSwiftUIAudit() {
        for (name, args) in [("plain", ["-AmikaAuditPlain"]), ("plainTabs", ["-AmikaAuditPlain", "-AmikaAuditPlainTabs"])] {
            let app = XCUIApplication()
            app.launchArguments = args
            app.launch()
            _ = app.navigationBars["Eyes"].waitForExistence(timeout: 10)
            try? app.performAccessibilityAudit { issue in
                let e = issue.element
                print("AUDIT-PLAIN [\(name)] \(issue.compactDescription) | '\(e?.label ?? "")' frame=\(e?.frame ?? .zero) | \(issue.detailedDescription)")
                return true
            }
            print("AUDIT-PLAIN [\(name)] done")
            app.terminate()
        }
    }

    func testBisectAudit() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaBisect", variant.isEmpty ? "" : variant]
            app.launch()
            for tab in ["Amika", "Camera", "Settings"] {
                let button = app.tabBars.buttons[tab]
                guard button.waitForExistence(timeout: 10) else { print("AUDIT-BISECT [\(variant)][\(tab)] no tab"); continue }
                button.tap()
                try? app.performAccessibilityAudit { issue in
                    let e = issue.element
                    print("AUDIT-BISECT [\(variant)][\(tab)] \(issue.compactDescription) | '\(e?.label ?? "")' frame=\(e?.frame ?? .zero)")
                    return true
                }
                print("AUDIT-BISECT [\(variant)][\(tab)] done")
            }
            app.terminate()
        }
    }
}
