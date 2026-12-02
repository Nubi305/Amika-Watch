// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import Foundation
import Network
import AmikaCore

/// NWPathMonitor as AmikaCore's plain snapshot (SPEC_STATUS 2.9). The iPhone reads its network from it (No internet,
/// Airplane Mode, cellular, public Wi-Fi); the Watch reads how it is online itself (through the iPhone, or alone).
@MainActor
final class NetworkMonitor {
    static let shared = NetworkMonitor()

    /// The latest path; nil before the first update.
    private(set) var path: NetworkPathSnapshot?
    var onChange: (@MainActor (NetworkPathSnapshot) -> Void)?

    private let monitor = NWPathMonitor()
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        monitor.pathUpdateHandler = { @Sendable [weak self] path in
            let snapshot = NetworkPathSnapshot(satisfied: path.status == .satisfied, wifi: path.usesInterfaceType(.wifi),
                                               cellular: path.usesInterfaceType(.cellular), other: path.usesInterfaceType(.other),
                                               hasAnyInterface: !path.availableInterfaces.isEmpty)
            Task { @MainActor in self?.update(snapshot) }
        }
        monitor.start(queue: DispatchQueue(label: "amika.network"))
    }

    private func update(_ snapshot: NetworkPathSnapshot) {
        // Passed on even when nothing in the snapshot changed: one Wi-Fi swapped for another looks the same here,
        // and the iPhone must check its subnet again (review v15-resilience).
        defer { onChange?(snapshot) }
        guard snapshot != path else { return }
        path = snapshot
        AmikaLog.network.info("path satisfied=\(snapshot.satisfied, privacy: .public) wifi=\(snapshot.wifi, privacy: .public) cellular=\(snapshot.cellular, privacy: .public) other=\(snapshot.other, privacy: .public)")
    }
}
