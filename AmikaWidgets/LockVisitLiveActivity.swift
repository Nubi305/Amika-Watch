// her-morning step 4: she is on the Lock Screen and in the Dynamic Island at the time they chose, with their day
// (Shared/LockVisitActivity.swift). Tapping it opens Amika. Not measured on a device.
import ActivityKit
import SwiftUI
import WidgetKit
import AmikaCore

struct LockVisitLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LockVisitAttributes.self) { context in
            HStack(spacing: 12) {
                AmikaStill(state: PetState.happy, size: 64).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                    Text(context.state.text).font(.system(.body, design: .rounded)).foregroundStyle(.white).lineLimit(4)
                        .privacySensitive()
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(AmikaColor.pink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.text).font(.system(.body, design: .rounded)).lineLimit(3).privacySensitive()
                }
            } compactLeading: {
                Image(systemName: "sun.max.fill").foregroundStyle(AmikaColor.pink)
            } compactTrailing: {
                Text("Amika").font(.caption).foregroundStyle(AmikaColor.pink)
            } minimal: {
                Image(systemName: "sun.max.fill").foregroundStyle(AmikaColor.pink)
            }
            .keylineTint(AmikaColor.pink)
        }
    }
}
