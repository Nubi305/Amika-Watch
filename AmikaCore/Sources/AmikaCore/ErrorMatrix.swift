import Foundation

// Every failure of spec 16.10 (error handling matrix) and 22.5 (WatchConnectivity errors) as data: what the Watch
// shows, what the iPhone shows, what the Bridge logs, how it recovers, and whether and how it retries. One source of
// truth for both apps. Texts are the spec's own words.

public enum AmikaFailure: String, Sendable, Codable, CaseIterable {
    // Spec 16.10
    case watchBluetoothDisconnected, iPhoneWiFiOff, bridgeDown, openAmikaDown, gmailAuthExpired, outlookAuthExpired
    case cameraDenied, micDenied, healthDenied, speechToTextFailed, textToSpeechFailed, photoTooDark, bridgeAuthFailed
    case watchStorageFull, pcAsleep
    // Spec 22.5
    case wcSessionNotActivated, iPhoneNotReachable, messageTooLarge, replyTimeout, watchBackgroundedMidTalk, phoneAppKilled
    // Spec 22.2 step 6: no audio reached the iPhone at all (not the same as speech to text failing on noisy audio).
    case noAudioReceived
}

public enum FailureRetry: Sendable, Equatable {
    /// No retry: the user fixes the cause (a setting, a permission, the PC).
    case none
    /// A button (Retry, Try Again, Reconnect, Replay).
    case userTaps
    /// Automatically when the link comes back (Bluetooth, Wi-Fi, the iPhone app relaunching).
    case whenReconnected
    /// Spec 22.5: "when reachability changes, auto-retry once".
    case onceWhenReachable
    /// Spec 22.5: "auto-chunk + retry".
    case chunkAndRetry
    /// Every `seconds`, doubling up to `cap` with backoff (spec 16.10 Bridge down: "Retry every 5 min, backoff").
    case every(seconds: TimeInterval, backoff: Bool, cap: TimeInterval)

    /// Seconds to wait before automatic attempt `attempt` (0-based); nil when this policy does not retry on a timer.
    public func delay(attempt: Int) -> TimeInterval? {
        guard case .every(let seconds, let backoff, let cap) = self else { return nil }
        guard backoff else { return seconds }
        let factor = pow(2.0, Double(min(max(attempt, 0), 30)))
        return min(seconds * factor, cap)
    }

    /// Whether a "Tap to retry" makes sense (not for a cause only the user can fix, nor a retry loop in Airplane Mode).
    public var allowsManualRetry: Bool {
        switch self {
        case .none, .chunkAndRetry: false
        case .userTaps, .whenReconnected, .onceWhenReachable, .every: true
        }
    }
}

public struct ErrorRow: Sendable, Equatable {
    public var failure: AmikaFailure
    /// "16.10", "22.5" or "22.2".
    public var section: String
    /// What the Watch shows; nil when it shows no error (Health denied: the feature is simply off).
    public var watchText: String?
    /// The Watch adds " - last digest 1h ago" when there is one (spec 16.10 "No internet - last digest 1h ago").
    public var watchMentionsLastDigest: Bool
    /// Amika also says it (spec 16.10 "+ spoken").
    public var spokenOnWatch: Bool
    public var watchButton: String?
    /// What the iPhone shows; nil when it shows nothing.
    public var phoneText: String?
    public var phoneButton: String?
    /// What the iPhone does without showing anything (spec 22.5 "Phone Does": log, keep processing).
    public var phoneDoes: String?
    /// What the Bridge logs (event name, never content: spec 16.12).
    public var bridgeLog: String?
    public var recovery: String
    public var retry: FailureRetry

    /// The Watch's line, with the last digest's age when the row mentions it: "Bridge offline - last digest 1h ago".
    public func watchMessage(lastDigestAge: String?) -> String? {
        guard let watchText else { return nil }
        guard watchMentionsLastDigest, let lastDigestAge else { return watchText }
        return "\(watchText) - last digest \(lastDigestAge) ago"
    }
}

public enum ErrorMatrix {
    /// Spec 16.10: "Every spinner must timeout in 10s."
    public static let spinnerTimeout: TimeInterval = 10

