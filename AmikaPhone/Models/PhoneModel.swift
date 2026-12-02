// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import Observation
import UIKit
import AmikaCore

struct ChatLine: Identifiable, Equatable {
    let id = UUID()
    let fromAmika: Bool
    let text: String
    let at: Date
}

/// The iPhone app: relay Watch <-> Bridge (spec 4.2), own the camera, settings and Keychain.
@MainActor
@Observable
final class PhoneModel {
    var bridgeURL = UserDefaults.standard.string(forKey: "amika.bridgeURL") ?? "http://192.168.1.10:8000"
    var apiKey = KeychainManager.read() ?? ""
    var settings: AmikaSettings = PhoneModel.loadSettings()
    private(set) var bridgeStatus = "Not checked"
    private(set) var openAmikaStatus = "-"
    private(set) var urlWarning: String?
    private(set) var digest: DigestResponse?
    private(set) var digestError: String?
    private(set) var chat: [ChatLine] = []
    private(set) var lastLook: (text: String, at: Date)?
    private(set) var cameraLog: [String] = []
    private(set) var watchReachable = false
    var digestSearch = ""

    private let connectivity: PhoneConnectivityManager
    private let camera = CameraManager()
    private var assemblers: [String: (assembler: ChunkAssembler, sessionId: String)] = [:]
    private var digestETag: String?
    private var ticker: Timer?
    private var healthTicker: Timer?

