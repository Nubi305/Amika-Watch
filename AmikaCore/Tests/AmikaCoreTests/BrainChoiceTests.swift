import Foundation
import Testing
@testable import AmikaCore

// The iPhone as her mind for live turns (BrainChoice.swift, docs/PHONE_BRAIN.md, D-70). The on-device model exists on
// no runner: every model here is a fake that hands out the snapshots a real one would.

private func speed(mac: [Double], at: TimeInterval = 1_000) -> BrainSpeed {
    var s = BrainSpeed()
    for ms in mac { s.record(.mac, firstWordMs: ms, at: at) }
    return s
}

private func decide(_ setting: BrainSetting = .auto, need: MacNeed? = nil, available: Bool = true, away: Bool = false,
                    mac: [Double] = []) -> BrainChoice {
    BrainChoice.decide(setting: setting, need: need, iPhoneAvailable: available, macAway: away, speed: speed(mac: mac), now: 2_000)
}

@Suite("Phone brain: who answers")
struct BrainChoiceRuleTests {
    @Test func autoIsTheDefaultAndEachSettingSaysWhatItDoes() {
        #expect(BrainSetting(rawValue: "") == nil && BrainSetting.allCases.map(\.title) == ["Auto", "Mac", "iPhone"])
        #expect(BrainSetting.allCases.allSatisfy { !$0.explanation.isEmpty })
    }

    @Test func whatOnlyTheMacHasAlwaysGoesToTheMac() {
        for setting in BrainSetting.allCases {
            for need in MacNeed.allCases {
                let choice = decide(setting, need: need, mac: [9_000, 9_000, 9_000])
                #expect(choice.brain == .mac && choice.reason == .needsMac(need))
            }
        }
    }

    @Test func noModelOnTheIPhoneMeansTheMac() {
        for setting in BrainSetting.allCases {
            #expect(decide(setting, available: false, away: true).reason == .iPhoneUnavailable)
        }
    }

    @Test func theSettingDecidesWhenItIsNotAuto() {
        #expect(decide(.mac, away: true, mac: [9_000, 9_000, 9_000]) == BrainChoice(brain: .mac, reason: .setToMac))
        #expect(decide(.iPhone, mac: [100, 100, 100]) == BrainChoice(brain: .iPhone, reason: .setToIPhone))
    }

    @Test func autoTakesTheIPhoneWhenTheMacIsAway() {
        #expect(decide(away: true) == BrainChoice(brain: .iPhone, reason: .macAway))
    }

    @Test func autoNeedsThreeMacTurnsBeforeItCallsTheMacSlow() {
        #expect(decide(mac: []).reason == .macUnknown)
        #expect(decide(mac: [9_000, 9_000]) == BrainChoice(brain: .mac, reason: .macUnknown))
        #expect(decide(mac: [9_000, 9_000, 9_000]).brain == .iPhone)
    }

    @Test func autoReadsTheMedianOfTheMacsLastFiveTurns() {
        #expect(decide(mac: [8_000, 8_100, 8_200]) == BrainChoice(brain: .iPhone, reason: .macSlow(8_100)))
        #expect(decide(mac: [900, 1_000, 1_100]) == BrainChoice(brain: .mac, reason: .macFast(1_000)))
        // Exactly the limit is not slow; one ms over it is.
        #expect(decide(mac: [3_000, 3_000, 3_000]).brain == .mac)
        #expect(decide(mac: [3_001, 3_001, 3_001]).brain == .iPhone)
        // One slow turn among fast ones does not move Auto; nor do old slow turns beyond the last five.
        #expect(decide(mac: [800, 900, 20_000, 1_000, 950]).brain == .mac)
        #expect(decide(mac: [9_000, 9_000, 9_000, 9_000, 9_000, 700, 800, 900, 1_000, 1_100]).reason == .macFast(900))
        // Even counts: the mean of the middle two.
        #expect(BrainSpeed.median([1, 2, 3, 10]) == 2.5 && BrainSpeed.median([]) == nil)
    }

