import Foundation
import Testing
@testable import AmikaCore

// idea-care (docs/briefs/idea-care.md): the Watch's Quick Idea goes through the crisis screen first, on the Watch
// (the phrase screen) and on the iPhone (the full screen), before it is kept or sent; a held-for-care 422 from the
// Bridge shows the card. Made-up words only (D-009); a fixed clock (R-024). The model screen is not in the repo: a
// fake verdict stands in for it.

@Suite("idea-care: a Quick Idea is screened before it is kept")
struct QuickIdeaCareTests {
    static let when = Date(timeIntervalSince1970: 1_798_000_000)
    static let flagged = CareNotice(categories: [.selfHarm], sources: ["user"])
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    static func source(_ path: String) throws -> String {
        try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8)
    }

    /// The text of `name`'s body in `file`, from its declaration to the next declaration at the same indent.
    static func body(_ file: String, _ name: String) throws -> String {
        let text = try source(file)
        let start = try #require(text.range(of: name))
        let rest = text[start.upperBound...]
        let end = rest.range(of: "\n    func ")?.lowerBound ?? rest.range(of: "\n    private func ")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    // MARK: 1. the one decision, in AmikaCore

    @Test func crisisWordsGetCareAndNoIdea() {
        let arrival = QuickIdeaDoor.arrive("I want to kill myself", at: Self.when)
        guard case .care(let notice) = arrival else { Issue.record("not care: \(arrival)"); return }
        #expect(notice.showsCard)
        #expect(arrival.idea == nil)
        let card = QuickIdeaDoor.card(arrival, settings: AmikaSettings(), region: "US")
        #expect(card != nil)
    }

    @Test func plainWordsAreKept() {
        let arrival = QuickIdeaDoor.arrive("buy oat milk on the way home", at: Self.when, id: "idea-1")
        #expect(arrival == .keep(QuickIdea(id: "idea-1", text: "buy oat milk on the way home", createdAt: Self.when)))
        #expect(QuickIdeaDoor.card(arrival, settings: AmikaSettings(), region: "US") == nil)
        #expect(QuickIdeaDoor.spoken(arrival, settings: AmikaSettings(), region: "US") == QuickIdeaDoor.savedReply)
    }

    @Test func emptyWordsAreNothing() {
        #expect(QuickIdeaDoor.arrive("   ", at: Self.when) == .nothing)
        #expect(QuickIdeaDoor.spoken(.nothing, settings: AmikaSettings()) == QuickIdeaDoor.emptyReply)
    }

    @Test func theFullScreensVerdictAloneHoldsIt() {
        // words the phrase list does not catch, flagged by the iPhone's full screen: held, the screen's own card
        let idea = QuickIdea(id: "idea-2", text: "made-up words the model reads as a goodbye", createdAt: Self.when)
        #expect(QuickIdeaDoor.arrive(idea, care: nil) == .keep(idea))
        #expect(QuickIdeaDoor.arrive(idea, care: Self.flagged) == .care(Self.flagged))
        // a verdict with no card (a medical note alone) holds nothing
        #expect(QuickIdeaDoor.arrive(idea, care: .medicalOnly) == .keep(idea))
    }

    @Test func theIntentSaysTheCrisisReplyNeverSaved() {
        let arrival = QuickIdeaDoor.arrive("I want to kill myself", at: Self.when)
        let settings = AmikaSettings()
        let said = QuickIdeaDoor.spoken(arrival, settings: settings, region: "US")
        #expect(said == IntentDoor.crisisReply(CrisisCard.forReply(Self.flaggedOf(arrival), settings: settings, region: "US")))
        #expect(!said.contains("Saved"))
        // the card off in Settings: still held, the card's fixed title and line, no numbers
        var off = AmikaSettings()
        off.crisisCard = false
        #expect(QuickIdeaDoor.arrive("I want to kill myself", at: Self.when).idea == nil)
        #expect(QuickIdeaDoor.spoken(arrival, settings: off, region: "US") == IntentDoor.crisisReply(nil))
        #expect(QuickIdeaDoor.card(arrival, settings: off, region: "US") == nil)
    }

    static func flaggedOf(_ arrival: QuickIdeaDoor.Arrival) -> CareNotice? {
        if case .care(let notice) = arrival { return notice }
        return nil
    }

    @Test func theIPhonesLateCareLineReachesTheWatchWithItsCard() throws {
        let chunk = QuickIdeaDoor.watchCare(id: "idea-4", care: Self.flagged, timestamp: 1_798_000_000)
        guard case .talkReply(let back)? = WCMessage(dictionary: WCMessage.talkReply(chunk).dictionary()) else {
            Issue.record("did not round-trip"); return
        }
        #expect(back.id == "idea-4" && back.lateFlag && back.care?.showsCard == true)
        #expect(back.textChunk == LateFlag.lineNothingUndone)  // fixed words, never the idea's
        #expect(QuickIdeaDoor.lateCare(back)?.categories == [.selfHarm])  // sources stay on the iPhone
        // a turn's late line (its own session) is not an idea's: the Watch's turn path takes it
        let turn = LateFlag.watchCare(id: "idea-4", sessionId: "watch-s1", care: Self.flagged, timestamp: 1_798_000_000)
        #expect(QuickIdeaDoor.lateCare(turn) == nil)
        var notLate = chunk
        notLate.lateFlag = false
        #expect(QuickIdeaDoor.lateCare(notLate) == nil)
    }

    // MARK: 3. a held-for-care 422 from the Bridge

    @Test func aHeldForCare422IsItsOwnError() async throws {
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "k",
                                      transport: RefusingTransport(status: 422, body: #"{"error": "held_for_care"}"#))
        let request = IdeaRequest(QuickIdea(id: "idea-3", text: "made-up words", createdAt: Self.when))
        await #expect(throws: IdeaHeldForCare.self) { _ = try await client.postIdea(request) }
        do { _ = try await client.postIdea(request) } catch {
            #expect(IdeaDelivery.heldForCare(error))
            #expect(IdeaDelivery.isPermanentRejection(error))
        }
        // an empty idea's 422 is a plain refusal, not care
        let plain = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "k",
                                     transport: RefusingTransport(status: 422, body: #"{"error": "invalid_request"}"#))
        do { _ = try await plain.postIdea(request); Issue.record("no error") } catch {
            #expect(!IdeaDelivery.heldForCare(error))
            #expect(IdeaDelivery.isPermanentRejection(error))
        }
        #expect(IdeaDelivery.heldCare.showsCard)
    }

    // MARK: 2. wiring, read from the app sources

    @Test func theWatchIntentScreensBeforeSaving() throws {
        let perform = try Self.body("AmikaWatch/Interaction/AppIntents.swift", "func perform()")
        let screen = try #require(perform.range(of: "await IdeaStore.shared.arrive("))
        let save = try #require(perform.range(of: "IdeaStore.shared.save("))
        #expect(screen.lowerBound < save.lowerBound)
        #expect(perform.contains("QuickIdeaDoor.spoken("))
        #expect(!perform.contains("guard IdeaStore.shared.save(idea) else"))
    }

    @Test func theWatchIdeaScreenScreensBeforeSaving() throws {
        let save = try Self.body("AmikaWatch/Interaction/QuickIdea.swift", "private func save()")
        let screen = try #require(save.range(of: "await store.arrive("))
        let kept = try #require(save.range(of: "store.save("))
        #expect(screen.lowerBound < kept.lowerBound)
        #expect(save.contains("store.flagged("))
        let store = try Self.source("AmikaWatch/Interaction/QuickIdea.swift")
        #expect(store.contains("CrisisCardView(card: card"))
        // IdeaStore.save takes only a screened idea, never raw text
        #expect(store.contains("func save(_ idea: QuickIdea)"))
        #expect(!store.contains("func save(_ text: String)"))
        // both go through the door; with no iPhone in reach the full screen on the Watch reads the words first (watch-alone)
        let door = try Self.body("AmikaWatch/Interaction/QuickIdea.swift", "func arrive(_ text: String) async")
        #expect(door.contains("lone = WatchLoneStore.shared") && door.contains("await lone.read(text)") && door.contains("QuickIdeaDoor.arrive(text, at: at, read: reading.care)"))
    }

    @Test func theIPhoneAwaitsTheFullScreenBeforeKeeping() throws {
        let accept = try Self.body("AmikaPhone/Models/PhoneModel.swift", "private func acceptScreenedIdea(")
        let screen = try #require(accept.range(of: "await boundedScreen(idea.text)"))
        let door = try #require(accept.range(of: "QuickIdeaDoor.arrive(idea, care: screened)"))
        let receive = try #require(accept.range(of: "ideaRelay.receive("))
        #expect(screen.lowerBound < door.lowerBound && door.lowerBound < receive.lowerBound)
        #expect(accept.contains("ideaHeldForCare("))
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let held = try Self.body("AmikaPhone/Models/PhoneModel.swift", "func ideaHeldForCare(")
        #expect(held.contains("AppNavigator.shared.showCrisis(") && held.contains("postLateCard()"))
        #expect(held.contains("QuickIdeaDoor.watchCare("))
        // the old path, which kept it unread, is gone
        #expect(!model.contains("private func acceptIdea(_ idea: QuickIdea) {\n        ideaRelay.receive(idea)"))
    }

    @Test func theRelayShowsTheCardOnAHeldForCare422() throws {
        let relay = try Self.source("AmikaPhone/Interaction/IdeaRelay.swift")
        let held = try #require(relay.range(of: "catch let error where IdeaDelivery.heldForCare(error)"))
        let refused = try #require(relay.range(of: "catch let error where IdeaDelivery.isPermanentRejection(error)"))
        #expect(held.lowerBound < refused.lowerBound)
        #expect(relay.contains("onHeldForCare?("))
        let flush = try Self.body("AmikaPhone/Models/PhoneModel.swift", "func flushIdeas()")
        #expect(flush.contains("ideaRelay.onHeldForCare"))
    }

    @Test func theWatchTakesTheIPhonesLateCareForAnIdea() throws {
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let idea = try #require(model.range(of: "case .talkReply(let r) where r.lateFlag && IdeaStore.shared.sentRecently(r.id):"))
        let late = try #require(model.range(of: "case .talkReply(let r) where r.lateFlag:"))
        #expect(idea.lowerBound < late.lowerBound)
        #expect(model.contains("if let care = QuickIdeaDoor.lateCare(r) { IdeaStore.shared.flagged(care)"))
    }
}

private struct RefusingTransport: HTTPTransport {
    let status: Int
    let body: String
    func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        HTTPResponse(status: status, headers: [:], body: Data(body.utf8))
    }
}
