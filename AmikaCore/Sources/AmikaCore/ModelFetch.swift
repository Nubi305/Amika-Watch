// The iPhone's model files without a Mac (docs/briefs/phone-ship.md, docs/PHONE_FIRST.md B11): one manifest
// (PhoneModels/phone_models.json, written by .github/scripts/phone_models.py from the Bridge's pins), the ask before
// her mind's download (its size and licence; Wi-Fi only unless he allows cellular: App Review 4.2.3(ii)), and the
// download itself: resumable, SHA-256 checked before use, excluded from backup, readable while the phone is locked
// after its first unlock. The URLSession side is the app's (AmikaPhone/Services/ModelDownloads.swift); everything that
// decides is here, tested on Linux with a fake server. On his iPhone: not measured.
import Foundation

// MARK: - the manifest

public struct PhoneModelManifest: Codable, Sendable, Equatable {
    public var schema: Int
    /// Public hosts that may serve model weights (Hugging Face only: a deliberate exception to models.invalid).
    public var allowedHosts: [String]
    public var ipaLimitBytes: Int
    public var models: [PhoneModelEntry]

    enum CodingKeys: String, CodingKey {
        case schema, models
        case allowedHosts = "allowed_hosts"
        case ipaLimitBytes = "ipa_limit_bytes"
    }

    public init(schema: Int = 1, allowedHosts: [String], ipaLimitBytes: Int = 200_000_000, models: [PhoneModelEntry]) {
        self.schema = schema
        self.allowedHosts = allowedHosts
        self.ipaLimitBytes = ipaLimitBytes
        self.models = models
    }

    public func model(_ id: String) -> PhoneModelEntry? { models.first { $0.id == id } }

    /// The files her checkup reads for a role (review-63 MUST 3): for her mind, only the chosen mind's file (an
    /// id not in this manifest, as a release probe's placed mind, reads her current one), never both minds as one
    /// set, which read "checksum bad" for anyone without both; every file of any other role.
    public func checkupFiles(role: String, chosenMindID: String?) -> [PhoneModelFile] {
        var entries = models.filter { $0.role == role }
        if role == "mind" {
            let id = entries.contains { $0.id == chosenMindID } ? chosenMindID : "mind"
            entries = entries.filter { $0.id == id }
        }
        return entries.flatMap(\.files).filter { $0.size > 0 }
    }

    /// Her mind: nil until phone-bakeoff fills in its file (pending).
    public var mind: PhoneModelEntry? { model(PhoneModelEntry.mindID).flatMap { $0.isReady ? $0 : nil } }

    /// Her eyes (phone-look): Gemma 3's vision projector, downloaded with her mind, never bundled; nil when the
    /// manifest has none or it is not filled in.
    public var eyes: PhoneModelEntry? {
        model(PhoneModelEntry.eyesID).flatMap { $0.isReady && $0.delivery == .downloaded ? $0 : nil }
    }

    /// Her mind as the person chose it in Settings (mind-up): the new one when it is in this manifest and filled in,
    /// else her current one, so a choice never leaves her without a mind a build can fetch.
    public func mind(for choice: HerMindChoice) -> PhoneModelEntry? {
        if choice == .new, let new = model(PhoneModelEntry.mindNewID), new.isReady, new.role == "mind" { return new }
        return mind
    }

    /// Only a filled, safe file on an allowed host over https is ever fetched.
    public func isFetchable(_ file: PhoneModelFile) -> Bool {
        guard let url = URL(string: file.url), url.scheme == "https", let host = url.host,
              allowedHosts.contains(host) else { return false }
        return file.size > 0 && Self.isHex64(file.sha256) && LiteModelPlan.isSafe(file.local)
    }

    /// Where a pinned URL may lead (the lead's rule, 2026-12-05): Hugging Face answers a resolve URL with a 302 to its
    /// CDN (us.aws.cdn.hf.co, checked with curl -sI -L on the pinned URLs), so the bytes may come only from https on
    /// hf.co or huggingface.co or a host under them. The first URL must be on an allowed host (`isFetchable`).
    public static func allowsRedirect(to url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return false }
        return ["hf.co", "huggingface.co"].contains { host == $0 || host.hasSuffix("." + $0) }
    }

    /// The crisis screen's file (bundled; built in CI from crisis-reach's pinned inputs), when the manifest has it.
    public var crisisScreen: PhoneModelFile? {
        models.first { $0.role == "screen" && $0.delivery == .bundled && $0.isReady }?.files.first
    }

    /// The meaning factors (bundled; built in CI from the crisis screen's adapter, docs/MEANING.md), when the manifest
    /// has them. With the crisis screen's file they make the meaning encoder.
    public var meaningFactors: PhoneModelFile? {
        models.first { $0.role == "meaning" && $0.delivery == .bundled && $0.isReady }?.files.first
    }

    /// The bundled files (voice, VAD, the crisis screen).
    public var bundledFiles: [PhoneModelFile] {
        models.filter { $0.delivery == .bundled && $0.isReady }.flatMap(\.files)
    }

    static func isHex64(_ text: String) -> Bool {
        text.count == 64 && text.allSatisfy { ("0"..."9").contains($0) || ("a"..."f").contains($0) }
    }
}

public struct PhoneModelEntry: Codable, Sendable, Equatable {
    public static let mindID = "mind"
    public static let eyesID = "eyes"
    /// The new mind offered beside her current one (mind-up, docs/MIND_UP.md); the person chooses (HerMindChoice).
    public static let mindNewID = "mind_new"

    public enum Delivery: String, Codable, Sendable { case bundled, downloaded }

    public var id: String
    public var name: String
    public var role: String
    public var version: String
    public var licence: String
    public var licenceURL: String
    public var delivery: Delivery
    public var pending: Bool?
    public var files: [PhoneModelFile]

    enum CodingKeys: String, CodingKey {
        case id, name, role, version, licence, delivery, pending, files
        case licenceURL = "licence_url"
    }

    public init(id: String, name: String, role: String, version: String, licence: String, licenceURL: String,
                delivery: Delivery, pending: Bool? = nil, files: [PhoneModelFile]) {
        self.id = id
        self.name = name
        self.role = role
        self.version = version
        self.licence = licence
        self.licenceURL = licenceURL
        self.delivery = delivery
        self.pending = pending
        self.files = files
    }

    /// Filled in (not pending) and with files.
    public var isReady: Bool { pending != true && !files.isEmpty && !licence.isEmpty }
    public var bytes: Int { files.reduce(0) { $0 + $1.size } }
}