    @Test func aProbeCountsAsAMacMeasurementScaledToATurn() {
        // A probe alone (no turn measured yet) counts too, as a turn would take: probeScale times its time.
        var probes = BrainSpeed()
        for _ in 0..<3 { probes.record(.mac, firstWordMs: 500, at: 1_000, probe: true) }
        #expect(BrainChoice.decide(setting: .auto, need: nil, iPhoneAvailable: true, macAway: false, speed: probes, now: 1_100)
                == BrainChoice(brain: .mac, reason: .macFast(500 * BrainSpeed.probeScale)))
        #expect(BrainSpeed.turnEquivalentMs(.init(firstWordMs: 1_000, at: 0)) == 1_000)
        #expect(BrainSpeed.turnEquivalentMs(.init(firstWordMs: 1_000, at: 0, probe: true)) == 1_000 * BrainSpeed.probeScale)
        // A Mac that really got fast comes back: its probes fall well under the limit.
        var faster = speed(mac: [8_000, 8_000, 8_000])
        for _ in 0..<3 { faster.record(.mac, firstWordMs: 300, at: 3_000, probe: true) }
        #expect(BrainChoice.decide(setting: .auto, need: nil, iPhoneAvailable: true, macAway: false, speed: faster, now: 3_100).brain == .mac)
    }

    @Test func autoDoesNotFlapWhenProbesFollowSlowTurns() {
        // intel-waits: 3 Mac turns at 8000 ms put the turn on the iPhone; 3 probes at 1200 ms (the same slow Mac, timed
        // without network, context or voice) must not bring it back. Before, a probe counted as a turn: it flapped.
        var s = speed(mac: [8_000, 8_000, 8_000])
        #expect(BrainChoice.decide(setting: .auto, need: nil, iPhoneAvailable: true, macAway: false, speed: s, now: 3_000).brain == .iPhone)
        for n in 0..<3 {
            s.record(.mac, firstWordMs: 1_200, at: 3_000 + Double(n), probe: true)
            let choice = BrainChoice.decide(setting: .auto, need: nil, iPhoneAvailable: true, macAway: false, speed: s, now: 3_100)
            #expect(choice.brain == .iPhone, "after probe \(n + 1)")
        }
        #expect(BrainSpeed.probeScale * 1_200 > BrainChoice.slowMs)
    }

    @Test func theLineSaysWhy() {
        #expect(decide(mac: [8_100, 8_100, 8_100]).line == "iPhone: your Mac's first word took 8.1 s (median of its last 5 turns, limit 3.0 s)")
        #expect(decide(away: true).line == "iPhone: your Mac cannot be reached")
        #expect(decide(need: .look).line == "Mac: a Look needs the Mac")
        #expect(decide(mac: [1]).line == "Mac: fewer than 3 Mac turns measured yet")
        #expect(decide(available: false).line.contains("Apple's model is not available"))
    }

    @Test func afterTheIPhoneFailsTheMacGetsTheSameTurn() {
        #expect(BrainChoice.afterIPhoneFailure(sentAnything: false, macAway: false) == .askMac)
        #expect(BrainChoice.afterIPhoneFailure(sentAnything: false, macAway: true) == .errorPath)
        #expect(BrainChoice.afterIPhoneFailure(sentAnything: true, macAway: false) == .endAsBroken)
        #expect(BrainChoice.afterIPhoneFailure(sentAnything: true, macAway: true) == .endAsBroken)
    }
}

@Suite("Phone brain: what only the Mac has")
struct MacNeedTests {
    @Test func looksMailApprovalsAndToolsAreTheMacs() {
        #expect(MacNeed.of("Amika, look") == .look)
        #expect(MacNeed.of("What do you see on my desk?") == .look)
        #expect(MacNeed.of("Do I have any new emails?") == .mail)
        #expect(MacNeed.of("Anything in my inbox that needs a reply?") == .mail)
        #expect(MacNeed.of("Read me the message from Dana") == .mail)
        #expect(MacNeed.of("Approve it") == .approvals)
        #expect(MacNeed.of("What's the weather tomorrow?") == .tools)
        #expect(MacNeed.of("Turn off the lights") == .tools)
        #expect(MacNeed.of("Schedule a meeting with Dana at 3") == .tools)  // a change to his calendar
        #expect(MacNeed.of("Add lunch to my calendar") == .tools)
    }

