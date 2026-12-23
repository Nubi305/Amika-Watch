// everywhere: every surface of hers at its real size, with made-up data and whatever look is imported (none in the tests: the glow), for the UI tests'
// screenshots (light, dark, the largest text size): XCUITest can't reach the Lock Screen, StandBy, the Dynamic Island
// or a Watch face. Launch the iPhone or Watch app with `-AmikaSurfaceShowcase`. Debug builds only.
import SwiftUI
import AmikaCore

struct SurfaceShowcase: View {
    /// One fixed morning in New York, so every screenshot shows the same entries (R-024).
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        return c
    }()
    static func at(_ h: Int, _ m: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: h, minute: m)) ?? Date(timeIntervalSince1970: 0)
    }
    static func snapshot(previews: Bool, care: Bool = false) -> SurfaceSnapshot {
        SurfaceSnapshot.make(mood: .idle,
                             events: [CalendarEvent(title: "Lunch with made-up Sam", start: at(12), end: at(13))],
                             reminders: [HandsBooking(id: "r1", kind: .reminder, fireAt: at(15).timeIntervalSince1970,
                                                      text: "made-up pills")],
                             done: [], careEpisode: care, showPreviews: previews, replyWaiting: false, now: at(7))
    }
    static func entry(_ date: Date, _ snapshot: SurfaceSnapshot?) -> SurfaceEntry {
        SurfaceTimeline.entry(at: date, snapshot: snapshot, quiet: QuietHours(), calendar: calendar, clock: .twelve)
    }

    /// The moments shown: name, entry.
    static var samples: [(String, SurfaceEntry)] {
        [("Morning", entry(at(7, 30), snapshot(previews: false))),
         ("Next up", entry(at(11, 40), snapshot(previews: false))),
         ("Next up, previews on", entry(at(11, 40), snapshot(previews: true))),
         ("Reminder due", entry(at(15, 5), snapshot(previews: false))),
         ("Care episode", entry(at(11, 40), snapshot(previews: true, care: true))),
         ("Night", entry(at(23, 30), snapshot(previews: false))),
         ("No App Group", entry(at(11, 40), nil))]
    }

    var extra: AnyView? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(Self.samples.enumerated()), id: \.offset) { _, sample in
                    Text(sample.0).font(.headline)
                    row(sample.1)
                }
                #if os(iOS)
                ForEach(Array(Self.activities.enumerated()), id: \.offset) { _, sample in
                    Text("Live Activity: \(sample.0)").font(.headline)
                    activityRow(sample.1)
                }
                #endif
                if let extra { extra }
            }
            .padding()
        }
        .accessibilityIdentifier("surfaceShowcase")
    }

    @ViewBuilder
    private func row(_ entry: SurfaceEntry) -> some View {
        #if os(watchOS)
        VStack(alignment: .leading, spacing: 8) {
            tile(entry, .circular).frame(width: 50, height: 50)
            tile(entry, .corner).frame(width: 40, height: 40)
            tile(entry, .rectangular).frame(width: 170, height: 60)
        }
        #else
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                tile(entry, .circular).frame(width: 76, height: 76)
                tile(entry, .rectangular).frame(width: 172, height: 76)
            }
            tile(entry, .inline).frame(width: 234, height: 26, alignment: .leading)
            tile(entry, .standBy).frame(width: 170, height: 170).background(.black, in: RoundedRectangle(cornerRadius: 22))
                .foregroundStyle(.white)
        }
        #endif
    }

    #if os(iOS)
    /// everywhere step 3: her Live Activity in each place it shows, at the showcase's fixed moment (10:00).
    static var activities: [(String, HerActivityContent)] {
        [("Thinking", HerActivityContent(HerDoing(kind: .thinking, turnId: "t1"))),
         ("Timer", HerActivityContent(HerDoing(kind: .timer, endsAt: at(10, 5)))),
         ("Place armed", HerActivityContent(HerDoing(kind: .placeArmed))),
         ("Her mind downloading", HerActivityContent(HerDoing(kind: .mindDownload, progress: 0.42))),
         ("Jobs running", HerActivityContent(HerDoing(kind: .working, count: 2)))]
    }

    private func activityRow(_ content: HerActivityContent) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            activity(content, .lockScreen).frame(width: 340).background(.black, in: RoundedRectangle(cornerRadius: 22))
            activity(content, .expanded).padding(12).frame(width: 340).background(.black, in: RoundedRectangle(cornerRadius: 34))
            HStack(spacing: 12) {
                // The compact pair either side of the island, and the minimal one.
                HStack(spacing: 60) {
                    activity(content, .compactLeading)
                    activity(content, .compactTrailing)
                }
                .padding(.horizontal, 10).frame(height: 36).background(.black, in: Capsule())
                activity(content, .minimal).frame(width: 36, height: 36).background(.black, in: Circle())
            }
        }
        .foregroundStyle(.white)
    }

    private func activity(_ content: HerActivityContent, _ place: HerActivityPlace) -> some View {
        HerActivityView(content: content, place: place, fixedNow: Self.at(10))
            .accessibilityIdentifier("activity-\(place.rawValue)")
    }
    #endif

    private func tile(_ entry: SurfaceEntry, _ family: SurfaceFamily) -> some View {
        SurfaceView(entry: entry, family: family) { _ in
            Image(systemName: "checkmark.circle.fill").accessibilityLabel("Done")
        } talk: {
            Image(systemName: "mic.fill").accessibilityLabel("Talk to Amika")
        }
        .accessibilityIdentifier("surface-\(family.rawValue)")
    }
}
