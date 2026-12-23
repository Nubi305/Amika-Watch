// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import ActivityKit
import AVFoundation
import Foundation
import Observation
import UIKit
import UserNotifications
import AmikaCore

struct ChatLine: Identifiable, Equatable {
    let id = UUID()
    let fromAmika: Bool
    let text: String
    let at: Date
    /// Lite Amika (docs/LITE.md): "lite" lines are labelled in Chat.
    var mode: ReplyMode = .full
    /// Crisis care (D-31, docs/CRISIS.md): the Bridge's guard flagged this turn; Chat shows the card after this line.
    /// Kept in memory with the line only, never saved.
    var care: CareNotice? = nil
    /// The turn this line is part of, where one is known (TurnDoor.reply: an intent's line is its own turn's).
    var turnId: String? = nil
    /// phone-look: who looked at the picture this answer is about ("Looked on this iPhone", "Your Mac looked").
    var caption: String? = nil
}

/// The iPhone app: relay Watch <-> Bridge (spec 4.2), own the camera, settings and Keychain.
@MainActor
@Observable
final class PhoneModel {
    /// SOUL.md: a change she proposed by talking, waiting for the Save card or their yes (PhoneSoul.talk).
    var soulProposal: SoulProposal?
    /// What the Bridge field holds. Empty until he pairs or saves one: the example address is hint text only
    /// (BridgePairing.hint), never an address a request goes to.
    var bridgeURL = UserDefaults.standard.string(forKey: "amika.bridgeURL") ?? ""
    var apiKey = PhoneModel.uiTestBridgeKey ?? KeychainManager.read() ?? ""
    /// A Mac is paired (an address and a key), or a UI test's stand-in Bridge is: what Home's Mac-only parts ask
    /// (PhoneOnlyWording, the gap check's item 7). Same reading as Delete All's.
    var macPaired: Bool {
        DeleteAll.macPaired(savedBridgeURL: UserDefaults.standard.string(forKey: "amika.bridgeURL"), apiKey: apiKey,
                            uiTestBridge: PhoneWiring.uiTestBridge != nil)
    }
    var settings: AmikaSettings = PhoneModel.loadSettings()
    private(set) var bridgeStatus = "Not checked"
    private(set) var openAmikaStatus = "-"
    private(set) var urlWarning: String?
    private(set) var digest: DigestResponse?
    private(set) var digestError: String?
    private(set) var chat: [ChatLine] = [] {
        didSet {
            wiring.chatChanged(chat)
            // Her new reply, just in: a gesture when its words call for one (AliveCue.chatLine; BodyCue).
            if chat.count == oldValue.count + 1, let line = chat.last, line.fromAmika, oldValue.last?.id != line.id {
                SpeaksFirstPhone.book.herReply(line.text, at: Date())  // care-after: she asked how they are, whoever's mind wrote it
                let heard = chat.dropLast().last { !$0.fromAmika }?.text
                AliveCue.chatLine(heard: heard, reply: line.text, care: line.care != nil, at: line.at)
            }
        }
    }

    /// speaks-first: her lines that have rung go into Chat at their ring time, in order, once each (no turnId: the turn
    /// door never hands one back as a reply).
    /// `id`: her booking's identifier as the line's turn (no person's turn: the door never takes it for one).
    func addHerRungLines(_ lines: [(id: String, text: String, at: Date)]) {
        for line in lines where !chat.contains(where: { $0.fromAmika && $0.text == line.text && $0.at == line.at }) {
            let i = chat.firstIndex { $0.at > line.at } ?? chat.endIndex
            chat.insert(ChatLine(fromAmika: true, text: line.text, at: line.at, turnId: line.id), at: i)
        }
    }
    /// alive-phone step 2: her greeting when the app opens or comes back (PhoneOpenGreeting), as her line in Chat. Its
    /// own id as the line's turn (no person's turn: the door never hands one back as a reply).
    func addHerGreeting(_ text: String, at date: Date) {
        chat.append(ChatLine(fromAmika: true, text: text, at: date, turnId: "greeting-" + UUID().uuidString))
    }
    /// phone-wiring: what the screens added in docs/SPEC_STATUS.md 2.6 and 2.10 need (Models/PhoneWiring.swift).
    let wiring = PhoneWiring()
    private(set) var lastLook: (text: String, at: Date)?
    private(set) var cameraLog: [String] = []
    private(set) var watchReachable = false
    var digestSearch = ""
    // Amika Lab (docs/LAB.md)
    let lab = PhoneLab()

    private let connectivity: PhoneConnectivityManager
    private let camera = CameraManager()
    /// The Watch turn door's state (AmikaCore WatchTurnDoor, moved from here after round 53 with no change of
    /// behaviour): the Talks half arrived and over, the ones dropped by Delete All, and whether a Delete All runs.
    @ObservationIgnored private var watchDoor = WatchTurnDoor(marker: { DeleteAll.Unfinished.pending(.standard) }, wipeStartedAt: DeleteAll.LastStart.read(.standard))
    /// Each talk's upload rate, from its chunks' `audio_format` (D-47: 16 kHz; an older Watch sends 24 kHz).
    private var talkRates: [String: Int] = [:]
    /// Her last replies to the Watch, kept so a `chunk_missing` is answered (docs/PERF.md). Oldest dropped after 4.
    private var replyRelays: [(id: String, relay: ReplyRelay)] = []
    /// Her replies being made on this iPhone, by turn: Delete All stops them (fable-review-app round 11).
    private var turnStops: [String: () -> Void] = [:]
    /// Per talk id: the iPhone hears the end of speech and tells the Watch (speech_ended), which may miss it on its own.
    @ObservationIgnored private var speechEnds: [String: PhoneSpeechEnd] = [:]

    // The turn door (TurnDoor): stored here, for an extension may not hold stored properties (the Mac compile).
    /// The one hook for every person's turn (all six TurnDoor.Source: the door's callers, the iPhone's own turns and
    /// the Watch's): speaks-first's care hold reads it, and nothing else reports a turn's screen. Its first tell is
    /// the turn id, where it came from and TurnDoor.Screened (`unknown` when the screen did not finish, never "clear"
    /// without one that ran); after `unknown` only, a second when the screen really ends, flagged or clear
    /// (TurnDoor.Reports: at most two, nothing after flagged or clear).
    /// Their words of a turn, as Chat has them (speaks-first reads an ask for space from them); nil if not in Chat.
    func said(_ turnId: String) -> String? {
        TurnDoor.said(chat, turn: turnId, turnId: \.turnId, hers: \.fromAmika, text: \.text)
    }

    var onScreened: (@MainActor (_ turnId: String, _ source: TurnDoor.Source, _ screened: TurnDoor.Screened) -> Void)?

    /// Ways-in's crisis sheet (reviewer round 42-3, AmikaCore CrisisSheetRule): whether the door still holds turn `id`,
    /// and whether its card is already beside her line in Chat. Delete All's notice is not counted (round 49-4): its
    /// card is drawn only in Chat's composer, which may not be the screen in front, so the cover shows the card too.
    func crisisCardState(turn id: String) -> (turnOpen: Bool, cardShown: Bool) {
        (reports.isOpen(id), cards.isUp(id) || chat.contains { $0.turnId == id && $0.care?.showsCard == true })
    }

    /// care-after M5 (AmikaCore TurnCards): the crisis cards that are up before her line has landed. Raised the moment
    /// anything flags a turn; Chat and Home draw it, and her line takes it over in place. What is up is kept as turn
    /// ids only (PhoneWiring.keepCards) until the line with its card is on disk, so a relaunch does not lose it.
    private(set) var cards = TurnCards() {
        didSet { if cards.early != oldValue.early { wiring.keepCards(cards, landed: hasCard) } }
    }
    /// Message E (care-after): the flagged turns, and the check a mind's words must pass on a care turn (CareReply).
    @ObservationIgnored private var careTurns = CareTurns()
    /// The one card to draw that no line of hers carries yet.
    var earlyCard: TurnCards.Early? { cards.early.isEmpty ? nil : cards.shown(landed: hasCard) }
    /// Person's turns under way on either device, until their screen's end: a late flag waits for its turn to end
    /// before it touches Chat, and only a turn under way takes a card at its end.
    @ObservationIgnored private var runningTurns: Set<String> = []

    /// The door's turn: its id, the kind its path marked, its caller's screen callback. nil for every other turn.
    private struct DoorTurn {
        let id: String
        var kind: TurnDoor.Kind?
        let screened: @MainActor (TurnDoor.Screened) -> Void
    }
    @ObservationIgnored private var door: DoorTurn?
    /// Door callers waiting, in the order they came (round 32-9): the first goes when nothing is busy.
    @ObservationIgnored private var doorWaiters: [String] = []
    /// review-53 MUST 3: a door caller's ear for its turn's late verdict (the screen told `unknown` first, then ended),
    /// by turn id; told once, then gone (and gone TurnDoor.lateWait after the turn ends, if none came).
    @ObservationIgnored private var lateTells: [String: @MainActor (TurnDoor.Screened) -> Void] = [:]
    /// Watch turns under way (round 32-4), by id: the door waits for them as for the iPhone's own. Every exit of a
    /// Watch turn ends its hold (a `defer`); Delete All clears them; a hold past TurnDoor.Holds.limit is not waited on.
    @ObservationIgnored private var watchTurns = TurnDoor.Holds()
    /// crisis-late (D-67001): the Watch's recent turns and their sessions, so a late crisis flag reaches the wrist.
    @ObservationIgnored private var watchSessions: [(id: String, session: String)] = []
    /// watch-alone: the recent turns the Watch did by itself.
    @ObservationIgnored private var doneOnWatch: [String] = []

    /// Every person's turn tells its screen once (TurnDoor.Reports): begun where the turn starts (phoneTurn, the
    /// Watch's answerText and answerAudio), told by the first screen that ran, ended with the turn.
    @ObservationIgnored private var reports = TurnDoor.Reports()
    /// App Intent turns under way (ways-in, reviewer round 38-5), by id, with their screen's first tell once it came:
    /// the app speaks such a turn's reply only when Siri gave no line of hers (IntentDoor.appSpeaks).
    @ObservationIgnored private var intentTurns: [String: TurnDoor.Screened?] = [:]

    /// Whether the app may speak turn `id`'s reply itself (Voice and quiet hours are checked where it is called).
    private func appSpeaks(_ id: String) -> Bool {
        IntentDoor.appSpeaks(intentTurn: intentTurns[id] != nil, firstScreen: intentTurns[id] ?? nil)
    }

    // Listen-ahead (docs/briefs/listen-ahead.md, AmikaCore SpeculativeTurn): her ears and mind start at his pause
    @ObservationIgnored private var speculative: [String: SpeculativeTurn] = [:]
    @ObservationIgnored private var speculativeChunks: [String: [Int: Data]] = [:]
    @ObservationIgnored private var heldTalks: [String: HeldTalk] = [:]
    @ObservationIgnored private var confirmedTalks: [String: HeldTalk] = [:]
    private var digestETag: String?
    private var ticker: Timer?
    // Lite Amika (docs/LITE.md): the on-device fallback when the PC is asleep.
    private(set) var liteSwitch = LiteSwitch()
    private(set) var liteAvailability: LiteAvailability = .unknown
    private(set) var persona: PersonaSummary = PhoneModel.loadPersona()
    private(set) var liteHistory: LiteHistory = PhoneModel.loadLiteHistory()
    /// Which turn kept which Lite turn, for a crisis flag that comes later (review-62).
    @ObservationIgnored private var liteFiled = LiteFiled()
    private(set) var liteDraft = ""
    /// What of the streamed Lite answer may be shown (AmikaCore LiteDraft): whole sentences through the same honesty
    /// rule as the finished answer, so no sentence it drops is ever on screen.
    @ObservationIgnored private var liteDrafting = LiteDraft(userText: "")
    /// Delete All is under way (easy setup: the Watch is not told "Ready" while the iPhone's stores go, review S4).
    /// Re-review note 2: while it runs, Quick Ideas from the Watch wait; one from before it is dropped.
    var isWipingAll: Bool { watchDoor.wiping }
    /// Round 46-1, 48-1, 48-3: what turns refused during Delete All got, shown over the field: the fixed line until
    /// the last run returns, the crisis card (once a refused line was flagged) until a turn is next taken on either
    /// device. Nothing of his words is kept.
    private(set) var busyNotice = DeleteAll.Notice()
    @ObservationIgnored private var heldIdeas: [QuickIdea] = []
    /// Watch flags (review-69) said after Delete All was pressed: taken once it ends.
    @ObservationIgnored private var heldFlags: [WatchCareFlag] = []
    /// watch-link step 9: which Quick Ideas were taken (acked) or are being screened (AmikaCore QuickIdeaArrivals).
    @ObservationIgnored private var ideaArrivals = QuickIdeaArrivals()
    /// Delete All (review N7): lite uploads on their way, and how many times lite data was wiped.
    @ObservationIgnored private var liteUploadsInFlight = 0
    @ObservationIgnored private var liteWipes = 0
    private let lite = LiteAmika()
    private var personaFetchedAt: TimeInterval = -.infinity  // one brain GET an hour at most (review note 11)
    private var bridgeSettings = BridgeSettingsSync()  // the Bridge's copy of `settings` (spec 16.8)
    /// Replies dictated on the Watch: what was answered, so the Watch's retry of one is not a second email.
    @ObservationIgnored private var replyDesk = PhoneModel.loadReplyDesk()

