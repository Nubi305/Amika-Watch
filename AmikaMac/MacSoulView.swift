import SwiftUI
import AmikaCore

/// Her soul (SOUL.md) and what she may do (AGENT.md) on the Mac, read from and written by her brain on this Mac
/// (BrainSoulClient, amika-brain soul_routes.py). An edit becomes a proposal shown before and after; nothing changes
/// until the person taps Save. Undo goes back one of the last ten versions; Reset brings back her original soul.
/// Crisis care, honesty and Delete All are kept outside the soul, so no edit here can change them.
struct MacSoulView: View {
    let client: BrainSoulClient?
    @Environment(\.amikaPalette) private var palette
    @State private var soul: BrainSoulState?
    @State private var agent: BrainAgentState?
    @State private var draft = ""
    @State private var message: String?
    /// A WARN_ON tool the person is setting to on (AgentPolicy.warning): applied only after they confirm.
    @State private var warned: (id: String, text: String)?

    var body: some View {
        AmikaCard {
            AmikaSectionHeader(title: "Her soul", symbol: "heart.text.square")
            note("Who she is, written in a file you own. You can also tell her, like \u{201C}be more playful\u{201D}: she shows you the change first.")
            if let soul {
                TextEditor(text: $draft)
                    .font(.body)
                    .frame(minHeight: 180)
                    .accessibilityIdentifier("soulEditor")
                note("\(draft.count) of \(soul.cap) characters. \(soul.versions) earlier versions kept. Start a line with \"LOCKED:\" to keep it from any change.")
                ForEach(soul.locked, id: \.self) { line in
                    HStack {
                        Label(line, systemImage: "lock.fill").lineLimit(2)
                        Spacer()
                        AmikaButton("Unlock", kind: .secondary, fullWidth: false) { run { try await $0.unlock(line) } }
                    }
                }
                if let pending = soul.pending {
                    proposal(pending)
                } else {
                    HStack(spacing: AmikaSpacing.s) {
                        AmikaButton("Show the change", kind: .primary, fullWidth: false) { run { try await $0.propose(draft) } }
                            .disabled(draft == soul.text)
                            .accessibilityIdentifier("soulPropose")
                        AmikaButton("Undo", kind: .secondary, fullWidth: false) { run { try await $0.undo() } }
                            .disabled(soul.versions == 0)
                        AmikaButton("Reset to her original", kind: .secondary, fullWidth: false) { run { try await $0.reset() } }
                            .disabled(soul.shipped)
                    }
                }
            }
            if let message { note(message) }
        }
        .task { await load() }
        AmikaCard {
            AmikaSectionHeader(title: "What she may do", symbol: "checklist")
            note("On: she does it. Ask first: she asks you and does nothing unless you say yes. Off: she never does it.")
            if let agent {
                ForEach(agent.tools) { tool in
                    Picker(tool.label, selection: Binding(get: { tool.value }, set: { value in setTool(tool.id, value) })) {
                        Text("On").tag("on")
                        // Not offered where there is no turn to ask in (her brain says which): there it works as off.
                        if tool.ask != false {
                            Text("Ask first").tag("ask first")
                        } else if tool.value == "ask first" {
                            Text("Ask first (works as off here)").tag("ask first")
                        }
                        Text("Off").tag("off")
                    }
                    .accessibilityIdentifier("agent.\(tool.id)")
                }
            } else {
                note(client == nil ? "Not shown in UI tests." : "Start her brain on this Mac to see these.")
            }
        }
        .confirmationDialog(warned?.text ?? "", isPresented: Binding(get: { warned != nil },
                                                                     set: { if !$0 { warned = nil } }),
                            titleVisibility: .visible) {
            Button("Set to on") {
                if let id = warned?.id { apply(id, AgentPolicy.on) }
                warned = nil
            }
            Button("Cancel", role: .cancel) { warned = nil }
        }
    }

    private func proposal(_ pending: BrainSoulState.Pending) -> some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.s) {
            Text("Change her soul?").amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.text))
            if !pending.line.isEmpty { Text(pending.line).italic() }
            DisclosureGroup("Before and after") {
                Text("Before").font(.caption.bold())
                Text(pending.before).font(.caption).textSelection(.enabled)
                Text("After").font(.caption.bold())
                Text(pending.after).font(.caption).textSelection(.enabled)
            }
            HStack(spacing: AmikaSpacing.s) {
                AmikaButton("Save", kind: .primary, fullWidth: false) { run { try await $0.save() } }
                    .accessibilityIdentifier("soulSave")
                AmikaButton("Not now", kind: .secondary, fullWidth: false) { run { try await $0.discard() } }
            }
        }
    }

    private func load() async {
        guard let client else { return }
        do {
            let state = try await client.soul()
            soul = state
            draft = state.pending?.after ?? state.text
            agent = try await client.agent()
            message = nil
        } catch {
            message = text(error)
        }
    }

    private func run(_ act: @escaping (BrainSoulClient) async throws -> BrainSoulState) {
        guard let client else { return }
        Task {
            do {
                let state = try await act(client)
                soul = state
                draft = state.pending?.after ?? state.text
                message = nil
            } catch {
                message = text(error)
            }
        }
    }

    private func setTool(_ id: String, _ value: String) {
        if let text = AgentPolicy.warning(for: id, setTo: value) {
            warned = (id, text)  // asked first; nothing changes until they confirm
            return
        }
        apply(id, value)
    }

    private func apply(_ id: String, _ value: String) {
        guard let client else { return }
        Task {
            do { agent = try await client.setTool(id, value) } catch { message = text(error) }
        }
    }

    private func text(_ error: Error) -> String {
        switch error as? BrainSoulError {
        case .refused(let why)?: return why
        case .notDone?: return "Nothing changed."
        case .unreachable?: return "Her brain is not running on this Mac."
        default: return "Her brain did not answer."
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).amikaFont(AmikaType.phoneCaption).foregroundStyle(Color(palette.textSecondary))
            .fixedSize(horizontal: false, vertical: true)
    }
}
