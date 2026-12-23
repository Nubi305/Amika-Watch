import Foundation

// Delete All My Amika Data on the devices (spec 20.2, docs/DECISIONS.md D-29, red team RT-13 in docs/SECURITY.md).
// The iPhone wipes every store it keeps itself and tells the Watch (WC `delete_all`) to do the same, then, when a Mac
// is paired, asks the Bridge to delete (DELETE /data, which also deletes the backups): review fable-app item 14. Everything Amika keeps goes; only the way to reach
// the Bridge stays (its address here, its key in the Keychain), so the user is not unpaired by deleting their data.

public enum DeleteAll {
    /// D-29, word for word: the Bridge's README and the iPhone's confirmation show this.
    public static let confirmation = "This deletes everything Amika keeps, including backups. It cannot be undone."
    /// "Keep her memory": a file they exported is theirs, wherever they put it; Delete All cannot reach it and says so.
    public static let exportedFiles = "Files you exported with Export her memory are yours: delete them in Files."
    /// Spec 20.2: "type DELETE to confirm"; the same word the Bridge checks.
    public static let confirmWord = "DELETE"
    /// UserDefaults keys that survive: how to reach the Bridge, the Face ID lock (a wipe never lowers security:
    /// review N3; the Bridge key stays in the Keychain, so an unlocked app would still reach the Bridge), and which
    /// Delete All the Watch already did (so the queued copy of the same one does not wipe again), and whether to keep
    /// the downloaded model files (ModelKeep: the wipe must do what that setting says). None is Amika's data.
    public static let keptKeys: Set<String> = ["amika.bridgeURL", "amika.faceIDLock", handledKey, handledAtKey, ModelKeep.key,
                                               DiagnosticPayloadReader.deletedAtKey, Unfinished.key, LastStart.key]

    /// Round 42: a Delete All this iPhone began and has not finished. Set before its first await and cleared last
    /// (the wipe's own sweep of UserDefaults keeps it: keptKeys). While it is set no turn is taken and her memory is
    /// not opened; an app killed mid-wipe finds it at its next launch and finishes the wipe first. Not measured: how
    /// soon UserDefaults reaches the disk before iOS kills the app.
    public enum Unfinished {
        public static let key = "amika.deleteAllUnfinished"
        public static func begin(_ defaults: UserDefaults) { defaults.set(true, forKey: key) }
        public static func end(_ defaults: UserDefaults) { defaults.removeObject(forKey: key) }
        public static func pending(_ defaults: UserDefaults) -> Bool { defaults.bool(forKey: key) }
    }
    /// When the last Delete All here began: a time and nothing else. On disk, so what was said on the Watch before it is
    /// still dropped when it comes after this app was started again (review-69).
    public enum LastStart {
        public static let key = "amika.deleteAllStartedAt"
        public static func save(_ date: Date?, _ defaults: UserDefaults) { defaults.set(date?.timeIntervalSince1970, forKey: key) }
        public static func read(_ defaults: UserDefaults) -> Date? {
            (defaults.object(forKey: key) as? Double).map(Date.init(timeIntervalSince1970:))
        }
    }

    /// Round 46-1: what a turn asked while Delete All runs gets, instead of silence. His typed words are read by the
    /// phrase backstop (it stores nothing) and a flag puts the crisis card beside the fixed line; nothing of the turn
    /// is shown in Chat, sent to her mind or kept. A spoken turn gets the same line, so the Watch is not left waiting.
    public enum Busy {
        public static let line = "I'm deleting everything right now. Ask me again in a moment."
        /// Round 48-2: a Watch line from before a Delete All that has ended (or before the run that finished one at
        /// launch): it was not kept, and this says so; it is true once the wipe is over.
        public static let lateLine = "Your message came in while everything was being deleted, so I didn't keep it. Please say it again."

        /// `wiping`: a Delete All still runs (`line`); otherwise the last one has returned (`lateLine`).
        public static func reply(typed: String?, cardEnabled: Bool, wiping: Bool = true) -> TalkResponse {
            fixed(typed: typed, cardEnabled: cardEnabled, wiping: wiping).reply
        }

