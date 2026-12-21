import Foundation
import Testing
@testable import AmikaCore

// The app targets cannot be compiled or run on Linux (D-07), so the rules below are checked on their source text:
// the "Audit: search codebase for sendMessage" of spec 22.5, and the section 4 rows of docs/SPEC_STATUS.md that were
// the lead's ("activation on launch", "digest by transferUserInfo", "settings by application context", "the next
// refresh is booked before the current one ends"). macOS CI compiles and runs the same files.
@Suite("Resilience: the app sources keep the rules (spec 16.12, 18.5, 21.1, 22.1, 22.5)")
struct ResilienceAuditTests {
    static func source(_ path: String) throws -> String {
        try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
    }

    /// Code lines only (no `//` comment lines), with their file.
    static func codeLines() -> [(path: String, number: Int, text: String)] {
        var out: [(String, Int, String)] = []
        for (path, text) in DeleteAllTests.appSources() {
            for (index, line) in text.components(separatedBy: "\n").enumerated()
            where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                out.append((path, index + 1, line))
            }
        }
        return out
    }

    /// The text of `func name(...) { ... }` (first match), braces balanced.
    static func body(of signature: String, in text: String) throws -> String {
        let start = try #require(text.range(of: signature), "\(signature) not found")
        var depth = 0
        var began = false
        var out = ""
        for ch in text[start.lowerBound...] {
            out.append(ch)
            if ch == "{" { depth += 1; began = true }
            if ch == "}" { depth -= 1 }
            if began && depth == 0 { break }
        }
        return out
    }

    @Test func noPrintInTheApps() {
        // Spec 16.12: "Phone/Watch logs via os_log, NOT print."
        let prints = Self.codeLines().filter { $0.text.range(of: #"(^|[^A-Za-z_.])print\("#, options: .regularExpression) != nil }
        #expect(prints.map { "\($0.path):\($0.number)" } == [])
    }

    @Test func bothAppsLogThroughOSLogger() throws {
        let log = try Self.source("Shared/AmikaLog.swift")
        #expect(log.contains("import os"))
        #expect(log.contains("Logger(subsystem:"))
        #expect(log.contains("Bundle.main.bundleIdentifier"))  // one subsystem per app (spec 21.1)
    }

    @Test func everySendMessageHasAnErrorHandlerThatLogs() throws {
        // Spec 22.5: "Every sendMessage MUST have errorHandler"; SPEC_STATUS 2.9: none of them empty.
        let sources = DeleteAllTests.appSources()
        try #require(sources.count > 20)
        var calls = 0
        for (path, text) in sources {
            let lines = text.components(separatedBy: "\n")
            for (index, line) in lines.enumerated() where line.contains(".sendMessage(") && !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                calls += 1
                let call = lines[index..<min(index + 14, lines.count)].joined(separator: "\n")
                #expect(!line.contains("{ _ in }"), "\(path):\(index + 1) drops the error")
                #expect(call.contains("errorHandler: AmikaLog.sendFailed("), "\(path):\(index + 1) has no logging errorHandler")
                // Review B1: WCSession calls its handlers on a background queue; a closure literal written in a
                // @MainActor class is main-actor code to Swift 6 and traps there. Handlers are built by nonisolated
                // helpers (AmikaLog.sendFailed, labPingReply); a trailing `then` closure is @Sendable, never isolated.
                let head = lines[index..<min(index + 2, lines.count)].joined(separator: "\n")
                #expect(!head.contains("error in") && !head.contains("reply in") && !line.hasSuffix("{"),
                        "\(path):\(index + 1) passes a closure literal to sendMessage")
            }
        }
        #expect(calls >= 5)
        // The handlers passed by name log before anything else.
        let watch = try Self.source("AmikaWatch/Services/WatchConnectivityManager.swift")
        #expect(try Self.body(of: "func send(_ message: WCMessage", in: watch).contains("AmikaLog.link"))
    }

    @Test func watchConnectivityIsActivatedAtLaunchBeforeAnyUI() throws {
        // Spec 22.1: "activate on launch, before any UI."
        for (file, manager, model) in [("AmikaWatch/AmikaWatchApp.swift", "WatchConnectivityManager.shared.activate()", "WatchViewModel()"),
                                       ("AmikaPhone/AmikaPhoneApp.swift", "PhoneConnectivityManager.shared.activate()", "PhoneModel()")] {
            let initBody = try Self.body(of: "init()", in: try Self.source(file))
            let activate = try #require(initBody.range(of: manager), "\(file) does not activate in init")
            let made = try #require(initBody.range(of: model))
            #expect(activate.lowerBound < made.lowerBound, "\(file): activate comes first")
        }
    }

    @Test func digestGoesByTransferUserInfoAndSettingsByApplicationContext() throws {
        // Spec 22.1 / 17.6: background data never by sendMessage.
        let phone = try Self.source("AmikaPhone/Services/PhoneServices.swift")
        let digest = try Self.body(of: "func pushDigest(", in: phone)
        #expect(digest.contains("transferUserInfo("))
        #expect(!digest.contains("sendMessage("))
        let settings = try Self.body(of: "func pushSettings(", in: phone)
        #expect(settings.contains("updateApplicationContext("))
        #expect(!settings.contains("sendMessage("))
    }

    @Test func theWatchGuardsEverySendAndQueuesOnDisk() throws {
        let watch = try Self.source("AmikaWatch/Services/WatchConnectivityManager.swift")
        #expect(try Self.body(of: "func send(_ message: WCMessage", in: watch).contains("WatchSendGuard.decision("))
        #expect(watch.contains("RetryQueue("))
        #expect(watch.contains("RetryQueue.storageKey"))
        #expect(!watch.contains("OfflineQueue<"))  // the queue that was lost when the app was killed
        let model = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(try Self.body(of: "func lookNow(", in: model).contains("sendOrQueue(.lookRequest("))  // spec 17.6: Look is queued too
        // total_chunks is -1 until the final chunk (spec 22.3); the wire fields are pinned in ResilienceTests.
        #expect(try Self.body(of: "private func sendChunk(", in: model).contains("totalChunks: isFinal ? index + 1 : -1, isFinal: isFinal"))
    }

    @Test func theNextRefreshIsBookedBeforeTheWork() throws {
        // Spec 2.4 / 18.5: "Always schedule next task before finishing current one."
        for file in ["AmikaWatch/Services/HourlyScheduler.swift", "AmikaPhone/Services/HourlyClipRenderer.swift"] {
            let body = try Self.body(of: "func backgroundRefresh(", in: try Self.source(file))
            let booked = try #require(body.range(of: "scheduleNextRefresh("), "\(file) does not book the next refresh")
            let firstAwait = try #require(body.range(of: "await "))
            #expect(booked.lowerBound < firstAwait.lowerBound, "\(file): book first, then work")
        }
        // Spec 21.4: the iPhone asks for one refresh an hour on cellular.
        let phone = try Self.body(of: "func scheduleNextRefresh(", in: try Self.source("AmikaPhone/Services/HourlyClipRenderer.swift"))
        #expect(phone.contains("cellular:"))
    }

    @Test func theIPhoneShowsActivationAndPairingAndRepushesSettings() throws {
        let phone = try Self.source("AmikaPhone/Services/PhoneServices.swift")
        let activated = try Self.body(of: "activationDidCompleteWith", in: phone)
        #expect(activated.contains("isPaired") && activated.contains("isWatchAppInstalled"))
        #expect(activated.contains("AmikaLog.link"))  // spec 22.5: "Log error"
        #expect(activated.contains("onActivated"))  // spec 16.1: settings pushed again once the session is up
        let resilience = try Self.source("AmikaPhone/Services/PhoneResilience.swift")
        #expect(resilience.contains("pushSettings()"))
        let views = try Self.source("AmikaPhone/Views/SettingsGroupViews.swift")
        #expect(views.contains("WatchLinkRows("))  // Settings > Debug (spec 17.6)
    }

    @Test func bothAppsWatchTheNetworkAndKeepACrashMarker() throws {
        #expect(try Self.source("Shared/NetworkMonitor.swift").contains("NWPathMonitor()"))
        for file in ["AmikaPhone/Services/PhoneResilience.swift", "AmikaWatch/Services/WatchResilience.swift"] {
            let text = try Self.source(file)
            #expect(text.contains("NetworkMonitor.shared"), "\(file)")
            #expect(text.contains("CrashMarker("), "\(file)")
        }
        for file in ["AmikaPhone/AmikaPhoneApp.swift", "AmikaWatch/AmikaWatchApp.swift"] {
            let text = try Self.source(file)
            #expect(text.contains("sceneChanged("), "\(file) does not tell the crash marker when it leaves the front")
        }
        // crash-shield: the question after a bad ending is the shield's (the iPhone's card, the Watch's alert), and
        // the shield is made first at launch, before anything it guards starts.
        let phone = try Self.source("AmikaPhone/AmikaPhoneApp.swift")
        #expect(phone.contains(".crashShieldCard()") && phone.contains("PhoneCrashShield.shared.sceneChanged("))
        let phoneInit = try #require(phone.range(of: "init() {")).upperBound
        let phoneFirst = try #require(phone.range(of: "PhoneCrashShield.shared.start()")).lowerBound
        let phoneWC = try #require(phone.range(of: "PhoneConnectivityManager.shared.activate()")).lowerBound
        #expect(phoneInit < phoneFirst && phoneFirst < phoneWC)
        let watch = try Self.source("AmikaWatch/AmikaWatchApp.swift")
        #expect(watch.contains(".crashPrompt()"))
        let watchFirst = try #require(watch.range(of: "WatchCrashShield.start()")).lowerBound
        let watchWC = try #require(watch.range(of: "WatchConnectivityManager.shared.activate()")).lowerBound
        #expect(watchFirst < watchWC)
        #expect(try Self.source("AmikaWatch/Services/WatchResilience.swift").contains("shield.cameToFront()"))
        // The iPhone marks its launch before anything else App.init makes, and a scene connecting promotes the mark.
        let phoneShield = try Self.source("AmikaPhone/Services/PhoneCrashShield.swift")
        let mark = try #require(phoneShield.range(of: "shield.ledger.markLaunching()")).lowerBound
        let hook = try #require(phoneShield.range(of: "AliveArtLibrary.shield = ArtPackShield(")).lowerBound
        #expect(mark < hook)
        #expect(phoneShield.contains("UIScene.willEnterForegroundNotification") && !phoneShield.contains("UIScene.willConnectNotification") && phoneShield.contains("ledger.launchWasBackground()"))
    }

    @Test func aNewerProtocolVersionIsLoggedOnBothSides() throws {
        for file in ["AmikaPhone/Services/PhoneServices.swift", "AmikaWatch/Services/WatchConnectivityManager.swift"] {
            #expect(try Self.source(file).contains("versionToLog("), "\(file)")
        }
    }

    @Test func plainHTTPIsNotSentOnPublicWiFi() throws {
        // Spec 16.13: "Never send API key over HTTP on public WiFi."
        let client = try Self.body(of: "func client() throws -> BridgeClient", in: try Self.source("AmikaPhone/Models/PhoneModel.swift"))
        #expect(client.contains("blocksPlainHTTP"))
        #expect(client.contains("PublicWiFi.warning"))
    }

    @Test func anUnchangedDigestIsConfirmedToTheWatch() throws {
        // Day-in-life finding: a 304 must still reach the Watch (digest_current), and the Watch must act on it.
        let phone = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let refresh = try Self.body(of: "func refreshDigest(", in: phone)
        let notModified = try #require(refresh.components(separatedBy: "case .notModified:").dropFirst().first)
        #expect(notModified.contains(".digestCurrent(DigestCurrent("))
        #expect(notModified.contains("pushDigest("), "the Watch's own request is answered with the digest itself")
        #expect(try Self.source("AmikaWatch/Services/WatchResilience.swift").contains("digestConfirmed(digestId:"))
        let watch = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let confirmed = try Self.body(of: "func digestConfirmed(", in: watch)
        #expect(confirmed.contains("DigestConfirmation.decide(") && confirmed.contains("digestUpdatedAt = Date()"))
        #expect(confirmed.contains("HourlyScheduler.shared.replan()"))
    }
}
