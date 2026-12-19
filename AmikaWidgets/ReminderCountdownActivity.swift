// A firm reminder's countdown on the Lock Screen and the Dynamic Island (research idea #3), with Done and Snooze as
// interactive App Intents (Shared/ReminderCountdown.swift). What it shows is what they asked to be reminded of, as
// her reminder notification does.
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit
import AmikaCore

struct ReminderCountdownLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ReminderCountdownAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                    Spacer(minLength: 0)
                    countdown(context.state)
                }
                Text(context.attributes.text).font(.system(.body, design: .rounded)).foregroundStyle(.white).lineLimit(2)
                if !context.state.done { buttons(context.attributes.bookingId) }
            }
            .padding(14)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(AmikaColor.pink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                }
                DynamicIslandExpandedRegion(.trailing) { countdown(context.state) }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.attributes.text).font(.system(.body, design: .rounded)).lineLimit(2)
                        if !context.state.done { buttons(context.attributes.bookingId) }
                    }
                }
            } compactLeading: {
                Image(systemName: "bell.fill").foregroundStyle(AmikaColor.pink)
            } compactTrailing: {
                countdown(context.state).frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "bell.fill").foregroundStyle(AmikaColor.pink)
            }
            .keylineTint(AmikaColor.pink)
        }
    }

    @ViewBuilder func countdown(_ state: ReminderCountdownAttributes.ContentState) -> some View {
        if state.done {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(AmikaColor.pink).accessibilityLabel("Done")
        } else {
            Text(timerInterval: Date.now...max(Date.now, state.fireAt), countsDown: true)
                .monospacedDigit().font(.headline).foregroundStyle(AmikaColor.pink).multilineTextAlignment(.trailing)
        }
    }

    func buttons(_ bookingId: String) -> some View {
        HStack(spacing: 10) {
            Button(intent: ReminderDoneIntent(bookingId: bookingId)) { Label("Done", systemImage: "checkmark") }
                .tint(AmikaColor.pink)
            Button(intent: ReminderSnoozeIntent(bookingId: bookingId)) { Label("Snooze 10 min", systemImage: "zzz") }
        }
        .font(.subheadline)
        .buttonStyle(.bordered)
    }
}