    /// docs/briefs/phone-hands.md: reminders, timers, alarms and reading his calendar are the iPhone's own hands now
    /// (Hands.swift), whoever answers; with the Mac as her mind and reachable, the Bridge still does them.
    @Test func handsTurnsAreNoLongerOnlyTheMacs() {
        for text in ["Remind me to call mom at six", "remind me at 5 to answer Dana's email", "Set a timer for 10 minutes",
                     "Set an alarm for 7am", "Cancel my reminders", "What’s on my calendar", "Do I have any meetings tomorrow?"] {
            #expect(MacNeed.of(text) == nil, "\(text)")
            #expect(Hands.intent(text) != nil, "\(text)")
        }
        // A Look stays a Look, whatever else the words hold.
        #expect(MacNeed.of("Amika, look") == .look)
        #expect(MacNeed.allCases == [.look, .mail, .approvals, .tools])
    }

    @Test func ordinaryTalkStaysWithWhoeverIsFaster() {
        for text in ["How was your day?", "I'm tired.", "Tell me something nice", "My job was rough today",
                     "I had an idea for dinner", "Do you remember my dog's name?", "Are you an AI?", ""] {
            #expect(MacNeed.of(text) == nil, "\(text)")
        }
    }
}

@Suite("Phone brain: speed memory")
struct BrainSpeedTests {
    @Test func keepsTheLastTenPerMind() {
        var s = BrainSpeed()
        for i in 0..<14 { s.record(.mac, firstWordMs: Double(i), at: Double(i)) }
        s.record(.iPhone, firstWordMs: 400, firstSoundMs: 650, at: 1)
        #expect(s.samples(.mac).count == 10 && s.samples(.mac).first?.firstWordMs == 4 && s.newest(.mac)?.firstWordMs == 13)
        #expect(s.samples(.iPhone) == [BrainSpeed.Sample(firstWordMs: 400, firstSoundMs: 650, at: 1)])
        #expect(s.medianFirstSoundMs(.iPhone) == 650 && s.medianFirstSoundMs(.mac) == nil)
    }

    @Test func aBadNumberIsNotASpeed() {
        var s = BrainSpeed()
        s.record(.mac, firstWordMs: .nan, at: 1)
        s.record(.mac, firstWordMs: -1, at: 1)
        s.record(.mac, firstWordMs: .infinity, at: 1)
        #expect(s.samples(.mac).isEmpty)
    }

    @Test func survivesARelaunchAndReadsOlderDataAndGarbage() throws {
        var s = BrainSpeed()
        s.record(.mac, firstWordMs: 8_000, firstSoundMs: 9_500, at: 10)
        s.record(.mac, firstWordMs: 1_500, at: 20, probe: true)
        #expect(BrainSpeed.decoded(s.encoded) == s)
        let older = #"{"mac":[{"firstWordMs":7000,"at":5}],"iPhone":[]}"#.data(using: .utf8)
        #expect(BrainSpeed.decoded(older).samples(.mac) == [BrainSpeed.Sample(firstWordMs: 7_000, at: 5)])
        #expect(BrainSpeed.decoded(Data("nope".utf8)) == BrainSpeed() && BrainSpeed.decoded(nil) == BrainSpeed())
        s.wipe()
        #expect(s == BrainSpeed())
    }

    @Test func theTurnClockStopsAtTheFirstWordAndFirstSound() throws {
        var clock = BrainTurnClock(brain: .iPhone, startedAt: 100)
        #expect(clock.sample == nil)  // she never spoke: not a speed
        clock.word(at: 100.4)
        clock.word(at: 101)  // later words change nothing
        clock.sound(at: 100.9)
        let sample = try #require(clock.sample)
        #expect(abs(sample.firstWordMs - 400) < 0.01 && abs((sample.firstSoundMs ?? 0) - 900) < 0.01 && sample.at == 100 && !sample.probe)
    }