        /// The fixed line for a turn refused during Delete All, with the card its typed words call for.
        public static func fixed(typed: String?, cardEnabled: Bool, wiping: Bool = true) -> FixedLine {
            let care = typed.flatMap { ChatQueue.screen($0, cardEnabled: cardEnabled) }
            return wiping ? .busy(care: care) : .late(care: care)
        }
    }

    /// Reviewer 51-3: the only replies that may go to the Watch past the reply fence (PhoneConnectivityManager
    /// .sendFixedLine). A case carries no text of its own, only the care the refused turn's words called for, so
    /// nothing but `Busy.line` or `Busy.lateLine` (and a card) can be sent that way.
    public enum FixedLine: Sendable, Equatable {
        /// A Delete All runs: `Busy.line`.
        case busy(care: CareNotice?)
        /// The turn came in before a Delete All that has ended: `Busy.lateLine`.
        case late(care: CareNotice?)

        public var care: CareNotice? {
            switch self {
            case .busy(let care), .late(let care): care
            }
        }

        public var reply: TalkResponse {
            var reply: TalkResponse
            switch self {
            case .busy: reply = TalkResponse(text: Busy.line, avatarState: "idle", fallback: true)
            case .late: reply = TalkResponse(text: Busy.lateLine, avatarState: "idle", fallback: true)
            }
            reply.care = care
            return reply
        }

        /// The Watch messages of this line for turn `id`: text only, no voice.
        public func messages(id: String, sessionId: String, timestamp: TimeInterval) -> [TalkReplyChunk] {
            ReplyRelay(reply: reply, id: id, sessionId: sessionId, timestamp: timestamp).messages
        }
    }

    /// Round 48-1, 48-3: what the iPhone shows over the field for turns refused during Delete All. The line shows
    /// while a wipe runs and goes when the last run returns; a crisis card, once on it, stays for every later refused
    /// line or talk (a clear one never takes it away) and goes only when a turn is next taken on either device.
    public struct Notice: Sendable, Equatable {
        public private(set) var line: String?
        public private(set) var care: CareNotice?

        public init() {}

        public var isEmpty: Bool { line == nil && care == nil }

        /// A refused (or dropped) turn's reply: its line shows (while the wipe runs), its card is added, never removed.
        public mutating func refused(_ reply: TalkResponse, wiping: Bool = true) {
            if wiping { line = reply.text }
            if let flagged = reply.care, flagged.showsCard { care = flagged }
        }

        /// The last Delete All has returned: the line is no longer true; a card stays.
        public mutating func wipeEnded() { line = nil }

        /// A turn is taken (iPhone or Watch): the notice goes.
        public mutating func turnTaken() { self = Notice() }
    }

    /// Round 46-2: Delete Alls that overlap (a launch finishing an unfinished one while Settings starts another): the
    /// wipe counts as running, and turns stay refused, until the last of them returns.
    public struct Runs: Sendable, Equatable {
        public private(set) var count = 0
        public init() {}
        public var running: Bool { count > 0 }
        /// True for the first run (48-2: only it sets the wipe's start, so a second run does not move it after his
        /// words).
        @discardableResult
        public mutating func begin() -> Bool {
            count += 1
            return count == 1
        }
        /// True when this was the last run: only then is the wipe over (wipingAll and the marker cleared).
        public mutating func end() -> Bool {
            count = max(0, count - 1)
            return count == 0
        }
    }

    /// The Watch keeps the id of the last `delete_all` it carried out. The iPhone sends it twice (now and queued:
    /// review N6), and a copy that arrives later must not wipe what came after.
    public static let handledKey = "amika.watchDeleteAllID"
    /// When (the iPhone's clock, seconds since 1970) that Delete All was asked for: something made before it that
    /// arrives after it (an hourly clip still in transfer) is dropped.
    public static let handledAtKey = "amika.watchDeleteAllAt"

