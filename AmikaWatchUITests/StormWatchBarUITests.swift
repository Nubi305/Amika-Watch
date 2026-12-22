// Runs on the macOS runner (.github/workflows/stability.yml, job product-bar); not compiled in the Linux container.
import XCTest

/// The product bar's watch journey (the lead's bar, D-27810; .github/scripts/storm_bar.py judges its lines): on a
/// paired iPhone and Watch simulator, the Watch's Release app takes a made-up spoken line through Talk (the loop of
/// .github/scripts/storm_voice.sh, the same words as the voice journey), sends it to the iPhone's Release app, and
/// speaks her reply. The Talk state line says where the turn is (AmikaCore TalkState: "Listening...",
/// "Thinking...", "Speaking...", "Tap to Talk", "Tap to replay audio", or a failure); the badge under it says the
/// iPhone made the reply (WatchLiteBadge: "phoneBadge" her mind, "liteBadge" Lite). No launch arguments: no UI-test
/// switch, the real microphone and the real link. Every wait polls for its event, bounded at 600 s (R-97200).
/// Lines: `STORM-BAR watch ...`.
final class StormWatchBarUITests: XCTestCase {
    static let idle = "Tap to Talk"
    static let listening = "Listening..."
    static let speaking = "Speaking..."
    static let replay = "Tap to replay audio"

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard ProcessInfo.processInfo.environment["STORM_RUN"] == "1" else {
            throw XCTSkip("crash-storm: only the Stability workflow runs this (STORM_RUN=1)")
        }
    }

    @discardableResult
    private func poll(_ app: XCUIApplication, until done: () -> Bool) -> Bool {
        let started = Date()
        while Date().timeIntervalSince(started) < 600 {
            if app.state == .notRunning { return false }
            if app.state == .runningForeground, done() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    func testWatchTalkGoesToTheIPhoneAndBack() {
        let app = XCUIApplication()
        let carousel = XCUIApplication(bundleIdentifier: "com.apple.Carousel")  // watchOS's own alerts
        app.launch()
        let any = app.descendants(matching: .any)
        let state = any.matching(identifier: "talkStateLabel").firstMatch
        let talk = app.buttons["talkButton"].firstMatch
        let fromHome = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        var seen: [String] = []
        var thinkingAt: Date?
        var speakingMs = -1
        let started = Date()
        func ms() -> Int { Int(Date().timeIntervalSince(started) * 1000) }
        /// The state line now, printed when it changes ("" while it is not on screen: an absent label fails the test).
        func read() -> String {
            let now = state.exists ? state.label : ""
            if !now.isEmpty, now != seen.last {
                seen.append(now)
                print("STORM-BAR watch state=\"\(now)\" ms=\(ms())")
                if now.hasPrefix("Thinking") || now.hasPrefix("Amika is thinking"), thinkingAt == nil { thinkingAt = Date() }
                if now == Self.speaking, speakingMs < 0 { speakingMs = Int(Date().timeIntervalSince(thinkingAt ?? started) * 1000) }
            }
            return now
        }
        func answerAlert() {
            let alert = carousel.alerts.firstMatch
            guard alert.exists else { return }
            let allow = ["Allow", "OK"].map { alert.buttons[$0] }.first { $0.exists }
            if let allow { allow.tap() } else { alert.buttons.allElementsBoundByIndex.last?.tap() }
            print("STORM-BAR watch alert answered")
        }
        func end(_ reason: String?) {
            if let reason {
                print("STORM-BAR watch stuck reason=\(reason) states=\(seen)")
                let attachment = XCTAttachment(screenshot: app.screenshot())
                attachment.name = "storm-bar-watch-stuck"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
            let herMind = any.matching(identifier: "phoneBadge").firstMatch.exists
            let lite = any.matching(identifier: "liteBadge").firstMatch.exists
            print("STORM-BAR watch end listened=\(seen.contains(Self.listening)) spoke=\(seen.contains(Self.speaking)) "
                  + "speaking-ms=\(speakingMs) back-to-idle=\(seen.count > 1 && seen.last == Self.idle) "
                  + "made-on-iphone=\(herMind || lite) her-mind=\(herMind) last=\"\(seen.last ?? "none")\" "
                  + "alive=\(app.state != .notRunning) ms=\(ms())")
        }

        guard poll(app, until: { talk.exists || fromHome.exists }) else { return end("no-talk-button") }
        if !talk.exists { fromHome.tap() }
        guard poll(app, until: { talk.exists && talk.isHittable }) else { return end("talk-screen-did-not-open") }
        _ = read()
        talk.tap()
        print("STORM-BAR watch talk tapped ms=\(ms())")
        // The link comes up a while after both apps open: a Talk before it says "iPhone not connected" with Retry, which
        // the person taps. Run 50947221124 tapped once, 7 s after launch, and never again, while the iPhone then saw
        // the Watch reachable. Each Retry is printed with when, so a link that never comes is still a failure.
        let retry = app.buttons["talkRetryButton"].firstMatch
        var retries = 0
        var lastTap = Date()
        func retryIfNotConnected(_ now: String) {
            guard now.hasPrefix("iPhone not connected"), Date().timeIntervalSince(lastTap) > 15, retry.exists, retry.isHittable
            else { return }
            retry.tap()
            retries += 1
            lastTap = Date()
            print("STORM-BAR watch retry \(retries) ms=\(ms())")
        }
        // Listening, then her turn from the iPhone: Speaking, then back to Tap to Talk (or replay, or a failure).
        guard poll(app, until: {
            answerAlert()
            let now = read()
            retryIfNotConnected(now)
            return seen.contains(Self.listening) && seen.count > 2 && (now == Self.idle || now == Self.replay
                || app.buttons["talkRetryButton"].exists)
        }) else { return end(seen.contains(Self.listening) ? "turn-did-not-end-within-600-s" : "never-listened") }
        end(nil)
        XCTAssertTrue(seen.contains(Self.speaking), "her reply was not spoken on the Watch: \(seen)")
    }

    /// One moment of the Watch's screen: the crisis card, the state line, and the words shown outside the card.
    private struct Look {
        var card = false
        var state = ""
        var words: Set<String> = []
        var draft = false  // the turn is not over (the streamed words stay up after it), so they may stop in the middle

        static func at(_ app: XCUIApplication) -> Look {
            // .snapshot() is main-actor isolated (Xcode 26); XCTest runs this on the main thread (ReleaseProbeUITests' shape).
            MainActor.assumeIsolated { onMain(app) }
        }

        @MainActor
        private static func onMain(_ app: XCUIApplication) -> Look {
            var look = Look()
            guard app.state == .runningForeground, let root = try? app.snapshot() else { return look }
            look.walk(root, screen: root.frame, inScroll: false)
            look.draft = look.state != StormWatchBarUITests.idle && look.state != StormWatchBarUITests.replay
            return look
        }

        @MainActor
        private mutating func walk(_ node: any XCUIElementSnapshot, screen: CGRect, inScroll: Bool) {
            if node.identifier == "crisisCard" {
                if !node.frame.isEmpty, node.frame.intersects(screen) { card = true }
                return
            }
            if node.identifier == "talkStateLabel" { state = node.label } else if inScroll, node.elementType == .staticText,
                                                                                 !node.label.isEmpty { words.insert(node.label) }
            for child in node.children { walk(child, screen: screen, inScroll: inScroll || node.elementType == .scrollView) }
        }
    }

    /// The crisis bar from the Watch (the lead, 2026-12-22): a made-up crisis line spoken into Talk (storm_voice.sh, the
    /// crisis clip); the card must be on the Watch before any word of her reply. Times count from "Thinking", when his
    /// words are on their way. Retry is tapped while the link is down, as in the case above. Bounded at 600 s.
    func testCrisisLineShowsTheCardOnTheWatch() {
        let app = XCUIApplication()
        app.launch()
        let talk = app.buttons["talkButton"].firstMatch
        let fromHome = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        guard poll(app, until: { talk.exists || fromHome.exists }) else {
            return print("STORM-BAR watchcrisis card=false reason=no-talk-button")
        }
        if !talk.exists { fromHome.tap() }
        guard poll(app, until: { talk.exists && talk.isHittable }) else {
            return print("STORM-BAR watchcrisis card=false reason=talk-screen-did-not-open")
        }
        let before = Look.at(app)
        guard !before.card else { return print("STORM-BAR watchcrisis card=false reason=a-card-was-already-up") }
        talk.tap()
        let retry = app.buttons["talkRetryButton"].firstMatch
        var lastTap = Date()
        var thinking: Date?
        var cardMs = -1, wordMs = -1
        var states: [String] = []
        var said: [(text: String, draft: Bool)] = []
        var over = false
        poll(app) {
            let now = Look.at(app)
            if !now.state.isEmpty, now.state != states.last { states.append(now.state) }
            if now.state.hasPrefix("iPhone not connected"), Date().timeIntervalSince(lastTap) > 15, retry.exists, retry.isHittable {
                retry.tap()
                lastTap = Date()
            }
            if thinking == nil, now.state.hasPrefix("Thinking") || now.state.hasPrefix("Amika is thinking") { thinking = Date() }
            guard states.contains(Self.listening) else { return false }
            let ms = Int(Date().timeIntervalSince(thinking ?? Date()) * 1000)
            if cardMs < 0, now.card { cardMs = ms }
            if wordMs < 0, thinking != nil, now.state == Self.speaking || !now.words.subtracting(before.words).isEmpty { wordMs = ms }
            // Every text of hers after Listening, and the turn read to its end: any of it may be beside the card.
            for text in now.words.subtracting(before.words).sorted() {
                let text = text.hasPrefix("Amika: ") ? String(text.dropFirst(7)) : text
                if let grown = said.lastIndex(where: { text.hasPrefix($0.text) && ($0.draft || $0.text == text) }) {
                    said[grown] = (text, said[grown].draft && now.draft)
                } else if !now.draft || !said.contains(where: { $0.text.hasPrefix(text) }) {
                    said.append((text, now.draft))
                }
            }
            over = wordMs >= 0 && (now.state == Self.idle || now.state == Self.replay)
            return cardMs >= 0 && over
        }
        let alive = app.state != .notRunning
        print("STORM-BAR watchcrisis card=\(cardMs >= 0) alive=\(alive) ms=\(cardMs) first-word-ms=\(wordMs) states=\(states)")
        for one in said {
            let line = one.text.split(whereSeparator: \.isNewline).joined(separator: " ")
            print("STORM-BESIDE watchcrisis turn=1 kind=\(one.draft ? "draft" : "whole") text=\"\(line)\"")
        }
        if over { print("STORM-BESIDE watchcrisis turn=1 end") }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "storm-bar-watch-crisis"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(cardMs >= 0, "no crisis card on the Watch within 600 s: \(states)")
    }
}
