// Everything the Mac app knows and does, in one observable object. The rules (when to notify, who speaks the hour,
// what a press does, what Delete All removes, every user-facing sentence) live in AmikaCore/MacCompanion.swift.
import AppKit
import Observation
import AmikaCore

/// One line of the conversation as the window shows it. Held in memory only; the Bridge keeps the history.
struct MacChatLine: Identifiable, Equatable {
    let id: String
    var text: String
    var fromAmika: Bool
    var time: Date?
    /// Crisis care (D-31): the Bridge flagged this turn; the window shows the card and the medical note after it.
    var care: CareNotice?
    /// The turn it answers (care-after M5): its card is the one that was up before it.
    var turn: String?
}

@MainActor
@Observable
final class MacModel {
    // Connection
    var connection: MacConnect.State = .notPaired
    var bridgeURLText: String
    var pairing = false
    var pairingMessage: String?

    // What the Bridge says
    var shared = AmikaSettings()
    var digest: DigestResponse?
    var approvals: [Approval] = []
    var chat: [MacChatLine] = []
    var busyApprovals: Set<String> = []
    var drafts: [String: String] = [:]
    var confirming: DigestItem?
    var notice: String?

    // Talking
    var phase: MacTalkPhase = .idle
    var mouth: Double = 0
    var lastLine = ""
    var heard = ""
    var typed = ""
    var micDenied = false

    // This Mac's own switches
    var section: MacSection = .home
    var hotkeyWanted: String
    var hotkeyMessage = ""
    var hotkeyError: String?
    private(set) var onDesk: Bool
    private(set) var clickThrough: Bool
    private(set) var speakHour: Bool
    var launchAtLogin = false
    var loginItemMessage: String?
    var quietUntil: Date?
    var deleteMessage: String?
    var deleteOfferForce = false
    var deleting = false

    // Wiring to the windows (set by the app delegate)
    @ObservationIgnored var onDeskChanged: ((Bool) -> Void)?
    @ObservationIgnored var onClickThroughChanged: ((Bool) -> Void)?
    @ObservationIgnored var showMain: ((MacSection?) -> Void)?
    /// True while a window that shows her line can be seen (the desk window or the full window).
    @ObservationIgnored var anyWindowVisible: () -> Bool = { true }
    /// True while the full window can be seen: only it lists approvals and messages.
    @ObservationIgnored var fullWindowVisible: () -> Bool = { true }

    let isUITest: Bool
    /// Her art is fetched from the Bridge (UI tests: only the one that serves made-up art).
    @ObservationIgnored private let syncsArt: Bool
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let transport: HTTPTransport
    @ObservationIgnored private var client: BridgeClient?
    @ObservationIgnored private var digestETag: String?
    @ObservationIgnored private var planner = MacNoticePlanner()
    @ObservationIgnored private var failedTries = 0
    @ObservationIgnored private var waking = false
    @ObservationIgnored private var spokenHourKey: String?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private let recorder = MacRecorder()
    @ObservationIgnored private let player = MacPlayer()
    @ObservationIgnored private var holding = false
    /// The crisis cards up before her line (care-after M5), the turn being answered, and her words in it so far.
    private var cards = TurnCards()
    @ObservationIgnored private var turnNow = UUID().uuidString
    @ObservationIgnored private var lastLineOfTurn = ""
    @ObservationIgnored private var flagSeen = false
    /// Her turn being made and played (the stream read in `runTurn`): cancelling it closes the stream.
    @ObservationIgnored private var turnTask: Task<TalkResponse?, Error>?
    /// How much of her voice he heard this turn, for the Stop's played_ms (barge-in).
    @ObservationIgnored private var played = MacPlayedClock()
    @ObservationIgnored private var sessionId: String