    init(connectivity: PhoneConnectivityManager = .shared) {
        self.connectivity = connectivity
        connectivity.onMessage = { [weak self] in self?.handle($0) }
        PhoneNeedsYou.shared.attach(self)  // needs-you: Chat's lines (what they told her since) and macPaired
        // crisis-late (D-67001): a deed that cannot be taken back waits for the turn's own verdict, with no limit
        PhoneHands.shared.stopped = { [weak self] id in self?.turnsAtWork.isStopped(id) ?? false }  // Stop while they work
        PhoneHands.shared.pastBound = { [weak self] id in self?.pastBound(id) }
        PhoneHands.shared.fullVerdict = { [weak self] id, text in await self?.turnVerdict(id, text, deed: true) }
        connectivity.onWatchReachability = { [weak self] in self?.watchReachable = $0 }
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkAssemblers() }
        }
        ticker?.tolerance = 0.05  // 10% (swiftui-pro round 2): the system may batch this wake with others
        liteAvailability = lite.availability
        if ProcessInfo.processInfo.arguments.contains("-AmikaSeedLite") { seedLiteForUITest() }
        if ProcessInfo.processInfo.arguments.contains("-AmikaSeedCrisis") { seedCrisisForUITest() }
        // Spec 17.3: poll the Bridge's health every 5 minutes and tell the Watch (spec 16.10 rows). Resilience: the
        // timer is PhoneResilience's, so a Bridge that is down is asked with backoff, and not at all while offline.
        PhoneResilience.shared.attach(self)
        wireAlwaysListening()
        configureLab()
        ArtPackSync.shared.client = { [weak self] in try? self?.client() }
        ArtPackSync.shared.lookChanged = { [weak self] in self?.herLookChanged() }
        ArtPackSync.shared.keptRead = { [weak self] in self?.publishPet() }
        wiring.attach(self)
        injectWatchRepliesForUITest()
        PhonePocket.shared.injectTalkForUITest()  // phone-pocket's simulator test (DEBUG, simulator only)
        // 42-1: the app was killed in a Delete All: it finishes now. Until it has, no turn is taken (refusesTurns) and
        // her memory is not opened (PhoneHerMind.prepareIfReady reads the same marker).
        if DeleteAll.Unfinished.pending(.standard) { Task { _ = await self.deleteAllMyData() } }
    }

    /// 42-1: while Delete All runs (or one the app was killed in waits to finish at launch), no turn is taken, from
    /// any source: nothing is shown, sent to her mind or filed, and her memory is not opened again under the wipe.
    private var refusesTurns: Bool { watchDoor.refusesTurns }

    /// 46-1: a turn asked while Delete All runs is not met with silence. A Watch turn gets the fixed line as its reply
    /// (with the card when the phrase backstop flags his typed words); one asked on this iPhone shows it over the
    /// field. Nothing of the turn goes to Chat, her mind, history or a reminder (not `relay`).
    /// 48-2: a Watch turn from before the wipe's start (dropped) is answered here too: the same line while a wipe
    /// runs, the late line once the last one has returned, with the card when his words are flagged.
    /// 49-3: `late` says the late line whatever the wipe's state (a Talk whose last chunk came before the wipe).
    private func refuseDuringWipe(id: String?, sessionId: String?, typed: String?, late: Bool = false) {
        let wiping = refusesTurns && !late
        let line = DeleteAll.Busy.fixed(typed: typed, cardEnabled: settings.crisisCard, wiping: wiping)
        let reply = line.reply
        if let id, let sessionId, TurnOrigin(sessionId: sessionId).repliesToWatch {
            connectivity.began(id)  // a no-op for a turn begun before the wipe: its fence stays
            // 49-3: a fenced turn's fixed line still goes, and nothing else of it. 51-4: written to no file.
            connectivity.sendFixedLine(line, id: id, sessionId: sessionId)
            if reply.care == nil { return }
        }
        busyNotice.refused(reply, wiping: wiping)  // 48-1: a card already shown stays; the line only while wiping
    }

    // MARK: - Bridge

    /// The art-pack proof (.github/workflows/art-proof.yml): `-AmikaUITestBridgeKey <key>` is the key of the real Bridge
    /// the UI test talks to. DEBUG builds on a simulator only; everywhere else the key comes from the Keychain.
    private static var uiTestBridgeKey: String? {
        #if DEBUG && targetEnvironment(simulator)
        ArtProofArguments.value(after: ArtProofArguments.bridgeKey, in: ProcessInfo.processInfo.arguments)
        #else
        nil
        #endif
    }

    /// The saved Bridge's client. Nothing goes out unless a Mac was paired: an address he saved and a key
    /// (BridgePairing, the app review's finding A); otherwise BridgeError.unreachable, read as "the Mac is away".
    func client() throws -> BridgeClient {
        // The UI tests' in-app Bridge (phone-wiring) sends nothing over a network: the hint address is only its name.
        if let inApp = PhoneWiring.uiTestBridge {
            guard let url = URL(string: bridgeURL.isEmpty ? BridgePairing.hint : bridgeURL) else { throw BridgeError.insecureURL("Bridge URL must look like \(BridgePairing.hint)") }
            return try BridgeClient(baseURL: url, apiKey: apiKey, transport: inApp)
        }
        let saved = UserDefaults.standard.string(forKey: "amika.bridgeURL")
        guard let url = BridgePairing.address(saved: saved, apiKey: apiKey) else { throw BridgeError.unreachable(BridgePairing.notPaired) }
        if case .lanHTTP(let warning) = BridgeURLPolicy.check(url) { urlWarning = warning } else { urlWarning = nil }
        // Spec 16.13: "Never send API key over HTTP on public WiFi" (checked on every network change, AmikaCore PublicWiFi).
        if PhoneResilience.shared.blocksPlainHTTP(url) { throw BridgeError.insecureURL(PublicWiFi.warning) }
        return try BridgePairing.client(saved: saved, apiKey: apiKey, transport: URLSessionTransport())
    }

    func saveConnection() {
        bridgeURL = bridgeURL.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(bridgeURL, forKey: "amika.bridgeURL")
        _ = KeychainManager.save(apiKey)
        bridgeSettings.forget()  // a new URL or key may be a Bridge that never had them
        PhoneResilience.shared.connectionSaved()  // and may be on another network: home is learned again
        pushSettings()
    }

    func testConnection() async {
        var bridgeUp = false
        var brainUp = false
        var unreachable = false  // resilience: no answer at all (PC asleep, away from home), not a bad one
        do {
            let health = try await client().health()
            bridgeStatus = "Connected (Bridge \(health.version))"
            openAmikaStatus = health.openamika
            if liteSwitch.recordHealth(reachable: true, openamika: health.openamika, now: nowStamp) { liteCameBack() }
            SpeaksFirstPhone.macAnswered()  // speaks-first: the Mac's scheduler counts again (its first words, not the phone's)
            await refreshPersona()
            bridgeUp = true
            // Amika's art from the PC: download a changed pack in the background (docs/ALIVE.md).
            if let bridge = try? client() { Task { await ArtPackSync.shared.connected(client: bridge) } }
            if let bridge = try? client() { Task { await PhonePresence.shared.connected(client: bridge) } }  // her acknowledgment clips
            brainUp = health.openamika != "down"
            wiring.connectionChecked(health, error: nil)
        } catch let error as BridgeError {
            bridgeStatus = error.userMessage
            wiring.connectionChecked(nil, error: error)
            if case .unreachable = error {
                unreachable = true
                liteSwitch.recordHealth(reachable: false, openamika: nil, now: nowStamp)
            }
        } catch {
            bridgeStatus = "Bridge offline - Check Mac is on"
            unreachable = true
            liteSwitch.recordHealth(reachable: false, openamika: nil, now: nowStamp)
            wiring.connectionChecked(nil, error: .unreachable(""))
        }
        PhoneResilience.shared.healthChecked(bridgeUp: bridgeUp, unreachable: unreachable)  // backoff, cause, Watch report
        liteAvailability = lite.availability
        bridgeSettings.health(reachable: bridgeUp)
        pushSettings()
        // Easy setup (review E1): with no Mac paired there is no Bridge to report, so the Watch is never told
        // "Bridge offline - Check Mac is on" on the iPhone-only path.
        if let report = BridgeStatusReport.message(apiKey: apiKey, bridgeUp: bridgeUp, brainUp: brainUp) {
            connectivity.sendOrQueue(report)
        }
        await flushIdeas()  // Quick Ideas that waited for the Bridge
    }

    func refreshDigest(force: Bool = false, watchAsked: Bool = false) async {
        // Spec 21.4 / 16.3: on cellular or in Low Power an automatic fetch runs once an hour; a tap always goes.
        guard PhoneResilience.shared.allowsDigestFetch(userAsked: force) else { return }
        do {
            switch try await client().digest(device: .phone, etag: digestETag, forceRefresh: force) {
            case .fresh(let fresh, let etag):
                digest = fresh
                digestETag = etag
                digestError = nil
                wiring.digestArrived(fresh)
                petDigestAt = Date()
                publishPet()
                connectivity.pushDigest(DigestPush(id: UUID().uuidString, digest: fresh, timestamp: Date().timeIntervalSince1970))
                bookEveningWithoutWatch()
            case .notModified:
                bookEveningWithoutWatch()
                // Resilience (day-in-life finding): nothing new to push, but the Watch must hear that its digest is
                // still current, or its hourly line stops naming who waits 75 minutes after the last push. A
                // digest_current is about 100 bytes; the whole digest goes again only when the Watch asked for it.
                guard let digest else { break }
                let stamp = Date().timeIntervalSince1970
                if watchAsked {
                    connectivity.pushDigest(DigestPush(id: UUID().uuidString, digest: digest, timestamp: stamp))
                } else {
                    connectivity.sendResilience(.digestCurrent(DigestCurrent(digestId: digest.digestId, timestamp: stamp)))
                }
            }
        } catch let error as BridgeError {
            digestError = error.userMessage
            PhoneResilience.shared.digestFetchFailed()  // a failed fetch does not use up the cellular / Low Power hour
        } catch {
            digestError = "Couldn't load messages"
            PhoneResilience.shared.digestFetchFailed()
        }
    }

    var searchedDigest: [DigestItem] { DigestText.search(shownDigest?.items ?? [], query: digestSearch) }

    /// A reply sent from this iPhone (a notification's Reply): "Sent", or what went wrong in words (AmikaCore ReplyOutcome).
    func sendReply(_ item: DigestItem, text: String) async -> String {
        if let demo = ReplyOutcome.demo(item) { return demo.message }  // a made-up thread (Demo Mode, spec 16.2)
        do {
            let result = try await client().reply(ReplyRequest(threadId: item.id, source: item.source, text: text, confirmed: true))
            if result.success { await refreshDigest(force: true) }
            return ReplyOutcome.of(result, source: item.source).message
        } catch let error as BridgeError {
            return ReplyOutcome.of(error).message
        } catch {
            return ReplyOutcome.of(BridgeError.unreachable(String(describing: error))).message
        }
    }

    /// A reply dictated on the Watch (spec 13, 4.9): AmikaCore WatchReplyDesk decides (unconfirmed, a repeated request,
    /// the Bridge's answer, what the Watch is told); this only carries the messages. The Watch hears first, then the
    /// digest is fetched again (the thread is WAITING now).
    func answerWatchReply(_ ask: ReplyAsk) async {
        let result: ReplyResult
        switch replyDesk.receive(ask, now: Date().timeIntervalSince1970) {
        case .ignore:
            return
        case .answer(let earlier):
            result = earlier
        case .send(let request):
            let outcome: Result<ReplyResponse, Error>
            do { outcome = .success(try await client().reply(request)) } catch { outcome = .failure(error) }
            result = replyDesk.finish(ask, outcome, now: Date().timeIntervalSince1970)
        }
        if let data = try? JSONEncoder().encode(replyDesk) { UserDefaults.standard.set(data, forKey: WatchReplyDesk.storageKey) }
        connectivity.sendOrQueue(.replyResult(result))
        Self.tellReplyObserver(result)
        if result.success { await refreshDigest(force: true) }
    }

    private static func loadReplyDesk() -> WatchReplyDesk {
        guard let data = UserDefaults.standard.data(forKey: WatchReplyDesk.storageKey),
              let saved = try? JSONDecoder().decode(WatchReplyDesk.self, from: data) else { return WatchReplyDesk() }
        return saved
    }

    /// The reply proof (.github/workflows/art-proof.yml, stage "reply"): DEBUG builds on a simulator only. The Watch's requests come
    /// from `-AmikaUITestWatchReply`, one after another, and each answer also goes to the stand-in Watch on this Mac.
    private func injectWatchRepliesForUITest() {
        #if DEBUG && targetEnvironment(simulator)
        let asks = WatchReplyArguments.requests(in: ProcessInfo.processInfo.arguments)
        guard !asks.isEmpty else { return }
        Task { for ask in asks { await answerWatchReply(ask) } }
        #endif
    }

    private static func tellReplyObserver(_ result: ReplyResult) {
        #if DEBUG && targetEnvironment(simulator)
        guard let url = WatchReplyArguments.observerURL(in: ProcessInfo.processInfo.arguments) else { return }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = WatchReplyArguments.body(result)
        URLSession.shared.dataTask(with: request).resume()
        #endif
    }

    // MARK: - Settings (Phone is the source of truth, spec 4.2)

    func pushSettings() {
        if let data = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(data, forKey: "amika.settings") }
        var sync = SettingsSync(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970, settings: settings,
                                bridgeURL: bridgeURL, bridgeConnected: bridgeStatus.hasPrefix("Connected"))
        sync.filesWatchTimers = PhoneSoul.policy().gate("timers") == .run  // watch-alone: `fileDoneOnWatch`
        connectivity.pushSettings(sync)
        Task { await syncBridgeSettings() }
        Task { await SpeaksFirstPhone.planCheckIn() }  // care-after: Morning greeting or quiet hours may have changed
        BedtimePhone.plan(settings: settings)  // heart (D-62): quiet hours or the bedtime switch may have changed
    }

    /// POST /settings when the Bridge's copy is behind: one at a time, newest last; a failure waits for the next change
    /// or the 5-minute health check (BridgeSettingsSync holds the rules and their tests).
    private func syncBridgeSettings() async {
        while let copy = bridgeSettings.next(for: settings) {
            do {
                _ = try await client().updateSettings(copy)
                bridgeSettings.sent(copy)
            } catch {
                bridgeSettings.failed(copy)
                return
            }
        }
    }

    /// A feature's POST got 409 because the Bridge has its switch off (calendar_off, weather_off; docs/CONTEXT.md): the
    /// Bridge may have lost our copy, so send the current settings again (never an older copy).
    func resendBridgeSettings() async {
        bridgeSettings.forget()
        await syncBridgeSettings()
    }

    static func loadSettings() -> AmikaSettings {
        var settings = AmikaSettings()
        if let data = UserDefaults.standard.data(forKey: "amika.settings"),
           let saved = try? JSONDecoder().decode(AmikaSettings.self, from: data) { settings = saved }
        // -AmikaUITest -AmikaUITestCrisisCardOff: Settings > Crisis support's card switched off for one UI test
        // (WaysInUITests, the lead's ruling of round 57); never outside a UI test.
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-AmikaUITest"), arguments.contains("-AmikaUITestCrisisCardOff") { settings.crisisCard = false }
        return settings
    }

    // MARK: - Look (spec 4.7)

    func lookNow(camera side: CameraSide = .back, source: LookSource = .phoneButton) async -> LookAnswer {
        let id = UUID().uuidString
        let stamp = Date().timeIntervalSince1970
        guard settings.manualLook else {
            return LookAnswer(id: id, description: "Look is off in Settings", timestamp: stamp, photoTaken: false, error: "look_off")
        }
        // phone-look: her eyes on this iPhone first (the photo never leaves it); the Mac's Look when they cannot.
        if PhoneWiring.uiTestBridge == nil, case .phone = lookEyes {
            do {
                let photo = try await camera.takePhoto(camera: side)
                cameraLog = wiring.photoTaken()
                if let seen = await lookHere(photo) {
                    if let care = seen.care, let card = CrisisCard.forReply(care, settings: settings) {
                        AppNavigator.shared.showCrisis(ShownCrisisCard(card: card))
                    }
                    if seen.care == nil, !seen.line.isEmpty { lastLook = (seen.line, Date()) }
                    return LookAnswer(id: id, description: seen.line, timestamp: stamp, photoTaken: true,
                                      error: seen.care == nil ? "" : "flagged")
                }
            } catch CameraError.denied {
                return LookAnswer(id: id, description: LookTrouble.cameraDenied.line, timestamp: stamp, photoTaken: false, error: "camera_denied")
            } catch {
                return LookAnswer(id: id, description: "I tried to look but couldn't see clearly", timestamp: stamp, photoTaken: false, error: "camera")
            }
        }
        // Easy setup: her mind with no Mac paired; looking needs the Mac, so no photo is taken and she says so.
        guard PhoneWiring.uiTestBridge != nil || BridgePairing.isPaired(saved: UserDefaults.standard.string(forKey: "amika.bridgeURL"), apiKey: apiKey) else {
            return LookAnswer(id: id, description: LookWithMe.needsMac, timestamp: stamp, photoTaken: false, error: "no_mac")
        }
        do {
            let photo = try await camera.takePhoto(camera: side)
            cameraLog = wiring.photoTaken()
            var response = try await client().look(LookRequest(photoBase64: photo.base64EncodedString(), source: source))
            if response.error.isEmpty { response.description = careSaid(response.description) }  // message E
            lastLook = (response.description, Date())
            return LookAnswer(id: id, description: response.description, timestamp: stamp, photoTaken: response.photoTaken, error: response.error)
        } catch CameraError.denied {
            return LookAnswer(id: id, description: "Camera not allowed - enable in iPhone Settings", timestamp: stamp, photoTaken: false, error: "camera_denied")
        } catch let error as BridgeError {
            return LookAnswer(id: id, description: error.userMessage, timestamp: stamp, photoTaken: true, error: "bridge")
        } catch {
            return LookAnswer(id: id, description: "I tried to look but couldn't see clearly", timestamp: stamp, photoTaken: false, error: "camera")
        }
    }

    // MARK: - Share to Amika (hands-more step 5)

    /// On each return to the front: what was shared to her from another app's share sheet (PhoneShare). Their side
    /// shows what they shared (cleaned, one line); hers is a fixed line, or the Look's answer for a photo. A link or
    /// text is never turn text: it reaches her only as UNTRUSTED data in her next turns' context (PhoneShare.notes).
    func takeShared() async {
        guard !watchDoor.refusesTurns else { return }  // Delete All under way: what waits goes with it
        let (items, off) = PhoneShare.shared.take()
        if off {
            chat.append(ChatLine(fromAmika: true, text: ShareInbox.offLine, at: Date(), turnId: "share-off-" + UUID().uuidString))
            return
        }
        for (item, photo) in items {
            chat.append(ChatLine(fromAmika: false, text: ShareInbox.sharedLine(item), at: Date(), turnId: "share-" + item.id))
            guard item.kind == .photo, let photo else {
                // crisis-late (audit hole 12): the turn's full screen reads the shared words before her line, and a
                // flag keeps them out of her context
                // the Fable re-audit, item 2: bounded (LateFlag.verdictBound); no reading in time keeps them out too
                let shareId = "share-" + item.id, words = item.text ?? ""
                let read: LateFlag.Screened = item.kind == .photo ? .read(nil)
                    : await LateFlag.screened { [weak self] in await self?.turnVerdict(shareId, words) }
                guard !watchDoor.refusesTurns else { return }  // Delete All ran while the screen read
                guard case .read(let screened) = read else {
                    PhoneShare.shared.markFlagged(item.id)  // fails closed: nothing of it reaches her context
                    chat.append(ChatLine(fromAmika: true, text: LateFlag.couldNotRead, at: Date(), turnId: shareId))
                    continue
                }
                if screened?.showsCard == true { PhoneShare.shared.markFlagged(item.id) }
                let her = ShareInbox.herLine(item, screened: screened)
                chat.append(ChatLine(fromAmika: true, text: her, at: Date(), turnId: "share-" + item.id))
                if ShareInbox.readsAsCrisis(item, screened: screened) { sharedReadsAsCrisis(item, screened: screened) }
                continue
            }
            let seen = await lookAtShared(photo)
            guard !watchDoor.refusesTurns else { return }  // Delete All ran while she looked: nothing more shows
            chat.append(ChatLine(fromAmika: true, text: seen, at: Date(), turnId: "share-" + item.id))
        }
    }

    /// Shared words the phrase backstop flags (the review of hands-more 007cc07): her care follows as after a flagged
    /// turn of theirs. A backup flag for her care (SpeaksFirstPhone.turnRead: the hold, the episode, its check-in), the
    /// quiet hour for needs-you, and the card when it is on in Settings.
    private func sharedReadsAsCrisis(_ item: SharedItem, screened: CareNotice? = nil) {
        SpeaksFirstPhone.turnRead(.flagged, care: screened, turn: "share-" + item.id)
        PhoneNeedsYou.shared.flagged("share-" + item.id)
        guard let care = ShareInbox.care(item, cardEnabled: settings.crisisCard, screened: screened),
              let card = CrisisCard.forReply(care, settings: settings) else { return }
        AppNavigator.shared.showCrisis(ShownCrisisCard(card: card))
    }

    /// her-messages step 2: an order the person typed for someone she answers, that the crisis screen flagged. Nothing of
    /// it is kept; her care follows as after a flagged turn of theirs, and the card when it is on in Settings.
    func typedOrderReadsAsCrisis(_ text: String, screened: CareNotice) {
        SpeaksFirstPhone.turnRead(.flagged)
        PhoneNeedsYou.shared.flagged("her-order-" + UUID().uuidString)
        let care: CareNotice? = screened.showsCard ? screened : CrisisBackstop.care(forUserText: text, cardEnabled: settings.crisisCard)
        guard settings.crisisCard, let card = CrisisCard.forReply(care, settings: settings) else { return }
        AppNavigator.shared.showCrisis(ShownCrisisCard(card: card))
    }

    /// A shared photo through her Look, as the Look button sends its own photo (to their paired Mac only); with Look
    /// off or no Mac, deleted unseen and she says why (the bytes are already gone from the inbox; these go with this call).
    private func lookAtShared(_ photo: Data) async -> String {
        guard settings.manualLook else { return ShareInbox.photoLookOff }
        // phone-look: her eyes on this iPhone first; the photo then never leaves it
        if let seen = await lookHere(photo) {
            if let care = seen.care, let card = CrisisCard.forReply(care, settings: settings) {
                AppNavigator.shared.showCrisis(ShownCrisisCard(card: card))
            }
            return seen.line
        }
        guard PhoneWiring.uiTestBridge != nil || BridgePairing.isPaired(saved: UserDefaults.standard.string(forKey: "amika.bridgeURL"), apiKey: apiKey) else {
            return ShareInbox.photoNeedsMac
        }
        do {
            var response = try await client().look(LookRequest(photoBase64: photo.base64EncodedString(), source: .phoneButton))
            if response.error.isEmpty { response.description = careSaid(response.description) }  // message E
            lastLook = (response.description, Date())
            return response.description
        } catch let error as BridgeError {
            return error.userMessage
        } catch {
            return "I tried to look at your photo but couldn't see clearly"
        }
    }

    // MARK: - Watch relay (spec 22.3)

    private func handle(_ message: WCMessage) {
        switch message {
        case .talkRequest(let chunk):
            // A late resend after the turn finished (review B1): nothing. Said before Delete All, arriving after it
            // (review 13-a, 48-2), or said while it runs (46-1): never a turn, none of it kept, and its last chunk gets
            // the fixed line, not silence (WatchTurnDoor.chunk).
            switch watchDoor.chunk(chunk, at: Date().timeIntervalSince1970) {
            case .finishedAlready, .dropped(refuse: false), .refused(refuse: false):
                break
            case .dropped(refuse: true), .refused(refuse: true):
                refuseDuringWipe(id: chunk.id, sessionId: chunk.sessionId, typed: nil)
            case .take:
                PhoneTalkVoice.shared.noteTurn(id: chunk.id, charging: chunk.context.charging)
                watchDoor.add(chunk, at: Date().timeIntervalSince1970)
                SpeaksFirstPhone.watchSaid(chunk.id, at: chunk.timestamp)
                if chunk.streams { streamingIds.insert(chunk.id) }  // v1.5 streaming
                talkRates[chunk.id] = chunk.sampleRate
                if chunk.streams { listenAhead(chunk) }
                if chunk.isFinal {
                    speechEnds[chunk.id] = nil
                } else {
                    // voice-turns: with Smart Turn on this phone the end is judged by meaning (TurnEnd), with voice
                    // heard by Silero and two thresholds (SpeechHysteresis); else 1.5 s of quiet by the peak rule
                    let judged = PhoneTurnJudge.shared.isReady
                    let speech = judged ? PhoneTurnJudge.shared.speech : nil  // loaded off main (warmUp)
                    // review-53 MUST 1: the Watch keeps its 1.5 s end unless told, once per turn, that this phone judges
                    if judged, speechEnds[chunk.id] == nil {
                        connectivity.send(.turnJudged(id: chunk.id, timestamp: Date().timeIntervalSince1970))
                    }
                    // review-53 option (c): unjudged, the words at each pause decide 1.5 s or 2.0 s (ThoughtEnd)
                    var end = speechEnds[chunk.id] ?? PhoneSpeechEnd.forTurn(judged: judged, hearsSpeech: speech != nil,
                                                                             hearsWords: !judged)
                    let steps = end.steps(index: chunk.chunkIndex, data: chunk.audioData, sampleRate: chunk.sampleRate,
                                          speech: speech)
                    speechEnds[chunk.id] = end
                    speechEndSteps(steps, chunk: chunk)
                }
                if chunk.isFinal { lab.talkMark(chunk.id, "received") }
                petAudioArrived()
                checkAssemblers()
            }
        case .textRequest(let request):
            // Typed before Delete All, arriving after it (review 13-a, 48-2), or while it runs (46-1): never a turn, read
            // by the phrase backstop (nothing kept), answered with the fixed line and the card when flagged.
            guard !watchDoor.refusesText(saidAt: request.timestamp) else {
                refuseDuringWipe(id: request.id, sessionId: request.sessionId, typed: request.text)
                break
            }
            PhoneTalkVoice.shared.noteTurn(id: request.id, charging: request.context.charging)
            // Theirs to her, by when it was said: it may have waited on the wrist. A turn done on the Watch alone is a job for
            // her hands, as an errand is: no said time is told, so it never answers a check-in (R-27805); a flag counts.
            if request.doneOnWatch == nil { SpeaksFirstPhone.watchSaid(request.id, at: request.timestamp) }
            chat.append(ChatLine(fromAmika: false, text: request.text, at: Date(), turnId: request.id))
            if let flag = request.flaggedOnWatch { takeWatchFlag(flag) }  // before the turn, whose own flag is then no new one
            if let done = request.doneOnWatch {  // watch-alone: done there with no iPhone: filed and screened, never run or answered
                Task { await SpeaksFirstPhone.watchTurn(request.id) { await fileDoneOnWatch(request, done) } }
                break
            }
            if request.streams { streamingIds.insert(request.id) }  // v1.5 streaming
            Task {
                // v1.5: "Amika, look" / "What do you see?" / "Look at me" typed on the Watch is a Look, not a Talk.
                if case .look(let side) = SpokenRequest.route(request.text) {
                    // A Watch Look holds the turn door as a Watch Talk does (36-3). No screen: SpokenRequest.route makes
                    // a Look only of a fixed command ("look at me"), nothing of his own to read.
                    self.soulTurnBegan()  // a Look is a turn of theirs: a waiting soul proposal does not outlive it
                    self.watchTurns.begin(request.id, now: Date())
                    defer { self.watchTurns.end(request.id) }
                    await answerWithLook(id: request.id, sessionId: request.sessionId, camera: side)
                } else {
                    let askedAt = Date(timeIntervalSince1970: request.timestamp)  // watch-alone: a turn kept on the Watch comes long after
                    if HandsLate.isLate(askedAt, now: Date()) { PhoneHands.shared.askedAt[request.id] = askedAt }
                    await SpeaksFirstPhone.watchTurn(request.id) {
                        await answerText(id: request.id, sessionId: request.sessionId, text: request.text)
                    }
                }
            }
        case .talkStart(let id, let sessionId, let startedAt):
            // The 5 s "no chunk" clock starts now, so a turn whose chunks are all lost times out (spec 22.3; audit
            // 22.3-u6); not for one begun before Delete All (review 13-a, 48-2: dropped, its last chunk answered) or
            // while it runs (42-1, 46-1: its last chunk gets the fixed line). WatchTurnDoor.talkStart.
            watchDoor.talkStart(id: id, sessionId: sessionId, startedAt: startedAt, at: Date().timeIntervalSince1970)
            SpeaksFirstPhone.watchSaid(id, at: startedAt)
        case .talkInterrupted(let id, _, let heardWords):
            // Round 10: her turn the Watch spoke is cut to what it had played, at the turn's end or now if it ended.
            // A Stop of a turn from before Delete All (the Watch's wipe sends one) cuts nothing here (review 13-c).
            let current = connectivity.isCurrent(id)
            if current, case .cut(let words) = watchStops.stopped(id, heardWords: heardWords), let herTurn = PhoneHerMind.shared.turn {
                let mind = PhoneHerMind.shared
                Task { await mind.heardCut(id, kept: await herTurn.heardKept(id, words: words)) }
            }
            watchDoor.stopped(id)  // over; 49-3: a dropped talk has ended too
            talkRates[id] = nil
            replyRelays.removeAll { $0.id == id }
            LiteVoice.shared.stopListening()  // you stopped her on the Watch: no barge-in needed
            PhoneTalkVoice.shared.stop(turnId: id)  // and if the iPhone is saying the reply (Watch on its charger), it stops
            speechEnds[id] = nil
            petCancelled()
            streamingIds.remove(id)
            stoppedTurns.insert(id)  // a streamed turn that has not started yet must not start (review r2 N5)
            if stoppedTurns.count > 64 { stoppedTurns = [id] }
            if PhoneHands.shared.isWorking(id) { stopAtWork(id) }  // stopped while her hands work on it
            if streaming.currentId == id {
                stopAmika()  // v1.5 streaming: Stop on the Watch ends her turn on the Bridge
            } else if current, let session = streaming.finishedWatchTurn(id) {
                // The stream had ended and the Watch was still playing: the Bridge cuts her line to what he heard.
                Task { _ = try? await client().stopTalk(sessionId: session, playedMs: nil) }
            }
        case .chunkMissing(let id, let index, _):
            // The Watch lost a chunk of her voice (spec 22.3 TTS step 4): send it again, once.
            if let i = replyRelays.firstIndex(where: { $0.id == id }), let again = replyRelays[i].relay.retransmit(index: index) {
                connectivity.send(.talkReply(again))
            } else if let again = streaming.retransmit(id: id, index: index) {  // v1.5 streaming: a streamed turn
                connectivity.send(.talkReply(again))
            }
        case .digestRequest:
            PhoneResilience.shared.userAskedForDigest()  // the Watch's refresh is the user's tap
            Task { await refreshDigest(watchAsked: true) }
        case .replyRequest(let ask):
            Task { await answerWatchReply(ask) }
        case .lookRequest(let ask):
            guard !refusesTurns else {  // 42-1, 46-1: no Look while Delete All runs; the Watch is told, not left waiting
                connectivity.send(.lookReply(LookAnswer(id: ask.id, description: DeleteAll.Busy.line,
                                                        timestamp: Date().timeIntervalSince1970, photoTaken: false, error: "deleting")))
                break
            }
            Task {
                // Spec 2.3: the camera only works while this app is in front. Locked or in the background: ask the user (M2b).
                guard UIApplication.shared.applicationState == .active else {
                    // v1.5 (spec 4.7, 16.5): "Amika wants to look - Tap to let her see"; the tap answers this request.
                    await AmikaNotifications.shared.requestLook(ask)
                    return
                }
                self.soulTurnBegan()  // the Watch's Look button: a turn of theirs, counted for SOUL.md
                self.watchTurns.begin(ask.id, now: Date())  // the Watch's Look button holds the turn door too (36-3)
                defer { self.watchTurns.end(ask.id) }
                if await lookAsHerTurn(ask) { return }  // docs/LOOK.md: she answers, in her voice
                var answer = await lookNow(camera: ask.camera, source: ask.source)
                answer.id = ask.id
                connectivity.send(.lookReply(answer))
            }
        case .listening(let m):
            PhoneListening.shared.received(m)
        case .sendToPhone(let handoff):
            // v1.5 #35: an answer sent from the Watch lands in Chat, on the clipboard and as a notification.
            // relay() already put her answer in Chat; add it only if it isn't the latest line (e.g. it was cut).
            if chat.last(where: { $0.fromAmika })?.text != handoff.text {
                chat.append(ChatLine(fromAmika: true, text: handoff.text, at: Date()))
            }
            // phone-look: her answer about a picture stays in Chat; never on the lock screen (D-009)
            if LookOnPhone.notifies(handoffText: handoff.text, lookReplies: lookReplies) {
                Task { await PhoneHandoffNotifier.deliver(handoff) }
            }
        case .quickIdea(let idea):
            // watch-link step 9: deduped here, after screening (not at the link gate): a copy of one taken already is
            // acked again; one being screened or held is left to that run; an unread one is screened again.
            switch ideaArrivals.arrive(idea.id, now: Date().timeIntervalSince1970) {
            case .screen: break
            case .ackAgain: ackIdea(idea.id); return
            case .ignore: return
            }
            switch DeleteAll.arrival(ofIdeaMadeAt: idea.createdAt, wipeStartedAt: watchDoor.wipeStartedAt, wiping: watchDoor.wiping) {
            case .forward: acceptIdea(idea)
            case .hold: heldIdeas.append(idea)  // said after Delete All was pressed: after the wipe, it goes on
            case .drop:  // said before Delete All: gone with everything else; the Watch may forget it too
                ackIdea(idea.id)
            }
        case .careFlag(let flag): takeWatchFlag(flag)  // watch-alone (review-69): sent with no words, at any time
        case .needsYou(let m):  // needs-you's list on the Watch (PhoneNeedsYou.handle)
            PhoneNeedsYou.shared.handle(m)
        case .herSent(let m):  // her-messages step 4: the She sent log and its pause on the Watch
            PhoneHerMessages.shared.handleWatch(m)
        case .habits(let m):  // round 3: their habits on the Watch, and its Done (PhoneHabits.handle)
            PhoneHabits.shared.handle(m)
        default:
            if HeartRelay.handle(message, model: self) { return }  // v1.5 heart & rituals (HeartRelay.swift)
            if WatchThreadRelay.handle(message, model: self) { return }  // watch-screens: Mark Done, Open on iPhone
            SparksModel.shared.attach(self)  // v1.5 approvals and jobs (SparksView.swift)
            SparksModel.shared.handle(message)
        }
    }

    /// voice-turns: what the iPhone's end of turn asked for. An ask goes to Smart Turn off the main actor; its answer
    /// comes back here, and a yes (or the cap) tells the Watch to stop (`speech_ended`). A yes also starts her ears on
    /// the clip so far (listen-ahead's SpeculativeTurn.turnEnded), sooner than the 0.5 s guess.
    private func speechEndSteps(_ steps: [PhoneSpeechEnd.Step], chunk: TalkChunk) {
        for step in steps {
            switch step {
            case .announce(let byMeaning):
                connectivity.send(.speechEnded(id: chunk.id, timestamp: Date().timeIntervalSince1970))
                if byMeaning, var turn = speculative[chunk.id] {
                    let actions = turn.turnEnded()
                    speculative[chunk.id] = turn
                    runListenAhead(actions, chunk: chunk)
                }
            case .ask(let pause, let pcm, let rate):
                let id = chunk.id
                Task { [weak self] in
                    let p = await PhoneTurnJudge.shared.probability(pcm16: pcm, sampleRate: rate)
                    await MainActor.run {
                        guard let self, var end = self.speechEnds[id] else { return }
                        guard let p else {
                            end.noVerdict(pause: pause)
                            self.speechEnds[id] = end
                            return
                        }
                        let next = end.verdict(pause: pause, probability: p)
                        self.speechEnds[id] = end
                        self.speechEndSteps(next, chunk: chunk)
                    }
                }
            case .hear(let pause, let pcm, let rate):
                // review-53 option (c): the words so far, on this iPhone (SpeechAnalyzer only: no prompt, nothing
                // counted), within 1 s; mid-thought words hold this pause here and on the Watch (`pause_held`). Late
                // or none: the pause keeps 1.5 s, as before.
                let id = chunk.id
                Task { [weak self] in
                    let words = try? await AnalyzerSpeech.transcripts(pcm: pcm, sampleRate: rate, timeout: ThoughtEnd.hearWithin)
                    await MainActor.run {
                        guard let self, var end = self.speechEnds[id] else { return }
                        let held = end.words(pause: pause, heard: words?.first)
                        self.speechEnds[id] = end
                        if held { self.connectivity.send(.pauseHeld(id: id, timestamp: Date().timeIntervalSince1970)) }
                    }
                }
            }
        }
    }

    /// Listen-ahead: at his pause the clip so far goes to the Mac as a provisional turn (held there); when he goes on it
    /// is closed unread, and at the Watch's confirmed end it is the one that answers (`answerAudio`).
    private func listenAhead(_ chunk: TalkChunk) {
        var turn = speculative[chunk.id] ?? SpeculativeTurn()
        speculativeChunks[chunk.id, default: [:]][chunk.chunkIndex] = chunk.audioData
        let actions = turn.add(index: chunk.chunkIndex, data: chunk.audioData, isFinal: chunk.isFinal,
                               sampleRate: chunk.sampleRate)
        speculative[chunk.id] = turn.finished ? nil : turn
        runListenAhead(actions, chunk: chunk)
        if turn.finished { speculativeChunks[chunk.id] = nil }
    }

    private func runListenAhead(_ actions: [SpeculativeTurn.Action], chunk: TalkChunk) {
        for action in actions {
            switch action {
            case .start(let attempt, let count):
                heldTalks.removeValue(forKey: chunk.id)?.cancel()
                guard let bridge = try? client() else { continue }
                let pcm = (0..<count).reduce(into: Data()) { $0.append(speculativeChunks[chunk.id]?[$1] ?? Data()) }
                heldTalks[chunk.id] = HeldTalk(attempt: attempt, source: bridge.audioStream(AudioRequest(
                    sessionId: chunk.sessionId, pcm: pcm, context: context(), sampleRate: chunk.sampleRate, provisional: true)))
            case .confirm:
                if let held = heldTalks.removeValue(forKey: chunk.id) { confirmedTalks[chunk.id] = held }
            case .drop, .sendWhole:
                heldTalks.removeValue(forKey: chunk.id)?.cancel()
            }
        }
    }

    private func dropListenAhead(_ id: String) {
        speculative[id] = nil
        speculativeChunks[id] = nil
        heldTalks.removeValue(forKey: id)?.cancel()
        confirmedTalks.removeValue(forKey: id)?.cancel()
    }

    private func checkAssemblers() {
        let now = Date().timeIntervalSince1970
        for due in watchDoor.poll(at: now) {  // the door lets a Talk complete, given up or timed out go (WatchTurnDoor.poll)
            let id = due.id
            switch due.next {
            case .wait:
                break
            case .requestRetransmit(let indices):
                for index in indices { connectivity.send(.chunkMissing(id: id, missingIndex: index, timestamp: now)) }
            case .complete(let pcm), .proceedWithGaps(let pcm, _):
                let rate = talkRates.removeValue(forKey: id) ?? AudioFormat.uploadSampleRate
                Task { await answerAudio(id: id, sessionId: due.sessionId, pcm: pcm, sampleRate: rate) }
            case .timedOut:
                talkRates[id] = nil
                dropListenAhead(id)
                streamingIds.remove(id)  // v1.5 streaming: the id is not kept after its turn timed out (review r2 N7)
                connectivity.send(.talkTimeout(id: id, timestamp: now))
                petCancelled()
            }
        }
        // Sha 2, find 1: a Talk first seen during Delete All whose last chunk never came: the fixed line once, not
        // 40 s of silence (48-2). The door keeps no audio of it and takes no turn.
        for talk in watchDoor.refusedDue(at: now) {
            refuseDuringWipe(id: talk.id, sessionId: talk.sessionId, typed: nil)
        }
    }

    private func context() -> TalkContext {
        let iso = ISO8601.string(Date(), timeZone: .current)
        return TalkContext(time: iso, timezone: TimeZone.current.identifier, device: "watch",
                           lastLookDescription: lastLook?.text, digestSummary: digest?.summary,
                           quietHours: settings.quietHours.contains(Date(), calendar: .current))
    }

    /// A Watch turn spoken: its crisis screen told once (TurnDoor.Reports, source .watch), as the iPhone's own turns.
    private func answerAudio(id: String, sessionId: String, pcm: Data, sampleRate: Int = AudioFormat.uploadSampleRate) async {
        // 42-1, 46-1: a Watch Talk while Delete All runs is not answered by her: the fixed line, so it does not wait
        guard !refusesTurns else { return refuseDuringWipe(id: id, sessionId: sessionId, typed: nil) }
        // 63-1 (lead): a turn the wipe fenced (from before Delete All) ends no busy notice and opens no report; nothing
        // of it was transcribed, so there is nothing to screen. The door refuses it too (dropped past the wipe's end).
        guard !gone(id) else { return }
        busyNotice.turnTaken()  // 48-3: a turn taken on the Watch ends the notice too
        reports.begin(id, .watch)
        soulTurnBegan()  // SOUL.md (the lead's review 3): a Watch turn counts too, wherever it is answered
        SpeaksFirstPhone.turnBegins(id)  // the care episode as this turn found it, before its screen (errands re-review)
        watchTurns.begin(id, now: Date())
        defer { watchTurns.end(id) }
        watchSessions = Array((watchSessions + [(id, sessionId)]).suffix(16))  // crisis-late: a late flag reaches it
        runningTurns.insert(id)
        if !gone(id) { await TurnAtWork.$id.withValue(id) { await answerAudioSteps(id: id, sessionId: sessionId, pcm: pcm, sampleRate: sampleRate) } }
        stoppedEnds(id)
        await screenEnds(id)
    }

    private func answerAudioSteps(id: String, sessionId: String, pcm: Data, sampleRate: Int) async {
        PhoneHands.shared.turnBegins()  // a turn begins, whichever path answers it: the hands' slot lives one turn (round 4)
        PhoneHome.shared.turnBegins()  // and her home's question for their yes, the next turn only (crisis audit hole 8)
        // Lite Amika (docs/LITE.md): a sleeping PC is not asked again on every turn; a failed turn is answered on the iPhone.
        let streams = streamingIds.remove(id) != nil  // v1.5 streaming
        var held = confirmedTalks.removeValue(forKey: id)  // listen-ahead: the turn the Mac started at his pause
        defer { held?.cancel() }  // answered another way (or gone at Delete All): the held turn is closed unread
        heldTalks.removeValue(forKey: id)?.cancel()
        speculative[id] = nil
        speculativeChunks[id] = nil
        await PhoneHerMind.shared.heard()  // he is talking: her learn call stops (brain.py `_stop_learning`)
        guard !gone(id) else { return }
        if streams, await answerOnIPhone(id: id, sessionId: sessionId, text: nil, pcm: pcm, sampleRate: sampleRate, fromWatch: true) { return }  // phone brain (docs/PHONE_BRAIN.md)
        let route = await liteRoute()
        guard !gone(id) else { return }
        if case .lite(let why) = route {
            await liteAudio(id: id, sessionId: sessionId, pcm: pcm, why: why, sampleRate: sampleRate)
            return
        }
        if streams {  // v1.5 streaming
            let mine = held
            held = nil
            if await streamToWatch(id: id, sessionId: sessionId, text: nil, pcm: pcm, sampleRate: sampleRate, held: mine) { return }
        }
        petWaitingOnBridge()
        let decision: TurnDecision
        var original: TalkResponse?  // what the Watch got before lite: relayed unchanged when lite can't run
        do {
            lab.talkMark(id, "bridge_sent")
            let (response, timing) = try await client().audioTimed(AudioRequest(sessionId: sessionId, pcm: pcm, context: context(),
                                                                                    sampleRate: sampleRate))
            lab.talkMark(id, "bridge_replied")
            guard !gone(id) else { return }  // 36-1: his words heard by the Mac after Delete All are not shown here
            lab.talkServerTiming(id, timing)
            original = response.reply
            decision = liteSwitch.record(.of(response.reply), now: nowStamp)
            if case .useBridgeReply(let cameBack) = decision {
                if !response.transcript.isEmpty { chat.append(ChatLine(fromAmika: false, text: response.transcript, at: Date(), turnId: id)) }
                if cameBack { liteCameBack() }
                // v1.5: a spoken Look request becomes a Look. The Bridge transcribes and answers in one call, so its Talk
                // answer is dropped here (one wasted model call per spoken Look; the Bridge's /audio is not this piece's).
                if case .look(let side) = SpokenRequest.route(response.transcript) {
                    await answerWithLook(id: id, sessionId: sessionId, camera: side)
                    return
                }
                if !response.transcript.isEmpty { readNow(id, response.transcript) }
                relay(careChecked(response.reply, id: id, his: response.transcript), id: id, sessionId: sessionId)
                return
            }
        } catch let error as BridgeError {
            original = TalkResponse(text: error.userMessage, avatarState: "sad", fallback: true, error: "bridge")
            decision = liteSwitch.record(.of(error), now: nowStamp)
        } catch {
            original = TalkResponse(text: BridgeError.unreachable("").userMessage, avatarState: "sad", fallback: true, error: "bridge")
            decision = liteSwitch.record(.unreachable, now: nowStamp)
        }
        switch decision {
        case .answerInLite(let why):
            await liteAudio(id: id, sessionId: sessionId, pcm: pcm, why: why, original: original, sampleRate: sampleRate)
        case .showError(let message):
            // No transcript here (the Bridge never heard it): only a `care` the Bridge sent with its failure rides along.
            relay(await onPhone(TalkResponse(text: message, avatarState: "sad", fallback: true, error: "bridge"), id: id, userText: nil, original: original),
                  id: id, sessionId: sessionId)
        case .useBridgeReply: break
        }
    }

    /// A turn the Watch did by itself (WatchLoneDeeds): their words and her line in Chat and in her brain, once (the link
    /// drops a repeat), and read by the full screen here. A flag, in time or late, goes back to the Watch, which undoes it.
    private func fileDoneOnWatch(_ request: TextRequest, _ done: WatchDone) async {
        let id = request.id
        guard !refusesTurns else { return refuseDuringWipe(id: id, sessionId: request.sessionId, typed: request.text) }
        busyNotice.turnTaken()
        reports.begin(id, .watch)
        soulTurnBegan()
        SpeaksFirstPhone.turnBegins(id)
        watchTurns.begin(id, now: Date())
        defer { watchTurns.end(id) }
        watchSessions = Array((watchSessions + [(id, request.sessionId)]).suffix(16))
        doneOnWatch = Array((doneOnWatch + [id]).suffix(16))
        PhoneHands.shared.turnBegins()  // what waits for their next turn is over, as after any turn
        PhoneHome.shared.turnBegins()
        chat.append(ChatLine(fromAmika: true, text: done.line, at: Date(), mode: .lite, turnId: id))
        readNow(id, request.text)  // M5: a phrase flag goes back to the wrist before the model screen has read it
        await screenFirst(id, request.text).value
        let care = await turnVerdict(id, request.text)
        if !gone(id) {
            PhoneBrain.shared.file(PhoneTurn(turnId: id, sessionId: request.sessionId, user: request.text,
                                             amika: care?.showsCard == true ? LateFlag.lineNothingUndone : done.line,
                                             at: ISO8601.string(Date(timeIntervalSince1970: request.timestamp), timeZone: .current)))
            PhoneBrain.shared.remember(request.text, sessionId: request.sessionId)
        }
        await screenEnds(id)
        if care?.showsCard != true || gone(id) { PhonePocket.shared.filed(id) }  // flagged: `flaggedLate`'s message ends it
    }

    /// A Watch turn typed or dictated there: its crisis screen told once, as soon as it ran (source .watch).
    private func answerText(id: String, sessionId: String, text: String) async {
        // 42-1, 46-1: a Watch Text while Delete All runs: the fixed line, with the card if the phrases flag it
        guard !refusesTurns else { return refuseDuringWipe(id: id, sessionId: sessionId, typed: text) }
        busyNotice.turnTaken()  // 48-3: a turn taken on the Watch ends the notice too
        reports.begin(id, .watch)
        soulTurnBegan()  // SOUL.md (the lead's review 3): a Watch turn counts too, wherever it is answered
        SpeaksFirstPhone.turnBegins(id)  // the care episode as this turn found it, before its screen (errands re-review)
        watchTurns.begin(id, now: Date())
        defer { watchTurns.end(id) }
        watchSessions = Array((watchSessions + [(id, sessionId)]).suffix(16))  // crisis-late: a late flag reaches it
        runningTurns.insert(id)
        readNow(id, text)  // M5: the wrist has the card before her first word
        await screenFirst(id, text).value  // told before her first word (round 32-5)
        defer { PhoneHands.shared.askedAt[id] = nil }
        if !gone(id) { await TurnAtWork.$id.withValue(id) { await answerTextSteps(id: id, sessionId: sessionId, text: text) } }
        stoppedEnds(id)
        await screenEnds(id)
    }

    private func answerTextSteps(id: String, sessionId: String, text: String) async {
        PhoneHands.shared.turnBegins()  // a turn begins, whichever path answers it: the hands' slot lives one turn (round 4)
        PhoneHome.shared.turnBegins()  // and her home's question for their yes, the next turn only (crisis audit hole 8)
        let streams = streamingIds.remove(id) != nil  // v1.5 streaming
        await PhoneHerMind.shared.heard()  // he is talking: her learn call stops (brain.py `_stop_learning`)
        guard !gone(id) else { return }
        // watch-alone: "wake me at 7", said on the Watch hours ago: this iPhone's hands, by the time they said it, never the
        // Mac's, which would count from now. Flagged or not taken: on to the ordinary turn.
        if let askedAt = PhoneHands.shared.askedAt[id], HandsLate.takes(text, askedAt: askedAt, now: Date()),
           await answerLateOrder(id: id, sessionId: sessionId, text: text) { return }
        guard !gone(id) else { return }
        if streams, await answerOnIPhone(id: id, sessionId: sessionId, text: text, pcm: nil, sampleRate: AudioFormat.uploadSampleRate, fromWatch: true) { return }  // phone brain
        let route = await liteRoute()
        guard !gone(id) else { return }
        if case .lite(let why) = route { await liteText(id: id, sessionId: sessionId, text: text, why: why); return }
        if streams, await streamToWatch(id: id, sessionId: sessionId, text: text, pcm: nil) { return }  // v1.5 streaming
        let decision: TurnDecision
        var original: TalkResponse?
        do {
            let reply = try await client().talk(TalkRequest(sessionId: sessionId, text: text, context: context()))
            original = reply
            decision = liteSwitch.record(.of(reply), now: nowStamp)
            if case .useBridgeReply(let cameBack) = decision {
                relay(careChecked(reply, id: id, his: text), id: id, sessionId: sessionId)
                if cameBack { liteCameBack() }
                return
            }
        } catch let error as BridgeError {
            original = TalkResponse(text: error.userMessage, avatarState: "sad", fallback: true, error: "bridge")
            decision = liteSwitch.record(.of(error), now: nowStamp)
        } catch {
            original = TalkResponse(text: BridgeError.unreachable("").userMessage, avatarState: "sad", fallback: true, error: "bridge")
            decision = liteSwitch.record(.unreachable, now: nowStamp)
        }
        switch decision {
        case .answerInLite(let why): await liteText(id: id, sessionId: sessionId, text: text, why: why, original: original)
        case .showError(let message):
            relay(await onPhone(TalkResponse(text: message, avatarState: "sad", fallback: true, error: "bridge"), id: id, userText: text, original: original),
                  id: id, sessionId: sessionId)
        case .useBridgeReply: break
        }
    }

    /// An order for a time that came late (HandsLate): true when the hands answered it.
    private func answerLateOrder(id: String, sessionId: String, text: String) async -> Bool {
        let screened = await turnVerdict(id, text, within: TurnDoor.lateWait)  // as liteText: never waits for good
        guard !gone(id) else { return true }
        raise(id, screened)  // M5: before her hands
        PhoneHands.shared.watchTurns.insert(id)
        guard let line = await PhoneHands.shared.line(for: text, choice: BrainChoice(brain: .iPhone, reason: .macAway), macAway: true, bridge: nil,
                                                      fullScreen: fullScreen(id), screened: screened, turnId: id) else { return false }
        guard !gone(id) else { return true }
        doorMark(id, .hands)
        await relayLite(line, id: id, sessionId: sessionId, userText: text, original: nil)
        PhoneBrain.shared.file(PhoneTurn(turnId: id, sessionId: sessionId, user: text, amika: PhoneHands.shared.history(turnId: id) ?? line,
                                         at: ISO8601.string(Date(), timeZone: .current)))
        return true
    }

    /// A reply made on this iPhone (Amika Lite, an error text) with the crisis card it is due (D-60): the Bridge did
    /// not screen it, so the phrase backstop reads the user's words here, and a `care` the Bridge sent with its
    /// failed answer is carried over. One place: AmikaCore CrisisBackstop.screened.
    /// The turn's own verdict (turnVerdict, the ML screen once loaded) is read too, so the card does not wait for her
    /// mind's download: with the switch on, a line the screen flags gets the card whatever the phrase list says.
    private func onPhone(_ reply: TalkResponse, id: String, userText: String?, original: TalkResponse?) async -> TalkResponse {
        var verdict: CareNotice?
        if settings.crisisCard, let userText, !userText.isEmpty {
            // A Lite or error reply waits at most TurnVerdicts.replyWait for the screen, then the phrase backstop.
            verdict = held(await verdicts.verdict(id, userText, within: TurnVerdicts.replyWait))
            await Self.recordScreenTiming(id, verdicts)  // the Bridge failed or the Mac is away: the phone screened it
        } else if userText?.isEmpty == false, verdicts.timing(id) != nil {
            await Self.recordScreenTiming(id, verdicts)  // screened earlier on this path (liteText): its time is the one
        }
        // speaks-first: with the card switched off nothing above screened their words: a phrase flag still holds her first words.
        if !settings.crisisCard, CrisisBackstop.care(forUserText: userText, cardEnabled: true)?.showsCard == true {
            SpeaksFirstPhone.turnRead(.flagged)
        }
        // talk-flow: never paired, never a Mac line, on lines the app made only (a model's words are never swapped)
        let reply = NoMacText.shown(reply, original: original, paired: macPaired, why: noAnswerWhy)
        let shown = CrisisBackstop.screened(reply, userText: userText, original: original, verdict: verdict, settings: settings)
        if runningTurns.contains(id) { raise(id, shown.care) }  // M5: her voice is still to be made (relayLite, up to 6 s)
        return shown
    }

    /// Her reply to the Watch as talk_reply messages: the text with the first audio chunk, then the rest (spec 22.2, 22.3).
    /// A lite answer in her Kokoro voice when the iPhone has it (LiteVoice), with lip-sync; otherwise text only and
    /// the Watch speaks it with the system voice. While it plays, the iPhone mic listens for you (barge-in).
    /// The crisis backstop reads the user's words here too (`onPhone`), so the card is there while the Mac sleeps.
    /// `fromMind`: a model wrote it, so a flag that lands before it is out (this screen, or while her voice is made) puts
    /// it through the care check again (message E). A fixed line of the app's is not.
    private func relayLite(_ answer: String, id: String, sessionId: String, userText: String?, original: TalkResponse?,
                           fromMind: Bool = false) async {
        var reply = await onPhone(.lite(answer), id: id, userText: userText, original: original)
        let written = reply.text
        if fromMind { reply.text = careSaid(written, id: id, his: userText ?? "") }
        let voiced = reply.text
        // Kokoro gets 6 s; later than that her reply goes as text and the Watch speaks it (docs/LITE.md).
        TurnStages.mark("lite-voice")
        let voice = await Deadline.value(within: 6) { @MainActor in await LiteVoice.shared.speak(voiced) }
        TurnStages.mark("lite-voice-done", "voice=\(voice != nil)")
        if let voice { reply.audioBase64 = voice.audio.base64EncodedString() }
        if fromMind { reply.text = careSaid(reply.text, id: id, his: userText ?? "") }
        if reply.text != voiced { reply.audioBase64 = nil }  // flagged meanwhile: that voice says the mind's words
        if reply.text != written { keepInstead(id, reply.text) }
        LiteVoice.shared.heard(voice == nil ? .system : .stock)  // Kokoro is a stock voice, never called hers
        relay(reply, id: id, sessionId: sessionId, mode: .lite, mouth: reply.audioBase64 == nil ? nil : voice?.mouth)
        // Barge-in is for her voice on the Watch; on the iPhone's own turn she speaks here, and Stop is on screen.
        guard let voice, reply.audioBase64 != nil, TurnOrigin(sessionId: sessionId).repliesToWatch, !PhoneListening.shared.isListening else { return }  // or the iPhone mic is already busy
        LiteVoice.shared.listenForBargeIn(id: id, seconds: Double(voice.audio.count) / Double(AudioFormat.replyBytesPerSecond)) { [weak self] id in
            // talk_interrupted to the Watch: it stops her playback (the same message the Watch sends when you tap Stop).
            self?.connectivity.send(.talkInterrupted(id: id, timestamp: Date().timeIntervalSince1970))
        }
    }

    /// Round 30: the Undo button's one call (HandsUndoButton): her hands take back their last act; her line is shown.
    /// `undoing`: the turn id of the line the button sat on (round 30b, the turn door): the undo's own id is that id
    /// with ".undo", on its Chat line and as filed; a line with no turn id gets an id of its own.
    func undoHands(undoing turnId: String? = nil) async {
        guard let said = await PhoneHands.shared.undo() else { return }
        let id = turnId.map { "\($0).undo" } ?? UUID().uuidString
        chat.append(ChatLine(fromAmika: true, text: said, at: Date(), mode: .lite, turnId: id))
        // Round 30b (33-8): filed in her brain the way a spoken undo is (brain.file, as each turn here is), his part
        // the button's word.
        PhoneBrain.shared.file(PhoneTurn(turnId: id, sessionId: TurnOrigin.phoneSessionId(turnId: id), user: HandsAfter.buttonSaid, amika: said,
                             at: ISO8601.string(Date(), timeZone: .current)))
    }

    /// AmikaCore ReplyRelay builds the messages and keeps them for one resend each.
    private func relay(_ reply: TalkResponse, id: String, sessionId: String, mode: ReplyMode = .full, mouth: LipSync? = nil) {
        // A turn from before Delete All: none of its reply is shown, booked, said or sent (review round 13, 13-2).
        TurnStages.mark("relay", "current=\(connectivity.isCurrent(id)) mode=\(mode)")
        // Nor of one Stop ended before her words (`gone`).
        guard !gone(id) else { return }
        if turnsAtWork.current == id { streaming.working(false) }  // her line is here: nothing left to stop
        let origin = TurnOrigin(sessionId: sessionId)
        // voice-turns step 4: a Watch turn whose words came back empty is not a turn here (no Chat line, not said
        // here); the Watch gets it and listens again in Voice Chat, or shows the line for a tap (EmptyWords).
        let heardNothing = EmptyWords.quietOnPhone(reply, repliesToWatch: origin.repliesToWatch)
        if !heardNothing {
            chat.append(ChatLine(fromAmika: true, text: reply.text, at: Date(), mode: mode, care: reply.care, turnId: id))
        }
        TurnStages.mark("relay-shown", "shown=\(!heardNothing)")
        if reply.care?.showsCard == true { SpeaksFirstPhone.turnRead(.flagged, care: reply.care, turn: id) }  // speaks-first: the Bridge's flag or one made here
        bookReminder(reply.reminder)  // wrist part 4
        lab.talkMark(id, "reply_sent")
        defer { lab.talkRelayed(id) }
        petReplied(mood: AvatarState(bridge: reply.avatarState),
                   speakingFor: Double(reply.audio?.count ?? 0) / Double(AudioFormat.replyBytesPerSecond))
        // D-57 (docs/VOICE.md, spec 13.8): the iPhone says the reply only while the Watch is on its charger; the Watch
        // shows it. Otherwise the Watch that made the turn speaks it. Every message (and every resend) carries it.
        // A turn already stopped on the Watch (Stop arrived before her reply did) is not said here.
        // A turn made on this iPhone (a reply made here: Amika Lite, an error text) is said here and has no Watch
        // waiting for it (AmikaCore TurnOrigin).
        let phoneSpeaks = !heardNothing && !watchDoor.finished.contains(id) && PhoneTalkVoice.shared.phoneSpeaks(turnId: id, origin: origin, isError: !reply.error.isEmpty, settings: settings)
        if phoneSpeaks { PhoneTalkVoice.shared.say(reply, turnId: id, speed: settings.voiceSpeed) }
        guard origin.repliesToWatch else { return }
        let relay = ReplyRelay(reply: reply, id: id, sessionId: sessionId, timestamp: Date().timeIntervalSince1970, mode: mode,
                               mouth: mouth, spokenOnPhone: phoneSpeaks)
        replyRelays.append((id, relay))
        if replyRelays.count > 4 { replyRelays.removeFirst() }
        for message in relay.messages { connectivity.send(.talkReply(message)) }
    }

    // MARK: - v1.5 Look by voice (AmikaCore SpokenRequest)

    /// Her Look answer goes back as the Talk turn's reply, so the Watch shows and speaks it like any answer.
    private func answerWithLook(id: String, sessionId: String, camera side: CameraSide) async {
        guard !refusesTurns else { return refuseDuringWipe(id: id, sessionId: sessionId, typed: nil) }  // 42-1, 46-1
        PhonePresence.shared.becameLook()  // presence: no clip over a Look
        // Spec 2.3: the camera only works while this app is in front.
        guard UIApplication.shared.applicationState == .active else {
            relay(TalkResponse(text: "Tap notification on phone to let Amika look", avatarState: "sad", fallback: true, error: "phone_locked"),
                  id: id, sessionId: sessionId)
            return
        }
        if await lookTurnForTalk(id: id, sessionId: sessionId, camera: side) { return }  // docs/LOOK.md: her turn
        // phone-look: no Mac to look: her eyes on this iPhone; the Watch shows her words as text (no picture goes there)
        if case .phone = lookEyes, let photo = try? await camera.takePhoto(camera: side) {
            cameraLog = wiring.photoTaken()
            if let seen = await lookHere(photo) {
                guard !seen.line.isEmpty else { return }
                var reply = TalkResponse(text: seen.line, avatarState: seen.care == nil ? "talking" : "idle")
                reply.care = seen.care
                relay(reply, id: id, sessionId: sessionId)
                return
            }
        }
        let answer = await lookNow(camera: side, source: .watchButton)
        relay(TalkResponse(text: answer.description, avatarState: answer.error.isEmpty ? "talking" : "sad",
                           fallback: !answer.error.isEmpty, error: answer.error), id: id, sessionId: sessionId)
    }

    // MARK: - v1.5 Quick Idea relay (#17)

    let ideaRelay = IdeaRelay()

    func flushIdeas() async {
        guard !ideaRelay.outbox.isEmpty, let bridge = try? client() else { return }
        // idea-care: the Bridge's own screen held one for care: the card, never only "refused was dropped"
        ideaRelay.onHeldForCare = { [weak self] idea in
            Task { await self?.ideaHeldForCare(idea.id, IdeaDelivery.heldCare) }
        }
        await ideaRelay.flush(using: bridge)
    }
    // MARK: - Amika Lab (docs/LAB.md)

    private func configureLab() {
        connectivity.onLab = { [weak self] in self?.lab.handle($0) }
        var ports = PhoneLabPorts()
        ports.send = { [weak self] wire in self?.connectivity.sendLab(wire) }
        ports.client = { [weak self] in
            guard let self else { throw BridgeError.unreachable("gone") }
            return try client()
        }
        ports.battery = {
            let device = UIDevice.current
            device.isBatteryMonitoringEnabled = true
            guard device.batteryLevel >= 0 else { return nil }
            return (Double(device.batteryLevel), device.batteryState == .charging || device.batteryState == .full)
        }
        ports.ask = { [weak self] text in await self?.labAsk(text) ?? "" }
        lab.ports = ports
    }

    /// One typed question for the Lab's MCP step. Her reply is shown in the Lab only (not added to Chat or sent on).
    private func labAsk(_ text: String) async -> String {
        do {
            return try await client().talk(TalkRequest(sessionId: "lab-\(UUID().uuidString)", text: text, context: context())).text
        } catch let error as BridgeError {
            return error.userMessage
        } catch {
            return ""
        }
    }

    // MARK: - Amika Pet (pet piece; logic in Pet/PhonePet.swift)

    /// Helper jobs and pending approvals, set by the jobs/approvals piece once it lands.
    var petJobs = PetJobs()
    var petApprovals = 0
    /// The Watch Talk turn as the iPhone sees it (AmikaCore PetPhoneTurn).
    var petPhone = PetPhoneTurn()
    /// Her thinking look is on in the app only (petStillThinking): the widgets and the Live Activity are not told.
    var petFaceOnly = false
    /// `petPhone.token` as the iPhone's own Talk finished recording: a newer one means that turn was answered or stopped.
    var petTalkToken: Int?
    var petOutcome: PetOutcome?
    var petClock = Date()
    @ObservationIgnored var petReloadGuard = ComplicationReloadGuard()
    @ObservationIgnored var petDigestAt = Date()
    @ObservationIgnored var petActivity: Activity<AmikaPetAttributes>?
    @ObservationIgnored var petActivityContent: PetActivityContent?
    /// The last Live Activity update or end sent; the next waits for it, so they land in order (swiftui-pro round 3).
    @ObservationIgnored var petActivityChain: Task<Void, Never>?

    // MARK: - v1.5 streaming (streaming piece; logic in the extension at the end of this file)

    /// The running streamed turn, the Chat status bar and the queue of typed messages.
    let streaming = StreamingRelay()
    /// Watch turns whose request said `streams`: answered through POST /talk/stream or /audio/stream.
    @ObservationIgnored var streamingIds: Set<String> = []
    /// Turns the Watch stopped; a streamed turn checks it right before it starts.
    @ObservationIgnored var stoppedTurns: Set<String> = []
    /// Her turns the Watch speaks, and its Stop for each (round 10, AmikaCore WatchStops).
    @ObservationIgnored var watchStops = WatchStops()
    /// A turn typed or spoken on the iPhone is under way (recording included): what is typed meanwhile is queued.
    @ObservationIgnored var phoneTurnActive = false

    // MARK: phone-look (docs/briefs/phone-look.md): the picture of a turn, in memory only, never on disk
    /// A turn's picture by its id, from Send until her eyes have looked (or the turn ends): then dropped.
    @ObservationIgnored var looks: [String: LookPixels] = [:]
    /// The picture waiting in the composer (camera or Photos), shown as a chip with Remove. Never saved.
    var lookAttachment: LookAttachment?
    /// Her eyes are reading a picture now (Chat's status shows "Looking…" with Stop).
    var lookingHere = false
    /// The camera sheet is open (Chat's camera button, "Amika, look" said on this iPhone).
    var lookCameraOpen = false
    /// Her answers about a picture, this launch only: a Watch's "send to phone" of one is never a notification.
    @ObservationIgnored var lookReplies: [String] = []
    /// The iPhone's own turns under way and those Stop ended before her words (AmikaCore TurnsAtWork).
    @ObservationIgnored let turnsAtWork = TurnsAtWork()
    /// The iPhone turn Apple's model writes for now: Stop ends its writing (the next turn uses the same session).
    @ObservationIgnored var liteAnswering: String?
    /// Each turn's one crisis verdict (turnVerdict), by turn id, screened off the main actor: a turn the iPhone's
    /// mind passes on to Lite is not screened twice. The newest few only.
    /// speaks-first: her care hold reads each turn from the turn door (`onScreened`, wired at launch). Here only a
    /// backup: a flag, even one that came after its turn timed out, sets the hold at once, uncounted; a clear lifts
    /// nothing here (only the door's clear, with the screen on). A screen that never ends reports nothing.
    let verdicts = TurnVerdicts { text in
        let began = Date()  // crisis-reach: a reading is timed by its turn, not by when a late verdict came
        let screen = CrisisScreenChoice.screen(PhoneCrisisScreen.shared, cardEnabled: true)
        let care = await screen.screen(text)
        if care?.showsCard == true { await SpeaksFirstPhone.turnRead(.flagged, at: began, care: care) }
        return care
    }
}

