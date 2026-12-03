// The virtual Watch and iPhone. Everything decided here is decided by AmikaCore (the same types the apps call); what
// is modelled is the glue the apps wrap around it: WatchConnectivity (a dictionary round trip through WCMessage),
// the microphone, speaker, camera, notification centre and HealthKit (inputs and outputs of the scenario). The app
// function each step stands for is named beside it; docs/DAY_IN_LIFE.md has the table.
import AmikaCore
import Foundation

/// One line of what a device did, for the scenario's timeline (JSON, one object per line on stdout).
nonisolated(unsafe) var emitted: [[String: Any]] = []

@MainActor func emit(_ device: String, _ kind: String, at now: Date, _ fields: [String: Any] = [:]) {
    var line = fields
    line["t"] = "event"
    line["device"] = device
    line["kind"] = kind
    line["at"] = now.timeIntervalSince1970
    emitted.append(line)
}

/// WatchConnectivity, modelled: the message as the dictionary WCSession carries, decoded again on the other side.
/// A message AmikaCore cannot read back is a contract break between the two apps and stops the run.
func overWC(_ message: WCMessage) throws -> WCMessage {
    guard let arrived = WCMessage(dictionary: message.dictionary()) else { throw Failure("WCMessage did not survive its own dictionary") }
    if case .unknown = arrived { throw Failure("WCMessage arrived as unknown") }
    return arrived
}

struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ text: String) { description = text }
}

@MainActor final class Watch {
    var settings = AmikaSettings()
    var talk = TalkMachine()
    var ledger = MomentLedger()
    var askIds = MomentAskIds()
    var mute: HourlyMute?
    var clips: [HourlyClipMeta] = []
    var clipFiles: [String: Data] = [:]
    var digest: DigestPush?
    var digestAt: Date?
    var charging = false
    var lastLook = ""
    var lastSaid = ""
    var handledDeleteIds: Set<String> = []
    var banner = ""
    /// Wrist part 4: reminders booked as local notifications (ReminderBooking on the real Watch).
    var reminders: [ReminderNotification] = []

    /// AmikaWatch WatchViewModel.wipeThisWatch + HourlyScheduler.wipe + MomentsWatch.wipe.
    func wipe() {
        settings = AmikaSettings()
        talk = TalkMachine()
        ledger = MomentLedger()
        askIds = MomentAskIds()
        mute = nil
        clips = []
        clipFiles = [:]
        digest = nil
        digestAt = nil
        lastLook = ""
        lastSaid = ""
        banner = ""
        reminders = []
    }

    /// Every string this Watch still holds (the leak scan after Delete All reads it).
    func held() -> [String] {
        var out = [lastLook, lastSaid, banner] + clips.map(\.text) + reminders.map(\.body)
        if let digest { out += digest.items.flatMap { [$0.senderName, $0.senderEmail, $0.subject, $0.snippet, $0.suggestedReply ?? ""] } + [digest.summary] }
        return out.filter { !$0.isEmpty }
    }
}

@MainActor final class Phone {
    var settings = AmikaSettings()
    var sync = BridgeSettingsSync()
    var lite = LiteSwitch()
    var liteBudget = LiteBudget()
    var liteHistory = LiteHistory()
    var cursor = AlertsCursor()
    var digest: DigestResponse?
    var digestConfirmedAt: Date?
    var lastReport: WatchStateReport?
    var clips: [HourlyClipMeta] = []
    var lastLook = ""
    var chat: [String] = []
    var notifications: [String] = []
    var wipeStartedAt: Date?

    /// AmikaPhone PhoneModel.wipeThisPhone (+ wipeLite, HourlyClipRenderer.wipe, AlertsFetcher.wipe).
    func wipe() {
        settings = AmikaSettings()
        sync = BridgeSettingsSync()
        lite = LiteSwitch()
        liteBudget = LiteBudget()
        liteHistory.wipe()
        cursor = AlertsCursor()
        digest = nil
        digestConfirmedAt = nil
        lastReport = nil
        clips = []
        lastLook = ""
        chat = []
        notifications = []
    }

    func held() -> [String] {
        var out = [lastLook] + chat + notifications + clips.map(\.text)
        if let digest { out += digest.items.flatMap { [$0.senderName, $0.senderEmail, $0.subject, $0.snippet, $0.suggestedReply ?? ""] } + [digest.summary] }
        return out.filter { !$0.isEmpty }
    }
}
