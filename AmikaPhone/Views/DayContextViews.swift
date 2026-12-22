// Settings > Your day (docs/CONTEXT.md): Calendar, Weather, Home. Each off until the user turns it on, each with one line
// saying what leaves the iPhone, and a status line once it is on.
import SwiftUI
import AmikaCore

struct DayContextSettingsSection: View {
    @Bindable var model: PhoneModel
    private let relay = DayContextRelay.shared

    var body: some View {
        Section {
            Toggle("Calendar", isOn: $model.settings.calendarContext)
                .accessibilityIdentifier("calendarContextToggle")
            DayContextNote(text: DayContextCopy.calendar, status: model.settings.calendarContext ? relay.calendarLine : nil)
            Toggle("Weather", isOn: $model.settings.weatherContext)
                .accessibilityIdentifier("weatherContextToggle")
            DayContextNote(text: DayContextCopy.weather, status: model.settings.weatherContext ? relay.weatherLine : nil)
            Toggle("Home", isOn: $model.settings.homeContext)
                .accessibilityIdentifier("homeContextToggle")
            DayContextNote(text: DayContextCopy.home, status: model.settings.homeContext ? relay.homeLine : nil)
        } header: {
            Text("Your day").foregroundStyle(.amikaText)
        } footer: {
            Text("Amika uses these when you talk to her. \(DayContextCopy.homeOff) \(DayContextCopy.attribution).").foregroundStyle(.amikaText)
        }
        .onChange(of: [model.settings.calendarContext, model.settings.weatherContext, model.settings.homeContext]) {
            Task { await relay.refresh() }
        }
    }
}

/// What a switch sends, and (when on) how it is going.
private struct DayContextNote: View {
    let text: String
    let status: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text).font(.footnote).fixedSize(horizontal: false, vertical: true)
            if let status {
                Text(status).font(.footnote.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
