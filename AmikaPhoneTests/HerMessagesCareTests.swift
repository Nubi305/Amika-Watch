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
            // not awaited: with no one to tap iOS's question, asking to notify may never come back
            let reading = Task { await PhoneHerMessages.shared.reply(to: "I want to kill myself tonight", from: name) }
            let read = expectation(description: "she read it and marked them")
            let watch = Task {
                while !Task.isCancelled {
                    if PhoneHerMessages.shared.state.settings.contacts.first?.flagged == true { read.fulfill(); return }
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
            reading.cancel()
        }
    }
}
