import Foundation
import Testing
@testable import AmikaCore

@Suite("Screens and complication text")
struct PresentationTests {
    let items: [DigestItem] = [
        DigestItem(id: "1", senderName: "Sarah Lee", senderEmail: "s@x", subject: "dinner", snippet: "Still on tonight?",
                   urgency: .needsReply, urgencyReason: "", receivedAt: "", source: .gmail),
        DigestItem(id: "2", senderName: "Mike Chen", senderEmail: "m@x", subject: "code review", snippet: "PR please",
                   urgency: .needsReply, urgencyReason: "", receivedAt: "", source: .outlook),
        DigestItem(id: "3", senderName: "Ana Ruiz", senderEmail: "a@x", subject: "photos", snippet: "Thanks!",
                   urgency: .waiting, urgencyReason: "", receivedAt: "", source: .gmail),
    ]

    @Test func filtersAndSearch() {
        #expect(DigestFilter.needsReply.apply(items).map(\.id) == ["1", "2"])
        #expect(DigestFilter.waiting.apply(items).map(\.id) == ["3"] && DigestFilter.all.apply(items).count == 3)
        #expect(DigestText.search(items, query: "REVIEW").map(\.id) == ["2"])
        #expect(DigestText.search(items, query: "ana").map(\.id) == ["3"] && DigestText.search(items, query: " ").count == 3)
        #expect(DigestText.search(items, query: "tonight").map(\.id) == ["1"])
    }

    @Test func pillIsNeverColorAlone() {
        for urgency in Urgency.allCases {
            let pill = DigestText.pill(urgency)
            #expect(!pill.label.isEmpty && !pill.symbol.isEmpty)
        }
        #expect(DigestText.pill(.needsReply).label == "NEEDS REPLY" && DigestText.pill(.needsReply).colorHex == "#FF453A")
    }

    @Test func staleDigestSaysSo() {
        let now = at(2026, 12, 1, 15)
        #expect(DigestText.freshness(updatedAt: now.addingTimeInterval(-10 * 60), now: now) == nil)
        #expect(DigestText.freshness(updatedAt: now.addingTimeInterval(-3600), now: now) == "Updated 1h ago")
        #expect(DigestText.moreLine(5) == "+5 more on iPhone" && DigestText.moreLine(0) == nil)
    }

    @Test func complicationShowsCountAndFirstNamesOnly() {
        let names = ComplicationText.names(from: items)
        #expect(names == ["Sarah Lee", "Mike Chen"])
        let rect = ComplicationText.rectangular(hourLabel: "2pm", needsReply: 2, names: names)
        #expect(rect == "2pm - Amika: 2 need you - Sarah, Mike")
        #expect(!rect.contains("dinner") && !rect.contains("Still on"), "no subjects or bodies on the face (spec 17.7)")
        #expect(ComplicationText.rectangular(hourLabel: "2pm", needsReply: 0, names: []) == "2pm - Amika: all caught up")
        #expect(ComplicationText.inline(needsReply: 2) == "Amika • 2 need reply" && ComplicationText.circular(needsReply: 150) == "99+")
        #expect(ComplicationText.cornerShowsDot(needsReply: 1) && !ComplicationText.cornerShowsDot(needsReply: 0))
    }

    @Test func avatarAssetsAndMouthFlap() {
        #expect(AvatarState(bridge: "TALKING") == .talking && AvatarState(bridge: "dancing") == .idle)
        let assets = Set(AvatarState.allCases.map(\.assetName))
        #expect(assets == ["amika_idle", "amika_listening", "amika_thinking", "amika_talking", "amika_happy", "amika_alert"])
        #expect(AvatarState.talking.frame(elapsed: 0.1, reduceMotion: false) == "amika_talking")
        #expect(AvatarState.talking.frame(elapsed: 0.4, reduceMotion: false) == "amika_idle")
        #expect(AvatarState.talking.frame(elapsed: 0.4, reduceMotion: true) == "amika_talking")
        #expect(AvatarState.happy.frame(elapsed: 0.4, reduceMotion: false) == "amika_happy")
    }