public struct PhoneModelFile: Codable, Sendable, Equatable {
    /// Where the file goes, relative to the models folder (the layout FluidAudio looks in for the voice).
    public var local: String
    /// Empty for a file built in CI (`builtBy`): the app never downloads one.
    public var url: String
    public var sha256: String
    public var size: Int
    /// The repo tool that builds it (the crisis screen: tools/export_crisis_screen.py), or nil for a pinned download.
    public var builtBy: String?

    enum CodingKeys: String, CodingKey {
        case local, url, sha256, size
        case builtBy = "built_by"
    }

    public init(local: String, url: String, sha256: String, size: Int, builtBy: String? = nil) {
        self.local = local
        self.url = url
        self.sha256 = sha256
        self.size = size
        self.builtBy = builtBy
    }
}

// MARK: - which mind: the one she has, or the new one

/// Settings > Her mind (mind-up): her current mind, or the new one the eval found smarter and slower. The default is
/// the current one until the lead and a reviewer say otherwise. Each mind has its own file on the iPhone: choosing one
/// does not delete the other's, and choosing back uses it again without a download.
public enum HerMindChoice: String, Codable, Sendable, CaseIterable {
    case current
    case new

    public static let key = "amika.mind.choice"
    public static let defaultChoice: HerMindChoice = .current

    /// The stored choice, or the default when none is stored or it is not one of these.
    public static func stored(_ defaults: UserDefaults) -> HerMindChoice {
        defaults.string(forKey: key).flatMap(HerMindChoice.init(rawValue:)) ?? defaultChoice
    }

    public func store(_ defaults: UserDefaults) { defaults.set(rawValue, forKey: Self.key) }

    /// Delete All (mind-up, the review's pin): the choice and the guard's note go with everything else, so a fresh
    /// start is on her current mind, the default, and never asks to fetch the 12B again on its own.
    public static func forget(_ defaults: UserDefaults) {
        defaults.removeObject(forKey: key)
        MindLoadGuard.storeNote(nil, defaults)
    }

    /// The choices Settings offers with this manifest: both when the new mind is in it and filled in, else none
    /// (no picker is shown).
    public static func offered(by manifest: PhoneModelManifest?) -> [HerMindChoice] {
        guard let manifest, manifest.mind != nil, manifest.mind(for: .new)?.id == PhoneModelEntry.mindNewID else { return [] }
        return allCases
    }
}

// MARK: - her voice: bundled, or downloaded from the pinned host

/// Where each part of Lite Amika's voice comes from, asked one role at a time (ipa-room): the VAD ("vad") is in the
/// .ipa (PhoneModels/voice, fetched and SHA-256 checked at build time by phone_models.py, then code-signed with the
/// app); her Kokoro voice ("voice") is not (it took the .ipa over 200 MB) and downloads from the pinned Hugging Face
/// URLs, with her mind or on its own (VoiceDownloadPlan), or from the Bridge when one is paired. A build that still
/// carries every file of a role uses them from the bundle.
public enum LiteVoiceSource: Equatable, Sendable {
    /// Every file of the asked roles is in the app bundle, at its pinned size: no download, no Bridge.
    case bundle
    /// Some are not: download the ones not yet checked (`missing`) into Application Support.
    case download(missing: [PhoneModelFile])

    /// `roles`: the manifest roles asked for ("voice", "vad"). Files built in CI (the crisis screen) never count.
    /// `bundledSizes`: local path -> size of each file found in the bundle's PhoneModels/voice folder.
    /// `verified`: local path -> SHA-256 recorded when a downloaded file was checked (LiteModelPlan's record).
    public static func choose(manifest: PhoneModelManifest, roles: Set<String> = ["voice", "vad"],
                              bundledSizes: [String: Int], verified: [String: String]) -> LiteVoiceSource {
        let wanted = manifest.files(roles: roles)
        if !wanted.isEmpty, wanted.allSatisfy({ bundledSizes[$0.local] == $0.size }) { return .bundle }
        return .download(missing: wanted.filter { verified[$0.local] != $0.sha256 })
    }
}

extension PhoneModelManifest {
    /// Every downloadable (not built) file of the ready models with one of these roles, whatever their delivery.
    public func files(roles: Set<String>) -> [PhoneModelFile] {
        models.filter { roles.contains($0.role) && $0.isReady }.flatMap(\.files).filter { $0.builtBy == nil }
    }
}

/// Her Kokoro voice's download (ipa-room, the lead's ruling): not in the .ipa. It comes with her mind (one download,
/// one progress line, the sizes of both on screen before it starts), or on its own (about 95 MB) when the Mac is her
/// brain and her mind is not on this iPhone. Until every file is here and checked she replies in text: nothing claims
/// to speak. The crisis screen, the meaning factors and the VAD are bundled and never part of this plan, so the
/// crisis card, its helplines and the check-in never wait on it (R-022).
public struct VoiceDownloadPlan: Equatable, Sendable {
    /// Voice files still to fetch: not in the bundle and not yet checked on disk.
    public var missing: [PhoneModelFile]
    public var bytes: Int { missing.reduce(0) { $0 + $1.size } }
    /// Her voice is here: from the bundle (a build that still carries it) or downloaded and checked.
    public var isComplete: Bool { missing.isEmpty }

    public init(missing: [PhoneModelFile]) { self.missing = missing }

    /// What her voice still needs, from the app's manifest, what the bundle holds and what was checked on disk.
    public static func voice(manifest: PhoneModelManifest, bundledSizes: [String: Int],
                             verified: [String: String]) -> VoiceDownloadPlan {
        switch LiteVoiceSource.choose(manifest: manifest, roles: ["voice"], bundledSizes: bundledSizes, verified: verified) {
        case .bundle: return VoiceDownloadPlan(missing: [])
        case .download(let missing): return VoiceDownloadPlan(missing: missing)
        }
    }

    /// The bytes asked for with her mind: her mind's file and the voice files still missing, together.
    public func withMind(mindBytes: Int) -> Int { mindBytes + bytes }

    /// One progress line for both: her voice first (small: it is quickly here, and she can speak once her mind lands),
    /// then her mind. `voiceDone`: bytes of her voice fetched so far (all of `voiceBytes` once it is here);
    /// `mindDone`: bytes of her mind's file. Never more than the total.
    public static func done(voiceDone: Int, voiceBytes: Int, mindDone: Int?, mindBytes: Int) -> Int {
        min(min(max(voiceDone, 0), voiceBytes) + min(max(mindDone ?? 0, 0), mindBytes), voiceBytes + mindBytes)
    }
}

