import AmikaCore
import Foundation
import UIKit

// docs/briefs/hands-more.md item 1: one of their Shortcuts, opened by name with shortcuts://run-shortcut, only after
// AGENT.md's `shortcuts.run` let it (ask first by default: their yes). iOS tells an app nothing of what a shortcut
// did, or whether one by that name exists, so her line says she opened it, never that it ran. The name and the URL
// are AmikaCore's (HandsShortcuts); nothing is read from the Shortcuts app.

@MainActor
enum PhoneShortcuts {
    /// What she says, as an errand result (HandsShortcuts.result).
    static func result(_ order: ShortcutOrder) async -> HandsErrandResult { HandsShortcuts.result(await line(order)) }

    static func line(_ order: ShortcutOrder) async -> String {
        // No canOpenURL: it answers false for a scheme not listed in LSApplicationQueriesSchemes; open's answer is the truth.
        guard let url = HandsShortcuts.url(order) else { return HandsShortcuts.couldNotOpen }
        // open(_:) is false when iOS would not switch apps (the iPhone locked, the app not in front): said as that.
        switch await Deadline.value(within: AwaitBound.open, { @MainActor () async -> Bool? in await UIApplication.shared.open(url) }) {
        case true?: return HandsShortcuts.opened(order)
        case false?: return HandsShortcuts.couldNotOpen
        case nil: return HandsShortcuts.asked(order)  // review-62: no answer in time; it may still open
        }
    }
}
