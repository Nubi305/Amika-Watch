import Foundation
import Testing
@testable import AmikaCore

@Suite("Error matrix (spec 16.10, 22.5)")
struct ErrorMatrixTests {
    /// The spec's rows as written: failure -> (Watch shows, Phone shows, Bridge logs).
    let spec: [AmikaFailure: (watch: String?, phone: String?, log: String?)] = [
        .watchBluetoothDisconnected: ("iPhone not connected", "Watch not connected", nil),
        .iPhoneWiFiOff: ("No internet", "No internet", nil),
        .bridgeDown: ("Bridge offline", "Bridge offline - Check Mac is on", nil),
        .openAmikaDown: ("Amika is sleeping", "OpenAmika down - Restart OpenAmika", "OpenAmika 503"),
        .gmailAuthExpired: ("Gmail disconnected", "Gmail disconnected - Reconnect", "Gmail 401"),
        .outlookAuthExpired: ("Outlook disconnected", "Outlook disconnected - Reconnect", "Graph 401"),
        .cameraDenied: ("Camera not allowed", "Camera denied - Open Settings", nil),
        .micDenied: ("Mic not allowed", "Mic denied", nil),
        .healthDenied: (nil, "Health denied - Enable in Health app", nil),
        .speechToTextFailed: ("I didn't catch that - try again", "I didn't catch that - try again", "STT low confidence"),
        .textToSpeechFailed: ("Tap to replay audio", "Tap to replay audio", "TTS 500"),
        .photoTooDark: ("It's too dark to see", "It's too dark to see", "Vision dark"),
        .bridgeAuthFailed: ("Bridge auth failed - Check API key", "Bridge auth failed - Check API key", "401"),
        .watchStorageFull: ("Storage full - clearing old digest", nil, nil),
        .pcAsleep: ("Mac asleep - Wake Mac to talk to Amika", "Mac asleep - Wake Mac to talk to Amika", nil),
        .wcSessionNotActivated: ("Watch not paired - Check iPhone", nil, nil),
        .iPhoneNotReachable: ("iPhone not reachable - Open iPhone app", nil, nil),
        .messageTooLarge: ("Message too large - Retrying", nil, nil),
        .replyTimeout: ("Amika is taking too long - Try again", nil, nil),
        .watchBackgroundedMidTalk: (nil, nil, nil),
        .phoneAppKilled: ("Open iPhone app to reconnect", nil, nil),
        .noAudioReceived: ("Couldn't hear you - Try again", nil, nil),  // spec 22.2 step 6
    ]

    @Test func everyRowOfBothTablesExists() {
        #expect(AmikaFailure.allCases.count == 22 && spec.count == 22)
        let rows = ErrorMatrix.rows
        #expect(rows.map(\.failure) == AmikaFailure.allCases)
        #expect(rows.filter { $0.section == "16.10" }.count == 15 && rows.filter { $0.section == "22.5" }.count == 6)
        #expect(rows.filter { $0.section == "22.2" }.map(\.failure) == [.noAudioReceived])
        for row in rows {
            let expected = spec[row.failure]
            #expect(expected != nil, "\(row.failure) is not in the spec table")
            #expect(row.watchText == expected?.watch, "\(row.failure) Watch text")
            #expect(row.phoneText == expected?.phone, "\(row.failure) Phone text")
            #expect(row.bridgeLog == expected?.log, "\(row.failure) Bridge log")
        }
    }

    @Test func noSilentFailures() {
        for row in ErrorMatrix.rows {
            #expect(!row.recovery.isEmpty, "\(row.failure) has a next action")
            #expect(row.watchText != nil || row.phoneText != nil || row.phoneDoes != nil, "\(row.failure) shows or does something")
        }
        #expect(ErrorMatrix.spinnerTimeout == 10)
    }

    @Test func spokenAndButtonsAsInTheSpec() {
        #expect(ErrorMatrix.rows.filter(\.spokenOnWatch).map(\.failure) == [.cameraDenied, .photoTooDark])
        #expect(ErrorMatrix.row(.gmailAuthExpired).phoneButton == "Reconnect" && ErrorMatrix.row(.cameraDenied).phoneButton == "Open Settings")
        #expect(ErrorMatrix.row(.bridgeAuthFailed).phoneButton == "Open Settings" && ErrorMatrix.row(.micDenied).watchButton == "Type instead")
        #expect(ErrorMatrix.row(.watchBackgroundedMidTalk).recovery == "Haptic + notification when reply arrives")
        #expect(ErrorMatrix.row(.messageTooLarge).phoneDoes == "Log warning" && ErrorMatrix.row(.replyTimeout).phoneDoes == "Log timeout")
    }

    @Test func theLastDigestsAgeGoesWhereTheSpecPutsIt() {
        #expect(ErrorMatrix.row(.iPhoneWiFiOff).watchMessage(lastDigestAge: "1h") == "No internet - last digest 1h ago")
        #expect(ErrorMatrix.row(.bridgeDown).watchMessage(lastDigestAge: "1h") == "Bridge offline - last digest 1h ago")
        #expect(ErrorMatrix.row(.bridgeDown).watchMessage(lastDigestAge: nil) == "Bridge offline")
        #expect(ErrorMatrix.row(.pcAsleep).watchMessage(lastDigestAge: "1h") == "Mac asleep - Wake Mac to talk to Amika")
        #expect(ErrorMatrix.row(.healthDenied).watchMessage(lastDigestAge: "1h") == nil, "Health denied: feature off, no error")
    }