/// How a reply on this iPhone goes out: in her Kokoro voice only when it is here and not stopped after a crash;
/// otherwise as text (the Watch may read it in the device's own voice, labelled "system voice", never hers).
public enum ReplyAudio: Equatable, Sendable {
    case kokoro
    case text

    public static func decide(voice: VoiceDownloadPlan, guardDisabled: Bool) -> ReplyAudio {
        voice.isComplete && !guardDisabled ? .kokoro : .text
    }
}

/// Where her voice's own download stands (Settings > Lite Amika, and the line under her mind's download).
public enum VoiceDownloadState: Equatable, Sendable {
    case notDownloaded(bytes: Int)
    case downloading(done: Int, total: Int)
    case paused(done: Int, total: Int)
    case failed(VoiceDownloadFailure, done: Int, total: Int)
    case ready
    /// Every file came with the app (a build that still bundles it).
    case inTheApp
}

public enum VoiceDownloadFailure: Equatable, Sendable {
    /// No network, or the connection ended.
    case network
    /// A file did not match its pinned SHA-256: nothing of it was kept.
    case checksum
    /// A file could not be written (a full disk).
    case disk
}

/// Her voice's words on screen. Plain: what it is, its size, what she does until it is here.
public enum VoiceDownloadText {
    public static func status(_ state: VoiceDownloadState) -> String {
        switch state {
        case .inTheApp: return "In the app"
        case .ready: return "On this iPhone"
        case .notDownloaded(let bytes):
            return "Not on this iPhone (\(MindDownloadText.megabytes(bytes))). She replies in text until it is."
        case .downloading(let done, let total):
            return "Downloading her voice: \(percent(done, total))% of \(MindDownloadText.megabytes(total))"
        case .paused(let done, let total):
            return "Paused at \(percent(done, total))% of \(MindDownloadText.megabytes(total)). She replies in text until it is here."
        case .failed(let reason, _, _):
            return "Her voice's download stopped: \(words(reason)) She replies in text until it is here."
        }
    }

    /// Settings > Lite Amika's button when the voice is not here: on its own, for when the Mac is her brain.
    public static func downloadAlone(bytes: Int) -> String { "Download her voice (\(MindDownloadText.megabytes(bytes)))" }

    /// Under the button: why it is there.
    public static let aloneNote = "Her voice downloads with her mind. With your Mac as her brain and no mind on this iPhone, download it here on its own."

    public static func words(_ reason: VoiceDownloadFailure) -> String {
        switch reason {
        case .network: return "the connection ended. Try again."
        case .checksum: return "a file did not match its checksum and was not kept. Try again later."
        case .disk: return "this iPhone is out of space. Free some, then try again."
        }
    }

    static func percent(_ done: Int, _ total: Int) -> Int {
        total > 0 ? min(100, Int((Double(done) / Double(total) * 100).rounded(.down))) : 0
    }
}

/// What LiteVoice knows of the voice files it downloaded (a build without the bundled ones): which files were checked
/// (local path -> SHA-256) and which files each group has. Kept in a file next to them (`fileName` in the models
/// folder), not in UserDefaults, so kept files stay usable through Delete All, as her mind's sidecar record does; when
/// the files are removed, the folder goes with its record.
public struct LiteVoiceRecord: Codable, Sendable, Equatable {
    public static let fileName = "verified.json"
    public var verified: [String: String]
    public var locals: [String: [String]]

    public init(verified: [String: String] = [:], locals: [String: [String]] = [:]) {
        self.verified = verified
        self.locals = locals
    }

    /// The record in `folder`, else the one older builds kept in UserDefaults (moved once), else empty.
    public static func load(from folder: URL, legacyVerified: [String: String]?, legacyLocals: [String: [String]]?) -> LiteVoiceRecord {
        if let data = try? Data(contentsOf: folder.appendingPathComponent(fileName)),
           let record = try? JSONDecoder().decode(LiteVoiceRecord.self, from: data) { return record }
        return LiteVoiceRecord(verified: legacyVerified ?? [:], locals: legacyLocals ?? [:])
    }

    public func save(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: folder.appendingPathComponent(Self.fileName), options: .atomic)
    }
}

// MARK: - asking first

public enum NetworkKind: String, Codable, Sendable {
    case wifi
    /// Cellular, or a network iOS calls expensive (a hotspot) or constrained (Low Data Mode).
    case cellular
    case offline
}

/// What he agreed to: this exact file (its SHA-256), and whether cellular is allowed. A new file asks again.
public struct MindDownloadConsent: Codable, Sendable, Equatable {
    public var sha256: String
    public var allowCellular: Bool

    public init(sha256: String, allowCellular: Bool = false) {
        self.sha256 = sha256
        self.allowCellular = allowCellular
    }
}

public enum MindDownloadGate: Equatable, Sendable {
    /// Her mind's file is not chosen yet (phone-bakeoff): she answers as "lite".
    case notChosen
    /// Show the size and licence and ask (App Review 4.2.3(ii)).
    case ask(bytes: Int, licence: String)
    case waitForWiFi
    case offline
    case go(allowCellular: Bool)

    /// `voiceBytes`: her voice's files still missing (VoiceDownloadPlan): asked for with her mind, in the same size.
    /// `ready`: her file is on this iPhone and checked (ModelFetcher.isReady). Then there is nothing to ask for, consent
    /// or not: files kept through Delete All lose their consent (MindDownload.wipe), and first run asked for a 2.6 GB
    /// download of a mind already here (bar-fix; every product bar run stopped there). Cellular stays off without a yes.
    public static func decide(mind: PhoneModelEntry?, consent: MindDownloadConsent?, network: NetworkKind,
                              voiceBytes: Int = 0, ready: Bool = false) -> MindDownloadGate {
        guard let mind, let file = mind.files.first else { return .notChosen }
        let agreed = consent?.sha256 == file.sha256 ? consent : nil
        guard agreed != nil || ready else {
            return .ask(bytes: mind.bytes + max(voiceBytes, 0), licence: mind.licence)
        }
        let cellular = agreed?.allowCellular ?? false
        switch network {
        case .offline: return .offline
        case .cellular where !cellular: return .waitForWiFi
        default: return .go(allowCellular: cellular)
        }
    }
}

// MARK: - the download

