import AmikaCore
import CoreLocation
import Foundation
import MapKit
import SwiftUI
import WatchKit

// docs/briefs/reach.md steps 2 and 3: a call, a text or a place they asked Amika for from the wrist. The iPhone in a
// pocket can open nothing, so it hands the Watch a link (ReachLinkMessage) and the Watch asks them here. A call or a
// text: the system's own confirm (WKApplication.openSystemURL: "the user can choose whether to continue"), only for
// a fresh link and only with Amika in front on the Watch. A place (step 3, the lead's ruling of 2026-12-24): nothing
// opens on receipt. The link is kept for the Open in Maps button under her reply (ReachWatchButton), and Maps opens
// only on their tap of it (MKMapItem.openInMaps, watchOS 2+ in Apple's docs). Whether watchOS fills in a text's
// words from the link: not verified against Apple's docs.

@MainActor
enum ReachWatch {
    /// A link from the iPhone. A call or a text is put to them now, through the system's confirm; a place is handed
    /// back to be kept for the button, and nothing opens.
    static func received(_ link: ReachLinkMessage) -> ReachLinkMessage? {
        guard link.opens(at: Date().timeIntervalSince1970) else { return nil }
        switch link {
        case .call, .message:
            if WKApplication.shared().applicationState == .active, let url = link.link { WKApplication.shared().openSystemURL(url) }
            return nil
        case .maps: return link
        }
    }

    /// Their tap on Open in Maps: the Watch's Maps, with the way to the place. Called from the button alone.
    static func tappedOpenInMaps(_ link: ReachLinkMessage) {
        guard case .maps(_, _, let name, let latitude, let longitude, let mode) = link else { return }
        let item = MKMapItem(location: CLLocation(latitude: latitude, longitude: longitude), address: nil)
        item.name = name
        let how = mode == .walk ? MKLaunchOptionsDirectionsModeWalking : mode == .transit ? MKLaunchOptionsDirectionsModeTransit
            : MKLaunchOptionsDirectionsModeDriving
        _ = item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: how])
    }
}

/// The Open in Maps button under her reply on the Watch, while the place this turn's answer named is kept
/// (WatchViewModel.reachOffer: gone when the next turn begins).
struct ReachWatchButton: View {
    let model: WatchViewModel

    var body: some View {
        if let offer = model.reachOffer, case .maps(_, _, let name, _, _, _) = offer {
            Button(ReachButton.mapsTitle) { ReachWatch.tappedOpenInMaps(offer) }
                .buttonStyle(.bordered)
                .frame(minHeight: AmikaSpacing.minTap)
                .accessibilityLabel(name.isEmpty ? "Open Maps with the way there" : "Open Maps with the way to \(name)")
                .accessibilityIdentifier("reachOpenInMaps")
        }
    }
}
