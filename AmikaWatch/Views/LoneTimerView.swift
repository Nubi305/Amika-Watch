// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// The timers this Watch started by itself with no iPhone in reach (docs/briefs/watch-alone.md step 3), on Home, each with
// Cancel: the iPhone's own list of timers does not have them. Absent with none. Not measured: on a real Watch.
import AmikaCore
import SwiftUI

struct LoneTimerRows: View {
    @State private var store = WatchLoneStore.shared

    var body: some View {
        if !store.deeds.items.isEmpty {
            // Once a minute is enough to drop one that has rung: the time counts down by itself.
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let running = store.deeds.running(now: context.date.timeIntervalSince1970)
                VStack(spacing: AmikaSpacing.xs) {
                    ForEach(running, id: \.id) { timer in row(timer) }
                }
            }
        }
    }

    private func row(_ timer: HandsBooking) -> some View {
        let name = timer.name.map { "\($0) timer" } ?? "Timer"
        let end = Date(timeIntervalSince1970: timer.fireAt)
        return HStack {
            Label { Text("\(name) \(Text(end, style: .timer))") } icon: { Image(systemName: "timer") }
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Cancel", role: .destructive) { store.cancel(timer) }
                .font(.footnote)
                .accessibilityLabel("Cancel the \(name.lowercased())")
                .accessibilityIdentifier("cancelLoneTimer")
        }
    }
}
