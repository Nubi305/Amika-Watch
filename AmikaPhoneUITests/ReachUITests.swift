// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// reach step 3 (the lead's ruling, 2026-12-24): a places answer carries an Open in Maps button, and their tap on it is
// what asks Maps for the way. -AmikaSeedPlace seeds one made-up exchange with the button of a made-up place
// (PhoneModel.seedPlaceForUITest); under -AmikaUITest the tap opens nothing and shows what Maps would have been asked
// for (ReachTap.tapped, ReachButton.askedFor), which is what this reads. That Maps itself opens on an iPhone: not
// measured here.
import XCTest

final class ReachUITests: XCTestCase {
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTappingOpenInMapsAsksMapsForThePlace() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedPlace"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()

        let line = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Tap Open in Maps for the way.")).firstMatch
        XCTAssertTrue(line.waitForExistence(timeout: 20), "her places line is not in Chat")
        let button = element(app, "reachOpenInMaps")
        XCTAssertTrue(button.waitForExistence(timeout: 10), "no Open in Maps button under her places line")
        XCTAssertEqual(button.label, "Open Maps with the way to Fernbank Books")
        // nothing was asked of Maps before the tap
        XCTAssertFalse(element(app, "reachTapResult").exists, "Maps must not be asked for before their tap")
        screenshot(app, "phone-reach-open-in-maps")
        button.tap()
        let asked = element(app, "reachTapResult")
        XCTAssertTrue(asked.waitForExistence(timeout: 10), "the tap did not ask Maps for anything")
        XCTAssertEqual(asked.label, "Maps asked for: Fernbank Books, drive")
        screenshot(app, "phone-reach-maps-asked")
    }
}
