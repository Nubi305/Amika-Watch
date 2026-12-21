// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// routines (docs/briefs/routines.md, steps 1 and 2; AmikaCore Routine, RoutineBook, RoutineTold and RoutineDoor, tested
// there). They tell her a routine in Chat ("weekdays I'm up at 7:15, shower, then run"): PhoneHands reads it after the
// crisis screen, she reads it back in fixed words and keeps it only on their yes. A flagged turn, a care episode and
// the check-in window after a flagged turn keep nothing and say no routine line (the door is not asked then). A flag
// on the turn that told it or said yes drops it (D-67001: PhoneHands.undo and HeartRelay's flagged screen call
// dropTurn). The book is one file in her private folder (PrivateFiles.routines): Delete All removes the folder whole;
// "Keep her memory" carries it inside the sealed file (exportFiles, restore). Not measured on a device.
import Foundation
import Observation
import AmikaCore

@MainActor
@Observable
final class PhoneRoutines {
    static let shared = PhoneRoutines()

    /// What the memory screen shows, refreshed on every change.
    private(set) var routines: [Routine] = []

    private init() { routines = book.routines }

    var book: RoutineBook {
        get { PhonePrivateFiles.read(PrivateFiles.routines, migrating: "amika.routines.book").flatMap { try? JSONDecoder().decode(RoutineBook.self, from: $0) } ?? RoutineBook() }
        set {
            PhonePrivateFiles.write(PrivateFiles.routines, try? JSONEncoder().encode(newValue))
            routines = newValue.routines
        }
    }

    /// Chat, after the turn's screen: her fixed line, or nil when the turn is not a routine nor an answer to her
    /// read-back. `flagged`: the turn's verdict showed care; `held`: a care episode or the check-in window holds it.
    func line(for text: String, turnId: String?, flagged: Bool, held: Bool, now: Date = Date()) -> String? {
        guard !PhoneIntentDoor.deleting else { return nil }
        var b = book
        let said = RoutineDoor.turn(text, flagged: flagged, held: held, book: &b, id: UUID().uuidString, now: now, turnId: turnId)
        if b != book { book = b }
        return said
    }

    /// The memory screen's Forget.
    func forget(_ id: String) {
        var b = book
        guard b.remove(id) else { return }
        book = b
    }

    /// The memory screen's Pause and Resume.
    func pause(_ id: String, _ paused: Bool) {
        var b = book
        b.pause(id, paused)
        book = b
    }

    /// A crisis flag on turn `turnId` (D-67001): what it told or confirmed goes. True when something went.
    @discardableResult
    func dropTurn(_ turnId: String) -> Bool {
        var b = book
        let gone = b.dropTurn(turnId)
        guard b != book else { return false }
        book = b
        return !gone.isEmpty
    }

    /// "Keep her memory": the files that travel inside the sealed export.
    func exportFiles() -> [String: Data] {
        guard let data = PhonePrivateFiles.read(PrivateFiles.routines, migrating: "amika.routines.book") else { return [:] }
        return [PrivateFiles.routines: data]
    }

    /// After an import: the book that came inside the file replaces the one here (her memory was replaced whole). A
    /// file without one leaves the book here as it is.
    func restore(_ files: [String: Data]) {
        guard let data = files[PrivateFiles.routines], let b = try? JSONDecoder().decode(RoutineBook.self, from: data) else { return }
        book = b
    }

    /// Delete All: the file went with the private folder; what the screen shows goes too.
    func wiped() { routines = [] }
}