/// What the transport is asked for.
public enum ModelRequest: Equatable, Sendable {
    /// From the first byte.
    case fresh(URL)
    /// URLSession's resume data from a cut transfer (background session, after a kill or a lost network).
    case resume(Data, URL)
    /// The bytes from `from` on (an HTTP Range request), appended to what is on disk.
    case range(URL, from: Int)
}

/// One finished transfer: a file the transport wrote, holding the bytes from `startsAt` to the end, and the URL the
/// bytes finally came from after any redirect (nil: no redirect was followed).
public struct ModelTransfer: Sendable {
    public var file: URL
    public var startsAt: Int
    public var finalURL: URL?

    public init(file: URL, startsAt: Int, finalURL: URL? = nil) {
        self.file = file
        self.startsAt = startsAt
        self.finalURL = finalURL
    }

    /// Where a finished file's bytes start. 200: at 0. 206: the answer's last byte tells, with the file's own size.
    /// "Content-Range: bytes 1000-2499/2500" is what the last request brought; after a resume from resume data the
    /// file also holds the bytes that came before the cut (2,500 here, so it starts at 0). Read as starting at 1000,
    /// a whole file was thrown away and all 2.5 GB fetched again after every Resume (bar-fix, run 50983076882).
    /// `asked`: the offset asked for, when the answer has no such header.
    public static func start(status: Int, contentRange: String?, fileBytes: Int?, asked: Int) -> Int {
        guard status == 206 else { return 0 }
        guard let range = contentRange?.split(separator: " ").last?.split(separator: "/").first?.split(separator: "-"),
              range.count == 2, let from = Int(range[0]), let to = Int(range[1]), from >= 0, to >= from else { return asked }
        guard let fileBytes, fileBytes > 0, to - fileBytes + 1 >= 0 else { return from }
        return to - fileBytes + 1
    }
}

public enum ModelTransportError: Error, Equatable, Sendable {
    /// Cut short (killed, network lost, paused). URLSession's resume data when it gave some.
    case interrupted(resumeData: Data?)
    /// The server would not resume (the file changed, the resume data is stale): start again.
    case resumeRejected
    /// iOS would not run the transfer at all: its background transfer service was not there for this app.
    case refused
    /// The iPhone's storage is full. URLSession's resume data when it gave some: what came so far is kept.
    case noSpace(resumeData: Data?)
    case http(Int)
    case network

    /// How a transfer that ended in error is read. iOS has no error code of its own for a refused resume (neither
    /// NSURLErrorCannotResumeDownload nor URLError.Code.cannotResumeDownload exists, F-build-72): a transfer started
    /// from resume data that fails without handing back new resume data, and wasn't cancelled, was refused, so the
    /// fetcher starts over (once). One iOS never ran (`refusals`) says so: read as cut short, the card said
    /// "Downloading her mind: 3%" for good and Resume did the same again (bar-fix, probe run 50947146163).
    /// Anything else was cut short, with whatever resume data came back.
    public static func ended(resumed: Bool, resumeData: Data?, cancelled: Bool, code: Int) -> ModelTransportError {
        if !cancelled, noSpaceCodes.contains(code) { return .noSpace(resumeData: resumeData) }
        guard resumeData == nil, !cancelled else { return .interrupted(resumeData: resumeData) }
        if resumed { return .resumeRejected }
        return refusals.contains(code) ? .refused : .interrupted(resumeData: nil)
    }

    /// NSURLErrorDomain: unknown (-1, what a background session without its service gives), and the background
    /// session's own: no shared container (-995), in use by another process (-996), disconnected (-997).
    static let refusals: Set<Int> = [-1, -995, -996, -997]
    /// NSURLErrorDomain's cannot create (-3000) and cannot write (-3003) the file: how a full disk ends a download.
    static let noSpaceCodes: Set<Int> = [-3000, -3003]
}

/// The URLSession side (the app's background session) or a fake server (tests).
public protocol ModelTransport: Sendable {
    /// `progress`: how many bytes this transfer's file holds so far (a resume counts what it already had).
    func transfer(_ request: ModelRequest, progress: @escaping @Sendable (Int) -> Void) async throws -> ModelTransfer
    /// Bytes of a transfer the next `transfer` call will take over instead of starting one: iOS kept it going, or it
    /// ended, while no one waited (the app was gone). Nil: there is none.
    func held() async -> Int?
}

extension ModelTransport {
    public func held() async -> Int? { nil }
}

/// Why a download went back to its first byte (or to an earlier one): the card says it, so the percentage never falls
/// without a reason (bar-fix; run 50983076882 showed 100 %, then 53 %, and said nothing).
public enum ModelRestart: String, Codable, Sendable, CaseIterable {
    /// The transfer was cut and iOS handed back nothing to carry on from.
    case nothingKept
    /// The server would not carry on from where it stopped.
    case resumeRefused
    /// It was asked to carry on and sent from an earlier byte.
    case sentFromEarlier
    /// The finished file did not match its checksum.
    case checksum
}

/// The bytes of a download so far, as the row may show them: they never go down, except when the download really went
/// back, which is said once. Within one transfer, a count more than 2 % of the file under the best one is a real
/// step back (the server sent from an earlier byte); a smaller one is not shown.
final class ModelProgress: @unchecked Sendable {
    private let lock = NSLock()
    private let size: Int
    private var base = 0
    private var _best = 0
    private var resuming = false

    init(size: Int) { self.size = size }

    enum Step: Equatable { case moved(Int), carriedOn(Int), wentBack(Int) }

    var best: Int { lock.withLock { _best } }

    /// A transfer starts: `base` bytes are already in the .part file, `held` in all (with its resume data's).
    func begin(base: Int, held: Int) {
        lock.withLock { (self.base, _best, resuming) = (base, held, held > 0) }
    }

    func note(_ bytes: Int) -> Step {
        lock.withLock {
            let now = min(base + bytes, size)
            if now < _best - size / 50 {
                (_best, resuming) = (now, false)
                return .wentBack(now)
            }
            let first = resuming
            resuming = false
            _best = max(_best, now)
            return first ? .carriedOn(now) : .moved(_best)
        }
    }
}

/// Marks a model file or its folder: excluded from iCloud/iTunes backup, and protection
/// `completeUntilFirstUserAuthentication` (a locked phone can still read it after the first unlock since boot, so a
/// Watch turn with the phone in his pocket can load her mind). The app's sealer sets both through Foundation.
public protocol ModelFileSealer: Sendable {
    func seal(_ url: URL) throws
}

public enum ModelFileRules {
    public static let excludedFromBackup = true
    public static let protection = "completeUntilFirstUserAuthentication"
    /// A file whose SHA-256 is wrong twice in a row is not fetched again until he asks.
    public static let checksumTries = 2
}

