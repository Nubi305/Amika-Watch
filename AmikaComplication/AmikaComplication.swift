// The watchOS complication + Smart Stack card (spec 4.3, 17.7; steal list #7): Amika's face in every family.
// Counts and first names only, never message text: timeline entries are stored on disk (spec 17.7).
import SwiftUI
import WidgetKit
import AmikaCore

struct PetEntry: TimelineEntry {
    let date: Date
    let hourLabel: String
    let snapshot: PetSnapshot
    /// False before the Watch app has written anything: show Amika, not made-up counts.
    let hasData: Bool
}

struct PetComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> PetEntry {
        PetEntry(date: .now, hourLabel: "2pm", snapshot: .placeholder, hasData: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (PetEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : (Self.entries(now: .now).first ?? placeholder(in: context)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PetEntry>) -> Void) {
        let now = Date.now
        // Spec 17.7: 24 entries, refresh `.after(next hour)`.
        completion(Timeline(entries: Self.entries(now: now), policy: .after(PetTimeline.nextTopOfHour(after: now, calendar: .current))))
    }

    static func entries(now: Date) -> [PetEntry] {
        let stored = PetStore.read()
        let snapshot = stored?.snapshot ?? PetSnapshot(state: .idle, needsReply: 0, waiting: 0, approvals: 0, names: [], updatedAt: now)
        return PetTimeline.entries(from: snapshot, now: now, quietHours: stored?.quietHours ?? QuietHours(), calendar: .current,
                                   clock: HourClock.preferred())
            .map { PetEntry(date: $0.date, hourLabel: $0.hourLabel, snapshot: $0.snapshot, hasData: stored != nil) }
    }
}

struct PetComplicationView: View {
    let entry: PetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .containerBackground(.clear, for: .widget)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.hasData ? entry.snapshot.spokenSummary : "Amika")
    }

    @ViewBuilder
    private var content: some View {
        let snap = entry.snapshot
        switch family {
        case .accessoryCircular:
            // Spec 4.3: mini Amika + the count.
            ZStack {
                AccessoryWidgetBackground()
                AmikaFace(state: snap.state, size: 40, animated: false).offset(y: entry.hasData && snap.needsReply > 0 ? -4 : 0)
                if entry.hasData && snap.needsReply > 0 {
                    Text(snap.circularText)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 4)
                        .background(Capsule().fill(Color(amikaHex: "#FF453A")))
                        .foregroundStyle(.white)
                        .offset(y: 15)
                        .widgetAccentable()
                }
            }
        case .accessoryRectangular:
            // The Smart Stack card: its own layout, not a stretched circle (spec 17.7).
            HStack(spacing: 6) {
                AmikaFace(state: snap.state, size: 46, animated: false)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(entry.hourLabel) · Amika").font(.system(.headline, design: .rounded)).widgetAccentable()
                    if !entry.hasData {
                        Text("Open Amika on your Watch").font(.caption2).foregroundStyle(.secondary)
                    } else if snap.needsReply > 0 {
                        Text("\(snap.needsReply) need\(snap.needsReply == 1 ? "s" : "") you").font(.system(.body, design: .rounded))
                        if !snap.names.isEmpty {
                            Text(snap.names.prefix(2).joined(separator: ", ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    } else {
                        Text(snap.approvals > 0 ? "\(snap.approvals) to approve" : "All caught up")
                            .font(.system(.body, design: .rounded))
                        Text(snap.state.shortLine).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
        case .accessoryCorner:
            // Spec 4.3: the time, and a dot when something needs a reply.
            AmikaFace(state: snap.state, size: 30, animated: false)
                .overlay(alignment: .topTrailing) {
                    if entry.hasData && snap.cornerShowsDot {
                        Circle().fill(Color(amikaHex: "#FF453A")).frame(width: 8, height: 8)
                    }
                }
                .widgetLabel { Text(entry.date, style: .time) }
        default:
            // accessoryInline: one line of text (spec 4.3 "Amika • 2 need reply").
            Text(entry.hasData ? snap.inlineText : "Amika")
        }
    }
}

struct AmikaPetComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PetStore.complicationKind, provider: PetComplicationProvider()) { entry in
            PetComplicationView(entry: entry)
        }
        .configurationDisplayName("Amika")
        .description("Amika and who needs a reply.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryCorner, .accessoryInline])
    }
}

@main
struct AmikaComplicationBundle: WidgetBundle {
    var body: some Widget {
        AmikaPetComplication()
    }
}