    @Test func offlineQueueKeepsTheNewestFive() {
        var q = OfflineQueue<Int>()
        for i in 1...5 { #expect(q.enqueue(i) == nil) }
        #expect(q.enqueue(6) == 1 && q.items == [2, 3, 4, 5, 6])
        #expect(q.drain() == [2, 3, 4, 5, 6] && q.isEmpty)
    }

    @Test func lookPhrases() {
        #expect(LookIntent.camera(for: "Amika, look") == .back && LookIntent.camera(for: "What do you see?") == .back)
        #expect(LookIntent.camera(for: "Look at me") == .front && LookIntent.camera(for: "amika look at my face") == .front)
        #expect(LookIntent.camera(for: "What's the weather?") == nil)
    }
}

@Suite("Talk state machine (spec 4.6, 16.10)")
struct TalkMachineTests {
    @Test func happyPath() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        #expect(m.state == .listening(startedAt: 0) && m.state.label == "Listening..." && m.state.avatar == .listening)
        m.handle(.recordingEnded(hadAudio: true), now: 3)
        #expect(m.state == .thinking(since: 3, slow: false))
        m.handle(.reply(text: "Hi!", hasAudio: true, fallback: false), now: 4)
        #expect(m.state == .speaking(text: "Hi!", fallback: false) && m.state.avatar == .talking)
        m.handle(.audioFinished, now: 6)
        #expect(m.state == .idle)
    }

    @Test func aRepeatedAudioFinishedDoesNotEndAReplyTwice() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.reply(text: "Hi!", hasAudio: true, fallback: false), now: 2)
        let speaking = m.state
        m.handle(.audioFinished, now: 3)
        #expect(TalkMachine.replyEnded(by: .audioFinished, from: speaking))
        let idle = m.state
        m.handle(.audioFinished, now: 3)
        #expect(m.state == .idle)
        #expect(!TalkMachine.replyEnded(by: .audioFinished, from: idle))
        #expect(!TalkMachine.replyEnded(by: .stop, from: speaking))
    }

    @Test func listeningStopsAtFifteenSeconds() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        let early = m.handle(.tick, now: 14.9)
        #expect(!early)
        let stopRecorder = m.handle(.tick, now: 15)
        #expect(stopRecorder, "the recorder must stop")
        #expect(m.state == .thinking(since: 15, slow: false))
    }

    @Test func slowThenGiveUp() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.tick, now: 11)
        #expect(m.state.label == "Amika is thinking...")
        m.handle(.tick, now: 31)
        #expect(m.state == .thinking(since: 1, slow: true))  // a slow Intel Mac still has time (intel-waits)
        m.handle(.tick, now: 1 + TalkMachine.giveUpAfter)
        #expect(m.state == .failed(.tooSlow))
    }

    @Test func noAudioFromBridgeUsesTheSystemVoice() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        m.handle(.recordingEnded(hadAudio: true), now: 1)
        m.handle(.reply(text: "Amika is sleeping", hasAudio: false, fallback: true), now: 2)
        #expect(m.state == .speaking(text: "Amika is sleeping", fallback: true))
        m.handle(.audioFailed, now: 3)
        #expect(m.state == .replayOffered(text: "Amika is sleeping") && m.state.label == "Tap to replay audio")
    }

    @Test func failuresShowAMessageNotASpinner() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: false, micAllowed: true), now: 0)
        #expect(m.state.label == "iPhone not connected - check Bluetooth")
        m.handle(.tapTalk(reachable: true, micAllowed: false), now: 1)
        #expect(m.state == .failed(.micDenied))
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 2)
        m.handle(.recordingEnded(hadAudio: false), now: 3)
        #expect(m.state.label == "Couldn't hear you - Try again")
        m.handle(.stop, now: 4)
        #expect(m.state == .idle)
    }

    @Test func stopWhileListeningAndCallInterruption() {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        #expect(m.handle(.stop, now: 1) && m.state == .idle)
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 2)
        m.handle(.recordingEnded(hadAudio: true), now: 3)
        m.handle(.reply(text: "Hi", hasAudio: true, fallback: false), now: 4)
        m.handle(.interrupted(reason: "Call interrupted Amika"), now: 5)
        #expect(m.state == .paused(reason: "Call interrupted Amika"))
        m.handle(.timeoutFromPhone, now: 6)  // ignored outside thinking
        #expect(m.state == .paused(reason: "Call interrupted Amika"))
    }
}