/// A streaming SHA-256 (the app passes CryptoKit's; tests and Linux use `SHA256Stream`).
public protocol ModelHasher {
    mutating func update(_ data: Data)
    mutating func finish() -> String
}

/// What the fetcher reports. Ids and byte counts only: never a path, a URL or anything of his.
public enum ModelFetchEvent: Equatable, Sendable {
    case started(model: String, bytes: Int)
    /// Asked to carry on from `from`, the bytes kept (.part file and resume data together).
    case resumed(model: String, from: Int)
    /// The first count after a resume: where it really carried on.
    case carriedOn(model: String, at: Int)
    /// Went back to `from` bytes, and why. In place of `started` when it is the first byte.
    case startedOver(model: String, why: ModelRestart, from: Int)
    /// Cut short with `bytes` kept for the next run.
    case interrupted(model: String, bytes: Int)
    case checksumMismatch(model: String, attempt: Int)
    case ready(model: String)
    case failed(model: String, reason: ModelFetchFailure)
}

public enum ModelFetchFailure: String, Codable, Sendable {
    case checksum, network, notAllowed, disk
    /// iOS did not run the transfer (ModelTransportError.refused): not a lost connection.
    case refused

    /// Try again deletes what is on disk only after a wrong checksum. Any other stop keeps what came: Try again on a
    /// lost connection or a full disk threw away up to 2.5 GB (bar-fix).
    public var dropsWhatCame: Bool { self == .checksum }
}

public enum ModelFetchOutcome: Equatable, Sendable {
    case ready(URL)
    /// Cut short; the record on disk lets the next run resume.
    case interrupted
    case failed(ModelFetchFailure)
}

/// Saved next to the file (`<local>.fetch.json`), so a relaunch after a kill resumes. Holds no data of his.
public struct ModelFetchRecord: Codable, Sendable, Equatable {
    public var sha256: String
    public var resumeData: Data?
    public var checksumFailures: Int
    public var verified: Bool
    /// Bytes the resume data stands for (with the .part file's), for the row and the events.
    public var kept: Int?
    /// The next request goes back to an earlier byte, and why.
    public var restart: ModelRestart?

    public init(sha256: String, resumeData: Data? = nil, checksumFailures: Int = 0, verified: Bool = false, kept: Int? = nil,
                restart: ModelRestart? = nil) {
        self.kept = kept
        self.restart = restart
        self.sha256 = sha256
        self.resumeData = resumeData
        self.checksumFailures = checksumFailures
        self.verified = verified
    }
}

