// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// phone-wiring (docs/SPEC_STATUS.md 2.6, 2.10): the state behind the screens that show what the Bridge client
// already does. The rules and every text are AmikaCore's (PhoneWiring.swift there, tested); this only calls them.
import AVFoundation
import Foundation
import Observation
import UIKit
import WatchConnectivity
import AmikaCore

@MainActor
@Observable
final class PhoneWiring {
    /// UI tests (-AmikaUITestBridge): a Bridge inside the app (AmikaCore UITestBridge). nil in normal use.
    static let uiTestBridge: UITestBridge? = UITestBridge.fromLaunchArguments(ProcessInfo.processInfo.arguments)

    var chatSearch = ""
    var digestFilter = DigestSourceFilter.all
    private(set) var chatProblem: String?
    private(set) var mailSources: MailSourcesResponse?
    private(set) var actionNote: String?
    private(set) var trouble = ConnectionTrouble()
    private(set) var clockWarning: String?
    private(set) var debug: DebugInfo?
    private(set) var talk = PhoneTalk()

    @ObservationIgnored private weak var model: PhoneModel?
    @ObservationIgnored private var restoring = false
    /// Delete All: nothing is saved again until this time, and an answer asked for before the wipe is dropped.
    @ObservationIgnored private var saveNothingUntil = Date.distantPast
    @ObservationIgnored private var wipes = 0
    @ObservationIgnored private var talkRun = 0
    /// The crisis cards a relaunch must find again (AmikaCore TurnCards.Marks), as kept under TurnCards.markerKey.
    @ObservationIgnored private var cardMarks = TurnCards.Marks()
    /// Nothing a UI test shows is saved (-AmikaSeedLite's lines, the UI-test Bridge's chat and digest), so one test
    /// never changes what the next one sees. -AmikaUITestKeepCaches: the one test that checks a relaunch.
    private let persists: Bool = {
        let arguments = ProcessInfo.processInfo.arguments
        // Seeded lines are made up for one test: -AmikaSeedCrisis's saved chat replaced "Say Hi to Amika" in the
        // tests that ran after it (DynamicTypeUITests, CI run 47009983251).
        if arguments.contains("-AmikaSeedLite") || arguments.contains("-AmikaSeedCrisis") { return false }
        return !arguments.contains("-AmikaUITestBridge") || arguments.contains("-AmikaUITestKeepCaches")
    }()
    @ObservationIgnored private var cameraLog = CameraLog(now: Date())
    @ObservationIgnored private var talkCapture: PhoneWakeCapture?
    private let voice = PhoneVoice()

    // MARK: - what survives a relaunch (Chat, the digest, the camera log)

    /// Called once by PhoneModel.init: shows what was kept (spec 20.2: 50 turns / 50 items, 7 days).
    func attach(_ model: PhoneModel) {
        self.model = model
        let defaults = UserDefaults.standard
        if ProcessInfo.processInfo.arguments.contains("-AmikaUITestResetCaches") {
            for key in [ChatCache.key, DigestCache.key, CameraLog.key, TurnCards.markerKey] { defaults.removeObject(forKey: key) }
            PhonePrivateFiles.file(PrivateFiles.chat).remove()
        }
        guard persists else { return }
        let now = Date()
        restoring = true
        // His and her words: in a file out of backups (PhonePrivateFiles), moved once from UserDefaults.
        let lines = ChatCache.decode(PhonePrivateFiles.read(PrivateFiles.chat, migrating: ChatCache.key), now: now)
        if !lines.isEmpty, model.chat.isEmpty { model.setChat(lines.map {  // a line saved with its crisis card has it again (the day it is shown for)
            ChatLine(cached: $0, care: model.settings.crisisCard ? $0.careAgain(now: now) : nil)
        }) }
        if let cached = DigestCache.decode(defaults.data(forKey: DigestCache.key), now: now) { model.setDigest(cached.digest) }
        cameraLog = CameraLog.decode(defaults.data(forKey: CameraLog.key), now: now)
        model.setCameraLog(cameraLines)
        restoring = false
        // care-after M5: the app went away while a crisis card was up and her reply still coming: the card again.
        // Its mark goes once that line is on disk (`chatSaved`), so a second kill loses nothing either.
        cardMarks = TurnCards.Marks(lost: defaults.data(forKey: TurnCards.markerKey), now: now)
        if let turn = cardMarks.turn, !model.cardLost(turn) { cardMarks.saved([turn]) }  // its line has it, or cards are off
        storeCardMarks()
    }