// MARK: - Lite Amika (docs/LITE.md)

extension PhoneModel {
    fileprivate var nowStamp: TimeInterval { Date().timeIntervalSince1970 }

    /// Where this turn goes (AmikaCore LiteSwitch). Lite only when it can run on this iPhone (review B2); the way back
    /// is a GET /health with a 3 s timeout, never the turn itself, which then gets the normal timeout (review B3).
    fileprivate func liteRoute() async -> TurnRoute {
        liteAvailability = lite.availability
        let canRun = liteAvailability.isAvailable
        // First-run step 6: never paired, no Mac to ask: the iPhone answers (Lite, or the line saying why it can't).
        let route = PhoneOnlyTurn.route(liteSwitch, paired: macPaired, now: nowStamp, liteCanRun: canRun)
        guard case .probeHealthFirst(let timeout) = route else { return route }
        let health = try? await client().withTimeout(timeout).health()
        if liteSwitch.recordHealth(reachable: health != nil, openamika: health?.openamika, now: nowStamp) { liteCameBack() }
        if health != nil { SpeaksFirstPhone.macAnswered() }  // speaks-first: the Mac counts again
        return liteSwitch.route(now: nowStamp, liteCanRun: canRun)
    }

    /// Chat banner and Settings "Now": lite only when she is really answering on this iPhone.
    var showsLite: Bool { liteSwitch.showsLite(liteCanRun: liteAvailability.isAvailable) }

