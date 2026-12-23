import AmikaCore
import CoreLocation
import Foundation
import MapKit
import WatchKit

// docs/briefs/reach.md step 2: a call, a text or a route they asked Amika for from the wrist. The iPhone in a pocket
// can open nothing, so it hands the Watch what to open (ReachLinkMessage) and the Watch asks them here: the system's
// own confirm for a call or a text (WKApplication.openSystemURL: "the user can choose whether to continue"), Maps
// with the way for a route (MKMapItem.openInMaps). Only a fresh link, and only with Amika in front on the Watch:
// nothing opens by itself later. Whether watchOS fills in a text's words from the link: not verified against Apple's docs.

@MainActor
enum ReachWatch {
    static func open(_ link: ReachLinkMessage) {
        guard link.opens(at: Date().timeIntervalSince1970), WKApplication.shared().applicationState == .active else { return }
        switch link {
        case .call, .message:
            if let url = link.link { WKApplication.shared().openSystemURL(url) }
        case .maps(_, _, let name, let latitude, let longitude, let mode):
            let item = MKMapItem(location: CLLocation(latitude: latitude, longitude: longitude), address: nil)
            item.name = name
            let how = mode == .walk ? MKLaunchOptionsDirectionsModeWalking : mode == .transit ? MKLaunchOptionsDirectionsModeTransit
                : MKLaunchOptionsDirectionsModeDriving
            _ = item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: how])
        }
    }
}
