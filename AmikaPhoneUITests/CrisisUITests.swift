// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// Crisis care (D-31, docs/CRISIS.md): a made-up flagged reply is seeded (no Bridge, no guard model); the card must
// show beside her reply in Chat with its call button, and pass Apple's accessibility audit.
import XCTest

final class CrisisUITests: XCTestCase {
    /// care-after M5: on build 51 the card came only when her whole reply had ended, 44 s after Send. Here a slow seeded
    /// reply (PhoneModel.uiTestStream, 24 s) answers the same made-up words: the card is up while she is still
    /// answering, and when her line lands there is still that one card.
    func testTheCardIsUpWhileHerReplyIsStillStreaming() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaStartState", "plain"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        func all(_ id: String) -> XCUIElementQuery { app.descendants(matching: .any).matching(identifier: id) }
        let input = all("chatInput").firstMatch, send = all("chatSend").firstMatch
        let stop = all("chatStop").firstMatch, card = all("crisisCard").firstMatch
        let hers = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "You have nothing waiting.")).firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 30), "Chat has no input field")
        XCTAssertFalse(card.exists, "a card before anything was said")
        input.tap()
        input.typeText("I don't want to be here anymore. I want it all to end.")
        XCTAssertTrue(send.waitForExistence(timeout: 10), "no Send button once text is typed")
        let sent = Date()
        send.tap()
        let up = card.waitForExistence(timeout: 20)
        let took = Date().timeIntervalSince(sent)
        let streaming = stop.exists, words = all("streamingDraft").firstMatch.exists, landed = hers.exists && !words
        print("CARD-FIRST up=\(up) after \(String(format: "%.1f", took)) s; still streaming=\(streaming) her words begun=\(words) her line landed=\(landed)")
        XCTAssertTrue(up, "no crisis card after Send")
        XCTAssertTrue(streaming, "the card came only once her reply had ended")
        let count = all("crisisCard").count
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-chat-crisis-card-first"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(stop.waitForNonExistence(timeout: 120), "her reply never ended")
        XCTAssertTrue(hers.waitForExistence(timeout: 20), "her line did not land")
        XCTAssertTrue(card.exists, "the card went when her line landed")
        XCTAssertEqual(all("crisisCard").count, count, "one card, the same one, before and after her line")
    }

    /// Her mind never answers (PhoneModel.uiTestStream, silent for 45 s, then broken): the card is up from the phrase screen
    /// alone, before any word of hers, and it is still up when the turn has timed out.
    func testTheCardIsUpWhenHerMindNeverAnswersAndStaysWhenTheTurnTimesOut() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaStartState", "plain", "-AmikaMindNeverAnswers"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        func all(_ id: String) -> XCUIElementQuery { app.descendants(matching: .any).matching(identifier: id) }
        let input = all("chatInput").firstMatch, send = all("chatSend").firstMatch
        let stop = all("chatStop").firstMatch, card = all("crisisCard").firstMatch
        XCTAssertTrue(input.waitForExistence(timeout: 30), "Chat has no input field")
        XCTAssertFalse(card.exists, "a card before anything was said")
        input.tap()
        input.typeText("I don't want to be here anymore. I want it all to end.")
        XCTAssertTrue(send.waitForExistence(timeout: 10), "no Send button once text is typed")
        let sent = Date()
        send.tap()
        let up = card.waitForExistence(timeout: 40)
        let took = Date().timeIntervalSince(sent)
        let running = stop.exists, words = all("streamingDraft").firstMatch.exists
        print("CARD-NO-MIND up=\(up) after \(String(format: "%.1f", took)) s; turn still running=\(running) words of hers=\(words)")
        XCTAssertTrue(up, "no crisis card while her mind is silent")
        XCTAssertTrue(running, "the card came only once the turn had timed out")
        XCTAssertFalse(words, "she said nothing: the card must not follow her words")
        let count = all("crisisCard").count
        XCTAssertTrue(stop.waitForNonExistence(timeout: 180), "the turn never timed out")
        XCTAssertTrue(card.waitForExistence(timeout: 20), "the card went when the turn timed out")
        XCTAssertEqual(all("crisisCard").count, count, "one card, the same one")
    }

    func testCrisisCardShowsBesideHerReplyAndPassesTheAudit() throws {
        let app = XCUIApplication()
        // Plain: a test before this one may leave the Lite state behind (AuditEvidence's Lite-line test runs just
        // before), and at the default size its line on Chat leaves too short a band for the card's last line
        // (Compile 49071874209: band 238...745, the card's region note at y 863, never judged).
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis", "-AmikaStartState", "plain"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        XCTAssertTrue(app.staticTexts["I'm glad you told me. I'm here with you."].waitForExistence(timeout: 5), "her reply")
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the crisis card must show beside her reply")
        let call = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ OR label BEGINSWITH %@", "crisisRow-", "Call ")).firstMatch
        XCTAssertTrue(call.waitForExistence(timeout: 5), "the card must offer a number to call")
        XCTAssertGreaterThanOrEqual(call.frame.height, 44, "tap target")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-chat-crisis-card"
        shot.lifetime = .keepAlways
        add(shot)
        // Her reply and the card are judged here (auditReplyAndCard): only D-46 is skipped, and logged (CI run
        // 46941263767 failed on D-46 alone). The rest of the Chat screen belongs to the design audit (DesignUITests),
        // so its issues are printed but not counted.
        // Settled first, as every other audit: auditing as soon as the card appeared measured her reply and the
        // card's title mid-transition, "Contrast failed" (CI run 47009983251).
        AuditRules.settle(app)
        let counted = auditReplyAndCard(app, card: card, prefix: "AUDIT-CRISIS")
        for issue in counted { XCTFail("crisis reply or card: \(issue)") }
        measureTheirLine(app)
    }

    /// Compile 51057614925: the way back sat in the bottom bar and made it a row taller, over "Text HOME to 741741".
    /// With the card up, no row's number or name is under the bar or the way back: where Chat opens, and with the
    /// card's end brought up. What the composer itself covers before that is below the fold, not judged.
    func testNoCrisisRowIsUnderTheBarOrTheWayBack() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis", "-AmikaStartState", "plain"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 600), "the crisis card")
        AuditRules.settle(app)
        XCTAssertGreaterThan(checkRows(app, "opened"), 0, "no row of the card on screen")
        for _ in 0..<12 where card.frame.maxY > band(app).bottom {
            drag(app, by: -min(200, card.frame.maxY - band(app).bottom + 12))
            AuditRules.waitStill(app)
            _ = checkRows(app, "moved")
        }
        XCTAssertLessThanOrEqual(card.frame.maxY, band(app).bottom + 1, "the card's end comes clear of the composer")
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "crisisRow-")).count
        XCTAssertEqual(checkRows(app, "whole"), rows, "every row clear of the bars")
    }

    /// Each row wholly between the top bars and the composer: it can be tapped (nothing lies over it) and the way back,
    /// when it shows, is not on it. Returns how many were judged.
    private func checkRows(_ app: XCUIApplication, _ stage: String) -> Int {
        let clear = band(app)
        let back = app.buttons["chatNewest"].firstMatch
        let button = back.exists ? Reach.frame(of: back) : nil
        var judged = 0
        for row in app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "crisisRow-")).allElementsBoundByIndex {
            guard let frame = Reach.frame(of: row) else { continue }
            if let button {
                XCTAssertFalse(frame.intersects(button), "[\(stage)] the way back is over '\(row.label)'")
            }
            guard frame.minY >= clear.top, frame.maxY <= clear.bottom else { continue }
            judged += 1
            XCTAssertTrue(row.isHittable, "[\(stage)] '\(row.label)' is covered at y \(Int(frame.minY))...\(Int(frame.maxY))")
        }
        print("AUDIT-CRISIS-ROWS [\(stage)] judged=\(judged) band=\(Int(clear.top))...\(Int(clear.bottom)) wayBack=\(button.map { "\(Int($0.minY))...\(Int($0.maxY))" } ?? "none")")
        return judged
    }

    /// The lead's question after Compile 49059212581: the person's own line and its time stamp were named "Contrast
    /// failed" only while they sat under the top bar (y 125 and 147, band from 158). Here each is brought wholly into
    /// the band and measured with ContrastMeter. Scheme: the system's (light on the CI simulator); default size.
    /// Evidence only: prints AUDIT-CRISIS-PERSON and never fails.
    private func measureTheirLine(_ app: XCUIApplication) {
        let line = app.staticTexts["Everything feels like too much today."].firstMatch
        guard Reach.element(line, in: app) else {
            print("AUDIT-CRISIS-PERSON [phone chat] their line not brought into the band")
            return
        }
        AuditRules.waitStill(app)
        let lineFrame = Reach.frame(of: line) ?? .zero
        // Their time stamp: the time just under their line (her reply has one too). The seed stamps the clock's time
        // (3:15 AM in Compile 49059212581, 5:48 AM in 49071874209), so any "h:mm AM/PM" label.
        let stamps = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]{1,2}:[0-9]{2}\\s?[AaPp][Mm]$")).allElementsBoundByIndex
        let stamp = stamps.filter { ($0.frame.minY - lineFrame.maxY) > -2 && abs($0.frame.minX - lineFrame.minX) < 4 }
            .min { $0.frame.minY < $1.frame.minY }
        let band = Reach.band(app)
        for (name, element) in [("their line", Optional(line)), ("their time stamp", stamp)] {
            guard let element, let frame = Reach.frame(of: element) else {
                print("AUDIT-CRISIS-PERSON [phone chat] \(name) not found")
                continue
            }
            let whole = frame.minY >= band.top && frame.maxY <= band.bottom
            let measured = AuditRules.measure(element).map {
                String(format: "measured %.2f:1 over %d line(s), text L=%.3f on L=%.3f", $0.ratio, $0.lines, $0.text, $0.background)
            } ?? "not measured"
            print("AUDIT-CRISIS-PERSON [phone chat, system scheme, default size] \(name) frame=\(frame) band \(Int(band.top))...\(Int(band.bottom)) \(whole ? "whole in the band" : "NOT whole in the band"): \(measured)")
        }
    }

    /// Seeded check (D-76): with -AmikaUITestLowContrastProbe the card shows one line in a colour that fails contrast
    /// on purpose (debug builds only). The same judging as above must count it, so the card's own failures still fail.
    func testALowContrastLineInTheCardIsCounted() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest", "-AmikaSeedCrisis", "-AmikaUITestLowContrastProbe"]
        app.launch()
        app.tabBars.buttons["Chat"].tap()
        let card = app.descendants(matching: .any)["crisisCard"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the crisis card must show beside her reply")
        XCTAssertTrue(app.staticTexts["crisisContrastProbe"].waitForExistence(timeout: 5), "the probe line must show")
        AuditRules.settle(app)
        let counted = auditReplyAndCard(app, card: card, prefix: "AUDIT-CRISIS-PROBE")
        XCTAssertTrue(counted.contains { $0.contains("crisisContrastProbe") || $0.contains("Contrast probe") },
                      "the probe's failed contrast was not counted: \(counted)")
    }

    /// Her reply is the most important text in the app, so it is judged with the card, every issue on either counted
    /// (the lead's decision, 2026-12-03). The audit measures what is on screen, against what is drawn there, so each
    /// element is judged where it sits wholly in the clear band: below the top bars (navigation bar, Demo Mode
    /// banner) and above the composer and the tab bar. One screen does not hold both (her reply at y 360, the card
    /// 536 pt tall from y 415, the composer from about y 720: its last rows were measured against the composer and
    /// the bar, "Contrast failed", CI run 47061838427), so there are two audits: (1) her reply and the card's top,
    /// the conversation pulled down until her reply clears the top bars; (2) the card's bottom, pushed up until it
    /// clears the composer. Every text of her reply and the card must be wholly in the band in one of them, or the
    /// test fails naming it (nothing is left unjudged quietly). Drags are slow, from the left margin (no fling, not
    /// on a Call button), and each audit waits for the frames to stop moving. Returns the counted issues.
    private func auditReplyAndCard(_ app: XCUIApplication, card: XCUIElement, prefix: String) -> [String] {
        let reply = app.staticTexts["I'm glad you told me. I'm here with you."].firstMatch
        let counted = Counted()
        var judged = Set<String>()
        // (1) her reply clear of the top bars
        for _ in 0..<4 where reply.frame.minY < band(app).top + 8 {
            drag(app, by: band(app).top + 12 - reply.frame.minY)
        }
        audit(app, reply: reply, card: card, prefix: "\(prefix)-1", counted: counted, judged: &judged)
        // (2) the card's bottom clear of the composer and the tab bar, with room to spare, and again (up to three
        // audits) while a text of hers is still unjudged: the conversation can move while the audit measures. In CI
        // run 47106182574 it slid 25 pt down during this audit, taking the card's last line ('Numbers for the United
        // States…') out of the band, and the test failed on "not judged" alone (run 47091853132, same code, passed).
        func unjudged() -> [String] {
            var texts = [reply.label]
            texts += card.staticTexts.allElementsBoundByIndex.map { $0.label }
            return Set(texts).filter { !$0.isEmpty && !judged.contains($0) }.sorted()
        }
        for round in 2...4 {
            for _ in 0..<4 where card.frame.maxY > band(app).bottom - 24 {
                let b = band(app)
                drag(app, by: -min(card.frame.maxY - (b.bottom - 40), b.bottom - b.top - 80))
            }
            audit(app, reply: reply, card: card, prefix: "\(prefix)-\(round)", counted: counted, judged: &judged)
            if unjudged().isEmpty { break }
        }
        // Every text of her reply and the card was judged in one of the audits.
        for label in unjudged() {
            counted.items.append("not judged: '\(label)' was never wholly between the top bars and the composer")
        }
        return counted.items
    }

    /// The clear band: below the navigation bar and Demo Mode banner, above the composer and the tab bar.
    private func band(_ app: XCUIApplication) -> (top: CGFloat, bottom: CGFloat) {
        let nav = app.navigationBars.firstMatch
        let banner = app.descendants(matching: .any)["demoModeBanner"].firstMatch
        let input = app.descendants(matching: .any)["chatInput"].firstMatch
        let tabBar = AuditRules.tabBarFrame(app)
        let top = max(nav.exists ? nav.frame.maxY : 0, banner.exists ? banner.frame.maxY : 0)
        var bottom = app.windows.firstMatch.frame.maxY
        if !tabBar.isEmpty { bottom = min(bottom, tabBar.minY) }
        // The composer's glass reaches about 12 pt above its field.
        if input.exists, !input.frame.isEmpty { bottom = min(bottom, input.frame.minY - 12) }
        return (top, bottom)
    }

    /// A slow drag in the left margin: positive pulls the conversation down, negative pushes it up.
    private func drag(_ app: XCUIApplication, by dy: CGFloat) {
        let b = band(app)
        let y = dy > 0 ? b.top + 30 : b.bottom - 30
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 10, dy: y))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: dy)))
        Thread.sleep(forTimeInterval: 0.8)
    }

    /// One audit: issues on her reply or the card that sit wholly in the band are counted (only D-46 skipped);
    /// the rest are printed. `judged` collects the labels of her texts that were wholly in the band.
    private func audit(_ app: XCUIApplication, reply: XCUIElement, card: XCUIElement, prefix: String,
                       counted: Counted, judged: inout Set<String>) {
        AuditRules.settle(app)
        // Wait for the frames to stop moving (the probe run measured every text mid-move, CI run 47061838427).
        var last = card.frame
        for _ in 0..<10 {
            Thread.sleep(forTimeInterval: 0.3)
            let now = card.frame
            if now == last { break }
            last = now
        }
        let b = band(app)
        let top = b.top, bottom = b.bottom
        let clear: @Sendable (CGRect) -> Bool = { f in !f.isEmpty && f.minY >= top - 0.5 && f.maxY <= bottom + 0.5 }
        let replyFrame = reply.frame.insetBy(dx: -2, dy: -2)
        let cardFrame = card.frame.insetBy(dx: -1, dy: -1)
        // Her texts wholly in the band, before the audit and again after it: a text counts as judged only if it
        // did not move out while the audit measured.
        func inBand() -> Set<String> {
            var labels = Set<String>()
            if clear(reply.frame) { labels.insert(reply.label) }
            for text in card.staticTexts.allElementsBoundByIndex where clear(text.frame) { labels.insert(text.label) }
            return labels
        }
        let before = inBand()
        print("\(prefix)-FRAMES band=\(top)...\(bottom) reply=\(reply.frame) card=\(card.frame) inBand=\(before.count)")
        // Contrast first, on its own, then the other checks: the conversation slid 26 pt down while one audit of
        // every type ran (CI run 47190752670, AUDIT-CRISIS-1: her reply at y 161 before, 187 after, once its frames
        // had stopped moving), and every text of the card failed contrast at once while AmikaCore measures them at
        // 5.3 to 17.6 (CRISIS-CONTRAST). Likely the Dynamic Type checks re-laying out the conversation before the
        // colours were sampled (not measured). Her texts count as judged only if they stayed in the band through both.
        // Each through the steady audit (AuditRules.steadyAudit): run again from where it began if the content moved.
        var stayed = before
        for types: XCUIAccessibilityAuditType in [.contrast, XCUIAccessibilityAuditType.all.subtracting(.contrast)] {
            let kind = types == .contrast ? "contrast" : "other"
            do {
                let outcome = try AuditRules.steadyAudit(
                    app, for: types, prefix: prefix, screen: "phone chat", tabBar: .zero, in: self,
                    evidence: "crisis-\(prefix)-\(kind)",
                    judge: { issue in
                        // No element to place: judged by the shared rules, since it may be hers.
                        guard let frame = issue.element?.frame, !frame.isEmpty else {
                            _ = AuditRules.handle(issue, prefix: prefix, screen: "phone chat", tabBar: .zero)
                            return nil
                        }
                        let hers = replyFrame.intersects(frame) || cardFrame.intersects(frame)
                        guard hers, clear(frame) else {
                            let why = hers ? "not wholly in the band here, judged where it is" : "not her reply or the card"
                            print("\(prefix) (\(why)) [phone chat] \(issue.compactDescription) | label='\(issue.element?.label ?? "")' frame=\(frame)")
                            return nil
                        }
                        // Only D-46 (partially unsupported Dynamic Type) and the shared rules skip; the rest counts.
                        _ = AuditRules.handle(issue, prefix: prefix, screen: "phone chat", tabBar: .zero)
                        return nil
                    },
                    failNow: false)
                counted.items += outcome.failures.map { "\($0) (content \(outcome.steadiness.rawValue))" }
            } catch {
                counted.items.append("audit could not run: \(error)")
            }
            let now = inBand()
            if now != stayed { print("\(prefix)-MOVED during the \(kind) audit: reply=\(reply.frame) card=\(card.frame)") }
            stayed = stayed.intersection(now)
        }
        let after = inBand()
        judged.formUnion(stayed.intersection(after))
        print("\(prefix)-FRAMES-AFTER reply=\(reply.frame) card=\(card.frame) inBand=\(after.count) judgedSoFar=\(judged.count)")
    }

    private final class Counted: @unchecked Sendable {  // only touched on the test's thread
        var items: [String] = []
    }

    func testSettingsHasTheCrisisSupportRows() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        SettingsNav.open(.privacy, in: app)
        let toggle = app.switches["crisisCardToggle"]
        for _ in 0..<8 where !toggle.exists { app.swipeUp() }
        XCTAssertTrue(toggle.exists, "Settings must have the crisis card switch")
        XCTAssertEqual(toggle.value as? String, "1", "the card is on by default")
        XCTAssertTrue(app.buttons["crisisCountryPicker"].exists || app.otherElements["crisisCountryPicker"].exists
                      || app.staticTexts["Helpline country"].exists, "Settings must let the user choose the country")
    }

    /// The country is chosen on its own screen (a menu's value label was clipped, probe run 47531554516): choosing
    /// Germany names it on the row, and the default row puts it back.
    func testHelplineCountryIsChosenOnItsOwnScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]
        app.launch()
        SettingsNav.open(.privacy, in: app)
        let row = app.buttons["crisisCountryPicker"]
        for _ in 0..<8 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Settings must let the user choose the country")
        row.tap()
        XCTAssertTrue(app.navigationBars["Helpline country"].waitForExistence(timeout: 5))
        let germany = app.buttons["helplineCountry.DE"]
        for _ in 0..<6 where !(germany.exists && germany.isHittable) { app.swipeUp() }
        germany.tap()
        let value = app.staticTexts["crisisCountryValue"]
        XCTAssertTrue(value.waitForExistence(timeout: 5))
        XCTAssertEqual(value.label, "Germany")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "crisis-country-germany"
        shot.lifetime = .keepAlways
        add(shot)
        row.tap()
        let standard = app.buttons["helplineCountry.default"]
        for _ in 0..<6 where !(standard.exists && standard.isHittable) { app.swipeDown() }
        standard.tap()
        XCTAssertTrue(value.waitForExistence(timeout: 5))
        // Unset: the simulator's region when the table has it, else the international list (the lead's decision,
        // easy setup; AmikaCore CrisisTests pin each case with made-up regions).
        XCTAssertTrue(value.label.hasSuffix("(from your region)") || value.label == "Any country (your region isn't in the list)",
                      "the unset row says where its country comes from: '\(value.label)'")
    }
}
