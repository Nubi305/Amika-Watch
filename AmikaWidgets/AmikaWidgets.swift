// iPhone widgets (steal list #19): Home Screen (small, medium; small also shows in StandBy), Lock Screen
// (circular, rectangular, inline), and the Live Activity during Talk and running jobs (AmikaLiveActivity.swift).
// Counts and first names only, never message text (spec 17.7).
import SwiftUI
import WidgetKit
import AmikaCore

struct PhonePetEntry: TimelineEntry {
    /// The lead's ComplicationEntry (hour label, counts, stale label) with Amika's state (AmikaCore PetComplication).
    let pet: PetComplicationEntry
    var date: Date { pet.date }
}

struct PhonePetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PhonePetEntry {
        PhonePetEntry(pet: PetComplication.placeholder(now: .now, calendar: .current, clock: .preferred()))
    }

    func getSnapshot(in context: Context, completion: @escaping (PhonePetEntry) -> Void) {
        let stored = PetStore.read()
        guard !context.isPreview, stored?.snapshot.digest != nil else { return completion(placeholder(in: context)) }
        completion(Self.timeline(now: .now, stored: stored).entries.first ?? placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PhonePetEntry>) -> Void) {
        // Spec 17.7 via the lead's ComplicationTimeline: now + 24 tops of the hour, `.after(next hour)`.
        let built = Self.timeline(now: .now, stored: PetStore.read())
        completion(Timeline(entries: built.entries, policy: .after(built.reloadAfter)))
    }

    static func timeline(now: Date, stored: (snapshot: PetSnapshot, quietHours: QuietHours)?) -> (entries: [PhonePetEntry], reloadAfter: Date) {
        let built = PetComplication.timeline(stored?.snapshot, now: now, quietHours: stored?.quietHours ?? QuietHours(),
                                             calendar: .current, clock: .preferred())
        return (built.entries.map(PhonePetEntry.init(pet:)), built.reloadAfter)
    }
}

struct PhonePetWidgetView: View {
    let entry: PhonePetEntry
    @Environment(\.widgetFamily) private var family

    private var needsLine: String {
        let snap = entry.pet
        guard snap.hasData else { return "Open Amika" }
        if snap.needsReply > 0 { return "\(snap.needsReply) need\(snap.needsReply == 1 ? "s" : "") you" }
        return snap.approvals > 0 ? "\(snap.approvals) to approve" : "All caught up"
    }

    var body: some View {
        content
            .containerBackground(for: .widget) {
                if family == .systemSmall || family == .systemMedium { Color.black } else { Color.clear }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.pet.spokenSummary)
            .widgetURL(AmikaLinks.phoneWidget.url)  // ways in: a tap opens her (AmikaCore AmikaLink)
    }

    @ViewBuilder
    private var content: some View {
        let snap = entry.pet
        switch family {
        case .systemSmall:
            VStack(spacing: 4) {
                AmikaStill(state: snap.state, size: 86, care: snap.care)
                Text(needsLine).font(.system(.headline, design: .rounded)).foregroundStyle(.white)
                Text(snap.state.shortLine).font(.caption2).foregroundStyle(Color(amikaHex: "#8E8E93"))
            }
        case .systemMedium:
            HStack(spacing: 12) {
                AmikaStill(state: snap.state, size: 110, care: snap.care)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(snap.hourLabel) · Amika").font(.system(.subheadline, design: .rounded)).foregroundStyle(AmikaColor.pink)
                    Text(needsLine).font(.system(.title3, design: .rounded).bold()).foregroundStyle(.white)
                    if snap.hasData && !snap.names.isEmpty {
                        Text(snap.names.joined(separator: ", ")).font(.footnote).foregroundStyle(Color(amikaHex: "#8E8E93")).lineLimit(1)
                            .privacySensitive()  // spec 20.1 T4: no names on a locked iPhone
                    }
                    Text(snap.state.shortLine).font(.caption).foregroundStyle(Color(amikaHex: "#8E8E93"))
                }
                Spacer(minLength: 0)
            }
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                AmikaStill(state: snap.state, size: 44, care: snap.care).offset(y: snap.hasData && snap.needsReply > 0 ? -5 : 0)
                if snap.hasData && snap.needsReply > 0 {
                    Text(snap.circularText).font(.system(size: 13, weight: .heavy, design: .rounded)).offset(y: 18).widgetAccentable()
                }
            }
        case .accessoryRectangular:
            HStack(spacing: 6) {
                AmikaStill(state: snap.state, size: 44, care: snap.care)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Amika").font(.headline).widgetAccentable()
                    Text(needsLine).font(.body)
                    if snap.hasData && !snap.names.isEmpty {
                        Text(snap.names.prefix(2).joined(separator: ", ")).font(.caption).lineLimit(1)
                            .privacySensitive()  // spec 20.1 T4: no names on a locked iPhone
                    }
                }
                Spacer(minLength: 0)
            }
        default:
            Text(snap.hasData ? snap.inlineText : "Amika")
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
        AmikaSurfaceWidget()  // everywhere step 2: Lock Screen and StandBy (SurfaceWidget.swift)
        AmikaPetLiveActivity()  // an older build's activity still draws until it ends (PhoneHerActivity.start)
        HerLiveActivity()  // everywhere step 3: the one activity while she does something (HerLiveActivity.swift)
        ReminderCountdownLiveActivity()
        LockVisitLiveActivity()  // her-morning: she comes at the time they chose
        TalkControlPhone()  // ways in: Control Center, the Lock Screen and the Action Button
        HerPauseControl()  // her-messages step 4: one tap pauses her answering and sending texts
    }
}
