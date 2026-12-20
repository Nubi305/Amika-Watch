// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
// everywhere step 4: her face on the Watch face and in the Smart Stack (circular: her face and mood; corner: her face
// and the short next thing; rectangular: her face and what's next; inline). The same timeline as the iPhone's Lock
// Screen (AmikaCore SurfaceTimeline, tested there), from the snapshot the iPhone sends (surface_push, kept by the
// Watch app in the App Group: SurfaceStore). Smart Stack: each entry carries its relevance (a thing within 30 minutes,
// a reminder or habit check-in due: 1; a reply waiting: 0.8), as TimelineEntryRelevance. Without the App Group: the
// stand-in (D-606). NOT MEASURED on a real Watch: where the Smart Stack places her, how often watchOS reloads.
import SwiftUI
import WidgetKit
import AmikaCore

struct SurfaceComplicationEntry: TimelineEntry {
    let surface: SurfaceEntry
    var date: Date { surface.date }
    /// The Smart Stack's ordering: watchOS raises the widget whose current entry scores highest.
    var relevance: TimelineEntryRelevance? { TimelineEntryRelevance(score: Float(surface.relevance)) }
}

struct SurfaceComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> SurfaceComplicationEntry {
        SurfaceComplicationEntry(surface: SurfaceTimeline.entry(at: .now, snapshot: nil, quiet: QuietHours(), calendar: .current,
                                                                clock: .preferred()))
    }

    func getSnapshot(in context: Context, completion: @escaping (SurfaceComplicationEntry) -> Void) {
        let quiet = PetStore.read()?.quietHours ?? QuietHours()
        completion(SurfaceComplicationEntry(surface: SurfaceTimeline.entry(at: .now, snapshot: context.isPreview ? nil : SurfaceStore.read(),
                                                                           quiet: quiet, calendar: .current, clock: .preferred())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SurfaceComplicationEntry>) -> Void) {
        let quiet = PetStore.read()?.quietHours ?? QuietHours()
        let built = SurfaceTimeline.build(now: .now, snapshot: SurfaceStore.read(), quiet: quiet, calendar: .current,
                                          clock: .preferred())
        completion(Timeline(entries: built.entries.map(SurfaceComplicationEntry.init(surface:)), policy: .after(built.reloadAfter)))
    }
}

struct SurfaceComplicationView: View {
    let entry: SurfaceComplicationEntry
    @Environment(\.widgetFamily) private var widgetFamily

    private var family: SurfaceFamily {
        switch widgetFamily {
        case .accessoryCircular: .circular
        case .accessoryCorner: .corner
        case .accessoryRectangular: .rectangular
        default: .inline
        }
    }

    var body: some View {
        // No buttons on a Watch face: a tap opens her.
        let view = SurfaceView(entry: entry.surface, family: family) { _ in EmptyView() } talk: { EmptyView() }
            .containerBackground(.clear, for: .widget)
            .widgetURL(AmikaLinks.watchComplication.url)
        if family == .corner {
            view.widgetLabel { Text(entry.surface.short ?? "Amika") }
        } else {
            view
        }
    }
}

struct AmikaSurfaceComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SurfaceStore.complicationKind, provider: SurfaceComplicationProvider()) { entry in
            SurfaceComplicationView(entry: entry)
        }
        .configurationDisplayName("Amika · Her day")
        .description("Her face, and what's next in your day.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryRectangular, .accessoryInline])
    }
}
