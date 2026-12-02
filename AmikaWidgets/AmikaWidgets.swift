// iPhone widgets (steal list #19): Home Screen (small, medium; small also shows in StandBy), Lock Screen
// (circular, rectangular, inline), and the Live Activity during Talk and running jobs (AmikaLiveActivity.swift).
// Counts and first names only, never message text (spec 17.7).
import SwiftUI
import WidgetKit
import AmikaCore

struct PhonePetEntry: TimelineEntry {
    let date: Date
    let hourLabel: String
    let snapshot: PetSnapshot
    let hasData: Bool
}

struct PhonePetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PhonePetEntry {
        PhonePetEntry(date: .now, hourLabel: "2pm", snapshot: .placeholder, hasData: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (PhonePetEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : (Self.entries(now: .now).first ?? placeholder(in: context)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PhonePetEntry>) -> Void) {
        let now = Date.now
        completion(Timeline(entries: Self.entries(now: now), policy: .after(PetTimeline.nextTopOfHour(after: now, calendar: .current))))
    }

    static func entries(now: Date) -> [PhonePetEntry] {
        let stored = PetStore.read()
        let snapshot = stored?.snapshot ?? PetSnapshot(state: .idle, needsReply: 0, waiting: 0, approvals: 0, names: [], updatedAt: now)
        return PetTimeline.entries(from: snapshot, now: now, quietHours: stored?.quietHours ?? QuietHours(), calendar: .current,
                                   clock: HourClock.preferred())
            .map { PhonePetEntry(date: $0.date, hourLabel: $0.hourLabel, snapshot: $0.snapshot, hasData: stored != nil) }
    }
}

struct PhonePetWidgetView: View {
    let entry: PhonePetEntry
    @Environment(\.widgetFamily) private var family

    private var needsLine: String {
        let snap = entry.snapshot
        guard entry.hasData else { return "Open Amika" }
        if snap.needsReply > 0 { return "\(snap.needsReply) need\(snap.needsReply == 1 ? "s" : "") you" }
        return snap.approvals > 0 ? "\(snap.approvals) to approve" : "All caught up"
    }

    var body: some View {
        content
            .containerBackground(for: .widget) {
                if family == .systemSmall || family == .systemMedium { Color.black } else { Color.clear }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.hasData ? entry.snapshot.spokenSummary : "Amika")
    }

    @ViewBuilder
    private var content: some View {
        let snap = entry.snapshot
        switch family {
        case .systemSmall:
            VStack(spacing: 4) {
                AmikaFace(state: snap.state, size: 86, animated: false)
                Text(needsLine).font(.system(.headline, design: .rounded)).foregroundStyle(.white)
                Text(snap.state.shortLine).font(.caption2).foregroundStyle(Color(amikaHex: "#8E8E93"))
            }
        case .systemMedium:
            HStack(spacing: 12) {
                AmikaFace(state: snap.state, size: 110, animated: false)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(entry.hourLabel) · Amika").font(.system(.subheadline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                    Text(needsLine).font(.system(.title3, design: .rounded).bold()).foregroundStyle(.white)
                    if entry.hasData && !snap.names.isEmpty {
                        Text(snap.names.joined(separator: ", ")).font(.footnote).foregroundStyle(Color(amikaHex: "#8E8E93")).lineLimit(1)
                    }
                    Text(snap.state.shortLine).font(.caption).foregroundStyle(Color(amikaHex: "#8E8E93"))
                }
                Spacer(minLength: 0)
            }
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                AmikaFace(state: snap.state, size: 44, animated: false).offset(y: entry.hasData && snap.needsReply > 0 ? -5 : 0)
                if entry.hasData && snap.needsReply > 0 {
                    Text(snap.circularText).font(.system(size: 13, weight: .heavy, design: .rounded)).offset(y: 18).widgetAccentable()
                }
            }
        case .accessoryRectangular:
            HStack(spacing: 6) {
                AmikaFace(state: snap.state, size: 44, animated: false)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Amika").font(.headline).widgetAccentable()
                    Text(needsLine).font(.body)
                    if entry.hasData && !snap.names.isEmpty {
                        Text(snap.names.prefix(2).joined(separator: ", ")).font(.caption).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
        default:
            Text(entry.hasData ? snap.inlineText : "Amika")
        }
    }
}

struct AmikaPetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PetStore.widgetKind, provider: PhonePetProvider()) { entry in
            PhonePetWidgetView(entry: entry)
        }
        .configurationDisplayName("Amika")
        .description("Amika and who needs a reply.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct AmikaWidgetsBundle: WidgetBundle {
    var body: some Widget {
        AmikaPetWidget()
        AmikaPetLiveActivity()
    }
}