    init(connectivity: PhoneConnectivityManager = .shared) {
        self.connectivity = connectivity
        connectivity.onMessage = { [weak self] in self?.handle($0) }
        connectivity.onWatchReachability = { [weak self] in self?.watchReachable = $0 }
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkAssemblers() }
        }
        // Spec 17.3: poll the Bridge's health every 5 minutes and tell the Watch (spec 16.10 rows).
        healthTicker = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.testConnection() }
        }
    }

    // MARK: - Bridge

    func client() throws -> BridgeClient {
        guard let url = URL(string: bridgeURL) else { throw BridgeError.insecureURL("Bridge URL must look like http://192.168.1.10:8000") }
        if case .lanHTTP(let warning) = BridgeURLPolicy.check(url) { urlWarning = warning } else { urlWarning = nil }
        return try BridgeClient(baseURL: url, apiKey: apiKey, transport: URLSessionTransport())
    }

    func saveConnection() {
        UserDefaults.standard.set(bridgeURL, forKey: "amika.bridgeURL")
        _ = KeychainManager.save(apiKey)
        pushSettings()
    }

    func testConnection() async {
        var bridgeUp = false
        var brainUp = false
        do {
            let health = try await client().health()
            bridgeStatus = "Connected (Bridge \(health.version))"
            openAmikaStatus = health.openamika
            bridgeUp = true
            brainUp = health.openamika != "down"
        } catch let error as BridgeError {
            bridgeStatus = error.userMessage
        } catch {
            bridgeStatus = "Bridge offline - Check PC is on"
        }
        pushSettings()
        connectivity.sendOrQueue(.bridgeStatus(BridgeStatus(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970,
                                                            bridgeConnected: bridgeUp, openAmikaConnected: brainUp)))
        await flushIdeas()  // Quick Ideas that waited for the Bridge
    }

    func refreshDigest(force: Bool = false) async {
        do {
            switch try await client().digest(device: .phone, etag: digestETag, forceRefresh: force) {
            case .fresh(let fresh, let etag):
                digest = fresh
                digestETag = etag
                digestError = nil
                connectivity.pushDigest(DigestPush(id: UUID().uuidString, digest: fresh, timestamp: Date().timeIntervalSince1970))
            case .notModified:
                break
            }
        } catch let error as BridgeError {
            digestError = error.userMessage
        } catch {
            digestError = "Couldn't load messages"
        }
    }

    var searchedDigest: [DigestItem] { DigestText.search(digest?.items ?? [], query: digestSearch) }

    func sendReply(_ item: DigestItem, text: String) async -> String {
        do {
            let result = try await client().reply(ReplyRequest(threadId: item.id, source: item.source, text: text, confirmed: true))
            if result.success { await refreshDigest(force: true) }
            return result.success ? "Sent" : "Not sent: \(result.error)"
        } catch let error as BridgeError {
            return error.userMessage
        } catch {
            return "Not sent"
        }
    }

    // MARK: - Settings (Phone is the source of truth, spec 4.2)

    func pushSettings() {
        if let data = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(data, forKey: "amika.settings") }
        connectivity.pushSettings(SettingsSync(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970, settings: settings,
                                               bridgeURL: bridgeURL, bridgeConnected: bridgeStatus.hasPrefix("Connected")))
    }

    private static func loadSettings() -> AmikaSettings {
        guard let data = UserDefaults.standard.data(forKey: "amika.settings"),
              let settings = try? JSONDecoder().decode(AmikaSettings.self, from: data) else { return AmikaSettings() }
        return settings
    }

    // MARK: - Look (spec 4.7)

    func lookNow(camera side: CameraSide = .back, source: LookSource = .phoneButton) async -> LookAnswer {
        let id = UUID().uuidString
        let stamp = Date().timeIntervalSince1970
        guard settings.manualLook else {
            return LookAnswer(id: id, description: "Look is off in Settings", timestamp: stamp, photoTaken: false, error: "look_off")
        }
        do {
            let photo = try await camera.takePhoto(camera: side)
            cameraLog.insert("Photo taken at \(Date().formatted(date: .omitted, time: .shortened)), deleted after analysis", at: 0)
            let response = try await client().look(LookRequest(photoBase64: photo.base64EncodedString(), source: source))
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

    // MARK: - Watch relay (spec 22.3)

    private func handle(_ message: WCMessage) {
        switch message {
        case .talkRequest(let chunk):
            var entry = assemblers[chunk.id] ?? (ChunkAssembler(startedAt: Date().timeIntervalSince1970), chunk.sessionId)
            entry.assembler.add(index: chunk.chunkIndex, data: chunk.audioData, isFinal: chunk.isFinal, total: chunk.totalChunks,
                                at: Date().timeIntervalSince1970)
            assemblers[chunk.id] = entry
            checkAssemblers()
        case .textRequest(let request):
            chat.append(ChatLine(fromAmika: false, text: request.text, at: Date()))
            Task {
                // v1.5: "Amika, look" / "What do you see?" / "Look at me" typed on the Watch is a Look, not a Talk.
                if case .look(let side) = TurnRoute.route(request.text) {
                    await answerWithLook(id: request.id, sessionId: request.sessionId, camera: side)
                } else {
                    await answerText(id: request.id, sessionId: request.sessionId, text: request.text)
                }
            }
        case .talkInterrupted(let id, _):
            assemblers[id] = nil
        case .digestRequest:
            Task { await refreshDigest() }
        case .replyRequest(let ask):
            Task {
                let item = DigestItem(id: ask.threadId, senderName: "", senderEmail: "", subject: "", snippet: "", urgency: .needsReply,
                                      urgencyReason: "", receivedAt: "", source: ask.source)
                let result = ask.confirmed ? await sendReply(item, text: ask.text) : "confirmation_required"
                connectivity.sendOrQueue(.replyResult(ReplyResult(id: ask.id, timestamp: Date().timeIntervalSince1970, threadId: ask.threadId,
                                                                  success: result == "Sent", error: result == "Sent" ? "" : result)))
            }
        case .lookRequest(let ask):
            Task {
                // Spec 2.3: the camera only works while this app is in front. Locked or in the background: ask the user (M2b).
                guard UIApplication.shared.applicationState == .active else {
                    connectivity.send(.lookReply(LookAnswer(id: ask.id, description: "Tap notification on phone to let Amika look",
                                                            timestamp: Date().timeIntervalSince1970, photoTaken: false, error: "phone_locked")))
                    return
                }
                var answer = await lookNow(camera: ask.camera, source: ask.source)
                answer.id = ask.id
                connectivity.send(.lookReply(answer))
            }
        case .sendToPhone(let handoff):
            // v1.5 #35: an answer sent from the Watch lands in Chat, on the clipboard and as a notification.
            // relay() already put her answer in Chat; add it only if it isn't the latest line (e.g. it was cut).
            if chat.last(where: { $0.fromAmika })?.text != handoff.text {
                chat.append(ChatLine(fromAmika: true, text: handoff.text, at: Date()))
            }
            Task { await PhoneHandoffNotifier.deliver(handoff) }
        case .quickIdea(let idea):
            // v1.5 #17: saved here first (then the Watch may forget it), then sent to the Bridge.
            ideaRelay.receive(idea)
            connectivity.sendOrQueue(.quickIdeaAck(id: idea.id, timestamp: Date().timeIntervalSince1970))
            Task { await flushIdeas() }
        default:
            break
        }
    }

    private func checkAssemblers() {
        let now = Date().timeIntervalSince1970
        for (id, entry) in assemblers {
            var assembler = entry.assembler
            let next = assembler.next(at: now)
            assemblers[id]?.assembler = assembler
            switch next {
            case .wait:
                break
            case .requestRetransmit(let indices):
                for index in indices { connectivity.send(.chunkMissing(id: id, missingIndex: index, timestamp: now)) }
            case .complete(let pcm), .proceedWithGaps(let pcm, _):
                assemblers[id] = nil
                Task { await answerAudio(id: id, sessionId: entry.sessionId, pcm: pcm) }
            case .timedOut:
                assemblers[id] = nil
                connectivity.send(.talkTimeout(id: id, timestamp: now))
            }
        }
    }

    private func context() -> TalkContext {
        let iso = ISO8601.string(Date(), timeZone: .current)
        return TalkContext(time: iso, timezone: TimeZone.current.identifier, device: "watch",
                           lastLookDescription: lastLook?.text, digestSummary: digest?.summary,
                           quietHours: settings.quietHours.contains(Date(), calendar: .current))
    }

    private func answerAudio(id: String, sessionId: String, pcm: Data) async {
        do {
            let response = try await client().audio(AudioRequest(sessionId: sessionId, pcm: pcm, context: context()))
            if !response.transcript.isEmpty { chat.append(ChatLine(fromAmika: false, text: response.transcript, at: Date())) }
            // v1.5: a spoken Look request becomes a Look. The Bridge transcribes and answers in one call, so its Talk
            // answer is dropped here (one wasted model call per spoken Look; the Bridge's /audio is not this piece's).
            if case .look(let side) = TurnRoute.route(response.transcript) {
                await answerWithLook(id: id, sessionId: sessionId, camera: side)
                return
            }
            relay(response.reply, id: id, sessionId: sessionId)
        } catch let error as BridgeError {
            relay(TalkResponse(text: error.userMessage, avatarState: "sad", fallback: true, error: "bridge"), id: id, sessionId: sessionId)
        } catch {
            relay(TalkResponse(text: "Bridge offline - Check PC is on", avatarState: "sad", fallback: true, error: "bridge"), id: id, sessionId: sessionId)
        }
    }

    private func answerText(id: String, sessionId: String, text: String) async {
        do {
            relay(try await client().talk(TalkRequest(sessionId: sessionId, text: text, context: context())), id: id, sessionId: sessionId)
        } catch {
            relay(TalkResponse(text: "Bridge offline - Check PC is on", avatarState: "sad", fallback: true, error: "bridge"), id: id, sessionId: sessionId)
        }
    }

    /// Her reply to the Watch as talk_reply messages: the text with the first audio chunk, then the rest (spec 22.2, 22.3).
    private func relay(_ reply: TalkResponse, id: String, sessionId: String) {
        chat.append(ChatLine(fromAmika: true, text: reply.text, at: Date()))
        let chunks = AudioChunker.split(reply.audio ?? Data())
        let total = chunks.count
        let now = Date().timeIntervalSince1970
        if chunks.isEmpty {
            connectivity.send(.talkReply(TalkReplyChunk(id: id, sessionId: sessionId, textChunk: reply.text, textIsFinal: true, audioChunk: nil,
                                                        audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true,
                                                        avatarState: reply.avatarState, fallback: reply.fallback, error: reply.error, timestamp: now)))
            return
        }
        for (index, chunk) in chunks.enumerated() {
            connectivity.send(.talkReply(TalkReplyChunk(id: id, sessionId: sessionId, textChunk: index == 0 ? reply.text : "",
                                                        textIsFinal: index == 0, audioChunk: chunk, audioChunkIndex: index,
                                                        audioTotalChunks: total, audioIsFinal: index == total - 1,
                                                        avatarState: reply.avatarState, fallback: reply.fallback, error: reply.error,
                                                        timestamp: now)))
        }
    }

    // MARK: - v1.5 Look by voice (AmikaCore TurnRoute)

    /// Her Look answer goes back as the Talk turn's reply, so the Watch shows and speaks it like any answer.
    private func answerWithLook(id: String, sessionId: String, camera side: CameraSide) async {
        // Spec 2.3: the camera only works while this app is in front.
        guard UIApplication.shared.applicationState == .active else {
            relay(TalkResponse(text: "Tap notification on phone to let Amika look", avatarState: "sad", fallback: true, error: "phone_locked"),
                  id: id, sessionId: sessionId)
            return
        }
        let answer = await lookNow(camera: side, source: .watchButton)
        relay(TalkResponse(text: answer.description, avatarState: answer.error.isEmpty ? "talking" : "sad",
                           fallback: !answer.error.isEmpty, error: answer.error), id: id, sessionId: sessionId)
    }

    // MARK: - v1.5 Quick Idea relay (#17)

    let ideaRelay = IdeaRelay()

    func flushIdeas() async {
        guard !ideaRelay.outbox.isEmpty, let bridge = try? client() else { return }
        await ideaRelay.flush(using: bridge)
    }
}
