// reach step 3 (the lead's ruling, 2026-12-24): the button under her places answer. "Open in Maps" opens Apple Maps
// with the way to the place her line named (MKMapItem.openInMaps with the directions mode; it returns whether Maps
// opened, Apple's docs); "Open Settings" opens Amika's page in the iPhone's Settings when iOS has not allowed her their
// location. Their tap is the only thing in the app that opens either: PhoneReach leaves the button (ReachButton) and
// opens nothing (ReachWiringTests pins both). Under -AmikaUITest the tap opens nothing and shows what would have been
// asked for, so AmikaPhoneUITests/ReachUITests can see it (macOS CI). Not compiled on Linux.
import AmikaCore
import CoreLocation
import MapKit
import SwiftUI
import UIKit

struct ReachButtonRow: View {
    /// The turn of her line (ChatLine.turnId); the button belongs to that line only.
    let turnId: String?
    /// Her line as shown: the button shows only under the answer it came with (ReachButton.belongs).
    let line: String
    @State private var after: String?

    var body: some View {
        if let button = PhoneReach.shared.button(turn: turnId), button.belongs(under: line) {
            Button(button.title) { after = ReachTap.tapped(button) }
                .buttonStyle(.bordered)
                .frame(minHeight: AmikaSpacing.minTap)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(button.label)
                .accessibilityIdentifier(button == .locationSettings ? "reachOpenSettings" : "reachOpenInMaps")
            if let after {
                Text(after).font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("reachTapResult")
            }
        }
    }
}

@MainActor
enum ReachTap {
    /// Their tap. What to show under the button afterwards: nil when Maps or Settings took over.
    static func tapped(_ button: ReachButton) -> String? {
        if ProcessInfo.processInfo.arguments.contains("-AmikaUITest") { return button.askedFor }
        switch button {
        case .maps(let name, let latitude, let longitude, let mode):
            let item = MKMapItem(location: CLLocation(latitude: latitude, longitude: longitude), address: nil)
            item.name = name
            let how = mode == .walk ? MKLaunchOptionsDirectionsModeWalking : mode == .transit ? MKLaunchOptionsDirectionsModeTransit
                : MKLaunchOptionsDirectionsModeDriving
            return item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: how]) ? nil : ReachButton.didNotOpen
        case .locationSettings:
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return ReachButton.didNotOpen }
            UIApplication.shared.open(url)
            return nil
        }
    }
}