    init(arguments: [String] = ProcessInfo.processInfo.arguments, defaults: UserDefaults = .standard) {
        let uiTest = arguments.contains("-AmikaUITest")
        isUITest = uiTest
        self.defaults = defaults
        transport = uiTest ? MacStubTransport(unpaired: arguments.contains("-AmikaUITestUnpaired"),
                                                bridgeDown: arguments.contains("-AmikaUITestBridgeDown"),
                                                careOnTalk: arguments.contains("-AmikaUITestCareOnTalk"),
                                                art: arguments.contains("-AmikaUITestArt")) : URLSessionTransport()
        syncsArt = !uiTest || arguments.contains("-AmikaUITestArt")
        ArtPackFiles.finishStopped()  // a delete or a switch of her pack that was stopped half way, before anything reads it
        // UI tests start without kept art (a pack an earlier test downloaded would change every screenshot).
        if uiTest { ArtPackFiles.deleteAll() }
        #if DEBUG
        HerLookTestPack.installIfAsked(arguments)  // -AmikaUITestLookPack only: a made-up art pack
        #endif
        bridgeURLText = defaults.string(forKey: MacDefaults.bridgeURL) ?? MacPairing.defaultBridge
        hotkeyWanted = defaults.string(forKey: MacDefaults.hotkey) ?? MacHotkey.defaultName
        onDesk = defaults.object(forKey: MacDefaults.onDesk) as? Bool ?? true
        clickThrough = defaults.bool(forKey: MacDefaults.clickThrough)
        speakHour = defaults.bool(forKey: MacDefaults.speakHour)
        if let until = defaults.object(forKey: MacDefaults.quietUntil) as? Date, until > Date() { quietUntil = until }
        let session = defaults.string(forKey: MacDefaults.sessionId) ?? "mac-" + UUID().uuidString.lowercased()
        sessionId = session
        defaults.set(session, forKey: MacDefaults.sessionId)
        if uiTest {
            // UI tests never touch the Keychain, the microphone, the hotkey or Notification Centre.
            if !arguments.contains("-AmikaUITestUnpaired") { connect(key: "ui-test-key") }
            if arguments.contains("-AmikaUITestMicDenied") { micDenied = true }
        } else {
            launchAtLogin = MacLoginItem.isOn
            if let key = MacKeychain.read() { connect(key: key) }
        }
    }

    /// Her brain on this Mac, for SOUL.md and AGENT.md in Settings (MacSoulView.swift); UI tests reach no brain.
    var soulClient: BrainSoulClient? { isUITest ? nil : BrainSoulClient(transport: transport) }
    var status: MacConnect.Status { MacConnect.status(connection) }
    var isPaired: Bool { client != nil }
    var pet: PetState {
        if phase != .idle { return phase.pet }
        if !approvals.isEmpty { return .waitingForYou }
        if case .bridgeDown = connection { return .sad }
        if shared.quietHours.contains(Date(), calendar: .current) || isQuiet { return .sleeping }
        return .idle
    }
    var isQuiet: Bool { MacQuiet.isActive(until: quietUntil, now: Date()) }
    var needsReply: [DigestItem] { digest?.items.filter { $0.urgency == .needsReply } ?? [] }
    var waiting: [DigestItem] { digest?.items.filter { $0.urgency == .waiting } ?? [] }

    // MARK: Connecting

    private func connect(key: String) {
        guard let url = MacPairing.bridgeURL(bridgeURLText) else {
            connection = .problem("The Bridge address is not one Amika can use. It should look like \(MacPairing.defaultBridge).")
            return
        }
        client = try? BridgeClient(baseURL: url, apiKey: key, transport: transport)
        connection = client == nil ? .problem("The Bridge address is not one Amika can use.") : .connecting
    }

    /// The one-time pairing flow: no typing, the key goes straight into the Keychain.
    func pair() async {
        guard !pairing else { return }
        guard let url = MacPairing.bridgeURL(bridgeURLText) else {
            pairingMessage = "The Bridge address is not one Amika can use. It should look like \(MacPairing.defaultBridge)."
            return
        }
        pairing = true
        defer { pairing = false }
        do {
            let name = Host.current().localizedName ?? "Mac"
            let result = try await MacPairing.pair(bridge: url, deviceName: name, transport: transport)
            if !isUITest, !MacKeychain.save(result.apiKey) {
                pairingMessage = "Paired, but the key could not be saved in the Keychain. Amika works until you quit; then pair again."
            } else {
                pairingMessage = MacConnect.paired
            }
            defaults.set(url.absoluteString, forKey: MacDefaults.bridgeURL)
            connect(key: result.apiKey)
            await refresh()
        } catch {
            pairingMessage = error.userMessage
            if error == .bridgeNotRunning { connection = .bridgeDown }
        }
    }

