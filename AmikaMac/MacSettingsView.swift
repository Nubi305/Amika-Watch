// Settings: this Mac's own switches, the shared settings (read-only here: the iPhone owns them), Delete All.
import SwiftUI
import AmikaCore

struct MacSettingsView: View {
    @Bindable var model: MacModel
    @Environment(\.amikaPalette) private var palette
    @State private var deleteWord = ""
    @AppStorage(FullBodySwitch.key) private var fullBody = FullBodySwitch.defaultOn

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AmikaSpacing.m) {
                AmikaCard {
                    AmikaSectionHeader(title: "On this Mac", symbol: "macbook")
                    Toggle("Keep Amika on the desk", isOn: Binding(get: { model.onDesk }, set: { model.setOnDesk($0) }))
                        .accessibilityIdentifier("onDeskToggle")
                    Toggle(MacText.clickThroughLabel, isOn: Binding(get: { model.clickThrough }, set: { model.setClickThrough($0) }))
                    note(MacText.clickThroughNote)
                    Toggle(MacText.launchAtLoginLabel, isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                        .accessibilityIdentifier("launchAtLoginToggle")
                    if let message = model.loginItemMessage { note(message) }
                    // docs/briefs/alive-body.md: all of her, standing, in the desk window and the main window.
                    Toggle(FullBodySwitch.title, isOn: $fullBody)
                        .accessibilityIdentifier("fullBodySwitch")
                }
                if let life = model.deskLife { onTheDesk(life) }
                AmikaCard {
                    AmikaSectionHeader(title: "Talk hotkey", symbol: "keyboard")
                    HStack(spacing: AmikaSpacing.s) {
                        TextField("Hotkey, like Control+Space", text: $model.hotkeyWanted)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { model.applyHotkey() }
                            .accessibilityIdentifier("hotkeyField")
                        Button("Use this hotkey") { model.applyHotkey() }
                            .accessibilityIdentifier("hotkeyApply")
                    }
                    if let error = model.hotkeyError {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.text))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("hotkeyError")
                    }
                    Text(model.hotkeyMessage).amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.text))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("hotkeyMessage")
                    note(MacConnect.micWhy)
                }
                AmikaCard {
                    AmikaSectionHeader(title: "The hour", symbol: "clock")
                    Toggle(MacText.speakHourLabel, isOn: Binding(get: { model.speakHour }, set: { model.setSpeakHour($0) }))
                        .accessibilityIdentifier("speakHourToggle")
                    note(MacText.speakHourNote)
                    if model.isQuiet {
                        AmikaButton("End quiet now", kind: .secondary, fullWidth: false) { model.endQuiet() }
                    } else {
                        AmikaButton("Quiet until tomorrow", systemImage: "moon.fill", kind: .secondary, fullWidth: false) {
                            model.quietUntilTomorrow()
                        }
                        .accessibilityIdentifier("quietButton")
                    }
                }
                AmikaCard {
                    AmikaSectionHeader(title: "Shared with the Watch and iPhone", symbol: "applewatch")
                    shared("Hourly time", model.shared.hourlyTimeVoice)
                    shared("Hourly digest", model.shared.hourlyDigest)
                    shared("Voice", model.shared.voice)
                    shared("Haptics only", model.shared.hapticsOnly)
                    LabeledContent("Quiet hours", value: model.shared.quietHours.enabled
                        ? "\(model.shared.quietHours.start.text) to \(model.shared.quietHours.end.text)" : "Off")
                    note(MacText.sharedSettingsNote)
                }
                MacSoulView(client: model.soulClient)
                AmikaCard {
                    AmikaSectionHeader(title: "Delete All My Amika Data", symbol: "trash")
                    Text(DeleteAll.confirmation).amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.text))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: AmikaSpacing.s) {
                        TextField("Type \(DeleteAll.confirmWord) to confirm", text: $deleteWord)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("deleteWord")
                        AmikaButton("Delete everything", systemImage: "trash", kind: .destructive, fullWidth: false) {
                            deleteWord = ""
                            Task { await model.deleteAll() }
                        }
                        .disabled(deleteWord != DeleteAll.confirmWord || model.deleting)
                        .accessibilityIdentifier("deleteAll")
                    }
                    if let message = model.deleteMessage {
                        Text(message).amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.text))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("deleteMessage")
                    }
                    if model.deleteOfferForce {
                        note(DeleteAll.forceWarning)
                        AmikaButton(DeleteAll.forceButton, kind: .destructive, fullWidth: false) {
                            Task { await model.deleteAll(force: true) }
                        }
                    }
                }
            }
            .padding(AmikaSpacing.l)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).amikaFont(AmikaType.phoneCaption).foregroundStyle(Color(palette.textSecondary))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Desk life (docs/briefs/desk-life.md step 4): how she lives on the desk and what she checks for them.
    private func onTheDesk(_ life: MacDeskLife) -> some View {
        AmikaCard {
            AmikaSectionHeader(title: "On the desk", symbol: "figure.walk")
            Toggle("Wander", isOn: Binding(get: { life.settings.wander }, set: { on in life.update { $0.wander = on } }))
                .accessibilityIdentifier("deskWanderToggle")
            note("Now and then she walks along the bottom of the screen. Never while you type, in Low Power Mode or with Reduce Motion.")
            Picker("Pace", selection: Binding(get: { life.settings.pace }, set: { pace in life.update { $0.pace = pace } })) {
                Text("Calm").tag(DeskPace.calm)
                Text("Lively").tag(DeskPace.lively)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("deskPacePicker")
            Toggle("Sleep at night", isOn: Binding(get: { life.settings.sleepAtNight }, set: { on in life.update { $0.sleepAtNight = on } }))
                .accessibilityIdentifier("deskSleepToggle")
            note("She dims and sleeps during your quiet hours.")
            Text("Check for me").amikaFont(AmikaType.phoneCallout).foregroundStyle(Color(palette.text))
            ForEach(DeskSource.allCases, id: \.self) { source in
                if DeskChecks.followsExisting(source) {
                    // Calendar and Reminders follow switches that already exist: shown, set where they live.
                    LabeledContent(DeskChecks.title(source),
                                   value: DeskChecks.isOn(source, desk: life.settings, shared: model.shared) ? "On" : "Off")
                    if let place = DeskChecks.note(source) { note(place.prefix(1).uppercased() + place.dropFirst() + ".") }
                } else {
                    Toggle(DeskChecks.title(source), isOn: Binding(get: { life.settings.checks(source) }, set: { on in
                        life.update { if on { $0.checks.insert(source) } else { $0.checks.remove(source) } }
                    }))
                    .accessibilityIdentifier("deskCheck" + DeskChecks.title(source))
                }
            }
            note("She looks only where what she may do (above) has it on, and her bubbles stay silent. Mail, Messages and Updates are off until you turn them on.")
            Toggle("Show previews", isOn: Binding(get: { life.settings.showPreviews }, set: { on in life.update { $0.showPreviews = on } }))
                .accessibilityIdentifier("deskPreviewsToggle")
            note("Off: her bubbles say who and how many, never what was written. On: a mail's subject, an event's title or a reminder's name too. Her bubbles never show in screenshots or shared screens.")
        }
    }

    private func shared(_ label: String, _ on: Bool) -> some View {
        LabeledContent(label, value: on ? "On" : "Off")
    }
}
