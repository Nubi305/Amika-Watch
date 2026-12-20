// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
// everywhere step 3: her Live Activity on the Lock Screen and StandBy, and in the Dynamic Island (small face compact
// and minimal, her state expanded). The views are Shared/HerActivity.swift's, the ones the showcase screenshots.
import ActivityKit
import AmikaCore
import SwiftUI
import WidgetKit

struct HerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: HerActivityAttributes.self) { context in
            HerActivityView(content: context.state, place: .lockScreen)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(AmikaColor.pink)
                .foregroundStyle(.white)
                .widgetURL(AmikaLinks.phoneWidget.url)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    HerActivityView(content: context.state, place: .expanded)
                }
            } compactLeading: {
                HerActivityView(content: context.state, place: .compactLeading)
            } compactTrailing: {
                HerActivityView(content: context.state, place: .compactTrailing)
            } minimal: {
                HerActivityView(content: context.state, place: .minimal)
            }
            .widgetURL(AmikaLinks.phoneWidget.url)
            .keylineTint(AmikaColor.pink)
        }
    }
}
