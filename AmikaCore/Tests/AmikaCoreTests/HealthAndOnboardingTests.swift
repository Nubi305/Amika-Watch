import Foundation
import Testing
@testable import AmikaCore

@Suite("Health sampling (spec 4.8, 16.3, 17.8)")
struct HealthSamplingPolicyTests {
    let t0 = at(2026, 12, 1, 15)
    var on: AmikaSettings {
        var s = AmikaSettings()
        s.healthContext = true
        return s
    }

    /// Runs checks as (seconds after t0, workout active, low power) and returns the triggers.
    func run(_ policy: inout HealthSamplingPolicy, _ settings: AmikaSettings, authorized: Bool = true,
             _ steps: [(TimeInterval, Bool, Bool)]) -> [HealthTrigger?] {
        steps.map { policy.check(now: t0.addingTimeInterval($0.0), workoutActive: $0.1, settings: settings,
                                 authorized: authorized, lowPower: $0.2) }
    }

    @Test func neverWhenHealthContextIsOff() {
        var policy = HealthSamplingPolicy()
        let off = AmikaSettings()  // opt-in: off by default (spec 2.7)
        let triggers = run(&policy, off, [(0, false, false), (600, true, false), (900, false, false), (1800, false, false)])
        #expect(triggers.allSatisfy { $0 == nil })
        #expect(policy.nextSample(after: t0, settings: off, authorized: true, lowPower: false) == nil)
        #expect(policy.lastSentAt == nil)
    }

    @Test func neverWhenHealthAccessWasDenied() {
        var policy = HealthSamplingPolicy()
        #expect(run(&policy, on, authorized: false, [(0, false, false), (60, true, false)]).allSatisfy { $0 == nil })
        #expect(policy.nextSample(after: t0, settings: on, authorized: false, lowPower: false) == nil)
    }

    @Test func everyFiveMinutes() {
        var policy = HealthSamplingPolicy()
        let triggers = run(&policy, on, [(0, false, false), (299, false, false), (300, false, false), (420, false, false), (600, false, false)])
        #expect(triggers == [.timer, nil, .timer, nil, .timer])
        #expect(policy.nextSample(after: t0.addingTimeInterval(601), settings: on, authorized: true, lowPower: false) == t0.addingTimeInterval(900))
        #expect(HealthSamplingPolicy().nextSample(after: t0, settings: on, authorized: true, lowPower: false) == t0)
    }

    @Test func workoutStartAndEndGoAtOnce() {
        var policy = HealthSamplingPolicy()
        let triggers = run(&policy, on, [(0, false, false), (60, true, false), (120, true, false), (360, true, false),
                                         (400, false, false), (500, false, false)])
        #expect(triggers == [.timer, .workoutStarted, nil, .timer, .workoutEnded, nil])
        #expect(policy.lastSentAt == t0.addingTimeInterval(400), "the next timed sample counts from the last send")
    }

    @Test func lowPowerStopsPollingButNotWorkoutChanges() {
        var policy = HealthSamplingPolicy()
        let triggers = run(&policy, on, [(0, false, true), (600, false, true), (660, true, true), (1200, true, true), (1260, false, true)])
        #expect(triggers == [nil, nil, .workoutStarted, nil, .workoutEnded])
        #expect(policy.nextSample(after: t0, settings: on, authorized: true, lowPower: true) == nil)
    }

    @Test func switchingOnMidWorkoutIsNotAWorkoutStart() {
        var policy = HealthSamplingPolicy()
        _ = run(&policy, AmikaSettings(), [(0, true, false)])
        #expect(run(&policy, on, [(60, true, false)]) == [.timer])
    }

    @Test func buildsTheHealthUpdateMessage() throws {
        let reading = HealthReading(heartRate: 91.6, stepsToday: 6500.4, workoutActive: true, workoutType: "running")
        let message = HealthSamplingPolicy.message(reading, id: "h1", at: t0)
        let d = message.dictionary()
        #expect(d["type"] as? String == "health_update" && d["protocol_version"] as? Int == 1)
        #expect(d["heart_rate"] as? Int == 92 && d["steps_today"] as? Int == 6500)
        #expect(d["workout_active"] as? Bool == true && d["workout_type"] as? String == "running")
        #expect(d["timestamp"] as? Double == t0.timeIntervalSince1970 && d["id"] as? String == "h1")
        #expect(WCMessage(dictionary: d) == message && message.fitsInSendMessage())
    }