/// Fetches one pinned file into `directory/<local>`: resumes from URLSession's resume data or the bytes already on
/// disk, checks size and SHA-256 before the file is used (a mismatch is deleted and fetched once more), then seals it.
public actor ModelFetcher {
    private let model: String
    private let file: PhoneModelFile
    private let allowed: Bool
    private let directory: URL
    private let transport: any ModelTransport
    private let sealer: any ModelFileSealer
    private let makeHasher: @Sendable () -> any ModelHasher
    private let log: @Sendable (ModelFetchEvent) -> Void
    private let progress: @Sendable (Int) -> Void
    private let sofar: ModelProgress

    public init(model: String, file: PhoneModelFile, manifest: PhoneModelManifest, directory: URL,
                transport: any ModelTransport, sealer: any ModelFileSealer,
                hasher: @escaping @Sendable () -> any ModelHasher = { SHA256Stream() },
                log: @escaping @Sendable (ModelFetchEvent) -> Void = { _ in },
                progress: @escaping @Sendable (Int) -> Void = { _ in }) {
        self.model = model
        self.file = file
        self.allowed = manifest.isFetchable(file)
        self.directory = directory
        self.transport = transport
        self.sealer = sealer
        self.makeHasher = hasher
        self.log = log
        self.progress = progress
        sofar = ModelProgress(size: file.size)
    }

    public var target: URL { directory.appendingPathComponent(file.local) }
    var part: URL { URL(fileURLWithPath: target.path + ".part") }
    var recordURL: URL { URL(fileURLWithPath: target.path + ".fetch.json") }

    /// The file is there, its SHA-256 checked when it was written.
    public func isReady() -> Bool {
        guard let record = loadRecord(), record.verified, record.sha256 == file.sha256 else { return false }
        return size(of: target) == file.size
    }

    public func run() async -> ModelFetchOutcome {
        guard allowed, let url = URL(string: file.url) else { return fail(.notAllowed) }
        if isReady() { return .ready(target) }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try sealer.seal(directory)
            try sealer.seal(target.deletingLastPathComponent())
        } catch { return fail(.disk) }
        var record = loadRecord() ?? ModelFetchRecord(sha256: file.sha256)
        if record.sha256 != file.sha256 {  // a new pin: what is on disk belongs to the old file
            try? fm.removeItem(at: part)
            try? fm.removeItem(at: target)
            record = ModelFetchRecord(sha256: file.sha256)
        }
        guard record.checksumFailures < ModelFileRules.checksumTries else { return fail(.checksum) }
        var rejectedResume = false
        var restarted = false
        while true {
            let onDisk = size(of: part) ?? 0
            let held = await transport.held() ?? 0
            let request: ModelRequest
            var from = onDisk
            if let data = record.resumeData, !rejectedResume {
                request = .resume(data, url)
                from = max(record.kept ?? 0, onDisk)
            } else if onDisk > 0, onDisk < file.size {
                request = .range(url, from: onDisk)
            } else {
                try? fm.removeItem(at: part)
                request = .fresh(url)
                from = 0
            }
            let base = request == .fresh(url) ? 0 : onDisk
            if held > 0 {  // a transfer iOS kept: this run takes it over, nothing starts again
                from = min(base + held, file.size)
                record.restart = nil
            }
            if let why = record.restart {
                record.restart = nil
                log(.startedOver(model: model, why: why, from: from))
            } else if from > 0 || record.resumeData != nil {
                log(.resumed(model: model, from: from))
            } else {
                log(.started(model: model, bytes: file.size))
            }
            sofar.begin(base: base, held: from)
            if from > 0 { progress(from) }
            save(record)
            let transfer: ModelTransfer
            do {
                transfer = try await transport.transfer(request, progress: { [sofar, log, progress, model] bytes in
                    switch sofar.note(bytes) {
                    case .moved: break
                    case .carriedOn(let at): log(.carriedOn(model: model, at: at))
                    case .wentBack(let to): log(.startedOver(model: model, why: .sentFromEarlier, from: to))
                    }
                    progress(sofar.best)
                })
            } catch ModelTransportError.interrupted(let data) {
                let kept = keep(data, in: &record, onDisk: onDisk)
                log(.interrupted(model: model, bytes: kept))
                return .interrupted
            } catch ModelTransportError.noSpace(let data) {
                // No new resume data: the earlier one stays, to try from when there is room.
                var kept = from
                if data != nil || record.resumeData == nil {
                    kept = keep(data, in: &record, onDisk: onDisk)
                } else {
                    record.restart = kept < sofar.best ? .nothingKept : nil
                    save(record)
                }
                log(.interrupted(model: model, bytes: kept))
                return fail(.disk)
            } catch let error as ModelTransportError where error == .resumeRejected || Self.refusesResume(error, request) {
                record.resumeData = nil
                record.kept = nil
                record.restart = .resumeRefused
                save(record)
                if rejectedResume { return fail(.network) }
                rejectedResume = true
                continue
            } catch ModelTransportError.refused {
                save(record)
                return fail(.refused)
            } catch {
                save(record)
                return fail(.network)
            }
            record.kept = nil
            record.resumeData = nil
            if let final = transfer.finalURL, !PhoneModelManifest.allowsRedirect(to: final) {
                // Redirected off Hugging Face: the bytes are dropped unread (a background session follows redirects
                // on its own, so this is where the rule holds).
                try? FileManager.default.removeItem(at: transfer.file)
                save(record)
                return fail(.notAllowed)
            }
            do {
                guard try assemble(transfer, onDisk: onDisk) else {
                    // The server answered from another offset: what is on disk is gone; start again, once.
                    record.restart = .sentFromEarlier
                    if restarted { save(record); return fail(.network) }
                    restarted = true
                    continue
                }
            } catch { save(record); return fail(.disk) }
            let got = size(of: part) ?? 0
            if got < file.size, got > onDisk {  // a short answer that still moved forward: ask for the rest
                save(record)
                continue
            }
            if got == file.size, hash(part) == file.sha256 {
                do {
                    if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
                    try fm.moveItem(at: part, to: target)
                    try sealer.seal(target)
                } catch { save(record); return fail(.disk) }
                record.verified = true
                record.checksumFailures = 0
                save(record)
                log(.ready(model: model))
                return .ready(target)
            }
            try? fm.removeItem(at: part)
            record.checksumFailures += 1
            record.restart = .checksum
            save(record)
            log(.checksumMismatch(model: model, attempt: record.checksumFailures))
            if record.checksumFailures >= ModelFileRules.checksumTries { return fail(.checksum) }
        }
    }

    /// He asked to try again after a checksum failure, or the files were deleted.
    public func reset() {
        let fm = FileManager.default
        for url in [part, target, recordURL] { try? fm.removeItem(at: url) }
    }

    // MARK: private

    /// Records what a cut transfer left: its resume data and the bytes it stands for, else the .part file's alone.
    private func keep(_ data: Data?, in record: inout ModelFetchRecord, onDisk: Int) -> Int {
        let kept = data == nil ? onDisk : max(sofar.best, onDisk)
        record.resumeData = data
        record.kept = data == nil ? nil : kept
        record.restart = kept < sofar.best ? .nothingKept : nil
        save(record)
        return kept
    }

    /// A 4xx answer to a resume: the address in the resume data has expired or the file changed, and asking again with
    /// it gives the same answer.
    private static func refusesResume(_ error: ModelTransportError, _ request: ModelRequest) -> Bool {
        guard case .http(let status) = error, case .resume = request else { return false }
        return (400..<500).contains(status)
    }

    private func fail(_ reason: ModelFetchFailure) -> ModelFetchOutcome {
        log(.failed(model: model, reason: reason))
        return .failed(reason)
    }

    /// Puts the transfer's bytes in the .part file: the whole file when it starts at 0, appended when it starts where
    /// the .part ends. Anything else (the server ignored the range in some other way) starts over from what it sent.
    /// False when the bytes were not usable (they start somewhere else): the .part is removed.
    private func assemble(_ transfer: ModelTransfer, onDisk: Int) throws -> Bool {
        let fm = FileManager.default
        defer { try? fm.removeItem(at: transfer.file) }
        if transfer.startsAt == 0 || transfer.startsAt != onDisk {
            if fm.fileExists(atPath: part.path) { try fm.removeItem(at: part) }
            guard transfer.startsAt == 0 else { return false }
            try fm.moveItem(at: transfer.file, to: part)
            return true
        }
        let reader = try FileHandle(forReadingFrom: transfer.file)
        let writer = try FileHandle(forWritingTo: part)
        defer { try? reader.close(); try? writer.close() }
        try writer.seekToEnd()
        while try pooled({ () throws -> Bool in
            guard let chunk = try reader.read(upToCount: 1 << 20), !chunk.isEmpty else { return false }
            try writer.write(contentsOf: chunk)
            return true
        }) {}
        return true
    }

    private func hash(_ url: URL) -> String? {
        guard let reader = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? reader.close() }
        var hasher = makeHasher()
        while pooled({ () -> Bool in
            guard let chunk = try? reader.read(upToCount: 1 << 20), !chunk.isEmpty else { return false }
            hasher.update(chunk)
            return true
        }) {}
        return hasher.finish()
    }

    /// One chunk's work in its own autorelease pool on Apple platforms (crash-audit item 8): FileHandle hands back
    /// autoreleased buffers, and a loop over a model of gigabytes kept every 1 MiB of them until the fetch returned.
    private func pooled<T>(_ body: () throws -> T) rethrows -> T {
        #if canImport(Darwin)
        try autoreleasepool { try body() }
        #else
        try body()
        #endif
    }

    private func size(of url: URL) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue
    }

    private func loadRecord() -> ModelFetchRecord? {
        (try? Data(contentsOf: recordURL)).flatMap { try? JSONDecoder().decode(ModelFetchRecord.self, from: $0) }
    }

    private func save(_ record: ModelFetchRecord) {
        if let data = try? JSONEncoder().encode(record) { try? data.write(to: recordURL, options: .atomic) }
    }
}

// MARK: - Delete All and Delete Lite Data

/// Settings > "Keep downloaded model files" (on by default): the model files are public, pinned and hold nothing of
/// his, and her mind is 2.5 GB to fetch again. Off: Delete All and Delete Lite Data remove them too. The setting
/// itself survives Delete All (DeleteAll.keptKeys), so the wipe does what the setting said.
public enum ModelKeep {
    public static let key = "amika.models.keepOnDelete"
    public static let defaultKeep = true

