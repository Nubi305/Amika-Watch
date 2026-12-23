// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import AmikaCore
import SwiftUI

/// everywhere: Settings > Her mind > "Where she shows up": what this build gives her surfaces (her messages, widgets,
/// the Watch face) and what the missing piece would add (AmikaCore EverywhereSetup, tested). The first-run branch's
/// "Is she working?" check reads the same lines.
struct EverywhereSettingsSection: View {
    @State private var lines: [String] = []
    /// everywhere step 2: their words (an event's title, a reminder's text) on her widgets and the Watch face. Off by
    /// default: "An event at 3pm". "Keep her words off the locked screen" keeps them off whatever this says.
    @AppStorage(SurfaceSnapshot.previewsKey) private var showPreviews = false
    /// everywhere step 4 (R-016: theirs to switch): her dimmed face and the next thing on the Watch's Always On display.
    @AppStorage(SurfaceAlwaysOn.key) private var alwaysOn = SurfaceAlwaysOn.defaultOn

    var body: some View {
        Section {
            Toggle("Show previews on her widgets and Watch face", isOn: $showPreviews)
                .accessibilityIdentifier("surfacePreviewsToggle")
            Toggle("Her face on the Watch's Always On display", isOn: $alwaysOn)
                .accessibilityIdentifier("surfaceAlwaysOnToggle")
            ForEach(lines, id: \.self) { line in
                Text(line).foregroundStyle(.amikaText)
            }
        } header: {
            Text("Where she shows up").foregroundStyle(.amikaText)
        }
        .onChange(of: showPreviews) { Task { await PhoneSurfaces.refresh() } }
        .onChange(of: alwaysOn) { Task { await PhoneSurfaces.refresh() } }
        .task {
            lines = EverywhereSetup.lines(appGroupShared: EverywhereSetup.appGroupShared(PhoneDeviceDay.appGroup()),
                                          communicationEntitled: PhoneMessageFace.entitled)
        }
    }
}