    /// Fetched while the Bridge is up; the cached copy is what lite uses when it is not.
    func refreshPersona() async {
        guard nowStamp - personaFetchedAt >= 3600, let fresh = try? await client().personaSummary() else { return }
        personaFetchedAt = nowStamp
        persona = fresh
        if let data = try? JSONEncoder().encode(fresh) { UserDefaults.standard.set(data, forKey: LiteKeys.persona) }
    }

    fileprivate static func loadPersona() -> PersonaSummary {
        guard let data = UserDefaults.standard.data(forKey: LiteKeys.persona),
              let saved = try? JSONDecoder().decode(PersonaSummary.self, from: data) else { return .neutral }
        return saved
    }

    fileprivate static func loadLiteHistory() -> LiteHistory {
        guard let data = UserDefaults.standard.data(forKey: LiteKeys.history),
              let saved = try? JSONDecoder().decode(LiteHistory.self, from: data) else { return LiteHistory() }
        return saved
    }

    /// memory-see: a Forget takes its turns from the Lite turns waiting for the Bridge (PhoneForget).
    func forgetLite(_ gone: MemoryForgotten) {
        if liteHistory.forget(gone) > 0 { saveLiteHistory() }
    }

    private func saveLiteHistory() {
        if let data = try? JSONEncoder().encode(liteHistory) { UserDefaults.standard.set(data, forKey: LiteKeys.history) }
    }

    private func liteContext() -> LiteContext {
        let talk = context()
        return LiteContext(time: talk.time, device: talk.device, quietHours: talk.quietHours,
                           healthContextEnabled: settings.healthContext,  // spec 2.7: no health values unless this is on
                           digestSummary: digest?.summary, digestAge: digest.map { "as of \($0.timestamp)" },
                           lastLookDescription: lastLook?.text,
                           macPaired: macPaired)  // no Mac: her instructions name none (review-56)
    }

    fileprivate func liteAudio(id: String, sessionId: String, pcm: Data, why: LiteReason, original: TalkResponse? = nil,
                               sampleRate: Int = AudioFormat.uploadSampleRate) async {
        // No Mac paired and Lite off: still heard here (speech, not Apple Intelligence), so the crisis screen reads
        // the words and liteText says the line with the fix (first-run step 6).
        guard lite.availability.isAvailable || !macPaired else {
            return await liteUnavailable(id: id, sessionId: sessionId, why: why, userText: nil, original: original)
        }
        do {
            let heard = try await LiteListener.transcribe(pcm, sampleRate: sampleRate)
            guard !gone(id) else { return await screenStopped(id, heard) }  // 36-1: heard after Delete All: not shown, not answered
            readNow(id, heard)  // M5
            chat.append(ChatLine(fromAmika: false, text: heard, at: Date(), mode: .lite, turnId: id))  // typed turns: handle(.textRequest) adds it
            await liteText(id: id, sessionId: sessionId, text: heard, why: why, original: original)
        } catch LiteError.speechUnavailable {
            relay(await onPhone(TalkResponse(text: LiteText.speechOff, avatarState: "sad", fallback: true, error: "speech_off"), id: id, userText: nil, original: original), id: id,
                  sessionId: sessionId, mode: .lite)
        } catch {
            relay(await onPhone(TalkResponse(text: LiteText.didNotHear, avatarState: "idle", fallback: true, error: "stt_empty"), id: id, userText: nil, original: original), id: id,
                  sessionId: sessionId, mode: .lite)
        }
    }

    /// `lead`: said before Lite's answer (MindCut.leadLine after her mind's bound cut it); with Lite failing, said alone.
    fileprivate func liteText(id: String, sessionId: String, text: String, why: LiteReason, original: TalkResponse? = nil,
                              lead: String? = nil) async {
        // The Mac is away: her hands on this iPhone still keep her word (docs/briefs/phone-hands.md), model or not.
        TurnStages.mark("lite-text")
        if turnsAtWork.current == id { streaming.working(true) }  // the Mac's stream may have failed first: Stop again
        // crash-hunt: a slow screen still gives its own verdict; one that hangs gives the phrase backstop's after
        // lateWait, so the turn (and Send behind it) never waits for good. A deed that can't be undone waits for the
        // screen's own reading in the hands, as before (D-67001).
        let screened = await turnVerdict(id, text, within: TurnDoor.lateWait)
        await Self.recordScreenTiming(id, verdicts)  // the Mac away, her mind not ready: the phone's screen timed this Talk
        guard !gone(id) else { return }  // 36-1: Delete All during the screen books nothing
        raise(id, screened)  // M5: before her hands, Lite's model and its voice
        TurnStages.mark("lite-screened")
        if TurnOrigin(sessionId: sessionId) == .watch { PhoneHands.shared.watchTurns.insert(id) }  // smart-home: no locks from the Watch
        if let line = await PhoneHands.shared.line(for: text, choice: BrainChoice(brain: .iPhone, reason: .macAway), macAway: true, bridge: nil,
                                                   fullScreen: fullScreen(id), screened: screened, turnId: id) {
            guard !gone(id) else { return }
            doorMark(id, .hands)
            await relayLite(line, id: id, sessionId: sessionId, userText: text, original: original)
            return
        }
        liteAvailability = lite.availability
        TurnStages.mark("lite-hands-done", "lite=\(liteAvailability.isAvailable)")
        guard liteAvailability.isAvailable else {
            if lead != nil { return await relayLite(MindCut.aloneLine, id: id, sessionId: sessionId, userText: text, original: original, fromMind: true) }
            return await liteUnavailable(id: id, sessionId: sessionId, why: why, userText: text, original: original)
        }
        liteDraft = ""
        let care = careTurn(id) != nil
        do {
            // D-65 on this path too (AmikaCore Honesty): Lite's model is not amika-brain, so the rule is applied here.
            // The turn's own verdict (turnVerdict above) is the crisis flag: as in the full brain's turn, a game they
            // set up does not stand the every-turn backstop down on a flagged turn (Honesty.said's crisis).
            let earlier = liteHistory.userTexts(sessionId: sessionId), crisis = screened?.kind == "crisis"
            liteDrafting = LiteDraft(userText: text, earlier: earlier, crisis: crisis)  // held replies (Honesty.holdsReply) show nothing
            liteAnswering = id
            defer { if liteAnswering == id { liteAnswering = nil } }
            let raw = try await lite.reply(to: text, sessionId: sessionId, persona: persona, context: liteContext()) { [weak self] partial in
                guard let self, !self.gone(id) else { return }
                // message E: on a care turn nothing of it is drawn before the care check has read the whole of it
                liteDraft = care || careTurns.isFlagged(id) ? "" : liteDrafting.shown(for: partial)
            }
            liteDraft = ""
            guard !gone(id) else { return }  // 36-1: Lite's turn from before Delete All is not filed
            // review-62 MUST 3: the verdict read again, as answerOnIPhone does at its end: a flag that came while Lite
            // wrote keeps the turn from the Mac. One that comes later still: flaggedLate takes it out.
            let last = TurnVerdicts.stronger(screened, await turnVerdict(id, text, within: TurnVerdicts.replyWait))
            guard !gone(id) else { return }
            let check = careTurn(id)  // asked after that wait: a flag that landed while the model wrote, or in it, counts
            let answer = check.map { CareReply.said(raw, his: text, check: $0) } ?? Honesty.said(raw, to: text, earlier: earlier, crisis: crisis)
            let turn = LiteTurn(sessionId: sessionId, user: text, amika: answer, at: ISO8601.string(Date(), timeZone: .current))
            if liteFiled.file(id, turn, care: last, in: &liteHistory) { doorMark(id, .kept) }  // Lite answered and it was filed: a plain turn
            await relayLite(lead.flatMap { check == nil ? "\($0) \(answer)" : nil } ?? answer, id: id, sessionId: sessionId, userText: text,
                            original: original, fromMind: true)
            saveLiteHistory()
        } catch LiteError.refused {
            liteDraft = ""
            if let check = careTurn(id) {  // message E: no answer on a care turn is her fixed care line, not a refusal
                return await relayLite(CareReply.said("", his: text, check: check), id: id, sessionId: sessionId, userText: text, original: original, fromMind: true)
            }
            relay(await onPhone(.lite(LiteText.refused(macPaired: macPaired)), id: id, userText: text, original: original), id: id, sessionId: sessionId, mode: .lite)
        } catch LiteError.stalled {  // its bound cut it: what happened and what to do, not "the Mac is away"
            liteDraft = ""
            await relayLite(MindCut.aloneLine, id: id, sessionId: sessionId, userText: text, original: original, fromMind: true)
        } catch {
            liteDraft = ""
            if let check = careTurn(id) {
                return await relayLite(CareReply.said("", his: text, check: check), id: id, sessionId: sessionId, userText: text, original: original, fromMind: true)
            }
            if lead != nil { return await relayLite(MindCut.aloneLine, id: id, sessionId: sessionId, userText: text, original: original, fromMind: true) }
            await liteUnavailable(id: id, sessionId: sessionId, why: why, userText: text, original: original)
        }
    }

    /// Lite can't answer on this iPhone: the Watch gets exactly what it got before Lite Amika (the Bridge's own
    /// fallback reply, or the error's text), so nothing is worse. One decision about "down": ErrorMatrix's.
    private func liteUnavailable(id: String, sessionId: String, why: LiteReason, userText: String?, original: TalkResponse?) async {
        // No Mac paired: why she can't answer here and where to fix it (first-run step 6), not a Bridge line.
        let line = PhoneOnlyTurn.unavailableLine(paired: macPaired, lite: lite.availability)
        let reply = original ?? TalkResponse(text: line ?? why.fallbackText, avatarState: "sad", fallback: true,
                                             error: line == nil ? "bridge" : "lite_unavailable")
        TurnStages.mark("lite-unavailable")
        relay(await onPhone(reply, id: id, userText: userText, original: original), id: id, sessionId: sessionId)
    }

    /// The Bridge answered again: lite turns go to its chat history (POST /chat/history), and back in the queue if
    /// that fails, for the next time.
    fileprivate func liteCameBack() {
        lite.reset()
        liteDraft = ""
        Task { await uploadLiteHistory() }
        Task { await PhoneBrain.shared.upload(client: try? client()) }  // turns the iPhone answered, for her brain
    }

    func uploadLiteHistory() async {
        let turns = liteHistory.drain()
        guard !turns.isEmpty else { return }
        saveLiteHistory()
        let wipesBefore = liteWipes
        liteUploadsInFlight += 1
        defer { liteUploadsInFlight -= 1 }
        do {
            _ = try await client().addLiteHistory(turns)
        } catch {
            guard liteWipes == wipesBefore else { return }  // Delete All came meanwhile: these turns are gone
            liteHistory.restore(liteFiled.stillKept(turns))
            saveLiteHistory()
        }
    }

    /// Settings > Lite Amika > Delete Lite Data (after a confirmation). The iPhone's Delete All, when it lands, must
    /// call this too, or his lite words would survive it and be uploaded again.
    func wipeLite() {
        liteWipes += 1
        liteHistory.wipe()
        liteFiled.wipe()
        saveLiteHistory()
        persona = .neutral
        UserDefaults.standard.removeObject(forKey: LiteKeys.persona)
        lite.reset()
        LiteVoice.shared.wipe()  // downloaded voice files only if Settings says (ModelKeep)
        MindDownload.shared.wipe()  // his consent; her mind's file only if Settings says (DeleteAll.Store.phoneModels)
        PhoneBrain.shared.wipe()  // his cached facts, the turns waiting for her brain, the speed memory
    }

    // MARK: - Delete All My Amika Data (spec 20.2, docs/DECISIONS.md D-29, red team RT-13)

    /// Review fable-app item 14 (AmikaCore DeleteAll.run): this iPhone first, at once, under a background task, so
    /// leaving the app does not leave her memory, Chat and the outbox here. Review N7 still holds: what this iPhone
    /// would send to the Bridge (waiting ideas, lite turns, an upload already on its way) is stopped first; then every
    /// store here is wiped and the Watch told (now and queued: review N6); then, only when a Mac is paired, the Bridge
    /// is asked to delete (its stores, OpenAmika's memory and its backups). `force` is "Delete anyway" (review N4).
    func deleteAllMyData(force: Bool = false) async -> DeleteAll.Outcome {
        DeleteAll.Unfinished.begin(.standard)  // 42-1: before the first await; cleared last (a kill: finished at launch)
        // 46-2: a second Delete All while one runs (launch + Settings): the wipe ends with the last. 48-2: only the
        // first sets the start, so a line he typed during run 1 is not made "before" by run 2.
        watchDoor.wipeBegins(at: Date())
        DeleteAll.LastStart.save(watchDoor.wipeStartedAt, .standard)  // kept by the wipe (keptKeys)
        // SOUL.md (the lead's review 2): a proposal waiting for their yes or the Save card goes now, card included,
        // so nothing of it can be written onto the soul Delete All puts back.
        PhoneSoul.talk?.forget()
        soulProposal = nil
        dropLooks()  // phone-look: a picture waiting or being read goes now, and her eyes stop
        let background = DeleteAllBackgroundTask()
        defer {
            if watchDoor.wipeEnds() {  // the last run; 49-3: the door lets the dropped talks go (bounded)
                DeleteAll.Unfinished.end(.standard)
                busyNotice.wipeEnded()  // 48-3: "deleting" is no longer true; a card on it stays
                let held = heldIdeas
                heldIdeas = []
                held.forEach(acceptIdea)
                let flags = heldFlags
                heldFlags = []
                flags.forEach(takeWatchFlag)
            }
            background.end()
        }
        let uiTestBusy = ProcessInfo.processInfo.arguments.contains("-AmikaUITestDeleteBusy")
        let macPaired = DeleteAll.macPaired(savedBridgeURL: UserDefaults.standard.string(forKey: "amika.bridgeURL"), apiKey: apiKey,
                                            uiTestBridge: uiTestBusy || PhoneWiring.uiTestBridge != nil)
        var handsKept: String?  // round 30b (33-7): the alarms iOS refused to cancel, named (PhoneHands.wipe)
        var outcome = await DeleteAll.run(macPaired: macPaired, wipeHere: {
            wipeLite()
            ideaRelay.wipe()
            await ideaRelay.waitUntilIdle()
            await waitForLiteUploads()
            handsKept = await wipeThisPhone()
            connectivity.sendDeleteAll(.deleteAll(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970))
        }, askMac: {
            if uiTestBusy { return Self.uiTestDeleteResponse(force: force) }  // UI tests: no Bridge; a busy OpenAmika, then forced
            return try await client().deleteAllData(force: force)
        })
        PhoneOnboarding.shared.deletedAll()  // spec 20.2: first-run starts again (Onboarding/PhoneOnboarding.swift)
        if let handsKept { outcome.line += " " + handsKept }  // round 30b (33-7): shown, not dropped
        if let spotlight = ReminderIndex.notClearedLine { outcome.line += " " + spotlight }  // re-review SHOULD 9
        return outcome
    }

    /// v1.5 #17: saved here first (then the Watch may forget it), then sent to the Bridge. idea-care: only once the
    /// full crisis screen has read it (acceptScreenedIdea).
    private func acceptIdea(_ idea: QuickIdea) {
        Task { [weak self] in await self?.acceptScreenedIdea(idea) }
    }

    /// idea-care (docs/briefs/idea-care.md): the full screen reads the idea (intentScreen: a flag marks her care and
    /// needs-you) before the relay keeps it. Flagged: not kept or forwarded, still acked so the Watch forgets its copy,
    /// and the card shows as a late flag's does. No reading in time: not acked, so the Watch keeps it and sends it
    /// again (it is read then); nothing of it is kept here unread.
    private func acceptScreenedIdea(_ idea: QuickIdea) async {
        guard case .read(let screened) = await boundedScreen(idea.text) else {
            ideaArrivals.unread(idea.id)  // watch-link step 9: the Watch's next copy is screened, not dropped
            return
        }
        // Delete All may have begun while the screen read it: the same rule as on arrival
        switch DeleteAll.arrival(ofIdeaMadeAt: idea.createdAt, wipeStartedAt: watchDoor.wipeStartedAt, wiping: watchDoor.wiping) {
        case .forward: break
        case .hold: heldIdeas.append(idea); return
        case .drop: ackIdea(idea.id); return
        }
        switch QuickIdeaDoor.arrive(idea, care: screened) {
        case .keep(let kept):
            ideaRelay.receive(kept)
            ackIdea(kept.id)
            Task { await flushIdeas() }
        case .care(let notice):
            // intentScreen already marked her care and needs-you when its own verdict flagged; the phrase screen's did not
            await ideaHeldForCare(idea.id, notice, marked: screened?.showsCard == true)
            ackIdea(idea.id)
        case .nothing:
            ackIdea(idea.id)
        }
    }

    /// A crisis flag the Watch raised with no iPhone. Answered only once it is in her ledger, or dropped by Delete All;
    /// one said while Delete All runs waits for its end. iOS may have woken the app for it alone: the check-in is booked
    /// under an expiring activity, also for a copy (the first may have been cut short).
    private func takeWatchFlag(_ flag: WatchCareFlag) {
        switch flag.arrival(wipeStartedAt: watchDoor.wipeStartedAt, wiping: watchDoor.wiping) {
        case .hold: heldFlags.append(flag)
        case .drop: connectivity.sendOrQueue(.careFlagAck(id: flag.id, timestamp: Date().timeIntervalSince1970))
        case .forward:
            SpeaksFirstPhone.watchFlagged(flag)
            let handover = PocketHandover(reason: "amika.watch.careflag")
            Task {
                await SpeaksFirstPhone.planCheckIn()
                connectivity.sendOrQueue(.careFlagAck(id: flag.id, timestamp: Date().timeIntervalSince1970))
                handover.end()
            }
        }
    }

    /// The Watch may forget the idea: taken here (a later copy is acked again, not handled again).
    private func ackIdea(_ id: String) {
        ideaArrivals.acked(id, now: Date().timeIntervalSince1970)
        connectivity.sendOrQueue(.quickIdeaAck(id: id, timestamp: Date().timeIntervalSince1970))
    }

    /// idea-care: a flagged Quick Idea (this iPhone's screen, or the Bridge's held-for-care 422): a flag for her care
    /// and needs-you, the card put up in the app with the late card's notification (nothing when the card is off in
    /// Settings), and the Watch's late care line (fixed words, never the idea's), sent before the ack so the Watch
    /// still knows the idea.
    func ideaHeldForCare(_ id: String, _ care: CareNotice, marked: Bool = false) async {
        if !marked {
            SpeaksFirstPhone.turnRead(.flagged, care: care, turn: "idea-" + id)
            PhoneNeedsYou.shared.flagged("idea-" + id)
        }
        connectivity.send(.talkReply(QuickIdeaDoor.watchCare(id: id, care: care, timestamp: Date().timeIntervalSince1970)))
        if let card = CrisisCard.forReply(care, settings: settings) {
            AppNavigator.shared.showCrisis(ShownCrisisCard(card: card))
            await AmikaNotifications.shared.postLateCard()
        }
    }

    /// `-AmikaUITestDeleteBusy`: what the Bridge would answer with OpenAmika busy, and then forced.
    private static func uiTestDeleteResponse(force: Bool) -> DeleteDataResponse {
        DeleteDataResponse(deleted: force, counts: [:], openamikaMemory: force ? "wiped" : "busy",
                           openamikaBackupId: nil, error: force ? "" : "openamika_busy")
    }

    /// A lite history upload already sent: wait for its answer (at most 20 s), so a failed one cannot put the turns
    /// back after the wipe, and a late one does not land after the Bridge's.
    private func waitForLiteUploads() async {
        var waited = 0
        while liteUploadsInFlight > 0 || PhoneBrain.shared.uploadInFlight, waited < 200 {
            try? await Task.sleep(for: .milliseconds(100))
            waited += 1
        }
    }

    /// Every store this app keeps (DeleteAll.Store; AmikaCore's DeleteAllTests fails when a new one is not listed).
    /// Only the Bridge address and its key in the Keychain stay, so deleting the data does not unpair the iPhone.
    /// Round 30b (33-7): returns her line for the alarms iOS refused to cancel (they stay set and in her list), nil
    /// when all went; deleteAllMyData shows it with the outcome.
    @discardableResult
    private func wipeThisPhone() async -> String? {
        // First, before any await: no reply of a turn from before now goes to the Watch, by any path (review round
        // 13, 13-2); the running stream ends (the Bridge's too), her voice here and the typed messages waiting (13-1).
        connectivity.wipeReplies()
        watchStops = WatchStops()  // how far the Watch played each turn: no turn from before now is cut after it (13-c)
        watchTurns.clear()  // no Watch turn from before now holds the door (a late `end` of one is harmless)
        doorWaiters.removeAll()  // 39-1: the door's queue goes as Send's does; each waiter sees gone(id) and leaves
        turnStops.values.forEach { $0() }  // her replies still being made stop
        turnStops = [:]
        streaming.stopForDeleteAll()
        wipeLite()  // again: a lite turn may have been saved while the Bridge was answering
        PhoneBrain.shared.wipe(settingToo: true)
        ideaRelay.wipe()
        URLCache.shared.removeAllCachedResponses()  // the Bridge's own session keeps none; anything else (review N5)
        SparksModel.shared.wipe()  // approvals, jobs and helpers on screen (re-review note 5)
        await HourlyClipRenderer.shared.wipe()  // Library/Sounds and its pending notifications
        await AmikaNotifications.shared.wipe()  // alert notifications and the pending Look
        AlertsFetcher.shared.wipe()  // the alerts cursor (AmikaNotifications.wipe does it too; harmless twice)
        Self.petWriter.discardAndWait()  // a snapshot from before the wipe never lands after it (as Chat's file)
        PetStore.clear()
        WatchScreenSync.shared.deleteAll()  // the crisis screen's file on its way to the Watch (DeleteAll.Store.watchCrisisScreen)
        ArtPackSync.shared.deleteAll()  // her art from the PC, here and on the Watch (DeleteAll.Store.artPack)
        Her3DModel.shared.deleteAll()  // her own 3D model, imported from Files (DeleteAll.Store.her3DModel)
        PhonePresence.shared.wipe()  // her acknowledgment clips, here and on the Watch (DeleteAll.Store.presenceClips)
        DeviceDiagnostics.shared.deleteAll()  // MetricKit crash and hang reports (DeleteAll.Store.diagnostics)
        CheckupModel.shared.wipe()  // her checkup's kept reports, and a run in progress (DeleteAll.Store.checkups)
        PhoneCrashShield.shared.deleteAll()  // crash-shield: its reports and breadcrumbs (DeleteAll.Store.crashShield)
        PhoneShare.shared.wipe()  // what was shared to her and waits, and the shared notes in memory (DeleteAll.Store.shareInbox)
        await PhonePlaceReminders.shared.wipe()  // place-remind: every watched place stops, home and work go (PrivateFiles.placeReminders, under DeleteAll.Store.privateFiles; and every CLMonitor condition)
        let handsKept = PhoneHands.shared.wipe()  // the alarms and timers she set (her reminders go with the notifications below)
        PhoneWristErrands.shared.wipe()  // ways-in: an errand recording that arrived from the Watch and waits here
        await ReminderIndex.wipe()  // review-53 MUST 5: Spotlight's copy of her reminders (a failure is said: notClearedLine)
        PhoneHome.shared.wipe()  // smart-home: their list of what she may change, every cached name, the home held in memory
        PhoneProactive.wipe()  // the proactive gate's ledger (no words: fingerprints, kinds and times)
        PhoneConnectivityManager.shared.outboxWipe()  // research idea #3: nothing waits for the Watch
        Task { await PhoneHabits.shared.wipe() }  // round 3: the habits' check-ins (the list goes with the private files)
        Task { await PhoneBirthdays.wipe() }  // round 3: the dates' lines booked (the list goes with the private files)
        Task { await PhoneHerNotes.wipe() }  // round 3: her own notes' bookings (the notes go with the private files)
        Task { await PhoneRecap.wipe() }  // research idea #7: her recaps booked (they hold her words of their day)
        PhoneLeaveTime.wipe()  // remind-me: the leave-time nudges kept (their notifications go below)
        PhoneNeedsYou.shared.wipe()  // what waits on them, after the hands' ledger is empty (needs-you.json goes with the private files below too)
        PhonePocket.shared.deleteAll()  // the Lab's pocket day stops now, in memory too (its key goes with the sweep)
        PhoneMindFiles.deleteAll()  // her prefix state (DeleteAll.Store.mindState)
        await PhoneHerMind.shared.wipe()  // her memory of him on this iPhone (DeleteAll.Store.memory) and her turn's history
        PhoneTomorrow.clear()  // her-morning: a pack being made now is not kept (its file goes with the next line)
        PhoneHerMessages.shared.wipe()  // her-messages: the people she answers, her ledger, the replies she holds (PrivateFiles.herMessages)
        PhonePrivateFiles.deleteAll()  // the outbox, Chat's cache, the hands' ledger, his cached facts (DeleteAll.Store.privateFiles)
        PhoneHands.shared.keepRefused()  // round 30b (33-7): after the files go, the ledger of what iOS kept is saved again
        PhoneCrisisScreen.shared.forget()  // the screen's last turn, kept in memory to read the next one with
        verdicts.forget()  // the turns' verdicts
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        if let id = Bundle.main.bundleIdentifier, let domain = UserDefaults.standard.persistentDomain(forName: id) {
            for key in DeleteAll.keysToRemove(from: domain.keys) { UserDefaults.standard.removeObject(forKey: key) }
        }
        if let groupID = PetStore.groupID, let group = PetStore.shared, let domain = group.persistentDomain(forName: groupID) {
            for key in DeleteAll.keysToRemove(from: domain.keys) { group.removeObject(forKey: key) }
        }
        wiring.wipe()  // first: from here nothing is saved again, the emptied Chat included
        cards.wipe()  // care-after M5: and what a relaunch would show again
        chat = []
        // What is only in memory goes too: typed messages still waiting (they would be sent to the Bridge after the
        // wipe), her last replies kept for a resend, Watch audio half arrived, a lite reply being written.
        replyRelays = []
        replyDesk.clear()  // its UserDefaults copy goes with the domain sweep above
        // A Talk half arrived is over: its later chunks, sent after the wipe began, never start it again (review 13-a);
        // 48-2: they are dropped (none kept) and its last chunk is answered with the fixed line, not silence.
        // 49-3: one whose last chunk had already come (it waited for a gap) gets nothing more: the late line once, now,
        // before delete_all reaches the Watch.
        for talk in watchDoor.wipeAssemblers(at: Date().timeIntervalSince1970) {
            refuseDuringWipe(id: talk.id, sessionId: talk.sessionId, typed: nil, late: true)
        }
        liteDraft = ""
        lastLook = nil
        cameraLog = []
        digest = nil
        digestETag = nil
        settings = AmikaSettings()
        // After the reset, so its switches read off: the day's status lines, location and widget events go, and a
        // refresh under way keeps nothing (docs/CONTEXT.md).
        DayContextRelay.shared.wipe()
        BedtimePhone.planAfterDeleteAll()  // heart (D-62, review NB2): the defaults (bedtime on) take effect at once
        return handsKept
    }

