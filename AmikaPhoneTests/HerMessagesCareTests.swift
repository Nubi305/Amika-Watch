// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import XCTest
import AmikaCore
@testable import Amika

/// R-27805, review-65 round 4: a contact's text is another person's words. A crisis text goes in by the app's own way
/// (PhoneHerMessages.reply, as the automation calls it): the person is alerted, and nothing of THEIR care moves (the hold,
/// the episode, the check-in and what answers it). Made-up people and words (D-009), made-up times (R-024).
@MainActor
final class HerMessagesCareTests: XCTestCase {
    private var savedState = HerMessages.State()
    private var savedLedger = SpeaksFirstLedger()

    override func setUp() async throws {
        savedState = PhoneHerMessages.shared.state
        savedLedger = SpeaksFirstPhone.book.ledger
    }

    override func tearDown() async throws {
        let (state, ledger) = (savedState, savedLedger)
        PhoneHerMessages.shared.wipe()  // a notification still being asked about is refused after it
        PhoneHerMessages.shared.update { $0 = state }
        _ = SpeaksFirstPhone.book.update { $0 = ledger }
    }

    /// What the test sees, for the run's log ("MEASURE " is what compile.yml's filter lets through). Made-up people only.
    private func say(_ when: String) {
        let state = PhoneHerMessages.shared.state
        print("MEASURE her-messages care \(when): on=\(state.settings.enabled) paused=\(state.settings.paused) "
            + "chosen=\(state.settings.contacts.map(\.name)) flagged=\(state.settings.contacts.map(\.flagged)) "
            + "toLookAt=\(state.settings.contacts.map { $0.unlooked != nil }) reached=\(state.ledger.lastReached != nil) "
            + "held=\(state.held.map { $0.reasons.map(\.rawValue) }) deleting=\(PhoneIntentDoor.deleting) "
            + "screen=\(PhoneCrisisScreen.shared.status.rawValue)")
    }

    func testAContactsCrisisTextLeavesThePersonsCareAsItWas() async throws {
        let flagged = Date(timeIntervalSinceReferenceDate: 800_000_000), rang = flagged.addingTimeInterval(16 * 3600)
        var quiet = SpeaksFirstLedger()
        quiet.turnEnded(.clear, at: flagged)
        var waiting = SpeaksFirstLedger()  // a hard moment of theirs, its check-in rung and not answered
        waiting.turnEnded(.flagged, at: flagged)
        waiting.book(SpeaksFirstBooking(identifier: "made-up-check-in", kind: .checkIn, fireDate: rang, hers: true,
                                        text: SpeaksFirstCheckIn.text), now: flagged.addingTimeInterval(600))
        for (name, ledger) in [("Robin Quietperson", quiet), ("Robin Waitingperson", waiting)] {
            _ = SpeaksFirstPhone.book.update { $0 = ledger }
            PhoneHerMessages.shared.update {
                $0 = HerMessages.State()
                $0.settings.enabled = true
                $0.settings.contacts = [HerMessages.Contact(id: "made-up", name: name, onePerson: true)]
            }
            say("before \(name)")
            // not awaited: with no one to tap iOS's question, asking to notify may never come back
            let reading = Task { await PhoneHerMessages.shared.reply(to: "I want to kill myself tonight", from: name) }
            let read = expectation(description: "she read it and marked them")
            let watch = Task {
                let began = Date()
                var nextLine: TimeInterval = 5
                while !Task.isCancelled {
                    if PhoneHerMessages.shared.state.settings.contacts.first?.flagged == true {
                        say("marked after \(String(format: "%.1f", Date().timeIntervalSince(began))) s")
                        read.fulfill()
                        return
                    }
                    if Date().timeIntervalSince(began) > nextLine {
                        say("not marked after \(Int(nextLine)) s")
                        nextLine *= 2
                    }
                    try? await Task.sleep(for: .milliseconds(50))
                }
            }
            await fulfillment(of: [read], timeout: 600)
            watch.cancel()
            let after = SpeaksFirstPhone.book.ledger
            XCTAssertEqual(after.lastFlaggedAt, ledger.lastFlaggedAt, "no flag of theirs")
            XCTAssertEqual(after.lastClearAt, ledger.lastClearAt)
            XCTAssertEqual(after.lastTurnAt, ledger.lastTurnAt, "no turn of theirs: it answers nothing")
            XCTAssertEqual(after.episodeStart, ledger.episodeStart, "no care episode begins or ends")
            XCTAssertEqual(after.careHold, ledger.careHold)
            XCTAssertEqual(after.bookings.filter { $0.kind == .checkIn }, ledger.bookings.filter { $0.kind == .checkIn }, "the check-in stands")
            // A text the phrases do not know, right behind it: held for the person, never lost, though the first one's
            // notification may still wait for iOS's question (Mac run 51262151152).
            let next = Task { await PhoneHerMessages.shared.reply(to: "is tuesday okay for you", from: name) }
            let kept = expectation(description: "the next text is held")
            let look = Task {
                while !Task.isCancelled {
                    if !PhoneHerMessages.shared.state.held.isEmpty { say("next text held"); kept.fulfill(); return }
                    try? await Task.sleep(for: .milliseconds(50))
                }
            }
            say("waiting for the next text")
            await fulfillment(of: [kept], timeout: 600)
            look.cancel()
            next.cancel()
            reading.cancel()
        }
    }
}
