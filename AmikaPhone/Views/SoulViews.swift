import AmikaCore
import SwiftUI

/// Settings > Her Mind: her soul (SOUL.md) and what she may do (AGENT.md), both the person's (docs/briefs/soul.md).
/// A soul change is always a proposal first, shown before and after; nothing is written until Save. Undo puts back
/// the version before the last save (ten are kept); Reset brings back her original soul. Crisis care, honesty and
/// Delete All are not here: no soul can change them.
struct SoulSettingsSection: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Section {
            NavigationLink("Her soul") { SoulScreen(model: model) }
                .accessibilityIdentifier("settings.soul")
            NavigationLink("What she may do") { AgentToolsScreen() }
                .accessibilityIdentifier("settings.agentTools")
            NavigationLink("Her home") { HomeSettingsScreen() }
                .accessibilityIdentifier("settings.home")
        } header: {
            Text("Her soul")
        } footer: {
            Text("Her character and her tools are yours to change. Ask her by talking (\"be more playful\") or edit here; nothing changes until you tap Save.")
                .foregroundStyle(.amikaText)
        }
    }
}

/// The Save card: her proposal as before and after, with Save and Not now.
struct SoulProposalCard: View {
    let proposal: SoulProposal
    let save: () -> Void
    let discard: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Change her soul?").font(.headline)
            if !proposal.line.isEmpty {
                Text(Soul.cardLine(proposal.line)).font(.body)  // review 8: one person ("with you when you're tired")
            }
            DisclosureGroup("Before and after") {
                Text("Before").font(.caption.bold())
                Text(proposal.before).font(.caption).textSelection(.enabled)
                Text("After").font(.caption.bold())
                Text(proposal.after).font(.caption).textSelection(.enabled)
            }
            HStack {
                Button("Save", action: save).buttonStyle(.borderedProminent).accessibilityIdentifier("soul.save")
                Button("Not now", action: discard).accessibilityIdentifier("soul.discard")
            }
        }
        .padding(.vertical, 4)
    }
}

struct SoulScreen: View {
    @Bindable var model: PhoneModel
    @State private var text = ""
    @State private var saved = ""
    @State private var versions = 0
    @State private var note = ""
    @State private var locked: [String] = []

    var body: some View {
        Form {
            if let proposal = model.soulProposal {
                Section { SoulProposalCard(proposal: proposal, save: save, discard: discard) }
            }
            Section {
                TextEditor(text: $text)
                    .frame(minHeight: 260)
                    .font(.callout)
                    .accessibilityLabel("Her soul")
                    .accessibilityIdentifier("soul.text")
                Button("Propose this change") { propose() }
                    .disabled(text == saved)
                    .accessibilityIdentifier("soul.propose")
            } header: {
                Text("SOUL.md")
            } footer: {
                Text(note.isEmpty ? "Her character in her own file on this iPhone. Up to \(SoulScreen.cap) characters. Start a line with LOCKED: to keep it from any change." : note)
                    .foregroundStyle(.amikaText)
            }
            if !locked.isEmpty {
                Section {
                    ForEach(locked, id: \.self) { line in
                        HStack {
                            Label(line, systemImage: "lock.fill").lineLimit(3)
                            Spacer()
                            Button("Unlock") { act { $0.unlock(line) } }
                        }
                    }
                } header: {
                    Text("Locked lines")
                } footer: {
                    Text("No change she proposes can touch these.").foregroundStyle(.amikaText)
                }
            }
            Section {
                Button("Undo last change") { act { $0.undo() } }
                    .disabled(versions == 0)
                    .accessibilityIdentifier("soul.undo")
                Button("Reset to her original soul", role: .destructive) { act { $0.reset() } }
                    .accessibilityIdentifier("soul.reset")
            } footer: {
                Text("\(versions) earlier version\(versions == 1 ? "" : "s") kept (up to \(Soul.historyKeep)).").foregroundStyle(.amikaText)
            }
        }
        .amikaScreenBackground()
        .navigationTitle("Her soul")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
    }

    static var cap: Int { PhoneSoul.shipped().map { Soul.cap($0) } ?? 0 }

    private func load() {
        guard let store = PhoneSoul.store() else { return }
        saved = store.read()
        text = saved
        versions = store.versions().count
        locked = Soul.locked(saved)
    }