    @Test func theLabShowsBothMindsAndAutosPick() {
        var s = speed(mac: [8_000, 8_200, 8_100])
        s.record(.mac, firstWordMs: 1_300, at: 9, probe: true)
        s.record(.iPhone, firstWordMs: 640, firstSoundMs: 1_100, at: 9)
        #expect(BrainLab.summary(.mac, speed: s) == "Mac: first word 8.1 s, first sound no voice measured (median of the last 4; 4 kept)")
        #expect(BrainLab.summary(.iPhone, speed: BrainSpeed()) == "iPhone: not measured yet")
        let rows = BrainLab.turns(.mac, speed: s)
        #expect(rows.count == 4 && rows[0].title == "1.3 s to her first word" && rows[0].detail.hasPrefix("probe"))
        #expect(BrainLab.turns(.iPhone, speed: s).first?.title == "640 ms to her first word")
        #expect(BrainLab.autoNow(iPhoneAvailable: true, macAway: false, speed: s, now: 10).hasPrefix("Auto would pick the iPhone: "))
        #expect(BrainLab.autoNow(iPhoneAvailable: false, macAway: false, speed: s, now: 10).hasPrefix("Auto would pick the Mac: "))
    }
}

@Suite("Phone brain: the probe")
struct BrainProbeTests {
    @Test func atMostEveryThirtyMinutesOnlyUnderAutoWithTheMacThereAndNoTalk() {
        #expect(BrainProbe.due(setting: .auto, macReachable: true, talking: false, lastAskedAt: nil, now: 0))
        #expect(!BrainProbe.due(setting: .auto, macReachable: true, talking: false, lastAskedAt: 0, now: 29 * 60))
        #expect(BrainProbe.due(setting: .auto, macReachable: true, talking: false, lastAskedAt: 0, now: 30 * 60))
        #expect(!BrainProbe.due(setting: .auto, macReachable: false, talking: false, lastAskedAt: nil, now: 0))
        #expect(!BrainProbe.due(setting: .auto, macReachable: true, talking: true, lastAskedAt: nil, now: 0))
        #expect(!BrainProbe.due(setting: .mac, macReachable: true, talking: false, lastAskedAt: nil, now: 0))
        #expect(!BrainProbe.due(setting: .iPhone, macReachable: true, talking: false, lastAskedAt: nil, now: 0))
        #expect(BrainProbe.due(setting: .auto, macReachable: true, talking: false, lastAskedAt: 5_000, now: 10))  // clock set back
    }
}

@Suite("Phone brain: memory")
struct PhoneMemoryTests {
    @Test func theRecallFixtureIsHerBrainsOwnBlock() throws {
        let recall = try JSONDecoder().decode(BrainRecall.self, from: try fixture("phone_recall_response.json"))
        #expect(recall.fromBrain && !recall.asksAI && recall.core == ["His name is Sam."])
        let memory = PhoneMemory.forTurn(recall: recall, cache: PhoneMemoryCache())
        #expect(!memory.fromCache && memory.block == recall.block)  // the same lines her own turn would get
    }

    @Test func lateOrEmptyRecallUsesTheCachedCoreFacts() {
        var cache = PhoneMemoryCache()
        let first = cache.update(from: BrainRecall(core: ["His name is Sam.", "He lives in Larkhaven."], source: "brain"), now: 5)
        let late = cache.update(from: BrainRecall(core: ["Something else."], source: "none"), now: 6)  // "none" never changes it
        #expect(first && !late)
        #expect(cache.core == ["His name is Sam.", "He lives in Larkhaven."] && cache.savedAt == 5)
        for recall in [nil, BrainRecall(source: "none")] {
            let memory = PhoneMemory.forTurn(recall: recall, cache: cache)
            #expect(memory.fromCache && memory.facts == cache.core && memory.moments.isEmpty)
            #expect(memory.block == "What you remember about him:\n- His name is Sam.\n- He lives in Larkhaven.")
        }
        // Her memory wiped on the Mac: an empty answer from her brain empties the cache too.
        let wiped = cache.update(from: BrainRecall(source: "brain"), now: 7)
        #expect(wiped && cache.core.isEmpty)
        #expect(PhoneMemory.forTurn(recall: nil, cache: cache).block.isEmpty)
        cache.wipe()
        #expect(cache == PhoneMemoryCache())
    }