    @Test func missingOrBadValuesAreLeftOutNotSentAsZero() {
        let reading = HealthReading(heartRate: .nan, stepsToday: -5, workoutActive: false, workoutType: "running")
        let d = HealthSamplingPolicy.message(reading, id: "h2", at: t0).dictionary()
        #expect(d["heart_rate"] == nil && d["steps_today"] == nil)
        #expect(d["workout_type"] == nil, "no workout type outside a workout")
        #expect(d["workout_active"] as? Bool == false)
    }

    @Test func thePhoneForwardsOnlyWithHealthContextOn() {
        #expect(!HealthSamplingPolicy.phoneShouldForward(settings: AmikaSettings()))
        #expect(HealthSamplingPolicy.phoneShouldForward(settings: on))
    }
}

@Suite("Onboarding (spec 16.2)")
struct OnboardingFlowTests {
    let okTest = ConnectionTest(bridge: .ok, openAmika: .ok)

    /// Drives a flow through events; returns the steps after each.
    func drive(_ flow: inout OnboardingFlow, _ events: [OnboardingEvent]) -> [OnboardingStep] {
        events.map { flow.handle($0); return flow.step }
    }

    @Test func theWholeFirstRunInTheSpecsOrder() {
        var flow = OnboardingFlow()
        #expect(flow.step == .checks && !flow.canUseDemoMode)
        // The iPhone's flow: the microphone is the Watch's prompt, so its screen explains and goes on (.later). Her mind
        // after the disclaimer; the Watch, then the Mac (added here, so the Bridge and then mail, which lives there).
        // Health and Camera are asked at first use (easy setup), not here.
        let steps = drive(&flow, [.next, .next, .next, .chooseMind(.later), .answered(granted: true), .next,
                                  .next, .addMac, .tested(okTest), .next, .skip, .tried(.talk), .next, .next, .next])
        #expect(steps == [.welcome, .disclaimer, .mind, .permission(.notifications), .permission(.microphone),
                          .watch, .mac, .bridgeSetup, .bridgeSetup, .permission(.mail), .demo, .demo, .crisisCountry,
                          .defaults, .done])
        #expect(flow.mode == .live && flow.tried == [.talk])
        #expect(flow.answers == [.notifications: .granted, .microphone: .later, .mail: .skipped])
        #expect(!flow.settings.healthContext, "Health Context stays off (its default) until turned on in Settings")
    }

    @Test func permissionsAreAskedInOrderWithWhy() {
        #expect(OnboardingPermission.allCases == [.notifications, .microphone, .health, .camera, .mail])
        #expect(OnboardingPermission.notifications.why == "So Amika can tap you every hour")
        #expect(OnboardingPermission.microphone.why == "So she can hear you" && OnboardingPermission.microphone.device == .watch)
        #expect(OnboardingPermission.health.why == "So she knows your heart rate / workout")
        #expect(OnboardingPermission.health.note == "Amika's health comments are not medical advice.")
        #expect(OnboardingPermission.camera.note?.contains("deleted") == true && OnboardingPermission.camera.device == .phone)
        #expect(OnboardingPermission.allCases.filter(\.canSkip) == [.health, .camera, .mail])
        #expect(OnboardingPermission.allCases.allSatisfy { !$0.why.isEmpty && !$0.title.isEmpty })
    }

    @Test func notificationsAndMicrophoneHaveNoSkipButADenialMovesOn() {
        var flow = OnboardingFlow(device: .watch)
        _ = drive(&flow, [.next, .next, .next, .chooseMind(.later)])
        #expect(flow.step == .permission(.notifications) && !flow.asksHere(.notifications) && flow.canGoNext)
        _ = drive(&flow, [.next])
        #expect(flow.step == .permission(.microphone) && flow.answers[.notifications] == .later)
        let skipped = flow.handle(.skip)
        #expect(!flow.canSkip && !skipped && flow.step == .permission(.microphone))
        let continued = flow.handle(.next)
        #expect(!continued && !flow.canGoNext && flow.step == .permission(.microphone), "Continue needs the prompt's answer")
        _ = drive(&flow, [.answered(granted: false)])
        #expect(flow.step == .watch && flow.answers[.microphone] == .denied, "a denial moves on")
        // On the iPhone it is the notifications prompt that needs an answer, and the microphone that is explained.
        var phone = OnboardingFlow()
        _ = drive(&phone, [.next, .next, .next, .chooseMind(.later)])
        let phoneSkipped = phone.handle(.skip), phoneContinued = phone.handle(.next)
        #expect(!phoneSkipped && !phoneContinued && phone.step == .permission(.notifications))
        _ = drive(&phone, [.answered(granted: false)])
        #expect(phone.step == .permission(.microphone) && phone.answers[.notifications] == .denied)
        let answeredElsewhere = phone.handle(.answered(granted: true))
        #expect(!answeredElsewhere && phone.step == .permission(.microphone), "the iPhone cannot answer the Watch's prompt")
    }

    @Test func demoModeFromAnyStepAfterWelcome() {
        var reached: [OnboardingStep] = []
        var probe = OnboardingFlow()
        let events: [OnboardingEvent] = [.next, .next, .next, .chooseMind(.later), .answered(granted: true), .next, .next,
                                         .addMac, .tested(okTest), .next, .skip, .next, .next]
        for event in events {
            reached.append(probe.step)
            probe.handle(event)
        }
        reached.append(probe.step)
        #expect(reached.count == 14 && reached.last == .defaults)
        for (i, _) in reached.enumerated() {
            var flow = OnboardingFlow()
            for event in events.prefix(i) { flow.handle(event) }
            // Live here: a Mac answered or her mind is coming (Later is live too, as Lite, but Demo Mode stays offered).
            let before = flow.step, live = flow.connection?.bridgeOK == true || flow.mindChoice == .download
            let accepted = flow.handle(.useDemoMode)
            // Once the Bridge answered there is nothing to skip (review of v15-onboarding): the flow ends live.
            // Her mind's step has Later instead (easy setup: "Demo" is not read before she is chosen).
            let allowed = before != .checks && before != .welcome && before != .disclaimer && before != .mind && !live
            #expect(accepted == allowed, "\(before)")
            #expect(flow.step == (allowed ? .done : before) && flow.mode == (allowed ? .demo : nil))
        }
        #expect(OnboardingFlow.demoButton == "Skip Setup, Use Demo Mode")
    }

    @Test func bridgeSetupNeedsAPassingTestToContinue() {
        var flow = OnboardingFlow(known: [.notifications: .granted, .microphone: .granted, .health: .skipped, .camera: .skipped,
                                          .mail: .skipped])
        _ = drive(&flow, [.next, .next, .next, .chooseMind(.later), .next, .addMac])
        let untested = flow.handle(.next)
        #expect(flow.step == .bridgeSetup && !flow.canGoNext && !untested)
        let failed = ConnectionTest.evaluate(health: .failure(.unreachable("timed out")), keyCheck: .failure(.unreachable("timed out")))
        _ = drive(&flow, [.tested(failed)])
        let afterFailure = flow.handle(.next)
        #expect(!afterFailure && flow.step == .bridgeSetup && flow.checks[.bridgeReachable] == .failed)
        let brainDown = ConnectionTest(bridge: .ok, openAmika: .failed)
        _ = drive(&flow, [.tested(brainDown), .next])
        #expect(flow.step == .demo, "OpenAmika down is not a blocker: the Bridge answers with fallback text")
        #expect(flow.checks[.openAmikaUp] == .failed && flow.checks[.bridgeReachable] == .ok)
    }

    @Test func checksStepAndAllGreen() {
        var flow = OnboardingFlow()
        #expect(OnboardingCheck.allCases.map(\.title) == ["Watch paired", "Bridge reachable", "OpenAmika running"])
        #expect(!flow.allChecksGreen && flow.checks[.bridgeReachable] == .unknown)
        flow.handle(.checked([.watchPaired: .ok, .bridgeReachable: .ok, .openAmikaUp: .failed]))
        #expect(!flow.allChecksGreen && flow.checks[.openAmikaUp] == .failed)
        flow.handle(.checked([.openAmikaUp: .ok]))
        #expect(flow.allChecksGreen && flow.step == .checks)
        #expect(OnboardingCheck.allCases.allSatisfy { !$0.fix.isEmpty })
    }

    @Test func knownPermissionsAreNotAskedAgain() {
        var flow = OnboardingFlow(known: [.notifications: .granted, .microphone: .denied, .camera: .granted])
        _ = drive(&flow, [.next, .next, .next, .chooseMind(.later)])
        #expect(flow.step == .watch && flow.shown == [.health, .mail],
                "Health is asked at first use and mail lives on the Mac: neither is asked on the default path")
    }

    @Test func defaultsAreTheSpecsAndCanBeChanged() {
        var flow = OnboardingFlow(known: Dictionary(uniqueKeysWithValues: OnboardingPermission.allCases.map { ($0, .skipped) }))
        _ = drive(&flow, [.next, .next, .next, .chooseMind(.later), .next, .addMac, .tested(okTest), .next, .next, .next])
        #expect(flow.step == .defaults)
        let s = flow.settings
        #expect(s.voice && s.hourlyTimeVoice && s.manualLook && !s.autoLook)
        #expect(s.quietHours.enabled && s.quietHours.start.text == "23:00" && s.quietHours.end.text == "07:00")
        flow.settings.autoLook = true
        _ = drive(&flow, [.next])
        #expect(flow.step == .done && flow.mode == .live && flow.settings.autoLook)
    }

    @Test func reonboardingWhenTheBridgeMoved() {
        var settings = AmikaSettings()
        settings.voiceSpeed = .fast
        var flow = OnboardingFlow.reonboarding(settings: settings, known: [.notifications: .granted])
        #expect(flow.step == .bridgeSetup && flow.reason == .bridgeMoved && flow.canUseDemoMode)
        _ = drive(&flow, [.tested(okTest), .next])
        #expect(flow.step == .done && flow.mode == .live && flow.settings.voiceSpeed == .fast)
    }

    @Test func resumesAfterTheAppIsKilled() throws {
        var flow = OnboardingFlow()
        _ = drive(&flow, [.next, .next, .next, .chooseMind(.download), .answered(granted: true)])
        let restored = try JSONDecoder().decode(OnboardingFlow.self, from: try JSONEncoder().encode(flow))
        #expect(restored == flow && restored.step == .permission(.microphone))
    }

    @Test func mockDigestUnlessMailIsConnected() {
        #expect(OnboardingFlow().showsMockDigest)
        #expect(!OnboardingFlow(known: [.mail: .granted]).showsMockDigest)
        #expect(OnboardingFlow(known: [.mail: .skipped]).showsMockDigest)
    }

    @Test func welcomeCarriesTheDisclaimer() {
        #expect(OnboardingFlow.welcomeTitle == "Meet Amika on your wrist")
        #expect(OnboardingFlow.disclaimer == "Amika is an AI companion, not a medical professional.")
    }
}

