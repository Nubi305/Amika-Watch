// The next-event complication and Smart Stack line (docs/CONTEXT.md, D-36): "Next: 3pm Lunch with Sarah".
// Built from the events the iPhone sent (DayStore) with AmikaCore's ComplicationTimeline.nextEvent, which changes the
// line at each event's start and end and at each top of the hour. Empty until Calendar is on in the iPhone's Settings.
import SwiftUI
import WidgetKit
import AmikaCore

struct NextEventWidgetEntry: TimelineEntry {
    let next: NextEventEntry
    var date: Date { next.date }
}

struct NextEventProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextEventWidgetEntry {
        NextEventWidgetEntry(next: ComplicationTimeline.nextEventPlaceholder(now: .now))
    }

    func getSnapshot(in context: Context, completion: @escaping (NextEventWidgetEntry) -> Void) {
        let events = DayStore.read()
        guard !context.isPreview, !events.isEmpty else { return completion(placeholder(in: context)) }
        completion(NextEventWidgetEntry(next: ComplicationTimeline.nextEventEntry(at: .now, events: events, calendar: .current,
                                                                                   clock: .preferred())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextEventWidgetEntry>) -> Void) {
        let built = ComplicationTimeline.nextEvent(now: .now, events: DayStore.read(), calendar: .current, clock: .preferred())
        completion(Timeline(entries: built.entries.map(NextEventWidgetEntry.init(next:)), policy: .after(built.reloadAfter)))
    }
}

struct NextEventComplicationView: View {
    let entry: NextEventWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .containerBackground(.clear, for: .widget)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.next.spoken)
            .widgetURL(AmikaLinks.watchNextEvent.url)  // ways in (AmikaCore AmikaLink)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("Amika · Your day").font(.system(.headline, design: .rounded)).lineLimit(1).widgetAccentable()
                Text(entry.next.line ?? ComplicationTimeline.noEvents)
                    .font(.system(.body, design: .rounded)).lineLimit(2).minimumScaleFactor(0.8)
                    .privacySensitive()  // event titles name people: hidden on a locked Watch (spec 20.1 T4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            Text(entry.next.line ?? ComplicationTimeline.noEvents)
                .privacySensitive()  // spec 20.1 T4
        }
    }
}

struct AmikaNextEventComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: DayStore.complicationKind, provider: NextEventProvider()) { entry in
            NextEventComplicationView(entry: entry)
        }
        .configurationDisplayName("Amika · Next event")
        .description("Your next calendar event, from your iPhone.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}