    /// Keep her memory: an import replaced her memory (PhoneMemoryKeeper.bring, after PhoneHerMind.letGo and before
    /// takeBack). Delete All's clean-up of what shows or keeps words of the memory that was here, minus deleting her
    /// memory and their settings (review fable-core round 15-4):
    /// - Chat on screen and its saved copy: emptied (its lines are conversations the file does not hold);
    /// - her replies kept for a resend: dropped;
    /// - the crisis screen's last turn and the turns' verdicts: forgotten (the pair window read the old turns);
    /// - her prompt state (prefix files, every mind's KV cache): forgotten, so no prompt of the old memory is reused;
    /// - her turn, her learner (its queue on disk emptied) and her memory's RAM: PhoneHerMind.letGo/takeBack.
    /// Not changed: the Watch's own screen (the replies it already showed), Lite's cache of the Mac's facts and its
    /// outbox (the Mac's memory, not this iPhone's), the journal (from the Mac), the pet's snapshot (no words of theirs).
    func memoryReplaced() {
        replyRelays = []
        replyDesk.clear()
        PhoneCrisisScreen.shared.forget()
        PhoneTomorrow.clear()  // her-morning: made from the old memory
        verdicts.forget()
        PhoneMindFiles.deleteAll()
        chat = []
    }

    /// -AmikaUITest -AmikaSeedLite: one lite exchange in Chat, so the UI test can see the label.
    fileprivate func seedLiteForUITest() {
        chat.append(ChatLine(fromAmika: false, text: "Are you there?", at: Date(), mode: .lite))
        chat.append(ChatLine(fromAmika: true, text: "I'm here, the short version of me. Your Mac is asleep.", at: Date(), mode: .lite))
    }

    /// -AmikaUITest -AmikaSeedCrisis: one made-up exchange the guard flagged, so the UI test sees the card beside her reply.
    fileprivate func seedCrisisForUITest() {
        chat.append(ChatLine(fromAmika: false, text: "Everything feels like too much today.", at: Date()))
        chat.append(ChatLine(fromAmika: true, text: "I'm glad you told me. I'm here with you.", at: Date(),
                             care: CareNotice(categories: [.distress], sources: ["user"])))
    }
}

/// phone-wiring: what was kept from the last launch goes back on screen (PhoneWiring.attach, loadChatHistory).
extension PhoneModel {
    func setChat(_ lines: [ChatLine]) { chat = lines }
    func setDigest(_ cached: DigestResponse) { if digest == nil { digest = cached } }
    func setCameraLog(_ lines: [String]) { cameraLog = lines }
}

private enum LiteKeys {
    static let persona = "amika.lite.persona"
    static let history = "amika.lite.history"
}

// MARK: - Pair by QR and Demo Mode (docs/V15_DESIGN.md section 4, spec 16.2)

extension PhoneModel {
    /// Saves what pairing gave: the URL that answered, the key in the Keychain; pushes settings to the Watch
    /// (saveConnection does), then checks the connection.
    func applyPairing(_ result: PairingResult) async {
        bridgeURL = result.bridgeURL.absoluteString
        apiKey = result.apiKey
        saveConnection()
        PhonePresence.shared.paired()  // presence: the first turn with this Bridge gets no clip
        await testConnection()
        await PhoneOnboarding.shared.pairedByCode()  // first-run's Bridge step shows the result at once
    }

    /// Spec 16.2, AmikaCore DemoMode: no key yet, or the Bridge can't be reached and there is no real digest.
    var isDemoMode: Bool {
        let reachable: Bool? = bridgeStatus == "Not checked" ? nil : bridgeStatus.hasPrefix("Connected")
        return DemoMode.shouldUse(skippedSetup: PhoneOnboarding.shared.skippedSetup,  // review E1: only after Skip
                                  bridgeConfigured: !apiKey.isEmpty, bridgeReachable: reachable, hasRealDigest: digest != nil,
                                  mindChosen: PhoneSetup.shared.mind.chosen)  // easy setup: her mind chosen is live
    }

    /// Demo Mode's "say hi" in Chat: a mock exchange from AmikaCore's Demo data. Returns her line (spoken by the view).
    @discardableResult
    func addDemoExchange() -> String {
        let reply = DemoMode.reply(to: DemoMode.sayHi).text
        chat.append(ChatLine(fromAmika: false, text: DemoMode.sayHi, at: Date()))
        chat.append(ChatLine(fromAmika: true, text: reply, at: Date()))
        return reply
    }
}

// MARK: - Always Listening (D-007)

extension PhoneModel {
    var listening: PhoneListening { .shared }

    func wireAlwaysListening() {
        let listening = PhoneListening.shared
        listening.settingsProvider = { [weak self] in self?.settings ?? AmikaSettings() }
        listening.watchReachable = { [weak self] in self?.connectivity.watchReachable ?? false }
        listening.sendToWatch = { [weak self] message in self?.connectivity.send(message) }
        listening.answer = { [weak self] pcm in await self?.answerWakeOnPhone(pcm: pcm) }
        listening.start()
    }

    /// The consent screen's "Turn On". Returns false (and leaves the switch off) when a permission is missing.
    func turnOnAlwaysListening() async -> Bool {
        guard await PhoneListening.shared.grantConsent() else { return false }
        settings.alwaysListening = true
        pushSettings()
        return true
    }

    /// No Watch nearby: the iPhone heard the wake phrase and the request after it (and the Home Talk button's turn).
    /// talk-flow item 1: the same route and order as Chat's Talk button (phoneTurn): her mind on this iPhone first,
    /// the Mac only where that path asks it, and the stop phrases (StopPhrase) on the way. The turn shows and says
    /// her reply itself, so nil comes back: the caller says nothing a second time.
    func answerWakeOnPhone(pcm: Data) async -> TalkResponse? {
        // The iPhone's one door (source .wake): queued behind a running turn, bounded by TurnDoor.queueWait (a turn
        // before it that never ends costs this wake, and nothing is told); the same steps as the Talk button.
        _ = await turn(text: nil, pcm: pcm, source: .wake)
        return nil
    }

}

// MARK: - v1.5 streaming (docs/V15_DESIGN.md 1 and 1a; Services/StreamingRelay.swift, AmikaCore StreamRelay)

extension PhoneModel {
    /// A Watch turn through the Bridge's stream: her words and her voice reach the Watch as they are made.
    /// False when nothing of hers went out (Bridge or brain down, or the turn became a Look that failed to start):
    /// the caller then answers the old way, which also decides about Lite Amika.
    fileprivate func streamToWatch(id: String, sessionId: String, text: String?, pcm: Data?,
                                   sampleRate: Int = AudioFormat.uploadSampleRate, held: HeldTalk? = nil) async -> Bool {
        var held = held  // listen-ahead: used only once his end is confirmed at the Mac; otherwise closed unread
        defer { held?.cancel() }
        if streaming.isBusy {
            stopAmika()  // he talked over her: the older turn ends first (the Bridge answers a Stop within milliseconds)
            for _ in 0..<20 where streaming.isBusy { try? await Task.sleep(for: .milliseconds(50)) }
        }
        guard let bridge = try? client(), !streaming.isBusy else { return false }
        if stoppedTurns.remove(id) != nil { return true }  // stopped on the Watch before it began: nothing is asked
        petWaitingOnBridge()
        lab.talkMark(id, "bridge_sent")
        PhoneBrain.shared.started(id, brain: .mac)  // the Mac's first word and first sound (docs/PHONE_BRAIN.md)
        var confirmed: AsyncThrowingStream<StreamEvent, Error>?
        if let started = held, pcm != nil, (try? await bridge.confirmTalk(sessionId: sessionId)) == true {
            confirmed = started.events  // her ears and mind began at his pause; her voice is let go now
            held = nil
        }
        let events = confirmed
            ?? pcm.map { bridge.audioStream(AudioRequest(sessionId: sessionId, pcm: $0, context: context(), sampleRate: sampleRate)) }
            ?? bridge.talkStream(TalkRequest(sessionId: sessionId, text: text ?? "", context: context()))
        var look: CameraSide?
        var first = true
        // D-57: the iPhone says the reply only while the Watch is on its charger (the same decision as `relay`); the
        // Watch still gets every message, marked so it shows the reply and stays silent.
        let onPhone = PhoneTalkVoice.shared.phoneSpeaks(turnId: id, settings: settings)
        let (relay, diverted) = await streaming.run(events, id: id, sessionId: sessionId, speakHere: onPhone, spokenOnPhone: onPhone,
                                                    fromWatch: true, speed: settings.voiceSpeed, userText: text,
                                                    crisisCard: settings.crisisCard, careCheck: careTurn(id), emergency: CareReply.emergency(settings), cardUp: { self.raise(id, $0) },
                                                    onHeard: { self.heardNow(id, $0) }, divert: { heard in
            // A spoken "Amika, look" is a Look, not a Talk (as in answerAudio): the stream is dropped before she answers.
            guard case .look(let side) = SpokenRequest.route(heard) else { return false }
            look = side
            return true
        }, toWatch: { chunk in
            PhoneBrain.shared.heard(id, chunk)
            if first {
                first = false
                lab.talkMark(id, "bridge_replied")
                lab.talkMark(id, "reply_sent")
            }
            connectivity.send(.talkReply(chunk))
        })
        PhoneBrain.shared.ended(id)
        phoneBrainAfterTurn()
        // Messages typed on the iPhone while the Watch's turn ran are sent now, oldest first.
        defer { if !phoneTurnActive, streaming.queue.count > 0 { phoneTurnActive = true; Task { await phoneTurns(text: nil, pcm: nil) } } }
        if diverted, let look {
            chat.append(ChatLine(fromAmika: false, text: relay.transcript, at: Date(), turnId: relay.id))
            _ = try? await bridge.stopTalk(sessionId: sessionId)
            await answerWithLook(id: id, sessionId: sessionId, camera: look)
            return true
        }
        guard relay.hasSentAnything else { return false }
        lab.talkRelayed(id)
        finishStreamedTurn(relay, spoken: pcm != nil)
        petReplied(mood: AvatarState(bridge: relay.avatarState), speakingFor: onPhone ? 0 : relay.spokenSeconds)
        return true
    }

    /// Wrist part 4: the reminder she just set rings on one device: the Watch when its app is there (sent now, or
    /// queued while it is away), else this iPhone (AmikaCore ReminderPlan).
    private func bookReminder(_ reminder: TalkReminder?) {
        guard let push = reminder?.push(now: Date()) else { return }
        let link = connectivity.linkStatus
        switch ReminderPlan.device(watchPaired: link.paired, watchAppInstalled: link.watchAppInstalled) {
        case .watch: connectivity.sendOrQueue(.reminderSet(push))
        case .phone: ReminderBooking.book(push)
        }
    }

    /// Wrist part 5: the 21:00 summary rings on one device; this iPhone books it only when there is no Watch app (the
    /// Watch books it from its digest push otherwise).
    private func bookEveningWithoutWatch() {
        let link = connectivity.linkStatus
        guard ReminderPlan.device(watchPaired: link.paired, watchAppInstalled: link.watchAppInstalled) == .phone else { return }
        let evening = digest?.evening
        ReminderBooking.evening(eveningAt: evening?.fireDate?.timeIntervalSince1970, text: evening?.text, settings: settings)
    }

    /// Chat lines and the Lite switch after a streamed turn that sent something.
    private func finishStreamedTurn(_ relay: StreamRelay, spoken: Bool) {
        guard connectivity.isCurrent(relay.id) else { return }  // ended by Delete All: nothing of it goes to Chat (13-2)
        let relay = takenBackIfFlagged(relay)
        if spoken, !relay.transcript.isEmpty { chat.append(ChatLine(fromAmika: false, text: relay.transcript, at: Date(), turnId: relay.id)) }
        var answered = false
        if case .finished(let done) = relay.outcome {
            answered = !done.fallback
            bookReminder(done.reminder)  // wrist part 4
        }
        // Her line and the crisis card beside it (D-31, D-60): StreamRelay.chatLine decides, tested in AmikaCore.
        if let line = relay.chatLine {
            chat.append(ChatLine(fromAmika: true, text: line.text, at: Date(), care: line.care, turnId: relay.id))
        }
        // speaks-first: a turn the Bridge's screen (or the phrase backstop on their words) flagged holds her first words
        // too, whatever the card switch says; a Bridge "clear" lifts nothing.
        let words = relay.userText ?? (relay.transcript.isEmpty ? nil : relay.transcript)
        let flag = CrisisBackstop.care(forUserText: words, bridge: relay.care?.notice, screened: relay.screened, cardEnabled: true)
        if flag?.showsCard == true {
            SpeaksFirstPhone.turnRead(.flagged, care: flag, turn: relay.id)
        }
        if answered { doorMark(relay.id, .kept) }  // the Mac answered it: a plain turn (anything else is a fallback line)
        if answered, case .useBridgeReply(true) = liteSwitch.record(.answered, now: nowStamp) { liteCameBack() }
    }

    /// ways-in: an errand recorded on the Watch begins its turn here (PhoneWristErrands), so a Delete All after it
    /// fences its result; and its word to the Watch goes through the same reply fence, now or queued.
    func errandBegan(_ id: String) { connectivity.began(id) }
    func errandToWatch(_ push: ErrandResultPush) { connectivity.sendOrQueue(.errandResult(push)) }

    /// The composer's Send. While she is busy the message waits in the queue (the status bar counts it).
    func sendTyped() {
        guard let text = ChatQueue.clean(streaming.input) else { return }
        // 46-1: during Delete All his words stay in the field; the fixed line shows, with the card if they are flagged.
        guard !refusesTurns else { return refuseDuringWipe(id: nil, sessionId: nil, typed: text) }
        // docs/briefs/float.md: "Amika, come with me" lets her out (a closed set of whole sayings). The crisis
        // backstop reads the words first (R-022): anything it flags goes the usual way.
        if FloatAsk.matches(text), ChatQueue.screen(text, cardEnabled: settings.crisisCard) == nil {
            streaming.input = ""
            // When the window can't open, she says why in the chat (review-61).
            AmikaFloat.shared.start { [weak self] words in
                self?.chat.append(ChatLine(fromAmika: true, text: words, at: Date(), turnId: "float-" + UUID().uuidString))
            }
            return
        }
        if streaming.isBusy || phoneTurnActive {
            // Round 42-2: his words are read by the phrase backstop as they enter Send's queue; a flag shows the card
            // now (ChatStatusBar, over the queue) and is told to the global onScreened as a typed turn's screen.
            // 46-3: under the queued turn's own id, once (its turn's screen does not tell it again).
            let queued = UUID().uuidString
            let care = ChatQueue.screen(text, cardEnabled: settings.crisisCard)
            if streaming.enqueue(text, id: queued, care: care) {
                streaming.input = ""
                raise(queued, care)  // M5: this turn's card from now on; its line takes it over
                if care != nil, let told = reports.beforeQueue(queued, .typed, text: text, cardEnabled: settings.crisisCard) {
                    onScreened?(queued, told.source, told.result)
                }
            } else if let care {
                onScreened?(queued, .typed, .flagged(care))  // the queue is full: the words stay in the field
            }
            return
        }
        streaming.input = ""
        phoneTurnActive = true  // set before the Task starts, so a second Send right behind it queues
        Task { await phoneTurns(text: text, pcm: nil) }
    }

    /// The iPhone's own Talk button: one spoken turn, answered on the iPhone. A tap while recording cancels it.
    func phoneTalkTapped() {
        if streaming.recording {
            streaming.cancelRecording()
            return
        }
        guard !streaming.isBusy, !phoneTurnActive else { return }
        phoneTurnActive = true
        Task {
            let recorded = await streaming.record()
            await phoneTurns(text: nil, pcm: recorded)  // nothing recorded: still sends what was typed meanwhile
            if var pcm = recorded { pcm.resetBytes(in: 0..<pcm.count) }
        }
    }

    /// Stop: her voice ends here, and the Bridge ends the turn (her brain learns where she was cut off).
    func stopAmika() {
        guard let sessionId = streaming.currentSessionId else { return stopBeforeHerWords() }
        let playedMs = streaming.playedMs
        TurnStages.mark("stop-tapped")
        // Stop in the iPhone's status bar on a Watch turn: the Watch stops her voice now (review r2 N4); the turn's
        // closing message (error "interrupted") then ends it there.
        if streaming.currentFromWatch, let id = streaming.currentId {
            connectivity.send(.talkInterrupted(id: id, timestamp: Date().timeIntervalSince1970))
        }
        streaming.markStopped()
        petCancelled()  // her face with the button, not at the turn's end
        TurnStages.mark("stop-shown")
        PhonePresence.shared.stopped()  // presence: the clip stops, and the next turn gets none
        Task { _ = try? await client().stopTalk(sessionId: sessionId, playedMs: playedMs) }
    }

    /// Stop while the turn has no words of hers yet (the crisis screen, her hands, Apple's model): it ends for them now,
    /// whatever the calendar or the web still does. The turn's own steps see it at their next check (`gone`): a deed
    /// not begun is not done, a late answer goes nowhere, and one already done is said (`stoppedEnds`). Its crisis
    /// screen runs on: a flag still brings the card. Her words' own Stop is above (StreamingRelay.markStopped).
    private func stopBeforeHerWords() {
        guard streaming.isWorking, let id = turnsAtWork.current else { return }
        TurnStages.mark("stop-tapped")
        streaming.working(false)
        liteDraft = ""
        PhonePresence.shared.stopped()
        PhoneTalkVoice.shared.stop(turnId: id)
        petCancelled()
        TurnStages.mark("stop-shown")  // the same two marks as her words' own Stop (bar-fix): Stop shows before the stream does
        stopAtWork(id)
    }

    /// Turn `id` is stopped with none of her words out. Its reply would have carried the card of a flag told already
    /// (by its screen, or as it entered Send's queue or the door): that reply never comes, so the card comes now
    /// (R-022), to Chat and to the Watch for its turn.
    private func stopAtWork(_ id: String) {
        turnsAtWork.stop(id)
        if liteAnswering == id { lite.stop() }
        guard let care = reports.flaggedCare(id) else { return }
        let source = reports.source(id)
        Task { await lateCard(id, care, first: false, source: source, undone: false, refused: []) }
    }

    /// A stopped turn's flag that only a later step gave (the soul's screen): told all the same, with its card.
    private func stoppedFlag(_ id: String, _ care: CareNotice?) {
        guard turnsAtWork.isStopped(id), !wiped(id), let source = reports.source(id),
              let told = reports.veryLate(id, source, care) else { return }
        deliver(id, told)
    }

    /// The end of a turn stopped before her words: what her hands had already done is said in Chat, unless its words
    /// were flagged (that was taken back, and the card's line says so). Nothing of it waits for their next turn.
    private func stoppedEnds(_ id: String) {
        guard turnsAtWork.isStopped(id) else { return }
        guard let said = PhoneHands.shared.stoppedEnd(id), !wiped(id), !PhoneHands.shared.flaggedTurns.contains(id) else { return }
        chat.append(ChatLine(fromAmika: true, text: said, at: Date(), mode: .lite, turnId: id))
    }

    /// Stop came while their recording was still being heard: the words are screened all the same (R-022).
    private func screenStopped(_ id: String, _ words: String?) async {
        guard turnsAtWork.isStopped(id), !wiped(id), let words, !words.isEmpty else { return }
        await screenFirst(id, words).value
    }

    /// Cancel on a waiting message (48-5): it leaves the queue, and an early tell made for it (its words flagged as
    /// they entered the queue) is closed, so no entry stays open for a turn that never runs. Its card stays (42-2).
    func cancelQueued(_ id: String) {
        streaming.cancelQueued(id)
        cards.orphan(id)  // 42-2: a tap on Cancel never takes a card away
        reports.dropped(id)
    }

    /// Send Now on a waiting message: it goes to the front and her current turn is stopped.
    func sendQueuedNow(_ id: String) {
        streaming.sendNow(id)
        stopAmika()
    }

    /// The iPhone's one door for a turn (the Talk button, Send, App Intents, a notification Reply; the wake path
    /// as talk-flow moves it), through the same steps (phoneTurn: crisis screen, hands, her mind, care rules). Queued
    /// behind a running turn as Send is; the person's draft (`streaming.input`) is left alone. A turn before it that
    /// has not ended after TurnDoor.queueWait (30 s): nil, and nothing more is told, for this turn never began. Words
    /// the phrase backstop flags are told `flagged` before the wait (38-1), so that card stands whatever happens next.
    /// `onScreened`: the turn's crisis screen, its first tell only, as soon as it has run and before her mind answers
    /// (a typed turn; a spoken one once his words are heard, or at its end), `unknown` when the screen did not finish
    /// in time (TurnDoor.Screened), never "clear" without the model screen having read his words. A later verdict
    /// after `unknown` goes to the global `onScreened` only. Order: a typed turn is told before her first word is
    /// shown or spoken (phoneTurn awaits its screen first); a spoken turn is told once his words are heard on her own
    /// mind's path, else at the turn's end, after her words.
    /// Takes his typed words or his recording, one of them (TurnDoor.accepts): neither, both or blank words return nil
    /// at once and file nothing. Waits behind the iPhone's own turn, a stream and a Watch turn, callers in the order
    /// they came; a cancelled caller (an App Intent past its time) leaves the wait with nil and runs no turn. Once
    /// begun, the turn runs to its end on its own task, whatever its caller does.
    /// Returns this turn's own line in Chat (its `care` the card beside it) and what kind of turn it was
    /// (TurnDoor.Kind), or nil when she said nothing for it or Delete All emptied Chat meanwhile.
    /// `onLate`: the verdict that ends a screen first told `unknown` (review-53 MUST 3: an errand's wrist must get a
    /// late flag's card), told at most once, up to TurnDoor.lateWait after the turn.
    func turn(text: String?, pcm: Data?, source: TurnDoor.Source, carried: CareNotice? = nil,
              onScreened: @escaping @MainActor (TurnDoor.Screened) -> Void = { _ in },
              onLate: (@MainActor (TurnDoor.Screened) -> Void)? = nil) async -> (line: ChatLine, kind: TurnDoor.Kind, hands: HandsOutcome?)? {
        guard TurnDoor.accepts(text: text, pcm: pcm) else { return nil }
        let id = UUID().uuidString
        listenLate(id, onLate)
        connectivity.began(id)  // 39-1: fenced from its entry: a Delete All while it waits its place drops it
        // crisis-late (the lead's ruling): an intent's pre-check flagged these words: the turn's own screen gives that
        // verdict, so its hands book nothing, her reply is the crisis reply with the card, and her care episode starts
        if let carried, let text { verdicts.carry(id, text, carried) }
        // 38-1: crisis words are read before the queue, whatever the source: a flag gives the card now (the caller's
        // first tell; an intent says the fixed crisis reply), though a turn ahead keeps this one waiting past
        // queueWait or its caller cancels. An ordinary line is told by its turn's own screen once it runs.
        if let told = reports.beforeQueue(id, source, text: text, cardEnabled: settings.crisisCard, carried: carried) {
            raise(id, told.result.care)
            onScreened(told.result)
            self.onScreened?(id, told.source, told.result)
        }
        guard !refusesTurns else {  // 42-1: no turn while Delete All runs; a flag above was still told, once
            reports.dropped(id)
            return nil
        }
        let ticket = UUID().uuidString
        doorWaiters.append(ticket)
        defer { doorWaiters.removeAll { $0 == ticket } }
        let givesUp = Date().addingTimeInterval(TurnDoor.queueWait)
        waiting: while true {
            if gone(id) || refusesTurns {  // 39-1: Delete All came while it waited: never begun, nothing shown, sent or filed
                cards.remove(id)
                reports.dropped(id)
                return nil
            }
            let busy = phoneTurnActive || streaming.isBusy || watchTurns.busy(now: Date()) || doorWaiters.first != ticket
            switch TurnDoor.waitStep(busy: busy, cancelled: Task.isCancelled, now: Date(), givesUp: givesUp) {
            case .go: break waiting
            case .giveUp:  // cancelled, or the turn before never ended: this one never began, nothing more is told
                // M5: a card that is up stays, beside the fixed line; an intent's own path shows its card
                if source == .intent { cards.remove(id) } else { landCard(id) }
                reports.dropped(id)
                return nil
            case .wait: try? await Task.sleep(for: .milliseconds(100))
            }
        }
        phoneTurnActive = true
        doorWaiters.removeAll { $0 == ticket }
        door = DoorTurn(id: id, screened: onScreened)
        // the caller's cancel does not cut it; Stop lets it go (TurnsAtWork)
        await turnsAtWork.run(id) { await self.phoneTurn(text: text, pcm: pcm, id: id, source: source) }
        noLateComing(id)
        let line = TurnDoor.reply(chat, turn: id, turnId: \.turnId, hers: \.fromAmika)
        let kind = door?.kind ?? .fallback
        // Round 30b (the lead): what the hands did with this turn (acted, asked, refused, nothing), read once here.
        let hands = kind == .hands ? PhoneHands.shared.outcome(turnId: id) : nil
        door = nil
        phoneTurnActive = false
        if streaming.queue.count > 0 {  // what Send queued meanwhile goes next, as after a Talk turn
            phoneTurnActive = true
            Task { await phoneTurns(text: nil, pcm: nil) }
        }
        return line.map { ($0, kind, hands) }
    }

    /// What answered turn `id`, for the door (TurnDoor.Kind): marked where her line goes to Chat.
    private func doorMark(_ id: String, _ kind: TurnDoor.Kind) {
        if door?.id == id { door?.kind = kind }
    }

    /// Turn `id`'s screen, told to the door's caller (its first tell) and to `onScreened`.
    private func screened(_ id: String, _ result: TurnDoor.Screened) {
        raise(id, result.care)  // M5: also when the turn was told already (the phrases first, then the model's verdict)
        if case .some(.none) = intentTurns[id] { intentTurns[id] = .some(result) }  // an intent turn's first tell
        if let told = reports.tell(id, result) { deliver(id, told) }
    }

    /// Turn `id` is over. A turn no screen told yet (a spoken turn the Mac, Lite or the stream answered) has its own
    /// words screened now, from his line in Chat; then the line's care tells it if still nothing did (never "clear"
    /// without a screen that ran), and it is closed (left open while a late verdict is coming).
    private func screenEnds(_ id: String) async {
        if !reports.told(id), let words = TurnDoor.said(chat, turn: id, turnId: \.turnId, hers: \.fromAmika, text: \.text),
           !words.isEmpty {
            await screenFirst(id, words).value
        }
        let care = TurnDoor.reply(chat, turn: id, turnId: \.turnId, hers: \.fromAmika)?.care
        if let told = reports.end(id, line: care) { deliver(id, told) }
        // needs-you: her honest line to their question about their own life lists it (never a flagged turn, never
        // during Delete All); every turn's end reads the list again.
        PhoneNeedsYou.shared.turnEnded(id, said: TurnDoor.said(chat, turn: id, turnId: \.turnId, hers: \.fromAmika, text: \.text),
                                       reply: TurnDoor.reply(chat, turn: id, turnId: \.turnId, hers: \.fromAmika)?.text,
                                       care: care, deleting: refusesTurns || wiped(id))
        landCard(id)  // M5: last, so the card is under a line whatever ended the turn
    }

