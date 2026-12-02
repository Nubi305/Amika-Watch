// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Bonjour discovery of the Bridge (spec 17.5: Bonjour first, QR second, manual third). NWBrowser reads the
// `_amika._tcp` TXT record; AmikaCore's BonjourBridge decides what is usable and BridgeDiscovery what to show.
import Foundation
import Network
import AmikaCore

@MainActor
@Observable
final class BridgeBrowser {
    private(set) var discovery: BridgeDiscovery = .searching
    private var found: [BonjourBridge] = []
    private var failed = false
    private var denied = false
    private var startedAt = Date()
    private var browser: NWBrowser?
    private var patienceTask: Task<Void, Never>?

    func start() {
        stop()
        found = []
        failed = false
        denied = false
        startedAt = Date()
        refresh()
        let parameters = NWParameters()
        parameters.includePeerToPeer = false
        let browser = NWBrowser(for: .bonjourWithTXTRecord(type: BonjourBridge.serviceType, domain: nil), using: parameters)
        browser.stateUpdateHandler = { @Sendable [weak self] state in
            let failure: (failed: Bool, denied: Bool)?
            switch state {
            case .failed(let error), .waiting(let error):
                failure = (true, Self.isPolicyDenied(error))
            default:
                failure = nil
            }
            guard let failure else { return }
            Task { @MainActor in
                self?.failed = failure.failed
                self?.denied = failure.denied
                self?.refresh()
            }
        }
        browser.browseResultsChangedHandler = { @Sendable [weak self] results, _ in
            let bridges = results.compactMap { result -> BonjourBridge? in
                guard case .service(let name, _, _, _) = result.endpoint, case .bonjour(let txt) = result.metadata else { return nil }
                return BonjourBridge(serviceName: name, txt: txt.dictionary)
            }
            Task { @MainActor in
                self?.found = bridges
                self?.refresh()
            }
        }
        browser.start(queue: .main)
        self.browser = browser
        patienceTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(BridgeDiscovery.patience))
            self?.refresh()
        }
    }

    func stop() {
        browser?.cancel()
        browser = nil
        patienceTask?.cancel()
        patienceTask = nil
    }

    private func refresh() {
        discovery = BridgeDiscovery.state(found: found, elapsed: Date().timeIntervalSince(startedAt), failed: failed, denied: denied)
    }

    nonisolated private static func isPolicyDenied(_ error: NWError) -> Bool {
        if case .dns(let code) = error { return code == -65570 }  // kDNSServiceErr_PolicyDenied: Local Network refused
        return false
    }
}
