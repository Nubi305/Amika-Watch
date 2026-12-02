// Amika Pet on the iPhone: the Home stage's state, the iPhone widgets' snapshot, and the Live Activity that runs during
// Talk and while helper jobs run (steal list #7, #19). When to start/update/end is AmikaCore PetActivityPlan (tested).
import ActivityKit
import Foundation
import WidgetKit
import AmikaCore

extension PhoneModel {
    var petState: PetState {
        if let forced = PetDebug.forcedState { return forced }
        _ = petClock
        let now = Date()
        return PetState.derive(talk: petTalk, jobs: petJobs, approvals: petApprovals,
                               quietHours: settings.quietHours.contains(now, calendar: .current), lastOutcome: petOutcome, now: now)
    }

    /// The relay saw Talk move to a new phase (Watch audio arriving, waiting on the Bridge, her reply going out).
    /// `mood`: the reply's avatar_state, which the Bridge derives from OpenAmika's emotion (M4); it sets happy/sad after.
    func petTalkChanged(_ phase: PetTalkPhase, mood: AvatarState = .talking, speakingFor seconds: TimeInterval = 0) {
        petTalk = phase
        publishPet()
        guard phase == .talking else { return }
        // The Watch plays the reply; the iPhone knows only its length. End the turn when it should be over.
        let turn = UUID()
        petTurn = turn
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1.5, seconds)))
            guard let self, self.petTurn == turn else { return }
            self.petTalk = .none
            self.petOutcome = PetOutcome.after(reply: mood, at: Date())
            self.publishPet()
            try? await Task.sleep(for: .seconds(PetState.outcomeWindow))
            self.petClock = Date()
            self.publishPet()
        }
    }

    /// Writes the widget snapshot and moves the Live Activity along.
    func publishPet() {
        let now = Date()
        let push = digest.map { DigestPush(id: "pet", digest: $0, timestamp: now.timeIntervalSince1970) }
        let snapshot = PetSnapshot(state: petState, digest: push.map { ComplicationDigest(push: $0, receivedAt: petDigestAt) },
                                   approvals: petApprovals, updatedAt: now)
        PetStore.write(snapshot, quietHours: settings.quietHours)
        if petReloadGuard.shouldReload(digestId: snapshot.reloadKey, timeZone: .current, clock: .preferred(), now: now) {
            WidgetCenter.shared.reloadTimelines(ofKind: PetStore.widgetKind)
        }
        updateLiveActivity(now: now)
    }

    nonisolated private static func liveActivity(_ id: String) -> Activity<AmikaPetAttributes>? {
        Activity<AmikaPetAttributes>.activities.first { $0.id == id }
    }

    private func updateLiveActivity(now: Date) {
        guard PetDebug.forcedState == nil, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let action = PetActivityPlan.next(active: petActivityContent, talk: petTalk, jobs: petJobs, approvals: petApprovals,
                                          quietHours: settings.quietHours.contains(now, calendar: .current),
                                          lastOutcome: petOutcome, now: now)
        switch action {
        case .start(let content):
            do {
                petActivity = try Activity.request(attributes: AmikaPetAttributes(startedAt: now),
                                                   content: ActivityContent(state: content, staleDate: now.addingTimeInterval(15 * 60)))
                petActivityContent = content
            } catch {
                petActivity = nil  // Live Activities off or over the system limit: the app works without one.
            }
        case .update(let content):
            petActivityContent = content
            guard let activity = petActivity else { return }
            // Activity is not Sendable: pass its id and look it up inside the task (Swift 6 strict concurrency).
            let id = activity.id
            Task.detached {
                await Self.liveActivity(id)?.update(ActivityContent(state: content, staleDate: Date().addingTimeInterval(15 * 60)))
            }
        case .end(let content):
            petActivityContent = nil
            guard let activity = petActivity else { return }
            petActivity = nil
            let id = activity.id
            Task.detached {
                await Self.liveActivity(id)?.end(ActivityContent(state: content, staleDate: nil), dismissalPolicy: .immediate)
            }
        case .nothing:
            break
        }
    }
}
