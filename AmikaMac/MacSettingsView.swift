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
                // A second look (docs/briefs/buddies.md): this Mac's own choice (the iPhone's goes to the Watch over
                // their link; the Mac has none to it).
                AmikaCard {
                    AmikaSectionHeader(title: HerLookText.title, symbol: "pawprint")
                    HerLookPicker(tile: 80)
                    note(HerLookText.footer)
                }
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

    private func shared(_ label: String, _ on: Bool) -> some View {
        LabeledContent(label, value: on ? "On" : "Off")
    }
}
