// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/awake-2.md: what the iPhone keeps about where they are (AmikaCore Whereabouts): the one last place it
// saw, with its age. A private file out of backups (PrivateFiles.whereabouts); Delete All removes it with the
// folder. Never logged, never in a note or her prompt, never off the iPhone (the leave-time planner sends it to
// MapKit as the start of a directions request, as it sent the live fix before).
import AmikaCore
import Foundation

@MainActor
enum PhoneWhereabouts {
    static var kept: Whereabouts {
        get { PhonePrivateFiles.file(PrivateFiles.whereabouts).read().flatMap { try? JSONDecoder().decode(Whereabouts.self, from: $0) } ?? Whereabouts() }
        set { PhonePrivateFiles.write(PrivateFiles.whereabouts, try? JSONEncoder().encode(newValue)) }
    }

    /// A fix: the place kept is this one (the same stay keeps when it began).
    static func saw(latitude: Double, longitude: Double, at: Date) {
        guard !PhoneIntentDoor.deleting else { return }
        var book = kept
        book.place = LeaveAway.seen(book.place, latitude: latitude, longitude: longitude, at: at)
        kept = book
    }

    /// Home as the device learned it (step 3); nil until then.
    static var home: (latitude: Double, longitude: Double)? { nil }
}