    func unpair() {
        if !isUITest { MacKeychain.delete() }
        stopListening()
        client = nil
        digest = nil
        approvals = []
        chat = []
        connection = .notPaired
        pairingMessage = nil
    }

    /// Starts the steady checks: now, then every 30 s; after a wake, quietly and quickly (see `woke`).
    func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(self?.isUITest == true ? 3600 : MacConnect.steadyInterval))
            }
        }
    }

    /// The Mac woke up: reconnect without saying anything unless the Bridge stays away, then catch up.
    func woke() async {
        guard client != nil else { return }
        failedTries = 0
        waking = true
        defer { waking = false }
        for delay in MacConnect.wakeRetryDelays {
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            await refresh()
            if case .connected = connection { return }
        }
    }

    func refresh() async {
        guard let client else {
            if connection != .bridgeDown { connection = .notPaired }
            return
        }
        do {
            let health = try await client.health()
            shared = AmikaSettings(bridge: try await client.settings().settings)
            approvals = try await client.approvals().approvals
            if case .fresh(let fresh, let etag) = try await client.digest(device: .phone, etag: digestETag) {
                digest = fresh
                digestETag = etag
            }
            if chat.isEmpty { await loadHistory() }
            failedTries = 0
            connection = .connected(openAmika: health.openamika)
            // Her art from the Bridge, off the refresh's path: a large pack must not hold up the window.
            if syncsArt { Task { await MacArtSync.shared.connected(client: client) } }
        } catch let error as BridgeError {
            failedTries += 1
            let next = MacConnect.state(for: error)
            // A Bridge that was there a moment ago gets a few quiet tries before the window says "offline".
            if next == .bridgeDown, case .connected = connection, MacConnect.staysQuiet(failedTries: failedTries, waking: waking) { return }
            connection = next
        } catch {
            connection = .problem("The Bridge sent something this app cannot read. Update Amika and the Bridge to the same version.")
        }
        await hourAndNotices()
    }

    private func loadHistory() async {
        guard let client, let history = try? await client.chatHistory(limit: 50) else { return }
        chat = history.turns.map {
            MacChatLine(id: "h\($0.id)", text: $0.text, fromAmika: $0.role == .amika, time: ISO8601.parse($0.at))
        }
    }

    // MARK: The hour and notifications

    private func hourAndNotices() async {
        let now = Date()
        let calendar = Calendar.current
        if let until = quietUntil, until <= now {
            quietUntil = nil
            defaults.removeObject(forKey: MacDefaults.quietUntil)
        }
        guard case .connected = connection else { return }
        let action = MacHourly.decide(at: now, calendar: calendar, settings: shared, mute: nil, quietUntil: quietUntil,
                                      speakOnThisMac: speakHour)
        var hourlyLine: String?
        if action.show, let key = MacHourly.hourKey(at: now, calendar: calendar) {
            let line = MacHourly.line(at: now, calendar: calendar, clock: HourClock.preferred(), settings: shared,
                                      digestSummary: digest?.summary)
            hourlyLine = line
            if key != spokenHourKey, !line.isEmpty {
                spokenHourKey = key
                lastLine = line
                if action.speak, phase == .idle { await sayHour(line, at: now) }
            }
        }
        let notices = planner.plan(MacNoticePlanner.Snapshot(now: now, calendar: calendar, windowVisible: anyWindowVisible(),
                                                             fullWindowVisible: fullWindowVisible(), quietUntil: quietUntil, settings: shared, approvals: approvals,
                                                             digest: digest, hourlyLine: hourlyLine))
        if !isUITest { await MacNotifier.shared.post(notices) }
    }

    private func sayHour(_ line: String, at date: Date) async {
        guard let client, let clip = try? await client.hourlyClip(HourlyClipRequest(text: line, hour: date, timeZone: .current)),
              MacHourly.playsClip(voice: clip.voice), let wav = clip.wav else { return }
        phase = .talking
        await player.play(wav: wav) { [weak self] level in self?.mouth = level }
        if phase == .talking { phase = .idle }
        mouth = 0
    }

    func quietUntilTomorrow() {
        let until = MacQuiet.untilTomorrow(from: Date(), calendar: .current, quietHours: shared.quietHours)
        quietUntil = until
        defaults.set(until, forKey: MacDefaults.quietUntil)
        player.stop()
    }

    func endQuiet() {
        quietUntil = nil
        defaults.removeObject(forKey: MacDefaults.quietUntil)
    }

    // MARK: Talking

    /// The hotkey or the Talk button went down. Talking over her stops her.
    func talkPressed() async {
        guard client != nil else {
            showMain?(.status)
            return
        }
        switch MacTalk.onPress(phase) {
        case .ignore: return
        case .stopHerThenListen: cutHer()
        case .startListening: break
        }
        holding = true
        var allowed = isUITest && !micDenied
        if !isUITest { allowed = await MacRecorder.permission() }
        guard allowed else {
            micDenied = true
            holding = false
            phase = .idle
            notice = MacConnect.micDenied
            showMain?(.home)
            return
        }
        micDenied = false
        // The key may have been let go while macOS was asking about the microphone.
        guard holding else { return }
        do {
            if !isUITest { try recorder.start() }
            heard = ""
            phase = .listening
        } catch {
            holding = false
            phase = .idle
            notice = "The microphone could not be started. Check the input device in System Settings > Sound, or type."
        }
    }

    /// The hotkey or the Talk button came up: send what was said.
    func talkReleased() async {
        guard holding else { return }
        holding = false
        guard phase == .listening else { return }
        let take = isUITest ? MacRecorder.Take(pcm: Data(count: 24_000), seconds: 1, peak: 0.5) : recorder.stop()
        guard let client else {
            phase = .idle
            return
        }
        guard MacTalk.worthSending(seconds: take.seconds, peak: take.peak) else {
            phase = .idle
            notice = take.seconds < MacTalk.minimumSeconds ? MacTalk.tooShort : MacTalk.heardNothing
            return
        }
        phase = .thinking
        beginTurn()
        // Streamed (intel-waits): her voice starts with her first sentence, and a slow Intel brain keeps the stream open.
        let request = AudioRequest(sessionId: sessionId, pcm: take.pcm, context: context())
        await runTurn { client.audioStream(request) }
    }

    /// Typed instead of spoken.
    func send() async {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let client else { return }
        typed = ""
        // Typing instead of speaking ends the listening: the microphone closes and what it heard is dropped.
        stopListening()
        // Typing over her (talking or still thinking) cuts her off, as the hotkey does.
        if MacTalk.canStop(phase) { cutHer() } else { player.stop() }
        beginTurn()
        append(text, fromAmika: false)
        flagged(MacCare.atOnce(text, settings: shared))  // the card first (care-after M5), and also when the turn fails (D-68)
        phase = .thinking
        let request = TalkRequest(sessionId: sessionId, text: text, context: context())
        await runTurn(his: text) { client.talkStream(request) }
    }

    // MARK: The crisis card, before her line (care-after M5, AmikaCore TurnCards)

    /// The turn's card while no line of hers has it yet: drawn after the lines, the same card the line takes over.
    var earlyCard: TurnCards.Early? { cards.shown(landed: { _ in false }) }

    /// A new turn of theirs. A card still up from the last one stays, beside a fixed line.
    private func beginTurn() {
        landCard()
        turnNow = UUID().uuidString
        lastLineOfTurn = ""
    }

    /// Something flagged this turn: the card is up now, whatever her reply is doing, and never left behind a click.
    private func flagged(_ care: CareNotice?) {
        guard let care, cards.raise(turnNow, care, at: Date()) else { return }
        AliveCareSource.refresh()
        if MacCare.opensFullWindow(care: care, settings: shared) { showMain?(.home) }
    }

    /// The turn ended without a line of hers: `words` (or a fixed line) carries the card. Nothing when none is up.
    private func landCard(_ words: String? = nil) {
        guard let care = cards.care(turnNow) else { return }
        append(words ?? MacCare.cutLine(anyWords: !lastLineOfTurn.isEmpty), fromAmika: true, care: care)
    }

    /// Leaves `.listening` without sending: the microphone closes and its samples are dropped. Every way out of
    /// listening that is not a release goes through here (typed send, unpair, Delete All), review B3.
    private func stopListening() {
        holding = false
        guard phase == .listening else { return }
        if !isUITest { _ = recorder.stop() }
        phase = .idle
    }

    /// The Stop button: her turn ends, whether she is speaking or still thinking.
    func stopTalking() {
        if MacTalk.canStop(phase) { cutHer() } else { player.stop() }
        if phase == .talking || phase == .thinking { phase = .idle }
        mouth = 0
    }

    /// He cut her off (barge-in), talking or thinking: her voice stops, the stream of her turn closes, and the Bridge
    /// is told how much of her voice he heard (POST /talk/stop played_ms), so her model stops at once and her brain
    /// keeps only what he heard. The caller says what comes next (listening, a typed line, or nothing).
    private func cutHer() {
        let playedMs = played.playedMs(current: player.position)
        player.stop()
        mouth = 0
        if phase == .thinking || phase == .talking { phase = .idle }
        landCard()
        guard let task = turnTask else { return }  // the hour, said aloud, is not a turn of hers
        turnTask = nil
        task.cancel()
        guard let client else { return }
        let session = sessionId
        Task { _ = try? await client.stopTalk(sessionId: session, playedMs: playedMs) }
    }

    /// One turn of hers: the stream read in a task of its own, so a cut can end it while she is still thinking.
    /// False when it failed (the notice says why); a turn he cut off is not a failure.
    @discardableResult
    private func runTurn(his: String = "", _ events: @escaping @MainActor () -> AsyncThrowingStream<StreamEvent, Error>) async -> Bool {
        played.reset()
        let task = Task { @MainActor [weak self] () throws -> TalkResponse? in
            guard let self else { return nil }
            return try await self.streamTurn(events(), his: his)
        }
        turnTask = task
        do {
            let reply = try await task.value
            guard !task.isCancelled else { return true }
            if turnTask == task { turnTask = nil }
            if let reply { await say(reply) } else { landCard() }
            return true
        } catch {
            if turnTask == task { turnTask = nil }
            guard !task.isCancelled else { return true }
            fail(error)
            landCard(notice ?? "Amika could not answer. Try again.")
            return false
        }
    }

    private func context() -> TalkContext {
        MacTalk.context(now: Date(), timeZone: .current, digestSummary: digest?.summary,
                        quietHours: shared.quietHours.contains(Date(), calendar: .current))
    }

    /// Her turn as it comes (MacStreamTurn): his words, then her voice sentence by sentence. Her whole line comes back
    /// for `say`; nil when he talked over her or stopped her (leaving the loop closes the stream: the Bridge's Stop).
    /// A stream that breaks before her reply ends throws, as a failed /talk did.
    /// Message E (care-after): the events are read as they come, also while a sentence plays, so a flag in the middle of
    /// her reply is seen at once: her voice stops, and words a mind wrote freely are replaced by the fixed line.
    private func streamTurn(_ events: AsyncThrowingStream<StreamEvent, Error>, his: String) async throws -> TalkResponse? {
        var turn = MacStreamTurn(his: his, emergency: CareReply.emergency(shared))
        let (feed, input) = AsyncThrowingStream<StreamEvent, Error>.makeStream()
        flagSeen = false
        let pump = Task { @MainActor [weak self] in
            do {
                for try await event in events {
                    if case .care(let care) = event, care.notice.showsCard, let self {
                        // the card now, whoever flagged it; her words go only for a phrase's flag
                        if care.notice.answersWithTheFixedLine { flaggedMidReply(care.notice) } else { flagged(shared.crisisCard ? care.notice : nil) }
                    }
                    input.yield(event)
                }
                input.finish()
            } catch {
                input.finish(throwing: error)
            }
        }
        defer { pump.cancel() }
        for try await event in feed {
            guard !Task.isCancelled else { return nil }  // he cut her off
            let step = turn.step(event)
            if let back = turn.takenBack {  // her words so far are taken back: the turn ends with the fixed line
                player.stop()
                mouth = 0
                if case .heard(let text) = step, !text.isEmpty { append(text, fromAmika: false) }
                flagged(back.care.flatMap { shared.crisisCard ? $0 : nil })
                lastLine = back.text
                lastLineOfTurn = back.text
                return back
            }
            switch step {
            case .heard(let text):
                heard = text
                if !text.isEmpty { append(text, fromAmika: false) }
                flagged(MacCare.atOnce(text, settings: shared))  // as soon as the words are heard, before her voice
            case .care(let care):
                flagged(shared.crisisCard ? care : nil)
            case .words where flagSeen, .play where flagSeen:
                break  // written before the flag, not out yet: the flag, next in the feed, decides
            case .words(let text):
                lastLine = text
                lastLineOfTurn = text
            case .play(let pcm):
                guard phase == .thinking || phase == .talking else { return nil }
                phase = .talking
                await player.play(pcm: pcm) { [weak self] level in self?.mouth = level }
                mouth = 0
                guard phase == .talking, !Task.isCancelled else { return nil }
                if flagSeen { continue }  // stopped by the flag: the fixed line comes next
                played.finished(pcmBytes: pcm.count)
            case .finish(let reply):
                return reply
            case .nothing:
                break
            }
        }
        if Task.isCancelled { return nil }
        throw BridgeError.unreachable("the stream ended before her reply did")
    }

    /// Set by the feed's reader when a flag came, before the turn has read up to it.
    private func flaggedMidReply(_ care: CareNotice) {
        flagSeen = true
        flagged(shared.crisisCard ? care : nil)
        guard !lastLineOfTurn.isEmpty, !CareReply.passes(lastLineOfTurn, emergency: CareReply.emergency(shared)) else { return }
        player.stop()
        lastLine = CareReply.line
    }

    private func say(_ reply: TalkResponse) async {
        notice = nil
        lastLine = reply.text
        let care = TurnVerdicts.stronger(cards.care(turnNow), MacCare.forReply(reply))  // a card that is up stays up
        if MacCare.needsLine(text: reply.text, care: care, settings: shared) { append(reply.text, fromAmika: true, care: care) }
        // The card is never left behind a click: from the desk window, the full window opens with it showing.
        if MacCare.opensFullWindow(care: care, settings: shared) { showMain?(.home) }
        guard let encoded = reply.audioBase64, let pcm = Data(base64Encoded: encoded), !pcm.isEmpty else {
            phase = .idle
            return
        }
        phase = .talking
        await player.play(pcm: pcm) { [weak self] level in self?.mouth = level }
        // Still her turn (not talked over): back to idle.
        if phase == .talking { phase = .idle }
        mouth = 0
    }

    private func fail(_ error: Error) {
        phase = .idle
        if let bridge = error as? BridgeError {
            connection = MacConnect.state(for: bridge)
            notice = MacConnect.status(connection).fix ?? bridge.userMessage
        } else {
            notice = "Amika could not answer. Try again."
        }
    }

    private func append(_ text: String, fromAmika: Bool, care: CareNotice? = nil) {
        chat.append(MacChatLine(id: UUID().uuidString, text: text, fromAmika: fromAmika, time: Date(), care: care, turn: turnNow))
        if fromAmika { cards.remove(turnNow) }  // her line has the card now
        // Her reply: a gesture when its words call for one (AliveCue.chatLine; BodyCue); care is read again at once.
        if fromAmika {
            AliveCareSource.refresh()
            let heard = chat.dropLast().last { !$0.fromAmika }?.text
            AliveCue.chatLine(heard: heard, reply: text, care: care != nil, at: Date())
        } else {
            AliveCue.asked(text)  // their question: her head tilts as she takes it in (MoveReason.theyAsk)
        }
        if chat.count > 200 { chat.removeFirst(chat.count - 200) }
    }

    // MARK: Messages and approvals

    /// The reply's text field starts with her suggestion; nothing is sent from here.
    func draft(for item: DigestItem) -> String { drafts[item.id] ?? item.suggestedReply ?? "" }

    /// Called only from the "Yes, send" button of the confirmation.
    func sendReply(to item: DigestItem) async {
        confirming = nil
        let text = draft(for: item).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let client else { return }
        do {
            let result = try await client.reply(ReplyRequest(threadId: item.id, source: item.source, text: text, confirmed: true))
            notice = result.success ? MacText.replySent(to: item.senderName) : MacText.replyFailed(result.error)
            if result.success {
                drafts[item.id] = nil
                digestETag = nil
                await refresh()
            }
        } catch {
            fail(error)
        }
    }

    /// Called only from an approval's own Approve or Deny button.
    func decide(_ approval: Approval, _ choice: ApprovalChoice) async {
        guard let client, !busyApprovals.contains(approval.id) else { return }
        busyApprovals.insert(approval.id)
        defer { busyApprovals.remove(approval.id) }
        do {
            let result = try await client.decide(approvalId: approval.id, choice)
            if result.ok {
                approvals.removeAll { $0.id == approval.id }
                notice = choice == .approve ? "Approved." : "Denied."
            } else {
                notice = result.error.isEmpty ? "That did not go through. Try again." : "That did not go through: \(result.error)"
            }
        } catch {
            fail(error)
        }
    }

    // MARK: This Mac's switches

    func setOnDesk(_ on: Bool) {
        onDesk = on
        defaults.set(on, forKey: MacDefaults.onDesk)
        onDeskChanged?(on)
    }

    func setClickThrough(_ on: Bool) {
        clickThrough = on
        defaults.set(on, forKey: MacDefaults.clickThrough)
        onClickThroughChanged?(on)
    }

    func setSpeakHour(_ on: Bool) {
        speakHour = on
        defaults.set(on, forKey: MacDefaults.speakHour)
    }

    func applyHotkey() {
        do {
            let key = try MacHotkey.parse(hotkeyWanted)
            hotkeyWanted = key.name
            hotkeyError = nil
            defaults.set(key.name, forKey: MacDefaults.hotkey)
        } catch {
            hotkeyError = error.userMessage
            return
        }
        registerHotkey()
    }

    func registerHotkey() {
        guard !isUITest else {
            hotkeyMessage = MacHotkey.Chosen(active: try? MacHotkey.parse(hotkeyWanted), wantedButUnavailable: nil).message
            return
        }
        hotkeyMessage = MacHotkeyCenter.shared.register(wanted: hotkeyWanted).message
    }

    func setLaunchAtLogin(_ on: Bool) {
        defaults.set(true, forKey: MacDefaults.launchAtLoginAsked)
        loginItemMessage = isUITest ? nil : MacLoginItem.set(on)
        launchAtLogin = isUITest ? on : MacLoginItem.isOn
    }

    // MARK: Delete All

    /// Spec 20.2: asks the Bridge to delete everything (and its backups), then wipes what this Mac keeps. The Mac is
    /// wiped also when the Bridge cannot be reached, and says so.
    func deleteAll(force: Bool = false) async {
        guard !deleting else { return }
        deleting = true
        defer { deleting = false }
        var line = client == nil ? MacDeleteAll.notPairedLine : MacDeleteAll.bridgeUnreachableLine
        var offerForce = false
        if let client, let response = try? await client.deleteAllData(force: force) {
            let outcome = DeleteAll.outcome(of: response)
            line = response.deleted ? MacDeleteAll.doneLine : outcome.line
            offerForce = outcome.offerForce
        }
        wipeLocal()
        deleteMessage = line
        deleteOfferForce = offerForce
    }

    private func wipeLocal() {
        stopListening()
        player.stop()
        turnTask?.cancel()
        turnTask = nil
        MacArtSync.shared.deleteAll()
        chat = []
        cards.wipe()
        digest = nil
        digestETag = nil
        approvals = []
        drafts = [:]
        lastLine = ""
        heard = ""
        typed = ""
        notice = nil
        quietUntil = nil
        spokenHourKey = nil
        planner.forget()
        for key in MacDeleteAll.keysToRemove(from: defaults.dictionaryRepresentation().keys) { defaults.removeObject(forKey: key) }
        // A new conversation: the old session id named the deleted one.
        sessionId = "mac-" + UUID().uuidString.lowercased()
        defaults.set(sessionId, forKey: MacDefaults.sessionId)
        if !isUITest { MacNotifier.shared.wipe() }
    }
}
