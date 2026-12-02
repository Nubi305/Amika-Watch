import Foundation

// VoiceOver labels for every Watch control (spec 16.9, 18.9), built from counts and state so they say what the screen
// shows: "Digest, 2 need reply". Also the haptic for each event (spec 16.9 Haptics, 19.2 patterns).

/// Every control on the Watch screens (spec 4.1 screens 1-4, 16.5, 19.2 long-press menu).
public enum WatchControl: String, Sendable, CaseIterable {
    // Home
    case avatar, talk, digest, look, settings
    // Talk
    case stop, replayAudio, talkRetry
    // Digest
    case digestFilter, digestRefresh, digestRow
    // Thread detail and the row's long-press menu
    case dictateReply, suggestedReply, sendReply, confirmSend, cancelSend, markDone, openOnIPhone, muteSender, snoozeThread
    // Look
    case lookNow, lookAtMe, lookTryAgain, lookCancel
    // v1.5 Watch interaction: Home hold-to-talk area, Quick Idea, Send to Phone
    case holdToTalk, quickIdea, quickIdeaField, saveIdea, sendToPhone
}

/// What a label may need to know. Everything is optional, so any control can be described in any state.
public struct AccessibilityContext: Sendable, Equatable {
    public var needsReply: Int
    public var talk: TalkState
    public var avatar: AvatarState
    public var filter: DigestFilter
    public var item: DigestItem?
    public var suggestion: String?
    /// When the digest was received (local clock), for the Refresh label.
    public var digestUpdatedAt: Date?
    public var now: Date

    public init(needsReply: Int = 0, talk: TalkState = .idle, avatar: AvatarState = .idle, filter: DigestFilter = .all,
                item: DigestItem? = nil, suggestion: String? = nil, digestUpdatedAt: Date? = nil, now: Date = Date()) {
        self.needsReply = needsReply
        self.talk = talk
        self.avatar = avatar
        self.filter = filter
        self.item = item
        self.suggestion = suggestion
        self.digestUpdatedAt = digestUpdatedAt
        self.now = now
    }
}

public enum AccessibilityText {
    public static func label(_ control: WatchControl, _ c: AccessibilityContext = AccessibilityContext()) -> String {
        switch control {
        case .avatar: "Amika, \(c.avatar.rawValue), double-tap to talk to Amika"
        case .talk:
            if case .listening = c.talk { "Stop listening, double-tap to send" } else { "Talk, double-tap to talk to Amika" }
        case .digest: digestButton(needsReply: c.needsReply)
        case .look: "Look, double-tap to let Amika see"
        case .settings: "Settings"
        case .stop: "Stop, double-tap to stop Amika speaking"
        case .replayAudio: "Replay audio, double-tap to hear Amika again"
        case .talkRetry: "Retry, double-tap to talk to Amika again"
        case .digestFilter: "Show, \(filterName(c.filter))"
        case .digestRefresh:
            c.digestUpdatedAt.map { "Refresh digest, updated \(spokenAgo($0, now: c.now))" } ?? "Refresh digest"
        case .digestRow: c.item.map { digestRow($0, now: c.now) } ?? "Message"
        case .dictateReply: "Dictate Reply, double-tap to speak your reply"
        case .suggestedReply: c.suggestion.map { "Suggested reply: \($0)" } ?? "Suggested reply"
        case .sendReply: "Send reply"
        case .confirmSend: "Yes, send the reply"
        case .cancelSend: "No, don't send"
        case .markDone: "Mark Done"
        case .openOnIPhone: "Open on iPhone"
        case .muteSender: c.item.map { "Mute Sender, \($0.senderName) never needs a reply again" } ?? "Mute Sender"
        case .snoozeThread: "Snooze, hide for an hour"
        case .lookNow: "Look Now, double-tap to let Amika see"
        case .lookAtMe: "Look at me, Amika uses the iPhone's front camera"
        case .lookTryAgain: "Try Again, double-tap to ask the iPhone again"
        case .lookCancel: "Cancel"
        case .holdToTalk:
            if case .listening = c.talk { "Listening, double-tap to send" } else { "Talk to Amika" }
        case .quickIdea: "Quick Idea"
        case .quickIdeaField: "Say your idea"
        case .saveIdea: "Save Idea"
        case .sendToPhone: "Send to Phone, Amika's answer goes to your iPhone"
        }
    }

    /// Spec 16.9: "Digest, 2 need reply".
    public static func digestButton(needsReply: Int) -> String {
        switch needsReply {
        case ..<1: "Digest, all caught up"
        case 1: "Digest, 1 needs reply"
        default: "Digest, \(needsReply) need reply"
        }
    }

    /// A digest row: the status in words first (never color alone, spec 16.9), then who, where, when, and the
    /// snippet the row shows. "Needs reply, Sarah Lee, Gmail, 35 minutes ago: Are we still on for dinner?"
    public static func digestRow(_ item: DigestItem, now: Date) -> String {
        let when = item.receivedDate.map { ", \(spokenAgo($0, now: now))" } ?? ""
        let snippet = item.snippet.isEmpty ? "" : ": \(item.snippet)"
        return "\(statusName(item.urgency)), \(item.senderName), \(sourceName(item.source))\(when)\(snippet)"
    }

    /// The complication's label: count and first names only, like its text (spec 17.7).
    public static func complication(_ entry: ComplicationEntry) -> String {
        guard let count = entry.needsReplyCount else { return "Amika, no digest yet" }
        var text = count == 0 ? "Amika, all caught up" : "Amika, \(count) need\(count == 1 ? "s" : "") reply"
        if count > 0, !entry.firstNames.isEmpty { text += ": " + entry.firstNames.joined(separator: ", ") }
        text += ", \(entry.hourLabel)"
        if let stale = entry.staleLabel { text += ", updated \(stale)" }
        return text
    }

    /// "just now", "1 minute ago", "5 minutes ago", "2 hours ago", "3 days ago".
    public static func spokenAgo(_ then: Date, now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(then))
        func unit(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s") ago" }
        switch seconds {
        case ..<60: return "just now"
        case ..<3600: return unit(Int(seconds / 60), "minute")
        case ..<86_400: return unit(Int(seconds / 3600), "hour")
        default: return unit(Int(seconds / 86_400), "day")
        }
    }

    public static func statusName(_ urgency: Urgency) -> String {
        switch urgency {
        case .needsReply: "Needs reply"
        case .waiting: "Waiting"
        case .done: "Done"
        case .suspicious: "Suspicious, not read aloud"
        }
    }

    public static func sourceName(_ source: MessageSource) -> String {
        switch source {
        case .gmail: "Gmail"
        case .outlook: "Outlook"
        }
    }

    public static func filterName(_ filter: DigestFilter) -> String {
        switch filter {
        case .all: "All"
        case .needsReply: "Needs Reply"
        case .waiting: "Waiting"
        }
    }
}

/// Spec 16.9 / 19.2: every important event has its haptic; Settings > Haptics off turns them all off.
public enum HapticEvent: String, Sendable, CaseIterable {
    case hourly, newNeedsReply, sent, error, talkStart, lookSuccess

    public var kind: HapticKind {
        switch self {
        case .hourly: .notification
        case .newNeedsReply: .alert
        case .sent, .lookSuccess: .success
        case .error: .failure
        case .talkStart: .click
        }
    }

    /// The haptic to play, or nil with Haptics off.
    public func haptic(settings: AmikaSettings) -> HapticKind? {
        settings.haptics ? kind : nil
    }
}