    /// True when something made at `madeAt` comes from before the Delete All asked for at `wipedAt`, and must go.
    public static func isFromBeforeWipe(_ madeAt: TimeInterval, wipedAt: TimeInterval?) -> Bool {
        guard let wipedAt else { return false }
        return madeAt < wipedAt
    }

    /// What the iPhone does with a Quick Idea from the Watch while (or after) it deletes everything (re-review note
    /// 2): one made before the Delete All is dropped (acknowledged, so the Watch forgets it too); one made after it,
    /// while the wipe still runs, waits until the wipe is done; otherwise it goes through as usual.
    public enum IdeaArrival: Equatable, Sendable { case forward, hold, drop }

    public static func arrival(ofIdeaMadeAt madeAt: Date, wipeStartedAt: Date?, wiping: Bool) -> IdeaArrival {
        if let wipeStartedAt, madeAt < wipeStartedAt { return .drop }
        return wiping ? .hold : .forward
    }

    /// Review round 13-a: a Talk or a Text from the Watch said before Delete All was pressed (its `timestamp`, the
    /// Watch's clock as a Quick Idea's `createdAt` is) is dropped when it arrives after: it would start a turn in the
    /// new generation, be answered and be kept. False when no Delete All ran.
    public static func saidBefore(_ timestamp: TimeInterval, wipeStartedAt: Date?) -> Bool {
        guard let wipeStartedAt else { return false }
        return Date(timeIntervalSince1970: timestamp) < wipeStartedAt
    }

    /// Review N4: OpenAmika was busy, so her memory was not wiped. The iPhone offers "Delete anyway" with this warning
    /// (DELETE /data with force: the Bridge tells her to stop what she is doing and wipe now).
    public static let forceButton = "Delete anyway"
    public static let forceWarning = "Amika is in the middle of something. Delete anyway stops it and wipes her memory now."

    /// What the iPhone shows after asking the Bridge, and whether to offer `forceButton`.
    public struct Outcome: Sendable, Equatable {
        public var line: String
        public var offerForce: Bool
        public init(line: String, offerForce: Bool = false) {
            self.line = line
            self.offerForce = offerForce
        }
    }

    public static func outcome(of response: DeleteDataResponse) -> Outcome {
        Outcome(line: response.userMessage, offerForce: !response.deleted && response.openamikaMemory == "busy")
    }

    /// The Bridge did not answer (the PC is off): this iPhone and the Watch are wiped all the same.
    public static let bridgeUnreachable = Outcome(
        line: "This iPhone and the Watch are wiped, but the Bridge could not be reached - delete again when the Mac is on")
    /// No Mac was ever paired: nothing of his is anywhere else, and nothing is asked of a Mac that is not there.
    public static let noMac = Outcome(line: "All Amika data deleted from this iPhone and the Watch. No Mac is paired, so there is nothing else to delete")

    /// A Mac is paired when he saved its address and its key (pairing by QR or by hand); the address alone is the
    /// default placeholder until then. The UI tests' in-app Bridge counts as paired.
    public static func macPaired(savedBridgeURL: String?, apiKey: String, uiTestBridge: Bool = false) -> Bool {
        // One meaning of "paired" in the app: BridgePairing's, which every Bridge request is guarded by (privacy A).
        uiTestBridge || BridgePairing.isPaired(saved: savedBridgeURL, apiKey: apiKey)
    }

    /// Review fable-app item 14: this iPhone is wiped first, at once (the app holds a background task meanwhile), and
    /// the Watch told; only then is the Mac asked, and only if one is paired. Leaving the app while the Mac is slow, or
    /// absent, no longer leaves her memory, Chat and the outbox on the phone. The line says what happened:
    /// no Mac (`noMac`), the Mac's own answer (`outcome(of:)`), or the Mac unreachable (`bridgeUnreachable`).
    /// The Bridge's wipe comes after the iPhone's, so nothing the iPhone held can reach it afterwards (review N7).
    @MainActor
    public static func run(macPaired: Bool, wipeHere: () async -> Void, askMac: () async throws -> DeleteDataResponse) async -> Outcome {
        await wipeHere()
        guard macPaired else { return noMac }
        do {
            return outcome(of: try await askMac())
        } catch {
            return bridgeUnreachable
        }
    }

