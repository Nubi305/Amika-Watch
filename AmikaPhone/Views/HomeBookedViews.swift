// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// app-pro (the lead's order of 2026-12-24, from the person's phone): they asked her for an alarm, she confirmed it,
// and no screen of the app listed it; an alarm she books lives in Amika, not in the Clock app, so they took it she had
// not done it. What she has set is on Home, always: one row (the next thing to ring, or "Nothing is set") that opens
// the list, each alarm, timer and reminder with its time and one tap to cancel. Read from her hands' own ledger
// (PhoneHands.shared.ledger: the list her words book into), cancelled by her hands' own cancel
// (PhoneHands.cancelListed), so the list and her words never disagree. The rules: AmikaCore HomeBooked (tested on
// Linux). Checked on a Mac: AmikaPhoneUITests/HomeBookedUITests. Not measured: a real alarm on a real iPhone.
import SwiftUI
import AmikaCore

@MainActor
@Observable
final class PhoneBooked {
    static let shared = PhoneBooked()
    private(set) var rows: [HomeBooked.Row] = []
    /// iOS kept the one they cancelled last: said in the list until the next cancel.
    private(set) var keptLine: String?
    private(set) var cancelling: Set<String> = []
    @ObservationIgnored private var madeUp: [HandsBooking]? = PhoneBooked.uiTestBookings

    /// UI tests (HomeBookedUITests): `-AmikaUITestBooked` lists three made-up bookings, as her hands would have booked
    /// them (one booked in the simulator waits on its notification permission). Their times follow the launch, and no
    /// test reads the hour. DEBUG simulator builds only.
    static var uiTestBookings: [HandsBooking]? {
        #if DEBUG && targetEnvironment(simulator)
        guard ProcessInfo.processInfo.arguments.contains("-AmikaUITestBooked") else { return nil }
        let now = Date().timeIntervalSince1970
        return [
            HandsBooking(id: "ui-test-timer", kind: .timer, fireAt: now + 3 * 3600, text: "Timer", name: "bread", lasts: 3 * 3600),
            HandsBooking(id: "ui-test-alarm", kind: .alarm, fireAt: now + 9 * 3600, text: "Alarm"),
            HandsBooking(id: "ui-test-reminder", kind: .reminder, fireAt: now + 30 * 3600, text: "water the ferns"),
        ]
        #else
        return nil
        #endif
    }

    /// Read again from her ledger: when Home shows, on each of Home's half minutes, after each of her lines, after a cancel.
    func refresh(now: Date = Date()) {
        let booked = madeUp ?? PhoneHands.shared.ledger.items
        let fresh = HomeBooked.rows(booked, clock: HandsClock(now: now, timeZone: .current))
        if fresh != rows { rows = fresh }
    }

    func cancel(_ id: String) async {
        guard !cancelling.contains(id) else { return }
        cancelling.insert(id)
        defer { cancelling.remove(id) }
        keptLine = nil
        let gone: Bool
        if madeUp != nil {
            madeUp?.removeAll { $0.id == id }
            gone = true
        } else {
            gone = await PhoneHands.shared.cancelListed(id: id)
        }
        if !gone { keptLine = HomeBooked.kept }
        refresh()
        Announce.queued(gone ? "Cancelled" : HomeBooked.kept)
    }
}

/// Home's one row. Under the greeting at the ordinary sizes (`.header`), under her page at the accessibility sizes
/// (`.below`: a row there is a screen's height). It shows itself in one of the two places only.
struct HomeBookedRow: View {
    enum Place { case header, below }
    let place: Place
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    private var booked: PhoneBooked { .shared }

    var body: some View {
        if (place == .below) == typeSize.isAccessibilitySize {
            let summary = HomeBooked.summary(booked.rows)
            Button { AppNavigator.shared.bookedShown = true } label: {
                HStack(spacing: AmikaSpacing.s) {
                    Image(systemName: booked.rows.first?.symbol ?? "bell")
                        .foregroundStyle(palette.colors.accentText)
                        .accessibilityHidden(true)
                    Text(summary)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(palette.colors.text)
                        .lineLimit(place == .header ? 1 : nil)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(palette.colors.textSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: AmikaSpacing.minTap)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(HomeBooked.title): \(summary)")
            .accessibilityHint("Shows the list")
            .accessibilityIdentifier("homeBooked")
        }
    }
}

/// The list: each alarm, timer and reminder she has set that has not rung, soonest first, with Cancel.
struct HomeBookedSheet: View {
    @Environment(\.amikaPalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    private var booked: PhoneBooked { .shared }

    var body: some View {
        NavigationStack {
            List {
                if booked.rows.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                            Text(HomeBooked.nothing).amikaFont(AmikaType.phoneHeadline).foregroundStyle(palette.colors.text)
                            Text(HomeBooked.nothingMore).amikaFont(AmikaType.phoneBody).foregroundStyle(palette.colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("bookedNothing")
                    }
                    .listRowBackground(palette.colors.surface)
                } else {
                    Section {
                        ForEach(booked.rows) { row in line(row) }
                    } footer: {
                        Text(HomeBooked.whereItLives).foregroundStyle(palette.colors.textSecondary)
                    }
                    .listRowBackground(palette.colors.surface)
                }
                if let kept = booked.keptLine {
                    Section {
                        Text(kept).amikaFont(AmikaType.phoneBody).foregroundStyle(palette.colors.text)
                            .accessibilityIdentifier("bookedKept")
                    }
                    .listRowBackground(palette.colors.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .amikaScreenBackground()
            .navigationTitle(HomeBooked.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("bookedDone")
                }
            }
        }
        // While the list is up it follows the clock: what rings leaves it.
        .task {
            while !Task.isCancelled {
                booked.refresh()
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    /// One booking: what and when, and Cancel beside it (under it at the accessibility sizes, where beside leaves the
    /// words a few letters a line).
    private func line(_ row: HomeBooked.Row) -> some View {
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: AmikaSpacing.xs))
                         : AnyLayout(HStackLayout(spacing: AmikaSpacing.s))
        return layout {
            HStack(spacing: AmikaSpacing.s) {
                Image(systemName: row.symbol).foregroundStyle(palette.colors.accentText).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.title).amikaFont(AmikaType.phoneBody).foregroundStyle(palette.colors.text)
                    Text(row.when).amikaFont(AmikaType.phoneCaption).foregroundStyle(palette.colors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("booked-\(row.id)")
            Button("Cancel") { Task { await booked.cancel(row.id) } }
                .buttonStyle(.bordered)
                .disabled(booked.cancelling.contains(row.id))
                .frame(minHeight: AmikaSpacing.minTap)
                .accessibilityLabel(row.cancelLabel)
                .accessibilityIdentifier("bookedCancel-\(row.id)")
        }
        .frame(minHeight: AmikaSpacing.minTap)
    }
}

/// Chat, under her line that reported a booking or a cancel: the way to the list (the confirmation links to it).
struct HomeBookedLink: View {
    var body: some View {
        Button("See what's set") { AppNavigator.shared.showBooked() }
            .buttonStyle(.bordered)
            .frame(minHeight: AmikaSpacing.minTap)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHint("Opens the list on Home")
            .accessibilityIdentifier("chatSeeBooked")
    }
}
