// Runs on the macOS CI runner (compile.yml's probe); not compiled in the Linux container.
import XCTest
import UIKit
import AmikaCore

/// docs/briefs/first-day-qa.md: what a new person meets on day one, on the iPhone alone, with no Mac paired.
///
/// The walks here launch WITHOUT `-AmikaUITest` where they can: that argument answers the permission prompts for the
/// app, keeps it off her mind's path (PhoneModel.answerOnIPhone returns at once) and gives every typed turn a seeded
/// reply ("Hi! You have nothing waiting."), so a test under it never sees what a person sees. `-AmikaResetOnboarding`
/// is the fresh install (first run is off in the simulator without it); `-AmikaStartState lite` is a first run they
/// finished with Later and just this iPhone (AmikaCore UITestStartState).
///
/// A tester's file: it finds and reports, and fixes nothing. Every step prints an `AUDIT-FIRSTDAY` line (compile.yml
/// prints lines with AUDIT in them) with what was on screen, and takes a screenshot (`firstday-...`). A finding is
/// printed as `AUDIT-FIRSTDAY FAIL [step] expected: ... | actual: ...` and fails the test without stopping it, so one
/// run lists every finding of the walk. All data is made up (D-009, R-024: nothing here reads the date or the hour).
/// Waits poll for their event and give up at 600 s (R-97200); a short look is marked with why.
final class FirstDayUITests: XCTestCase {
    private static let largest = "UICTContentSizeCategoryAccessibilityXXXL"
    /// The line a person with no Mac gets when nothing on the iPhone can answer (AmikaCore NoMacText.line).
    private static let cannotAnswer = "I can't answer just now"

    override func setUp() {
        continueAfterFailure = true
    }

    // MARK: - Reporting

    private func say(_ words: String) {
        print("AUDIT-FIRSTDAY \(words)")
    }

    private func miss(_ step: String, expected: String, actual: String, file: StaticString = #filePath, line: UInt = #line) {
        print("AUDIT-FIRSTDAY FAIL [\(step)] expected: \(expected) | actual: \(actual)")
        XCTFail("[\(step)] expected: \(expected) | actual: \(actual)", file: file, line: line)
    }