    public static func row(_ failure: AmikaFailure) -> ErrorRow {
        // Every case is listed (the switch is exhaustive), so a new failure cannot be added without its row.
        switch failure {
        case .watchBluetoothDisconnected:
            r(failure, "16.10", watch: "iPhone not connected", watchButton: "Retry", phone: "Watch not connected",
              recovery: "Auto-reconnect when BT back", retry: .whenReconnected)
        case .iPhoneWiFiOff:
            r(failure, "16.10", watch: "No internet", lastDigest: true, phone: "No internet", recovery: "Retry on WiFi back",
              retry: .whenReconnected)
        case .bridgeDown:
            r(failure, "16.10", watch: "Bridge offline", lastDigest: true, phone: "Bridge offline - Check Mac is on",
              recovery: "Retry every 5 min, backoff", retry: .every(seconds: 300, backoff: true, cap: 3600))
        case .openAmikaDown:
            r(failure, "16.10", watch: "Amika is sleeping", phone: "OpenAmika down - Restart OpenAmika", log: "OpenAmika 503",
              recovery: "Bridge returns fallbackText; text fallback shown", retry: .none)
        case .gmailAuthExpired:
            r(failure, "16.10", watch: "Gmail disconnected", phone: "Gmail disconnected - Reconnect", phoneButton: "Reconnect",
              log: "Gmail 401", recovery: "User taps Reconnect", retry: .userTaps)
        case .outlookAuthExpired:
            r(failure, "16.10", watch: "Outlook disconnected", phone: "Outlook disconnected - Reconnect",
              phoneButton: "Reconnect", log: "Graph 401", recovery: "User taps Reconnect", retry: .userTaps)
        case .cameraDenied:
            r(failure, "16.10", watch: "Camera not allowed", spoken: true, phone: "Camera denied - Open Settings",
              phoneButton: "Open Settings", recovery: "User enables in Settings", retry: .none)
        case .micDenied:
            r(failure, "16.10", watch: "Mic not allowed", watchButton: "Type instead", phone: "Mic denied",
              recovery: "User enables, or type instead", retry: .none)
        case .healthDenied:
            r(failure, "16.10", watch: nil, phone: "Health denied - Enable in Health app",
              recovery: "Feature off, app still works", retry: .none)
        case .speechToTextFailed:
            r(failure, "16.10", watch: "I didn't catch that - try again", watchButton: "Retry",
              phone: "I didn't catch that - try again", log: "STT low confidence", recovery: "Retry", retry: .userTaps)
        case .textToSpeechFailed:
            r(failure, "16.10", watch: "Tap to replay audio", watchButton: "Replay", phone: "Tap to replay audio",
              log: "TTS 500", recovery: "Text shown; fallback to AVSpeech", retry: .userTaps)
        case .photoTooDark:
            r(failure, "16.10", watch: "It's too dark to see", spoken: true, phone: "It's too dark to see",
              log: "Vision dark", recovery: "User turns on light, retries", retry: .userTaps)
        case .bridgeAuthFailed:
            r(failure, "16.10", watch: "Bridge auth failed - Check API key", phone: "Bridge auth failed - Check API key",
              phoneButton: "Open Settings", log: "401", recovery: "Fix .env + Keychain", retry: .none)
        case .watchStorageFull:
            r(failure, "16.10", watch: "Storage full - clearing old digest", phone: nil, recovery: "Auto-purge >7 days",
              retry: .none)
        case .pcAsleep:
            r(failure, "16.10", watch: "Mac asleep - Wake Mac to talk to Amika", phone: "Mac asleep - Wake Mac to talk to Amika",
              recovery: "Wake Mac, or use Phone-only mode", retry: .none)
        case .wcSessionNotActivated:
            r(failure, "22.5", watch: "Watch not paired - Check iPhone", phone: nil, phoneDoes: "Log error",
              recovery: "User must re-pair", retry: .none)
        case .iPhoneNotReachable:
            r(failure, "22.5", watch: "iPhone not reachable - Open iPhone app", phone: nil,
              recovery: "Auto-retry once when reachability changes", retry: .onceWhenReachable)
        case .messageTooLarge:
            r(failure, "22.5", watch: "Message too large - Retrying", phone: nil, phoneDoes: "Log warning",
              recovery: "Auto-chunk + retry", retry: .chunkAndRetry)
        case .replyTimeout:
            r(failure, "22.5", watch: "Amika is taking too long - Try again", watchButton: "Try Again", phone: nil,
              phoneDoes: "Log timeout", recovery: "User taps Retry", retry: .userTaps)
        case .watchBackgroundedMidTalk:
            r(failure, "22.5", watch: nil, phone: nil, phoneDoes: "Continue processing",
              recovery: "Haptic + notification when reply arrives", retry: .none)
        case .phoneAppKilled:
            r(failure, "22.5", watch: "Open iPhone app to reconnect", phone: nil,
              recovery: "Auto-reconnect when the iPhone app relaunches", retry: .whenReconnected)
        case .noAudioReceived:
            r(failure, "22.2", watch: "Couldn't hear you - Try again", phone: nil, phoneDoes: "Send talk_timeout to the Watch",
              recovery: "Haptic error; tap Talk again", retry: .userTaps)
        }
    }

    /// All rows, in the spec's order.
    public static var rows: [ErrorRow] { AmikaFailure.allCases.map(row) }

    /// The row for a Bridge client error. nil for an insecure URL: that is a setup message of its own.
    public static func failure(for error: BridgeError) -> AmikaFailure? {
        switch error {
        case .unauthorized, .rateLimited: .bridgeAuthFailed
        case .unreachable, .invalidResponse: .bridgeDown
        case .badStatus(let status): status == 503 ? .openAmikaDown : .bridgeDown
        case .insecureURL: nil
        }
    }

    /// The row for a Talk failure. nil for a Bridge-provided text.
    public static func failure(for talk: TalkFailure) -> AmikaFailure? {
        switch talk {
        case .iPhoneNotReachable: .watchBluetoothDisconnected
        case .watchNotPaired: .wcSessionNotActivated
        case .micDenied: .micDenied
        case .didNotHear: .noAudioReceived
        case .tooSlow: .replyTimeout
        case .micSilent: nil  // watch-real: no row of the spec's matrix; its words are MicFault.message
        case .linkLost: nil  // watch-alive: watch-link's own words (WatchLinkText.gaveUp)
        case .bridge: nil
        }
    }

    private static func r(_ failure: AmikaFailure, _ section: String, watch: String?, lastDigest: Bool = false,
                          spoken: Bool = false, watchButton: String? = nil, phone: String?, phoneButton: String? = nil,
                          phoneDoes: String? = nil, log: String? = nil, recovery: String, retry: FailureRetry) -> ErrorRow {
        ErrorRow(failure: failure, section: section, watchText: watch, watchMentionsLastDigest: lastDigest,
                 spokenOnWatch: spoken, watchButton: watchButton, phoneText: phone, phoneButton: phoneButton,
                 phoneDoes: phoneDoes, bridgeLog: log, recovery: recovery, retry: retry)
    }
}
