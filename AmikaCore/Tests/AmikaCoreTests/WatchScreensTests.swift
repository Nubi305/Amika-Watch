import Foundation
import Testing
@testable import AmikaCore

@Suite("Watch screens (SPEC_STATUS 2.8; spec 4.1, 16.5, 16.8, 16.10, 19, 22.5, 23.5)")
struct WatchScreensTests {
    private func item(_ id: String, _ urgency: Urgency = .needsReply, name: String = "Dana Lee",
                      source: MessageSource = .gmail) -> DigestItem {
        DigestItem(id: id, senderName: name, senderEmail: "d@example.com", subject: "Lunch", snippet: "Are we still on?",
                   urgency: urgency, urgencyReason: "", receivedAt: "", source: source)
    }

    // MARK: replay

    @Test func replayPlaysHerAudioAgainUntilTheNextTurnOrFiveMinutes() {
        var replay = ReplyReplay()
        #expect(replay.playback(now: 0) == nil)  // nothing said yet
        replay.add(audio: [Data([1, 2]), Data()], isLast: false)
        replay.add(audio: [Data([3, 4])], isLast: true)
        #expect(!replay.isAvailable(now: 1))  // her text is not final yet
        replay.finish(text: "It's 3pm.", now: 100)
        #expect(replay.playback(now: 101) == .audio([Data([1, 2]), Data([3, 4])]))
        #expect(replay.isAvailable(now: 100 + ReplyReplay.lifetime - 1))
        #expect(!replay.isAvailable(now: 100 + ReplyReplay.lifetime))
        let step1 = replay.expire(now: 399)
        #expect(!step1)
        let step2 = replay.expire(now: 400)
        #expect(step2)
        #expect(replay.playback(now: 400) == nil && replay.heldAudioBytes == 0 && replay.text.isEmpty)

        replay.add(audio: [Data([9])], isLast: true)
        replay.finish(text: "Hi", now: 500)
        replay.clear()  // the next turn starts
        #expect(replay.playback(now: 501) == nil && replay.heldAudioBytes == 0)
    }

    @Test func replayFallsBackToTheSystemVoice() {
        // No audio came at all (voice from text).
        var textOnly = ReplyReplay()
        textOnly.finish(text: "Hello", now: 0)
        #expect(textOnly.playback(now: 1) == .systemVoice("Hello"))
        // The reply was cut before its last chunk: partial audio is not replayed as if it were whole.
        var cut = ReplyReplay()
        cut.add(audio: [Data([1, 2])], isLast: false)
        cut.finish(text: "Hello there", now: 0)
        #expect(cut.playback(now: 1) == .systemVoice("Hello there"))
        // The kept audio failed to play: the next replay is the system voice, and late chunks are not kept.
        var failed = ReplyReplay()
        failed.add(audio: [Data([1, 2])], isLast: true)
        failed.finish(text: "Hello", now: 0)
        failed.dropAudio()
        failed.add(audio: [Data([3, 4])], isLast: true)
        #expect(failed.playback(now: 1) == .systemVoice("Hello") && failed.heldAudioBytes == 0)
        // Too long to hold: dropped, replayed from text.
        var long = ReplyReplay()
        long.add(audio: [Data(count: ReplyReplay.maxAudioBytes + 2)], isLast: true)
        long.finish(text: "A long story", now: 0)
        #expect(long.heldAudioBytes == 0 && long.playback(now: 1) == .systemVoice("A long story"))
        // An empty text is nothing to replay.
        var empty = ReplyReplay()
        empty.finish(text: "", now: 0)
        #expect(empty.playback(now: 1) == nil)
    }

    @Test func aTapOnReplayOfferedReplaysInsteadOfListening() {
        #expect(TalkTap.route(talk: .replayOffered(text: "Hi"), replayAvailable: true) == .replay)
        #expect(TalkTap.route(talk: .replayOffered(text: "Hi"), replayAvailable: false) == .talk)  // expired: a new turn
        #expect(TalkTap.route(talk: .idle, replayAvailable: true) == .talk)
        #expect(TalkTap.route(talk: .speaking(text: "Hi", fallback: false), replayAvailable: true) == .talk)
    }

    @Test func theMachineSpeaksAReplayAndOffersItAgainWhenItFails() {
        var machine = TalkMachine()
        machine.handle(.replay(text: "Hi", fallback: false), now: 0)
        #expect(machine.state == .speaking(text: "Hi", fallback: false))
        machine.handle(.audioFailed, now: 1)
        #expect(machine.state == .replayOffered(text: "Hi"))
        machine.handle(.replay(text: "Hi", fallback: true), now: 2)
        #expect(machine.state == .speaking(text: "Hi", fallback: true))
        machine.handle(.audioFinished, now: 3)
        #expect(machine.state == .idle)
        // Never on top of a turn.
        machine.handle(.tapTalk(reachable: true, micAllowed: true), now: 4)
        machine.handle(.replay(text: "Hi", fallback: false), now: 5)
        #expect(machine.state == .listening(startedAt: 4))
        machine.handle(.recordingEnded(hadAudio: true), now: 6)
        machine.handle(.replay(text: "Hi", fallback: false), now: 7)
        #expect(machine.state == .thinking(since: 6, slow: false))
    }

