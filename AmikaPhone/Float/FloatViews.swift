// docs/briefs/float.md step 2: letting her out. The person's switch in Settings > Appearance (R-016), Home's one-time
// offer with one sentence saying what it does, and a DEBUG probe line for the UI test (FloatUITests).
import SwiftUI
import AmikaCore

/// Settings > Appearance: "Let her float over your screen".
struct FloatSettingsSection: View {
    @AppStorage(FloatSwitch.key) private var on = false

    var body: some View {
        Section {
            Toggle(FloatSwitchText.title, isOn: $on)
                .accessibilityIdentifier("floatSwitch")
                .onChange(of: on) { _, _ in AmikaFloat.shared.switchChanged() }
        } footer: {
            Text(FloatSwitchText.footer).foregroundStyle(.amikaText)
        }
    }
}

/// Home's offer, shown once: "Let her out" turns the switch on; "Not now" leaves it off. Either way it is not shown
/// again (Settings keeps the switch). UI tests see it only when they ask (`-AmikaUITestFloatOffer`), so no other
/// test's Home changes.
struct FloatOfferCard: View {
    @AppStorage(FloatSwitch.offeredKey) private var offered = false
    @AppStorage(FloatSwitch.key) private var on = false
    @Environment(\.amikaPalette) private var palette

    private static var shown: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return !arguments.contains("-AmikaUITest") || arguments.contains("-AmikaUITestFloatOffer")
    }

    var body: some View {
        if Self.shown, !offered, !on {
            AmikaCard {
                Text(FloatSwitchText.offer)
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: AmikaSpacing.s) {
                    Button(FloatSwitchText.offerYes) {
                        offered = true
                        FloatSwitch.set(true)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("floatOfferYes")
                    Button(FloatSwitchText.offerNo) { offered = true }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("floatOfferNo")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("floatOffer")
        }
    }
}

/// DEBUG, with `-AmikaFloatProbe` only: whether her window's frames are drawn ("float on frames N floating no").
struct FloatProbeLine: View {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-AmikaFloatProbe")
    #else
    static let enabled = false
    #endif

    var body: some View {
        if Self.enabled {
            TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                let float = AmikaFloat.shared
                Text("float \(FloatSwitch.on ? "on" : "off") frames \(float.framesDrawn) floating \(float.floating ? "yes" : "no")")
                    .font(.caption2)
                    .accessibilityIdentifier("floatProbe")
            }
        }
    }
}

/// DEBUG, with `-AmikaFloatProof <case>` only: her window's own frames, drawn by the window's renderer from made-up
/// facts, large on Home, so a test can keep a picture of each look and each line (FloatFramesUITests). Picture in
/// Picture itself is not offered in CI's simulator (F-float-92703).
struct FloatProofView: View {
    #if !DEBUG
    var body: some View { EmptyView() }
    #else
    static let shown = UserDefaults.standard.string(forKey: "AmikaFloatProof")
    @State private var proof = FloatProof()

    var body: some View {
        if let shown = Self.shown {
            TimelineView(.periodic(from: .now, by: 0.2)) { context in
                let picture = proof.picture(shown, at: context.date)
                VStack {
                    if let picture {
                        Image(picture, scale: CGFloat(FloatWindowSize.scale), label: Text("Her window"))
                            .accessibilityIdentifier("floatProof")
                    }
                    Text("look \(proof.renderer.lastLook ?? "-") | \(proof.renderer.lastStatus ?? "no line")")
                        .font(.caption2)
                        .accessibilityIdentifier("floatProofLine")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemBackground))
            }
        }
    }
    #endif
}

#if DEBUG
@MainActor
final class FloatProof {
    let renderer = FloatRenderer(seed: 1)
    private var ticker = FloatTicker()
    private var last: CGImage?

    /// The window's frame for a made-up case; the last one while nothing changes.
    func picture(_ name: String, at date: Date) -> CGImage? {
        let (state, facts, care) = Self.facts(name, now: date)
        let items = FloatStatus.items(facts, care: care, now: date, calendar: .current) { _ in false }
        let t = date.timeIntervalSinceReferenceDate
        let status = ticker.frame(items, at: t)
        if let image = renderer.image(at: date, state: state, conditions: FloatConditions(care: care, hour: 14),
                                      status: status, reacting: ticker.reacting(at: t)) { last = image }
        return last
    }

    static func facts(_ name: String, now: Date) -> (PetState, FloatFacts, Bool) {
        let messages = [FloatFacts.Message(id: "1", sender: "Alex"), FloatFacts.Message(id: "2", sender: "Sam")]
        return switch name {
        case "listening": (.listening, FloatFacts(doing: .listening), false)
        case "thinking": (.thinking, FloatFacts(doing: .thinking), false)
        case "replying": (.working, FloatFacts(doing: .replying(to: "Alex")), false)
        case "messages": (.idle, FloatFacts(messages: messages), false)
        case "hidden": (.idle, FloatFacts(messages: messages, hidden: true), false)
        case "next": (.idle, FloatFacts(next: [.init(title: "Dentist", at: now.addingTimeInterval(3600),
                                                     leaveAt: now.addingTimeInterval(20 * 60))]), false)
        case "due": (.idle, FloatFacts(due: [.init(id: "r", kind: .reminder, text: "water the plants", at: now)]), false)
        case "reply": (.idle, FloatFacts(lastReply: .init(text: "The blue one suits you.", at: now)), false)
        case "soon": (.idle, FloatFacts(next: [.init(title: "Dentist", at: now.addingTimeInterval(8 * 60))]), false)
        case "battery": (.idle, { var f = FloatFacts(); f.battery = 0.15; return f }(), false)
        case "habit": (.idle, { var f = FloatFacts(); f.habits = ["drink water"]; return f }(), false)
        case "care": (.idle, FloatFacts(messages: messages), true)
        default: (.idle, FloatFacts(), false)
        }
    }
}
#endif