    @Test func retryPolicies() {
        let bridge = ErrorMatrix.row(.bridgeDown).retry
        #expect((0..<7).map { bridge.delay(attempt: $0) } == [300, 600, 1200, 2400, 3600, 3600, 3600])
        #expect(FailureRetry.every(seconds: 60, backoff: false, cap: 60).delay(attempt: 5) == 60)
        #expect(ErrorMatrix.row(.iPhoneNotReachable).retry == .onceWhenReachable)
        #expect(ErrorMatrix.row(.messageTooLarge).retry == .chunkAndRetry)
        #expect(ErrorMatrix.row(.replyTimeout).retry == .userTaps && ErrorMatrix.row(.wcSessionNotActivated).retry == .none)
        #expect(ErrorMatrix.row(.phoneAppKilled).retry == .whenReconnected && ErrorMatrix.row(.watchBluetoothDisconnected).retry == .whenReconnected)
        #expect(ErrorMatrix.rows.filter { $0.retry != .none }.allSatisfy { $0.retry.delay(attempt: 0) == nil || $0.failure == .bridgeDown })
        #expect(!FailureRetry.none.allowsManualRetry && FailureRetry.userTaps.allowsManualRetry)
    }

    @Test func clientAndTalkErrorsMapToRows() {
        #expect(ErrorMatrix.failure(for: BridgeError.unauthorized) == .bridgeAuthFailed)
        #expect(ErrorMatrix.failure(for: BridgeError.rateLimited) == .bridgeAuthFailed)
        #expect(ErrorMatrix.failure(for: BridgeError.unreachable("x")) == .bridgeDown)
        #expect(ErrorMatrix.failure(for: BridgeError.badStatus(503)) == .openAmikaDown)
        #expect(ErrorMatrix.failure(for: BridgeError.badStatus(500)) == .bridgeDown)
        #expect(ErrorMatrix.failure(for: BridgeError.insecureURL("x")) == nil)
        #expect(ErrorMatrix.failure(for: TalkFailure.watchNotPaired) == .wcSessionNotActivated)
        #expect(ErrorMatrix.failure(for: TalkFailure.tooSlow) == .replyTimeout)
        #expect(ErrorMatrix.failure(for: TalkFailure.micDenied) == .micDenied)
        #expect(ErrorMatrix.failure(for: TalkFailure.bridge("x")) == nil)
    }

    /// Texts that already live elsewhere must not drift from the matrix.
    @Test func existingMessagesAgreeWithTheMatrix() {
        #expect(TalkFailure.watchNotPaired.message == ErrorMatrix.row(.wcSessionNotActivated).watchText)
        #expect(TalkFailure.tooSlow.message == ErrorMatrix.row(.replyTimeout).watchText)
        #expect(BridgeError.unauthorized.userMessage == ErrorMatrix.row(.bridgeAuthFailed).phoneText)
        #expect(BridgeError.unreachable("x").userMessage == ErrorMatrix.row(.bridgeDown).phoneText)
        #expect(TalkFailure.micDenied.message.hasPrefix(ErrorMatrix.row(.micDenied).watchText!))
        #expect(TalkFailure.iPhoneNotReachable.message.hasPrefix(ErrorMatrix.row(.watchBluetoothDisconnected).watchText!))
        // No audio at all (spec 22.2) and noisy audio (spec 16.10) are two rows with two texts, both checked.
        #expect(ErrorMatrix.failure(for: .didNotHear) == .noAudioReceived)
        #expect(TalkFailure.didNotHear.message == ErrorMatrix.row(.noAudioReceived).watchText)
        #expect(TalkFailure.didNotHear.message != ErrorMatrix.row(.speechToTextFailed).watchText)
    }

    @Test func everyTalkFailureWithAMatrixRowShowsThatRowsText() {
        let failures: [TalkFailure] = [.iPhoneNotReachable, .watchNotPaired, .micDenied, .didNotHear, .tooSlow, .bridge("x")]
        for failure in failures {
            guard let row = ErrorMatrix.failure(for: failure).map(ErrorMatrix.row), let watch = row.watchText else { continue }
            #expect(failure.message.hasPrefix(watch), "\(failure): \(failure.message) vs \(watch)")
        }
    }
}

@Suite("Accessibility labels (spec 16.9)")
struct AccessibilityTextTests {
    let now = at(2026, 12, 1, 15)

