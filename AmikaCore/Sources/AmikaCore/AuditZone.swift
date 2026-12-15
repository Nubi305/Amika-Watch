import Foundation

/// The bottom of the clear zone the iPhone audit tests place what they audit in (EasySetupUITests).
/// On a screen with the tab bar: the bar's top less the scroll edge band. Inside a large sheet that covers the tab bar
/// (the lead's ruling (b), after Compile 49596890056: Show all's Mac section ended at y 804 and could not scroll higher,
/// judged against Home's tab bar behind the sheet): the sheet's own floor, the window's bottom less the home indicator,
/// with no band, since nothing sits at the sheet's bottom edge. When a bar is found there, its band applies again.
public enum AuditZone {
    /// The home indicator's height on the probe's iPhone Pro Max simulators.
    public static let homeIndicator: Double = 34

    /// - Parameters:
    ///   - windowBottom: the window's bottom.
    ///   - tabBarTop: the tab bar's top, nil when there is none.
    ///   - band: the scroll edge band above a bar.
    ///   - sheetCoversTabBar: a large sheet is up and the tab bar under it is not hittable.
    ///   - sheetBottomBarTop: the top of a bar found at the sheet's bottom edge, nil when there is none.
    /// - Returns: the screen's floor (what the band sits above) and the zone's bottom.
    public static func bottom(windowBottom: Double, tabBarTop: Double?, band: Double,
                              sheetCoversTabBar: Bool, sheetBottomBarTop: Double?) -> (floor: Double, bottom: Double) {
        if sheetCoversTabBar {
            if let bar = sheetBottomBarTop { return (bar, bar - band) }
            let floor = windowBottom - homeIndicator
            return (floor, floor)
        }
        let floor = tabBarTop ?? windowBottom
        return (floor, floor - band)
    }
}