    /// Every key of the app's own UserDefaults domain (and of its App Group) except `keptKeys`: whatever key a future
    /// piece adds, it goes too, without being listed anywhere.
    public static func keysToRemove(from domainKeys: some Sequence<String>) -> [String] {
        domainKeys.filter { !keptKeys.contains($0) }.sorted()
    }

    /// Where the apps keep things besides their UserDefaults domain. `DeleteAllTests` scans the app sources for every
    /// call that stores data (files, App Group, Keychain, notifications) and fails when one is not listed here, so a
    /// new store cannot be forgotten: list it, and wipe it in the app's Delete All.
    public enum Store: String, CaseIterable, Sendable {
        /// The app's own UserDefaults domain: lite history and persona, settings, digest cache, last line, idea outboxes,
        /// hourly clip index and mute, Lab results, listening counters, theme. Wiped by `keysToRemove`.
        case defaults
        /// The App Group's UserDefaults (Shared/PetStore.swift): the pet snapshot (counts, first names).
        case appGroup
        /// iPhone Library/Sounds: hourly clips in her voice (AmikaPhone/Services/HourlyClipRenderer.swift).
        case phoneSounds
        /// Watch Caches/HourlyClips: the clips the iPhone sent (AmikaWatch/Services/HourlyVoiceClips.swift).
        case watchClips
        /// Pending and delivered notifications: hourly lines, Send to Phone answers, listening paused, alerts
        /// (AmikaNotifications.wipe, which also resets AlertsFetcher's cursor), moments and the nightly bedtime notice
        /// (MomentsWatch.wipe on the Watch; on the iPhone wipeThisPhone removes every pending request).
        case notifications
        /// The Bridge API key (AmikaPhone/Services/PhoneServices.swift). Kept: see the note at the top.
        case keychain
        /// iPhone Application Support/LiteModels: Lite Amika's Kokoro voice and VAD files from the Bridge (public model
        /// files, nothing personal). Deleted by PhoneModel.wipeLite() -> LiteVoice.wipe(), which Delete All calls.
        case liteModels
        /// Amika's art downloaded from the PC, on the iPhone and the Watch (App Group or app Application
        /// Support/ArtPack; Shared/ArtPackDisplay.swift). Deleted by ArtPackSync.deleteAll() on the iPhone and
        /// ArtPackReceiver.deleteAll() on the Watch, which both Delete Alls call.
        case artPack
        /// Watch Application Support/CrisisScreen, out of backups: the crisis screen's file the iPhone sends (public
        /// model weights, nothing personal; AmikaWatch/Services/WatchCrisisScreen.swift). Deleted by
        /// WatchCrisisScreen.shared.deleteAll() in the Watch's Delete All; the iPhone then sends it again, so the wrist
        /// is never left without it for long. The iPhone's own copy is part of its app.
        case watchCrisisScreen
        /// Presence: her acknowledgment clips from the PC, on the iPhone and the Watch (Application Support/Presence;
        /// Shared/PresencePlayer.swift PresenceFiles). Deleted by PresenceFiles.wipe() in both Delete Alls.
        case presenceClips
        /// iPhone Application Support/Diagnostics: MetricKit's crash, hang and launch reports as they came
        /// (AmikaPhone/Services/DeviceDiagnostics.swift). Deleted by DeviceDiagnostics.deleteAll() in Delete All.
        case diagnostics
        /// iPhone Application Support/PhoneModels: her mind's file, downloaded from its pinned URL (public model
        /// files, nothing personal; AmikaPhone/Services/ModelDownloads.swift). MindDownload.wipe() in Delete All removes
        /// it when Settings > "Keep downloaded model files" is off (ModelKeep), and always forgets his consent.
        case phoneModels
        /// iPhone Application Support/Mind: her prefix KV state (AmikaPhone/Services/PhoneMind.swift; her persona, which
        /// holds the user's name and city as token ids; rebuilt at the next reply). Deleted by PhoneMindFiles.deleteAll()
        /// in Delete All, which also has every live mind forget her last prompt (KV, held tokens; review P-2).
        case mindState
        /// iPhone Application Support/Memory: her memory of him on the phone (phone-memory's MemoryStore: his turns, the
        /// facts and threads learned from them; AmikaPhone/Services/PhoneHerMind.swift). Deleted by
        /// PhoneHerMind.shared.wipe() in Delete All (the store closed, then PhoneMemoryFiles.deleteAll()).
        case memory
        /// iPhone Application Support/Private, out of backups: the turns waiting for her brain, Chat's cache, what her
        /// hands booked, his cached core facts, what waits on them (needs-you.json) their Apple Home list (home.json) and the places she watches for place reminders (AmikaCore PrivateFiles; AmikaPhone/Services/PhonePrivateFiles.swift).
        /// Deleted by PhonePrivateFiles.deleteAll() in Delete All (each owner also removes its own file when it wipes).
        case privateFiles
        /// iPhone Application Support/Her3DModel, out of backups, complete file protection: her own 3D model, imported
        /// from Files (AmikaPhone/Live3D/Live3DImport.swift); never sent to the Watch or anywhere. Deleted by
        /// Her3DModel.shared.deleteAll() in Delete All, and by Settings > Appearance > Remove Her 3D Model. Debug builds
        /// also keep the recorded clip (Live3DClip.swift) and the tuned test rig in Caches (Live3DStage.swift); both go
        /// with it.
        case her3DModel
        /// The App Group's ShareInbox folder: what they shared to her from another app's share sheet, waiting for the
        /// app (AmikaShare/ShareViewController.swift writes it; AmikaPhone/Services/PhoneShare.swift takes and deletes
        /// each item at once). Deleted by PhoneShare.wipe() in Delete All, with the recent shared notes kept in memory.
        case shareInbox
        /// iPhone Application Support/Checkups, out of backups: her checkup's last 5 reports (numbers, her model's
        /// name, the versions; nothing of the person's; AmikaPhone/Services/PhoneCheckup.swift). Deleted by
        /// CheckupModel.shared.wipe() in Delete All, and by Settings > About > Run her checkup > Delete All.
        case checkups
        /// iPhone and Watch Application Support/CrashShield, out of backups (Shared/AppCrashShield.swift, AmikaCore
        /// CrashShield): the breadcrumbs (event names and numbers), the run marker, the subsystem guards' levels and the
        /// crash and hang reports, and KSCrash's folder CrashShield/Native (Shared/NativeCrashCatcher.swift: its
        /// reports, local-only, and its run sidecars). Never the person's words. Delete All removes the breadcrumbs, the
        /// reports and KSCrash's reports (AppCrashShield.deleteAll in PhoneCrashShield.deleteAll and wipeThisWatch); the
        /// guards' levels and KSCrash's run sidecars stay: they are about this build and this run, not about them.
        case crashShield
        /// Caches/errands on the Watch and the iPhone: a wrist errand's recording (ways-in step 2), kept only while it
        /// waits for the iPhone (only after they turned errands on, on the Watch). The iPhone reads it into memory and
        /// deletes it at once; the Watch deletes its copy when the result comes. Deleted by ErrandStore.shared.wipe() on
        /// the Watch and PhoneWristErrands.shared.wipe() on the iPhone, in each Delete All. The Watch deletes one unsent
        /// after a day (ErrandOutbox.maxAge).
        case errandRecordings
        /// Spotlight's copy of her reminders on the iPhone (what and when; AmikaPhone/Intents/SiriToolIntents.swift
        /// ReminderIndex). Emptied by ReminderIndex.wipe() in Delete All, and at each launch before it is made again from
        /// her ledger (review-53 MUST 5).
        case spotlight
        /// iPhone Application Support/reach-parked.json, out of backups: where they parked (one precise location and
        /// their own words; AmikaPhone/Services/PhoneReach.swift). Deleted by PhoneReach.shared.wipe() in Delete All,
        /// with what waited on their yes and her offer after a call; "forget where I parked" deletes it too.
        case parkedSpot
    }