    @Test func everyWatchControlHasALabel() {
        let item = m3Item("1", "Sarah Lee", .needsReply, snippet: "Still on?", receivedAt: "2026-12-01T14:25:00-05:00")
        let rich = AccessibilityContext(needsReply: 2, talk: .listening(startedAt: 0), avatar: .talking, filter: .needsReply,
                                        item: item, suggestion: "Yes, 7 works.", digestUpdatedAt: now.addingTimeInterval(-3600), now: now)
        for control in WatchControl.allCases {
            for context in [AccessibilityContext(now: now), rich] {
                let label = AccessibilityText.label(control, context)
                #expect(!label.trimmingCharacters(in: .whitespaces).isEmpty, "\(control)")
            }
        }
        #expect(WatchControl.allCases.count == 29)  // 24 (M3) + 5 v1.5 interaction controls
    }

    @Test func theSpecsExamples() {
        #expect(AccessibilityText.label(.talk) == "Talk, double-tap to talk to Amika")
        // clock-lint: no digest time is given, so the clock is not read
        #expect(AccessibilityText.label(.digest, AccessibilityContext(needsReply: 2)) == "Digest, 2 need reply")
        #expect(AccessibilityText.label(.look) == "Look, double-tap to let Amika see")
        #expect(AccessibilityText.label(.settings) == "Settings")
    }

    @Test func labelsFollowCountsAndState() {
        #expect(AccessibilityText.digestButton(needsReply: 1) == "Digest, 1 needs reply")
        #expect(AccessibilityText.digestButton(needsReply: 0) == "Digest, all caught up")
        #expect(AccessibilityText.label(.talk, AccessibilityContext(talk: .listening(startedAt: 0))) == "Stop listening, double-tap to send")
        #expect(AccessibilityText.label(.avatar, AccessibilityContext(avatar: .thinking)) == "Amika, thinking, double-tap to talk to Amika")
        #expect(AccessibilityText.label(.digestFilter, AccessibilityContext(filter: .waiting)) == "Show, Waiting")
        #expect(AccessibilityText.label(.digestRefresh, AccessibilityContext(digestUpdatedAt: now.addingTimeInterval(-7200), now: now))
                == "Refresh digest, updated 2 hours ago")
        #expect(AccessibilityText.label(.suggestedReply, AccessibilityContext(suggestion: "On my way")) == "Suggested reply: On my way")
    }

    @Test func aRowSaysItsStatusInWordsFirst() {
        let item = m3Item("1", "Sarah Lee", .needsReply, snippet: "Are we still on?", receivedAt: "2026-12-01T14:25:00-05:00")
        #expect(AccessibilityText.digestRow(item, now: now) == "Needs reply, Sarah Lee, Gmail, 35 minutes ago: Are we still on?")
        let waiting = m3Item("2", "Mike Chen", .waiting, snippet: "", source: .outlook)
        #expect(AccessibilityText.digestRow(waiting, now: now) == "Waiting, Mike Chen, Outlook")
        for urgency in Urgency.allCases { #expect(!AccessibilityText.statusName(urgency).isEmpty) }
    }

    @Test func complicationLabelIsCountAndNamesOnly() {
        let digest = ComplicationDigest(digestId: "d", needsReplyCount: 2, names: ["Sarah Lee", "Mike Chen"], receivedAt: now)
        let entries = ComplicationTimeline.build(now: now, digest: digest, calendar: newYork(), clock: .twelve).entries
        #expect(AccessibilityText.complication(entries[0]) == "Amika, 2 need reply: Sarah, Mike, 3pm")
        let five = entries.first { $0.hourLabel == "5pm" }
        #expect(five.map(AccessibilityText.complication) == "Amika, 2 need reply: Sarah, Mike, 5pm, updated 2h ago")
        let none = ComplicationTimeline.build(now: now, digest: nil, calendar: newYork(), clock: .twelve).entries[0]
        #expect(AccessibilityText.complication(none) == "Amika, no digest yet")
        let one = ComplicationDigest(digestId: "e", needsReplyCount: 1, names: ["Ana Ruiz"], receivedAt: now)
        #expect(AccessibilityText.complication(ComplicationTimeline.snapshot(now: now, digest: one, isPreview: false,
                                                                            calendar: newYork(), clock: .twelve))
                == "Amika, 1 needs reply: Ana, 3pm")
    }

    @Test func spokenAges() {
        let cases: [(TimeInterval, String)] = [(10, "just now"), (60, "1 minute ago"), (300, "5 minutes ago"), (3600, "1 hour ago"),
                                               (7200, "2 hours ago"), (86_400, "1 day ago"), (3 * 86_400, "3 days ago"), (-50, "just now")]
        for (seconds, text) in cases { #expect(AccessibilityText.spokenAgo(now.addingTimeInterval(-seconds), now: now) == text) }
    }

    @Test func hapticForEveryEventAsInSpec19_2() {
        let expected: [HapticEvent: HapticKind] = [.hourly: .notification, .newNeedsReply: .alert, .sent: .success,
                                                   .error: .failure, .talkStart: .click, .lookSuccess: .success]
        #expect(HapticEvent.allCases.count == expected.count)
        for event in HapticEvent.allCases { #expect(event.kind == expected[event] && event.haptic(settings: AmikaSettings()) == event.kind) }
        var off = AmikaSettings()
        off.haptics = false
        #expect(HapticEvent.allCases.allSatisfy { $0.haptic(settings: off) == nil })
    }
}
