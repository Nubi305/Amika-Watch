// Amika Pet on the Watch: which state she shows, and the snapshot the complication reads (spec 4.3, 17.7).
import Foundation
import WidgetKit
import AmikaCore

extension WatchViewModel {
    /// What the face on Home and Talk shows. `-AmikaPetState <state>` pins it for screenshots.
    var petState: PetState {
        if let forced = PetDebug.forcedState { return forced }
        _ = petClock  // re-read after the 10 s outcome window ends
        let now = Date()
        return PetState.derive(talk: talk.state, jobs: petJobs, approvals: petApprovals,
                               quietHours: settings.quietHours.contains(now, calendar: .current), lastOutcome: petOutcome, now: now)
    }

    /// Call when Talk, the digest, jobs or approvals change: records how a turn ended and refreshes the complication
    /// (at most 4 reloads an hour, only on a visible change: spec 17.7).
    func publishPet() {
        let now = Date()
        if let outcome = PetOutcome.after(previous: petPreviousTalk, now: talk.state, at: now) {
            petOutcome = outcome
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(PetState.outcomeWindow))
                self?.petClock = Date()
                self?.publishPet()
            }
        }
        petPreviousTalk = PetTalkPhase(talk.state)
        let snapshot = PetSnapshot(state: petState, digest: digest, approvals: petApprovals, updatedAt: now)
        PetStore.write(snapshot, quietHours: settings.quietHours)
        if petReloadGate.shouldReload(snapshot, now: now) {
            WidgetCenter.shared.reloadTimelines(ofKind: PetStore.complicationKind)
        }
    }
}