    /// (source file, what it calls) for every storing call in the app sources, and the store that covers it.
    public static let knownStoringCalls: [String: Store] = [
        "AmikaPhone/Services/HourlyClipRenderer.swift FileManager.default.urls(for:": .phoneSounds,
        "AmikaPhone/Services/HourlyClipRenderer.swift .write(to:": .phoneSounds,
        "AmikaPhone/Services/HourlyClipRenderer.swift center.add(": .notifications,
        "AmikaWatch/Services/HourlyVoiceClips.swift FileManager.default.urls(for:": .watchClips,
        // DEBUG only (mouth-everywhere's UI test): a made-up clip saved in the same folder, which Delete All removes.
        "AmikaWatch/Services/HourlyVoiceClips.swift .write(to:": .watchClips,
        "AmikaWatch/Services/HourlyScheduler.swift center.add(": .notifications,
        "AmikaWatch/Services/MomentsWatch.swift .add(UNNotificationRequest": .notifications,
        "Shared/ReminderBooking.swift .add(UNNotificationRequest": .notifications,  // wrist parts 4-5: ReminderBooking.wipe
        "AmikaWatch/ViewModels/WatchViewModel.swift .add(UNNotificationRequest": .notifications,
        "AmikaPhone/Interaction/WatchThreadRelay.swift .add(UNNotificationRequest": .notifications,
        "AmikaPhone/Interaction/HeartRelay.swift .add(UNNotificationRequest": .notifications,
        "AmikaPhone/Interaction/HeartRelay.swift center.add(": .notifications,
        // research idea #7: her morning moved to their waking (the same request, a new trigger)
        "AmikaPhone/Services/PhoneProactive.swift center.add(": .notifications,  // every line the gate passed
        "AmikaWatch/Services/MomentsWatch.swift center.add(": .notifications,
        "AmikaPhone/Interaction/IdeaRelay.swift center.add(": .notifications,
        "AmikaPhone/Interaction/IdeaRelay.swift .add(UNNotificationRequest": .notifications,
        "AmikaPhone/Services/HourlyClipRenderer.swift .add(UNNotificationRequest": .notifications,
        "AmikaPhone/Services/PhoneAlwaysListening.swift .add(UNNotificationRequest": .notifications,
        "AmikaPhone/Services/Notifications.swift center.add(": .notifications,
        "AmikaPhone/Services/Notifications.swift .add(UNNotificationRequest": .notifications,
        // place-remind: a watched place's reminder, rung now; wipeThisPhone removes every pending and delivered one.
        "AmikaPhone/Services/PhonePlaceReminders.swift .add(UNNotificationRequest": .notifications,
        // her-messages: a contact's alert and a reply she holds (Delete All removes every notification).
        "AmikaPhone/Services/PhoneHerMessages.swift center.add(": .notifications,
        "AmikaPhone/Services/PhoneHerMessages.swift .add(UNNotificationRequest": .notifications,
        "AmikaPhone/Services/PhoneServices.swift SecItemAdd": .keychain,
        "Shared/PetStore.swift UserDefaults(suiteName": .appGroup,
        // The Mac app (D-52): MacNotifier.wipe removes its notifications; the Bridge key stays, as on the iPhone.
        "AmikaMac/MacServices.swift SecItemAdd": .keychain,
        "AmikaMac/MacServices.swift center.add(": .notifications,
        "AmikaMac/MacServices.swift .add(UNNotificationRequest": .notifications,
        "AmikaPhone/Services/LiteVoice.swift FileManager.default.urls(for:": .liteModels,
        "AmikaPhone/Services/LiteVoice.swift .write(to:": .liteModels,
        "Shared/ArtPackDisplay.swift FileManager.default.urls(for:": .artPack,
        "Shared/ArtPackDisplay.swift containerURL": .artPack,
        "AmikaWatch/Services/WatchCrisisScreen.swift FileManager.default.urls(for:": .watchCrisisScreen,
        "Shared/PresencePlayer.swift FileManager.default.urls(for:": .presenceClips,
        "Shared/PresencePlayer.swift .write(to:": .presenceClips,
        "AmikaPhone/Services/DeviceDiagnostics.swift FileManager.default.urls(for:": .diagnostics,
        "AmikaPhone/Services/ModelDownloads.swift FileManager.default.urls(for:": .phoneModels,
        "AmikaPhone/Services/PhoneMind.swift FileManager.default.urls(for:": .mindState,
        "AmikaPhone/Services/PhoneHerMind.swift FileManager.default.urls(for:": .memory,
        // UI tests only (-AmikaUITestMemoryLink): a made-up sealed file put in the Inbox an opened file comes to, then
        // read and deleted as an opened one is; the Inbox goes at Delete All (PhoneMemoryFiles.deleteAll).
        "AmikaPhone/Services/Notifications.swift .write(to:": .memory,
        "AmikaPhone/Services/PhonePrivateFiles.swift FileManager.default.urls(for:": .privateFiles,
        "AmikaPhone/Live3D/Live3DImport.swift FileManager.default.urls(for:": .her3DModel,
        "AmikaPhone/Live3D/Live3DImport.swift .write(to:": .her3DModel,
        // DEBUG only (Live3DUITests): the offscreen clip's frames and its motion.txt in Documents/live3d-clip, removed
        // with her model.
        "AmikaPhone/Live3D/Live3DStage.swift FileManager.default.urls(for:": .her3DModel,
        "AmikaPhone/Live3D/Live3DStage.swift .write(to:": .her3DModel,
        "AmikaPhone/Live3D/Live3DClip.swift FileManager.default.urls(for:": .her3DModel,
        "AmikaPhone/Live3D/Live3DClip.swift .write(to:": .her3DModel,
        "AmikaShare/ShareViewController.swift containerURL": .shareInbox,
        "AmikaPhone/Services/PhoneShare.swift containerURL": .shareInbox,
        "AmikaPhone/Services/PhoneReach.swift .write(to:": .parkedSpot,
        "AmikaPhone/Services/PhoneCheckup.swift FileManager.default.urls(for:": .checkups,
        "AmikaPhone/Services/PhoneHerPicture.swift .write(to:": .artPack,  // a cut for one notification, in tmp
        "Shared/AppCrashShield.swift FileManager.default.urls(for:": .crashShield,
        "AmikaPhone/Services/PhoneWristErrands.swift FileManager.default.urls(for:": .errandRecordings,
        "AmikaWatch/Interaction/WristErrandWatch.swift FileManager.default.urls(for:": .errandRecordings,
        "AmikaPhone/Intents/SiriToolIntents.swift indexAppEntities": .spotlight,
    ]

    /// The calls `DeleteAllTests` looks for. Anything that writes outside the UserDefaults domain uses one of them.
    public static let storingCallPatterns = [
        "FileManager.default.urls(for:", "containerURL", ".write(to:", "createFile(", "UserDefaults(suiteName",
        "SecItemAdd", "center.add(", ".add(UNNotificationRequest", "NSUbiquitousKeyValueStore", "@SceneStorage",
        "ModelContainer", "NSPersistentContainer", "sqlite3_open", "indexAppEntities", "indexSearchableItems",
    ]
}

extension IdeaRecord {
    /// RT-14: the text without bidi controls (LRE/RLE/PDF/LRO/RLO, LRI/RLI/FSI/PDI, LRM/RLM/ALM), which could make an
    /// idea read differently from what was said. Zero-width joiners stay: they hold emoji and Indic words together.
    public var displayText: String { DisplayText.withoutBidiControls(text) }
}

public enum DisplayText {
    static let bidiControls: Set<Unicode.Scalar> = Set(
        [0x200E, 0x200F, 0x061C, 0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069]
            .compactMap(Unicode.Scalar.init))

    public static func withoutBidiControls(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { !bidiControls.contains($0) }))
    }
}