@Suite("Test Connection, Bridge moved, Demo Mode (spec 16.2)")
struct ConnectionAndDemoTests {
    func health(_ brain: String) throws -> HealthResponse {
        var h = try JSONDecoder().decode(HealthResponse.self, from: try fixture("health.json"))
        h.openamika = brain
        return h
    }

    @Test func unreachableShowsTheExactErrorAndHowToFix() {
        let test = ConnectionTest.evaluate(health: .failure(.unreachable("Could not connect")), keyCheck: .success(()))
        #expect(test.bridge == .failed && test.openAmika == .unknown && !test.bridgeOK)
        #expect(test.error == "Bridge offline - Check Mac is on")
        for word in ["Firewall", "Mac asleep", "Wrong IP"] { #expect(test.hints.contains { $0.contains(word) }, "\(word)") }
    }

    @Test func aWrongKeyFailsEvenThoughHealthAnswers() throws {
        let test = ConnectionTest.evaluate(health: .success(try health("up")), keyCheck: .failure(.unauthorized))
        #expect(test.bridge == .failed && test.openAmika == .ok && test.error == "Bridge auth failed - Check API key")
        #expect(test.hints.first?.contains("BRIDGE_API_KEY") == true)
    }

    @Test func openAmikaStates() throws {
        let up = ConnectionTest.evaluate(health: .success(try health("up")), keyCheck: .success(()))
        #expect(up == ConnectionTest(bridge: .ok, openAmika: .ok, error: nil, hints: []))
        let down = ConnectionTest.evaluate(health: .success(try health("down")), keyCheck: .success(()))
        #expect(down.bridgeOK && down.openAmika == .failed && down.error == "OpenAmika down - Restart OpenAmika")
        let mock = ConnectionTest.evaluate(health: .success(try health("mock")), keyCheck: .success(()))
        #expect(mock.bridgeOK && mock.openAmika == .ok && mock.hints.contains { $0.contains("mock") })
        let odd = ConnectionTest.evaluate(health: .success(try health("weird")), keyCheck: .success(()))
        #expect(odd.openAmika == .failed, "an unknown status is not reported as running")
    }

    @Test func everyClientErrorHasAFix() {
        let errors: [BridgeError] = [.unauthorized, .rateLimited, .unreachable("x"), .badStatus(500), .invalidResponse, .insecureURL("x")]
        #expect(errors.allSatisfy { !ConnectionTest.hints(for: $0).isEmpty })
    }

    @Test func bridgeMovedPrompt() throws {
        let saved = try #require(URL(string: "http://192.168.1.10:8000"))
        #expect(BridgeMoved.prompt(saved: nil, discovered: [saved], failuresInARow: 9) == nil)
        #expect(BridgeMoved.prompt(saved: saved, discovered: [URL(string: "http://192.168.1.10:8000/")!], failuresInARow: 0) == nil)
        #expect(BridgeMoved.prompt(saved: saved, discovered: [URL(string: "http://192.168.1.23:8000")!], failuresInARow: 0)
                == "Bridge moved? Re-scan")
        #expect(BridgeMoved.prompt(saved: saved, discovered: [URL(string: "http://192.168.1.10:9000")!], failuresInARow: 0) != nil)
        #expect(BridgeMoved.prompt(saved: saved, discovered: [], failuresInARow: 2) == nil)
        #expect(BridgeMoved.prompt(saved: saved, discovered: [], failuresInARow: 3) == "Bridge moved? Re-scan")
        // The same PC on Wi-Fi and Ethernet, over IPv4 and IPv6, or a second Bridge on the LAN: the saved one is there.
        let alsoFound = [saved, URL(string: "http://[fe80::1]:8000")!, URL(string: "http://192.168.1.44:8000")!]
        #expect(BridgeMoved.prompt(saved: saved, discovered: alsoFound, failuresInARow: 0) == nil)
        #expect(BridgeMoved.prompt(saved: saved, discovered: alsoFound.reversed(), failuresInARow: 0) == nil)
        #expect(BridgeMoved.prompt(saved: saved, discovered: alsoFound, failuresInARow: 3) == "Bridge moved? Re-scan")
    }

