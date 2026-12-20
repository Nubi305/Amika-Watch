import Foundation
import Testing
@testable import AmikaCore

/// Round 28, the lead's code read of the phone's hands: she says an alarm is cancelled only when the system cancelled
/// it, and a reminder is booked only on iOS's own answer, so what rings and what is in her list agree.
@Suite("Hands: cancelled and booked only on the system's answer")
struct HandsTruthTests {
    static func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    static func item(_ id: String, _ kind: HandsBooking.Kind) -> HandsBooking {
        HandsBooking(id: id, kind: kind, fireAt: 1_796_200_000, text: "Alarm")
    }

    @Test func aRefusedCancelIsSaidAsOne() {
        #expect(HandsLine.notCancelled([Self.item("a", .alarm)], cancelledToo: 0)
                == "I couldn't cancel that alarm: your iPhone refused. It's still set and may still go off.")
        #expect(HandsLine.notCancelled([Self.item("a", .timer), Self.item("b", .timer)], cancelledToo: 1)
                == "I couldn't cancel 2 of those timers: your iPhone refused. They're still set and may still go off. The other one is cancelled.")
        #expect(HandsLine.notCancelled([Self.item("a", .alarm)], cancelledToo: 2).hasSuffix("The others are cancelled."))
        for line in [HandsLine.notBooked, HandsLine.notConfirmed] { #expect(line.contains("nothing is set")) }
    }

    @Test func aLateAnswerSeesTheCallerGaveUp() async {
        let wait = HandsWait()
        #expect(!wait.gaveUp)
        let late = Task { () -> Bool in
            try? await Task.sleep(for: .milliseconds(50))
            return wait.gaveUp  // the late side checks after its answer comes
        }
        wait.giveUp()
        #expect(await late.value)
        #expect(wait.gaveUp)
    }

    @Test func thePhoneTakesTheSystemsAnswer() throws {
        let kit = try Self.source("AmikaPhone/Services/PhoneHandsAlarmKit.swift")
        #expect(kit.contains("func cancel(_ booking: HandsBooking) -> Bool"))
        #expect(kit.contains("try AlarmManager.shared.cancel(id: id)\n            return true"))
        #expect(!kit.contains("try? AlarmManager.shared.cancel"))
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(hands.contains("let refused = await cancel(bookings)"))
        #expect(hands.contains("refusedCancels += refused"))  // round 30b: the rest is still tried
        #expect(hands.contains("ledger.remove(ids: Set(bookings.map(\\.id)).subtracting(refused.map(\\.id)))"))
        #expect(hands.contains("let took = await ReminderBooking.bookWaiting(note, tag: tag, picture: attach)"))  // needs-you: Done / Later
        #expect(hands.contains("if took, wait.gaveUp { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id]) }"))
        #expect(hands.contains("wait.giveUp()\n            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])\n            return .unconfirmed"))
        #expect(hands.contains("static let bookWait: TimeInterval = 10"))
        #expect(!hands.contains("for _ in 0..<20"))
        let shared = try Self.source("Shared/ReminderBooking.swift")
        #expect(shared.contains("try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger))"))
    }
}