    /// The lines with a card already written (chatChanged).
    private var cardLines = NewOnes<UUID>()

    /// PhoneModel.chat's didSet.
    func chatChanged(_ lines: [ChatLine]) {
        guard persists, !restoring, Date() >= saveNothingUntil else { return }
        // Encoded and written off main, newest Chat first (crash-hunt freeze-root cause 7); every wipe waits for it.
        let cached = lines.map(\.cached)
        let now = Date()
        let cards = Set(cached.compactMap { $0.card == true ? $0.turnId : nil })
        PhonePrivateFiles.chatWriter.submit { [weak self] in
            let written = PhonePrivateFiles.write(PrivateFiles.chat, cached.isEmpty ? nil : ChatCache.encode(cached, now: now))
            guard written, !cards.isEmpty else { return }
            Task { @MainActor in self?.chatSaved(cards: cards) }  // care-after M5: the write first, then the mark goes
        }
        // review-62 MUST 2: a line with the card is on disk before anything else can happen to the app.
        if cardLines.isNew(lines.filter { $0.care?.showsCard == true }.map(\.id)) { PhonePrivateFiles.chatWriter.flush() }
    }

    /// Chat's file is on disk with the crisis cards of these turns: only now do their marks go. Called after the write,
    /// wherever it runs, never before it (a kill between the two must not lose the card).
    private func chatSaved(cards: Set<String>) {
        cardMarks.saved(cards)
        storeCardMarks()
    }

    private func storeCardMarks() {
        guard let data = cardMarks.data else { return UserDefaults.standard.removeObject(forKey: TurnCards.markerKey) }
        UserDefaults.standard.set(data, forKey: TurnCards.markerKey)
    }

    /// PhoneModel.cards' didSet: which turns have a card up whose line is not on disk yet (ids and times, never a word).
    /// `landed`: a line on screen carries that turn's card.
    func keepCards(_ cards: TurnCards, landed: (String) -> Bool) {
        if persists, Date() >= saveNothingUntil { cardMarks.changed(cards, landed: landed) } else { cardMarks = TurnCards.Marks() }
        storeCardMarks()
    }

    /// GET /chat/history into Chat. Quiet when it fails, unless the user pulled to refresh.
    /// First-run step 8 (the Fable first-day QA): with no Mac paired there is no history to load, and a pull to
    /// refresh does nothing: it never says "Bridge offline - Check Mac is on" to a person who has no Mac.
    func loadChatHistory(userAsked: Bool = false) async {
        guard let model else { return }
        guard model.macPaired else { chatProblem = nil; return }  // no Mac: nothing to ask, nothing to say about one
        let wipesBefore = wipes
        do {
            let history = try await model.client().chatHistory(limit: ChatCache.maxLines)
            guard wipes == wipesBefore else { return }  // Delete All ran while the Bridge was answering
            let shown = model.chat
            let local = shown.map(\.cached)
            let merged = ChatCache.merged(local: local, history: history, now: Date())
            if merged != local {
                // A line already on screen keeps its identity, so the list does not jump.
                var unused = shown
                model.setChat(merged.map { line -> ChatLine in
                    if let index = unused.firstIndex(where: { $0.cached == line }) { return unused.remove(at: index) }
                    return ChatLine(cached: line)
                })
            }
            chatProblem = nil
        } catch let error as BridgeError {
            if userAsked { chatProblem = error.userMessage }
        } catch {
            if userAsked { chatProblem = BridgeError.unreachable("").userMessage }
        }
    }