    // MARK: failures, typed fallback, double start

    @Test func everyTalkFailureHasItsNextStep() {
        #expect(TalkFailure.micDenied.action == .typeInstead)
        #expect(TalkFailure.iPhoneNotReachable.action == .retry)
        #expect(TalkFailure.didNotHear.action == .retry)
        #expect(TalkFailure.tooSlow.action == .retry)
        #expect(TalkFailure.bridge("Bridge offline").action == .retry)
        #expect(TalkFailure.linkLost(.notSent).action == .retry)
        #expect(TalkFailure.linkLost(.unknown).action == nil)  // watch-alive: "not sure" asks for no second telling
        // Retry is the Talk button, so neither her face nor a second button pushes the words under the clock.
        #expect(!WatchTalkLayout.showsStage(.failed(.linkLost(.notSent))) && !WatchTalkLayout.showsStage(.failed(.linkLost(.unknown))))
        #expect(!WatchTalkLayout.showsStage(.failed(.tooSlow)))
        #expect(WatchTalkLayout.showsStage(.failed(.micDenied)) && WatchTalkLayout.showsStage(.idle) && WatchTalkLayout.showsStage(.listening(startedAt: 0)))
        #expect(TalkFailure.watchNotPaired.action == nil)  // spec 22.5: no retry
        #expect(TalkState.failed(.micDenied).failureAction == .typeInstead)
        #expect(TalkState.idle.failureAction == nil)
        #expect(TalkFailureAction.retry.title == "Retry" && TalkFailureAction.typeInstead.title == "Type instead")
    }

    @Test func aTypedLineWaitsForHerLikeASpokenTurn() {
        var machine = TalkMachine()
        machine.handle(.tapTalk(reachable: true, micAllowed: false), now: 0)
        #expect(machine.state == .failed(.micDenied))
        #expect(TypedTalk.canSend(during: machine.state))
        machine.handle(.typedSent, now: 1)
        #expect(machine.state == .thinking(since: 1, slow: false))
        #expect(!TypedTalk.canSend(during: machine.state))
        machine.handle(.reply(text: "Hi!", hasAudio: true, fallback: false), now: 2)
        #expect(machine.state == .speaking(text: "Hi!", fallback: false))
        // No reply at all: the same 30 s give-up as a spoken turn.
        var silent = TalkMachine()
        silent.handle(.typedSent, now: 0)
        silent.handle(.tick, now: TalkMachine.giveUpAfter)
        #expect(silent.state == .failed(.tooSlow))
        // A typed line never cuts into a turn.
        var busy = TalkMachine()
        busy.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        busy.handle(.typedSent, now: 1)
        #expect(busy.state == .listening(startedAt: 0))
    }

    @Test func typedTextIsCleaned() {
        #expect(TypedTalk.cleaned("  hello \n") == "hello")
        #expect(TypedTalk.cleaned(" \n ") == nil)
        #expect(TypedTalk.cleaned(String(repeating: "a", count: 900))?.count == TypedTalk.maxLength)
        let request = TextRequest(id: "t1", sessionId: "s1", text: "hello", timestamp: 5, context: WatchContext())
        let wire = WCMessage.textRequest(request).dictionary()
        #expect(wire["type"] as? String == "text_request")
        #expect(WCMessage(dictionary: wire) == .textRequest(request))
        #expect(WCMessage.textRequest(request).fitsInSendMessage())
    }

    @Test func aSecondTapDuringTheMicPermissionWaitDoesNotStartAgain() {
        var gate = MicPermissionGate()
        let step3 = gate.begin()
        #expect(step3)
        let step4 = gate.begin()
        #expect(!step4)  // the second tap, while the first ask is out
        let step5 = gate.begin()
        #expect(!step5)
        gate.end()
        let step6 = gate.begin()
        #expect(step6)
    }

    // MARK: banner retry

    @Test func retryIsOfferedWhereAFailureCanBeRetried() {
        #expect(BannerRetry.action(for: "Bridge offline - Check PC is on") == .refreshDigest)
        #expect(BannerRetry.action(for: "Bridge offline - updated 1h ago") == .refreshDigest)
        #expect(BannerRetry.action(for: "Amika is sleeping - her brain is down") == .refreshDigest)
        #expect(BannerRetry.action(for: "iPhone not connected") == .reconnect)
        #expect(BannerRetry.action(for: "iPhone not reachable - Open iPhone app") == .reconnect)
        #expect(BannerRetry.action(for: "Not sent - Bridge offline", hasFailedReply: true) == .resendReply)
        #expect(BannerRetry.action(for: "Not sent - Bridge offline", hasFailedReply: false) == nil)
        // Nothing to retry: a success, a wait, a state only the user can change.
        for text in ["Sent", "Queued - will send when iPhone connects", "Watch not paired - Check iPhone",
                     "Water Lock ON - Unlock to talk", "Marked done", "Look queued - after Amika answers", ""] {
            #expect(BannerRetry.action(for: text, hasFailedReply: true) == nil, "\(text)")
        }
        #expect(BannerRetry.action(for: nil) == nil)
    }

    // MARK: replies

