// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import AmikaCore
import SwiftUI
import UserNotifications
import WatchKit

/// everywhere step 4: her on the Watch, from the snapshot the iPhone sends (surface_push; AmikaCore SurfacePush,
/// WristGreeting, SurfaceAlwaysOn, WatchQuickReply, tested there). The newest push is kept in the App Group for her
/// Watch-face complication (SurfaceStore) and in the app's own defaults for its screens: without the App Group the
/// face shows her glow, and the app still greets with what's next (D-606).
@MainActor
enum WatchSurfaces {
    /// The app's own copy (the complication reads the App Group's).
    private static let appKey = "amika.surfaces.watch"

    static func receive(_ push: SurfacePush) {
        let defaults = UserDefaults.standard
        let wipedAt = defaults.object(forKey: DeleteAll.handledAtKey) as? TimeInterval
        guard push.isAccepted(storedAt: defaults.double(forKey: SurfaceAlwaysOn.pushedAtKey), wipedAt: wipedAt) else { return }
        defaults.set(push.timestamp, forKey: SurfaceAlwaysOn.pushedAtKey)
        defaults.set(push.alwaysOn, forKey: SurfaceAlwaysOn.key)
        if let snapshot = push.snapshot {
            defaults.set(snapshot.encoded(), forKey: appKey)
            SurfaceStore.write(snapshot)
        } else {
            defaults.removeObject(forKey: appKey)
            SurfaceStore.clear()
        }
    }

    static var snapshot: SurfaceSnapshot? { SurfaceSnapshot.decode(UserDefaults.standard.data(forKey: appKey)) }

    static var alwaysOn: Bool {
        UserDefaults.standard.object(forKey: SurfaceAlwaysOn.key) as? Bool ?? SurfaceAlwaysOn.defaultOn
    }

    /// Delete All on the Watch (its defaults sweep takes the keys; the face redraws with nothing of theirs).
    static func wipe() { SurfaceStore.clear() }

    // MARK: quick replies on her reminders (Done, Later), and her nudge's own tap

    /// The Watch's notification categories for her nudges: a reminder offers Done and Later; her other nudges Yes and
    /// Later (Yes opens her, where they answer).
    static var categories: [UNNotificationCategory] {
        func action(_ reply: WatchQuickReply) -> UNNotificationAction {
            UNNotificationAction(identifier: reply.identifier, title: reply.title, options: reply == .yes ? [.foreground] : [])
        }
        return [UNNotificationCategory(identifier: WatchQuickReply.reminderCategory,
                                       actions: WatchQuickReply.offered(for: .reminder).map(action), intentIdentifiers: []),
                UNNotificationCategory(identifier: WatchQuickReply.category,
                                       actions: WatchQuickReply.offered(for: nil).map(action), intentIdentifiers: [])]
    }

    /// A quick reply on a reminder booked on this Watch: Done ends it; Later books it again in an hour.
    static func answered(_ identifier: String, text: String?, now: Date = Date()) {
        guard let reply = WatchQuickReply(identifier: identifier), reply == .later, let text else { return }
        let push = ReminderPush(id: "later-" + UUID().uuidString, fireAt: now.addingTimeInterval(WatchQuickReply.laterBy).timeIntervalSince1970,
                                text: text, timestamp: now.timeIntervalSince1970)
        ReminderBooking.book(push, now: now)
    }

    /// Her nudge arrived while the app is in front: its own tap, so it is felt apart from everything else.
    static func nudgeHaptic() { WKInterfaceDevice.current().play(.directionUp) }
}

/// The wrist raise and the Always On display, around Home: a greeting once per wake (shown, never spoken), and while
/// the screen is dimmed her dimmed face and the next thing, or only her name when its switch is off (R-016).
struct WatchEverywhereModifier: ViewModifier {
    /// A crisis card is up on this Watch (WatchViewModel.showsCare: the one WristCard, whoever raised it).
    let careHere: () -> Bool
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isLuminanceReduced) private var dimmed
    @State private var greeting = WristGreeting()
    @State private var line: String?

    func body(content: Content) -> some View {
        // review-57 SHOULD 1: while care is here the dimmed screen keeps Home, so the crisis card's helplines stay
        let covers = SurfaceAlwaysOn.coversHome(dimmed: dimmed, care: careHere())
        return ZStack {
            content.opacity(covers ? 0 : 1)
            if covers { WatchAlwaysOnView(show: show) }
        }
        .overlay(alignment: .top) {
            if let line, !dimmed, !careHere() {
                Text(line)
                    .font(.system(.footnote, design: .rounded)).multilineTextAlignment(.center)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .accessibilityIdentifier("wristGreeting")
                    .transition(.opacity)
            }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            wake()
        }
    }

    private var show: SurfaceAlwaysOn.Show {
        let entry = SurfaceTimeline.entry(at: Date(), snapshot: WatchSurfaces.snapshot, quiet: PetStore.read()?.quietHours ?? QuietHours(),
                                          calendar: .current, clock: .preferred())
        return SurfaceAlwaysOn.show(on: WatchSurfaces.alwaysOn, entry: entry)
    }

    private func wake() {
        let said = greeting.greet(wake: UUID().uuidString, snapshot: WatchSurfaces.snapshot,
                                  quiet: PetStore.read()?.quietHours ?? QuietHours(), now: Date(), calendar: .current,
                                  clock: .preferred(), careHere: careHere())
        guard let said else { return }
        withAnimation { line = said }
        Task {
            try? await Task.sleep(for: .seconds(4))
            withAnimation { line = nil }
        }
    }
}

struct WatchAlwaysOnView: View {
    let show: SurfaceAlwaysOn.Show

    var body: some View {
        VStack(spacing: 6) {
            switch show {
            case .face(let state, let next, let care):
                AmikaStill(state: state, size: 72, surface: .here, care: care).opacity(0.6)
                if let next { Text(next).font(.system(.footnote, design: .rounded)).foregroundStyle(.secondary) }
            case .nameOnly:
                Text("Amika").font(.system(.headline, design: .rounded)).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watchAlwaysOn")
    }
}

extension View {
    func watchEverywhere(careHere: @escaping () -> Bool) -> some View { modifier(WatchEverywhereModifier(careHere: careHere)) }
}

/// The surface showcase's Watch part (-AmikaSurfaceShowcase): the wrist-raise greeting and the Always On display, on
/// and off, at the showcase's fixed moment (R-024).
struct WatchEverywhereShowcase: View {
    private var morning: SurfaceEntry { SurfaceShowcase.entry(SurfaceShowcase.at(11, 40), SurfaceShowcase.snapshot(previews: false)) }

    private var hello: String {
        var greeting = WristGreeting()
        return greeting.greet(wake: "showcase", snapshot: SurfaceShowcase.snapshot(previews: false), quiet: QuietHours(),
                              now: SurfaceShowcase.at(11, 40), calendar: SurfaceShowcase.calendar, clock: .twelve) ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Wrist raise").font(.headline)
            Text(hello)
                .font(.system(.footnote, design: .rounded)).padding(6).background(.ultraThinMaterial, in: Capsule())
                .accessibilityIdentifier("showcaseGreeting")
            Text("Always On, on").font(.headline)
            WatchAlwaysOnView(show: SurfaceAlwaysOn.show(on: true, entry: morning)).background(.black)
            Text("Always On, off").font(.headline)
            WatchAlwaysOnView(show: SurfaceAlwaysOn.show(on: false, entry: morning)).background(.black)
        }
    }
}