    func visibleChat(_ lines: [ChatLine]) -> [ChatLine] {
        lines.filter { ChatCache.matches($0.text, query: chatSearch) }
    }

    func digestArrived(_ digest: DigestResponse) {
        guard persists, Date() >= saveNothingUntil else { return }
        UserDefaults.standard.set(try? JSONEncoder().encode(DigestCache(digest: digest, savedAt: Date())), forKey: DigestCache.key)
    }

    /// A photo was taken: the log's lines, newest first (50 at most, 7 days).
    func photoTaken() -> [String] {
        cameraLog.record(now: Date())
        if persists, Date() >= saveNothingUntil { UserDefaults.standard.set(try? JSONEncoder().encode(cameraLog), forKey: CameraLog.key) }
        return cameraLines
    }

    private var cameraLines: [String] {
        cameraLog.lines { $0.formatted(date: .abbreviated, time: .shortened) }
    }

    /// Delete All (PhoneModel.wipeThisPhone): the saved copies go with the UserDefaults domain; this is what is on screen.
    func wipe() {
        wipes += 1
        saveNothingUntil = Date().addingTimeInterval(30)  // longer than any Bridge call still in flight (10 s)
        PhonePrivateFiles.chatWriter.discardAndWait()  // a write of Chat from before the wipe never lands after it
        PhonePrivateFiles.file(PrivateFiles.chat).remove()
        cardMarks = TurnCards.Marks()
        storeCardMarks()
        cameraLog = CameraLog(now: Date())
        mailSources = nil
        debug = nil
        actionNote = nil
        chatProblem = nil
        clockWarning = nil
        trouble = ConnectionTrouble()
        chatSearch = ""
        digestFilter = .all
    }

    // MARK: - Digest: filter, problems, thread actions, replies

    func visibleDigest(_ searched: [DigestItem]) -> [DigestItem] { digestFilter.apply(searched) }

    var digestProblems: [DigestProblem] {
        DigestProblem.problems(error: model?.digestError,
                               disconnected: MailReconnect.disconnected(digest: model?.digest, sources: mailSources))
    }

    func perform(_ action: ThreadAction, on item: DigestItem) async {
        guard let model else { return }
        let stamp = ISO8601.string(Date(), timeZone: .current)
        do {
            let client = try model.client()
            let response: DigestActionResponse
            switch action {
            case .markDone:
                response = try await client.markDone(DoneRequest(threadId: item.id, source: item.source, updatedAt: stamp))
            case .snooze:
                response = try await client.snooze(SnoozeRequest(threadId: item.id, source: item.source, minutes: 60, updatedAt: stamp))
            case .muteSender:
                response = try await client.mute(MuteRequest(senderEmail: item.senderEmail, updatedAt: stamp))
            }
            actionNote = action.resultLine(response, item: item)
            if response.success { await model.refreshDigest(force: true) }
        } catch let error as BridgeError {
            actionNote = action.failureLine(error)
        } catch {
            actionNote = action.failureLine(.unreachable(""))
        }
    }

    func clearActionNote() { actionNote = nil }

    /// The user confirmed in the dialog, so `confirmed` is their own Yes (spec 20.1).
    func sendReply(_ item: DigestItem, text: String) async -> ReplyOutcome {
        if let demo = ReplyOutcome.demo(item) { return demo }  // a made-up thread: nothing to send (Demo Mode)
        guard let model else { return .of(BridgeError.unreachable("")) }
        do {
            let response = try await model.client().reply(ReplyRequest(threadId: item.id, source: item.source, text: text, confirmed: true))
            let outcome = ReplyOutcome.of(response, source: item.source)
            if outcome.sent {
                actionNote = ReplyOutcome.sentLine(to: item.senderName)
                await model.refreshDigest(force: true)
            }
            return outcome
        } catch let error as BridgeError {
            return .of(error)
        } catch {
            return .of(BridgeError.unreachable(""))
        }
    }