    /// Whether a wipe removes the downloaded model files, given the stored setting (nil: never set).
    public static func removesFiles(setting: Bool?) -> Bool { !(setting ?? defaultKeep) }
}

// MARK: - words on screen

/// Before her mind is made from its file (mind-up, the lead's memory guard): the new mind loads only when the app has
/// its measured peak free (`MindMemory.needed(forMindSHA256:)`, read from os_proc_available_memory). Short, it is not
/// loaded: she stays on her current mind and Settings says why. Her current mind is never held back here, and no
/// reading (0, off a device) loads as before (D-1514: the check warns and never blocks the mind she has).
public enum MindLoadGuard {
    public enum Verdict: Sendable, Equatable {
        case load
        case stayOnCurrent(needed: UInt64, available: UInt64)
    }

    /// Asked before each load of a model file (MindGovernor's loadCheck: the first reply, after every idle unload or
    /// memory warning, after a reload), with what this app may still use now (os_proc_available_memory). A mind whose
    /// measured peak is above her current mind's (the 12B) loads only with that peak free; no reading, or a reading of
    /// 0, does not load it. Her current mind, and any file no bigger, is never held back (D-1514: that check warns).
    public static func verdict(sha256: String?, availableBytes: UInt64?) -> Verdict {
        let needed = MindMemory.needed(forMindSHA256: sha256)
        guard needed > MindMemory.needed else { return .load }
        let available = availableBytes ?? 0
        return available >= needed ? .load : .stayOnCurrent(needed: needed, available: available)
    }

    /// What Settings says after the guard kept her current mind.
    public static func line(needed: UInt64, available: UInt64) -> String {
        let gave = available == 0 ? "this iPhone didn't say how much memory Amika could use"
            : "this iPhone gave Amika \(SetupBytes.text(Int64(available)))"
        return "The new mind needs about \(SetupBytes.text(Int64(needed))) of memory, and \(gave) when she tried to "
            + "load it, so she went back to her current mind. Closing other apps or restarting the iPhone can free "
            + "memory; then choose the new mind again."
    }

    /// Why she stepped back, kept until the person chooses a mind again or Delete All runs, so Settings still says it
    /// after a relaunch.
    public static let noteKey = "amika.mind.memoryNote"
    public static func storedNote(_ defaults: UserDefaults) -> String? { defaults.string(forKey: noteKey) }
    public static func storeNote(_ note: String?, _ defaults: UserDefaults) {
        if let note { defaults.set(note, forKey: noteKey) } else { defaults.removeObject(forKey: noteKey) }
    }
}

/// A load MindLoadGuard refused: the model file was not loaded (no llama.cpp work began, so no crash marker is set).
public struct MindLoadShort: Error, Equatable, Sendable {
    public let needed: UInt64
    public let available: UInt64
    public init(needed: UInt64, available: UInt64) { self.needed = needed; self.available = available }
}

/// Settings > Her mind's choice (mind-up): each mind by name and its file's real size, and what the new one trades.
public enum HerMindChoiceText {
    public static let title = "Which mind"
    /// The models the manifest pins, by their file's SHA-256; another file is named by the choice alone.
    static let names = ["882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863": "Gemma 3 4B",
                        "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b": "Gemma 4 12B"]

    /// "Current: Gemma 3 4B, 2.5 GB"; nil when the manifest has no file for it.
    public static func line(_ choice: HerMindChoice, entry: PhoneModelEntry?) -> String? {
        guard let entry, let file = entry.files.first else { return nil }
        let which = choice == .current ? "Current" : "New"
        let name = names[file.sha256].map { ": \($0)" } ?? ""
        return "\(which)\(name), \(MindDownloadText.megabytes(entry.bytes))"
    }

    public static let footer = "The new mind did better than the current one in Amika's own tests of how she talks, "
        + "and it is slower to answer and needs more space and memory. How fast it is on an iPhone has not been measured yet. "
        + "Each mind keeps its own file: choosing one does not delete the other."

    /// Under the picker: the memory warning for the chosen mind (its own measured bar, MindMemory.needed(forMindSHA256:)),
    /// or nil when there is enough or no reading. It never blocks the choice, as the setup's check never blocks.
    public static func memoryLine(entry: PhoneModelEntry?, availableBytes: UInt64?) -> String? {
        let bar = MindMemory.needed(forMindSHA256: entry?.files.first?.sha256)
        let verdict = MindMemory.verdict(availableBytes: availableBytes, needed: bar)
        guard case .tooLittle = verdict else { return nil }
        return MindMemory.line(verdict, needed: bar)
    }
}

public enum MindDownloadText {
    public static let title = "Her mind on this iPhone"

    public static func megabytes(_ bytes: Int) -> String {
        bytes >= 1_000_000_000 ? String(format: "%.1f GB", Double(bytes) / 1e9) : "\(Int((Double(bytes) / 1e6).rounded())) MB"
    }

    /// Before the download: size and licence, Wi-Fi unless he allows cellular (App Review 4.2.3(ii)).
    public static func ask(bytes: Int, licence: String, voiceBytes: Int = 0) -> String {
        askParagraphs(bytes: bytes, licence: licence, voiceBytes: voiceBytes).joined(separator: " ")
    }

    /// The ask, one short text each: as one text it was 602 pt tall at the largest size, taller than the space
    /// between the bars, and Apple's audit called it clipped (probe run 47550242118). Each stays under
    /// `BridgeDiscovery.maxParagraph`.
    /// `bytes`: everything asked for; `voiceBytes`: the part of it that is her voice (ipa-room: it comes with her mind).
    public static func askParagraphs(bytes: Int, licence: String, voiceBytes: Int = 0) -> [String] {
        [voiceBytes > 0
            ? "Amika's mind and voice are a \(megabytes(bytes)) download (her voice \(megabytes(voiceBytes)))."
            : "Amika's mind is a \(megabytes(bytes)) download.",
         "Its licence: \(licence).",
         "It downloads once, over Wi-Fi unless you allow cellular.",
         "It stays on this iPhone.",
         "Until then she answers as \"lite\"."]
    }