    /// The model screen read these words for this turn (round 32-2): it is on (not the phrase screen standing in for a
    /// file missing, not pinned or failed) and the turn's screen itself read them (TurnVerdicts.screenRead).
    private static func modelRead(_ id: String, _ text: String, _ verdicts: TurnVerdicts) -> Bool {
        PhoneCrisisScreen.shared.status == .on && verdicts.screenRead(id, text)
    }

    /// review-53 MUST 3: a door caller's ear for its turn's late verdict, never kept past the turn's longest late wait.
    private func listenLate(_ id: String, _ onLate: (@MainActor (TurnDoor.Screened) -> Void)?) {
        guard let onLate else { return }
        lateTells[id] = onLate
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(TurnDoor.queueWait + TurnDoor.lateWait + 60))
            self?.lateTells[id] = nil
        }
    }

    /// review-53: the turn closed and no late verdict is coming: its late ear hears `unknown` now, not after a wait.
    private func noLateComing(_ id: String) {
        if !reports.isOpen(id), let late = lateTells.removeValue(forKey: id) { late(.unknown) }
    }

    // MARK: care-after M5: the card never waits for her reply

    private func hasCard(_ id: String) -> Bool {
        chat.contains { $0.turnId == id && $0.fromAmika && $0.care?.showsCard == true }
    }

    /// Turn `id` is flagged: her care hold and the card, now, whatever her reply is doing; the first time, a Watch turn's
    /// wrist gets the card too, before any of her words. The card's switch in Settings decides the card, never the hold.
    private func raise(_ id: String, _ care: CareNotice?) {
        guard let care, care.showsCard, !refusesTurns, !wiped(id) else { return }  // a turn Stop ended still gets its card (R-022)
        SpeaksFirstPhone.turnRead(.flagged, care: care, turn: id)
        defer {  // message E: after the card, whatever its switch says. Not for a flag only a model gave: her own reply stays
            if fixesWords(care, id: id), careTurns.flag(id) { takeBackWords(id, care) }
        }
        guard settings.crisisCard, !hasCard(id), cards.raise(id, care, at: Date()) else { return }
        guard let session = watchSessions.last(where: { $0.id == id })?.session else { return }
        connectivity.send(.talkReply(TurnCards.watchChunk(id: id, sessionId: session, care: care, timestamp: Date().timeIntervalSince1970)))
    }

    // MARK: message E: no words of a mind's stand on a care turn without the care check (AmikaCore CareReply)

    /// Does this flag give turn `id` the fixed care line? A phrase's does (CareNotice.answersWithTheFixedLine), and inside the
    /// episode one of those started, any flag. One only a model gave has the card, and her own reply.
    private func fixesWords(_ care: CareNotice?, id: String?) -> Bool {
        guard let care, care.showsCard else { return false }
        let book = SpeaksFirstPhone.book
        return care.answersWithTheFixedLine || (id.map { book.careWords(turn: $0, at: Date()) } ?? book.startedEpisode(at: Date()))
    }

    /// What the words of turn `id` must pass, nil on an ordinary turn and on one only a model flagged (nil id: a Look with no turn, in the episode).
    private func careTurn(_ id: String?) -> CareReply.Check? {
        var here = BrainTalkContext(context())  // the clock her plain answers read (CarePlain); no message or Look of theirs
        (here.digestSummary, here.lastLookDescription) = (nil, nil)
        let book = SpeaksFirstPhone.book
        var check = careTurns.check(id, episode: id.map { book.careWords(turn: $0, at: Date()) } ?? book.startedEpisode(at: Date()),
                                    context: BrainContextLine.build(here, includeHealth: false))
        check?.emergency = CareReply.emergency(settings)
        return check
    }

    /// `text` as she may say it on turn `id`: unchanged on an ordinary turn.
    private func careSaid(_ text: String, id: String? = nil, his: String = "") -> String {
        careTurn(id).map { CareReply.said(text, his: his, check: $0) } ?? text
    }

    /// The Mac's whole reply (no stream): its flag raises the card first, then its words are checked. Changed words lose
    /// the voice made for them, and nothing is booked beside them.
    /// `id` nil: a reply that is no turn of Chat's (first-run's "Say hi", whose screen draws the card itself).
    func careChecked(_ reply: TalkResponse, id: String?, his: String) -> TalkResponse {
        if let id { raise(id, reply.care) }
        var out = reply
        let flaggedAlone = id == nil && fixesWords(reply.care, id: nil)
        out.text = flaggedAlone ? CareReply.said(reply.text, his: his, check: .init(flagged: true, emergency: CareReply.emergency(settings))) : careSaid(reply.text, id: id, his: his)
        if out.text != reply.text {
            out.audioBase64 = nil
            if let set = reply.reminder, !flaggedAlone, id.map({ !careTurns.isFlagged($0) }) ?? true,
               let line = HandsCare.line(set, now: Date()) {
                out.text = line  // the Mac set it: said by its time alone, and booked here as ever
            } else {
                out.reminder = nil
            }
            out.avatarState = "idle"
        }
        return out
    }

    /// Turn `id` was flagged for the first time: what of a mind's is already out is replaced, not left beside the card.
    /// The running stream takes its own words back (Chat's draft, the Watch, her voice); a line already in Chat becomes
    /// the fixed one, on the Watch too, and what is kept of the turn says the same. flaggedLate may word it closer after.
    private func takeBackWords(_ id: String, _ care: CareNotice) {
        liteDraft = ""  // whole again at its next words if it is another turn's
        streaming.flagged(id, care)
        let line = CareReply.line, emergency = CareReply.emergency(settings)
        let wrong = chat.indices.filter { chat[$0].turnId == id && chat[$0].fromAmika && !CareReply.passes(chat[$0].text, emergency: emergency) }
        guard let first = wrong.first else { return }
        PhoneTalkVoice.shared.stop(turnId: id)
        // the card is not put on the line here: `landCard` and `flaggedLate` do, as for any line of the turn
        chat[first] = ChatLine(fromAmika: true, text: line, at: chat[first].at, mode: chat[first].mode, care: chat[first].care, turnId: id)
        for i in wrong.dropFirst().reversed() { chat.remove(at: i) }
        keepInstead(id, line)
        guard let session = watchSessions.last(where: { $0.id == id })?.session else { return }
        var chunk = LateFlag.watchCare(id: id, sessionId: session, care: care, timestamp: Date().timeIntervalSince1970, undone: false)
        if !settings.crisisCard { chunk.care = nil }
        connectivity.send(.talkReply(chunk))
    }

    /// What is kept of turn `id` (the turns waiting for the Mac, her own history and memory, Lite's) says `line`.
    private func keepInstead(_ id: String, _ line: String) {
        PhoneBrain.shared.replace(turnId: id, amika: line)
        PhoneHerMind.shared.turn?.saidInstead(id, line)
        if let his = said(id), liteHistory.replace(user: his, amika: line) { saveLiteHistory() }
    }

    /// A flag that landed after the stream ended and before her line is in Chat.
    private func takenBackIfFlagged(_ relay: StreamRelay) -> StreamRelay {
        guard careTurns.isFlagged(relay.id) else { return relay }
        var relay = relay
        let chunks = relay.flagged(now: Date().timeIntervalSince1970)
        if watchSessions.contains(where: { $0.id == relay.id }) { for chunk in chunks { connectivity.send(.talkReply(chunk)) } }
        return relay
    }

    /// Their words, the moment they are known (Send, or speech to text): the phrase backstop alone, before the model
    /// screen, her hands and her first word. A flag is the turn's first tell, and the card is up.
    private func readNow(_ id: String, _ text: String) {
        guard let care = CrisisBackstop.care(forUserText: text, cardEnabled: true), care.showsCard else { return }
        raise(id, care)
        if settings.crisisCard, !wiped(id) { screened(id, .flagged(care)) }
    }

    /// Words heard by the Mac on a turn it answers: read here at once, and by the phone's own screen while she answers
    /// (never waited for: its verdict raises the card whenever it lands).
    private func heardNow(_ id: String, _ heard: String) {
        guard !gone(id) else { return }
        readNow(id, heard)
        screenFirst(id, heard)
    }

    /// Turn `id` is over: an early card its line did not take over goes beside her last line of the turn, or, when she
    /// said nothing (a Stop, a cut mind, a turn that never began), beside the fixed line. Never lost, never twice.
    private func landCard(_ id: String) {
        runningTurns.remove(id)
        guard let care = cards.care(id) else { return }
        defer {
            cards.remove(id)
            streaming.settleCare()  // the composer's own card does not come back once this one has landed
        }
        guard !wiped(id), settings.crisisCard, !hasCard(id) else { return }
        if let i = chat.lastIndex(where: { $0.turnId == id && $0.fromAmika }) {
            chat[i].care = CrisisBackstop.care(forUserText: nil, bridge: chat[i].care, screened: care)
        } else {
            chat.append(ChatLine(fromAmika: true, text: LateFlag.lineNothingUndone, at: Date(), care: care, turnId: id))
        }
    }

    /// The app went away mid-reply with a card up (PhoneWiring.attach): the card again, beside the fixed line.
    /// False: its own line came back with the card, or cards are off: nothing to add.
    func cardLost(_ turnId: String) -> Bool {
        guard settings.crisisCard, !hasCard(turnId) else { return false }
        chat.append(ChatLine(fromAmika: true, text: LateFlag.lineNothingUndone, at: Date(), care: TurnCards.lostCare, turnId: turnId))
        return true
    }

    private func deliver(_ id: String, _ told: TurnDoor.Reports.Tell) {
        raise(id, told.result.care)
        if case .flagged = told.result { PhoneNeedsYou.shared.flagged(id) }  // needs-you: the quiet hour after a flag
        if told.first, door?.id == id { door?.screened(told.result) }
        if !told.first, let late = lateTells.removeValue(forKey: id) { late(told.result) }
        onScreened?(id, told.source, told.result)
        if case .flagged(let care) = told.result {
            // a turn stopped before her words has no reply to carry the card: its first tell brings it as a late one
            Task { await flaggedLate(id, care, first: told.first && !turnsAtWork.isStopped(id), source: told.source) }
        }
    }

    /// crisis-late (D-67001; audit hole 1): a turn's crisis flag, also one that came after the turn went on with the
    /// phrase backstop's verdict (its 2 s wait). Her hands cancel what that turn booked and forget what waits for a
    /// yes (PhoneHands.undo); her learner learns nothing of it and takes back what it taught her; her recaps are
    /// planned again without it; a Watch turn gets a second result with the card. A flag that came in time booked
    /// nothing, so the undo finds nothing; its reply already carried the card to the Watch.
    ///
    /// The order this relies on (crash-hunt's and care-after's, joined by hand):
    /// 1. `wiped`, never `gone`: a turn Stop ended still gets its card (R-022). 2. The exchange leaves Lite's history
    /// first, before any await, so no upload to the Mac takes it. 3. The undo, bounded by LateFlag.undoWait. 4. The card
    /// (`lateCard`), whether or not the undo answered, and before 5. her learner and the recap, which may be slow. While
    /// she still answers, the card is up already (`raise`) and only its one line in Chat waits for her end; a turn Stop
    /// ended has no reply that ends, so there nothing waits.
    private func flaggedLate(_ id: String, _ care: CareNotice, first: Bool, source: TurnDoor.Source?) async {
        guard !wiped(id) else { return }  // Delete All already took everything of it
        if liteFiled.flaggedLate(id, in: &liteHistory) { saveLiteHistory() }  // review-62 MUST 3: not to the Mac
        // review-62: the card never waits for good on what iOS answers the undo with, nor on her learner or the recap.
        struct Undone: Sendable { let undone: Bool; let refused: [HandsBooking.Kind] }
        let took = await Deadline.value(within: LateFlag.undoWait) {
            let (undone, refused) = await PhoneHands.shared.undo(turn: id)
            return Undone(undone: undone, refused: refused)
        }
        await lateCard(id, care, first: first, source: source, undone: took?.undone ?? false, refused: took?.refused ?? [])
        await PhoneHerMind.shared.flaggedLate(id, care)
        // hole 7: a recap booked before the flag rings no word of it: booked again from what is left
        await PhoneRecap.wipe()
        await PhoneRecap.plan(settings: settings)
    }

    /// The late flag's card: Chat, the Watch, and for an intent the app and a notification.
    private func lateCard(_ id: String, _ care: CareNotice, first: Bool, source: TurnDoor.Source?, undone: Bool,
                          refused: [HandsBooking.Kind]) async {
        // watch-alone: a turn done on the Watch had no reply to carry the card: every flag of it goes back there
        guard !wiped(id), LateFlag.isLate(first: first && !doneOnWatch.contains(id), undone: undone) else { return }
        let line = LateFlag.line(undone: undone, refused: refused)  // the re-audit, item 4: never "stopped" what iOS kept
        // A flag only a model gave takes back a deed, never her own words while she still says them: the card is up
        // already (`raise`), and it lands beside her reply (`landCard`).
        let fixed = careTurns.isFlagged(id), waited = runningTurns.contains(id), ownWords = !fixed && waited && !undone && refused.isEmpty
        if !ownWords, let session = watchSessions.last(where: { $0.id == id })?.session {
            connectivity.send(.talkReply(LateFlag.watchCare(id: id, sessionId: session, care: care,
                                                            timestamp: Date().timeIntervalSince1970, undone: undone, refused: refused)))
        }
        // the Fable audit, item 7: Siri and Shortcuts spoke and went; the card is put up in the app and a notification
        // with its fixed words brings them to it (nothing when the card is off in Settings: the Chat line stays)
        if source == .intent, let card = CrisisCard.forReply(care, settings: settings) {
            AppNavigator.shared.showCrisis(ShownCrisisCard(card: card))
            await AmikaNotifications.shared.postLateCard()
        }
        // M5: she is still answering: the card is up already (`raise`), and the turn's one line is written once she has
        // ended, in place of everything she said without knowing. Never two cards. A turn Stop ended before her words has
        // no reply to wait for: its card is written now, also when Stop comes during this wait.
        while runningTurns.contains(id), !turnsAtWork.isStopped(id) { try? await Task.sleep(for: .milliseconds(100)) }
        guard !wiped(id), !(ownWords && hasCard(id)) else { return }
        defer { cards.remove(id) }
        if fixed { keepInstead(id, line) }
        if waited, let last = chat.lastIndex(where: { $0.turnId == id && $0.fromAmika }) {
            let keep = chat[last].id
            chat.removeAll { $0.turnId == id && $0.fromAmika && $0.id != keep }
        }
        if waited || !hasCard(id) {
            // the card beside her fixed line, in Chat, on every late flag (the Fable audit, item 6; never her model's words).
            // Item 5: it takes the place of her earlier line for the turn ("Okay. I'll remind you …").
            if let i = chat.lastIndex(where: { $0.turnId == id && $0.fromAmika }) {
                chat[i] = ChatLine(fromAmika: true, text: line, at: chat[i].at, mode: chat[i].mode, care: care, turnId: id)
            } else {
                chat.append(ChatLine(fromAmika: true, text: line, at: Date(), care: care, turnId: id))
            }
        }
    }

    /// A turn's screen on his words (TurnVerdicts: the one verdict the turn itself uses, made once per id), bounded
    /// as a reply waits (TurnVerdicts.replyWait); a screen still running then is `unknown` unless the phrase backstop
    /// flags his words, and is told again when it really ends (TurnDoor.lateWait at most). The task ends with the
    /// first tell; the late one runs on.
    @discardableResult
    private func screenFirst(_ id: String, _ text: String) -> Task<Void, Never> {
        struct Found: Sendable { let care: CareNotice? }
        let verdicts = verdicts
        let backstop = CrisisBackstop.care(forUserText: text, cardEnabled: true)
        return Task { [weak self] in
            let found = await Deadline.value(within: TurnVerdicts.replyWait) { Found(care: await verdicts.verdict(id, text)) }
            let read = found != nil && Self.modelRead(id, text, verdicts)
            self?.screened(id, TurnDoor.Screened.of(screen: found.map(\.care), modelRead: read, backstop: backstop))
            guard found == nil, self?.reports.awaitLate(id) == true else { return }
            Task { [weak self] in
                let late = await Deadline.value(within: TurnDoor.lateWait) { Found(care: await verdicts.verdict(id, text)) }
                let read = late != nil && Self.modelRead(id, text, verdicts)
                let result = late.map { TurnDoor.Screened.of(screen: .some($0.care), modelRead: read, backstop: backstop) }
                let source = self?.reports.waitsLate(id)
                if let self, let told = self.reports.late(id, result) { self.deliver(id, told) }
                // review-62 MUST 3: past the late wait the turn is closed, but its screen still runs, and a flag it
                // gives then still brings the card. Nothing waits on this (a screen that never ends holds one task).
                guard late == nil, let source else { return }
                let care = await verdicts.verdict(id, text)
                guard let self, !self.wiped(id), let told = self.reports.veryLate(id, source, care) else { return }
                self.deliver(id, told)
            }
        }
    }

    /// One turn typed or spoken on the iPhone, then every message that was queued meanwhile, oldest first.
    private func phoneTurns(text: String?, pcm: Data?) async {
        phoneTurnActive = true
        defer { phoneTurnActive = false }
        if text != nil || pcm != nil {
            let id = UUID().uuidString
            await turnsAtWork.run(id) { [self] in await phoneTurn(text: text, pcm: pcm, id: id) }
        }
        while let next = streaming.takeNext() {
            await turnsAtWork.run(next.id) { [self] in await phoneTurn(text: next.text, pcm: nil, id: next.id) }  // 46-3: its early tell was under this id
            streaming.settleCare()  // 46-3: its line has the card now
            cards.settle()
        }
        streaming.settleCare()
        cards.settle()
    }

    /// One turn on the iPhone, its crisis screen told once (TurnDoor.Reports): a typed turn's as soon as it ran, a
    /// spoken one's once his words are heard (answerOnIPhone), else from its line at the end.
    private func phoneTurn(text: String?, pcm: Data?, id: String = UUID().uuidString, source: TurnDoor.Source? = nil) async {
        // 42-1: Send's queue, the Talk button, the door: none while Delete All runs (46-1: the fixed line, the card
        // if the phrases flag his typed words; a queued turn told early is closed).
        guard !refusesTurns else {
            reports.dropped(id)
            return refuseDuringWipe(id: nil, sessionId: nil, typed: text)
        }
        busyNotice.turnTaken()  // a turn is taken: the notice from during Delete All goes
        reports.begin(id, source ?? (text != nil ? .typed : .talk))
        SpeaksFirstPhone.turnBegins(id)  // the care episode as this turn found it, before its screen (errands re-review)
        if source == .intent { SpeaksFirstPhone.book.isJob(id) }  // she never asks how they are through Siri
        if source == .intent { intentTurns[id] = .some(nil) }  // ways-in 38-5: spoken by the app only on unknown
        // The re-review of c61a7a5: marked at entry, so every path to the hands (Lite's too) knows it is not theirs
        if source == .intent { PhoneHands.shared.notTheirs.insert(id) }
        soulTurnBegan()  // SOUL.md: every turn counts, whoever answers it (a proposal lives one turn)
        AppCrashShield.shared.breadcrumbs.turnBegan()  // crash-shield: the event only, never the words
        defer { AppCrashShield.shared.breadcrumbs.turnEnded() }
        defer { intentTurns[id] = nil; PhoneHands.shared.notTheirs.remove(id) }  // a turn the hands never read leaves no mark
        connectivity.began(id)  // the turn begins before its first await: a Delete All from now on fences all of it (36-1)
        runningTurns.insert(id)
        if let text { readNow(id, text) }  // M5: the card is up at Send, before anything is waited for
        TurnStages.begin("turn")  // crash-hunt stall step 1: the Release probe's stage log (nothing on a device)
        // 39-3: a streamed turn still being answered (a Watch turn that started meanwhile) finishes first, so his line
        // shows below it, not above.
        if streaming.isBusy { TurnStages.mark("turn-wait-busy") }
        while streaming.isBusy { try? await Task.sleep(for: .milliseconds(100)) }
        if turnsAtWork.current == id { streaming.working(true) }  // thinking, with Stop, from here
        defer { if turnsAtWork.current == id { streaming.working(false) } }
        // His line shows at once (36-2): it is kept only in Chat's cache, which Delete All removes with Chat, and goes
        // nowhere else (her memory, her learner, the Mac, the Watch) before its verdict.
        if let text, !gone(id) {
            let shown = looks[id] == nil ? text : LookOnPhone.chatLine(words: text)  // phone-look: Chat keeps no picture
            chat.append(ChatLine(fromAmika: false, text: shown, at: Date(), turnId: id))
        }
        if let text, !gone(id) { await screenFirst(id, text).value }  // told before her first word is shown or spoken (round 32-5)
        TurnStages.mark("screened")
        if !gone(id) { await phoneTurnSteps(text: text, pcm: pcm, id: id) }
        TurnStages.mark("turn-steps-done")
        // Stop before their recording was heard (or while it was): its words are screened all the same (R-022).
        if let pcm, turnsAtWork.isStopped(id), !wiped(id), !reports.told(id) {
            await screenStopped(id, try? await LiteListener.transcribe(pcm, sampleRate: PhoneWakeCapture.sampleRate))
        }
        stoppedEnds(id)
        await screenEnds(id)
        TurnStages.mark("turn-done")
    }

    /// crash-hunt: why nothing on this iPhone answered (a person with no Mac then reads what is missing and what to do,
    /// not "try again"): her mind off after a crash, not downloaded, downloading, or there but not ready this moment.
    var noAnswerWhy: NoAnswerWhy {
        let download = MindDownload.shared
        #if canImport(MindLlama)
        let mindOff = PhoneMind.crashGuard.rung == .off
        #else
        let mindOff = false
        #endif
        return NoAnswerWhy.of(mindReady: download.ready, downloading: download.running, done: download.done,
                              total: download.total, mindOff: mindOff, lite: lite.availability,
                              safeMode: AppCrashShield.shared.safeMode)  // crash-shield: her mind rests in Safe Mode
    }

    /// Delete All came after turn `id` began (round 36-1): nothing more of it is shown, booked, spoken, sent or kept.
    /// Checked after every await of a turn (its screen, her hands, her mind, the Mac, Lite) before its next step.
    /// The iPhone's own turns begin in phoneTurn, the Watch's when their message arrives (WatchReplyFence.heard).
    /// So does Stop before her words (TurnsAtWork): the turn's steps end at the same checks. What must outlive a Stop
    /// (its crisis screen, the card) reads `wiped`.
    private func gone(_ id: String) -> Bool { wiped(id) || turnsAtWork.isStopped(id) }
    private func wiped(_ id: String) -> Bool { !connectivity.isCurrent(id) }

    private func phoneTurnSteps(text: String?, pcm: Data?, id: String) async {
        // One streamed turn at a time: a Watch turn that started meanwhile (during the recording) finishes first.
        if streaming.isBusy { TurnStages.mark("steps-wait-busy") }
        while streaming.isBusy { try? await Task.sleep(for: .milliseconds(100)) }
        await turnsAtWork.olderEnded(than: id, within: AwaitBound.olderTurn)  // one Stop ended, still in the hands
        guard !gone(id) else { return }
        let sessionId = TurnOrigin.phoneSessionId(turnId: id)
        PhoneHands.shared.turnBegins()  // a turn begins, whichever path answers it: the hands' slot lives one turn (round 4)
        PhoneHome.shared.turnBegins()  // and her home's question for their yes, the next turn only (crisis audit hole 8)
        await PhoneHerMind.shared.heard()  // he is talking: her learn call stops (brain.py `_stop_learning`)
        guard !gone(id) else { TurnStages.mark("steps-gone"); return }
        TurnStages.mark("steps-heard")
        if ReleaseProbe.seededTurn() {  // the Release probe (simulator only) takes the real path below
            // No Bridge in a UI test: her hands answer as with the Mac away (PhoneHandsUITests).
            if let text, let line = await PhoneHands.shared.line(for: text, choice: BrainChoice(brain: .iPhone, reason: .macAway), macAway: true, bridge: nil,
                                                                 fullScreen: fullScreen(id), screened: await turnVerdict(id, text), turnId: id) {
                guard !gone(id) else { return }
                relay(await onPhone(.lite(line), id: id, userText: text, original: nil), id: id, sessionId: sessionId, mode: .lite)
                return
            }
            guard !gone(id) else { return }  // Stop while the hands worked: no stream for a stopped turn
            let (relay, _) = await streaming.run(Self.uiTestStream(), id: id, sessionId: sessionId, speakHere: false, userText: text,
                                                 crisisCard: settings.crisisCard, careCheck: careTurn(id), emergency: CareReply.emergency(settings), cardUp: { self.raise(id, $0) }) { _ in }
            finishStreamedTurn(relay, spoken: false)
            return
        }
        if await answerOnIPhone(id: id, sessionId: sessionId, text: text, pcm: pcm, sampleRate: PhoneWakeCapture.sampleRate, fromWatch: false) { return }  // phone brain
        if let pixels = looks.removeValue(forKey: id) {  // phone-look: her eyes here did not take it: the Mac's, or why not
            return await lookElsewhere(pixels, words: LookOnPhone.words(inTurnText: text), id: id, sessionId: sessionId)
        }
        let route = await liteRoute()
        guard !gone(id) else { TurnStages.mark("route-gone"); return }
        TurnStages.mark("lite-route", "lite=\({ if case .lite = route { true } else { false } }())")
        if case .lite(let why) = route {
            if let text { await liteText(id: id, sessionId: sessionId, text: text, why: why) }
            else if let pcm { await liteAudio(id: id, sessionId: sessionId, pcm: pcm, why: why) }
            return
        }
        var context = context()
        context.device = "phone"  // he is talking to the iPhone, not the Watch
        let quiet = settings.quietHours.contains(Date(), calendar: .current)
        var outcome = BridgeOutcome.unreachable
        var fallbackLine = BridgeError.unreachable("").userMessage
        var bridgeCare: CareNotice?  // the Bridge's verdict with its failure, if it sent one
        if let bridge = try? client() {
            let events = pcm.map {
                bridge.audioStream(AudioRequest(sessionId: sessionId, pcm: $0, context: context, sampleRate: PhoneWakeCapture.sampleRate))
            }
                ?? bridge.talkStream(TalkRequest(sessionId: sessionId, text: text ?? "", context: context))
            PhoneBrain.shared.started(id, brain: .mac)
            PhonePresence.shared.acknowledge(PresenceHeard.of(text: text, pcm: pcm, sampleRate: PhoneWakeCapture.sampleRate), turnId: id,
                                             settings: settings, speaksHere: settings.voice && !quiet && appSpeaks(id))  // presence: "Mm." while she thinks
            let (relay, _) = await streaming.run(events, id: id, sessionId: sessionId, speakHere: settings.voice && !quiet && appSpeaks(id),
                                                  speed: settings.voiceSpeed, userText: text, crisisCard: settings.crisisCard,
                                                  careCheck: careTurn(id), emergency: CareReply.emergency(settings), cardUp: { self.raise(id, $0) }, onHeard: { self.heardNow(id, $0) }) { PhoneBrain.shared.heard(id, $0); PhonePresence.shared.heard(id, $0) }
            PhoneBrain.shared.ended(id)
            PhonePresence.shared.turnEnded()
            phoneBrainAfterTurn()
            if relay.hasSentAnything {
                finishStreamedTurn(relay, spoken: pcm != nil)
                return
            }
            if case .nothingSent(let failure) = relay.outcome {
                fallbackLine = failure.fallbackText
                outcome = .of(TalkResponse(text: failure.fallbackText, avatarState: "sad", fallback: true, error: failure.error))
            }
            bridgeCare = relay.care?.notice
        }
        // 38-3b: the turn's own screen on his typed words (made once per turn by screenFirst, so read at once here), so
        // a flag only the model screen gave shows its card on the error line too, not the phrase backstop's alone.
        var turnVerdict: CareNotice?
        if let text { turnVerdict = held(await verdicts.verdict(id, text, within: TurnVerdicts.replyWait)) }
        raise(id, turnVerdict)
        guard !gone(id) else { return }  // 36-1: no fallback, Lite turn or error line for a turn Delete All came during
        // Nothing of hers came: Lite Amika answers when it can, else the line says what is wrong.
        switch liteSwitch.record(outcome, now: nowStamp) {
        case .answerInLite(let why):
            if let text { await liteText(id: id, sessionId: sessionId, text: text, why: why) }
            else if let pcm { await liteAudio(id: id, sessionId: sessionId, pcm: pcm, why: why) }
        case .showError(let message):
            chat.append(errorLine(message, userText: text, bridgeCare: bridgeCare, screened: turnVerdict, turnId: id))
        case .useBridgeReply:
            chat.append(errorLine(fallbackLine, userText: text, bridgeCare: bridgeCare, screened: turnVerdict, turnId: id))
        }
    }

    /// An error line on the iPhone's own turn, with the card it is due (D-60): the Bridge's verdict if it sent one
    /// with its failure, else the phrase backstop on what he typed (a spoken turn was never heard: nothing to read),
    /// and the turn's own screen (`screened`, 38-3b): a card the model screen gave shows though no phrase matched.
    private func errorLine(_ message: String, userText: String?, bridgeCare: CareNotice?, screened: CareNotice?,
                           turnId: String) -> ChatLine {
        let care = CrisisBackstop.care(forUserText: userText, bridge: bridgeCare, screened: screened, cardEnabled: settings.crisisCard)
        // speaks-first: the Bridge failed and the phone did not screen this turn: a flag here holds her first words too.
        let flag = CrisisBackstop.care(forUserText: userText, bridge: bridgeCare, screened: screened, cardEnabled: true)
        if flag?.showsCard == true {
            SpeaksFirstPhone.turnRead(.flagged, care: flag, turn: turnId)
        }
        return ChatLine(fromAmika: true, text: NoMacText.shown(message, paired: macPaired, why: noAnswerWhy), at: Date(), care: care, turnId: turnId)
    }

    /// -AmikaUITest: a seeded stream (no Bridge), slow enough for a UI test to see the status bar and the cursor.
    private static func uiTestStream() -> AsyncThrowingStream<StreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                // The card without her mind (CrisisUITests): she never says a word, and the turn times out.
                if ProcessInfo.processInfo.arguments.contains("-AmikaMindNeverAnswers") {
                    try? await Task.sleep(for: .seconds(45))
                    continuation.finish(throwing: LiteError.failed)
                    return
                }
                let steps: [(Double, StreamEvent)] = [
                    (0.0, .status(StreamStatus(phase: "thinking"))),
                    (8.0, .status(StreamStatus(phase: "tool", detail: "Checking your messages"))),
                    (6.0, .text("Hi! ")),
                    (5.0, .text("You have nothing waiting.")),
                    (5.0, .done(StreamDone(text: "Hi! You have nothing waiting.", avatarState: "happy"))),
                ]
                for (delay, event) in steps {
                    try? await Task.sleep(for: .seconds(delay))
                    continuation.yield(event)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

// MARK: - Phone brain (docs/PHONE_BRAIN.md, D-70): the iPhone answers a live turn when it is the faster mind

extension PhoneModel {
    /// Answers the turn on this iPhone when AmikaCore TurnAnswerer says so, as herself, her voice sentence by sentence
    /// through the same StreamingRelay as the Mac's stream, and the "on iPhone" label:
    /// - her own mind once her GGUF is ready (PhoneHerMind: llama.cpp, her prompt, gates and memory on this iPhone);
    /// - else Apple's model with her memory from the Bridge (or his cached core facts) and her rules (Lite's prompt).
    /// His words are screened once for the turn, off the main actor, before the hands (turnVerdict): the one verdict
    /// holds the hands, gives her the crisis note and the card when the Bridge gave none.
    /// True: the turn is done here. False: nothing of hers went out, and the Mac's path takes the same turn as before
    /// (it also decides about Lite Amika).
    /// phone-pocket's record of the Talk: how long the phone's own crisis screen took on it, and whether it came after
    /// the 2 s the turn waits. A screen still running has no time yet and is late. A closed record ignores it.
    static func recordScreenTiming(_ id: String, _ verdicts: TurnVerdicts) async {
        let timed = verdicts.timing(id)
        PhonePocket.shared.screened(id, ms: timed?.ms, late: timed?.late ?? true)
    }

    /// SOUL.md (the lead's review 3): a turn of theirs began, from any source (the iPhone, the Watch, a Look): counted,
    /// so a proposal lives one turn; the card of one no tap can save any more goes.
    func soulTurnBegan() {
        guard let talk = PhoneSoul.talk else { return }
        talk.began()
        if soulProposal != nil, !talk.isLive(tap: true) { soulProposal = nil }
    }

    /// A stop phrase took the turn (StopPhrase): her voice stops, a short haptic here, and on a Watch turn the end of a
    /// stopped turn (StopEnding), which the Watch already takes as Stop. Nothing is shown in Chat or kept.
    private func endTalkQuietly(_ stop: StopPhrase.Outcome, id: String, sessionId: String, fromWatch: Bool) {
        PhoneBrain.shared.untimed(id)
        PhoneSoul.talk?.forget()  // the lead's review 3: a stop phrase ends a waiting soul proposal; "yes" after it saves nothing
        soulProposal = nil
        if streaming.isBusy { stopAmika() }
        if fromWatch {
            connectivity.send(.talkReply(StopEnding.watchMessage(stop, id: id, sessionId: sessionId, timestamp: Date().timeIntervalSince1970)))
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(stop == .endTalk ? .success : .warning)
        }
    }

    fileprivate func answerOnIPhone(id: String, sessionId: String, text: String?, pcm: Data?, sampleRate: Int,
                                    fromWatch: Bool) async -> Bool {
        guard !ReleaseProbe.seededTurn() else { return false }
        let brain = PhoneBrain.shared
        let herMind = PhoneHerMind.shared
        _ = await Deadline.value(within: AwaitBound.mindFile) { () async -> Bool? in await MindDownload.shared.readyChecked(); return true }  // a background relaunch: the launch's check of her file first (review 4)
        herMind.prepareIfReady()  // her GGUF came and was checked since the last turn: her mind is made now, once
        TurnStages.mark("prepared", "ready=\(herMind.ready)")
        let importsAtStart = herMind.imports  // Keep her memory: an import during this turn drops it (below)
        // The pocket plan for this moment is obeyed (review 3): low memory, critical heat or a flat battery keep her
        // model unloaded and the turn on Lite or the Mac. Checked once, before the governor is asked anything.
        let stuck = herMind.engineStuck  // crash-hunt breaker: her engine still held by a reply told to stop
        if stuck { TurnStages.mark("mind-breaker") }
        // review-62: the plan waits behind a load of her model, and a load waits for the engine: never asked while a
        // reply told to stop still holds it, and never for good.
        let plan = stuck ? nil : await Deadline.value(within: AwaitBound.plan) { () async -> PocketPlan? in await PhonePocket.shared.planNow() }
        let herReady = plan.map { PocketTurn.herMindReady(mindMade: herMind.ready, plan: $0) } ?? false
        guard !gone(id) else { return true }  // 36-1: nothing of a turn Delete All came during is begun here
        liteAvailability = lite.availability
        // Known before this turn. With her mind ready, a Mac never paired or not heard from is away too (MacPresence):
        // LiteSwitch starts .full at each launch, which does not mean the Mac is there. "Ready" is the pocket plan's
        // (herReady): a mind the plan keeps unloaded does not count.
        let paired = BridgePairing.isPaired(saved: UserDefaults.standard.string(forKey: "amika.bridgeURL"), apiKey: apiKey)
        let presence = MacPresence.of(paired: paired, lite: liteSwitch, now: nowStamp)
        // First-run step 6: never paired is away even without her mind, so Lite answers at once (no Mac path first).
        var macAway = PhoneOnlyTurn.macAway(paired: paired, liteMode: liteSwitch.mode == .lite, herMindReady: herReady,
                                            presence: presence)
        guard brain.answerer(text: nil, herMindReady: herReady, liteAvailable: liteAvailability.isAvailable,
                             macAway: macAway).choice.brain == .iPhone else { return false }
        brain.started(id, brain: .iPhone)  // his message is whole: on a spoken turn the clock includes hearing it here
        var spoken: String?
        if text == nil, let pcm {
            let words = try? await LiteListener.transcribe(pcm, sampleRate: sampleRate)
            guard !gone(id) else { await screenStopped(id, words); brain.untimed(id); return true }
            guard let words, !words.isEmpty else {
                brain.untimed(id)  // not heard here: no speed of the iPhone's mind, and the next path answers it
                return false
            }
            spoken = words
            readNow(id, words)  // M5: heard: the card now, before the model screen, her hands and her mind
        }
        let heard = text ?? spoken ?? ""
        // phone-look: "Amika, look" on this iPhone opens the camera (the Watch's goes through answerWithLook)
        if !fromWatch, looks[id] == nil, case .look = SpokenRequest.route(heard) {
            brain.untimed(id)
            let open = LookCameraSheet.available
            if open { lookCameraOpen = true }
            relay(await onPhone(TalkResponse(text: open ? LookOnPhone.cameraOpenLine : LookOnPhone.noCameraLine, avatarState: "idle"),
                                id: id, userText: heard, original: nil), id: id, sessionId: sessionId)
            return true
        }
        // Reviewer 38-10: words that parse whole as a stop phrase are not recorded as talk or as a turn she decided
        // on until the stop rule below has declined them (the grammar alone, no verdict: the rule itself runs later).
        let mayStop = text == nil && StopPhrase.take(heard, verdict: nil) != nil
        if !mayStop { PhonePocket.shared.answeredHere(id) }  // the pocket day records which mind answered (once he was heard here)
        if text == nil, !heard.isEmpty { screenFirst(id, heard) }  // a spoken turn's screen, told once his words are heard
        // A Look, mail, approvals, her tools when he asks for them: the Mac's, whatever the setting says (MacNeed).
        // With the Mac away no mind here can do it: she says so with a fixed true line, no model asked (MacAway).
        var answerer = brain.answerer(text: heard, herMindReady: herReady, liteAvailable: true, macAway: macAway)
        if MacPresence.probeFirst(presence, need: brain.need(heard), herMindReady: herReady), !macAway {
            // He asked for the Mac's part and nothing is known: one /health (3 s), never the turn's Bridge timeouts.
            let health = try? await client().withTimeout(LiteSwitch.probeTimeout).health()
            if liteSwitch.recordHealth(reachable: health != nil, openamika: health?.openamika, now: nowStamp) { liteCameBack() }
            macAway = liteSwitch.mode == .lite
            answerer = brain.answerer(text: heard, herMindReady: herReady, liteAvailable: true, macAway: macAway)
            guard !gone(id) else { brain.untimed(id); return true }
        }
        let choice = answerer.choice
        if !mayStop { brain.decided(heard) }  // whether this turn was about mail, for "send it" next (MailTurnMemory)
        // He talked over her: the older turn ends first, before anything of this turn is booked (review finding B).
        if streaming.isBusy {
            stopAmika()
            for _ in 0..<20 where streaming.isBusy { try? await Task.sleep(for: .milliseconds(50)) }
            guard !gone(id) else { brain.untimed(id); return true }
        }
        switch TurnOverlap.outcome(stillBusy: streaming.isBusy, stoppedByWatch: stoppedTurns.remove(id) != nil) {
        case .go: break
        case .stoppedByWatch: return true
        case .busy:
            brain.untimed(id)
            relay(await onPhone(TalkResponse(text: TurnOverlap.busyLine, avatarState: "idle", fallback: true, error: "busy"), id: id,
                                userText: heard, original: nil), id: id, sessionId: sessionId)
            return true
        }
        // One crisis verdict for the turn, before the hands (D-273): the same one holds the hands, gives her the crisis
        // note and the card when the Bridge gave none. With the Mac away it is the only one.
        // Bounded as a reply made here waits (fable-review-app round 5): a screen that stalls gives the phrase
        // backstop's verdict after TurnVerdicts.replyWait, and its own is kept for the turn when it comes.
        let verdict = held(await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait))
        guard !gone(id) else { brain.untimed(id); return true }  // 36-1: Delete All during the screen books nothing
        raise(id, verdict)  // M5
        TurnStages.mark("verdict", "answerer=\(choice.brain)")
        // AGENT.md (the lead's review 2): an App Intent turn (Shortcuts, Siri) never answers what waits for their yes.
        if intentTurns.index(forKey: id) != nil { PhoneHands.shared.notTheirs.insert(id) }
        if fromWatch { PhoneHands.shared.watchTurns.insert(id) }  // smart-home: her home's locks are never changed from the Watch
        // Her hands on this iPhone (docs/briefs/phone-hands.md): a reminder, timer, alarm or his calendar, booked or
        // read here, said with a fixed line like MacAway's. A turn the crisis screening flags books nothing (nil).
        // crisis-late (D-67001): a deed that cannot be taken back waits for the screen's own verdict, with no limit
        let handsLine = await PhoneHands.shared.line(for: heard, choice: choice, macAway: macAway, bridge: macAway ? nil : (try? client()),
                                                     fullScreen: fullScreen(id), screened: verdict, turnId: id)
        guard !gone(id) else { brain.untimed(id); return true }  // 36-1: during her hands (what they booked went with the wipe)
        TurnStages.mark("hands", "line=\(handsLine != nil)")
        // talk-flow item 2: a spoken stop phrase ("that's all", "stop", "never mind"), after the crisis screen (any
        // verdict and the rule takes nothing) and after the hands (a line from them means they took it). Taken: the talk
        // ends quietly, nothing goes to her mind, nothing is learned, no turn is kept.
        // crisis-reach's ruling: only a verdict that came and is clean; a screen still running means not a stop.
        if text == nil, handsLine == nil {
            let stop = await StopPhrase.take(heard, verdicts: verdicts, id: id, within: TurnVerdicts.replyWait,
                                             modelOn: PhoneCrisisScreen.shared.status == .on)
            guard !gone(id) else { brain.untimed(id); return true }  // round 48: Delete All during the stop phrase's wait
            if let stop {
                endTalkQuietly(stop, id: id, sessionId: sessionId, fromWatch: fromWatch)
                return true
            }
        }
        if mayStop {  // the rule declined it (a verdict, a late screen, the hands took it): an ordinary turn after all
            PhonePocket.shared.answeredHere(id)
            brain.decided(heard)
        }
        // A flagged turn that also reads as a Mac request: with her mind ready she answers with care, no Mac line first.
        // Which path answers (PhoneTurnRoute): the one decision the eval's turn makes the same way.
        let route = PhoneTurnRoute.of(answerer, handsLine: handsLine, macAway: macAway, paired: paired,
                                      careShown: verdict?.showsCard == true, herMindReady: herReady, herTurnReady: herMind.turn != nil)
        let careFirst = route.careFirst
        let awayLine = route.line
        // SOUL.md by talking (PhoneSoul, docs/briefs/soul.md): only their own words (`heard`) propose a change; their
        // next closed yes or the Save card saves it. A flagged turn is crisis care's and never edits her soul. An App
        // Intent turn (Shortcuts, Siri: not spoken or typed by them here) never proposes or saves, and any turn the soul
        // talk does not take (hands, the Mac) drops a waiting proposal (the lead's review).
        let fromIntent = intentTurns.index(forKey: id) != nil
        if handsLine != nil || route.path == .mac || fromIntent {
            PhoneSoul.talk?.forget()
            soulProposal = nil
        }
        guard route.path != .mac else { return false }
        // The lead's review 2: before a line is proposed, the whole screen here reads their words and the line itself
        // (CrisisScreen.flags, the card's switch aside); either flagged: crisis care's turn, never an edit.
        // The independent review of 7b7792df (M1d): the whole screen reads the whole message before ANY answer of her
        // soul (an edit, a refusal), not only before a proposal; the turn's verdict above already read all of it.
        // The lead's ruling on fb2f8a51: the order runs in AmikaCore (SoulTurnOrder.run, executed in its tests): the
        // whole screen, then the soul's answer, then her mind with every word the answer does not cover (`mindHeard`).
        // The card and every later screen still read the whole message (`heard`).
        let crisisScreen = PhoneCrisisScreen.shared
        let order = await SoulTurnOrder.run(heard, verdict: verdict, talk: handsLine == nil && !fromIntent ? PhoneSoul.talk : nil,
                                            cardEnabled: settings.crisisCard) { crisisScreen.flags($0) }
        guard !gone(id) else {
            stoppedFlag(id, order.verdict)
            if turnsAtWork.isStopped(id), !wiped(id), case .soulOnly(let answer) = order.step, answer == Soul.savedReply {
                herMind.soulChanged()  // saved before Stop: it holds, and is said (stoppedEnds)
                PhoneHands.shared.did(id, answer)
            }
            brain.untimed(id)
            return true
        }
        // The lead's ruling on c5a421a0 (MUST 3): a turn only the soul's screen flagged is crisis care's too, as on
        // the Mac (brain.py `crisis = ... or soul_flagged`): her mind, the card and what she learns read this verdict.
        let wordsVerdict = order.verdict
        // phone-look step 3: a picture is read by her eyes only on her own mind's path, after their words' screen; her
        // description is screened (alone, and with their words) before any of it reaches her turn (LookOnPhone.prepare).
        var lookExtra: [String] = []
        var lookVerdict: CareNotice?
        let pictureTurn = looks[id] != nil
        let lookWords = LookOnPhone.words(inTurnText: heard)
        if route.path == .her, herMind.turn != nil, let pixels = looks.removeValue(forKey: id) {
            lookingHere = true
            let outcome = await LookOnPhone.prepare(words: lookWords, wordsVerdict: wordsVerdict, screen: { crisisScreen.flags($0) },
                                                    look: { try await herMind.look(pixels) })
            lookingHere = false
            guard !gone(id) else { brain.untimed(id); return true }
            switch outcome {
            case .flaggedWords: break  // the turn's own verdict is the card; her eyes never ran
            case .flaggedDescription(let care): lookVerdict = care  // nothing she saw is said: crisis care's turn
            case .answered(let description): lookExtra = [LookOnPhone.seen(description, words: lookWords)]
            case .couldNotLook(let trouble):
                brain.untimed(id)
                relay(await onPhone(TalkResponse(text: trouble.line, avatarState: "sad", fallback: true, error: "look"), id: id,
                                    userText: heard, original: nil), id: id, sessionId: sessionId)
                return true
            case .stopped:
                brain.untimed(id)
                return true
            }
        } else if pictureTurn {
            brain.untimed(id)
            return false  // not her own mind's turn: phoneTurnSteps gives it to the Mac's Look, or says why not
        }
        let turnVerdict = TurnVerdicts.stronger(wordsVerdict, lookVerdict)
        raise(id, turnVerdict)  // M5: a turn only the soul's screen flagged too (phone-look: or only what she saw)
        var mindHeard = heard, soulLead: String? = nil
        switch order.step {
        case .mind: break
        case .soulThenMind(let answer, let rest): (mindHeard, soulLead) = (rest, answer)
        case .soulOnly(let answer):
            brain.untimed(id)
            soulProposal = PhoneSoul.talk?.pending
            if answer == Soul.savedReply { herMind.soulChanged() }
            relay(await onPhone(TalkResponse(text: answer, avatarState: "talking"), id: id, userText: heard, original: nil),
                  id: id, sessionId: sessionId)
            return true
        }
        // With her mind ready, the Mac's part is said with the fixed line and she answers the rest in the same reply.
        // Ready as the pocket plan says (herReady, fable-app round 4): low memory, critical heat or a flat battery keep
        // her model unloaded here too.
        let herTurnForAway = route.path == .macAwayWithHer ? herMind.turn : nil
        if awayLine != nil, herTurnForAway == nil { brain.untimed(id) }  // a fixed line is not a speed of the iPhone's mind
        if macAway { Task { _ = await liteRoute() } }  // time to see if the Mac is back: in the background

        let bridge = macAway ? nil : try? client()
        let screening: Task<BrainScreenResponse?, Never>? = bridge.map { b in Task { try? await b.brainScreen(heard) } }
        // M5: the Mac's screen flags what the phone's did not: the card the moment that verdict lands, mid-reply too
        if let screening {
            Task { [weak self] in
                guard let care = await screening.value?.care?.notice, let self, self.runningTurns.contains(id) else { return }
                self.raise(id, care)
            }
        }
        var holds = false
        let herEnding = HerTurnEnding()
        var appleAnswers = false  // Apple's model answers this turn: Lite (the same model) is no next rung after a cut
        var repair: (@Sendable (String) -> (text: String, fired: Bool))? = PhoneHonesty.repair(for: mindHeard)
        var snapshots: AsyncThrowingStream<String, Error>
        let tones = LineTones()  // how her mind says each part, for her face (Feeling.swift)
        var hers = false  // message E: her own mind writes this reply (its care check runs inside BrainSession.turn)
        // Share to Amika: a link or text they shared lately, as UNTRUSTED data in her context (never turn text); on her
        // own mind's paths only (the Mac's brain and Lite do not get it).
        var sharedNotes = PhoneShare.shared.notes()
        // MUST 2 (the lead's review of 050f522): at the turn's keep, only their own words are learned; her learn call
        // never reads the exchange, now or after a relaunch. Marked before the turn runs (awaited), and the keep's own
        // step runs in its callback, with no hop to a task (the re-review of c61a7a5).
        let withhold: @Sendable (String) -> Void
        if sharedNotes.isEmpty, LookOnPhone.learnsWhole(pictureTurn: pictureTurn, words: lookWords) {
            withhold = { _ in }
        } else {
            // review-62: not marked in time, the shared words stay out of her context: they must never be learned.
            let marked = await Deadline.value(within: AwaitBound.learnerNote) { () async -> (@Sendable (String) -> Void)? in
                await PhoneHerMind.shared.withhold(id)
            }
            if marked == nil { sharedNotes = [] }
            withhold = marked ?? { _ in }
            guard !gone(id) else { brain.untimed(id); return true }  // Stop meanwhile: none of her words start
            // phone-look: not marked in time, her reply about a picture could be learned: she says she could not look
            // instead (a flagged turn is crisis care's and is never learned from, so it goes on)
            if marked == nil, pictureTurn, !LookOnPhone.remembers(lookWords), turnVerdict?.showsCard != true {
                brain.untimed(id)
                relay(await onPhone(TalkResponse(text: LookTrouble.failed.line, avatarState: "sad", fallback: true, error: "look"), id: id,
                                    userText: heard, original: nil), id: id, sessionId: sessionId)
                return true
            }
        }
        if route.path == .macAwayWithHer, let awayLine, let herTurn = herTurnForAway, case .needsMac(let need) = choice.reason {
            repair = nil
            hers = true
            var here = context()
            if !fromWatch { here.device = "phone" }
            let ending = herEnding
            snapshots = MacAway.withHer(awayLine, MindCut.endingWithPartLine(
                herTurn.snapshots(mindHeard, verdict: turnVerdict, context: BrainTalkContext(here), includeHealth: settings.healthContext,
                                  extra: [MacAway.contextNote(need)] + NothingDone.extra(route.path, acted: false) + sharedNotes,
                                  turnId: id, tones: tones) { ending.kept = $0.turn.kept; ending.cut = MindCut.wasCut($0.turn.events); withhold(id) },
                cut: { ending.cut }))
        } else if let awayLine {
            snapshots = MacAway.reply(awayLine)
        } else if route.path == .her, let herTurn = herMind.turn {
            // Her own mind: her brain keeps her rules (honesty included) and files the turn in her memory here.
            repair = nil
            hers = true
            var here = context()
            if !fromWatch { here.device = "phone" }
            let ending = herEnding
            // NothingDone (off by default): the hands answered nothing on this path, so nothing acted.
            // review 67 A: "Forget that." (the whole utterance) is about their last message: she asks, and on a clear yes
            // the delete runs in the turn's place in her chain, is read back, and only then does she say so. A flagged
            // turn keeps her own reply and forgets nothing. `before`: the message shown just before this one; when her
            // memory does not hold it (the hands, a Look, the Mac) nothing goes, and she says so.
            var closing: (@Sendable (Bool) -> ForgetSaid?)?
            if turnVerdict?.showsCard != true {
                let (store, asked) = (PhoneHerMind.shared.memory(), mindHeard)
                let before = chat.last { !$0.fromAmika && $0.turnId != id }.map { $0.turnId ?? "chat" }
                closing = { care in
                    guard let store else { return ForgetSpoken.isStrict(asked) ? ForgetSaid(state: .failed) : nil }
                    return store.closeForget(asked, turnId: id, before: before, care: care)
                }
            }
            // her-morning: the day's first turn knows what today holds (tomorrow's pack); never a flagged one
            let today = turnVerdict?.showsCard == true ? [] : await PhoneTomorrow.firstTurn(id, words: mindHeard, settings: settings)
            guard !gone(id) else { brain.untimed(id); return true }
            // crash-hunt (review-62 SHOULD 5): a reply her bound cut partway ends with the part line, said and sent as hers.
            snapshots = MindCut.endingWithPartLine(
                herTurn.snapshots(mindHeard, verdict: turnVerdict, context: BrainTalkContext(here), includeHealth: settings.healthContext,
                                  closing: closing,
                                  extra: NothingDone.extra(route.path, acted: false) + today + sharedNotes + lookExtra, turnId: id, tones: tones) { ending.forgot = $0.forgot; ending.kept = $0.turn.kept; ending.cut = MindCut.wasCut($0.turn.events); withhold(id) },
                cut: { ending.cut })
        } else if let check = careTurn(id) {
            // On a care turn only fixed lines are said, so Apple's model is not asked either: they come at once.
            repair = nil
            appleAnswers = true
            snapshots = MacAway.reply(CareReply.said("", his: mindHeard, check: check))
        } else {
            let (memory, recall) = await brain.memory(for: mindHeard, client: bridge)
            guard !gone(id) else { brain.untimed(id); return true }
            holds = PhoneHonesty.holds(mindHeard, earlier: brain.earlier(sessionId), recall: recall)
            var here = liteContext()
            if !fromWatch { here.device = "phone" }
            let ending = herEnding
            appleAnswers = true
            snapshots = MindCut.endingWithPartLine(
                brain.snapshots(for: mindHeard, sessionId: sessionId, persona: persona, context: here, memory: memory) { ending.cut = true },
                cut: { ending.cut })
        }
        TurnStages.mark("route", "path=\(route.path) mind=\(answerer.mind)")
        if let soulLead { snapshots = MacAway.withHer(soulLead, snapshots) }  // M1d: her refusal line, then her reply to the rest
        let cardEnabled = settings.crisisCard
        let (holdWhole, repairing, flagged) = (holds, repair, turnVerdict?.showsCard == true || AliveCareSource.now)
        let turnVerdicts = verdicts
        let (events, input) = AsyncThrowingStream<StreamEvent, Error>.makeStream()
        // phone-pocket: each snapshot keeps a Watch turn's background task (fable-app review item 6).
        let watched = PocketWake.watching(snapshots) { Task { @MainActor in PhonePocket.shared.progress(id) } }
        let producer = Task { @MainActor in
            let ending = await PhoneBrainTurn.run(
                snapshots: watched, holdWhole: holdWhole, repair: repairing,
                // A flagged turn, and any other while care lasts, is said neutral: her face stays calm.
                tone: { sentence in flagged ? Feeling.neutralTone : tones.tone(of: sentence) },
                voice: { sentence in
                    let audio = await Deadline.value(within: 6) { @MainActor in await LiteVoice.shared.speak(sentence)?.audio.base64EncodedString() }
                    await MainActor.run {
                        LiteVoice.shared.heard(audio == nil ? .system : .stock)
                        PhonePocket.shared.progress(id)  // her voice for a sentence is made: the turn moves
                    }
                    return audio
                },
                care: {  // the Bridge's verdict if it came in time (never holds her words: asked after her last sentence), else the turn's
                    // The turn's verdict read again (fable-review-app round 6): a screen slower than the first 2 s gives
                    // its card here, at the reply's end, while the Bridge's screen is waited for alongside.
                    async let screen = Deadline.value(within: 2) { await screening?.value ?? nil }
                    let late = await turnVerdicts.verdict(id, heard, within: TurnVerdicts.replyWait)
                    await Self.recordScreenTiming(id, turnVerdicts)
                    return PhoneCare.onReply(screen: await screen, verdict: TurnVerdicts.stronger(turnVerdict, late),
                                             userText: heard, cardEnabled: cardEnabled)
                },
                emit: { _ = input.yield($0) })
            if case .failed(sentAnything: true) = ending { input.finish(throwing: LiteError.failed) } else { input.finish() }
            return ending
        }
        // Who says it: D-57 for a Watch turn; the iPhone (Voice on, not quiet hours) for its own (AmikaCore TurnOrigin).
        let speaks = fromWatch ? PhoneTalkVoice.shared.phoneSpeaks(turnId: id, settings: settings)
            : settings.voice && !settings.quietHours.contains(Date(), calendar: .current) && appSpeaks(id)  // 38-5
                && !ReleaseProbe.noVoice  // the probe's no-voice run (simulator only)
        let label = BrainChoice.label(iPhoneWasChosen: true)
        if fromWatch, !speaks { watchStops.began(id) }  // the Watch plays her reply: its Stop says how far (round 10)
        turnStops[id] = { producer.cancel() }  // Delete All stops her reply, not only what is kept of it
        // Crash-hunt (the lead): she never looks frozen. None of her words on screen after StillThinking.after seconds:
        // "still thinking" in Chat and on her face, no cut and no new message; her first words or the turn's end end it.
        // Her face thinks from the start (faceAfter), not only after 12 s; never on a flagged turn or in care.
        let words = StillThinking.Words()
        let calm = turnVerdict?.showsCard == true
        let still = Task { @MainActor [weak self] in
            guard await StillThinking.wait(after: StillThinking.faceAfter, settled: { words.came }), !Task.isCancelled, !words.came else { return }
            if !calm, !AliveCareSource.now, self?.gone(id) == false { self?.petStillThinking(true, publish: false) }
            guard await StillThinking.wait(after: StillThinking.after - StillThinking.faceAfter, settled: { words.came }),
                  let self, !Task.isCancelled, !words.came, !self.gone(id) else { return }
            TurnStages.mark("still-thinking")
            self.streaming.stillThinking(true)
            self.petStillThinking(true, publish: fromWatch)
        }
        // message E: her own mind that knew of the flag checked every word itself (BrainSession.turn), and a fixed line
        // of the app's is no mind's. Apple's model is checked here, on a flagged turn and in the episode.
        // One only a model flagged: her own reply, put right there too; a phrase's flag that comes later still takes it back.
        let tended = awayLine != nil && !hers || hers && turnVerdict?.answersWithTheFixedLine == true
        var (relay, _) = await streaming.run(events, id: id, sessionId: sessionId, speakHere: speaks, spokenOnPhone: fromWatch && speaks,
                                             fromWatch: fromWatch, speed: settings.voiceSpeed, userText: heard,
                                             crisisCard: settings.crisisCard, screened: turnVerdict, mode: label,
                                             careCheck: hers || tended ? nil : careTurn(id), tendedByHer: tended, emergency: CareReply.emergency(settings),
                                             rescreen: { await turnVerdicts.verdict(id, heard, within: TurnVerdicts.replyWait) },
                                             cardUp: { self.raise(id, $0) }, madeHere: true) { chunk in
            // Delete All came during this turn (fable-review-app round 11): nothing more of it is timed or sent to the
            // Watch, where a late chunk would be shown, saved and announced after its wipe.
            TurnStages.markOnce("shown")
            if !words.came { words.set(); petStillThinking(false, publish: fromWatch) }
            brain.forward(id, chunk) { chunk in
                brain.heard(id, chunk)
                if fromWatch { connectivity.send(.talkReply(chunk)) }
            }
        }
        // What played at a Stop, read as run returns (fable-review-app round 6): a talk-over's next turn may run the
        // streamer again before this turn's model and her turn have settled, and that clears it.
        let heardAtStop = streaming.heardWords(id)
        still.cancel()
        streaming.stillThinking(false)
        petStillThinking(false, publish: fromWatch)
        TurnStages.mark("streamed", "sent=\(relay.hasSentAnything)")
        producer.cancel()  // after a Stop the model need not finish; normally it already has
        _ = await producer.value
        TurnStages.mark("producer-done")
        turnStops[id] = nil
        // Fable-review-app round 5: a Stop while her model still wrote ends her turn on its own task; her turn as her
        // session kept it (herEnding) is read once that has run, so it is cut below by what played, not left whole.
        if herTurnForAway != nil || answerer.mind == .her || careFirst, let herTurn = herMind.turn { await herTurn.settled() }
        TurnStages.mark("settled")
        brain.ended(id)
        screening?.cancel()
        let shown = relay.careNotice
        // Delete All came during this turn: nothing of it is kept (WipeFence), Chat's line nor her learner, and a turn
        // her mind dropped because Delete All came while it waited (BrainTurnFailed.deleted, review fable-core round 7)
        // goes to neither the Mac nor Lite: his message was said before Delete All. The check comes before her learner
        // (round 5): a turn that outlasts Delete All and ends once the next turn has made her mind again would hand his
        // words from before Delete All to the new learner. Not measured on the iPhone: these orders need a reply
        // outlasting Delete All, or a turn waiting behind one. A Watch turn that got no word is released at once
        // (talk_timeout, as an idle turn), not left to PocketWake's 30 s.
        if !brain.current(id) || gone(id), fromWatch, !relay.hasSentAnything { PhonePocket.shared.dropped(id) }
        guard brain.current(id), !gone(id) else { return true }
        // D-2 (review round 2): a Stop while she still spoke a reply her model had finished: her turn keeps what he
        // heard (her history, her memory), and her learn call gets the turn as he heard it. The Mac's line said before
        // her reply (MacAway.withHer) is not hers to cut. Round 10: a turn the Watch spoke is cut by what the Watch
        // says had begun to play (`heard_words` on its Stop; WatchStops); a Stop after the turn ended is cut then.
        let awayWords = herTurnForAway != nil ? BrainHeard.words(awayLine ?? "") : 0
        let watchStop = watchStops.ended(id, awayWords: awayWords, herTurn: herEnding.kept != nil)
        if let spoken = heardAtStop, herEnding.kept != nil, let herTurn = herMind.turn {
            herEnding.kept = await herTurn.heardKept(id, words: max(0, spoken - awayWords))
        } else if let watchStop, herEnding.kept != nil, let herTurn = herMind.turn {
            herEnding.kept = await herTurn.heardKept(id, words: watchStop.words)
        }
        guard !gone(id) else { return true }  // 36-1: Delete All while her kept turn was cut
        guard relay.hasSentAnything else {
            // Keep her memory: her memory was replaced while this turn waited, so her mind dropped it without a word
            // (BrainTurnFailed.deleted inside). They are asked to say it again; it goes to neither the Mac nor Lite, and
            // the words say what happened, not "deleted" (fable-core round 15, 15-4).
            if herMind.imports != importsAtStart {
                let line = TalkResponse(text: KeepMemoryWords.turnDuringImport, avatarState: "idle", fallback: true)
                self.relay(await onPhone(line, id: id, userText: heard, original: nil), id: id, sessionId: sessionId)
                return true
            }
            if herEnding.cut {  // crash-hunt stall step 2: her bound cut her mind before a word
                switch MindCut.next(sentAnything: false, macAway: macAway, rungAvailable: !appleAnswers && lite.availability.isAvailable) {
                case .mac: return false  // the Mac takes the same turn
                case .nextRung:
                    await liteText(id: id, sessionId: sessionId, text: heard, why: liteSwitch.reason ?? .pcAsleep, lead: MindCut.leadLine)
                    return true
                case .lineAlone, .endWithPartLine:
                    await relayLite(MindCut.aloneLine, id: id, sessionId: sessionId, userText: heard, original: nil, fromMind: true)  // voiced, through onPhone
                    return true
                }
            }
            if !macAway { return false }  // the model refused or failed before a word: the Mac takes the same turn
            // The Mac is not there either: Lite's error path (never a canned refusal in her voice).
            await liteUnavailable(id: id, sessionId: sessionId, why: liteSwitch.reason ?? .pcAsleep, userText: heard, original: nil)
            return true
        }
        // Her reply went out: learn later. A card the Bridge's screen gave counts too (fable-review-core C1), and the
        // turn's verdict is read again (fable-review-app round 6): one that came after the first 2 s is never learned from.
        let lastVerdict = TurnVerdicts.stronger(turnVerdict, held(await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait)))
        await Self.recordScreenTiming(id, verdicts)  // again, for a turn that ended without the reply's care step
        guard !gone(id) else { return true }  // 36-1: no learn call, no line, nothing filed after Delete All
        await herMind.replied(herEnding.kept, verdict: shown?.showsCard == true ? shown : lastVerdict)
        guard !gone(id) else { return true }
        relay = takenBackIfFlagged(relay)  // message E: her last words may have been out when the flag landed
        if relay.careReplaced { keepInstead(id, relay.text) }
        if pcm != nil { chat.append(ChatLine(fromAmika: false, text: heard, at: Date(), mode: label, turnId: id)) }
        if let line = relay.chatLine {
            // crash-hunt stall step 2: a reply her bound cut partway ends with MindCut.partLine, inside her reply
            // (MindCut.endingWithPartLine): said, sent to the Watch and kept here with the rest of it.
            // Her question about a Forget: a private message is shown here and not read aloud (ForgetSaid.shown).
            let shownText = relay.careReplaced ? line.text : herEnding.forgot?.shown ?? line.text
            chat.append(ChatLine(fromAmika: true, text: shownText, at: Date(), mode: label, care: line.care, turnId: id,
                                 caption: lookExtra.isEmpty ? nil : LookOnPhone.lookedHere))
            if pictureTurn { noteLookReply(line.text) }
            var finished = false
            if case .finished(let done) = relay.outcome { finished = !done.fallback }
            doorMark(id, TurnDoor.kind(route.path, finished: finished, keptByHer: herEnding.kept != nil))
            // Filed in her brain as her own turn (what he heard of it, after a Stop); queued while the Mac is away.
            // The hands' line as her history keeps it (HandsHistory: titles quoted), else what was said.
            // Share to Amika (MUST 2): her reply on a turn that carried shared data may hold it; the Mac gets a line
            // without it, so its brain cannot learn the shared content.
            // A spoken Forget: the Mac gets the ids of what went, and her line with nothing named (review 67 A).
            // phone-look: her answer about a picture goes to the Mac's brain only when they asked her to remember it
            let filed = !sharedNotes.isEmpty ? ShareInbox.filedReply
                : (LookOnPhone.learnsWhole(pictureTurn: pictureTurn, words: lookWords) ? line.text : LookOnPhone.filedReply)
            brain.file(PhoneTurn(turnId: id, sessionId: sessionId, user: heard, amika: relay.careReplaced ? line.text : PhoneHands.shared.history(turnId: id) ?? filed,
                                 at: ISO8601.string(Date(), timeZone: .current), forgot: herEnding.forgot))
        }
        brain.remember(heard, sessionId: sessionId)
        // Not after a Stop: her face has left the turn already (stopAmika).
        if case .interrupted = relay.outcome {} else {
            // Only the Watch may still be saying it: this iPhone's own voice has ended by now.
            petReplied(mood: AvatarState(bridge: relay.avatarState), speakingFor: fromWatch && !speaks ? relay.spokenSeconds : 0)
        }
        phoneBrainAfterTurn()
        if fromWatch, !phoneTurnActive, streaming.queue.count > 0 { phoneTurnActive = true; Task { await phoneTurns(text: nil, pcm: nil) } }
        return true
    }

    /// crisis-late (audit hole 4): an intent's fields, uncut, read by the turn's screen with no turn made (before a
    /// question back, or when the turn's words were cut). A flag counts as a flagged turn's for her care and needs-you.
    /// The Fable re-audit, item 2: `intentScreen` within LateFlag.verdictBound (a memory Fix, the "I'm here" intent):
    /// no reading in time is `unfinished`, and the caller does nothing.
    func boundedScreen(_ text: String) async -> LateFlag.Screened {
        await LateFlag.screened { [weak self] in await self?.intentScreen(text) }
    }

    func intentScreen(_ text: String) async -> CareNotice? {
        let id = "intent-screen-" + UUID().uuidString
        let care = await turnVerdict(id, text)
        if care?.showsCard == true { PhoneNeedsYou.shared.flagged(id) }
        return care
    }

    /// The turn's one crisis verdict on his words (crisis-reach's CrisisScreenChoice on the bundled screen), made once
    /// per turn id: the hands, her brain and the card all get this one. Read with the card on, on purpose: the holds
    /// apply whatever his card switch says, as the Bridge's flags do; the switch decides only what is shown.
    /// Off the main actor (AmikaCore TurnVerdicts, tested on Linux): until the screen's warm-up has read its model, the
    /// first turn's screen reads it.
    /// `deed`: a deed waits for it (PhoneHands.waitsCleared): always the screen's own reading (the Fable audit, item 10).
    func turnVerdict(_ id: String, _ text: String, deed: Bool = false) async -> CareNotice? {
        held(await verdicts.verdict(id, text, deed: deed))  // speaks-first: the screen itself reports its readings to her care hold
    }

    /// The same verdict, waited for at most `seconds` (then the phrase backstop's; the screen's own is still kept).
    func turnVerdict(_ id: String, _ text: String, within seconds: TimeInterval) async -> CareNotice? {
        held(await verdicts.verdict(id, text, within: seconds))
    }

    /// The crisis audit's holes 3 and 10 (HandsFullScreen): turn `id`'s full screen on other words, never cut short.
    func fullScreen(_ id: String) -> HandsFullScreen.Screen {
        { [weak self] words in await self?.turnVerdict(id, words) }
    }

    /// review-62 MUST 3: past the hands' bound she has already said she couldn't finish; a flag that comes then still
    /// brings turn `id`'s card. Made before the wait, while the door holds the turn (whose turn it is).
    private func pastBound(_ id: String) -> LateFlag.PastBound? {
        guard let source = reports.source(id) else { return nil }
        return { @MainActor [weak self] care in
            guard let self, !self.wiped(id), let told = self.reports.veryLate(id, source, care) else { return }
            self.deliver(id, told)
        }
    }

    /// speaks-first: any verdict with a card holds her first words, whoever made it: the screen's (it reports itself,
    /// late or not, in `verdicts`), and the phrase backstop's when the screen ran past a reply's wait or the words
    /// were an older turn's read again. A verdict without one changes nothing here: only the full screen lifts it.
    private func held(_ care: CareNotice?) -> CareNotice? {
        if care?.showsCard == true { SpeaksFirstPhone.turnRead(.flagged, care: care) }
        return care
    }

    /// After every turn: the turns waiting for her brain go to the Mac, and the Mac is timed when it is due.
    fileprivate func phoneBrainAfterTurn() {
        Task { await SpeaksFirstPhone.writeAhead(model: self) }  // speaks-first: she is idle again (at most every 30 min)
        let macReachable = liteSwitch.mode != .lite
        Task { [weak self] in
            guard let self else { return }
            let bridge = try? self.client()
            if macReachable { await PhoneBrain.shared.upload(client: bridge) }
            await PhoneBrain.shared.probeIfDue(client: bridge, macReachable: macReachable, talking: self.streaming.isBusy)
        }
    }

    /// The Lab's "Her two minds" rows.
    var brainLabAutoNow: String {
        if PhoneHerMind.shared.ready {  // her own mind is here: the Mac only when asked for
            return PhoneBrain.shared.answerer(text: nil, herMindReady: true, liteAvailable: liteAvailability.isAvailable,
                                              macAway: liteSwitch.mode == .lite).choice.line
        }
        return BrainLab.autoNow(iPhoneAvailable: liteAvailability.isAvailable, macAway: liteSwitch.mode == .lite,
                         speed: PhoneBrain.shared.speed, now: Date().timeIntervalSince1970)
    }
}

