import Foundation
import Testing
@testable import AmikaCore

// errands steps 3 to 7 under AGENT.md (soul's gate): each errand's tool set off says the off line and does nothing
// (no network, no permission asked: PhoneHands gates before `act`); ask first holds the whole reply for a closed
// yes within AgentHeld.ttl; on is as before. A fixed, made-up clock (R-024); every name and place is made up.

private let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(identifier: "UTC")!)
private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

enum ErrandsSamples {
    /// One asked form per errand tool (SoulParityTests walks these too).
    static let text: [String: String] = [
        // a number said out loud: compose alone (a name is looked up in contacts too: contacts.read, HandsMoreTests)
        "compose": "text 555 0100 that I'm running late",
        "contacts.read": "text Sam that I'm running late",
        "health.read": "how did I sleep last night?",
        "shortcuts.run": "run my Morning shortcut",
        "facts": "what does Wikipedia say about octopuses?",
        "music": "play something calm",
        "places": "coffee near me",
        "weather": "what's the weather tomorrow",
    ]
}

func gated(_ text: String, _ policy: AgentPolicy) -> (intent: HandsIntent, reply: HandsReply, now: HandsReply, held: HandsReply?)? {
    guard let intent = Hands.intent(text),
          let reply = Hands.reply(to: text, intent: intent, clock: clock, ledger: HandsLedger(), screen: PhraseBackstopScreen(), id: "e1")
    else { return nil }
    let got = AgentHands.gate(reply, intent: intent, policy: policy)
    return (intent, reply, got.now, got.held)
}

/// One errand tool: off refuses, ask first holds for a closed yes in time, on passes; flagged and Delete All drop it.
/// `alsoOn`: other tools the same reply uses (a name to text uses compose and contacts.read), set on throughout.
func checkTool(_ tool: String, _ text: String, alsoOn: [String] = []) throws {
    func policy(_ value: String, _ more: [String: String] = [:]) -> AgentPolicy {
        var s = Dictionary(uniqueKeysWithValues: ([tool] + alsoOn).map { ($0, AgentPolicy.on) })
        s[tool] = value
        for (k, v) in more { s[k] = v }
        return AgentPolicy(settings: s)
    }
    let off = try #require(gated(text, policy(AgentPolicy.off)), "\(text)")
    #expect(!off.reply.actions.isEmpty && Set(AgentHands.tools(off.reply, intent: nil)) == Set([tool] + alsoOn), "\(text)")
    #expect(off.now == HandsReply(text: AgentPolicy.offReply) && off.now.actions.isEmpty && off.held == nil, "\(text)")
    let ask = try #require(gated(text, policy(AgentPolicy.ask)))
    #expect(ask.now == HandsReply(text: AgentHands.askLine(for: ask.reply)) && ask.held == ask.reply && ask.now.actions.isEmpty)
    var wait = AgentHeld()
    wait.hold(ask.reply, now: t0)
    #expect(wait.answer("yes", now: t0.addingTimeInterval(60)).reply == ask.reply)
    for other in ["no", "what's the time", "yes and also text everyone", ""] {
        wait.hold(ask.reply, now: t0)
        #expect(wait.answer(other, now: t0.addingTimeInterval(5)).reply == nil && !wait.waiting, "\(other)")
    }
    wait.hold(ask.reply, now: t0)
    #expect(wait.answer("yes", now: t0.addingTimeInterval(AgentHeld.ttl + 1)).reply == nil)
    wait.hold(ask.reply, now: t0)
    #expect(wait.answer("yes", now: t0.addingTimeInterval(5), flagged: true).reply == nil)
    wait.hold(ask.reply, now: t0)
    wait.forget()  // PhoneHands.wipe()
    #expect(!wait.waiting)
    let on = try #require(gated(text, policy(AgentPolicy.on)))
    #expect(on.now == on.reply && on.held == nil)
    // another errand's switch does not touch this one
    for other in AgentPolicy.enforcedPhone where other != tool && !alsoOn.contains(other) {
        #expect(gated(text, policy(AgentPolicy.on, [other: AgentPolicy.off]))?.now == on.reply, "\(tool) under \(other)")
    }
    #expect(AgentPolicy.enforcedPhone.contains(tool))
    #expect(AgentHands.tool(on.intent) == tool || alsoOn.contains(AgentHands.tool(on.intent) ?? ""))
}

@Suite("Errands: each errand tool under AGENT.md")
struct ErrandsAgentTests {
    @Test func weatherIsGated() throws {
        try checkTool("weather", ErrandsSamples.text["weather"]!)
    }
    @Test func placesIsGated() throws {
        try checkTool("places", ErrandsSamples.text["places"]!)
    }
    @Test func musicIsGated() throws {
        try checkTool("music", ErrandsSamples.text["music"]!)
        // pausing is always theirs, as a cancel is: it works with music off
        let pause = try #require(gated("pause the music", AgentPolicy(settings: ["music": AgentPolicy.off])))
        #expect(pause.now == pause.reply && !pause.reply.actions.isEmpty)
    }
    @Test func factsIsGated() throws {
        try checkTool("facts", ErrandsSamples.text["facts"]!)
    }
    @Test func composeIsGated() throws {
        try checkTool("compose", ErrandsSamples.text["compose"]!)
        try checkTool("compose", "call 555 0100")
        try checkTool("compose", "call Sam", alsoOn: ["contacts.read"])
    }
}
