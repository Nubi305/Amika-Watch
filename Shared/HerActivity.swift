// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
// everywhere step 3: her one Live Activity and Dynamic Island while she does something for them. The attributes
// (the app starts, updates and ends it: PhoneHerActivity; when and what is AmikaCore HerActivityPlan, tested there)
// and the views the AmikaWidgets extension draws (HerLiveActivity) and the surface showcase screenshots. Her face from
// the one look source (AmikaStill on `.liveActivity`), the calm one in care. A short status only: never words of theirs.
// Local updates only (D-005).
#if os(iOS)
import ActivityKit
import AmikaCore
import SwiftUI

struct HerActivityAttributes: ActivityAttributes {
    typealias ContentState = HerActivityContent
    var startedAt: Date
}

/// Where a Live Activity of hers shows: the Lock Screen and StandBy banner, the Dynamic Island's compact pair,
/// its minimal (when another app's activity shares the island) and its expanded view.
enum HerActivityPlace: String, CaseIterable {
    case lockScreen, compactLeading, compactTrailing, minimal, expanded
}

struct HerActivityView: View {
    let content: HerActivityContent
    let place: HerActivityPlace
    /// The showcase's fixed clock (R-024): a timer shows its time left at that moment, not counting down.
    var fixedNow: Date? = nil

    var body: some View {
        switch place {
        case .lockScreen:
            HStack(spacing: 12) {
                still(56)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                    state
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        case .compactLeading:
            still(24)
        case .compactTrailing:
            trailing.font(.caption2.monospacedDigit()).foregroundStyle(AmikaColor.pink).lineLimit(1).frame(maxWidth: 64)
        case .minimal:
            still(22)
        case .expanded:
            HStack(spacing: 12) {
                still(52)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                    state
                    if let progress = content.progress { ProgressView(value: progress).tint(AmikaColor.pink) }
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
        }
    }

    /// The line, and a timer's time left counting down on its own (the system draws it: no updates needed).
    @ViewBuilder
    private var state: some View {
        if content.kind == .timer, let end = content.endsAt {
            HStack(spacing: 6) {
                Text(content.line)
                timeLeft(end).monospacedDigit()
            }
            .font(.system(.body, design: .rounded))
        } else {
            Text(content.line).font(.system(.body, design: .rounded)).lineLimit(2).minimumScaleFactor(0.8)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch content.kind {
        case .timer:
            if let end = content.endsAt {
                timeLeft(end)
            } else {
                Image(systemName: "timer")
            }
        case .mindDownload: Text("\(Int(((content.progress ?? 0) * 100).rounded(.down)))%")
        case .placeArmed: Image(systemName: "location.fill").accessibilityLabel("Watching for a place")
        case .thinking: Image(systemName: "ellipsis").accessibilityLabel("Thinking")
        case .working, .needsYou: Text(content.line.split(separator: " ").first.map(String.init) ?? "")
        }
    }

    @ViewBuilder
    private func timeLeft(_ end: Date) -> some View {
        if let fixedNow {
            Text(Duration.seconds(max(0, end.timeIntervalSince(fixedNow))).formatted(.time(pattern: .minuteSecond)))
        } else {
            Text(timerInterval: Date()...max(Date(), end), countsDown: true)
        }
    }

    /// Her face: her imported art or the glow (HerLookSource), calm while care holds (HerActivityContent.care).
    private func still(_ size: CGFloat) -> some View {
        AmikaStill(state: content.face, size: size, surface: .liveActivity, care: content.care ?? false)
    }

    private var spoken: String { "\(content.face.spokenLabel). \(content.line)" }
}
#endif