    public static let notChosen = "Her mind for this iPhone is not chosen yet. Until it is, she answers as \"lite\"."
    public static let waitForWiFi = "Waiting for Wi-Fi to download her mind."
    public static let offline = "Offline. Her mind downloads when this iPhone is back online."
    public static let checksum = "The download did not match its checksum twice. Nothing was kept. Try again later."
    public static let ready = "Her mind is on this iPhone."
    public static let allowCellular = "Allow cellular"
    public static let keepFiles = "Keep downloaded model files"
    public static let keepFilesFooter = "Her voice and mind are public model files with nothing of yours in them. When this is on, Delete All keeps them so they need not download again."

    /// Why the percentage went back, on the card beside it.
    public static func startedOver(_ why: ModelRestart) -> String {
        switch why {
        case .nothingKept: "The download was cut off and what had come couldn't be kept, so the percentage went back."
        case .resumeRefused: "The server wouldn't carry on from where it stopped, so it's starting over."
        case .sentFromEarlier: "The server sent it again from an earlier point, so the percentage went back."
        case .checksum: "The download didn't match its checksum, so it's starting over."
        }
    }

    public static func progress(done: Int, of total: Int) -> String {
        let percent = total > 0 ? Int((Double(done) / Double(total) * 100).rounded(.down)) : 0
        return "Downloading her mind: \(min(percent, 100))% of \(megabytes(total))"
    }

    /// Settings > Her Mind: the second line of the row that opens the download card (its own screen).
    public static func linkLine(gate: MindDownloadGate, ready: Bool, done: Int?, total: Int,
                                restart: ModelRestart? = nil) -> String {
        if ready { return "On this iPhone" }
        if done != nil { return homeLine(gate: gate, done: done, total: total, restart: restart) }
        switch gate {
        case .notChosen: return "Not chosen yet"
        case .ask(let bytes, _): return "Ready to download (\(megabytes(bytes)))"
        case .waitForWiFi: return waitForWiFi
        case .offline: return "Offline"
        case .go: return progress(done: 0, of: total)
        }
    }

    /// The one line Home shows while she has no mind.
    /// `restart`: the percentage went back, and why (said with it).
    public static func homeLine(gate: MindDownloadGate, done: Int?, total: Int, restart: ModelRestart? = nil) -> String {
        if let done { return progress(done: done, of: total) + (restart.map { ". " + startedOver($0) } ?? "") }
        switch gate {
        case .notChosen: return notChosen
        case .ask(let bytes, _): return "Her mind (\(megabytes(bytes))) is ready to download in Settings. Until then she answers as \"lite\"."
        case .waitForWiFi: return waitForWiFi
        case .offline: return offline
        case .go: return progress(done: 0, of: total)
        }
    }
}

// MARK: - SHA-256 (FIPS 180-4), streaming, Foundation only

public struct SHA256Stream: ModelHasher {
    private static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ]
    private var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
    private var buffer: [UInt8] = []
    private var length: UInt64 = 0

    public init() {}

    public static func hex(_ data: Data) -> String {
        var hasher = SHA256Stream()
        hasher.update(data)
        return hasher.finish()
    }

    public mutating func update(_ data: Data) {
        length &+= UInt64(data.count)
        buffer.append(contentsOf: data)
        var offset = 0
        while buffer.count - offset >= 64 {
            block(buffer, at: offset)
            offset += 64
        }
        if offset > 0 { buffer.removeFirst(offset) }
    }

    public mutating func finish() -> String {
        let bits = length &* 8
        var tail = buffer
        tail.append(0x80)
        while tail.count % 64 != 56 { tail.append(0) }
        for shift in stride(from: 56, through: 0, by: -8) { tail.append(UInt8(truncatingIfNeeded: bits >> UInt64(shift))) }
        var offset = 0
        while offset < tail.count {
            block(tail, at: offset)
            offset += 64
        }
        buffer = []
        return h.map { String(format: "%08x", $0) }.joined()
    }

    private mutating func block(_ bytes: [UInt8], at offset: Int) {
        var w = [UInt32](repeating: 0, count: 64)
        for i in 0..<16 {
            let j = offset + i * 4
            w[i] = UInt32(bytes[j]) << 24 | UInt32(bytes[j + 1]) << 16 | UInt32(bytes[j + 2]) << 8 | UInt32(bytes[j + 3])
        }
        for i in 16..<64 {
            let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
            let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
            w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
        }
        var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7]
        for i in 0..<64 {
            let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
            let ch = (e & f) ^ (~e & g)
            let t1 = hh &+ s1 &+ ch &+ Self.k[i] &+ w[i]
            let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
            let maj = (a & b) ^ (a & c) ^ (b & c)
            let t2 = s0 &+ maj
            hh = g; g = f; f = e; e = d &+ t1; d = c; c = b; b = a; a = t1 &+ t2
        }
        h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d; h[4] &+= e; h[5] &+= f; h[6] &+= g; h[7] &+= hh
    }

    private func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }
}

/// When a download's byte count is worth showing (swiftui-pro round 1): the app keeps a write callback's count only when
/// the progress moved at least a tenth of a percent, reached the end, or the total is unknown, so the screens that read
/// it redraw about a thousand times over a download, not on every URLSession callback.
public enum MindProgressStep {
    public static func moved(from shown: Int, to bytes: Int, total: Int) -> Bool {
        guard total > 0 else { return bytes != shown }
        if bytes >= total || bytes < shown { return bytes != shown }
        // In Int64: AmikaCore also builds for a 32-bit Watch, where a gigabyte times 1000 overflows Int.
        return Int64(bytes) * 1000 / Int64(total) != Int64(shown) * 1000 / Int64(total)
    }
}

/// The count her mind's row shows (her voice's share first, then her mind): it only goes up, unless the download said it
/// went back and why. A count that comes late or low is not shown.
public struct MindRow: Equatable, Sendable {
    public private(set) var done: Int?
    /// Said on the card while it is set.
    public private(set) var restart: ModelRestart?

    public init() {}

    /// The new count when it is worth showing (MindProgressStep), else nil.
    public func shown(_ bytes: Int, total: Int) -> Int? {
        guard let done else { return bytes }
        return bytes > done && MindProgressStep.moved(from: done, to: bytes, total: total) ? bytes : nil
    }

    public mutating func note(_ bytes: Int, total: Int) { if let now = shown(bytes, total: total) { done = now } }

    /// It went back to `bytes`.
    public mutating func startOver(_ why: ModelRestart, at bytes: Int) { (done, restart) = (bytes, why) }

    /// A new run of the same download: the count stays, the earlier reason goes.
    public mutating func runAgain() { restart = nil }

    /// Ready, failed, deleted or another mind chosen.
    public mutating func clear() { self = MindRow() }
}