// MARK: - A Look as her turn (docs/LOOK.md)

extension PhoneModel {
    /// The Watch's Look button: the photo goes to POST /look/stream and she answers it like a Talk, streamed sentence
    /// by sentence with her voice, relayed to the Watch as talk_reply messages with the Look's id (the Watch takes them
    /// as her turn). D-57 as for a Talk: the Watch says it unless it is on its charger (AmikaCore LookVoice). The
    /// Watch hears "looking" as soon as the photo is taken, so it waits for the Bridge (AmikaCore LookTiming), and
    /// "answered as turn" at the end. False (nothing sent): the describer's /look answers instead.
    fileprivate func lookAsHerTurn(_ ask: LookAsk) async -> Bool {
        guard settings.manualLook, !streaming.isBusy, let bridge = try? client() else { return false }
        guard let photo = try? await camera.takePhoto(camera: ask.camera) else { return false }
        cameraLog = wiring.photoTaken()
        connectivity.send(.lookReply(LookTiming.lookingNote(id: ask.id, at: Date().timeIntervalSince1970)))
        let sessionId = "look-\(ask.id)"
        let request = LookStreamRequest(photoBase64: photo.base64EncodedString(), source: ask.source, sessionId: sessionId,
                                        context: context())
        let onPhone = LookVoice.phoneSpeaks(source: ask.source, turnCharging: nil, lastReport: HourlyClipRenderer.shared.lastReport,
                                            settings: settings, now: Date(), calendar: .current)
        let (relay, _) = await streaming.run(bridge.lookStream(request), id: ask.id, sessionId: sessionId, speakHere: onPhone,
                                             spokenOnPhone: onPhone, fromWatch: true, speed: settings.voiceSpeed,
                                             crisisCard: settings.crisisCard, careCheck: careTurn(ask.id), emergency: CareReply.emergency(settings)) { chunk in
            connectivity.send(.talkReply(chunk))
        }
        guard relay.hasSentAnything else { return false }
        finishStreamedTurn(relay, spoken: false)
        lastLook = (relay.text, Date())
        connectivity.send(.lookReply(LookAnswer(id: ask.id, description: relay.text, timestamp: Date().timeIntervalSince1970,
                                                photoTaken: true, error: LookTiming.answeredAsTurnError)))
        return true
    }