    @Test func demoModeWhenThereIsNothingRealToShow() {
        // Demo Mode only after "Skip Setup, Use Demo Mode" (or an install that never ran first run): easy setup review E1.
        #expect(DemoMode.shouldUse(skippedSetup: true, bridgeConfigured: false, bridgeReachable: nil, hasRealDigest: false))
        #expect(DemoMode.shouldUse(skippedSetup: true, bridgeConfigured: true, bridgeReachable: false, hasRealDigest: false))
        #expect(!DemoMode.shouldUse(bridgeConfigured: false, bridgeReachable: nil, hasRealDigest: false), "finished live")
        #expect(!DemoMode.shouldUse(bridgeConfigured: true, bridgeReachable: false, hasRealDigest: true), "real digest + offline banner")
        #expect(!DemoMode.shouldUse(bridgeConfigured: true, bridgeReachable: nil, hasRealDigest: false))
        #expect(!DemoMode.shouldUse(bridgeConfigured: true, bridgeReachable: true, hasRealDigest: false))
        #expect(DemoMode.banner == "Demo Mode - Connect Bridge in Settings")
    }

    @Test func demoModeIsNeverABlankScreen() throws {
        let now = at(2026, 12, 1, 15)
        let digest = DemoMode.digest(now: now, timeZone: TimeZone(identifier: "America/New_York")!)
        #expect(!digest.items.isEmpty && digest.needsReplyCount == 2 && !digest.summary.isEmpty && !DemoMode.greeting.isEmpty)
        #expect(digest.needsReplyCount == digest.items.filter { $0.urgency == .needsReply }.count)
        #expect(digest.items.allSatisfy { $0.receivedDate.map { $0 < now } == true })
        let roundTrip = try JSONDecoder().decode(DigestResponse.self, from: try JSONEncoder().encode(digest))
        #expect(roundTrip == digest)
        let face = ComplicationTimeline.build(now: now, digest: ComplicationDigest(digest: digest, receivedAt: now),
                                              calendar: newYork(), clock: .twelve).entries[0]
        #expect(face.text(.rectangular) == "3pm - Amika: 2 need you - Sarah, Mike")
        let reply = DemoMode.reply(to: "Hi Amika")
        #expect(reply.fallback && reply.audio == nil && !reply.text.isEmpty)
        var talk = TalkMachine()
        talk.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        talk.handle(.recordingEnded(hadAudio: true), now: 2)
        talk.handle(.reply(text: reply.text, hasAudio: reply.audio != nil, fallback: reply.fallback), now: 3)
        #expect(talk.state == .speaking(text: reply.text, fallback: true), "spoken by the system voice, not silent")
    }
}