    @Test func aFailedReplyKeepsItsTextAndOffersRetry() {
        var tracker = ReplyTracker()
        tracker.start(id: "r1", threadId: "t1", source: .gmail, text: "On my way", queued: false, now: 0)
        #expect(tracker.status(threadId: "t1") == .sending)
        let step7 = tracker.result(id: "r1", success: false, error: "Bridge offline")
        #expect(step7 == .failed("Bridge offline"))
        #expect(tracker.status(threadId: "t1")?.text == "Not sent - Bridge offline")
        #expect(tracker.status(threadId: "t1")?.offersRetry == true)
        #expect(tracker.lastFailed?.text == "On my way" && tracker.lastFailed?.source == .gmail)
        // watch-link step 9: the iPhone said it did not send it, so the retry is the same text under a new id.
        let retried = tracker.retry(threadId: "t1", queued: false, now: 5, newId: "r2")
        #expect(retried?.id == "r2" && retried?.text == "On my way")
        #expect(tracker.lastFailed == nil)
        let stale = tracker.result(id: "r1", success: false, error: "late")
        #expect(stale == nil)  // the old id is not this thread's reply any more
        let step9 = tracker.result(id: "r2", success: true, error: "")
        #expect(step9 == .sent)
        #expect(tracker.status(threadId: "t1")?.offersRetry == false)
        let step10 = tracker.result(id: "other", success: true, error: "")
        #expect(step10 == nil)  // not sent from here
    }

    @Test func aReplyWithNoWordFromTheLinkEndsNotSureNeverNotSent() {
        var tracker = ReplyTracker()
        tracker.start(id: "r1", threadId: "t1", source: .outlook, text: "Yes", queued: false, now: 0)
        tracker.start(id: "r2", threadId: "t2", source: .gmail, text: "No", queued: true, now: 0)
        let step11 = tracker.tick(now: ReplyTracker.linkBackstop - 1)
        #expect(!step11)
        let step12 = tracker.tick(now: ReplyTracker.linkBackstop)
        #expect(step12)
        #expect(tracker.status(threadId: "t1") == .unsure)  // the link never said: it may have arrived
        #expect(tracker.status(threadId: "t2") == .queued)  // waits for the iPhone, however long
        let step13 = tracker.tick(now: ReplyTracker.linkBackstop + 1)
        #expect(!step13)
        #expect(ReplyTracker.Status.failed("").text == "Not sent")
        tracker.clear()
        #expect(tracker.entries.isEmpty)
    }

    // MARK: thread actions

