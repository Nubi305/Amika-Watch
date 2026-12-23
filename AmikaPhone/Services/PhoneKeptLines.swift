// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/awake-2.md step 4: her lines written ahead (AmikaCore KeptLines), kept in a private file out of backups
// (PrivateFiles.keptLines); Delete All removes it with the folder. Written while the app is in front and by the
// nightly task (PhoneLeaveTime.writeAhead); a background wake only reads one and books it, or drops it and books the
// plain line (PhoneLeaveTime.refresh). Nothing here asks her model: the forms are fixed and picked by code, as the
// round-3 ruling has her first words. A care episode empties the file (PhoneHands, at the flagged turn).
//
// Not measured: any of this on a real iPhone in the background.
import AmikaCore
import Foundation

@MainActor
enum PhoneKeptLines {
    static var kept: KeptLines {
        get { PhonePrivateFiles.file(PrivateFiles.keptLines).read().flatMap { try? JSONDecoder().decode(KeptLines.self, from: $0) } ?? KeptLines() }
        set {
            guard !PhoneIntentDoor.deleting else { return }
            PhonePrivateFiles.write(PrivateFiles.keptLines, try? JSONEncoder().encode(newValue))
        }
    }

    /// A care episode began: no line written before it is ever posted (KeptLines.careBegan).
    static func careBegan() {
        var lines = kept
        guard !lines.lines.isEmpty else { return }
        lines.careBegan()
        kept = lines
    }
}
