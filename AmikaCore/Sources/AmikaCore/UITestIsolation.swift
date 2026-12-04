import Foundation

/// Test isolation for the iPhone's notifications (D-231 when filed; the lead after run 47352586384). UI tests that
/// launch without `-AmikaUITest` (art proof, design, pet, first evening) book her hourly and bedtime notifications
/// and may get permission; those requests stay on the simulator and would drop a banner over the app at :00 in a
/// later test. Probable cause of the moved and covered screens in that run, not shown.
public enum UITestIsolation {
    /// The launch argument every isolated UI-test launch carries (matched exactly, as elsewhere in the app).
    public static let argument = "-AmikaUITest"

    public static func isolated(arguments: [String]) -> Bool { arguments.contains(argument) }

    /// At launch: true = remove every pending and delivered notification request, so none booked by an earlier
    /// launch fires during this one.
    public static func clearsNotificationsAtLaunch(arguments: [String]) -> Bool { isolated(arguments: arguments) }

    /// While the app is open: whether a notification the app would show as a banner is shown. Never under a UI test.
    public static func presentsInForeground(_ wouldShow: Bool, arguments: [String]) -> Bool {
        wouldShow && !isolated(arguments: arguments)
    }
}
