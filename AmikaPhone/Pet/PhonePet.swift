// Amika Pet on the iPhone: the Home stage's state, the iPhone widgets' snapshot, and the Live Activity that runs during
// Talk and while helper jobs run (steal list #7, #19). When to start/update/end is AmikaCore PetActivityPlan (tested).
import ActivityKit
import Foundation
import WidgetKit
import AmikaCore
import UIKit

extension PhoneModel {
    var petState: PetState {
        petLook(petTalk)
    }

    /// Her state with this turn phase. No happy bounce while care lasts, whatever the last reply's mood was: a clear
    /// turn inside a care episode may end "happy" too (the review of 2026-12-22).
    private func petLook(_ talk: PetTalkPhase) -> PetState {
        if let forced = PetDebug.forcedState { return forced }
        _ = petClock
        let now = Date()
        let state = PetState.derive(talk: talk, jobs: petJobs, approvals: petApprovals,
                                    quietHours: settings.quietHours.contains(now, calendar: .current), lastOutcome: petOutcome, now: now)
        return AliveCareSource.now ? state.inCare : state
    }

    /// Her turn's phase. The iPhone's own Talk too: she listens while it records (it was the Watch's audio only, so she
    /// stood idle while they spoke to her), and thinks from their last word (it is read and screened first) until her
    /// own first one. In care she only stays calm.
    var petTalk: PetTalkPhase {
        guard petPhone.phase == .none else { return petPhone.phase }
        switch wiring.talk.state {
        case .listening: return .listening
        case .thinking:
            let answered = petPhone.token != petTalkToken || !streaming.draftIsEmpty || VoiceMouth.shared.on
            return answered || AliveCareSource.now ? .none : .thinking
        default: return .none
        }
    }

    /// The phase the widgets and the Live Activity show: never the looks that are her face in the app only.
    private var petTalkPublished: PetTalkPhase {
        petFaceOnly && petPhone.phase == .thinking ? .none : petPhone.phase
    }

    /// Watch audio arrived (a new turn, or a barge-in while she speaks).
    func petAudioArrived() {
        guard petPhone.phase != .listening else { return }
        petPhone.audioArrived()
        publishPet()
    }

    /// Crash-hunt: no words of hers after StillThinking.after seconds puts on her thinking look; her first words or
    /// the turn's end take it off (only that look: one a voice turn put on stays). `publish`: a typed turn's look is
    /// her face in the app only (the lead's freeze-root cause 1: the widgets and Live Activity are not moved for it);
    /// a turn from the Watch publishes it, as its other steps do.
    func petStillThinking(_ on: Bool, publish: Bool) {
        if on { petPhone.stillThinking() } else { petPhone.stillThinkingEnded() }
        petFaceOnly = on && !publish  // Home publishes at every change of her state, so not publishing here is not enough
        guard publish else { return }
        publishPet()
    }

    func petWaitingOnBridge() {
        petPhone.waitingOnBridge()
        petFaceOnly = false
        publishPet()
    }

    /// The Watch cancelled the turn (talkInterrupted) or its audio never fully arrived (reassembly timeout).
    func petCancelled() {
        guard petPhone.phase != .none else { return }
        petPhone.cancelled()
        publishPet()
    }