    @Test func theBlockIsCleanedAndCutByWholeLines() {
        let long = (0..<20).map { "Fact number \($0) about him, long enough to count for something here." }
        let memory = PhoneMemory(facts: long, moments: ["A moment."], fromCache: false)
        let block = memory.block
        #expect(block.count <= PhoneMemory.maxChars && block.hasPrefix("What you remember about him:\n- Fact number 0"))
        #expect(!block.hasSuffix(":"))
        let odd = PhoneMemory(facts: ["  ", "Line\nbreak\u{0}"], moments: [], fromCache: false)
        #expect(odd.block == "What you remember about him:\n- Line break")
    }
}

@Suite("Phone brain: filing her turns")
struct PhoneTurnOutboxTests {
    /// The outbox drops a turn older than a week, so these tests read their own clock, five minutes after the turns' date.
    let now = Date(timeIntervalSince1970: 1_796_252_700)  // 2026-12-02T23:05:00Z
    func turn(_ id: String, user: String = "hi", amika: String = "hello") -> PhoneTurn {
        PhoneTurn(turnId: id, sessionId: "phone-\(id)", user: user, amika: amika, at: "2026-12-02T23:00:00Z")
    }

    @Test func boundedDedupedAndKeepsItsOrderThroughAFailedUpload() {
        var box = PhoneTurnOutbox()
        box.append(turn("a"), now: now)
        box.append(turn("a"), now: now)  // the same turn twice: once
        box.append(turn("empty", user: " "), now: now)
        box.append(turn("empty2", amika: ""), now: now)
        #expect(box.pending.map(\.turnId) == ["a"])
        for i in 0..<(PhoneTurnOutbox.capacity + 2) { box.append(turn("t\(i)"), now: now) }
        #expect(box.pending.count == PhoneTurnOutbox.capacity && box.dropped == 3 && box.pending.first?.turnId == "t2")
        let batch = box.drain()
        #expect(box.isEmpty && batch.count == PhoneTurnOutbox.capacity)
        box.append(turn("newer"), now: now)
        box.restore(batch, now: now)
        #expect(box.pending.last?.turnId == "newer" && box.pending.count == PhoneTurnOutbox.capacity)
        box.wipe()
        #expect(box == PhoneTurnOutbox())
    }

    @Test func survivesARelaunchAndDeleteAllWipesEveryKeyOfThisPath() throws {
        var box = PhoneTurnOutbox()
        box.append(turn("a"), now: now)
        let data = try JSONEncoder().encode(box)
        #expect(try JSONDecoder().decode(PhoneTurnOutbox.self, from: data) == box)
        let keys = [BrainSetting.storageKey, BrainSpeed.storageKey, PhoneMemoryCache.storageKey, PhoneTurnOutbox.storageKey]
        #expect(Set(DeleteAll.keysToRemove(from: keys + ["amika.bridgeURL"])) == Set(keys))
    }

    @Test func theUploadIsTheBridgesShape() throws {
        let expected = try JSONDecoder().decode(PhoneTurnsUpload.self, from: try fixture("phone_turns_request.json"))
        let mine = PhoneTurnsUpload(turns: [PhoneTurn(turnId: "phone-7F3A", sessionId: "s-phone-1", user: expected.turns[0].user,
                                                      amika: expected.turns[0].amika, at: expected.turns[0].at)])
        #expect(mine == expected)
        let object = try JSONSerialization.jsonObject(with: try JSONEncoder().encode(mine)) as? [String: [[String: String]]]
        #expect(Set(object?["turns"]?.first?.keys ?? [:].keys) == ["turn_id", "session_id", "user", "amika", "at"])
        let filed = try JSONDecoder().decode(PhoneTurnsFiled.self, from: try fixture("phone_turns_response.json"))
        #expect(filed.error.isEmpty)
    }
}

@Suite("Phone brain: Bridge client")
struct PhoneBrainClientTests {
    let base = URL(string: "http://192.168.1.10:8000")!

    @Test func recallHasThreeHundredMillisecondsInAll() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("phone_recall_response.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let recall = try await client.brainRecall("What's my dog's name?")
        #expect(recall.facts.count == 2)
        let request = try #require(transport.sent.first)
        #expect(request.url.absoluteString == "http://192.168.1.10:8000/brain/recall" && request.method == "POST")
        #expect(request.timeout == 0.3 && request.headers["X-API-Key"] == "KEY")
        #expect(try JSONDecoder().decode(BrainTextRequest.self, from: try #require(request.body)).text == "What's my dog's name?")
    }

