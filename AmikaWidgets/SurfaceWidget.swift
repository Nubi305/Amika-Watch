// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// everywhere step 2: her Lock Screen widgets (circular: her face and mood; rectangular: her face and what's next;
// inline) and StandBy (systemSmall: her face larger, dimmed and breathing at night). The timeline follows her day
// (AmikaCore SurfaceTimeline: morning greeting face, next-event face, quiet at night; tested there). Buttons: Done on
// a reminder that is due (queued for the app through the App Group, SurfaceStore.markDone) and Talk (PhoneTalkIntent,
// which opens the app on a listening turn). Without the App Group: the stand-in and no Done. NOT MEASURED on a real
// iPhone: StandBy's night tint and how often iOS lets the breath entries through.
import AppIntents
import SwiftUI
import WidgetKit
import AmikaCore

struct SurfaceWidgetEntry: TimelineEntry {
    let surface: SurfaceEntry
    var date: Date { surface.date }
}

struct SurfaceProvider: TimelineProvider {
    func placeholder(in context: Context) -> SurfaceWidgetEntry {
        SurfaceWidgetEntry(surface: SurfaceTimeline.entry(at: .now, snapshot: nil, quiet: QuietHours(), calendar: .current,
                                                          clock: .preferred()))
    }

    func getSnapshot(in context: Context, completion: @escaping (SurfaceWidgetEntry) -> Void) {
        let quiet = PetStore.read()?.quietHours ?? QuietHours()
        completion(SurfaceWidgetEntry(surface: SurfaceTimeline.entry(at: .now, snapshot: context.isPreview ? nil : SurfaceStore.read(),
                                                                     quiet: quiet, calendar: .current, clock: .preferred())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SurfaceWidgetEntry>) -> Void) {
        let quiet = PetStore.read()?.quietHours ?? QuietHours()
        let built = SurfaceTimeline.build(now: .now, snapshot: SurfaceStore.read(), quiet: quiet, calendar: .current,
                                          clock: .preferred(), breathing: context.family == .systemSmall)
        completion(Timeline(entries: built.entries.map(SurfaceWidgetEntry.init(surface:)), policy: .after(built.reloadAfter)))
    }
}

/// Done on her widget: the reminder goes from the widget now, and the app finishes it as the notification's Done does
/// when it next runs (PhoneSurfaces.takeDone). Runs in this extension's process.
struct SurfaceDoneIntent: AppIntent {
    static var title: LocalizedStringResource { "Done" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Thing") var id: String

    init() {}
    init(id: String) { self.id = id }

    func perform() async throws -> some IntentResult {
        SurfaceStore.markDone(id)
        return .result()
    }
}

struct SurfaceWidgetView: View {
    let entry: SurfaceWidgetEntry
    @Environment(\.widgetFamily) private var widgetFamily

    private var family: SurfaceFamily {
        switch widgetFamily {
        case .accessoryCircular: .circular
        case .accessoryRectangular: .rectangular
        case .accessoryInline: .inline
        default: .standBy
        }
    }

    var body: some View {
        SurfaceView(entry: entry.surface, family: family) { id in
            if SurfaceStore.shared {
                Button(intent: SurfaceDoneIntent(id: id)) { Image(systemName: "checkmark.circle.fill") }
                    .accessibilityLabel("Done")
            }
        } talk: {
            Button(intent: PhoneTalkIntent()) { Image(systemName: "mic.fill") }
                .accessibilityLabel("Talk to Amika")
        }
        .containerBackground(for: .widget) { family == .standBy ? Color.black : Color.clear }
        .widgetURL(AmikaLinks.phoneWidget.url)
    }
}

struct AmikaSurfaceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SurfaceStore.widgetKind, provider: SurfaceProvider()) { entry in
            SurfaceWidgetView(entry: entry)
        }
        .configurationDisplayName("Amika · Her day")
        .description("Her face, her mood and what's next. Your words show only with Show previews on.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .systemSmall])
    }
}
