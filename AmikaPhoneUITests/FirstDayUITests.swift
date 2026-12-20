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

    /// The whole screen, a system prompt over the app included.
    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "firstday-\(name)"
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

    private func labels(_ query: XCUIElementQuery, most: Int = 40) -> [String] {
        query.allElementsBoundByIndex.prefix(most).filter { $0.exists }.map { element in
            let value = (element.value as? String).flatMap { $0.isEmpty ? nil : " =\($0.prefix(60))" } ?? ""
            let id = element.identifier.isEmpty ? "" : " #\(element.identifier)"
            return "'\(element.label.prefix(160))'\(id)\(value)"
        }
    }

    /// Everything a person can read and tap on this screen, for the log.
    private func describe(_ app: XCUIApplication, _ step: String) {
        say("[\(step)] texts=\(labels(app.staticTexts))")
        say("[\(step)] buttons=\(labels(app.buttons)) switches=\(labels(app.switches)) fields=\(labels(app.textFields))")
    }

    // MARK: - System prompts

    private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    /// A system prompt on screen now: its words and buttons are printed, a screenshot is kept, and it is answered as a
    /// person who wants the feature would (the first of the allowing buttons). Returns the prompt's words, or nil.
    private func answerSystemPrompt(_ step: String) -> String? {
        let alert = springboard.alerts.firstMatch
        guard alert.exists else { return nil }
        let words = alert.label + " | " + alert.staticTexts.allElementsBoundByIndex.map { $0.label }.joined(separator: " | ")
        let buttons = alert.buttons.allElementsBoundByIndex.map { $0.label }
        say("[\(step)] SYSTEM PROMPT '\(words)' buttons=\(buttons)")
        let name = step.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" }
        shot("prompt-" + String(name))
        for label in ["Allow", "Allow While Using App", "Allow Full Access", "Allow Once", "OK", "Continue"]
        where alert.buttons[label].exists {
            alert.buttons[label].tap()
            return words
        }
        if let last = alert.buttons.allElementsBoundByIndex.last, last.exists { last.tap() }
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
        if shots { shot("setup-\(name)") }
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
        let came = wait(until: {
            if let prompt = answerSystemPrompt(name) { turn.prompts.append(prompt) }
            let floor = mine.allElementsBoundByIndex.last.flatMap { Reach.frame(of: $0) }?.maxY ?? 0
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
        let app = launch(["-AmikaStartState", "lite"])
        guard openChat(app) else { return }
        shot("chat-before-hi")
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
        // The same on Home, where a new person lands: its own field.
        app.tabBars.buttons["Amika"].tap()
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
        // The card is whole on screen, or can be brought there.
        _ = Reach.element(card, in: app)
        AuditRules.waitStill(app)
        shot("crisis-card")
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
}