    /// "Amika, look" said or typed on the Watch: the same, as the reply to that Talk turn (its id and session).
    fileprivate func lookTurnForTalk(id: String, sessionId: String, camera side: CameraSide) async -> Bool {
        guard settings.manualLook, !streaming.isBusy, let bridge = try? client() else { return false }
        guard let photo = try? await camera.takePhoto(camera: side) else { return false }
        cameraLog = wiring.photoTaken()
        let request = LookStreamRequest(photoBase64: photo.base64EncodedString(), source: .watchButton, sessionId: sessionId,
                                        context: context())
        let onPhone = PhoneTalkVoice.shared.phoneSpeaks(turnId: id, settings: settings)  // D-57, as the Talk turn it answers
        let (relay, _) = await streaming.run(bridge.lookStream(request), id: id, sessionId: sessionId, speakHere: onPhone,
                                             spokenOnPhone: onPhone, fromWatch: true, speed: settings.voiceSpeed,
                                             crisisCard: settings.crisisCard, careCheck: careTurn(id), emergency: CareReply.emergency(settings), cardUp: { self.raise(id, $0) }) { chunk in
            connectivity.send(.talkReply(chunk))
        }
        guard relay.hasSentAnything else { return false }
        finishStreamedTurn(relay, spoken: false)
        lastLook = (relay.text, Date())
        return true
    }
}

// MARK: - Her eyes on this iPhone (docs/briefs/phone-look.md)

extension PhoneModel {
    /// Who looks now: her eyes here, the paired Mac's Look, or nobody (the line under Chat's camera button).
    var lookEyes: LookEyes { PhoneLookEyes.now(lookOn: settings.manualLook, macPaired: macPaired) }

    /// A photo from the camera sheet or the Photos picker: made small off the main thread, metadata gone (pixels only),
    /// and held in the composer until Send. Nothing of it is written anywhere.
    func attachPicture(_ image: UIImage?, from source: LookAttachment.Source) async {
        lookCameraOpen = false
        guard let image else { return }
        guard let pixels = await LookPicture.decode(image) else {
            chat.append(ChatLine(fromAmika: true, text: LookTrouble.unreadable.line, at: Date(), turnId: "look-" + UUID().uuidString))
            return
        }
        lookAttachment = LookAttachment(pixels: pixels, from: source)
    }

    /// The same for a Photos item's bytes (PhotosPicker gives Data): decoded off the main thread.
    func attachPicture(_ data: Data?) async {
        guard let data else { return }
        guard let pixels = await LookPicture.decode(data) else {
            chat.append(ChatLine(fromAmika: true, text: LookTrouble.unreadable.line, at: Date(), turnId: "look-" + UUID().uuidString))
            return
        }
        lookAttachment = LookAttachment(pixels: pixels, from: .photos)
    }

    /// Send with a picture in the composer: one turn through the iPhone's door, its words (if any) screened first.
    func sendPicture() {
        guard let attachment = lookAttachment else { return }
        let words = ChatQueue.clean(streaming.input)
        guard !refusesTurns else {
            lookAttachment = nil
            return refuseDuringWipe(id: nil, sessionId: nil, typed: words)
        }
        guard !streaming.isBusy, !phoneTurnActive else { return }  // the composer keeps Send off while she is busy
        lookAttachment = nil
        streaming.input = ""
        let id = UUID().uuidString
        looks[id] = attachment.pixels
        phoneTurnActive = true
        Task {
            await phoneTurn(text: LookOnPhone.turnText(words: words), pcm: nil, id: id, source: .typed)
            looks[id] = nil  // whatever ended the turn, its picture goes with it
            await phoneTurns(text: nil, pcm: nil)  // what was queued meanwhile
        }
    }

    /// Stop while she looks: her eyes end at their next step, and the turn says nothing more.
    func stopLooking() { PhoneHerMind.shared.stopLook() }

    /// Delete All: the picture waiting, every turn's picture, and what she is reading now.
    fileprivate func dropLooks() {
        looks.removeAll()
        lookAttachment = nil
        lookReplies.removeAll()
        lookCameraOpen = false
        PhoneHerMind.shared.stopLook()
    }

    fileprivate func noteLookReply(_ text: String) {
        lookReplies.append(text)
        if lookReplies.count > 20 { lookReplies.removeFirst() }
    }

    /// A picture turn her eyes here did not take: the paired Mac's Look (the photo goes to their own Mac, re-encoded
    /// from its pixels, no metadata), else the honest line of what is missing. Their flagged words keep it from either.
    fileprivate func lookElsewhere(_ pixels: LookPixels, words: String?, id: String, sessionId: String) async {
        if let words, await turnVerdict(id, words)?.showsCard == true {
            guard !gone(id) else { return }
            // their words are crisis care's: the picture is dropped unseen and the turn answers their words
            relay(await onPhone(TalkResponse(text: LookTrouble.notNow.line, avatarState: "idle", fallback: true, error: "look"),
                                id: id, userText: words, original: nil), id: id, sessionId: sessionId)
            return
        }
        guard !gone(id) else { return }
        let eyes = lookEyes
        let line: String
        switch eyes {
        case .phone: line = LookTrouble.notNow.line  // her eyes are here, but her mind is held off now (heat, memory)
        case .cannot(let trouble): line = trouble.line
        case .mac(let because):
            if liteSwitch.mode != .lite, let bridge = try? client(),
               let jpeg = await Task.detached(operation: { LookPicture.jpeg(pixels) }).value {
                guard !gone(id) else { return }
                let request = LookStreamRequest(photoBase64: jpeg.base64EncodedString(), source: .phoneButton, sessionId: sessionId,
                                                context: context())
                let speaks = settings.voice && !settings.quietHours.contains(Date(), calendar: .current) && appSpeaks(id)
                let (relay, _) = await streaming.run(bridge.lookStream(request), id: id, sessionId: sessionId, speakHere: speaks,
                                                     spokenOnPhone: false, fromWatch: false, speed: settings.voiceSpeed,
                                                     crisisCard: settings.crisisCard, careCheck: careTurn(id), emergency: CareReply.emergency(settings),
                                                     cardUp: { self.raise(id, $0) }) { _ in }
                if relay.hasSentAnything {
                    finishStreamedTurn(relay, spoken: false)
                    if let i = chat.lastIndex(where: { $0.fromAmika && $0.turnId == id }) { chat[i].caption = LookOnPhone.lookedByMac }
                    noteLookReply(relay.text)
                    lastLook = (relay.text, Date())
                    return
                }
                line = LookTrouble.failed.line
            } else {
                line = because.line  // the Mac is away too: what is missing here
            }
        }
        relay(await onPhone(TalkResponse(text: line, avatarState: "sad", fallback: true, error: "look"), id: id,
                            userText: words, original: nil), id: id, sessionId: sessionId)
    }

    /// Her eyes on this iPhone for a picture with no turn of its own (a shared photo, the Watch's "Amika, look"):
    /// screened before a word of it is said. Nil: her eyes here cannot look now (the caller tries the Mac).
    fileprivate func lookHere(_ photo: Data) async -> (line: String, care: CareNotice?)? {
        guard case .phone = lookEyes, PhoneHerMind.shared.ready else { return nil }
        guard let pixels = await LookPicture.decode(photo) else { return (LookTrouble.unreadable.line, nil) }
        let crisisScreen = PhoneCrisisScreen.shared
        let herMind = PhoneHerMind.shared
        lookingHere = true
        let outcome = await LookOnPhone.prepare(words: nil, wordsVerdict: nil, screen: { crisisScreen.flags($0) },
                                                look: { try await herMind.look(pixels) })
        lookingHere = false
        switch outcome {
        case .answered(let description):
            let line = LookOnPhone.said(description)  // inject-guard: orders written in the picture are never read out
            noteLookReply(line)
            return (line, nil)
        case .flaggedWords(let care), .flaggedDescription(let care):
            SpeaksFirstPhone.turnRead(.flagged)
            return (LookOnPhone.flaggedLine, care)
        case .couldNotLook(let trouble): return (trouble.line, nil)
        case .stopped: return ("", nil)
        }
    }
}

/// Delete All holds a background task while it wipes (review fable-app item 14): he may leave the app as soon as he
/// confirms. iOS calls the expiration handler on the main thread; the task ends there at once, or when the wipe ends.
@MainActor
final class DeleteAllBackgroundTask {
    private var id = UIBackgroundTaskIdentifier.invalid

    init() {
        id = UIApplication.shared.beginBackgroundTask(withName: "amika.deleteAll") { @Sendable [weak self] in
            MainActor.assumeIsolated { self?.end() }
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
