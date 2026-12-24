import AmikaCore
import SwiftUI
import UIKit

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
            NavigationLink("What she can do") { AgentToolsScreen() }
                .accessibilityIdentifier("settings.agentTools")
            NavigationLink("Skills") { SkillsScreen() }
                .accessibilityIdentifier("settings.skills")
            NavigationLink("What I did") { DidScreen() }
                .accessibilityIdentifier("settings.did")
            NavigationLink("Her home") { HomeSettingsScreen() }
                .accessibilityIdentifier("settings.home")
        } header: {
            Text("Her soul").foregroundStyle(.amikaText)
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
                Text("SOUL.md").foregroundStyle(.amikaText)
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
                    Text("Locked lines").foregroundStyle(.amikaText)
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

/// Settings > What she can do (real tasks step 3, docs/briefs/real-tasks.md): AGENT.md's phone tools, each with its
/// switch and one plain sentence (AmikaCore HerAbilities), and "Turn on everything": the switches (HerAbilities.
/// everythingOn: calendar.add keeps its read-back, Shortcuts keeps its warning) and then the iOS permissions in a row,
/// each with its why and its result; a refused one gets Open Settings. Enforced where each tool is called (AgentHands).
struct AgentToolsScreen: View {
    @State private var policy = AgentPolicy()
    /// A WARN_ON tool the person is setting to on (AgentPolicy.warning): applied only after they confirm.
    @State private var warned: (id: String, text: String)?
    @State private var walk = PermissionWalk()
    @State private var walking = false
    /// The permission iOS is asking now (its sheet is up).
    @State private var asking: PhonePermission?
    /// Easy setup's row opens this screen and starts the walk at once.
    var startsWalk = false
    /// How each permission her hands need stands on this iPhone (PhoneHandsDevice): read when shown and on every return.
    @State private var table: HandsTable?
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Form {
            permissions
            Section {
                // The app's own button (its colours pass the audit in light and dark); `.borderedProminent` failed
                // contrast in dark (Compile 50505447884).
                AmikaButton(walking ? "Turning on everything…" : "Turn on everything") {
                    Task { await turnOnEverything() }
                }
                .disabled(walking)
                .accessibilityIdentifier("abilities.turnOnEverything")
                ForEach(PhonePermission.allCases) { permission in
                    if walking || walk.answers[permission] != nil { permissionRow(permission) }
                }
                if let summary = walk.summary {
                    Text(summary).foregroundStyle(.amikaText).accessibilityIdentifier("abilities.summary")
                }
            } footer: {
                Text("Turns on each tool below, then asks iOS for what they need, one at a time. Adding to your calendar still reads back first, and messages and calls still wait for your tap to send.")
                    .foregroundStyle(.amikaText)
            }
            Section {
                // Only the tools the phone enforces in code (the lead's review): a switch shown is a switch obeyed.
                ForEach(HerAbilities.shown, id: \.id) { tool in
                    VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                        Picker(tool.label, selection: binding(tool.id)) {
                            Text("On").tag(AgentPolicy.on)
                            // no "ask first" where there is no turn of theirs to ask in (it would work as off)
                            if !AgentPolicy.askAsOffPhone.contains(tool.id) { Text("Ask first").tag(AgentPolicy.ask) }
                            Text("Off").tag(AgentPolicy.off)
                        }
                        .accessibilityIdentifier("agent.\(tool.id)")
                        Text(HerAbilities.sentence(tool.id))
                            .font(.footnote)
                            .foregroundStyle(.amikaText)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("agent.\(tool.id).sentence")
                        if let kept = HerAbilities.keptLine(tool.id) {
                            Text(kept).font(.footnote).foregroundStyle(.amikaText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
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
        .navigationTitle("What she can do")
        .navigationBarTitleDisplayMode(.inline)
        .task { table = await PhoneHandsDevice.current() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {  // back from Settings, or from iOS's own question, whose answer can land a moment later
                table = await PhoneHandsDevice.current()
                try? await Task.sleep(for: .seconds(1))
                table = await PhoneHandsDevice.current()
            }
        }
        .onAppear {
            policy = PhoneSoul.policy()
            if startsWalk && !walking && walk.answers.isEmpty { Task { await turnOnEverything() } }
        }
    }

    /// A line for each permission her hands need: how it stands, and one tap to the place that changes it.
    @ViewBuilder private var permissions: some View {
        Section {
            ForEach(HandsPermission.allCases) { permission in
                Button { Task { await change(permission) } } label: {
                    VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                        Text(permission.title).font(.headline).foregroundStyle(.amikaText)
                        Text(table?.line(permission) ?? "Checking…").font(.footnote).foregroundStyle(.amikaText)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("hands.permission.\(permission.rawValue)")
            }
            NavigationLink("Test her hands") { CheckupScreen() }
                .accessibilityIdentifier("hands.test")
        } header: {
            Text("What her hands need").foregroundStyle(.amikaText)
        }
    }

    private func change(_ permission: HandsPermission) async {
        guard let table else { return }
        let state = table.state(permission)
        switch permission.tap(state) {
        case .nothing: return
        case .ask:
            if await !PhoneHandsDevice.ask(permission, from: state) { open(UIApplication.openSettingsURLString) }
        case .settings: open(UIApplication.openSettingsURLString)
        case .notificationSettings: open(UIApplication.openNotificationSettingsURLString)
        }
        self.table = await PhoneHandsDevice.current()
    }

    private func open(_ page: String) {
        if let url = URL(string: page) { openURL(url) }
    }

    /// One permission: its title and why, then its result (or that iOS is asking now), and Open Settings if refused.
    @ViewBuilder private func permissionRow(_ permission: PhonePermission) -> some View {
        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
            Text(permission.title).font(.headline)
            Text(permission.why).font(.footnote).foregroundStyle(.amikaText)
                .fixedSize(horizontal: false, vertical: true)
            if let answer = walk.answers[permission] {
                Text(answer.line(permission))
                    .fixedSize(horizontal: false, vertical: true)
                    // "Allowed." alone was "not human-readable" to the audit (Compile 50505447884): it says whose.
                    .accessibilityLabel("\(permission.title): \(answer.line(permission))")
                    .accessibilityIdentifier("abilities.result.\(permission.rawValue)")
                if answer.opensSettings {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .accessibilityIdentifier("abilities.openSettings.\(permission.rawValue)")
                }
            } else if asking == permission {
                Text("Asking now…").foregroundStyle(.amikaText)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The switches first (one write of AGENT.md), then each permission in turn.
    private func turnOnEverything() async {
        walking = true
        walk = PermissionWalk()
        let next = HerAbilities.everythingOn(PhoneSoul.policy())
        next.policy.write(home: PhoneSoul.home())
        policy = PhoneSoul.policy()
        while let permission = walk.next {
            asking = permission
            walk.record(await PhonePermissions.ask(permission), for: permission)
        }
        asking = nil
        walking = false
        table = await PhoneHandsDevice.current()
        PhoneSetup.shared.abilitiesWalked = true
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

/// Settings > Skills (her-skills step 2, docs/briefs/her-skills.md): every skill her hands brain may plan (AmikaCore
/// SkillRegistry), with what it does, its permission and its switch. A switch is AGENT.md's, so skills that share one
/// say so (SkillSettings.detail); turning one on never skips the read-back of a tool that is off by default.
struct SkillsScreen: View {
    @State private var policy = AgentPolicy()

    var body: some View {
        Form {
            Section {
                ForEach(SkillSettings.rows, id: \.skill.id) { row in
                    VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                        Toggle(row.skill.name, isOn: Binding(get: { SkillSettings.isOn(row, policy) },
                                                             set: { on in
                                                                 PhoneSoul.setTool(row.tool, SkillSettings.value(turningOn: on, tool: row.tool))
                                                                 policy = PhoneSoul.policy()
                                                             }))
                            .accessibilityIdentifier("skills.\(row.skill.id)")
                        Text(SkillSettings.detail(row))
                            .font(.footnote)
                            .foregroundStyle(.amikaText)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("skills.\(row.skill.id).detail")
                    }
                }
            } footer: {
                Text("Ask first: she reads it back and does it only when you say yes. Never from the Watch: only from your iPhone. Your Mac keeps its own list.")
                    .foregroundStyle(.amikaText)
            }
        }
        .amikaScreenBackground()
        .navigationTitle("Skills")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { policy = PhoneSoul.policy() }
    }
}

/// Settings > What I did (her-skills step 2): her log of the skills she ran or tried (AmikaCore DidLog), newest first,
/// by day, for 30 days. It stays on this iPhone; Delete All removes it. A flagged turn is never in it.
struct DidScreen: View {
    @State private var days: [(day: Date, entries: [DidEntry])] = []

    var body: some View {
        Form {
            if days.isEmpty {
                Text("Nothing yet. When I set, read or change something for you, it shows here.")
                    .foregroundStyle(.amikaText)
                    .accessibilityIdentifier("did.empty")
            }
            ForEach(days, id: \.day) { day in
                Section(day.day.formatted(date: .complete, time: .omitted)) {
                    ForEach(Array(day.entries.enumerated()), id: \.offset) { _, entry in
                        VStack(alignment: .leading, spacing: AmikaSpacing.xs) {
                            Text(DidLog.line(entry))
                                .fixedSize(horizontal: false, vertical: true)
                            Text(entry.at.formatted(date: .omitted, time: .shortened) + Self.from(entry.source))
                                .font(.footnote)
                                .foregroundStyle(.amikaText)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("did.entry")
                    }
                }
            }
        }
        .amikaScreenBackground()
        .navigationTitle("What I did")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { days = Self.byDay(PhoneHands.shared.did, calendar: .current) }
    }

    static func from(_ source: DidEntry.Source) -> String {
        switch source {
        case .phone: return ""
        case .watch: return ", from your Watch"
        case .siri: return ", from Siri or a Shortcut"
        case .mac: return ", on your Mac"
        case .mcp: return ", through a server you added"
        case .proactive: return ", on my own"
        }
    }

    static func byDay(_ log: DidLog, calendar: Calendar) -> [(day: Date, entries: [DidEntry])] {
        var out: [(day: Date, entries: [DidEntry])] = []
        for entry in log.entries.reversed() {
            let day = calendar.startOfDay(for: entry.at)
            if let last = out.indices.last, out[last].day == day { out[last].entries.append(entry) } else { out.append((day, [entry])) }
        }
        return out
    }
}
