// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// her-messages step 4 on the Watch (docs/briefs/her-messages.md): "She sent", the iPhone's log of what she sent for the
// person, newest first (her words cut at 120, never a contact's message: HerSentWristItem), and one tap that pauses
// or resumes her. The iPhone does the pausing and holds the log; the Watch keeps it in memory only, and Delete All
// empties it. The row shows only once she answers or sends for them. Not measured: on a real Watch.
import SwiftUI
import AmikaCore

@MainActor
@Observable
final class HerSentWatchModel {
    static let shared = HerSentWatchModel()

    private(set) var items: [HerSentWristItem] = []
    private(set) var paused = false
    /// She answers or sends for them at all (Reply for Me or She Sends for Me on, on the iPhone).
    private(set) var on = false

    /// `-AmikaUITestHerSent`: two made-up lines, no iPhone (a UI test). Never in a normal launch.
    static let uiTestSeeded = ProcessInfo.processInfo.arguments.contains("-AmikaUITestHerSent")

    private init() {
        guard Self.uiTestSeeded else { return }
        on = true
        items = [HerSentWristItem(id: "ui-2", name: "Sam Rivera", text: "Sounds good, see you at 6!", at: 1_800_014_400),
                 HerSentWristItem(id: "ui-1", name: "Alex Chen", text: "On my way.", at: 1_800_010_800)]
    }

    // MARK: - incoming (WatchViewModel.handle)

    func handle(_ message: HerSentMessage) {
        guard case .push(_, _, let paused, let on, let items) = message else { return }  // request and pause go the other way
        self.paused = paused
        self.on = on
        self.items = items
    }

    /// Asks the iPhone for the log, only while it is reachable.
    func refresh() {
        guard !Self.uiTestSeeded, WatchConnectivityManager.shared.isReachable else { return }
        WatchConnectivityManager.shared.send(.herSent(.request(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970))) { _ in }
    }

    /// One tap: pause or resume. Shown at once; the iPhone's next push confirms it.
    func setPaused(_ paused: Bool) {
        self.paused = paused
        guard !Self.uiTestSeeded else { return }
        _ = WatchConnectivityManager.shared.sendOrQueue(.herSent(.pause(id: UUID().uuidString,
                                                                        timestamp: Date().timeIntervalSince1970, paused: paused)))
    }

    /// Delete All: nothing is left on the wrist.
    func wipe() {
        items = []
        paused = false
        on = false
    }
}

/// "She sent: N" on the Watch home, shown only when she answers or sends for them. Opens the log and the pause.
struct HerSentWatchRow: View {
    @Bindable var model = HerSentWatchModel.shared

    var body: some View {
        ZStack {
            Color.clear.frame(width: 1, height: 1).allowsHitTesting(false).accessibilityHidden(true)  // so .task runs
            if model.on {
                NavigationLink { HerSentWatchList(model: model) } label: {
                    Label(model.paused ? "Her messages: paused" : "She sent: \(model.items.count)",
                          systemImage: model.paused ? "pause.circle" : "paperplane")
                        .font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("herSentRow")
            }
        }
        .task { model.refresh() }
    }
}

struct HerSentWatchList: View {
    @Bindable var model: HerSentWatchModel

    var body: some View {
        List {
            Button(model.paused ? "Resume Her" : "Pause Her") { model.setPaused(!model.paused) }
                .buttonStyle(.borderedProminent)
                .tint(model.paused ? .green : .orange)
                .accessibilityIdentifier("herSentPause")
            if model.items.isEmpty { Text("She hasn't sent anything lately.").font(.footnote) }
            ForEach(model.items, id: \.id) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name).font(.footnote.weight(.semibold)).lineLimit(1)
                    Text(item.text).font(.caption).lineLimit(4)
                    Text(Date(timeIntervalSince1970: item.at), style: .relative).font(.caption2).foregroundStyle(.secondary)
                    if item.unconfirmed { Text(HerMessages.notConfirmed).font(.caption2) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .navigationTitle("She sent")
        .onAppear { model.refresh() }
    }
}
