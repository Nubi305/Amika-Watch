// her-morning step 4: her visit to the Lock Screen (AmikaCore LockVisit), shared by the iPhone app, which schedules and
// ends it, and the AmikaWidgets extension, which draws it. Local only (D-005): no push.
#if os(iOS)
import ActivityKit
import Foundation

struct LockVisitAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var text: String
    }
    /// The gate's id for it, and when it starts.
    var visitId: String
    var start: Date
}
#endif
