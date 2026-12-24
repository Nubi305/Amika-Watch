import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/reach.md step 2: the Apple-only glue does not compile on Linux, so what it must do is pinned by reading
/// its source (PhoneHands' block, PhoneReach, PhoneCompose, the Watch), and the rules it calls are run here: AGENT.md's
/// door, the Watch link, the watched test of her way in.
@Suite struct ReachWiringTests {
    static func source(_ path: String) throws -> String { try AppReviewRound5FixTests.source(path) }
    static let now = Date(timeIntervalSince1970: 1_796_130_300)

    /// Her block runs ahead of her-messages' command, and behind the same doors.
    @Test func theTurnRunsReachBehindTheSameDoors() throws {
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        let start = try #require(hands.range(of: "if !notTheirsTurn, let reach = PhoneReach.shared.reads(text) {"))
        let command = try #require(hands.range(of: "if !notTheirsTurn, let order = PhoneHerMessages.shared.command(text) {"))
        #expect(start.lowerBound < command.lowerBound)
        let block = String(hands[start.lowerBound..<command.lowerBound])
        let care = try #require(block.range(of: "guard HandsVet.care(bridge: nil, screened: screened) == nil else { PhoneReach.shared.desk.clear(); return nil }"))
        let verdict = try #require(block.range(of: "switch await verdictClears(true, turnId: turnId, text: text) {"))
        let deleting = try #require(block.range(of: "guard !PhoneIntentDoor.deleting else { return nil }"))
        let run = try #require(block.range(of: "await PhoneReach.shared.run(reach, fromWatch: fromWatch)"))
        // the crisis screen first (R-022), then the turn's verdict, then Delete All, and only then a deed
        #expect(care.lowerBound < verdict.lowerBound && verdict.lowerBound < deleting.lowerBound && deleting.lowerBound < run.lowerBound)
        #expect(block.contains("Reach.door(asked, policy: PhoneSoul.policy(), careEpisode: SpeaksFirstPhone.book.careEpisode(turn: turnId, at: Date()))"))
        #expect(block.contains("case .flagged: PhoneReach.shared.desk.clear(); return nil"))
        #expect(block.contains("if lateFlagged.contains(turnId) { PhoneReach.shared.desk.clear(); return nil }"))
        // an App Intent's turn (Siri, an automation) answers no question of hers
        #expect(hands.contains("if notTheirsTurn { PhoneReach.shared.desk.clear() }"))
        #expect(hands.contains("PhoneReach.shared.wipe()  // reach"))
    }