    // MARK: - Mail accounts

    func refreshMailSources() async {
        guard let model, let fresh = try? await model.client().mailSources() else { return }
        mailSources = fresh
    }

    /// Reconnect's "Check Again": true when `source` is no longer disconnected.
    func checkAgain(_ source: MessageSource) async -> Bool {
        await refreshMailSources()
        await model?.refreshDigest(force: true)
        return !MailReconnect.disconnected(digest: model?.digest, sources: mailSources).contains(source)
    }

    func disconnect(_ source: MessageSource) async -> String {
        guard let model else { return "" }
        do {
            let response = try await model.client().disconnectMail(source)
            await refreshMailSources()
            await model.refreshDigest(force: true)
            return MailDisconnect.done(source, response: response)
        } catch let error as BridgeError {
            return "Not disconnected: \(error.userMessage)"
        } catch {
            return "Not disconnected: \(BridgeError.unreachable("").userMessage)"
        }
    }

    // MARK: - Connection help and Debug

    /// PhoneModel.testConnection reports each result: hints, "Bridge moved?", the PC clock.
    func connectionChecked(_ health: HealthResponse?, error: BridgeError?) {
        let now = Date()
        trouble.record(error, now: now)
        if let health { clockWarning = ClockDrift.warning(serverTime: health.serverTime, now: now) }
    }

    var movedPrompt: String? { trouble.movedPrompt(saved: model.flatMap { URL(string: $0.bridgeURL) }) }

    /// The Debug screen: a fresh connection test, the Bridge's /debug and the mail accounts.
    func loadDebug() async {
        guard let model else { return }
        await model.testConnection()
        await loadCapabilities()
        await refreshMailSources()
    }

    /// GET /debug only (what the Bridge can do: Export My Data), with no connection test.
    func loadCapabilities() async {
        guard let model, let fresh = try? await model.client().debugInfo() else { return }
        debug = fresh
    }

    /// Settings > Accounts > Muted senders: undo a Mute Sender.
    func unmute(_ sender: String) async -> String {
        guard let model else { return "" }
        do {
            let stamp = ISO8601.string(Date(), timeZone: .current)
            let response = try await model.client().mute(MuteRequest(senderEmail: sender, muted: false, updatedAt: stamp))
            await refreshMailSources()
            if response.success { await model.refreshDigest(force: true) }
            return MutedSenders.unmuted(sender, response: response)
        } catch let error as BridgeError {
            return "Not unmuted: \(error.userMessage)"
        } catch {
            return "Not unmuted: \(BridgeError.unreachable("").userMessage)"
        }
    }

