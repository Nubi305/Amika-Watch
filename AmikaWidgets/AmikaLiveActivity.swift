// The Live Activity (steal list #7, #19): Lock Screen / StandBy banner and the Dynamic Island (compact, minimal,
// expanded). Started by the iPhone during Talk and while helper jobs run (AmikaCore PetActivityPlan).
import ActivityKit
import SwiftUI
import WidgetKit
import AmikaCore

struct AmikaPetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AmikaPetAttributes.self) { context in
            // Lock Screen and StandBy.
            HStack(spacing: 12) {
                AmikaStill(state: context.state.state, size: 56, surface: .liveActivity, care: context.state.care ?? false)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                    Text(context.state.line).font(.system(.body, design: .rounded)).foregroundStyle(.white)
                }
                Spacer(minLength: 0)
                if context.state.needsYou > 0 {
                    Label("\(context.state.needsYou)", systemImage: "exclamationmark.circle.fill")
                        .foregroundStyle(Color(amikaHex: "#FF453A")).font(.headline)
                }
            }
            .padding(14)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(AmikaColor.pink)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(context.state.state.spokenLabel). \(context.state.line)")
            .widgetURL(AmikaLinks.liveActivity(jobsRunning: context.state.jobsRunning).url)  // ways in (AmikaCore AmikaLink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    AmikaStill(state: context.state.state, size: 52, surface: .liveActivity, care: context.state.care ?? false)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.state.jobsRunning > 0 {
                        Label("\(context.state.jobsRunning)", systemImage: "gearshape.fill").foregroundStyle(AmikaColor.gear)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.line).font(.system(.body, design: .rounded))
                }
            } compactLeading: {
                AmikaStill(state: context.state.state, size: 24, surface: .liveActivity, care: context.state.care ?? false)
            } compactTrailing: {
                Text(context.state.needsYou > 0 ? "\(context.state.needsYou)" : context.state.state.shortLine)
                    .font(.caption2).foregroundStyle(AmikaColor.pink).lineLimit(1).frame(maxWidth: 64)
            } minimal: {
                AmikaStill(state: context.state.state, size: 22, surface: .liveActivity, care: context.state.care ?? false)
            }
            .widgetURL(AmikaLinks.liveActivity(jobsRunning: context.state.jobsRunning).url)
            .keylineTint(AmikaColor.pink)
        }
    }
}