    @Test func threadActionsRoundTripAndCarryNoContent() {
        let ask = ThreadActionAsk(id: "a1", threadId: "t1", source: .outlook, action: .markDone, timestamp: 7)
        let wire = WCMessage.threadAction(ask).dictionary()
        #expect(wire["type"] as? String == "thread_action")
        #expect(Set(wire.keys) == ["type", "protocol_version", "id", "thread_id", "source", "action", "timestamp"])
        #expect(WCMessage(dictionary: wire) == .threadAction(ask))
        let result = ThreadActionResult(id: "a1", threadId: "t1", action: .markDone, success: false, error: "Bridge offline",
                                        timestamp: 8)
        #expect(WCMessage(dictionary: WCMessage.threadActionResult(result).dictionary()) == .threadActionResult(result))
        // A required key missing or unknown: dropped, not guessed.
        #expect(WCMessage(dictionary: ["type": "thread_action", "id": "a1", "thread_id": "t1", "source": "gmail",
                                       "action": "delete_everything"]) == nil)
        #expect(WCMessage(dictionary: ["type": "thread_action", "id": "a1", "source": "gmail", "action": "mark_done"]) == nil)
        #expect(WCMessage(dictionary: ["type": "thread_action_result", "id": "", "action": "mark_done"]) == nil)
        #expect(ThreadActionKind.markDone.title == "Mark Done" && ThreadActionKind.openOnPhone.title == "Open on iPhone")
    }

    @Test func theRelayMarksDoneThroughTheBridgeAndReportsFailures() async {
        let ask = ThreadActionAsk(id: "a1", threadId: "t1", source: .gmail, action: .markDone, timestamp: 1)
        var sent: [DoneRequest] = []
        let ok = await ThreadActionRelay.answer(ask, now: 2, markDone: { request in
            sent.append(request)
            return DigestActionResponse(success: true)
        }, open: {})
        #expect(sent == [DoneRequest(threadId: "t1", source: .gmail)])
        #expect(ok == ThreadActionResult(id: "a1", threadId: "t1", action: .markDone, success: true, timestamp: 2))
        #expect(ok.watchBanner == "Marked done" && BannerTone.of(ok.watchBanner) == .success)

        let refused = await ThreadActionRelay.answer(ask, now: 2, markDone: { _ in DigestActionResponse(success: false) }, open: {})
        #expect(!refused.success && refused.error == ThreadActionRelay.bridgeRefused)
        let down = await ThreadActionRelay.answer(ask, now: 2, markDone: { _ in throw BridgeError.unreachable("x") }, open: {})
        #expect(!down.success && down.error == BridgeError.unreachable("x").userMessage)
        #expect(down.watchBanner.hasPrefix("Not marked done - ") && BannerTone.of(down.watchBanner) == .error)
        struct Odd: Error {}
        let odd = await ThreadActionRelay.answer(ask, now: 2, markDone: { _ in throw Odd() }, open: {})
        #expect(!odd.success && odd.error == ThreadActionRelay.bridgeRefused)
    }

    @Test func openOnPhoneOpensAndNeverCallsTheBridge() async {
        let ask = ThreadActionAsk(id: "a2", threadId: "t9", source: .outlook, action: .openOnPhone, timestamp: 1)
        var opened = 0
        var bridgeCalls = 0
        let result = await ThreadActionRelay.answer(ask, now: 3, markDone: { _ in
            bridgeCalls += 1
            return DigestActionResponse(success: true)
        }, open: { opened += 1 })
        #expect(opened == 1 && bridgeCalls == 0)
        #expect(result.success && result.watchBanner == "Opened on iPhone" && BannerTone.of(result.watchBanner) == .success)
        let failed = ThreadActionResult(id: "a2", threadId: "t9", action: .openOnPhone, success: false, timestamp: 3)
        #expect(BannerTone.of(failed.watchBanner) == .error)
        #expect(DeepLink.tab(for: ThreadActionRelay.openDeepLink) != nil)  // the link the iPhone opens is a real tab
    }

    @Test func markDoneLeavesTheDigestWithoutTheThread() {
        let push = DigestPush(id: "p", digestId: "d", timestamp: 0, needsReplyCount: 1, waitingCount: 1,
                              items: [item("t1"), item("t2", .waiting)], summary: "", moreCount: 0)
        let after = push.removing(threadId: "t1")
        #expect(after.items.map(\.id) == ["t2"] && after.needsReplyCount == 0)
        #expect(push.removing(threadId: "t2").needsReplyCount == 1)  // a waiting thread does not change the count
        #expect(push.removing(threadId: "nope") == push)
    }

    // MARK: Look

    @Test func lookStagesAndTimeout() {
        #expect(LookStage.waitingText(elapsed: 0) == "Asking phone to look...")
        #expect(LookStage.waitingText(elapsed: LookStage.lookingAfter) == "Amika is looking...")
        #expect(!LookStage.hasTimedOut(elapsed: 10) && LookStage.hasTimedOut(elapsed: 10.5))
        #expect(LookStage.timeout == ErrorMatrix.spinnerTimeout)
        #expect(LookStage.offersTryAgain(afterFailure: LookStage.timedOut))
        #expect(LookStage.offersTryAgain(afterFailure: "Need your phone nearby for Amika to see."))
        #expect(!LookStage.offersTryAgain(afterFailure: LookStage.off))
        #expect(LookStage.tryAgain == "Try Again" && LookStage.cancel == "Cancel")
    }

    @Test func theLastLookIsKeptSevenDaysAsTextOnly() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let look = LastLook(text: "Kitchen, coffee mug", at: now)
        let data = try #require(look.data)
        #expect(LastLook.load(data, now: now.addingTimeInterval(3600)) == look)
        #expect(LastLook.load(data, now: now.addingTimeInterval(LastLook.keepFor - 1)) == look)
        #expect(LastLook.load(data, now: now.addingTimeInterval(LastLook.keepFor)) == nil)
        #expect(LastLook.load(nil, now: now) == nil)
        #expect(LastLook.load(Data("not json".utf8), now: now) == nil)
        // Only the description and its time are stored.
        let keys = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any]).keys.sorted()
        #expect(keys == ["at", "text"])
        #expect(!DeleteAll.keptKeys.contains(LastLook.key))  // Delete All removes it
        #expect(!DeleteAll.keptKeys.contains(VoiceVolume.key))
    }

    // MARK: storage

    @Test func storagePurgesAfterSevenDaysAndStaysUnderFiveMegabytes() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let old = now.addingTimeInterval(-WatchStorage.keepFor)
        let fresh = now.addingTimeInterval(-3600)
        // Under the cap, all fresh: nothing goes, no message.
        let quiet = WatchStorage.plan([.init(kind: .digest, bytes: 20_000, savedAt: fresh),
                                       .init(kind: .lastLook, bytes: 200, savedAt: fresh)], now: now)
        #expect(quiet.removed.isEmpty && quiet.message == nil)
        // Older than 7 days: purged without the "full" message. Her last line on Home is kept.
        let aged = WatchStorage.plan([.init(kind: .digest, bytes: 20_000, savedAt: old),
                                      .init(kind: .lastLook, bytes: 200, savedAt: old),
                                      .init(kind: .lastText, bytes: 100, savedAt: old)], now: now)
        #expect(aged.expired == [.digest, .lastLook] && aged.evicted.isEmpty && aged.message == nil)
        // Over 5 MB: clips first, then the digest, until it fits; the user is told.
        let full = WatchStorage.plan([.init(kind: .lastLook, bytes: 300, savedAt: fresh),
                                      .init(kind: .digest, bytes: 3_000_000, savedAt: fresh),
                                      .init(kind: .clips, bytes: 3_000_000, savedAt: nil)], now: now)
        #expect(full.evicted == [.clips] && full.message == "Storage full - clearing old digest")
        let fuller = WatchStorage.plan([.init(kind: .digest, bytes: 5_500_000, savedAt: fresh),
                                        .init(kind: .clips, bytes: 1_000_000, savedAt: nil),
                                        .init(kind: .lastLook, bytes: 300, savedAt: fresh)], now: now)
        #expect(fuller.evicted == [.clips, .digest] && fuller.message == WatchStorage.fullMessage)
        #expect(WatchStorage.maxBytes == 5_000_000)
    }

    // MARK: digest

    @Test func theDigestSkeletonTimesOutIntoTheErrorState() {
        #expect(ListScreenState.watchDigest(hasDigest: false, banner: nil, visibleCount: 0, waited: 3) == .loading(slow: false))
        #expect(ListScreenState.watchDigest(hasDigest: false, banner: nil, visibleCount: 0, waited: nil) == .loading(slow: false))
        #expect(ListScreenState.watchDigest(hasDigest: false, banner: nil, visibleCount: 0, waited: 10)
            == .error("Couldn't load messages"))
        // A known problem keeps its own text; a loaded digest is never turned into an error by the clock.
        #expect(ListScreenState.watchDigest(hasDigest: false, banner: "Bridge offline - Check PC is on", visibleCount: 0, waited: 60)
            == .error("Bridge offline - Check PC is on"))
        #expect(ListScreenState.watchDigest(hasDigest: true, banner: nil, visibleCount: 0, waited: 60) == .empty)
        #expect(ListScreenState.watchDigest(hasDigest: true, banner: nil, visibleCount: 2, waited: 60) == .items)
        #expect(BannerRetry.action(for: ListScreenState.watchDigestTimedOut) == .refreshDigest)
    }

    @Test func digestRowParts() {
        #expect(DigestRowText.initial("dana Lee") == "D")
        #expect(DigestRowText.initial("  \"Élodie\"") == "É")
        #expect(DigestRowText.initial("42 Signals") == "4")
        #expect(DigestRowText.initial("") == "?" && DigestRowText.initial("...") == "?")
        #expect(DigestRowText.sourceBadge(.gmail) == "Gmail" && DigestRowText.sourceBadge(.outlook) == "Outlook")
        #expect(DigestRowText.nameIsBold(.needsReply) && !DigestRowText.nameIsBold(.waiting) && !DigestRowText.nameIsBold(.done))
        #expect(DigestRowText.snippetLines == 1)
        #expect(DigestRowText.accessibilityLabel(item("t1"), ago: "2h") == "Dana Lee, Gmail, 2h, Are we still on?, Needs Reply")
    }

    // MARK: layout and swipes

    /// The lead's finding (art-proof run 46999081091): her whole face must be on Home's first screen, 40 mm to Ultra.
    /// Visible heights are the screen heights (40 mm 197 pt, 41 mm 215, 44 mm 224, 45 mm 242, Ultra 251) less about
    /// 32 pt of system top bar, an estimate: the UI test (AmikaWatchUITests/DesignUITests) checks the real frames.
    @Test func herWholeFaceFitsOnHomesFirstScreen() {
        let above = 34.0 + AmikaSpacing.s  // one line of time and date, then the stack's spacing
        let below = 20.0  // the hold hint under her
        for screen in [197.0, 215, 224, 242, 251] {
            let visible = screen - 32
            let face = WatchHomeLayout.fittedAvatarSize(visibleHeight: visible, aboveStage: above, belowFace: below)
            #expect(face >= WatchHomeLayout.smallestAvatar && face <= WatchHomeLayout.avatarSize, "\(screen)")
            #expect(above + WatchHomeLayout.stageHeight(avatar: face) + below <= visible, "\(screen): \(face)")
        }
        // The Ultra keeps spec 4.1's 120 pt; the 40 mm shrinks her rather than cut her chin off.
        #expect(WatchHomeLayout.fittedAvatarSize(visibleHeight: 251 - 32, aboveStage: above, belowFace: below) == 120)
        #expect(WatchHomeLayout.fittedAvatarSize(visibleHeight: 197 - 32, aboveStage: above, belowFace: below) < 120)
        // Never smaller than the floor, and 120 before the first measurement.
        #expect(WatchHomeLayout.fittedAvatarSize(visibleHeight: 100, aboveStage: 80, belowFace: 40) == WatchHomeLayout.smallestAvatar)
        #expect(WatchHomeLayout.fittedAvatarSize(visibleHeight: 0, aboveStage: above, belowFace: below) == 120)
        #expect(WatchHomeLayout.stageHeight(avatar: 120) == WatchHomeLayout.stageHeight)
        // Room for the motion piece's head turn (about 2 degrees): the shift fits in the stage's side room.
        #expect(WatchHomeLayout.headTurnShift(avatar: 120) < WatchHomeLayout.stagePadding / 2)
    }

    /// The lead's calls (watch-ui-green): on Talk her streamed words get at least three lines, and her face takes the
    /// height left, 32 to 64 pt, so her lip-sync still reads. Visible = screen less about 32 pt of top bar, an estimate:
    /// StreamingUITests checks the real frames on the 40 mm and the Ultra. Screen heights: 40 mm 197 pt, 41 mm 215,
    /// 44 mm 224, 45 mm 242, 46 mm 248, Ultra 49 mm 257 (the window CI measured, 211x257).
    @Test func talkGivesHerStreamedWordsThreeLinesAndHerFaceTheRest() {
        let line = 18.0  // a 15 pt rounded line, about
        let screens: [(String, Double)] = [("40 mm", 197), ("41 mm", 215), ("44 mm", 224), ("45 mm", 242),
                                           ("46 mm", 248), ("Ultra", 257)]
        var faces: [String: Double] = [:]
        for (name, screen) in screens {
            let visible = screen - 32
            let words = WatchTalkLayout.streamMinHeight(screenHeight: screen, lineHeight: line)
            let face = WatchTalkLayout.streamFace(visibleHeight: visible, streamMinHeight: words)
            faces[name] = face
            print("WATCH-TALK \(name): screen \(Int(screen)) visible \(Int(visible)) words \(Int(words)) face \(Int(face))")
            #expect(words >= 3 * line, "\(name)")
            #expect(face >= WatchTalkLayout.smallestStreamFace && face <= WatchTalkLayout.largestStreamFace, "\(name)")
            #expect(words + face + WatchTalkLayout.buttonRowHeight + 2 * AmikaSpacing.xs <= visible, "\(name): \(words) + \(face)")
        }
        // Pinned per size: 40 mm 50, 41 mm 63, then the 64 pt most.
        #expect(faces["40 mm"] == 50)
        #expect(faces["41 mm"] == 63)
        for name in ["44 mm", "45 mm", "46 mm", "Ultra"] { #expect(faces[name] == 64, "\(name)") }
        // 32 only where nothing more fits; the smallest before the first measurement.
        #expect(WatchTalkLayout.streamFace(visibleHeight: 120, streamMinHeight: 59) == 32)
        #expect(WatchTalkLayout.streamFace(visibleHeight: 0, streamMinHeight: 59) == 32)
        // The Lite badge's room comes out of her face, not her words.
        #expect(WatchTalkLayout.streamFace(visibleHeight: 165, streamMinHeight: 59, extra: 16) == 34)
        // Larger Watches show more lines; the 40 mm keeps three.
        #expect(WatchTalkLayout.streamMinHeight(screenHeight: 257, lineHeight: line) > WatchTalkLayout.streamMinHeight(screenHeight: 197, lineHeight: line))
        #expect(WatchTalkLayout.streamMinHeight(screenHeight: 197, lineHeight: line) < 4 * line)
        #expect(WatchTalkLayout.streamMinHeight(screenHeight: 100, lineHeight: line) == 54)
        // Her words stay up from the first chunk until the next turn resets the stream.
        #expect(!WatchTalkLayout.showsStream(streamText: ""))
        #expect(WatchTalkLayout.showsStream(streamText: "Hi! "))
    }

    /// care-after: a crisis card that comes before any of her words has their room at once, on every Watch.
    @Test func theCrisisCardHasHerWordsRoomBeforeAnyOfThem() throws {
        #expect(WatchTalkLayout.room(streamText: "", cardUp: true) == .card)
        #expect(WatchTalkLayout.room(streamText: "", cardUp: false) == .lines)
        #expect(WatchTalkLayout.room(streamText: "I'm", cardUp: true) == .words && WatchTalkLayout.room(streamText: "I'm", cardUp: false) == .words)
        for screen in [197.0, 215, 224, 242, 248, 257] {
            let visible = screen - 32
            let words = WatchTalkLayout.streamMinHeight(screenHeight: screen, lineHeight: 18)
            #expect(WatchTalkLayout.cardRoom(visibleHeight: visible) >= words, "\(screen)")
            #expect(WatchTalkLayout.cardRoom(visibleHeight: visible, extra: 20) >= 3 * 18, "with the Lite badge, \(screen)")
            // the lines' layout: her 52 pt face, one 20 pt state line, the buttons and three gaps
            print("WATCH-CARD screen \(Int(screen)) now \(Int(WatchTalkLayout.cardRoom(visibleHeight: visible))) before \(Int(visible - 52 - 20 - WatchTalkLayout.buttonRowHeight - 3 * AmikaSpacing.s))")
        }
        let talk = try #require(try DayContextWipeTests.source("AmikaWatch/Views/WatchViews.swift").components(separatedBy: "struct TalkView").last)
        #expect(TurnCardsTests.inOrder(talk, ["WatchTalkLayout.room(streamText: model.streaming.text, cardUp: model.crisisCard != nil)",
                                              "if room == .words {", "} else if room == .card, model.talk.state.failureAction == nil, let card = model.crisisCard {",
                                              "CrisisCardView(card: card", "ForEach(Array(model.transcript", ".layoutPriority(1)",
                                              "talkStateLabel"]) == nil)
    }

    @Test func homeButtonsAreAtLeast44PointsOnEveryWatch() {
        // Screen widths in points: 40, 41, 42, 44, 45, 46 mm and Ultra.
        for width in [162.0, 176, 187, 184, 198, 208, 205] {
            let columns = WatchHomeLayout.buttonColumns(screenWidth: width, buttons: 4)
            #expect(columns == 2, "\(width)")
            #expect(WatchHomeLayout.buttonWidth(screenWidth: width, columns: columns) >= AmikaSpacing.minTap, "\(width)")
            // The old single row of four was under the minimum on every one of them.
            #expect(WatchHomeLayout.buttonWidth(screenWidth: width, columns: 4) < AmikaSpacing.minTap, "\(width)")
        }
        #expect(WatchHomeLayout.buttonColumns(screenWidth: 162, buttons: 2) == 2)
        #expect(WatchHomeLayout.buttonColumns(screenWidth: 60, buttons: 4) == 1)
        #expect(WatchHomeLayout.avatarSize == 120 && WatchHomeLayout.lastTextLines == 2)
        #expect(WatchHomeLayout.stageHeight >= WatchHomeLayout.avatarSize)
        #expect(AmikaSpacing.watchPrimaryTap == 60)  // spec 4.1: "Tap to Talk" 60 pt
    }

    @Test func swipes() {
        #expect(SwipeDirection.of(dx: -60, dy: 5) == .left)
        #expect(SwipeDirection.of(dx: 60, dy: -5) == .right)
        #expect(SwipeDirection.of(dx: 4, dy: -80) == .up)
        #expect(SwipeDirection.of(dx: 4, dy: 80) == .down)
        #expect(SwipeDirection.of(dx: -20, dy: 0) == nil)  // too short
        #expect(SwipeDirection.of(dx: -50, dy: 40) == nil)  // diagonal
        #expect(WatchSwipe.homeRoute(dx: -60, dy: 0, atBottom: false, holdingToTalk: false) == .digest)
        #expect(WatchSwipe.homeRoute(dx: 0, dy: -60, atBottom: true, holdingToTalk: false) == .settings)
        #expect(WatchSwipe.homeRoute(dx: 0, dy: -60, atBottom: false, holdingToTalk: false) == nil)  // that is a scroll
        #expect(WatchSwipe.homeRoute(dx: -60, dy: 0, atBottom: true, holdingToTalk: true) == nil)  // she is listening
        #expect(WatchSwipe.homeRoute(dx: 60, dy: 0, atBottom: true, holdingToTalk: false) == nil)
        #expect(WatchSwipe.cancelsTalk(dx: 0, dy: 70) && !WatchSwipe.cancelsTalk(dx: 0, dy: -70))
        #expect(!WatchSwipe.cancelsTalk(dx: 70, dy: 0))
    }

    // MARK: settings rows, volume, low battery, background reply, complication

    @Test func settingsRowTexts() {
        #expect(WatchSettingsText.onOff(true) == "On" && WatchSettingsText.onOff(false) == "Off")
        #expect(VoiceSpeed.allCases.map(WatchSettingsText.voiceSpeed) == ["Slow", "Normal", "Fast"])
        #expect(WatchSettingsText.connection(true) == "Connected" && WatchSettingsText.connection(false) == "Disconnected")
        #expect(WatchSettingsText.iMessage(false) == "Requires Mac Bridge" && WatchSettingsText.iMessage(true) == "On")
        #expect(WatchSettingsText.version(short: "1.5", build: "42") == "1.5 (42)")
        #expect(WatchSettingsText.version(short: "1.5", build: nil) == "1.5")
        #expect(WatchSettingsText.version(short: nil, build: "42") == "Unknown")
    }

    @Test func volumeIsClampedAndNeverSilent() {
        #expect(VoiceVolume.clamp(0.54) == 0.5 && VoiceVolume.clamp(2) == 1 && VoiceVolume.clamp(-1) == VoiceVolume.minimum)
        #expect(VoiceVolume.clamp(0) == VoiceVolume.minimum && VoiceVolume.clamp(.nan) == VoiceVolume.standard)
        #expect(VoiceVolume.stored(nil) == 1 && VoiceVolume.stored("loud") == 1 && VoiceVolume.stored(0.0) == 1)
        #expect(abs(VoiceVolume.stored(0.3) - 0.3) < 0.0001)
        #expect(VoiceVolume.percent(0.3) == "30%" && VoiceVolume.percent(1) == "100%")
    }

    @Test func lowBatterySwitchesLookAndTheHourlyToText() {
        #expect(LowBattery.textOnly(batteryLevel: 0.05) && LowBattery.textOnly(batteryLevel: 0.01))
        #expect(!LowBattery.textOnly(batteryLevel: 0.06) && !LowBattery.textOnly(batteryLevel: nil))
        #expect(!LowBattery.textOnly(batteryLevel: -1))  // the simulator: unknown
        #expect(LowBattery.speaksLook(voiceSetting: true, batteryLevel: 0.5))
        #expect(!LowBattery.speaksLook(voiceSetting: true, batteryLevel: 0.04))
        #expect(!LowBattery.speaksLook(voiceSetting: false, batteryLevel: 0.5))
        #expect(LowBattery.textOnlyMessage == "Low battery - Amika voice OFF, text only")  // spec 23.5
        // The same level at which Talk is blocked.
        #expect(TalkGate.block(conditions: DeviceConditions(), batteryLevel: 0.05) == .lowBattery)
    }

    @Test func aReplyInTheBackgroundBecomesANotification() {
        #expect(BackgroundReply.shouldNotify(appActive: false, text: "Hi"))
        #expect(!BackgroundReply.shouldNotify(appActive: true, text: "Hi"))
        #expect(!BackgroundReply.shouldNotify(appActive: false, text: "  "))
        #expect(BackgroundReply.body("  Hi there \n") == "Hi there")
        let long = BackgroundReply.body(String(repeating: "word ", count: 80))
        #expect(long.count == BackgroundReply.maxBody && long.hasSuffix("…"))
    }

    @Test func theComplicationShowsAnApprovalsBadge() {
        func entry(needsReply: Int?, approvals: Int) -> PetComplicationEntry {
            PetComplicationEntry(entry: ComplicationEntry(date: Date(timeIntervalSince1970: 0), hourLabel: "3pm",
                                                          needsReplyCount: needsReply, firstNames: [], digestId: "d",
                                                          staleLabel: nil, isSample: false),
                                 state: .idle, approvals: approvals)
        }
        #expect(entry(needsReply: 0, approvals: 0).approvalsBadge == nil)
        #expect(entry(needsReply: 0, approvals: 3).approvalsBadge == "3")
        #expect(entry(needsReply: 0, approvals: 12).approvalsBadge == "9+")
        // Circular: replies first, else approvals, else nothing. Before any digest an approval still shows.
        #expect(entry(needsReply: 2, approvals: 3).circularBadge?.text == "2")
        #expect(entry(needsReply: 2, approvals: 3).circularBadge?.isApprovals == false)
        #expect(entry(needsReply: 0, approvals: 3).circularBadge?.text == "3")
        #expect(entry(needsReply: nil, approvals: 1).circularBadge?.isApprovals == true)
        #expect(entry(needsReply: 0, approvals: 0).circularBadge == nil)
    }

    @Test func anExpiredLastLookIsPurgedNotJustHidden() {
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        let old = LastLook(text: "desk", at: now.addingTimeInterval(-8 * 24 * 3600))
        let fresh = LastLook(text: "desk", at: now.addingTimeInterval(-3600))
        #expect(LastLook.load(old.data, now: now) == nil)
        #expect(LastLook.mustPurge(old.data, now: now))
        #expect(LastLook.mustPurge(Data("not json".utf8), now: now))
        #expect(!LastLook.mustPurge(fresh.data, now: now))
        #expect(!LastLook.mustPurge(nil, now: now))
    }

    @Test func aReplayIsNotEndedByTheLastTurnsStallClock() {
        var talk = TalkMachine()
        _ = talk.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        _ = talk.handle(.stop, now: 1)
        _ = talk.handle(.typedSent, now: 2)
        _ = talk.handle(.audioPlaying(playsUntil: 5), now: 3)
        _ = talk.handle(.audioFinished, now: 6)
        _ = talk.handle(.replay(text: "hi", fallback: false), now: 100)
        #expect(talk.state == .speaking(text: "hi", fallback: false))
        #expect(!talk.audioStalled(at: 200))
    }

    @Test func anApprovalCardTurnsHomeSwipesOff() {
        #expect(WatchSwipe.homeRoute(dx: -80, dy: 0, atBottom: false, holdingToTalk: false) == .digest)
        #expect(WatchSwipe.homeRoute(dx: -80, dy: 0, atBottom: false, holdingToTalk: false, approvalShowing: true) == nil)
        #expect(WatchSwipe.homeRoute(dx: 0, dy: -80, atBottom: true, holdingToTalk: false, approvalShowing: true) == nil)
    }

    /// The approval card's hold as the view drives it: finger down, ticks, no "up" until the finger lifts.
    /// The ring fills on a tick; the late "up" changes nothing. (The old view sent "up" from the long-press
    /// callback, which could land a few ms before the ring was full and cancel the hold: UI test "the hold did
    /// not approve".)
    @Test func aHeldRingApprovesOnTheTickAndALateReleaseIsIgnored() {
        var hold = ApprovalHold()
        _ = hold.handle(.show(at: 100))
        #expect(hold.handle(.pressDown(at: 101)) == .ringStarted)
        #expect(hold.handle(.tick(at: 101.75)) == .none)
        #expect(hold.handle(.tick(at: 101.8)) == .approve)
        #expect(hold.handle(.pressUp(at: 102.5)) == .none)
        // A tap: down and up at once cancels, and the card can still be held afterwards.
        var tapped = ApprovalHold()
        _ = tapped.handle(.show(at: 100))
        _ = tapped.handle(.pressDown(at: 101))
        #expect(tapped.handle(.pressUp(at: 101.1)) == .ringCancelled)
        #expect(tapped.handle(.pressDown(at: 102)) == .ringStarted)
        #expect(tapped.handle(.tick(at: 102.85)) == .approve)
        // Sliding off the ring is a release.
        #expect(!ApprovalHold.slidAway(dx: 10, dy: 10))
        #expect(ApprovalHold.slidAway(dx: 25, dy: 25))
    }

    /// With the mic denied, no start listens: not the first, not a later tap, not a tap after another failure.
    @Test func aDeniedMicNeverListens() {
        var talk = TalkMachine()
        for t in 0..<4 {
            _ = talk.handle(.tapTalk(reachable: true, micAllowed: false), now: Double(t))
            #expect(talk.state == .failed(.micDenied))
            #expect(talk.state.failureAction == .typeInstead)
        }
        // A scroll that began on her gives no input at all, so the denial stays showing, not Listening.
        var touch = HoldTouch()
        #expect(touch.moved(dx: 0, dy: 0, at: 0) == nil)
        #expect(touch.moved(dx: 0, dy: -40, at: 0.08) == nil)
        #expect(touch.ended(at: 0.1).isEmpty)
        #expect(talk.state == .failed(.micDenied))
    }
}
