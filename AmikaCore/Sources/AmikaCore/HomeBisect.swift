import Foundation

/// A test-only switch that hides one section of the iPhone Home, to find which section holds a text Apple's
/// text-clipped audit reports with no element (CI runs 47385559777 and 47417221050, at homeInput, accessibilityXXXL).
/// Honoured only with UITestIsolation's `-AmikaUITest`; a real launch never hides anything.
public enum HomeBisect {
    public static let argument = "-AmikaHideHomeSection"
    /// Home's sections, top to bottom: the Demo Mode banner, the greeting header, the chat lines over her, Talk /
    /// Look / Chat history, the composer, the status chips, approvals, jobs (Sparks), the helpers' status, Our Story.
    public static let sections = ["banner", "header", "lines", "actions", "composer", "chips", "approvals", "sparks",
                                  "helpers", "journal", "habits"]

    /// The hidden section named after the argument, or nil (not a UI test, no argument, or an unknown name).
    public static func hidden(arguments: [String]) -> String? {
        guard UITestIsolation.isolated(arguments: arguments),
              let index = arguments.firstIndex(of: argument), index + 1 < arguments.count else { return nil }
        let name = arguments[index + 1]
        return sections.contains(name) ? name : nil
    }

    public static func hides(_ section: String, arguments: [String]) -> Bool {
        hidden(arguments: arguments) == section
    }
}
