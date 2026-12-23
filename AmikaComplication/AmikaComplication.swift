// The watchOS complication + Smart Stack card (spec 4.3, 17.7; steal list #7): Amika's face in every family.
// Counts and first names only, never message text: timeline entries are stored on disk (spec 17.7).
import SwiftUI
import WidgetKit
import AmikaCore

struct PetEntry: TimelineEntry {
    /// The lead's ComplicationEntry (hour label, counts, stale label) with Amika's state (AmikaCore PetComplication).
    let pet: PetComplicationEntry
    var date: Date { pet.date }
}

struct PetComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> PetEntry {
        PetEntry(pet: PetComplication.placeholder(now: .now, calendar: .current, clock: .preferred()))
    }

    func getSnapshot(in context: Context, completion: @escaping (PetEntry) -> Void) {
        let stored = PetStore.read()
        guard !context.isPreview, stored?.snapshot.digest != nil else { return completion(placeholder(in: context)) }
        completion(Self.timeline(now: .now, stored: stored).entries.first ?? placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PetEntry>) -> Void) {
        // Spec 17.7 via the lead's ComplicationTimeline: now + 24 tops of the hour, `.after(next hour)`.
        let built = Self.timeline(now: .now, stored: PetStore.read())
        completion(Timeline(entries: built.entries, policy: .after(built.reloadAfter)))
    }

    static func timeline(now: Date, stored: (snapshot: PetSnapshot, quietHours: QuietHours)?) -> (entries: [PetEntry], reloadAfter: Date) {
        let built = PetComplication.timeline(stored?.snapshot, now: now, quietHours: stored?.quietHours ?? QuietHours(),
                                             calendar: .current, clock: .preferred())
        return (built.entries.map(PetEntry.init(pet:)), built.reloadAfter)
    }
}

struct PetComplicationView: View {
    let entry: PetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .containerBackground(.clear, for: .widget)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.pet.spokenSummary)
            .widgetURL(AmikaLinks.watchComplication.url)  // ways in: a tap opens the app; a link never starts the microphone (D-447)
    }

    @ViewBuilder
    private var content: some View {
        let snap = entry.pet
        switch family {
        case .accessoryCircular:
            // Spec 4.3: mini Amika + the count.
            ZStack {
                AccessoryWidgetBackground()
                // Replies first (red); with none, the approvals waiting (pink, dark text): ApprovalsSummary.badge.
                let badge = snap.circularBadge
                AmikaStill(state: snap.state, size: 40, care: snap.care).offset(y: badge != nil ? -4 : 0)
                if let badge {
                    // A hand before an approval count: on a tinted face both badges are one colour, and only the
                    // glyph tells "to approve" from "needs a reply" (swiftui-pro round 3, B20).
                    (badge.isApprovals ? Text("\(Image(systemName: "hand.raised.fill"))\(badge.text)") : Text(badge.text))
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 4)
                        .background(Capsule().fill(Color(amikaHex: badge.isApprovals ? "#FF6FAE" : "#FF453A")))
                        .foregroundStyle(badge.isApprovals ? Color.black : Color.white)
                        .offset(y: 15)
                        .widgetAccentable()
                }
            }
        case .accessoryRectangular:
            // The Smart Stack card: its own layout, not a stretched circle (spec 17.7).
            HStack(spacing: 6) {
                AmikaStill(state: snap.state, size: 46, care: snap.care)
                VStack(alignment: .leading, spacing: 1) {
                    // The lead's stale label ("2h ago") once the digest is older than one cycle: never stale as fresh.
                    Text("\(snap.hourLabel) · Amika" + (snap.entry.staleLabel.map { " · \($0)" } ?? ""))
                        .font(.system(.headline, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8).widgetAccentable()
                    if !snap.hasData {
                        Text("Open Amika on your Watch").font(.caption2).foregroundStyle(.secondary)
                    } else if snap.needsReply > 0 {
                        Text("\(snap.needsReply) need\(snap.needsReply == 1 ? "s" : "") you").font(.system(.body, design: .rounded))
                        if !snap.names.isEmpty {
                            Text(snap.names.prefix(2).joined(separator: ", ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                .privacySensitive()  // spec 20.1 T4: no names on a locked Watch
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
            AmikaStill(state: snap.state, size: 30, care: snap.care)
                .overlay(alignment: .topTrailing) {
                    if let approvals = snap.approvalsBadge {
                        // Something to approve: its count (pink, dark text), also before any digest has arrived.
                        Text("\(Image(systemName: "hand.raised.fill"))\(approvals)")  // the glyph, not only pink (B20)
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 3)
                            .background(Capsule().fill(Color(amikaHex: "#FF6FAE")))
                            .foregroundStyle(Color.black)
                    } else if snap.hasData && snap.showsDot {
                        Circle().fill(Color(amikaHex: "#FF453A")).frame(width: 8, height: 8)
                    }
                }
                // The lead's corner text: the entry's hour ("3pm"). Text(entry.date, style: .time) froze entry 0's
                // build time for the whole hour (review 6).
                .widgetLabel { Text(snap.entry.text(.corner)) }
        default:
            // accessoryInline: one line of text (spec 4.3 "Amika • 2 need reply").
            Text(snap.hasData ? snap.inlineText : "Amika")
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
        TalkControl()
        ErrandControl()  // ways-in: one tap from the wrist starts an errand
        AmikaNextEventComplication()  // docs/CONTEXT.md
        AmikaSurfaceComplication()  // everywhere step 4: her face and her day on the Watch face (SurfaceComplication.swift)
    }
}