    func snapshot() -> DebugSnapshot {
        let info = Bundle.main.infoDictionary
        let version = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        let session = WCSession.isSupported() ? WCSession.default : nil
        let active = session?.activationState == .activated
        let link = WatchLink(supported: session != nil, activated: active, paired: active && session?.isPaired == true,
                             appInstalled: active && session?.isWatchAppInstalled == true,
                             reachable: active && session?.isReachable == true)
        return DebugSnapshot(appVersion: version, system: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)",
                             bridgeStatus: model?.bridgeStatus ?? "Not checked", openAmika: model?.openAmikaStatus ?? "-",
                             bridge: debug, mail: MailAccountRow.rows(mailSources), watch: link,
                             healthContextOn: model?.settings.healthContext ?? false, lastError: trouble.lastError,
                             lastErrorAt: trouble.lastErrorAt, lastDigestAt: model?.digest?.timestamp, clockWarning: clockWarning,
                             liteNow: model?.showsLite ?? false)
    }

    // MARK: - Feedback and Export

    func sendFeedback(said: String, shouldSay: String) async -> (sent: Bool, line: String) {
        guard let model, let request = FeedbackForm.request(said: said, shouldSay: shouldSay) else { return (false, "") }
        do {
            let response = try await model.client().sendFeedback(request)
            return (response.received, FeedbackForm.result(response))
        } catch let error as BridgeError {
            return (false, FeedbackForm.failure(error))
        } catch {
            return (false, FeedbackForm.failure(.unreachable("")))
        }
    }

    func export() async -> (file: ExportedData?, line: String?) {
        guard let model else { return (nil, nil) }
        do {
            return (try await model.client().exportData(), nil)
        } catch let error as BridgeError {
            return (nil, "Not exported - \(error.userMessage)")
        } catch {
            return (nil, "Not exported - \(BridgeError.unreachable("").userMessage)")
        }
    }

    // MARK: - Camera permission

    static var cameraPermission: CameraPermission {
        if ProcessInfo.processInfo.arguments.contains("-AmikaUITestCameraDenied") { return .denied }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .allowed
        case .notDetermined: return .notAsked
        case .restricted: return .restricted
        case .denied: return .denied
        @unknown default: return .denied
        }
    }

    // MARK: - The iPhone's Talk button (the same Bridge /audio turn as a wake on the iPhone)

    func talkTapped() {
        switch talk.tap() {
        case .startRecording:
            talkRun += 1
            let run = talkRun
            Task { await startTalk(run) }
        case .cancelRecording: talkCapture?.stop()
        case nil: break
        }
    }

    private func startTalk(_ run: Int) async {
        let allowed = await AVAudioApplication.requestRecordPermission()
        // Cancelled, or cancelled and tapped again, while the permission alert was up: only the last tap records.
        guard run == talkRun, talk.state == .listening else { return }
        guard allowed else {
            talk.micFailed(denied: true)
            return
        }
        let capture = talkCapture ?? PhoneWakeCapture()
        talkCapture = capture
        capture.onRequest = { [weak self] data in Task { @MainActor in await self?.talkRecorded(data) } }
        do {
            try capture.start(.request)
        } catch {
            capture.stop()
            talk.micFailed(denied: false)
            return
        }
        // Live hearing (ship-fix): the recorder's own 5 s and 10 s count sound, so a microphone that gives none (a
        // converter that fails, an engine a route change stopped) left "Listening" up until a tap. The clock ends
        // it as not heard, as Chat's Talk (StreamingRelay, review-62). A later tap is another run and is left alone.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(AwaitBound.recording))
            guard let self, run == self.talkRun, self.talk.state == .listening else { return }
            await self.talkRecorded(nil)
        }
    }

    /// app-pro step 2 (AmikaCore PhoneTalk): a miss's line goes after `PhoneTalk.problemStays`, or when they send.
    func talkProblemShown() { talk.problemShown() }
    func talkMovedOn() { talk.movedOn() }

    private func talkRecorded(_ data: Data?) async {
        guard talk.state == .listening else { return }  // cancelled: the audio is dropped
        talkCapture?.stop()
        model?.petTalkToken = model?.petPhone.token
        talk.recorded(heard: data != nil)
        guard var pcm = data, let model else { return }
        let reply = await model.answerWakeOnPhone(pcm: pcm)
        pcm.resetBytes(in: 0..<pcm.count)
        let silent = !model.settings.voice || model.settings.quietHours.contains(Date(), calendar: .current)
        guard let reply, !silent else {
            talk.replyArrived(spoken: false)  // her words are in Chat; quiet hours and voice off stay quiet
            return
        }
        talk.replyArrived(spoken: true)
        await voice.say(text: reply.text, audio: reply.audio, speed: model.settings.voiceSpeed)
        talk.finishedSpeaking()
    }
}

extension ChatLine {
    init(cached: CachedChatLine, care: CareNotice? = nil) {
        self.init(fromAmika: cached.fromAmika, text: cached.text, at: cached.at, mode: cached.mode, care: care, turnId: cached.turnId)
    }

    var cached: CachedChatLine {
        CachedChatLine(fromAmika: fromAmika, text: text, at: at, lite: mode == .lite, phone: mode == .phone ? true : nil,
                       turnId: turnId, card: fromAmika && care?.showsCard == true ? true : nil)
    }
}
