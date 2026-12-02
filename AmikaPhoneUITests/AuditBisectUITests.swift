// TEMPORARY (removed once the cause is found): runs Apple's audit with one design modifier off at a time
// (-AmikaBisect, Shared/AmikaDesign.swift AmikaBisect) and logs what each variant flags. Never fails.
import XCTest

final class AuditBisectUITests: XCTestCase {
    private let variants = ["all", "", "noScreenBg", "noHidden", "noEdge", "noBg", "noProminence", "noMinimize",
                            "noTheme", "noTint", "noScheme", "noDemo", "noLock", "noFont", "noChipFixed",
                            "noPrimaryStyle", "noRowStyle"]

    func testBisectAudit() {
        for variant in variants {
            let app = XCUIApplication()
            app.launchArguments = ["-AmikaBisect", variant.isEmpty ? "" : variant]
            app.launch()
            for tab in ["Amika", "Camera", "Settings"] {
                let button = app.tabBars.buttons[tab]
                guard button.waitForExistence(timeout: 10) else { print("AUDIT-BISECT [\(variant)][\(tab)] no tab"); continue }
                button.tap()
                var count = 0
                try? app.performAccessibilityAudit { issue in
                    count += 1
                    let e = issue.element
                    print("AUDIT-BISECT [\(variant)][\(tab)] \(issue.compactDescription) | '\(e?.label ?? "")' frame=\(e?.frame ?? .zero)")
                    return true
                }
                print("AUDIT-BISECT [\(variant)][\(tab)] total=\(count)")
            }
            app.terminate()
        }
    }
}
