// Voice at :00 (D-26, docs/VOICE.md): the iPhone's switches, one per route. Written on Linux; compiled and audited
// by the macOS CI. The switches travel to the Watch with the other settings (watch-only keys, not the Bridge's).
import SwiftUI
import AmikaCore

struct VoiceAtHourSettingsSection: View {
    @Bindable var model: PhoneModel

    var body: some View {
        Section {
            Toggle("Companion Mode", isOn: $model.settings.companionMode)
                .accessibilityIdentifier("companionModeToggle")
            Text("She speaks every hour on the Watch speaker by herself. Start it on the Watch (Settings > Amika at :00). It runs a Mind & Body workout session: the Watch shows a workout in progress and your Activity rings move as during any workout (how much: not measured). Battery: not measured yet (Lab). Amika saves no workout to Health or the Workout app history; what the Watch itself records during the session (heart rate, active energy) is not measured. It ends at bedtime (quiet hours), on the charger, in Low Power Mode or below the battery floor.")
                .font(.footnote)
            if model.settings.companionMode {
                Stepper("Stop below \(model.settings.companionBatteryFloor)% battery",
                        value: $model.settings.companionBatteryFloor, in: 0...80, step: 5)
                    .accessibilityIdentifier("companionFloorStepper")
                // Wrist part 3: opt-in, so the user does not tap Start every morning.
                Toggle("Start it when I first open Amika in the morning", isOn: $model.settings.companionAutoStart)
                    .accessibilityIdentifier("companionAutoStartToggle")
            }
            // D-55: not in this build (one extended-runtime type per Watch app; the breathing minute keeps it), so
            // the switch is not shown. docs/VOICE.md says why.
            if SmartAlarmPlan.inThisBuild {
                Toggle("Smart alarm (experiment)", isOn: $model.settings.smartAlarmChain)
                    .accessibilityIdentifier("smartAlarmToggle")
                Text("The Watch arms the next hour each time you open Amika there; at :00 it shows the system alarm screen and she speaks. watchOS does not let it arm the hour after by itself.")
                    .font(.footnote)
            }
            Toggle("Her voice on the iPhone", isOn: $model.settings.phoneVoice)
                .accessibilityIdentifier("phoneVoiceToggle")
            Text("For the hourly only: when the Watch is on its charger or away, the iPhone's hourly plays her line. Her replies when you talk to her are not changed by this switch. AirPods: iOS decides where a notification sound plays, and usually keeps it on the iPhone. To hear the line in AirPods, try Settings > Notifications > Announce Notifications for Amika (Siri would read it in Siri's voice; not checked on a device).")
                .font(.footnote)
        } header: {
            Text("Amika at :00").foregroundStyle(.amikaText)
        } footer: {
            Text("With none of these, the Watch taps at :00 and she speaks when you tap the hourly.").foregroundStyle(.amikaText)
        }
    }
}