    /// Her reply went out. The Watch plays it; the iPhone knows only its length, so the turn ends on a timer that a
    /// newer turn or a cancel voids. `mood`: the reply's avatar_state (the Bridge's mapping of her emotion, M4).
    /// 0 `seconds`: nobody is still hearing it (this iPhone said it, and that has ended, or it was only written), so
    /// the turn ends now. Held as talking for as long as she had spoken, she mouthed the whole reply again in silence.
    func petReplied(mood: AvatarState, speakingFor seconds: TimeInterval) {
        let token = petPhone.replied(mood: mood)
        guard seconds > 0 else { return petReplyEnded(token) }
        publishPet()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(1.5, seconds)))
            self?.petReplyEnded(token)
        }
    }

    private func petReplyEnded(_ token: Int) {
        let end = petPhone.finish(token: token, at: Date())
        guard end.ended else { return }
        petOutcome = end.outcome
        publishPet()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(PetState.outcomeWindow))
            guard let self else { return }
            self.petClock = Date()
            self.publishPet()
        }
    }

    /// Writes the widget snapshot and moves the Live Activity along.
    /// The snapshot is made here (it reads the model); writing it to the app group's defaults and reloading the
    /// widgets run on `petWriter`, off the main thread, newest snapshot first (crash-hunt freeze-root cause 1).
    func publishPet() {
        guard !ReleaseProbe.noPet else { return }  // the probe's no-pet run (simulator only)
        let started = TurnStages.started()
        defer { TurnStages.markSlow("pet-publish", from: started) }
        let now = Date()
        let push = digest.map { DigestPush(id: "pet", digest: $0, timestamp: now.timeIntervalSince1970) }
        let snapshot = PetSnapshot(state: petLook(petTalkPublished), digest: push.map { ComplicationDigest(push: $0, receivedAt: petDigestAt) },
                                   approvals: petApprovals, updatedAt: now, care: AliveCareSource.now)
        let quietHours = settings.quietHours
        // The guard counts the reload now; a newer publish may replace this job, so the reload is owed to whichever runs.
        let job = Self.petReload.job(owes: petReloadGuard.shouldReload(digestId: snapshot.reloadKey, timeZone: .current,
                                                                       clock: .preferred(), now: now))
        Self.petWriter.submit {
            // Care beginning or ending is drawn now, whatever is left of the hour's reloads: read before the write, in
            // the job that runs, so a care change in a publish that was replaced is still seen.
            let careChanged = PetStore.read()?.snapshot.care != snapshot.care
            PetStore.write(snapshot, quietHours: quietHours)
            if Self.petReload.take(job) || careChanged { WidgetCenter.shared.reloadTimelines(ofKind: PetStore.widgetKind) }
        }
        updateLiveActivity(now: now)
    }

    /// One serial worker for the pet's snapshot: a newer one waiting replaces an older one (AmikaCore LatestWins).
    nonisolated static let petWriter = LatestWins(label: "amika.pet.publish")
    nonisolated private static let petReload = OwedOnce()

    /// Her art pack was replaced or removed, or a new build runs: what other processes drew of her is drawn again. The
    /// widgets are reloaded by the caller; the Live Activity is updated by its content's `look`; one that an earlier run
    /// of the app left up has no owner to update it, so it ends.
    func herLookChanged() {
        publishPet()
        let mine = petActivity?.id
        for id in Activity<AmikaPetAttributes>.activities.map(\.id) where id != mine {
            inOrder { await Self.liveActivity(id)?.end(nil, dismissalPolicy: .immediate) }
        }
    }

    nonisolated private static func liveActivity(_ id: String) -> Activity<AmikaPetAttributes>? {
        Activity<AmikaPetAttributes>.activities.first { $0.id == id }
    }

    private func updateLiveActivity(now: Date) {
        guard PetDebug.forcedState == nil, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let action = PetActivityPlan.next(active: petActivityContent, talk: petTalkPublished, jobs: petJobs, approvals: petApprovals,
                                          quietHours: settings.quietHours.contains(now, calendar: .current),
                                          lastOutcome: petOutcome, now: now, care: AliveCareSource.now,
                                          look: ArtPackFiles.kept.version)  // memory: this runs at every publish
        switch action {
        case .start(let content):
            // ActivityKit refuses to start one from the background (ActivityAuthorizationError.visibility), which is
            // where the iPhone usually is when Talk comes from the Watch. Start only in front; the app calls publishPet
            // when it comes to the front, so a turn or job still running then gets its activity (review 1).
            guard UIApplication.shared.applicationState == .active else { return }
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
            inOrder { await Self.liveActivity(id)?.update(ActivityContent(state: content, staleDate: Date().addingTimeInterval(15 * 60))) }
        case .end(let content):
            petActivityContent = nil
            guard let activity = petActivity else { return }
            petActivity = nil
            let id = activity.id
            inOrder { await Self.liveActivity(id)?.end(ActivityContent(state: content, staleDate: nil), dismissalPolicy: .immediate) }
        case .nothing:
            break
        }
    }

    /// Each Live Activity change waits for the one before it. Two detached tasks could land out of order and leave the
    /// Lock Screen on an older state, such as "talking" after the turn ended (swiftui-pro round 3, C8).
    private func inOrder(_ change: @escaping @Sendable () async -> Void) {
        let previous = petActivityChain
        petActivityChain = Task.detached {
            await previous?.value
            await change()
        }
    }
}
