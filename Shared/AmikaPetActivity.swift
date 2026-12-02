// The iPhone Live Activity's attributes (steal list #19), shared by the iPhone app (which starts, updates and ends it)
// and the AmikaWidgets extension (which draws it). Local updates only: push updates need APNs, which the free Apple ID
// does not have (decision D-005).
#if os(iOS)
import ActivityKit
import Foundation
import AmikaCore

struct AmikaPetAttributes: ActivityAttributes {
    typealias ContentState = PetActivityContent
    var startedAt: Date
}
#endif
