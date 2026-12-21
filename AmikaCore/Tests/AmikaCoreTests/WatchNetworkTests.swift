import Foundation
import Testing
@testable import AmikaCore

// watch-link step 4: the Watch's network path, against Apple's TN3135 (docs/WATCH_NETWORK.md). The app targets do not
// build on Linux (D-07), so the Watch app's sources are checked as text; macOS CI compiles the same files.
@Suite("Watch network: TN3135 holds, and the Watch's own path is read honestly")
struct WatchNetworkTests {
    @Test func lowLevelNetworkingOnlyWhereTN3135AllowsIt() {
        #expect(!WatchNetworkRule.lowLevelAllowed(simulator: false))
        #expect(WatchNetworkRule.lowLevelAllowed(simulator: true))  // the simulator never enforces it
        #expect(WatchNetworkRule.lowLevelAllowed(simulator: false, longFormAudio: true))
        #expect(WatchNetworkRule.lowLevelAllowed(simulator: false, voipCall: true))
        #expect(WatchNetworkRule.lowLevelAllowed(simulator: false, deviceDiscovery: true))
        // Amika's Talk is none of those, so on a real Watch the path monitor's reading is not to be trusted.
        #expect(!WatchNetworkRule.pathReadable(simulator: false))
        #expect(WatchNetworkRule.pathReadable(simulator: true))
    }

    @Test func anUnsatisfiedPathThatCannotBeReadSaysNothing() {
        let off = NetworkPathSnapshot(satisfied: false)
        #expect(WatchOwnPath.of(off, readable: true) == WatchOwnPath.none)
        #expect(WatchOwnPath.of(off, readable: false) == .unknown)
        // A satisfied path is real wherever it is seen (TN3135 never shows one that is not there).
        for readable in [true, false] {
            #expect(WatchOwnPath.of(NetworkPathSnapshot(satisfied: true, cellular: true), readable: readable) == .ownCellular)
            #expect(WatchOwnPath.of(NetworkPathSnapshot(satisfied: true, wifi: true), readable: readable) == .ownWiFi)
            #expect(WatchOwnPath.of(NetworkPathSnapshot(satisfied: true, other: true), readable: readable) == .viaPhone)
        }
    }

    @Test func aRealWatchAwayFromItsIPhoneSaysOnlyWhatItKnows() {
        // On a real Watch the monitor stays unsatisfied, so "iPhone far" and "iPhone off" cannot be told apart from
        // "not connected": the banner says the one thing it knows, and never that the iPhone is far or off.
        var i = WatchLinkInputs()
        i.iPhoneReachable = false
        i.ownPath = WatchOwnPath.of(NetworkPathSnapshot(satisfied: false), readable: WatchNetworkRule.pathReadable(simulator: false))
        #expect(WatchLinkText.banner(i) == "iPhone not connected")
    }

    @Test func theWatchAppUsesNoLowLevelNetworking() throws {
        var hits: [String] = []
        for (path, text) in DeleteAllTests.appSources() where path.hasPrefix("AmikaWatch/") || path.hasPrefix("Shared/") {
            for (index, line) in text.components(separatedBy: "\n").enumerated() {
                let code = line.trimmingCharacters(in: .whitespaces)
                guard !code.hasPrefix("//"), !code.hasPrefix("///") else { continue }
                for banned in WatchNetworkRule.bannedInWatchApp where code.contains(banned) {
                    hits.append("\(path):\(index + 1) \(banned)")
                }
            }
        }
        #expect(hits.isEmpty, "TN3135: low-level networking fails on a real Watch outside audio streaming or a call: \(hits)")
    }

    @Test func theWatchReadsItsPathThroughTheRule() throws {
        let text = try ResilienceAuditTests.source("AmikaWatch/Services/WatchResilience.swift")
        #expect(text.contains("WatchOwnPath.of(path, readable: WatchNetworkRule.pathReadable("))
        #expect(!text.contains("WatchOwnPath.of(path)"))
    }

    @Test func theScanWouldCatchEachBannedCall() {
        // The scan's words match the calls as written in Swift.
        let samples = ["let c = NWConnection(host: h, port: p, using: .tcp)", "session.webSocketTask(with: url)",
                       "let fd = socket(AF_INET, SOCK_STREAM, 0)", "session.streamTask(withHostName: h, port: 80)"]
        for sample in samples {
            #expect(WatchNetworkRule.bannedInWatchApp.contains { sample.contains($0) }, "\(sample)")
        }
    }
}
