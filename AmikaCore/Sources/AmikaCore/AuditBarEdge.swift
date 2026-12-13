// The one exception the lead allowed for Home's Show all sheet at the largest text size (after Compile 49082925229),
// by geometry only, never by label: a contrast failure on an element whose frame crosses the navigation bar's lower
// edge at audit time (its top above the edge, its bottom below it). The part under the bar is blurred by the system
// bar's fade, and rows about 16 pt apart can't all clear a 145 pt top band (the Settings decision (b) limit).
// Wholly below the edge: not this rule, the failure stands. Wholly above it: not this rule either.
import Foundation

public enum AuditBarEdge {
    /// Within half a point of the edge counts as not crossing (frames land on fractional points).
    public static let slack: Double = 0.5

    /// Whether a frame from `top` to `bottom` crosses the bar's lower edge at `edge` (screen points, y down).
    public static func crosses(top: Double, bottom: Double, edge: Double) -> Bool {
        top < edge - slack && bottom > edge + slack
    }
}
