// everywhere steps 2 and 4: how her Lock Screen, StandBy and Watch-face surfaces draw one SurfaceEntry (AmikaCore,
// tested there). Compiled by the widget extensions, the Watch face's, and both apps (the -AmikaSurfaceShowcase launch,
// which the UI tests screenshot, since XCUITest can't reach the Lock Screen). Her face: AmikaStill, so
// the one look source (HerLookSource): her imported art when this bundle can read it, else the glow. In care the calm
// picture (SurfaceEntry.care). Never her words; their words only with previews on.
import SwiftUI
import WidgetKit
import AmikaCore

enum SurfaceFamily: String, CaseIterable {
    case circular, rectangular, inline, standBy, corner
}

/// One surface. `done` and `talk` are the buttons the caller can offer (the widget passes App Intent buttons; the
/// showcase passes look-alikes; the Watch face none).
struct SurfaceView<Done: View, Talk: View>: View {
    let entry: SurfaceEntry
    let family: SurfaceFamily
    @ViewBuilder var done: (String) -> Done
    @ViewBuilder var talk: () -> Talk

    var body: some View {
        content
            .accessibilityElement(children: .contain)
            .accessibilityLabel(entry.spoken)
    }

    private var face: PetState { entry.face.pet }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .circular:
            // Her face and mood, nothing else: never a line, so nothing of theirs on a locked screen.
            ZStack {
                AccessoryCircleBackground()
                AmikaStill(state: face, size: 44, care: entry.care)
            }
        case .corner:
            AmikaStill(state: face, size: 28, care: entry.care)
        case .rectangular:
            HStack(spacing: 6) {
                AmikaStill(state: face, size: 40, care: entry.care)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Amika").font(.headline).lineLimit(1)
                    Text(entry.line ?? (entry.standIn ? SurfaceTimeline.standInLine : entry.face.restLine))
                        .font(.caption).lineLimit(2).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                if let id = entry.doneId { done(id) }
            }
        case .inline:
            Text(entry.short.map { "Amika · \($0)" } ?? "Amika")
        case .standBy:
            VStack(spacing: 6) {
                AmikaStill(state: face, size: 96, care: entry.care)
                    .scaleEffect(entry.face == .quiet ? (entry.breathIn ? 1.0 : 0.95) : 1.0)
                    .opacity(entry.face == .quiet ? 0.7 : 1.0)  // dimmed at night
                    .animation(.easeInOut(duration: 4), value: entry.breathIn)
                if entry.face != .quiet, let line = entry.line {
                    Text(line).font(.caption).lineLimit(1).minimumScaleFactor(0.7)
                }
                HStack(spacing: 8) {
                    talk()
                    if let id = entry.doneId { done(id) }
                }
            }
        }
    }
}

extension SurfaceFace {
    /// The rectangular line when nothing of theirs is next.
    var restLine: String {
        switch self {
        case .morning: "Good morning"
        case .nextUp: "Something's next"
        case .resting: "Here when you need me"
        case .quiet: "Sleeping"
        }
    }
}

/// The circular family's plate (WidgetKit's own; the Mac app doesn't compile this file).
private struct AccessoryCircleBackground: View {
    var body: some View {
        AccessoryWidgetBackground()
    }
}
