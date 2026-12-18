// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Needs you on the Watch (docs/NEEDS_YOU.md): the iPhone's list, titles one line each, with the answers that fit a
// wrist (NeedsYouWristItem.answers): a reminder Done / Later (1 hour); an approval opens its card again (never an
// Approve from this list); couldNot and didNotKnow Dismiss or "Open on iPhone". Kept in memory only: the iPhone holds
// the list, and Delete All empties this one. Not measured: on a real Watch.
import SwiftUI
import AmikaCore

@MainActor
@Observable
final class NeedsYouWatchModel {
    static let shared = NeedsYouWatchModel()

    private(set) var items: [NeedsYouWristItem] = []
    private(set) var count = 0

    /// `-AmikaUITestNeedsYou` (with `-AmikaUITestApprovals`, whose seeded approvals the approval item reopens): one
    /// item of each kind, made up, no iPhone (NeedsYouWatchUITests). Never in a normal launch.
    static let uiTestSeeded = ProcessInfo.processInfo.arguments.contains("-AmikaUITestNeedsYou")

    private init() {
        guard Self.uiTestSeeded else { return }
        items = [
            NeedsYouWristItem(id: "didNotKnow:ui-t2", kind: .didNotKnow, title: "What's my sister's dog called?"),
            NeedsYouWristItem(id: "couldNot:ui-t1", kind: .couldNot, title: "Remind me to call Pim"),
            NeedsYouWristItem(id: "reminder:ui-b1:1", kind: .reminderFired, title: "Water the made-up fern"),
            NeedsYouWristItem(id: "approval:oc-ui1", kind: .approval, title: "Let Amika run gmail send_email?",
                              detail: "to: sam@example.com, body: 7 works for me."),
        ]
        count = items.count
    }

    // MARK: - incoming (WatchViewModel.handle)

    func handle(_ message: NeedsYouMessage) {
        guard case .push(_, _, let count, let items) = message else { return }  // request and answer go the other way
        self.items = items
        self.count = count
    }

    /// Asks the iPhone for the list (when the Watch's list appears), only while it is reachable: a request queued
    /// for later has nothing to add.
    func refresh() {
        guard !Self.uiTestSeeded, WatchConnectivityManager.shared.isReachable else { return }
        WatchConnectivityManager.shared.send(.needsYou(.request(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970))) { _ in }
    }

    /// The person answered on the wrist. An approval's Open reopens its card here; Approve and Deny never travel as
    /// a needs-you answer (they go by approval_decision from the card).
    func answer(_ item: NeedsYouWristItem, _ answer: NeedsYouAnswer) {
        if answer == .reopen, item.kind == .approval {
            let id = item.id.hasPrefix("approval:") ? String(item.id.dropFirst("approval:".count)) : item.id
            ApprovalsWatchModel.shared.reopen(id)
            return
        }
        guard NeedsYouMessage.wire(answer) != nil else { return }
        if answer != .openOnPhone { items.removeAll { $0.id == item.id }; count = max(0, count - 1) }
        _ = WatchConnectivityManager.shared.sendOrQueue(.needsYou(.answer(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970,
                                                                          item: item.id, answer: answer)))
    }

    /// The card's "Open on iPhone" for a detail cut at 160 characters (NeedsYouWatch.cardAnswers).
    func openOnPhone(approval id: String) {
        _ = WatchConnectivityManager.shared.sendOrQueue(.needsYou(.answer(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970,
                                                                          item: "approval:\(id)", answer: .openOnPhone)))
    }

    /// Delete All: nothing is left on the wrist.
    func wipe() {
        items = []
        count = 0
    }
}

/// "Needs you: N" on the Watch home, absent at 0 (NeedsYouRow.title). Opens the list.
struct NeedsYouWatchRow: View {
    @Bindable var model = NeedsYouWatchModel.shared

    var body: some View {
        ZStack {
            Color.clear.frame(width: 1, height: 1).allowsHitTesting(false).accessibilityHidden(true)  // so .task runs at 0 too
            if let title = NeedsYouRow.title(count: model.count) {
                NavigationLink { NeedsYouWatchList(model: model) } label: {
                    Label(title, systemImage: "tray.full").font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("needsYouRow")
            }
        }
        .task { model.refresh() }
    }
}

struct NeedsYouWatchList: View {
    @Bindable var model: NeedsYouWatchModel

    var body: some View {
        List {
            if model.items.isEmpty { Text("Nothing waits on you.") }
            ForEach(model.items, id: \.id) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.footnote).lineLimit(3)  // the person reads what they answer (swiftui-pro round 1; was 1)
                    if let status = status(item) {
                        Text(status).font(.caption2).foregroundStyle(.secondary)
                    }
                    ForEach(item.answers, id: \.self) { answer in
                        Button(answer.label) { model.answer(item, answer) }
                            .buttonStyle(.bordered)  // each its own target: a row tap does not fire them all
                            .font(.caption)
                            .accessibilityIdentifier("\(answer.key)-\(item.id)")
                    }
                }
                .accessibilityElement(children: .contain)  // its answers stay buttons of their own
                .accessibilityIdentifier("needsYouWatch-\(item.kind.rawValue)")
            }
        }
        .navigationTitle("Needs you")
        .onAppear { model.refresh() }
        .overlay { ApprovalOverlay() }  // a reopened card shows over this pushed screen, not under it on Home
    }

    private func status(_ item: NeedsYouWristItem) -> String? {
        switch item.state {
        case .expired: NeedsYou.expiredLine
        case .blocked: NeedsYou.blockedLine
        case .open: nil
        }
    }
}
