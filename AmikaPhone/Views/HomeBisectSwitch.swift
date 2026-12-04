// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
import Foundation
import AmikaCore

extension HomeBisect {
    /// True when a UI test launch hides this Home section (AmikaCore HomeBisect; never on a real launch).
    static func hides(_ section: String) -> Bool {
        hides(section, arguments: ProcessInfo.processInfo.arguments)
    }
}