    @Test func turnsStayQueuedWhileHerBrainIsAway() async throws {
        let transport = FakeTransport([HTTPResponse(status: 503, body: Data(#"{"filed":0,"skipped":0,"stored":2,"brain":"none","error":"brain_unreachable"}"#.utf8)),
                                       HTTPResponse(status: 200, body: try fixture("phone_turns_response.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let t = PhoneTurn(turnId: "a", sessionId: "s", user: "hi", amika: "hello", at: "2026-12-02T23:00:00Z")
        #expect(try await client.fileBrainTurns([t]) == nil)
        #expect(try await client.fileBrainTurns([t]) != nil)
        #expect(transport.sent.map(\.url.path) == ["/brain/turns", "/brain/turns"])
        let bad = try BridgeClient(baseURL: base, apiKey: "bad", transport: FakeTransport([HTTPResponse(status: 401)]))
        await #expect(throws: BridgeError.unauthorized) { try await bad.fileBrainTurns([t]) }
    }

    @Test func screenAndProbeDecodeTheBridgesAnswers() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("phone_screen_response.json")),
                                       HTTPResponse(status: 200, body: try fixture("phone_probe_response.json"))])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let screen = try await client.brainScreen("made-up words")
        #expect(screen.screened && screen.care?.categories == ["self_harm"])
        let probe = try await client.brainProbe()
        #expect(probe == BrainProbeResult(probed: true, firstWordMs: 8_123.4))
        #expect(transport.sent.last?.timeout == BrainProbe.timeout)
    }
}

@Suite("Phone brain: the label")
struct PhoneLabelTests {
    @Test func aReplyMadeOnTheIPhoneStaysMarked() {
        #expect(ReplyMode.phone.label == "on iPhone" && ReplyMode.phone.spokenLabel == "Amika, answered on your iPhone")
        #expect(ReplyMode.lite.label == "lite" && ReplyMode.full.label.isEmpty)
        #expect(ReplyMode.phone.madeOnIPhone && ReplyMode.lite.madeOnIPhone && !ReplyMode.full.madeOnIPhone)
        #expect(BrainChoice.label(iPhoneWasChosen: true) == .phone && BrainChoice.label(iPhoneWasChosen: false) == .lite)
    }

    @Test func theChatKeepsTheLabelThroughARelaunchAndTheBridgesHistory() throws {
        let line = CachedChatLine(fromAmika: true, text: "Hi Sam.", at: Date(timeIntervalSince1970: 100), phone: true)
        let back = try JSONDecoder().decode(CachedChatLine.self, from: try JSONEncoder().encode(line))
        #expect(back.mode == .phone && CachedChatLine(fromAmika: true, text: "x", at: Date(), lite: true).mode == .lite)
        let old = #"{"fromAmika":true,"text":"Hi","at":0,"lite":false}"#
        #expect(try JSONDecoder().decode(CachedChatLine.self, from: Data(old.utf8)).mode == .full)  // saved by an older build
        // The turn was filed through the Bridge (POST /brain/turns): its chat history holds the same words, unlabelled.
        let history = ChatHistory(turns: [ChatTurn(id: 1, sessionId: "phone-a", role: .amika, text: "Hi Sam.",
                                                   at: ISO8601.string(Date(timeIntervalSince1970: 101), timeZone: .gmt))])
        let merged = ChatCache.merged(local: [line], history: history, now: Date(timeIntervalSince1970: 200))
        #expect(merged.map(\.mode) == [.phone])
    }

    @Test func theWatchGetsTheLabelOnEveryChunk() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.mode = .phone
        let sent = relay.consume(.text("Hi."), now: 1) + relay.consume(.done(StreamDone(text: "Hi.")), now: 2)
        #expect(!sent.isEmpty && sent.allSatisfy { $0.mode == .phone })
        let d = WCMessage.talkReply(sent[0]).dictionary()
        #expect(d["mode"] as? String == "phone")
        guard case .talkReply(let back)? = WCMessage(dictionary: d) else { Issue.record("decode"); return }
        #expect(back.mode == .phone)
    }
}
