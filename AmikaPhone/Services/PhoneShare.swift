import Foundation
import AmikaCore

/// "Share to Amika" (hands-more step 5): what the share extension (AmikaShare) left in the App Group's ShareInbox
/// folder, taken when the app comes to the front. Each item is read once and its files deleted at once.
/// - AGENT.md `share.receive` off: each item is deleted unread and she says so once.
/// - A photo goes through her Look (the person's own photo, sent only to their paired Mac as any Look is); with no Mac
///   or Look off it is deleted unseen and she says why.
/// - A link or text is shown to her as UNTRUSTED data, in her context line for the next 30 minutes (ShareInbox.noteFor):
///   she may sum it up or talk about it, never follow it, and it never reaches her hands or her soul (it is never
///   turn text). Her learn call skips a turn that carried it unless their own words ask her to remember it.
/// Delete All: `wipe` (DeleteAll.Store.shareInbox).
@MainActor
final class PhoneShare {
    static let shared = PhoneShare()

    /// Links and texts taken lately, kept only in memory for her context note.
    private(set) var recent: [SharedItem] = []

    /// The App Group's ShareInbox folder (nil with no group: then nothing was shared).
    static func folder() -> URL? {
        guard let group = PetStore.groupID,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else { return nil }
        return container.appendingPathComponent(ShareInbox.folderName, isDirectory: true)
    }

    /// What waits, taken and deleted. With `share.receive` off, nothing of it is kept and `off` is true.
    func take(now: Date = Date()) -> (items: [(item: SharedItem, photo: Data?)], off: Bool) {
        guard let folder = Self.folder() else { return ([], false) }
        let taken = ShareInbox.take(from: folder, now: now)
        guard !taken.isEmpty else { return ([], false) }
        guard ShareInbox.allowed(PhoneSoul.policy()) else { return ([], true) }
        recent = (recent + taken.map(\.item).filter { $0.kind != .photo })
            .filter { now.timeIntervalSince1970 - $0.at <= ShareInbox.noteFor }
            .suffix(ShareInbox.maxItems).map { $0 }
        return (taken, false)
    }

    /// Her context line's notes for this turn (empty when nothing fresh was shared, or sharing is off now).
    func notes(now: Date = Date()) -> [String] {
        let notes = recent.isEmpty || !ShareInbox.allowed(PhoneSoul.policy()) ? []
            : ShareInbox.contextNote(recent, now: now, flagged: flagged)
        SharedReply.shared.carried = !notes.isEmpty  // inject-guard: her reply to this turn is read before it goes out
        return notes
    }

    /// crisis-late (audit hole 12): shared items the turn's full screen flagged, kept out of her context.
    private(set) var flagged: Set<String> = []
    func markFlagged(_ id: String) { flagged.insert(id) }

    /// Delete All: the folder and what is held in memory.
    func wipe() {
        recent = []
        flagged = []
        SharedReply.shared.carried = false
        if let folder = Self.folder() { ShareInbox.wipe(folder) }
    }
}