    private func propose() {
        guard let store = PhoneSoul.store(), let talk = PhoneSoul.talk else { return }
        let problem = store.refusal(text)
        guard problem.isEmpty, let proposal = store.propose(text) else {
            note = problem.isEmpty ? "Nothing to change." : Soul.problemText[problem] ?? "This can't be saved."
            return
        }
        // The lead's review 2: no line the crisis screen flags is ever written. Its new lines are screened first.
        // The lead's review 3: a line touching self-harm, suicide, death, an overdose or a weapon is refused by the
        // lexicon first (Soul.touchesHarm, as on the Mac), whatever the screen would say.
        // The lead's reviews 5-8: the floor's check, as soul_routes.py does on the Mac: an age under 18 (a year of
        // birth read with this year), a school grade, a minor-coded word, dependency and control, a deed she did not
        // do; on canonical text, each new line alone, where it meets its neighbour, and run together
        // (Soul.settingsRefusal).
        let before = store.read(), screen = PhoneCrisisScreen.shared
        let year = Calendar.current.component(.year, from: Date())
        let refused = Soul.settingsRefusal(before, text, year: year)
        guard refused.isEmpty else {
            note = Soul.problemText[refused] ?? "This can't be saved."
            return
        }
        let reads = Soul.settingsScreenTexts(before, text)
        let epoch = talk.epoch  // Delete All or a turn while the screen reads: nothing is held after it
        Task {
            let flagged = await Task.detached { reads.contains { screen.flags($0) } }.value  // reviews 7, 8: canonical, lines that meet
            guard !flagged else {
                note = Soul.problemText["safety"] ?? "This can't be saved."
                return
            }
            guard talk.hold(proposal, ifEpoch: epoch) else {
                note = "Nothing was held: something changed while it was being checked. Try again."
                return
            }
            note = ""
            model.soulProposal = proposal
        }
    }

    private func save() {
        guard let proposal = model.soulProposal else { return }
        model.soulProposal = nil
        let saved = PhoneSoul.talk?.savePending(proposal) == true  // only while live, and only what was shown
        note = saved ? "Saved." : "Nothing was saved: her soul changed since, the change expired, or it could not be written."
        PhoneHerMind.shared.soulChanged()
        load()
    }

    private func discard() {
        model.soulProposal = nil
        PhoneSoul.talk?.discard()
    }

    private func act(_ change: (SoulStore) -> Bool) {
        guard let store = PhoneSoul.store() else { return }
        discard()
        note = change(store) ? "Done." : "Nothing to change."
        PhoneHerMind.shared.soulChanged()
        load()
    }
}

/// AGENT.md: each of her tools on, ask first or off. Enforced where each tool is called (AgentHands, the Bridge).
struct AgentToolsScreen: View {
    @State private var policy = AgentPolicy()
    /// A WARN_ON tool the person is setting to on (AgentPolicy.warning): applied only after they confirm.
    @State private var warned: (id: String, text: String)?

    var body: some View {
        Form {
            Section {
                // Only the tools the phone enforces in code (the lead's review): a switch shown is a switch obeyed.
                ForEach(AgentPolicy.tools.filter { AgentPolicy.enforcedPhone.contains($0.id) }, id: \.id) { tool in
                    Picker(tool.label, selection: binding(tool.id)) {
                        Text("On").tag(AgentPolicy.on)
                        // no "ask first" where there is no turn of theirs to ask in (it would work as off)
                        if !AgentPolicy.askAsOffPhone.contains(tool.id) { Text("Ask first").tag(AgentPolicy.ask) }
                        Text("Off").tag(AgentPolicy.off)
                    }
                    .accessibilityIdentifier("agent.\(tool.id)")
                }
            } footer: {
                Text("Off: she never uses it. Ask first: she asks and does it only when you say yes. Your Mac keeps its own list.")
                    .foregroundStyle(.amikaText)
            }
            Section {
                // place-remind: home and work, the places she watches, why one cannot ring, the Shortcuts fallback
                NavigationLink("Place reminders") { PlaceRemindersScreen() }
                    .accessibilityIdentifier("agent.places.remind.settings")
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
        .amikaScreenBackground()
        .navigationTitle("What she may do")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { policy = PhoneSoul.policy() }
    }

    private func binding(_ id: String) -> Binding<String> {
        Binding(get: { policy.settings[id] ?? AgentPolicy.on },
                set: { value in
                    if let text = AgentPolicy.warning(for: id, setTo: value) {
                        warned = (id, text)  // asked first; nothing changes until they confirm
                        return
                    }
                    apply(id, value)
                })
    }

    private func apply(_ id: String, _ value: String) {
        PhoneSoul.setTool(id, value)
        policy = PhoneSoul.policy()
    }
}