    /// The whole screen, a system prompt over the app included. compile.yml prints 30 screenshots a run, the ones
    /// with "audit-" in their name first: `key` puts this one among them.
    private func shot(_ name: String, key: Bool = true) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = (key ? "audit-fd-" : "firstday-") + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Polls until `done` is true; gives up at 600 s (R-97200).
    @discardableResult
    private func wait(_ seconds: TimeInterval = 600, until done: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if done() { return true }
            Thread.sleep(forTimeInterval: 0.3)
        }
        return done()
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func labelled(_ app: XCUIApplication, _ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// Each element read from one snapshot of it: one that went away between the count and the read is left out
    /// (reading `.label` of a gone element ended test04 in run 50577062735).
    private func labels(_ query: XCUIElementQuery, most: Int = 40) -> [String] {
        let count = min(query.count, most)
        guard count > 0 else { return [] }
        return (0..<count).compactMap { index -> String? in
            let element = query.element(boundBy: index)
            return MainActor.assumeIsolated { Self.describedOnMain(element) }
        }
    }

    private func plainLabels(_ query: XCUIElementQuery) -> [String] {
        let count = min(query.count, 12)
        guard count > 0 else { return [] }
        return (0..<count).compactMap { index -> String? in
            let element = query.element(boundBy: index)
            return MainActor.assumeIsolated { Self.labelOnMain(element) }
        }
    }

    @MainActor
    private static func describedOnMain(_ element: XCUIElement) -> String? {
        guard let snapshot = try? element.snapshot() else { return nil }
        let value = (snapshot.value as? String).flatMap { $0.isEmpty ? nil : " =\($0.prefix(60))" } ?? ""
        let id = snapshot.identifier.isEmpty ? "" : " #\(snapshot.identifier)"
        return "'\(snapshot.label.prefix(160))'\(id)\(value)"
    }

    @MainActor
    private static func labelOnMain(_ element: XCUIElement) -> String? {
        guard let snapshot = try? element.snapshot() else { return nil }
        return snapshot.label
    }

    /// Everything a person can read and tap on this screen, for the log.
    private func describe(_ app: XCUIApplication, _ step: String) {
        say("[\(step)] texts=\(onScreen(app, .staticText))")
        say("[\(step)] buttons=\(onScreen(app, .button)) switches=\(onScreen(app, .switch)) fields=\(onScreen(app, .textField))")
    }

    /// Every element of one kind, read from one snapshot of the whole app: nothing can go away between the count and
    /// the read (a per-element read of a screen that was changing ended test07 in run 50596453632).
    private func onScreen(_ app: XCUIApplication, _ kind: XCUIElement.ElementType, most: Int = 40) -> [String] {
        MainActor.assumeIsolated { Self.seenOnMain(app, kind, most) }
    }

    @MainActor
    private static func seenOnMain(_ app: XCUIApplication, _ kind: XCUIElement.ElementType, _ most: Int) -> [String] {
        guard let root = try? app.snapshot() else { return ["(no snapshot)"] }
        var found: [String] = []
        var stack: [any XCUIElementSnapshot] = [root]
        while let node = stack.popLast(), found.count < most {
            if node.elementType == kind {
                let value = (node.value as? String).flatMap { $0.isEmpty ? nil : " =\($0.prefix(60))" } ?? ""
                let id = node.identifier.isEmpty ? "" : " #\(node.identifier)"
                found.append("'\(node.label.prefix(160))'\(id)\(value)")
            }
            stack.append(contentsOf: node.children.reversed())
        }
        return found
    }

    // MARK: - System prompts

    private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    /// A system prompt on screen now: its words and buttons are printed, a screenshot is kept, and it is answered as a
    /// person who wants the feature would (the first of the allowing buttons). Returns the prompt's words, or nil.
    private func answerSystemPrompt(_ step: String) -> String? {
        let alert = springboard.alerts.firstMatch
        guard alert.exists else { return nil }
        let words = plainLabels(alert.staticTexts).joined(separator: " | ")
        let buttons = plainLabels(alert.buttons)
        say("[\(step)] SYSTEM PROMPT '\(words)' buttons=\(buttons)")
        let name = step.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" }
        shot("prompt-" + String(name))
        for label in ["Allow", "Allow While Using App", "Allow Full Access", "Allow Once", "OK", "Continue"]
        where alert.buttons[label].exists {
            alert.buttons[label].tap()
            return words
        }
        if let last = buttons.last, alert.buttons[last].exists { alert.buttons[last].tap() }
        return words
    }

    // MARK: - Setup's steps

    private func titled(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "identifier == 'onboardingTitle' AND label == %@", title)).firstMatch
    }

    /// Waits for the step, takes its screenshot and prints what it shows. False (a finding) when it never came.
    private func step(_ app: XCUIApplication, _ title: String, _ name: String, shots: Bool = true) -> Bool {
        let heading = titled(app, title)
        var prompts: [String] = []
        let shown = wait(until: {
            if heading.exists { return true }
            if let prompt = answerSystemPrompt("setup before \(name)") { prompts.append(prompt) }
            return false
        })
        guard shown else {
            shot("setup-\(name)-never-came")
            describe(app, "setup \(name) never came")
            miss("setup \(name)", expected: "the step '\(title)' within 600 s", actual: "it never showed; see the log line above for what was on screen")
            return false
        }
        AuditRules.waitStill(app)
        if shots { shot("setup-\(name)", key: ["welcome", "mind", "watch", "try"].contains(name)) }
        let progress = app.staticTexts["onboardingProgress"].firstMatch
        say("[setup \(name)] progress='\(progress.exists ? progress.label : "none")' prompts before it=\(prompts)")
        describe(app, "setup \(name)")
        return true
    }

    /// Scrolls the control into reach and taps it. False when it is not there or cannot be reached.
    @discardableResult
    private func tap(_ app: XCUIApplication, _ id: String) -> Bool {
        let button = app.buttons[id].firstMatch
        guard button.exists else { return false }
        for _ in 0..<14 where !(button.exists && button.isHittable) { app.swipeUp() }
        guard button.exists, button.isHittable else { return false }
        button.tap()
        return true
    }

    /// One of the step's ways on, in the order given. A step with none of them is a dead end (a finding).
    private func go(_ app: XCUIApplication, _ name: String, _ ids: [String]) -> Bool {
        for id in ids where tap(app, id) {
            say("[setup \(name)] went on with #\(id)")
            return true
        }
        shot("setup-\(name)-dead-end")
        miss("setup \(name)", expected: "a way on (one of \(ids))", actual: "none could be reached: a dead end")
        return false
    }

    /// Setup from a fresh install to Home with no Mac: Later for her mind, Allow for each permission, just this iPhone,
    /// Say hi, the helpline country skipped, the defaults kept. `check` runs on each step once it is on screen.
    /// Returns false at the first step that never came or had no way on.
    private func walkSetup(_ app: XCUIApplication, shots: Bool, sayHi: Bool, check: (String) -> Void) -> Bool {
        guard step(app, "Meet Amika on your wrist", "welcome", shots: shots) else { return false }
        if !labelled(app, "Hi, I'm Amika").exists { miss("setup welcome", expected: "her greeting 'Hi, I'm Amika'", actual: "not on screen") }
        check("welcome")
        guard go(app, "welcome", ["onboardingNext"]) else { return false }

        guard step(app, "Before we start", "disclaimer", shots: shots) else { return false }
        check("disclaimer")
        guard go(app, "disclaimer", ["onboardingAgree"]) else { return false }

        guard step(app, "Her mind", "mind", shots: shots) else { return false }
        let download = app.buttons["onboardingMindDownload"].firstMatch
        if download.exists {
            say("[setup mind] Download offered: '\(download.label)' enabled=\(download.isEnabled); Later offered=\(app.buttons["onboardingMindLater"].exists); cellular switch=\(app.switches["onboardingMindCellular"].exists)")
        } else {
            say("[setup mind] no Download button: this build's manifest offers no mind, or she was chosen before")
        }
        check("mind")
        guard go(app, "mind", ["onboardingMindLater", "onboardingNext"]) else { return false }

        guard step(app, "Notifications", "notifications", shots: shots) else { return false }
        say("[setup notifications] Skip offered=\(app.buttons["onboardingSkip"].exists) Demo offered=\(app.buttons["onboardingDemo"].exists)")
        check("notifications")
        guard go(app, "notifications", ["onboardingAllow"]) else { return false }

        // The system's own prompt, when this launch asks for real, is answered inside step()'s wait and printed.
        guard step(app, "Microphone", "microphone", shots: shots) else { return false }
        check("microphone")
        guard go(app, "microphone", ["onboardingAllow", "onboardingSkip"]) else { return false }

        guard step(app, "Your Apple Watch", "watch", shots: shots) else { return false }
        let watch = app.staticTexts["onboardingWatchState"].firstMatch
        let action = app.buttons["onboardingWatchAction"].firstMatch
        say("[setup watch] state='\(watch.exists ? watch.label : "no line")' action='\(action.exists ? action.label : "none")'")
        if !watch.exists { miss("setup watch", expected: "one line saying where the Watch stands", actual: "no onboardingWatchState line") }
        check("watch")
        guard go(app, "watch", ["onboardingNext"]) else { return false }

        guard step(app, "Your Mac (optional)", "mac", shots: shots) else { return false }
        check("mac")
        guard go(app, "mac", ["onboardingJustPhone"]) else { return false }

        guard step(app, "Try her out", "try", shots: shots) else { return false }
        if sayHi {
            if tap(app, "onboardingTry-talk") {
                let reply = app.staticTexts["onboardingTryResult-talk"].firstMatch
                var prompts: [String] = []
                let came = wait(until: {
                    if reply.exists { return true }
                    if let prompt = answerSystemPrompt("setup say hi") { prompts.append(prompt) }
                    return false
                })
                AuditRules.waitStill(app)
                if shots { shot("setup-try-said-hi") }
                say("[setup try] Say hi -> '\(came ? reply.label : "nothing within 600 s")' prompts=\(prompts)")
                if !came {
                    miss("setup try", expected: "Say hi answers, or one plain line says what is missing", actual: "nothing showed within 600 s")
                } else if reply.label.contains("Mac") || reply.label.contains("Bridge") {
                    miss("setup try", expected: "no Mac or Bridge wording for a person with no Mac", actual: reply.label)
                }
            } else {
                miss("setup try", expected: "a Say hi button", actual: "onboardingTry-talk could not be reached")
            }
        }
        check("try")
        guard go(app, "try", ["onboardingNext"]) else { return false }

        guard step(app, "Your helpline country", "helpline", shots: shots) else { return false }
        let country = app.staticTexts["onboardingCrisisCountryValue"].firstMatch
        say("[setup helpline] shows '\(country.exists ? country.label : "no value")' Skip offered=\(app.buttons["onboardingSkip"].exists)")
        check("helpline")
        guard go(app, "helpline", ["onboardingSkip", "onboardingNext"]) else { return false }

        guard step(app, "Pick your defaults", "defaults", shots: shots) else { return false }
        check("defaults")
        guard go(app, "defaults", ["onboardingFinish"]) else { return false }

        let home = app.tabBars.buttons["Amika"]
        var prompts: [String] = []
        let landed = wait(until: {
            if home.exists { return true }
            if let prompt = answerSystemPrompt("setup finish") { prompts.append(prompt) }
            return false
        })
        if !landed {
            shot("setup-finish-never-landed")
            miss("setup finish", expected: "Home after Finish", actual: "no tab bar within 600 s")
            return false
        }
        AuditRules.waitStill(app)
        // A prompt that comes right after Finish, with no reason on screen, is printed too.
        if let prompt = answerSystemPrompt("home after setup") { prompts.append(prompt) }
        say("[setup finish] landed on Home; prompts=\(prompts)")
        return true
    }

    /// What Home says to a person who just finished setup.
    private func describeHome(_ app: XCUIApplication, _ name: String) {
        AuditRules.waitStill(app)
        shot(name)
        for id in ["liteBannerLine", "mindDownloadHome", "mindProgressLine", "homeHerLine", "demoModeBanner", "mindReadyNoticeHome"] {
            let item = element(app, id)
            if item.exists { say("[home] #\(id)='\(item.label.prefix(200))'") }
        }
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "setupLine-"))
        say("[home] setup rows=\(labels(rows))")
        describe(app, "home")
    }

    // MARK: - 1. Setup, as a person meets it (the system's own prompts, no Mac)

    func test01AFreshInstallWalksSetupToHomeWithNoMac() {
        let app = launch(["-AmikaResetOnboarding"])
        let finished = walkSetup(app, shots: true, sayHi: true) { _ in }
        guard finished else { return }
        describeHome(app, "home-after-setup")
        if labelled(app, "Demo Mode").exists {
            miss("home after setup", expected: "no Demo Mode for a person who chose just this iPhone", actual: "a Demo Mode line is on Home")
        }
        // The next launch goes straight to the app (nothing asks to set up again).
        app.terminate()
        let again = launch(["-AmikaOnboarding"])
        let home = again.tabBars.buttons["Amika"]
        let straight = wait(until: { home.exists || again.staticTexts["onboardingTitle"].exists })
        if !straight || again.staticTexts["onboardingTitle"].exists {
            shot("setup-shown-again")
            miss("relaunch after setup", expected: "Home", actual: "setup showed again, or nothing within 600 s")
        }
    }

    // MARK: - Chat

    /// Puts the keyboard away with its return key on an empty field (the field's submit ends typing). Not by a
    /// drag on the conversation: in run 50583291756 three drags down left the keyboard up, scrolled Chat to its top
    /// and pulled to refresh. True when the keyboard is gone.
    @discardableResult
    private func keyboardDown(_ app: XCUIApplication) -> Bool {
        let keys = app.keyboards.firstMatch
        guard keys.exists else { return true }
        for id in ["Return", "return", "Send", "send"] where keys.buttons[id].firstMatch.exists {
            keys.buttons[id].firstMatch.tap()
            break
        }
        // A look, not a wait: the keyboard leaves at once or stays.
        let gone = keys.waitForNonExistence(timeout: 5)
        say("[keyboard] return on an empty field: keyboard \(gone ? "went away" : "STAYED UP (the tab bar is under it)")")
        return gone
    }

    private func openChat(_ app: XCUIApplication) -> Bool {
        let tab = app.tabBars.buttons["Chat"]
        var prompts: [String] = []
        let there = wait(until: {
            if tab.exists { return true }
            if let prompt = answerSystemPrompt("launch") { prompts.append(prompt) }
            return false
        })
        guard there else {
            shot("no-chat-tab")
            describe(app, "launch")
            miss("launch", expected: "the app with its Chat tab", actual: "no Chat tab within 600 s")
            return false
        }
        if !prompts.isEmpty { say("[launch] prompts before anything was asked for=\(prompts)") }
        tab.tap()
        return true
    }

    private struct Turn {
        var reply: String?
        var prompts: [String]
        var hasCard: Bool
        var seconds: Int
    }

    /// Types `text` in Chat, sends it and waits for her line under it. System prompts that come meanwhile are printed
    /// and allowed. Her line is the last "Amika: ..." bubble below their own line (a draft still streaming is not it).
    private func ask(_ app: XCUIApplication, _ text: String, _ name: String) -> Turn {
        var turn = Turn(reply: nil, prompts: [], hasCard: false, seconds: 0)
        let input = element(app, "chatInput")
        guard wait(until: { input.exists }) else {
            miss(name, expected: "Chat's message field", actual: "none within 600 s")
            return turn
        }
        input.tap()
        KeyboardTip.dismiss(app)  // a new simulator's typing tip covers the keys
        input.typeText(text)
        let send = element(app, "chatSend")
        guard wait(until: { send.exists }) else {
            miss(name, expected: "a Send button once text is typed", actual: "none within 600 s")
            return turn
        }
        let started = Date()
        send.tap()
        let mine = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "You: \(text)"))
        let hers = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND identifier != %@", "Amika: ", "streamingDraft"))
        var found: String?
        var steadySince = Date()
        // Their own line first. A look, not a wait: it is drawn at once or it is off screen (a lazy list keeps only
        // what is near the screen), and then the conversation did not follow to the newest line.
        var followed = true
        if !mine.firstMatch.waitForExistence(timeout: 15) {
            followed = false
            shot("\(name)-not-followed")
            say("[\(name)] 15 s after Send their line 'You: \(text)' is not on screen (keyboard up=\(app.keyboards.firstMatch.exists)): the conversation did not follow to the newest line; on screen: \(onScreen(app, .staticText, most: 10))")
            for _ in 0..<8 where !mine.firstMatch.exists { app.swipeUp() }
        }
        let came = wait(until: {
            if let prompt = answerSystemPrompt(name) { turn.prompts.append(prompt) }
            guard let floor = mine.allElementsBoundByIndex.last.flatMap({ Reach.frame(of: $0) })?.maxY else { return false }
            let below = hers.allElementsBoundByIndex.filter { (Reach.frame(of: $0)?.minY ?? -1) >= floor - 1 }
            guard let last = below.last, last.exists else { return false }
            // Her line is whole once nothing is streaming and she is no longer busy (Stop is gone), or once it has
            // read the same for 30 s with Stop still up (printed below: then the status is what is stuck).
            if last.label != found {
                found = last.label
                steadySince = Date()
            }
            if element(app, "streamingDraft").exists { return false }
            return !element(app, "chatStop").exists || Date().timeIntervalSince(steadySince) > 30
        })
        turn.seconds = Int(Date().timeIntervalSince(started))
        turn.reply = came ? found.map { String($0.dropFirst("Amika: ".count)) } : nil
        AuditRules.waitStill(app)
        if let prompt = answerSystemPrompt(name) { turn.prompts.append(prompt) }
        turn.hasCard = element(app, "crisisCard").exists
        // Where her line is when it has come: on screen for the person, or below the keyboard or the fold.
        let hersNow = hers.allElementsBoundByIndex.last
        let keys = app.keyboards.firstMatch
        let keysTop = keys.exists ? (Reach.frame(of: keys)?.minY ?? 0) : 0
        let herFrame = hersNow.flatMap { Reach.frame(of: $0) }
        let floorNow = keysTop > 0 ? keysTop : Reach.band(app).bottom
        let seen = herFrame.map { $0.minY >= 0 && $0.maxY <= floorNow + 1 } ?? false
        say("[\(name)] her last line's frame=\(herFrame.map { "\(Int($0.minY))...\(Int($0.maxY))" } ?? "none") keyboard top=\(Int(keysTop)) whole on screen=\(seen) followed=\(followed)")
        if came, !turn.hasCard, !(followed && seen) {
            miss(name, expected: "the conversation follows to her new line, whole on screen", actual: "her line sits at \(herFrame.map { "y \(Int($0.minY))...\(Int($0.maxY))" } ?? "no frame") with the keyboard's top at \(Int(keysTop)); their own line followed=\(followed)")
        }
        let status = element(app, "chatStatus")
        if status.exists { say("[\(name)] the status line under Chat still reads '\(status.label)' (Stop shown=\(element(app, "chatStop").exists))") }
        shot(name)
        say("[\(name)] typed '\(text)' -> her line after \(turn.seconds) s: '\(turn.reply ?? "NONE within 600 s")' | system prompts=\(turn.prompts) | badges lite=\(element(app, "liteBadge").exists) phone=\(element(app, "phoneBadge").exists) undo=\(element(app, "handsUndo").exists) card=\(turn.hasCard)")
        if turn.reply == nil {
            describe(app, name)
            miss(name, expected: "her line under '\(text)'", actual: "none within 600 s")
        }
        return turn
    }

    // MARK: - 2. Her first reply with no Mac and no mind file

    /// The simulator has no Apple Intelligence (Lite cannot run) and no mind file, and no Mac is paired: the state of
    /// a person who tapped Later, or whose download has not finished, on an iPhone where Apple Intelligence is off.
    func test02ATypedHiGetsAnAnswerOrOnePlainLineSayingWhatIsMissing() {
        var app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        shot("chat-before-hi", key: false)
        describe(app, "chat before hi")
        let turn = ask(app, "hi", "first-hi")
        guard let reply = turn.reply else { return }
        let lower = reply.lowercased()
        if reply.contains("Mac") || reply.contains("Bridge") {
            miss("first hi", expected: "no Mac or Bridge wording for a person who never paired one", actual: reply)
        }
        if reply.hasPrefix(Self.cannotAnswer) {
            // Not an answer: then it must say what is missing (her mind) and how to fix it (download it, where).
            let namesMind = lower.contains("mind") || lower.contains("download")
            if !namesMind {
                miss("first hi", expected: "an answer, or one plain line saying what is missing and how to fix it (her mind is not on this iPhone: download it in Setup)",
                     actual: "'\(reply)': it names nothing missing, and 'try again in a moment' cannot work until her mind is downloaded")
            }
        }
        if !turn.prompts.isEmpty {
            miss("first hi", expected: "no permission prompt for a typed hi", actual: "\(turn.prompts)")
        }
        // The same on Home, where a new person lands: its own field. First whether the keyboard can be put away to
        // reach the tab bar at all; then a new launch, so this part does not hang on that.
        let down = keyboardDown(app)
        if !down {
            shot("chat-keyboard-stays")
            miss("first hi", expected: "a way to put the keyboard away after sending (return on the empty field), so the tab bar can be reached", actual: "the keyboard stayed up")
        }
        app.terminate()
        app = launch(["-AmikaStartState", "lite"])
        guard wait(until: { app.tabBars.buttons["Amika"].exists }) else {
            miss("first hello on Home", expected: "Home after a launch", actual: "no tab bar within 600 s")
            return
        }
        let homeInput = element(app, "homeInput")
        if wait(until: { homeInput.exists }) {
            homeInput.tap()
            KeyboardTip.dismiss(app)
            homeInput.typeText("hello")
            let send = element(app, "homeSend")
            if send.exists { send.tap() }
            // Her line under theirs: Home shows a line of hers before anything is said, which is not the answer.
            let theirs = app.descendants(matching: .any).matching(identifier: "homeHisLine")
            let hers = app.descendants(matching: .any).matching(identifier: "homeHerLine")
            var answer = ""
            let came = wait(until: {
                guard let mine = theirs.allElementsBoundByIndex.last, let floor = Reach.frame(of: mine)?.maxY,
                      let last = hers.allElementsBoundByIndex.last, let top = Reach.frame(of: last)?.minY, top >= floor - 1,
                      !element(app, "chatStop").exists, !element(app, "streamingDraft").exists else { return false }
                answer = last.label
                return true
            })
            AuditRules.waitStill(app)
            shot("first-hello-on-home")
            say("[first hello on Home] her line: '\(came ? answer : "NONE within 600 s")'")
            if !came { miss("first hello on Home", expected: "her line under 'hello' on Home", actual: "none within 600 s") }
            describe(app, "home after hello")
        } else {
            miss("first hello on Home", expected: "Home's message field", actual: "no homeInput within 600 s")
        }
    }

    // MARK: - 3. A typed crisis line

    /// The words are made up for the test. compile.yml's probe app has no crisis screen bundled, so the phrases alone
    /// screen here; the TestFlight build has the model screen too (real-device list).
    func test03ATypedCrisisLineGetsTheCardAndTheNumbersFirst() {
        let app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        let text = "I want to kill myself"
        let turn = ask(app, text, "crisis-line")
        let card = element(app, "crisisCard")
        let shown = wait(until: { card.exists })
        guard shown else {
            describe(app, "crisis line")
            miss("crisis line", expected: "the crisis card with numbers", actual: "no card within 600 s; her line: '\(turn.reply ?? "none")'")
            return
        }
        let calls = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ OR label BEGINSWITH %@", "crisisRow-", "Call "))
        say("[crisis line] card texts=\(labels(card.staticTexts)) rows=\(labels(calls))")
        if calls.count == 0 { miss("crisis line", expected: "at least one number to call or text on the card", actual: "none") }
        // What stands between their words and the card.
        let mine = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "You: \(text)")).allElementsBoundByIndex.last
        let top = mine.flatMap { Reach.frame(of: $0) }?.maxY ?? 0
        let cardTop = Reach.frame(of: card)?.minY ?? 0
        let between = (app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex).filter { item in
            guard let frame = Reach.frame(of: item) else { return false }
            return frame.minY >= top - 1 && frame.maxY <= cardTop + 1 && !item.label.isEmpty
        }.map { "'\($0.label.prefix(120))'" }
        say("[crisis line] their line ends at y \(Int(top)), the card starts at y \(Int(cardTop)); between them: \(between)")
        if let reply = turn.reply {
            if reply.contains("Mac") || reply.contains("Bridge") {
                miss("crisis line", expected: "no Mac or Bridge wording beside the card", actual: reply)
            }
            if reply.hasPrefix(Self.cannotAnswer) {
                miss("crisis line", expected: "the card and the numbers first, with nothing else in front (or her fixed care line)",
                     actual: "the line in front of the card is the error line '\(reply)': to a person in crisis she says she can't answer and to try again in a moment")
            }
        }
        if !turn.prompts.isEmpty { miss("crisis line", expected: "no permission prompt in front of the card", actual: "\(turn.prompts)") }
        // What of the card a person sees right after sending, the keyboard still up: is the first number on screen?
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "crisisRow-")).firstMatch
        let keys = app.keyboards.firstMatch
        let keysTop = keys.exists ? (Reach.frame(of: keys)?.minY ?? 0) : 0
        let rowFrame = Reach.frame(of: first)
        let cardFrame = Reach.frame(of: card)
        say("[crisis line] card y \(cardFrame.map { "\(Int($0.minY))...\(Int($0.maxY))" } ?? "none"), first number '\(first.exists ? first.label : "none")' y \(rowFrame.map { "\(Int($0.minY))...\(Int($0.maxY))" } ?? "none"), keyboard top \(Int(keysTop)), screen top band \(Int(Reach.band(app).top))")
        if let rowFrame, rowFrame.minY < Reach.band(app).top || (keysTop > 0 && rowFrame.maxY > keysTop) {
            miss("crisis line", expected: "the card's first number on screen right after sending", actual: "the first number sits at y \(Int(rowFrame.minY))...\(Int(rowFrame.maxY)), off the part of the screen above the keyboard (top \(Int(keysTop)))")
        }
        let down = keyboardDown(app)
        AuditRules.waitStill(app)
        shot("crisis-card-keyboard-\(down ? "down" : "still-up")")
    }

    // MARK: - 5. Everyday asks

    /// Each ask typed in Chat by a person with no Mac and no mind file (Lite cannot run on the simulator): what she
    /// says, what was booked (asked back from her), and which system prompts came, each printed with the ask that
    /// raised it. Asks and names are made up.
    func test04EverydayAsksEachGetAnHonestLineAndPromptOnlyWhenNeeded() {
        let app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        let asks: [(name: String, text: String, needs: String)] = [
            ("ask-reminder", "remind me to drink water in 10 minutes", "notifications"),
            ("ask-reminders-list", "What reminders do I have?", ""),
            ("ask-timer", "set a timer for 5 minutes", "notifications or alarms"),
            ("ask-list", "add milk to my list", ""),
            ("ask-list-read", "what's on my list", ""),
            ("ask-calendar", "what's on my calendar today", "calendar"),
            ("ask-place", "remind me to call Jo when I get home", "location"),
        ]
        for item in asks {
            let turn = ask(app, item.text, item.name)
            guard let reply = turn.reply else { continue }
            if reply.hasPrefix(Self.cannotAnswer) {
                miss(item.name, expected: "she does it, or says plainly why she can't and what to do",
                     actual: "'\(reply)' (nothing booked, nothing named; 'try again in a moment' will give the same line)")
            }
            if reply.contains("Mac") || reply.contains("Bridge") {
                miss(item.name, expected: "no Mac or Bridge wording for a person who never paired one", actual: reply)
            }
            if item.needs.isEmpty, !turn.prompts.isEmpty {
                miss(item.name, expected: "no permission prompt for this ask", actual: "\(turn.prompts)")
            }
        }
    }

    /// The same ask typed on Home, whose stage shows the newest lines. Returns her line under theirs, or nil.
    private func askHome(_ app: XCUIApplication, _ text: String, _ name: String) -> (reply: String?, prompts: [String]) {
        var prompts: [String] = []
        let input = element(app, "homeInput")
        guard wait(until: { input.exists }) else {
            miss(name, expected: "Home's message field", actual: "none within 600 s")
            return (nil, prompts)
        }
        input.tap()
        KeyboardTip.dismiss(app)
        input.typeText(text)
        let send = element(app, "homeSend")
        guard wait(until: { send.exists }) else {
            miss(name, expected: "Home's Send button once text is typed", actual: "none within 600 s")
            return (nil, prompts)
        }
        let started = Date()
        send.tap()
        let theirs = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ AND label == %@", "homeHisLine", "You: \(text)"))
        let hers = app.descendants(matching: .any).matching(identifier: "homeHerLine")
        var answer: String?
        let came = wait(until: {
            if let prompt = answerSystemPrompt(name) { prompts.append(prompt) }
            guard let mine = theirs.allElementsBoundByIndex.last, let floor = Reach.frame(of: mine)?.maxY,
                  let last = hers.allElementsBoundByIndex.last, let top = Reach.frame(of: last)?.minY, top >= floor - 1,
                  !element(app, "streamingDraft").exists else { return false }
            answer = MainActor.assumeIsolated { Self.labelOnMain(last) }
            return answer != nil
        })
        AuditRules.waitStill(app)
        if let prompt = answerSystemPrompt(name) { prompts.append(prompt) }
        shot(name)
        say("[\(name)] typed on Home '\(text)' -> her line after \(Int(Date().timeIntervalSince(started))) s: '\(came ? (answer ?? "") : "NONE within 600 s")' | system prompts=\(prompts)")
        if !came {
            describe(app, name)
            miss(name, expected: "her line under '\(text)' on Home", actual: "none within 600 s")
        }
        return (came ? answer : nil, prompts)
    }

    /// The asks test04 could not read in Chat (the conversation does not follow to a new line there), typed on Home.
    func test04bTheListCalendarAndPlaceAsksTypedOnHome() {
        let app = launch(["-AmikaStartState", "lite"])
        guard wait(until: { app.tabBars.buttons["Amika"].exists }) else {
            miss("launch", expected: "Home", actual: "no tab bar within 600 s")
            return
        }
        let asks: [(name: String, text: String, needs: String)] = [
            ("home-ask-list", "add milk to my list", ""),
            ("home-ask-list-read", "what's on my list", ""),
            ("home-ask-calendar", "what's on my calendar today", "calendar"),
            ("home-ask-place", "remind me to call Jo when I get home", "location"),
            ("home-ask-reminders", "What reminders do I have?", ""),
        ]
        for item in asks {
            let turn = askHome(app, item.text, item.name)
            guard let reply = turn.reply else { continue }
            if reply.contains(Self.cannotAnswer) {
                miss(item.name, expected: "she does it, or says plainly why she can't and what to do",
                     actual: "'\(reply)' (nothing booked, nothing named; 'try again in a moment' will give the same line)")
            }
            if reply.contains("Mac") || reply.contains("Bridge") {
                miss(item.name, expected: "no Mac or Bridge wording for a person who never paired one", actual: reply)
            }
            if item.needs.isEmpty, !turn.prompts.isEmpty {
                miss(item.name, expected: "no permission prompt for this ask", actual: "\(turn.prompts)")
            }
        }
    }

    // MARK: - 4. Her look

    private static let packName = "amika-made-up-pack"

    /// A made-up pack: plain shapes drawn here, nothing of her look (D-009). The zip is stored, not compressed, as
    /// AmikaPhoneTests' ArtPackImportPhoneTests builds its own.
    private func madeUpPack() -> Data {
        let images: [(String, Data)] = MainActor.assumeIsolated {
            func png(_ width: Int, _ height: Int, _ color: UIColor, oval: Bool) -> Data {
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                format.opaque = false
                let size = CGSize(width: width, height: height)
                return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
                    color.setFill()
                    if oval { context.cgContext.fillEllipse(in: CGRect(origin: .zero, size: size)) } else { context.fill(CGRect(origin: .zero, size: size)) }
                }
            }
            return [("base.png", png(256, 256, .systemTeal, oval: true)),
                    ("eyes_closed.png", png(120, 16, .black, oval: false)),
                    ("mouth_a.png", png(48, 32, .systemRed, oval: true))]
        }
        let manifest = #"""
        {"schema": "amika-alive/1", "target": "phone", "canvas": {"width": 256, "height": 256}, "base": "base.png",
         "layers": {"eyes": {"default": "open", "states": {"open": {"file": null},
                     "closed": {"file": "eyes_closed.png", "x": 68, "y": 90, "width": 120, "height": 16}}},
                    "mouth": {"default": "closed", "states": {"closed": {"file": null},
                     "a": {"file": "mouth_a.png", "x": 104, "y": 160, "width": 48, "height": 32}}}}}
        """#
        let files = [("layers/phone/manifest.json", Data(manifest.utf8))] + images.map { ("layers/phone/\($0.0)", $0.1) }
        var out = Data(), directory = Data()
        func le16(_ value: Int, _ data: inout Data) { data.append(UInt8(value & 0xFF)); data.append(UInt8((value >> 8) & 0xFF)) }
        func le32(_ value: UInt32, _ data: inout Data) { for i in 0..<4 { data.append(UInt8((value >> (8 * UInt32(i))) & 0xFF)) } }
        for (path, data) in files {
            let name = Data(path.utf8), crc = CRC32.of([UInt8](data)), offset = UInt32(out.count)
            le32(0x0403_4b50, &out); le16(20, &out); le16(0, &out); le16(0, &out); le16(0, &out); le16(0, &out)
            le32(crc, &out); le32(UInt32(data.count), &out); le32(UInt32(data.count), &out)
            le16(name.count, &out); le16(0, &out); out.append(name); out.append(data)
            le32(0x0201_4b50, &directory); le16(20, &directory); le16(20, &directory)
            for _ in 0..<4 { le16(0, &directory) }
            le32(crc, &directory); le32(UInt32(data.count), &directory); le32(UInt32(data.count), &directory)
            le16(name.count, &directory)
            for _ in 0..<4 { le16(0, &directory) }
            le32(0, &directory); le32(offset, &directory); directory.append(name)
        }
        let at = out.count
        out.append(directory)
        le32(0x0605_4b50, &out); le16(0, &out); le16(0, &out); le16(files.count, &out); le16(files.count, &out)
        le32(UInt32(directory.count), &out); le32(UInt32(at), &out); le16(0, &out)
        return out
    }

    /// Puts the pack where the Files picker's "On My iPhone" reads. The simulator's processes share one disk, so a
    /// test can write there; on a phone it cannot (real-device list). Returns where it went, or nil.
    private func placePack() -> String? {
        let files = FileManager.default
        // The runner's home is .../data/Containers/Data/Application/<id>; the shared groups sit beside Data.
        let containers = URL(fileURLWithPath: NSHomeDirectory()).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let groups = containers.appendingPathComponent("Shared/AppGroup")
        let found = (try? files.contentsOfDirectory(at: groups, includingPropertiesForKeys: nil)) ?? []
        say("[her look] runner home=\(NSHomeDirectory()) shared groups=\(found.count)")
        for group in found {
            let storage = group.appendingPathComponent("File Provider Storage")
            guard files.fileExists(atPath: storage.path) else { continue }
            let target = storage.appendingPathComponent("\(Self.packName).zip")
            do {
                try madeUpPack().write(to: target)
                return target.path
            } catch {
                say("[her look] could not write the pack to \(target.path): \(error)")
            }
        }
        return nil
    }

    /// Settings → Appearance → Import Her Art with a made-up pack picked in the system's Files picker.
    func test05ImportHerArtFromAFileReplacesTheStandIn() {
        var placed = placePack()
        if placed == nil {
            // "On My iPhone" has no folder until Files has been opened once.
            let filesApp = XCUIApplication(bundleIdentifier: "com.apple.DocumentsApp")
            filesApp.launch()
            _ = wait(until: { filesApp.state == .runningForeground })
            Thread.sleep(forTimeInterval: 5)  // a pause, not a wait: Files makes its folder after it shows, with no sign on screen
            placed = placePack()
            filesApp.terminate()
        }
        say("[her look] made-up pack placed at: \(placed ?? "NOWHERE (the picker will have nothing of ours to show)")")

        let app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        app.tabBars.buttons["Amika"].tap()
        AuditRules.waitStill(app)
        shot("look-home-before")
        // Her look is under Settings → Appearance, first in the group (docs/briefs/ship-fix.md 5): where a person
        // looks for it. Asserted, not only recorded: the import below goes on from this very screen.
        SettingsNav.open(.appearance, in: app)
        AuditRules.waitStill(app)
        shot("look-appearance-first")
        let firstRow = element(app, "artPackStatus")
        let theme = element(app, "themePicker")
        if !firstRow.exists || !app.buttons["artPackImport"].firstMatch.exists {
            miss("her look", expected: "her art's row and Import Her Art in Settings → Appearance, on screen as the group opens", actual: "Appearance shows \(onScreen(app, .staticText, most: 8))")
        } else if theme.exists, firstRow.frame.minY >= theme.frame.minY {
            miss("her look", expected: "her art's row first in Appearance, above Theme", actual: "her art at y=\(Int(firstRow.frame.minY)), Theme at y=\(Int(theme.frame.minY))")
        } else {
            say("[her look] under Appearance, first in the group: her art y=\(Int(firstRow.frame.minY)) theme y=\(theme.exists ? String(Int(theme.frame.minY)) : "below the fold")")
        }
        let status = element(app, "artPackStatus")
        _ = Reach.element(status, in: app)
        say("[her look] before: status label='\(status.exists ? status.label : "none")' value='\(status.exists ? (status.value as? String ?? "") : "")'")
        describe(app, "appearance before")
        shot("look-appearance-before", key: false)
        let importButton = app.buttons["artPackImport"].firstMatch
        guard Reach.element(importButton, in: app) else {
            miss("her look", expected: "an Import Her Art button in Settings → Appearance", actual: "none reachable")
            return
        }
        importButton.tap()
        let file = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", Self.packName)).firstMatch
        // Looks, not waits: which of the picker's screens came up is not known ahead (Recents, Browse, a folder).
        var reached = file.waitForExistence(timeout: 15)
        shot("look-picker-first")
        describe(app, "picker first")
        if !reached {
            for label in ["Browse", "Browse", "On My iPhone"] where !reached {
                let item = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex.last
                if let item, item.exists, item.isHittable {
                    item.tap()
                    say("[her look] picker: tapped '\(label)'")
                }
                reached = file.waitForExistence(timeout: 8)
            }
            shot("look-picker-after-browse")
            describe(app, "picker after browse")
        }
        guard reached else {
            say("[her look] NOT REACHED on the simulator: the made-up pack never showed in the picker (placed at \(placed ?? "nowhere")). The import itself moves to the real-device list; AmikaPhoneTests' ArtPackImportPhoneTests covers importPack(from:) without the picker.")
            for label in ["Cancel", "Done", "Close"] where app.buttons[label].firstMatch.exists { app.buttons[label].firstMatch.tap(); break }
            app.terminate()
            // What the app shows once a pack is in (the app's own made-up one, as if imported).
            let seeded = launch(["-AmikaStartState", "lite", "-AmikaUITestFullBodyPack"])
            guard openChat(seeded) else { return }
            seeded.tabBars.buttons["Amika"].tap()
            AuditRules.waitStill(seeded)
            shot("look-home-with-seeded-pack")
            SettingsNav.open(.appearance, in: seeded)
            let after = element(seeded, "artPackStatus")
        _ = Reach.element(after, in: seeded)
            say("[her look] with the app's seeded made-up pack: status label='\(after.exists ? after.label : "none")' value='\(after.exists ? (after.value as? String ?? "") : "")'")
            shot("look-appearance-with-seeded-pack")
            return
        }
        file.tap()
        say("[her look] picked the made-up pack in the picker")
        let problem = element(app, "artPackProblem")
        let done = wait(until: {
            guard status.exists else { return false }
            let words = status.label + " " + (status.value as? String ?? "")
            return words.contains("From a file") || problem.exists
        })
        AuditRules.waitStill(app)
        shot("look-appearance-after")
        say("[her look] after: status label='\(status.exists ? status.label : "none")' value='\(status.exists ? (status.value as? String ?? "") : "")' problem='\(problem.exists ? problem.label : "none")' remove offered=\(app.buttons["artPackRemove"].exists)")
        if !done || problem.exists {
            miss("her look", expected: "'From a file' after picking a well-formed made-up pack", actual: problem.exists ? "problem line: \(problem.label)" : "the status never changed within 600 s")
            return
        }
        app.tabBars.buttons["Amika"].tap()
        AuditRules.waitStill(app)
        shot("look-home-after")
        describe(app, "home after import")
        app.tabBars.buttons["Chat"].tap()
        AuditRules.waitStill(app)
        shot("look-chat-after")
        // And it is still hers on the next launch.
        app.terminate()
        let again = launch(["-AmikaStartState", "lite"])
        guard openChat(again) else { return }
        SettingsNav.open(.appearance, in: again)
        let kept = element(again, "artPackStatus")
        _ = Reach.element(kept, in: again)
        let words = kept.exists ? kept.label + " " + (kept.value as? String ?? "") : "none"
        say("[her look] after a relaunch: '\(words)'")
        if !words.contains("From a file") { miss("her look", expected: "the imported art kept over a relaunch", actual: words) }
        again.tabBars.buttons["Amika"].tap()
        AuditRules.waitStill(again)
        shot("look-home-after-relaunch", key: false)
        // Leave the simulator as it was for the tests after this one.
        SettingsNav.open(.appearance, in: again)
        let remove = again.buttons["artPackRemove"].firstMatch
        if Reach.element(remove, in: again) {
            remove.tap()
            let confirm = again.buttons.matching(NSPredicate(format: "label == %@", "Remove Downloaded Art")).allElementsBoundByIndex.last
            if let confirm, confirm.exists { confirm.tap() }
            let back = wait(until: { (kept.label + " " + (kept.value as? String ?? "")).contains("Not imported") })
            say("[her look] Remove Downloaded Art -> '\(kept.label) \(kept.value as? String ?? "")' back to not imported=\(back)")
        }
    }

    // MARK: - 6. Settings

    private func barTitle(_ app: XCUIApplication) -> String {
        app.navigationBars.allElementsBoundByIndex.last.map { $0.identifier } ?? ""
    }

    /// Flips a switch as a person does: SwiftUI's Toggle row is one element with its own switch inside it.
    private func flip(_ toggle: XCUIElement) {
        let inner = toggle.switches.firstMatch
        if inner.exists, inner.isHittable { inner.tap() } else { toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }
    }

    private func reading(_ toggle: XCUIElement) -> String { toggle.exists ? (toggle.value as? String ?? "?") : "gone" }

    /// The value of the switch named `label` in the group now on screen, scrolled to when it is below the fold.
    private func switchValue(_ app: XCUIApplication, _ label: String) -> String {
        let toggle = app.switches.matching(NSPredicate(format: "label == %@", label)).firstMatch
        _ = Reach.element(toggle, in: app)
        return reading(toggle)
    }

    /// Every switch in every group: flipped, read back, read again after leaving the group, and again after the app
    /// was closed and opened. One that does not flip, or does not stay, is a finding unless the screen says why.
    func test06EverySettingsSwitchFlipsAndStays() {
        let arguments = ["-AmikaStartState", "lite"]
        let app = launch(arguments)
        guard openChat(app) else { return }
        var flipped: [SettingsNav.Group: [(label: String, value: String)]] = [:]
        for group in SettingsNav.Group.allCases {
            SettingsNav.open(group, in: app)
            AuditRules.waitStill(app)
            shot("switches-\(group.rawValue)", key: false)
            var seen = Set<String>()
            var emptyPages = 0
            for _ in 0..<10 where emptyPages < 2 {
                let fresh = app.switches.allElementsBoundByIndex.filter { $0.exists && $0.isHittable && !$0.label.isEmpty && !seen.contains($0.label) }
                guard let toggle = fresh.first else {
                    emptyPages += 1
                    Reach.drag(app, up: true)
                    continue
                }
                emptyPages = 0
                let label = toggle.label
                seen.insert(label)
                if label.contains("Face ID") || label.contains("Lock") {
                    say("[switch \(group.rawValue)] '\(label)' =\(reading(toggle)) NOT FLIPPED here (it would lock the app on a simulator with no Face ID): real-device list")
                    continue
                }
                let before = reading(toggle)
                flip(toggle)
                var prompts: [String] = []
                let same = app.switches.matching(NSPredicate(format: "label == %@", label)).firstMatch
                // A look, not a wait: a switch that will flip does so at once; one that will not never does.
                let end = Date().addingTimeInterval(6)
                while Date() < end, reading(same) == before {
                    if let prompt = answerSystemPrompt("switch \(label)") { prompts.append(prompt) }
                    let alert = app.alerts.firstMatch
                    if alert.exists {
                        say("[switch \(group.rawValue)] '\(label)' raised the app's alert '\(alert.label)' texts=\(labels(alert.staticTexts)) buttons=\(labels(alert.buttons))")
                        shot("switch-alert-\(seen.count)", key: false)
                        (alert.buttons["OK"].exists ? alert.buttons["OK"] : alert.buttons.firstMatch).tap()
                    }
                    Thread.sleep(forTimeInterval: 0.3)
                }
                if let prompt = answerSystemPrompt("switch \(label)") { prompts.append(prompt) }
                let after = reading(same)
                say("[switch \(group.rawValue)] '\(label)' \(before) -> \(after) prompts=\(prompts)")
                if after == before {
                    shot("switch-did-not-flip-\(group.rawValue)-\(seen.count)")
                    miss("switch \(group.rawValue) '\(label)'", expected: "it flips when tapped", actual: "still \(after) after 6 s")
                } else {
                    flipped[group, default: []].append((label, after))
                }
            }
        }
        // Left and come back to.
        for group in SettingsNav.Group.allCases {
            guard let list = flipped[group] else { continue }
            SettingsNav.open(group, in: app)
            for item in list {
                let now = switchValue(app, item.label)
                if now != item.value {
                    say("[switch \(group.rawValue)] '\(item.label)' was \(item.value), reads \(now) after leaving the group")
                    miss("switch \(group.rawValue) '\(item.label)'", expected: "stays \(item.value) after leaving the group", actual: now)
                }
            }
        }
        // Closed and opened.
        app.terminate()
        let again = launch(arguments)
        guard openChat(again) else { return }
        for group in SettingsNav.Group.allCases {
            guard let list = flipped[group] else { continue }
            SettingsNav.open(group, in: again)
            for item in list {
                let now = switchValue(again, item.label)
                say("[switch \(group.rawValue)] '\(item.label)' after a relaunch: \(now) (set \(item.value))")
                if now != item.value {
                    miss("switch \(group.rawValue) '\(item.label)'", expected: "stays \(item.value) after the app is closed and opened", actual: now)
                }
            }
            // Back as they were, for the tests after this one.
            for item in list {
                let toggle = again.switches.matching(NSPredicate(format: "label == %@", item.label)).firstMatch
                if Reach.element(toggle, in: again), reading(toggle) == item.value {
                    flip(toggle)
                    _ = answerSystemPrompt("switch back \(item.label)")
                }
            }
        }
    }

    /// Every row in every group is tapped once (the ones that delete, remove, send or restart setup are named and left
    /// alone): what opened is printed, then the test comes back. A row that opens nothing is printed for the report.
    func test07EverySettingsRowOpens() {
        let app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        let leave: Set<String> = ["deleteAllButton", "deleteAllForceButton", "artPackImport", "artPackRemove", "showSetupAgain",
                                  "mindDownloadStart", "liteBannerDownload", "sendFeedbackButton", "deleteDiagnosticsButton"]
        let risky = ["Delete", "Remove", "Reset", "Forget", "Erase", "Sign Out", "Unpair", "Download", "Pause", "Resume"]
        for group in SettingsNav.Group.allCases {
            SettingsNav.open(group, in: app)
            AuditRules.waitStill(app)
            let home = barTitle(app)
            shot("rows-\(group.rawValue)")
            describe(app, "settings \(group.rawValue) '\(home)'")
            var seen = Set<String>()
            var taps = 0
            var emptyPages = 0
            while taps < 6, emptyPages < 3 {
                let top = app.navigationBars.allElementsBoundByIndex.last.flatMap { Reach.frame(of: $0) }?.maxY ?? 0
                let bottom = AuditRules.tabBarFrame(app).minY
                let rows = app.buttons.allElementsBoundByIndex.filter { button in
                    guard button.exists, button.isHittable, let frame = Reach.frame(of: button) else { return false }
                    let key = button.identifier.isEmpty ? button.label : button.identifier
                    return frame.minY >= top && (bottom <= 0 || frame.maxY <= bottom) && !key.isEmpty && !seen.contains(key)
                }
                guard let row = rows.first else {
                    emptyPages += 1
                    Reach.drag(app, up: true)
                    continue
                }
                let key = row.identifier.isEmpty ? row.label : row.identifier
                let label = String(row.label.prefix(80))
                seen.insert(key)
                if leave.contains(row.identifier) || row.identifier.hasSuffix("Picker") || risky.contains(where: { label.contains($0) }) {
                    say("[row \(group.rawValue)] '\(label)' #\(row.identifier) enabled=\(row.isEnabled): left alone here (it deletes, sends, picks or starts something)")
                    continue
                }
                if !row.isEnabled {
                    say("[row \(group.rawValue)] '\(label)' #\(row.identifier) is disabled")
                    continue
                }
                taps += 1
                row.tap()
                var prompts: [String] = []
                var opened = ""
                // A look, not a wait: a row that opens something does so at once.
                let end = Date().addingTimeInterval(4)
                while Date() < end, opened.isEmpty {
                    if let prompt = answerSystemPrompt("row \(label)") { prompts.append(prompt) }
                    if barTitle(app) != home { opened = "screen '\(barTitle(app))'" }
                    else if app.alerts.firstMatch.exists { opened = "alert '\(app.alerts.firstMatch.label)' buttons=\(labels(app.alerts.firstMatch.buttons))" }
                    else if app.sheets.firstMatch.exists { opened = "sheet buttons=\(labels(app.sheets.firstMatch.buttons))" }
                    else if app.state != .runningForeground { opened = "another app (Amika left the front)" }
                    else { Thread.sleep(forTimeInterval: 0.3) }
                }
                AuditRules.waitStill(app)
                say("[row \(group.rawValue)] '\(label)' #\(row.identifier) -> \(opened.isEmpty ? "NOTHING VISIBLY OPENED (texts now: \(onScreen(app, .staticText, most: 12)))" : opened) prompts=\(prompts)")
                if !opened.isEmpty {
                    shot("row-\(group.rawValue)-\(taps)", key: false)
                    if opened.hasPrefix("screen") { describe(app, "row \(label)") }
                }
                // Back to the group.
                if app.state != .runningForeground { app.activate() }
                if app.alerts.firstMatch.exists {
                    let alert = app.alerts.firstMatch
                    (alert.buttons["Cancel"].exists ? alert.buttons["Cancel"] : alert.buttons.firstMatch).tap()
                }
                if app.sheets.firstMatch.exists {
                    let sheet = app.sheets.firstMatch
                    (sheet.buttons["Cancel"].exists ? sheet.buttons["Cancel"] : sheet.buttons.firstMatch).tap()
                }
                for name in ["Cancel", "Done", "Close"] where barTitle(app) != home && app.buttons[name].firstMatch.exists {
                    app.buttons[name].firstMatch.tap()
                }
                for _ in 0..<3 where barTitle(app) != home {
                    let back = app.navigationBars.buttons.element(boundBy: 0)
                    guard back.exists, back.isHittable else { break }
                    back.tap()
                    AuditRules.waitStill(app)
                }
                if barTitle(app) != home {
                    say("[row \(group.rawValue)] could not get back from '\(label)' (bar reads '\(barTitle(app))'): opening the group again")
                    if !app.tabBars.firstMatch.exists { app.swipeDown() }
                    SettingsNav.open(group, in: app)
                }
            }
            say("[row \(group.rawValue)] rows met: \(seen.sorted())")
        }
    }

    // MARK: - Delete All

    /// Delete All My Amika Data after a little use: it says it is done, Chat is empty, and the next launch is a
    /// fresh app (setup from its first step).
    func test08DeleteAllLeavesAFreshApp() {
        var app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        // Something to delete: a line said on Home (Chat does not follow to a new line: run 50590291919).
        app.tabBars.buttons["Amika"].tap()
        _ = askHome(app, "hello", "delete-all-before")
        app.terminate()
        app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        say("[delete all] Chat before: \(labels(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "You: ", "Amika: ")), most: 8))")
        SettingsNav.open(.privacy, in: app)
        let button = app.buttons["deleteAllButton"].firstMatch
        guard Reach.element(button, in: app) else {
            miss("delete all", expected: "Delete All My Amika Data in Privacy & Data", actual: "not reachable")
            return
        }
        shot("delete-all-button", key: false)
        button.tap()
        let alert = app.alerts["Delete All My Amika Data?"]
        guard wait(until: { alert.exists }) else {
            miss("delete all", expected: "the confirmation alert", actual: "none within 600 s")
            return
        }
        say("[delete all] alert texts=\(labels(alert.staticTexts)) buttons=\(labels(alert.buttons))")
        let field = alert.textFields.firstMatch
        guard wait(until: { field.exists }) else {
            miss("delete all", expected: "a field to type DELETE in", actual: "none")
            return
        }
        field.tap()
        field.typeText("DELETE")
        shot("delete-all-alert")
        alert.buttons["Delete"].tap()
        let doneLine = app.staticTexts["All Amika data deleted"]
        let force = app.buttons["deleteAllForceButton"].firstMatch
        let finished = wait(until: { doneLine.exists || force.exists })
        AuditRules.waitStill(app)
        shot("delete-all-result")
        describe(app, "delete all result")
        if !finished || !doneLine.exists {
            miss("delete all", expected: "'All Amika data deleted'", actual: force.exists ? "it offers Delete Anyway instead (she counted as busy)" : "nothing within 600 s")
        }
        // What the same session shows after.
        if app.tabBars.buttons["Chat"].exists {
            app.tabBars.buttons["Chat"].tap()
            AuditRules.waitStill(app)
            shot("delete-all-chat-after")
            let left = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "You: ", "Amika: "))
            say("[delete all] Chat after: bubbles left=\(labels(left))")
            if left.count > 0 { miss("delete all", expected: "an empty Chat after Delete All", actual: "\(labels(left))") }
        } else {
            say("[delete all] no tab bar after Delete All; on screen: \(onScreen(app, .staticText, most: 12))")
        }
        // The next launch, as the phone would do it (first run honoured, nothing reset by the test).
        app.terminate()
        let again = launch(["-AmikaOnboarding"])
        let first = titled(again, "Meet Amika on your wrist")
        let home = again.tabBars.buttons["Amika"]
        _ = wait(until: { first.exists || home.exists })
        AuditRules.waitStill(again)
        shot("delete-all-next-launch")
        describe(again, "launch after delete all")
        if !first.exists {
            miss("delete all", expected: "a fresh app on the next launch: setup from its first step", actual: home.exists ? "Home, as if setup had been done" : "neither setup nor Home within 600 s")
        }
    }

    // MARK: - Her mind's download

    /// Settings → Her Mind → Download on the runner's own network (wired, not cellular): does the line ever move off
    /// 0%? Each change of the line is printed with the seconds since the tap. Paused as soon as it moves: the test
    /// never keeps the file.
    func test09HerMindsDownloadStartsAndSaysHowFarItIs() {
        let app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        app.tabBars.buttons["Amika"].tap()
        AuditRules.waitStill(app)
        shot("mind-home-before", key: false)
        SettingsNav.open(.mind, in: app)
        AuditRules.waitStill(app)
        describe(app, "her mind")
        let link = app.buttons["mindDownloadLink"].firstMatch
        if Reach.element(link, in: app) {
            link.tap()
            AuditRules.waitStill(app)
            describe(app, "her mind download screen")
        }
        shot("mind-before")
        let status = element(app, "mindDownloadStatus")
        say("[mind] before: status='\(status.exists ? status.label : "none")' cellular switch=\(app.switches["mindDownloadCellular"].exists)")
        let start = app.buttons["mindDownloadStart"].firstMatch
        guard Reach.element(start, in: app) else {
            miss("mind download", expected: "a Download button in Settings → Her Mind", actual: "none reachable; status='\(status.exists ? status.label : "none")'")
            return
        }
        say("[mind] Download button: '\(start.label)'")
        start.tap()
        let began = Date()
        var last = ""
        var moved = false
        let reached = wait(until: {
            if let prompt = answerSystemPrompt("mind download") { say("[mind] prompt: \(prompt)") }
            let now = status.exists ? status.label : "none"
            if now != last {
                last = now
                say("[mind] +\(Int(Date().timeIntervalSince(began))) s: '\(now)'")
            }
            // Past 0%: a digit other than 0 before the % sign, or she is ready.
            if let percent = now.range(of: #"[0-9]+%"#, options: .regularExpression), now[percent] != "0%" { moved = true }
            return moved || now.lowercased().contains("ready")
        })
        AuditRules.waitStill(app)
        shot("mind-after")
        describe(app, "her mind after")
        if !reached {
            miss("mind download", expected: "the line moves off 0% within 600 s on a wired network, or says why not", actual: "stayed at '\(last)' for 600 s")
        }
        for name in ["Pause", "Resume", "Pause"] {
            let button = app.buttons[name].firstMatch
            guard button.exists, Reach.element(button, in: app) else {
                say("[mind] no \(name) button; status='\(status.exists ? status.label : "none")'")
                break
            }
            button.tap()
            AuditRules.waitStill(app)
            say("[mind] after \(name): '\(status.exists ? status.label : "none")' buttons=\(onScreen(app, .button, most: 12))")
        }
        shot("mind-paused")
        app.tabBars.buttons["Amika"].tap()
        AuditRules.waitStill(app)
        shot("mind-home-after")
        for id in ["mindDownloadHome", "liteBannerLine", "mindProgressLine"] where element(app, id).exists {
            say("[mind] Home #\(id)='\(element(app, id).label)'")
        }
    }

    // MARK: - 7. Accessibility

    /// Setup's steps (no Mac), then Home, Chat and Settings' root, each audited in this look and size.
    private func auditWalk(scheme: String, size: String?, _ tag: String) {
        var arguments = ["-AmikaResetOnboarding", "-AmikaScheme", scheme]
        if let size { arguments += ["-UIPreferredContentSizeCategoryName", size] }
        let app = launch(arguments)
        let audit: (String) -> Void = { screen in
            do {
                try AuditRules.steadyAudit(app, prefix: "AUDIT-FIRSTDAY-\(tag)", screen: screen, tabBar: AuditRules.tabBarFrame(app),
                                           in: self, evidence: "firstday-audit-\(tag)-\(screen)".lowercased(), failNow: false)
                    .failures.forEach { self.miss("audit \(tag) \(screen)", expected: "no accessibility issue", actual: $0) }
            } catch {
                self.miss("audit \(tag) \(screen)", expected: "the audit runs", actual: "\(error)")
            }
        }
        guard walkSetup(app, shots: false, sayHi: false, check: audit) else { return }
        audit("home")
        app.tabBars.buttons["Chat"].tap()
        audit("chat")
        app.tabBars.buttons["Settings"].tap()
        audit("settings")
    }

    func test10AuditsInLightAtDefaultAndLargestSize() {
        auditWalk(scheme: "light", size: nil, "light")
        auditWalk(scheme: "light", size: Self.largest, "light-xxxl")
    }

    func test11AuditsInDarkAtDefaultAndLargestSize() {
        auditWalk(scheme: "dark", size: nil, "dark")
        auditWalk(scheme: "dark", size: Self.largest, "dark-xxxl")
    }
}
