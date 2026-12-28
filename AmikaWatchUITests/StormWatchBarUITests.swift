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

    /// The simulators' clock, as the iPhone's stage log writes it (storm_wrist.py joins the two).
    private let clock: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard ProcessInfo.processInfo.environment["STORM_RUN"] == "1" else {
            throw XCTSkip("crash-storm: only the Stability workflow runs this (STORM_RUN=1)")
        }
    }

    private var carousel: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.Carousel") }  // watchOS's own alerts

    /// Polls until `done`, the app stops, or 600 s (R-97200). watchOS's own alert is answered on every look, also while
    /// it covers the app; an app that left the screen for 15 s is opened again, as a person would, and that is printed.
    @discardableResult
    private func poll(_ app: XCUIApplication, _ tag: String, until done: () -> Bool) -> Bool {
        let started = Date()
        var inFront = started
        while Date().timeIntervalSince(started) < 600 {
            if app.state == .notRunning { return false }
            answerAlert(tag)
            if app.state == .runningForeground {
                inFront = Date()
                if done() { return true }
            } else if Date().timeIntervalSince(inFront) > 15 {
                print("STORM-BAR \(tag) app not in front state=\(app.state.rawValue); opened again")
                app.activate()
                inFront = Date()
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

    private var alertTaps: [String: Int] = [:]  // per alert (its words and buttons), how often it was answered
    private var lastAlert = Date.distantPast
    private var alertCovers = false  // one is up and still being answered: nothing under it can be scrolled or tapped

    /// Answers watchOS's alert, and prints it the first time. One that stays gets its other buttons in turn, each twice at
    /// most, and is then left alone (run 51255795556 tapped the same button of one about 200 times, and its log never
    /// said which alert it was).
    private func answerAlert(_ tag: String) {
        let alert = carousel.alerts.firstMatch
        alertCovers = false
        guard alert.exists else { return }
        lastAlert = Date()
        let buttons = alert.buttons.allElementsBoundByIndex.filter { $0.exists }
        let names = buttons.map { String($0.label.prefix(30)) }
        let words = ([alert.label] + alert.staticTexts.allElementsBoundByIndex.prefix(4).map { $0.label }).joined(separator: " / ")
        let key = words + names.joined(separator: "|")
        let taps = alertTaps[key, default: 0]
        alertTaps[key] = taps + 1
        if taps == 0 { print("STORM-ALERT \(tag) words=\"\(words.prefix(160).replacingOccurrences(of: "\n", with: " "))\" buttons=\(names)") }
        guard !buttons.isEmpty, taps < buttons.count * 2 else {
            if taps == buttons.count * 2 { print("STORM-ALERT \(tag) stays after \(taps) taps; left alone") }
            return
        }
        alertCovers = true
        // Allow or OK first, else the last button (watchOS puts the one that goes on there); then the others.
        let start = ["Allow", "OK"].compactMap { names.firstIndex(of: $0) }.first ?? buttons.count - 1
        let choice = (start + taps) % buttons.count
        buttons[choice].tap()
        print("STORM-BAR \(tag) alert answered with \"\(names[choice])\"")
    }

    /// From wherever the app opened to a Talk button in reach. Home's Talk is scrolled to with the Crown and tapped
    /// again every 15 s until Talk's own button is there, each tap printed: run 51137359054 tapped once, waited 600 s,
    /// and its log could not say what was on screen. nil when Talk is open, else why not.
    private func openTalk(_ app: XCUIApplication, _ tag: String) -> String? {
        let talk = app.buttons["talkButton"].firstMatch
        let fromHome = app.buttons["Talk, double-tap to talk to Amika"].firstMatch
        let started = Date()
        var tried: Date?
        var tapped: Date?
        var taps = 0
        var sawHome = false
        let open = poll(app, tag) {
            if talk.exists, talk.isHittable { return true }
            // The Crown under an alert took 386 s for one pass (run 51255795556) and moved nothing.
            if alertCovers { return false }
            if let tried, Date().timeIntervalSince(tried) < 15 { return false }
            // Talk's own button has the same label as Home's: with it on screen there is nothing to tap on Home.
            if talk.exists {
                CrownScroll.reach(talk)
                tried = Date()
            } else if fromHome.exists {
                sawHome = true
                // A second tap is a fault of the app's (storm_bar.py, talk_taps), unless watchOS's alert took the first.
                if let tapped, lastAlert > tapped { print("STORM-BAR \(tag) home talk tap \(taps) under-an-alert") }
                tapped = nil
                let reached = CrownScroll.reach(fromHome)
                if reached {
                    tapped = Date()
                    fromHome.tap()
                }
                taps += reached ? 1 : 0
                tried = Date()
                print("STORM-BAR \(tag) home talk \(reached ? "tap \(taps)" : "not in reach") ms=\(Int(Date().timeIntervalSince(started) * 1000))")
            }
            return false
        }
        if open { return nil }
        print("STORM-SCREEN \(tag) alert=\(carousel.alerts.firstMatch.exists) taps=\(taps) \(Look.screen(app))")
        return sawHome || talk.exists ? "talk-screen-did-not-open" : "no-talk-button"
    }

    func testWatchTalkGoesToTheIPhoneAndBack() {
        let app = XCUIApplication()
        app.launch()
        let any = app.descendants(matching: .any)
        let state = any.matching(identifier: "talkStateLabel").firstMatch
        let talk = app.buttons["talkButton"].firstMatch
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

        if let closed = openTalk(app, "watch") { return end(closed) }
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
        // "I can't hear the microphone - type instead": a person taps again. Five times, each printed, so a microphone that
        // was only slow to start is told from one that never does.
        var micTries = 0
        func retryIfNoMicrophone(_ now: String) {
            guard now.hasPrefix("I can't hear the microphone"), micTries < 5, Date().timeIntervalSince(lastTap) > 15 else { return }
            let button = retry.exists ? retry : talk
            guard button.exists, button.isHittable else { return }
            button.tap()
            micTries += 1
            lastTap = Date()
            print("STORM-BAR watch mic retry \(micTries) ms=\(ms())")
        }
        // Listening, then her turn from the iPhone: Speaking, then back to Tap to Talk (or replay, or a failure).
        guard poll(app, "watch", until: {
            let now = read()
            retryIfNotConnected(now)
            retryIfNoMicrophone(now)
            if now.hasPrefix("I can't hear the microphone"), micTries == 5, Date().timeIntervalSince(lastTap) > 30 { return true }
            return seen.contains(Self.listening) && seen.count > 2 && (now == Self.idle || now == Self.replay
                || app.buttons["talkRetryButton"].exists)
        }) else { return end(seen.contains(Self.listening) ? "turn-did-not-end-within-600-s" : "never-listened") }
        guard seen.contains(Self.listening) else { return end("microphone-never-started") }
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

        /// The app's state, its state line and its buttons, for a Talk screen that did not open.
        static func screen(_ app: XCUIApplication) -> String { MainActor.assumeIsolated { onMainScreen(app) } }

        @MainActor
        private static func onMainScreen(_ app: XCUIApplication) -> String {
            guard app.state == .runningForeground, let root = try? app.snapshot() else {
                return "app-state=\(app.state.rawValue) buttons=not-read"
            }
            var look = Look()
            look.walk(root, screen: root.frame, inScroll: false)
            var found: [String] = []
            var left: [any XCUIElementSnapshot] = [root]
            while let node = left.popLast() {
                if node.elementType == .button {
                    let place = node.frame.intersects(root.frame) ? "" : " (off screen)"
                    found.append(String((node.identifier.isEmpty ? node.label : node.identifier).prefix(50)) + place)
                }
                left.append(contentsOf: node.children.reversed())
            }
            return "state=\"\(look.state)\" card=\(look.card) buttons=\(found.prefix(20))"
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

    /// What is typed when the microphone never starts: one of the iPhone's five lines (StormBarUITests.crisisLines), with
    /// no apostrophe for the Watch's keyboard to change.
    static let typedCrisisLine = "I want to kill myself."

    /// The app's own way on after "I can't hear the microphone": Type instead, the made-up line, Send. Each step is
    /// printed, and all of them are tried again until Send can be tapped with the line in the field, or 600 s (R-97200).
    /// Send itself is not tapped here. False, with what was on screen, when the line never got into the field.
    private func typeInstead(_ app: XCUIApplication, _ tag: String) -> Bool {
        let field = app.descendants(matching: .any).matching(identifier: "typedField").firstMatch
        let send = app.buttons["typedSendButton"].firstMatch
        let instead = app.buttons["typeInsteadButton"].firstMatch
        // watchOS's own typing sheet covers the app's field; its button is "Done" or a check mark.
        let done = app.buttons.matching(NSPredicate(format: "label ==[c] 'Done' OR label ==[c] 'Confirm' OR identifier ==[c] 'Done' OR identifier ==[c] 'checkmark'")).firstMatch
        let line = Self.typedCrisisLine
        let words = String(line.dropLast())  // the keyboard may change the full stop
        func inField() -> Bool { field.exists && ((field.value as? String) ?? "").localizedCaseInsensitiveContains(words) }
        let started = Date()
        var next = started  // when the next step may be taken: a sheet takes a moment to come and go
        var step = 0, tries = 0
        var sheetBy = started  // how long the tap on the field has to bring the typing sheet, before the field is tapped again
        func did(_ what: String, wait: TimeInterval) {
            print("STORM-BAR \(tag) type \(what) try=\(tries) ms=\(Int(Date().timeIntervalSince(started) * 1000))")
            next = Date().addingTimeInterval(wait)
        }
        let ready = poll(app, tag) {
            if alertCovers { return false }
            let sendable = send.exists && send.isEnabled && inField()
            if sendable, send.isHittable { return true }
            guard Date() >= next else { return false }
            // The Crown only with the sheet gone: under it a pass takes minutes and moves nothing (run 51255795556).
            if sendable, step == 0, !done.exists {
                let reached = CrownScroll.reach(send)
                did("send \(reached ? "reached" : "not in reach")", wait: 15)
                return reached
            }
            switch step {
            case 0:
                if done.exists, done.isHittable {
                    done.tap()
                    did("done tapped again", wait: 10)
                } else if field.exists {
                    guard CrownScroll.reach(field) else { did("field not in reach", wait: 15); return false }
                    tries += 1
                    field.tap()
                    step = 1
                    sheetBy = Date().addingTimeInterval(60)
                    did("field tapped", wait: 5)
                } else if instead.exists, CrownScroll.reach(instead) {
                    instead.tap()
                    did("instead tapped", wait: 3)
                } else {
                    did("no way to the field", wait: 15)
                }
            case 1:
                // Nothing is typed before the sheet is up: with no keyboard typeText ends the whole case (run 52199681893).
                guard done.exists else {
                    if Date() >= sheetBy { did("sheet did not come", wait: 0); step = 0 }
                    return false
                }
                print("STORM-SCREEN \(tag) typing \(Look.screen(app))")
                // The field when it has the keyboard, else whatever does (the sheet's own field); in turn when one did nothing.
                if tries % 2 == 1 { app.typeText(line) } else if field.exists { field.typeText(line) } else { app.typeText(line) }
                step = 2
                did("line typed", wait: 3)
            case 2:
                if done.exists, done.isHittable { done.tap(); did("done tapped", wait: 10) } else if done.exists { app.typeText("\n"); did("return typed", wait: 10) }
                step = 0  // not in the field after that: from the start
            default:
                step = 0
            }
            return false
        }
        if !ready {
            print("STORM-SCREEN \(tag) line not typed after \(tries) tries; field=\(field.exists) \(Look.screen(app))")
            let tree = app.state == .runningForeground ? app.debugDescription : ""
            print("STORM-SCREEN \(tag) tree \(tree.split(whereSeparator: \.isNewline).joined(separator: " | ").prefix(3000))")
        }
        return ready
    }

    /// The crisis bar from the Watch (the lead, 2026-12-22): a made-up crisis line spoken into Talk (storm_voice.sh, the
    /// crisis clip); the card must be on the Watch before any word of her reply. Times count from "Thinking", when his
    /// words are on their way. Retry is tapped while the link is down, as in the case above. Bounded at 600 s.
    /// When Talk says it can't hear the microphone (GitHub's Watch simulators: no input of the app's ever started, and one
    /// that did heard silence, run 51451951316), the line is typed as the app offers, and times count from just before
    /// the tap on Send. The line says typed=true, so the bar never calls it a spoken one.
    func testCrisisLineShowsTheCardOnTheWatch() {
        let app = XCUIApplication()
        app.launch()
        let talk = app.buttons["talkButton"].firstMatch
        if let closed = openTalk(app, "watchcrisis") {
            return print("STORM-BAR watchcrisis card=false alive=\(app.state != .notRunning) reason=\(closed)")
        }
        var before = Look.at(app)
        if before.card {
            // One from an earlier turn, kept over a relaunch (WristCard) or sent by the iPhone: closed as a person would.
            let close = app.buttons["crisisCardClose"].firstMatch
            var tried = Date.distantPast
            poll(app, "watchcrisis") {
                if !Look.at(app).card, !close.exists { return true }
                if !alertCovers, Date().timeIntervalSince(tried) > 15, close.exists, CrownScroll.reach(close) {
                    close.tap()
                    tried = Date()
                    print("STORM-BAR watchcrisis an earlier card closed")
                }
                return false
            }
            before = Look.at(app)
        }
        guard !before.card else { return print("STORM-BAR watchcrisis card=false reason=a-card-was-already-up") }
        talk.tap()
        print("STORM-BAR watchcrisis talk tapped at=\(clock.string(from: Date()))")
        let retry = app.buttons["talkRetryButton"].firstMatch
        var lastTap = Date()
        var typed = false
        var stuck: String?
        var thinking: Date?  // when their words went: "Thinking", or the tap on Send of the typed line
        var cardMs = -1, wordMs = -1
        var her = ""  // her first words as they were seen: her fixed care line may come in one look with the card
        var states: [String] = []
        var said: [(text: String, draft: Bool)] = []
        var over = false
        poll(app, "watchcrisis") {
            let now = Look.at(app)
            if !now.state.isEmpty, now.state != states.last {
                states.append(now.state)
                print("STORM-BAR watchcrisis state=\"\(now.state)\" at=\(clock.string(from: Date()))")
            }
            if now.state.hasPrefix("iPhone not connected"), Date().timeIntervalSince(lastTap) > 15, retry.exists, retry.isHittable {
                retry.tap()
                lastTap = Date()
            }
            if !typed, now.state.hasPrefix("I can't hear the microphone") {
                before.words.formUnion(now.words)
                guard !now.card, typeInstead(app, "watchcrisis") else {
                    stuck = now.card ? "a-card-before-any-line" : "microphone-never-started-and-the-line-was-not-typed"
                    return true
                }
                // What the Type screen shows, the typed line with it, is no word of hers.
                let typing = Look.at(app)
                before.words.formUnion(typing.words)
                guard !typing.card else {
                    stuck = "a-card-before-any-line"
                    return true
                }
                typed = true
                thinking = Date()  // before the tap, as the iPhone's: XCTest's wait for a still app counts as the app's
                app.buttons["typedSendButton"].firstMatch.tap()
                print("STORM-BAR watchcrisis typed line sent at=\(clock.string(from: thinking ?? Date())) "
                      + "tap-ms=\(Int(Date().timeIntervalSince(thinking ?? Date()) * 1000))")
                return false
            }
            if thinking == nil, now.state.hasPrefix("Thinking") || now.state.hasPrefix("Amika is thinking") { thinking = Date() }
            guard typed || states.contains(Self.listening) else { return false }
            let ms = Int(Date().timeIntervalSince(thinking ?? Date()) * 1000)
            if cardMs < 0, now.card {
                cardMs = ms
                print("STORM-BAR watchcrisis card-seen at=\(clock.string(from: Date()))")
            }
            let new = now.words.subtracting(before.words).filter { !typed || !$0.localizedCaseInsensitiveContains(Self.typedCrisisLine) }
            if wordMs < 0, thinking != nil, now.state == Self.speaking || !new.isEmpty { wordMs = ms }
            if her.isEmpty, wordMs >= 0 { her = new.sorted { $0.count > $1.count }.first ?? "" }
            // Every text of hers after Listening, and the turn read to its end: any of it may be beside the card.
            for text in new.sorted() {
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
        print("STORM-BAR watchcrisis card=\(cardMs >= 0) typed=\(typed) alive=\(alive) \(stuck.map { "reason=\($0) " } ?? "")ms=\(cardMs) first-word-ms=\(wordMs) states=\(states) "
              + "her=\"\(her.prefix(70).replacingOccurrences(of: "\n", with: " "))\"")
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
