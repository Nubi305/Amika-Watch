// Written on Linux (docs/DECISIONS.md D-07); compiled and UI-tested by the macOS CI.
import Foundation
import Observation
import AmikaCore

/// The Watch's one crisis card (AmikaCore WristCard holds the rule: what keeps it up and what takes it down). Her
/// replies, late flags, Quick Ideas and errands all raise it here; Home and Talk show it.
@MainActor
@Observable
final class WristCardStore {
    static let shared = WristCardStore()

    private(set) var card: WristCard
    @ObservationIgnored private let defaults: UserDefaults
    /// UI tests start with no card and keep none.
    @ObservationIgnored private let keeps = !ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        card = keeps ? WristCard.load(defaults) : WristCard()
    }

    var care: CareNotice? { card.care }

    func after(_ moment: WristCard.Moment) {
        var next = card
        next.after(moment)
        if case .flagged = moment { MomentsWatch.shared.careShown() }  // her-morning: tonight's wind-down stays quiet
        guard next != card else { return }
        let wentDown = card.care != nil && next.care == nil
        let changed = card.care != next.care
        card = next
        if changed { AliveCareSource.refresh() }  // her caring picture goes up and down with the card (one-look)
        if keeps { next.save(defaults) }
        if wentDown { IdeaStore.shared.clearCare() }  // the Quick Idea screen shows the same card
    }
}