    /// Nothing in the glue dials or sends by itself: every way out is iOS's prompt, the sheet, her-messages' own send
    /// (She Sends for Me, their choice), or the Watch's confirm.
    @Test func everyWayOutIsTheirs() throws {
        let reach = try Self.source("AmikaPhone/Services/PhoneReach.swift")
        // the only senders named: her-messages' queueSend and approveAndSend, PhoneCompose, the Watch link
        #expect(!reach.contains("UIApplication.shared.open("))
        #expect(!reach.contains("MFMessageComposeViewController"))
        #expect(!reach.contains("runShortcut"))
        // where they parked: one file, protected, out of backups, gone with Delete All
        #expect(reach.contains("values.isExcludedFromBackup = true") && reach.contains(".completeFileProtectionUntilFirstUserAuthentication"))
        #expect(reach.contains("try? FileManager.default.removeItem(at: Self.parkedFile)"))
        #expect(reach.contains("if her.state.settings.sendsForMe, inFront || !fromWatch {"))
        #expect(reach.contains("HerMessages.offerable(held, now: Date())"))  // her-messages decides again at the yes
        #expect(reach.contains("guard Reach.known(match) else { return nil }"))  // never dialed on a guess
        #expect(reach.contains("desk.ask(.send(to: who, body: body), now: Date())"))  // an arrival text asks first
        // her-messages' own files are as they were: no reach in them
        for file in ["AmikaPhone/Services/PhoneHerMessages.swift", "AmikaCore/Sources/AmikaCore/HerMessages.swift",
                     "AmikaCore/Sources/AmikaCore/HerMessagesOutbox.swift", "AmikaCore/Sources/AmikaCore/HerMessagesDraftGate.swift"] {
            let text = try Self.source(file)
            for word in ["PhoneReach", "ReachDesk", "ReachAsk", "Reach."] { #expect(!text.contains(word), "\(file): \(word)") }
        }
    }

    @Test func theWatchOpensOnlyAFreshLinkInFront() throws {
        let watch = try Self.source("AmikaWatch/Services/ReachWatch.swift")
        #expect(watch.contains("guard link.opens(at: Date().timeIntervalSince1970) else { return nil }"))
        #expect(watch.contains("if WKApplication.shared().applicationState == .active, let url = link.link { WKApplication.shared().openSystemURL(url) }"))
        #expect((try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")).contains("if let place = ReachWatch.received(m) { reachOffer = place }"))
        let compose = try Self.source("AmikaPhone/Services/PhoneCompose.swift")
        #expect(compose.contains("let wrist = PhoneReach.shared.fromWatch && order.kind == .call && topController() == nil"))
        #expect(compose.contains("if wrist { return PhoneReach.shared.wrist(call: number) }"))
        // Stop still stops it: the link goes after the stop check
        let stop = try #require(compose.range(of: "guard !PhoneHands.shared.stoppedHere else { return .failed(HandsCompose.cannotCall) }"))
        let link = try #require(compose.range(of: "if wrist { return PhoneReach.shared.wrist(call: number) }"))
        #expect(stop.lowerBound < link.lowerBound)
    }

    @Test func theOfferAfterACallGoesThroughTheGate() throws {
        let reach = try Self.source("AmikaPhone/Services/PhoneReach.swift")
        #expect(reach.contains("observer.setDelegate(self, queue: .main)"))
        let rule = try #require(reach.range(of: "log.changed(id: id, outgoing: outgoing, connected: connected, ended: ended, at: now)"))
        let admit = try #require(reach.range(of: "PhoneProactive.admit(item, settings: settings, careEpisode: SpeaksFirstPhone.book.careEpisode(turn: nil, at: now), now: now)"))
        let book = try #require(reach.range(of: "await PhoneProactive.book("))
        #expect(rule.lowerBound < admit.lowerBound && admit.lowerBound < book.lowerBound)
        #expect(reach.contains("guard case .pass(let at, let level, _) = verdict.decision else { return }"))
        #expect(reach.contains("kind: .followUp"))
        #expect((try Self.source("AmikaPhone/AmikaPhoneApp.swift")).contains("PhoneCallsAfter.shared.start()"))
        // CallKit's facts only: nothing of a call but its id and four yes/no facts is read
        for word in ["CXHandle", "remoteHandle", "CNContact", "callDirectoryManager"] { #expect(!reach.contains(word), "\(word)") }
    }

    @Test func thePlacesGlueUsesMapsNumbersAndKeepsTheSpotHere() throws {
        let reach = try Self.source("AmikaPhone/Services/PhoneReach.swift")
        #expect(reach.contains("calculateETA()"))
        #expect(reach.contains("MKLocalPointsOfInterestRequest(center: here.coordinate, radius: 1000)"))
        #expect(reach.contains(".completeFileProtectionUntilFirstUserAuthentication"))
        #expect(reach.contains("try? FileManager.default.removeItem(at: Self.parkedFile)"))
        #expect(!reach.contains("URLSession"))  // nothing of theirs leaves but what MapKit itself asks Apple
        let places = try Self.source("AmikaPhone/Services/PhonePlaces.swift")
        #expect(places.components(separatedBy: "PhoneReach.shared.desk.found(").count == 3)  // near and route remember "there"
        let screen = try Self.source("AmikaPhone/Views/HerMessagesViews.swift")
        #expect(screen.contains("Reach.wayInLine(messages.state.ledger") && !screen.contains("HerMessages.status("))
        #expect(screen.contains("Reach.wayInTest(started: testStarted"))
    }

    // MARK: step 3: a button their tap opens; she opens nothing

    /// The lead's bar "opening anything without a tap: 0", by source: in the two apps, Maps is opened in two places
    /// only, and each is the action of a button.
    @Test func mapsOpensOnlyOnATap() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        var openers: [String] = []
        for folder in ["AmikaPhone", "AmikaWatch"] {
            let files = FileManager.default.enumerator(at: root.appendingPathComponent(folder), includingPropertiesForKeys: nil)
            while let file = files?.nextObject() as? URL {
                guard file.pathExtension == "swift", let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
                // code only: a comment may name the call
                let code = text.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
                if code.contains("openInMaps(") || code.contains("openMaps(") || code.contains("maps.apple.com") || code.contains("maps://") {
                    openers.append(folder + "/" + file.lastPathComponent)
                }
            }
        }
        #expect(openers.sorted() == ["AmikaPhone/ReachButtonRow.swift", "AmikaWatch/ReachWatch.swift"])
        // iPhone: the one call is in ReachTap.tapped, and that is called by the button's action alone
        let row = try Self.source("AmikaPhone/Views/ReachButtonRow.swift")
        #expect(row.components(separatedBy: "openInMaps(").count == 2)  // one call
        #expect(row.contains("Button(button.title) { after = ReachTap.tapped(button) }"))
        #expect(row.components(separatedBy: "ReachTap.tapped(").count == 2)
        #expect(row.contains("if ProcessInfo.processInfo.arguments.contains(\"-AmikaUITest\") { return button.askedFor }"))
        #expect(row.contains("if let button = PhoneReach.shared.button(turn: turnId), button.belongs(under: line) {"))
        for file in try ["AmikaPhone/Services/PhoneReach.swift", "AmikaPhone/Services/PhonePlaces.swift", "AmikaPhone/Services/PhoneHands.swift"] {
            let text = try Self.source(file)
            #expect(!text.contains("ReachTap") && !text.contains("openInMaps("), "\(file)")
        }
        // Watch: a place link is kept, never opened on receipt; the one call is in the button's action
        let watch = try Self.source("AmikaWatch/Services/ReachWatch.swift")
        let received = try #require(watch.range(of: "static func received(")).lowerBound
        let tapped = try #require(watch.range(of: "static func tappedOpenInMaps(")).lowerBound
        let opens = try #require(watch.range(of: "_ = item.openInMaps(")).lowerBound
        #expect(received < tapped && tapped < opens)
        #expect(watch[received..<tapped].contains("case .maps: return link"))
        #expect(watch.contains("Button(ReachButton.mapsTitle) { ReachWatch.tappedOpenInMaps(offer) }"))
        for file in ["AmikaWatch/Services/ReachWatch.swift", "AmikaWatch/ViewModels/WatchViewModel.swift", "AmikaWatch/Views/WatchViews.swift"] {
            #expect(try Self.source(file).components(separatedBy: "tappedOpenInMaps(").count == (file.hasSuffix("ReachWatch.swift") ? 3 : 1), "\(file)")
        }
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(model.contains("reachOffer = nil  // reach: the Open in Maps button belongs to the answer it came with"))
        #expect(model.components(separatedBy: "reachOffer = nil").count == 3 + 1)  // a turn begun, a typed turn, Delete All
    }

    @Test func everyPlacesAnswerLeavesAButtonAndLocationOffIsSaidAsThat() throws {
        let reach = try Self.source("AmikaPhone/Services/PhoneReach.swift")
        // the way there, a timed route, what's around: each offers the place
        #expect(reach.components(separatedBy: "offer(.maps(").count == 3 + 1)
        let places = try Self.source("AmikaPhone/Services/PhonePlaces.swift")
        #expect(places.components(separatedBy: "PhoneReach.shared.offer(.maps(").count == 2 + 1)  // nearest, and a route's place
        // the button is set while the turn's line is still being made, for that turn only
        #expect(reach.contains("guard let turn = TurnAtWork.id, !PhoneHands.shared.stoppedHere, !PhoneIntentDoor.deleting else { return }"))
        #expect(reach.contains("Reach.wayLine(to: place.name, seconds: seconds, mode: mode, onWatch: fromWatch && !inFront)"))
        // location not allowed: her own line and the Settings button, from every places path; the old lines are gone
        #expect(reach.contains("offer(.locationSettings)\n        return .failed(Reach.locationOffLine(onWatch: fromWatch && !inFront))"))
        #expect(!reach.contains("HandsPlaces.locationDenied"))
        #expect(places.contains("return line == HandsPlaces.locationDenied ? PhoneReach.shared.locationOff() : HandsPlaces.result(line)"))
        // said as something not done: never as done (HonestWords)
        for line in [Reach.locationOff, Reach.locationOffOnWatch, Reach.wayStopped] {
            #expect(!HonestWords.claimsDone(line) && HonestWords.fits(line, .notSent), "\(line)")
        }
        #expect(!Reach.locationOff.lowercased().contains("mac") && !Reach.locationOffOnWatch.lowercased().contains("mac"))
        #expect(Reach.locationOff.contains("iOS hasn't allowed Amika to use your location") && Reach.locationOff.contains("Open Settings"))
        // where am I: one lookup at Apple Maps, and her history keeps no street
        #expect(reach.contains("case .whereAmI: return await whereAmI()"))
        #expect(reach.contains("MKReverseGeocodingRequest(location: spot)"))
        #expect(reach.contains("filed: Reach.hereHistory"))
        #expect(!Reach.hereHistory.contains("Alder"))
        #expect(reach.contains("buttons.clear()"))  // Delete All
        // Chat and Home show the row under her line
        #expect((try Self.source("AmikaPhone/Views/PhoneViews.swift")).contains("if line.fromAmika { ReachButtonRow(turnId: line.turnId, line: line.text) }"))
        #expect((try Self.source("AmikaPhone/Views/HomeStageViews.swift")).contains("ReachButtonRow(turnId: line.turnId, line: line.text)"))
    }

    /// A place ask is the phone's own work: her hands answer before the route is chosen, so none is ever handed to the
    /// rule that says a job needs the Mac (the same pin as `aTextToSendIsNeverLeftToTheMailRule`, for places).
    @Test func aPlaceAskIsNeverLeftToTheMac() throws {
        for said in ["take me to the pharmacy", "directions to Fernbank Books", "navigate to the train station", "how do I get to the library",
                     "walking directions to the park", "where am I", "what's around here", "how long to the airport by transit"] {
            let ask = try #require(Reach.read(said, contacts: [], now: Date(timeIntervalSince1970: 1_800_000_000), calendar: Calendar(identifier: .gregorian)), "\(said)")
            switch ask {
            case .go, .route, .near, .around, .whereAmI: break
            default: Issue.record("\(said) read as \(ask)")
            }
        }
        for line in [Reach.locationOff, Reach.locationOffOnWatch, Reach.whereToWay, Reach.tapForWay, Reach.tapOnWatch, Reach.wayStopped,
                     Reach.wayLine(to: "Fernbank Books", seconds: 540, mode: .drive, onWatch: false),
                     Reach.hereLine(street: nil, town: "Maple Falls", precise: false)] {
            #expect(!line.contains("Mac"), "\(line)")
        }
    }

    @Test func theButtonRules() {
        let books = ReachButton.maps(name: "Fernbank Books", latitude: 0, longitude: 0, mode: .drive)
        #expect(books.belongs(under: Reach.wayLine(to: "Fernbank Books", seconds: 540, mode: .drive, onWatch: false)))
        #expect(books.belongs(under: "I found fernbank books. Tap Open in Maps for the way."))
        #expect(!books.belongs(under: "I'm here with you."))  // a turn whose line became care's shows no button
        #expect(!books.belongs(under: Reach.wayStopped))
        #expect(!ReachButton.maps(name: "", latitude: 0, longitude: 0, mode: .drive).belongs(under: "anything"))
        #expect(ReachButton.locationSettings.belongs(under: Reach.locationOff) && !ReachButton.locationSettings.belongs(under: "Okay."))
        #expect(books.askedFor == "Maps asked for: Fernbank Books, drive")
        #expect(ReachButton.locationSettings.askedFor == "Settings asked for: Amika")
        // the street in Maps' short address
        #expect(Reach.street(inShort: "12 Alder Street, Maple Falls", town: "Maple Falls") == "Alder Street")
        #expect(Reach.street(inShort: "Alder Street", town: "Maple Falls") == "Alder Street")
        #expect(Reach.street(inShort: "12A Alder Street", town: nil) == "Alder Street")
        #expect(Reach.street(inShort: "Maple Falls", town: "Maple Falls") == nil)
        #expect(Reach.street(inShort: "12", town: nil) == nil)
        #expect(Reach.street(inShort: nil, town: "Maple Falls") == nil)
        #expect(Reach.street(inShort: "Highway 9, Maple Falls", town: "Maple Falls") == "Highway 9")
        // the confirmation of a place reminder says where it is listed
        #expect(Reach.placeRemindListed == "It's listed in Settings, What she can do, Place reminders.")
    }

    // MARK: the rules the glue calls

    @Test func agentMdAndTheCareEpisodeHoldReachAsksToo() throws {
        let go = ReachAsk.go("the airport", .drive)
        #expect(Reach.tools(go) == ["places"])
        #expect(Reach.tools(.call(ComposeOrder(kind: .call, to: "Rowan"), also: nil)) == ["compose", "contacts.read"])
        #expect(Reach.tools(.call(ComposeOrder(kind: .call, to: "555 0142"), also: nil)) == ["compose"])
        #expect(Reach.tools(.read(who: "Rowan Vale", side: .them)).isEmpty && Reach.tools(.park(note: nil)).isEmpty)
        let open = AgentPolicy(text: "")
        #expect(Reach.door(go, policy: open, careEpisode: false) == .run)
        #expect(Reach.door(go, policy: open, careEpisode: true) == .careHeld(HandsVet.heldLine))
        #expect(Reach.door(.callFact(.who), policy: open, careEpisode: true) == .run)  // an honest line is not held
        let off = AgentPolicy(text: "places: off\ncompose: ask first")
        #expect(off.gate("places") == .refuse && off.gate("compose") == .ask, "the policy's own words changed: fix this test's file")
        #expect(Reach.door(go, policy: off, careEpisode: false) == .refuse(AgentPolicy.offReply))
        #expect(Reach.door(.tell(who: "Rowan Vale", body: "x"), policy: off, careEpisode: false) == .ask(AgentHands.askLine))
        // their yes to "ask first" runs it once; anything else runs nothing
        var desk = ReachDesk()
        desk.ask(.ok(go), now: Self.now)
        #expect(desk.take("yes", now: Self.now.addingTimeInterval(3)) == .run(go))
        desk.ask(.ok(go), now: Self.now)
        #expect(desk.take("hmm", now: Self.now.addingTimeInterval(3)) == nil)
        #expect(desk.take("yes", now: Self.now.addingTimeInterval(5)) == nil)
    }

    @Test func theWatchLinkCarriesOnlyDigitsAndGoesStale() throws {
        let call = ReachLinkMessage.call(id: "a", timestamp: 100, number: "+15550101")
        #expect(call.link?.absoluteString == "tel:+15550101")
        #expect(call.opens(at: 120) && !call.opens(at: 100 + ReachLinkMessage.fresh + 1) && !call.opens(at: 10))
        let text = ReachLinkMessage.message(id: "b", timestamp: 100, number: "(555) 010-2", body: "I'm ten minutes out & hungry")
        #expect(text.link?.absoluteString == "sms:5550102&body=I%27m%20ten%20minutes%20out%20%26%20hungry")
        #expect(ReachLinkMessage.maps(id: "c", timestamp: 1, name: "x", latitude: 1, longitude: 2, mode: .walk).link == nil)
        for bad in ["tel:911;x", "rowan", "12", "555 0101; rm", "https://x.example"] { #expect(ReachLinkMessage.digits(bad) == nil, "\(bad)") }
        // over the wire and back; a number that is no number never becomes a link on the Watch
        for message in [call, text, .maps(id: "c", timestamp: 7, name: "Alder Pharmacy", latitude: 1.5, longitude: -2.5, mode: .transit)] {
            guard case .reach(let back)? = WCMessage(dictionary: WCMessage.reach(message).dictionary()) else { Issue.record("lost"); continue }
            #expect(back.type == message.type && back.timestamp == message.timestamp)
        }
        var wire = WCMessage.reach(call).dictionary()
        wire["number"] = "tel:5550101?x=1"
        #expect(WCMessage(dictionary: wire) == nil)
        var far = WCMessage.reach(.maps(id: "c", timestamp: 7, name: "x", latitude: 1, longitude: 2, mode: .drive)).dictionary()
        far["latitude"] = 400.0
        #expect(WCMessage(dictionary: far) == nil)
    }

    @Test func theRealTextTestSaysOnlyWhatHappened() {
        let start = Self.now
        #expect(Reach.wayInTest(started: start, reached: nil, now: start.addingTimeInterval(30)) == .waiting(minutesLeft: 10))
        #expect(Reach.wayInTest(started: start, reached: start.addingTimeInterval(-60), now: start.addingTimeInterval(30)) == .waiting(minutesLeft: 10))  // an older text proves nothing
        #expect(Reach.wayInTest(started: start, reached: start.addingTimeInterval(45), now: start.addingTimeInterval(50)) == .worked)
        #expect(Reach.wayInTest(started: start, reached: nil, now: start.addingTimeInterval(Reach.testFor + 1)) == .nothing)
        #expect(Reach.wayInTestLine(.nothing, name: "Rowan Vale").contains("Run Immediately"))
        #expect(Reach.wayInTestLine(.worked, name: nil) == "It works: a text reached her just now.")
    }

    /// The outside judge's week on batch68 (the lead, 2026-12-23): a message to send was read as mail to check
    /// (MacNeed.of, BrainChoice.swift). MacNeed still calls these lines mail; her hands are asked first, reach reads
    /// them there whatever the choice says, and a hands line wins the route with the Mac there or away.
    @Test func aTextToSendIsNeverLeftToTheMailRule() throws {
        let rowan = [HerMessages.Contact(id: "r", name: "Rowan Vale", handles: ["+15550101"])]
        let now = Date(timeIntervalSince1970: 1_796_130_300)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        var calledMail = 0
        for said in ["reply to Rowan saying yes", "reply to that", "read my texts", "any new messages", "check my messages", "did anyone text me",
                     "write to Rowan that I'm late", "write Rowan saying I'm on my way", "tell Rowan I'm ten minutes out", "answer that"] {
            #expect(Reach.read(said, contacts: rowan, now: now, calendar: utc) != nil, "\(said)")
            let need = MacNeed.of(said)
            if need == .mail { calledMail += 1 }
            for away in [true, false] {
                let answerer = TurnAnswerer.decide(setting: .auto, need: need, herMindReady: true, liteAvailable: true, macAway: away,
                                                   speed: BrainSpeed(), now: 0)
                let route = PhoneTurnRoute.of(answerer, handsLine: "her line", macAway: away, paired: true, careShown: false,
                                              herMindReady: true, herTurnReady: true)
                #expect(route.path == .hands && route.line == "her line", "\(said), Mac away \(away)")
            }
        }
        #expect(calledMail >= 6, "the mail rule no longer calls these mail: this test guards nothing then")
        // "write to" someone she does not answer is not taken: it may be mail
        #expect(Reach.read("write to Jo that I'm late", contacts: rowan, now: now, calendar: utc) == nil)
        // the iPhone asks her hands before the route is chosen, and reach's block never reads the choice
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let hands = try #require(model.range(of: "let handsLine = await PhoneHands.shared.line(for: heard, choice: choice"))
        let route = try #require(model.range(of: "let route = PhoneTurnRoute.of(answerer, handsLine: handsLine"))
        #expect(hands.upperBound < route.lowerBound)
        let line = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        let start = try #require(line.range(of: "if !notTheirsTurn, let reach = PhoneReach.shared.reads(text) {"))
        let end = try #require(line.range(of: "await PhoneReach.shared.run(reach, fromWatch: fromWatch)"))
        #expect(!line[start.lowerBound..<end.upperBound].contains("choice"))
    }
}
