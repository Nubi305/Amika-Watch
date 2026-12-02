// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Face ID lock (steal list #38, Face ID only). When to lock is AmikaCore's AppLockPolicy; this asks
// LocalAuthentication. Face ID first, the device passcode as Apple's own fallback, so the user can't be locked out.
import LocalAuthentication
import SwiftUI
import AmikaCore

@MainActor
@Observable
final class AppLock {
    static let shared = AppLock()
    static let defaultsKey = "amika.faceIDLock"

    private(set) var policy: AppLockPolicy
    private(set) var message = ""
    private var unlocking = false
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        policy = AppLockPolicy(enabled: defaults.bool(forKey: Self.defaultsKey))
    }

    var enabled: Bool {
        get { policy.enabled }
        set { setEnabled(newValue) }
    }

    var locked: Bool { policy.locked }

    var biometryName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    func setEnabled(_ on: Bool) {
        if on {
            // Without a passcode there is nothing to unlock with: refuse rather than lock the user out.
            var error: NSError?
            guard LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
                message = "Set up Face ID or a passcode in iPhone Settings first"
                policy.setEnabled(false)
                defaults.set(false, forKey: Self.defaultsKey)
                return
            }
        }
        message = ""
        policy.setEnabled(on)
        defaults.set(on, forKey: Self.defaultsKey)
    }

    func phaseChanged(to phase: ScenePhase) {
        switch phase {
        case .background:
            policy.didEnterBackground(at: Date())
        case .active:
            policy.didBecomeActive(at: Date())
            // Only after a cold start or a background return: a cancelled Face ID sheet also ends in .active.
            Task { await autoUnlockIfDue() }
        default:
            break
        }
    }

    /// Asks without a tap only after a cold start or a background return that locked (AppLockPolicy.takeAutoPrompt).
    func autoUnlockIfDue() async {
        if policy.takeAutoPrompt() { await unlock() }
    }

    func unlock() async {
        guard policy.locked, !unlocking else { return }
        unlocking = true
        defer { unlocking = false }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // The passcode was removed since the lock was turned on: nothing to check against.
            policy.unlocked()
            return
        }
        do {
            if try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock your chats with Amika") {
                policy.unlocked()
                message = ""
            }
        } catch {
            message = "Still locked - tap Unlock to try again"
        }
    }
}

/// Covers the app while locked, and in the app switcher while the lock is on.
struct AppLockModifier: ViewModifier {
    @State private var lock = AppLock.shared
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content
            .overlay {
                if lock.locked || (lock.enabled && phase != .active) {
                    LockedView(lock: lock)
                }
            }
            .onChange(of: phase) { _, new in lock.phaseChanged(to: new) }
            .task { await lock.autoUnlockIfDue() }
    }
}

private struct LockedView: View {
    let lock: AppLock

    var body: some View {
        ZStack {
            Rectangle().fill(.background)
            VStack(spacing: 16) {
                Image(systemName: "lock.fill").font(.largeTitle).accessibilityHidden(true)
                Text("Amika is locked").font(.title2)
                if !lock.message.isEmpty { Text(lock.message).font(.footnote).multilineTextAlignment(.center) }
                Button("Unlock with \(lock.biometryName)") { Task { await lock.unlock() } }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("unlockButton")
            }
            .padding()
        }
        .ignoresSafeArea()
    }
}

/// The Settings row (PhoneSettingsView, Privacy section).
struct FaceIDLockToggle: View {
    @State private var lock = AppLock.shared

    var body: some View {
        Toggle("\(lock.biometryName) Lock", isOn: Binding(get: { lock.enabled }, set: { lock.setEnabled($0) }))
            .accessibilityIdentifier("faceIDLockToggle")
        if !lock.message.isEmpty && !lock.locked {
            Text(lock.message).font(.footnote)
        }
    }
}

extension View {
    func amikaAppLock() -> some View { modifier(AppLockModifier()) }
}
