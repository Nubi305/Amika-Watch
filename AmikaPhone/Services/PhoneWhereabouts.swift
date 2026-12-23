// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/awake-2.md: what the iPhone keeps about where they are (AmikaCore Whereabouts): the one last place it
// saw, with its age, and home and work as learned from visits (step 3). A private file out of backups (PrivateFiles.whereabouts); Delete All removes it with the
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

    /// A finished visit (PhoneMoveWakes): what counts toward home and work is kept (AmikaCore PlaceBaselines).
    static func visited(latitude: Double, longitude: Double, arrived: Date, left: Date) {
        guard !PhoneIntentDoor.deleting else { return }
        var book = kept
        var learned = book.baselines ?? PlaceBaselines()
        learned.visited(latitude: latitude, longitude: longitude, arrived: arrived, left: left, calendar: .current)
        guard learned != book.baselines ?? PlaceBaselines() else { return }
        book.baselines = learned
        kept = book
    }

    /// Home and work as the device learned them, for Settings and the planner; nil until enough nights or weekdays.
    static var learnedHome: LearnedPlace? { kept.baselines?.home(now: Date(), calendar: .current) }
    static var learnedWork: LearnedPlace? { kept.baselines?.work(now: Date(), calendar: .current) }
    static var home: (latitude: Double, longitude: Double)? { learnedHome.map { ($0.latitude, $0.longitude) } }

    /// Settings' buttons: "This is not home", "This is not work", "Forget".
    static func change(_ edit: (inout PlaceBaselines) -> Void) {
        var book = kept
        var learned = book.baselines ?? PlaceBaselines()
        edit(&learned)
        book.baselines = learned
        kept = book
    }
    static func forget(_ id: String) { change { $0.forget(id) } }
}
