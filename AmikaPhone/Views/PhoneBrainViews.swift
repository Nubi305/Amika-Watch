// The iPhone as her mind (docs/PHONE_BRAIN.md): the setting, and the Lab's view of her two minds (docs/LAB.md).
// The words and numbers are AmikaCore's (BrainChoice.swift, tested on Linux); these views only lay them out.
import SwiftUI
import AmikaCore

/// Settings > Her mind: Auto (default), Mac, iPhone.
struct BrainSettingsSection: View {
    let model: PhoneModel
    @Environment(\.dynamicTypeSize) private var typeSize
    private var brain: PhoneBrain { .shared }
    /// Her own mind is on this iPhone (her GGUF ready): the Mac is the optional bigger brain.
    private var herMind: Bool { PhoneHerMind.shared.ready }

    var body: some View {
        Section {
            answers
            Text(brain.setting.explanation(herMind: herMind, macPaired: model.macPaired)).font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("brainSettingLine")
            if !herMind, !model.liteAvailability.isAvailable {
                Text(model.liteAvailability.message).font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let waiting = brain.outbox.waitingCount(macPaired: model.macPaired) {
                LabeledContent("Turns waiting for your Mac", value: "\(waiting)").accessibilityIdentifier("brainTurnsWaiting")
            }
        } header: {
            Text("Her mind").foregroundStyle(.amikaText)
        } footer: {
            Text(BrainSetting.keptLine(herMind: herMind, macPaired: model.macPaired))
            .foregroundStyle(.amikaText)  // palette text, not the system footer grey (run 47514814572: Settings footers 3.33:1)
        }
    }

    /// Side by side, or one row each at the accessibility sizes, where a segment has no room for its word.
    @ViewBuilder private var answers: some View {
        let picker = Picker("Answers", selection: Binding(get: { brain.setting }, set: { brain.set($0) })) {
            ForEach(BrainSetting.allCases, id: \.rawValue) { Text($0.title).tag($0) }
        }
        .accessibilityIdentifier("brainSetting")
        if typeSize.isAccessibilitySize {
            picker.pickerStyle(.inline).labelsHidden()
        } else {
            picker.pickerStyle(.segmented)
        }
    }
}

/// Lab: per mind, the time from the end of his message to her first word and her first sound, last 10 turns each,
/// and which mind Auto would pick now, and why.
struct BrainLabScreen: View {
    let model: PhoneModel
    private var brain: PhoneBrain { .shared }

    var body: some View {
        List {
            Section(amika: "Auto now") {
                Text(model.brainLabAutoNow).accessibilityIdentifier("brainAutoNow")
                    .fixedSize(horizontal: false, vertical: true)
                Text("Measured on this iPhone, from the end of your message. Probe rows are your Mac timed in the background (her brain's first token for a short fixed prompt, no voice).")
                    .font(.footnote).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(BrainKind.allCases, id: \.rawValue) { kind in
                Section(amika: kind.name) {
                    Text(BrainLab.summary(kind, speed: brain.speed)).fixedSize(horizontal: false, vertical: true)
                    ForEach(BrainLab.turns(kind, speed: brain.speed)) { row in
                        VStack(alignment: .leading) {
                            Text(row.title)
                            Text(row.detail).font(.footnote).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .navigationTitle("Her two minds")
    }
}
