// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Round 3, habits on the Watch (research idea #8): the iPhone's habits, each with one tap Done, its streak and the
// week as seven dots. A missed day is never named: the streak line is simply empty. Kept in memory only (the iPhone
// holds the habits); Delete All empties it. A Done before the iPhone answers shows at once and is queued for it.
// Not measured: on a real Watch.
import SwiftUI
import AmikaCore

@MainActor
@Observable
final class HabitsWatchModel {
    static let shared = HabitsWatchModel()

    private(set) var items: [HabitWristItem] = []

    private init() {}

    func handle(_ message: HabitsMessage) {
        guard case .push(_, _, let items) = message else { return }  // request and done go the other way
        self.items = items
    }

    /// Asks the iPhone for the list, only while it is reachable.
    func refresh() {
        guard WatchConnectivityManager.shared.isReachable else { return }
        WatchConnectivityManager.shared.send(.habits(.request(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970))) { _ in }
    }

    /// One tap Done: shown now, sent (or queued) to the iPhone, which answers with the list.
    func done(_ item: HabitWristItem) {
        guard !item.doneToday, let i = items.firstIndex(where: { $0.id == item.id }) else { return }
        var p = items[i].progress
        p.doneToday = true
        p.streak += 1
        p.week[6] = true
        items[i] = HabitWristItem(p)
        _ = WatchConnectivityManager.shared.sendOrQueue(.habits(.done(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970,
                                                                      habit: item.id)))
    }

    /// Delete All: nothing is left on the wrist.
    func wipe() { items = [] }
}

/// "Habits: 1 of 2 done" on the Watch home, absent with none. Opens the list.
struct HabitsWatchRow: View {
    @Bindable var model = HabitsWatchModel.shared

    var body: some View {
        ZStack {
            Color.clear.frame(width: 1, height: 1).allowsHitTesting(false).accessibilityHidden(true)  // so .task runs at 0 too
            if !model.items.isEmpty {
                NavigationLink { HabitsWatchList(model: model) } label: {
                    Label("Habits: \(model.items.filter(\.doneToday).count) of \(model.items.count) done",
                          systemImage: "checkmark.circle").font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("habitsRow")
            }
        }
        .task { model.refresh() }
    }
}

struct HabitsWatchList: View {
    @Bindable var model: HabitsWatchModel

    var body: some View {
        List {
            ForEach(model.items, id: \.id) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(.footnote).lineLimit(2)
                    HabitWeekDots(week: item.week)
                    let p = item.progress
                    Text([p.streakText, p.weekText].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption2).foregroundStyle(.secondary)
                    if item.doneToday {
                        Label("Done", systemImage: "checkmark").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Button("Done") { model.done(item) }
                            .buttonStyle(.bordered)
                            .font(.caption)
                            .accessibilityIdentifier("habitDone-\(item.id)")
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("habitWatch-\(item.id)")
            }
        }
        .navigationTitle("Habits")
        .onAppear { model.refresh() }
    }
}

/// The week as seven dots, today last; read out as "4 of 7 this week".
struct HabitWeekDots: View {
    let week: [Bool]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(week.enumerated()), id: \.offset) { _, done in
                Circle()
                    .fill(done ? Color.accentColor : Color.secondary.opacity(0.35))
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(week.filter { $0 }.count) of 7 this week")
    }
}
