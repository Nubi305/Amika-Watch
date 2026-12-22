// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Needs you (docs/NEEDS_YOU.md): Home's one row with the count (absent at 0) and the one list screen. Items newest
// first, grouped by kind only when more than 6, each answered in place. Dynamic Type through AX5 (buttons wrap to a
// column when a row does not fit), VoiceOver (one element per item, its answers as actions), Reduce Motion (no
// animation when it is on). What each answer does is AmikaCore NeedsYouList's; PhoneNeedsYou does it.
// Not measured: on a real iPhone, at AX5, with VoiceOver.
import SwiftUI
import AmikaCore

/// Home's "Needs you: N" row; nothing at all at 0 (NeedsYouRow.title).
struct NeedsYouRowButton: View {
    let needs: PhoneNeedsYou
    @Bindable var navigator = AppNavigator.shared

    var body: some View {
        if let title = NeedsYouRow.title(count: needs.count) {
            Button { navigator.needsYouShown = true } label: {
                Label(title, systemImage: "tray.full")
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 44)
            }
            .buttonStyle(AmikaCardButtonStyle())
            .accessibilityIdentifier("approvalsButton")  // the row that replaced "N things to approve" (SparksUITests)
            .accessibilityHint("Opens what waits on you")
        }
    }
}

struct NeedsYouView: View {
    let needs: PhoneNeedsYou
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            List {
                if needs.items.isEmpty {
                    Text("Nothing waits on you.")
                        .accessibilityIdentifier("needsYouEmpty")
                }
                ForEach(groups, id: \.key) { group in
                    Section {
                        ForEach(group.items) { item in
                            NeedsYouRowView(item: item) { choice in self.answer(item, choice) }
                        }
                    } header: {
                        if let kind = group.kind { Text(kind.heading).foregroundStyle(.amikaText) }
                    }
                }
            }
            .animation(reduceMotion ? nil : .default, value: needs.items.map(\.id))  // Reduce Motion: nothing moves
            .navigationTitle("Needs you")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .refreshable {
                await SparksModel.shared.refresh()
                needs.refresh()
            }
            .task { needs.refresh() }
        }
        .accessibilityIdentifier("needsYouList")
    }

    private struct ItemGroup { let key: String; let kind: NeedsYouKind?; let items: [NeedsYouItem] }

    /// Newest first; by kind only when more than 6 (NeedsYouList.grouped's rule, on the snapshot shown).
    private var groups: [ItemGroup] {
        let items = needs.items
        guard items.count > 6 else { return items.isEmpty ? [] : [ItemGroup(key: "all", kind: nil, items: items)] }
        return NeedsYouKind.allCases.compactMap { kind in
            let of = items.filter { $0.kind == kind }
            return of.isEmpty ? nil : ItemGroup(key: kind.rawValue, kind: kind, items: of)
        }
    }

    private func answer(_ item: NeedsYouItem, _ answer: NeedsYouAnswer) {
        Task {
            await needs.answer(item.id, answer)
            switch answer {
            case .tryAgain, .tellHer: dismiss()  // Chat is open with the field filled, or their question above it
            default: break
            }
        }
    }
}

/// One item: its title, its status line, an approval's what / why / who, and its answers.
private struct NeedsYouRowView: View {
    let item: NeedsYouItem
    let act: (NeedsYouAnswer) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(item.title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(spokenLabel)
            if let status = item.status {
                Text(status).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            if item.kind == .approval, item.state == .open, let detail = item.detail, !detail.isEmpty {
                Text(detail).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            // Chosen by text size, laid out once (not ViewThatFits: check_guards.py no_view_that_fits_on_iphone).
            if typeSize >= .xLarge || item.answers.count > 2 {
                VStack(alignment: .leading, spacing: 8) { buttons }
            } else {
                HStack(spacing: 8) { buttons }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)  // its answers stay buttons of their own, named by their label
        .accessibilityIdentifier("needsYou-\(item.kind.rawValue)")
    }

    @ViewBuilder private var buttons: some View {
        ForEach(item.answers, id: \.self) { answer in
            // The app's own styles, whose colours are in the contrast proof (docs/DESIGN.md), not `.bordered`: its
            // tinted text on a translucent fill measured below 4.5:1 on Home before, and is the likely source of the
            // element-less "Contrast failed" on this list (Compile 49053342535; read, not proven).
            if answer == .approve {
                Button { act(answer) } label: { Text(answer.label).fixedSize(horizontal: false, vertical: true) }
                    .buttonStyle(AmikaPrimaryButtonStyle(minHeight: 44))
                    .accessibilityIdentifier(identifier(answer))
            } else {
                Button(role: answer == .deny ? .destructive : nil) { act(answer) } label: {
                    Text(answer.label).fixedSize(horizontal: false, vertical: true).frame(minHeight: 44)
                }
                .buttonStyle(AmikaCardButtonStyle())
                .accessibilityIdentifier(identifier(answer))
            }
        }
    }

    private func identifier(_ answer: NeedsYouAnswer) -> String {
        // approve-<id> / deny-<id> as the approvals inbox had them (SparksUITests); <answer>-<item id> for the rest
        item.kind == .approval ? "\(answer.key)-\(item.source)" : "\(answer.key)-\(item.id)"
    }

    private var spokenLabel: String {
        let kind: String = switch item.kind {
        case .reminderFired: "Reminder"
        case .couldNot: "Couldn't set"
        case .didNotKnow: "She didn't know"
        case .approval: "To approve"
        }
        return [kind, item.title].joined(separator: ". ")
    }
}

/// Tell her: their question above Chat's field, until they send a turn or close it (PhoneNeedsYou.askedAbove).
struct NeedsYouAskedAbove: View {
    @Bindable var needs = PhoneNeedsYou.shared

    var body: some View {
        if let asked = needs.askedAbove {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("You asked: \(asked)")
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button { needs.askedAbove = nil } label: {
                    Image(systemName: "xmark.circle").frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Close")
            }
            .accessibilityIdentifier("needsYouAskedAbove")
        }
    }
}
