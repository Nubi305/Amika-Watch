// The Mac app's calls into the system: Keychain, the global hotkey, notifications, launch at login.
// What to do and what to say is decided in AmikaCore (MacCompanion.swift, tested on Linux).
import AppKit
import Carbon.HIToolbox
import Security
import ServiceManagement
import UserNotifications
import AmikaCore

// MARK: Keychain

/// The Bridge key, in this Mac's Keychain only: not in iCloud Keychain, not in a backup that moves to another Mac
/// (kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, as on the iPhone: red team RT-12).
enum MacKeychain {
    static var accessible: CFString { kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly }  // computed: CFString is not Sendable

    private static func base(dataProtection: Bool) -> [String: Any] {
        var query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: MacPairing.keychainService,
                                    kSecAttrAccount as String: MacPairing.keychainAccount]
        if dataProtection { query[kSecUseDataProtectionKeychain as String] = true }
        return query
    }

    /// Saves the key. A build signed with a team uses the data protection keychain, where the accessibility class
    /// applies. A build without one (ad-hoc signing) has no entitlement for it (errSecMissingEntitlement) and falls
    /// back to the login keychain, which is also this Mac only.
    static func save(_ value: String) -> Bool {
        delete()
        guard !value.isEmpty else { return true }
        for dataProtection in [true, false] {
            var add = base(dataProtection: dataProtection)
            add[kSecValueData as String] = Data(value.utf8)
            add[kSecAttrAccessible as String] = accessible
            add[kSecAttrSynchronizable as String] = false
            if SecItemAdd(add as CFDictionary, nil) == errSecSuccess { return true }
        }
        return false
    }

    static func read() -> String? {
        for dataProtection in [true, false] {
            var query = base(dataProtection: dataProtection)
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data,
               let text = String(data: data, encoding: .utf8), !text.isEmpty {
                return text
            }
        }
        return nil
    }

    static func delete() {
        for dataProtection in [true, false] { SecItemDelete(base(dataProtection: dataProtection) as CFDictionary) }
    }
}

// MARK: Global hotkey

/// Push-to-talk from anywhere: Carbon's RegisterEventHotKey, the one global hotkey API that needs no Accessibility
/// permission and works in the App Sandbox. Pressed and released both arrive, so the key is held to talk.
@MainActor
final class MacHotkeyCenter {
    static let shared = MacHotkeyCenter()

    var onPress: (() -> Void)?
    var onRelease: (() -> Void)?
    private(set) var chosen = MacHotkey.Chosen(active: nil, wantedButUnavailable: nil)
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    /// Registers `wanted`, or the first free fallback; returns what was registered and what to tell the user.
    @discardableResult
    func register(wanted: String) -> MacHotkey.Chosen {
        unregister()
        installHandlerOnce()
        chosen = MacHotkey.choose(wanted: wanted) { key in
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: OSType(0x414D_4B41), id: 1)  // "AMKA"
            let status = RegisterEventHotKey(key.keyCode, key.carbonModifiers, id, GetApplicationEventTarget(), 0, &ref)
            guard status == noErr, let ref else { return false }
            hotKeyRef = ref
            return true
        }
        return chosen
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
    }

    private func installHandlerOnce() {
        guard handlerRef == nil else { return }
        var types = [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
                     EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))]
        InstallEventHandler(GetApplicationEventTarget(), macHotkeyHandler, 2, &types, nil, &handlerRef)
    }

    fileprivate func fire(pressed: Bool) {
        if pressed { onPress?() } else { onRelease?() }
    }
}

/// Carbon calls this on the main thread; the kind is read here and the rest happens on the main actor.
private func macHotkeyHandler(_ call: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
    Task { @MainActor in MacHotkeyCenter.shared.fire(pressed: pressed) }
    return noErr
}

// MARK: Notifications

/// macOS notifications for what MacNoticePlanner decides: an approval waiting, messages needing a reply, the hourly
/// line while no Amika window is visible. Asked for once, in plain words, the first time one is due.
@MainActor
final class MacNotifier: NSObject {
    static let shared = MacNotifier()

    var onOpen: ((MacNotice.Route) -> Void)?
    private var asked = false

    func start() {
        UNUserNotificationCenter.current().delegate = self
    }

    func post(_ notices: [MacNotice]) async {
        guard !notices.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        if !asked {
            asked = true
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        for notice in notices {
            let content = UNMutableNotificationContent()
            content.title = notice.title
            content.body = notice.body
            content.userInfo = ["route": notice.route.rawValue]
            // The hourly line makes no sound of its own: when she speaks it, her voice is the sound.
            content.sound = notice.kind == .hourly ? nil : .default
            try? await center.add(UNNotificationRequest(identifier: notice.id, content: content, trigger: nil))
        }
    }

    /// Delete All: nothing Amika said stays in Notification Centre.
    func wipe() {
        let center = UNUserNotificationCenter.current()
        center.removeAllDeliveredNotifications()
        center.removeAllPendingNotificationRequests()
    }

    fileprivate func open(_ route: MacNotice.Route) { onOpen?(route) }
}

extension MacNotifier: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let raw = response.notification.request.content.userInfo["route"] as? String ?? ""
        let route = MacNotice.Route(rawValue: raw) ?? .home
        let done = MacNotificationCompletion(completionHandler)
        Task { @MainActor in
            MacNotifier.shared.open(route)
            done.call()
        }
    }

    /// While the app is in front but no window shows (only the menu bar), a notice still appears as a banner.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}

private struct MacNotificationCompletion: @unchecked Sendable {
    // isolation: holds the framework's own completion handler as given, never a literal from @MainActor code
    let call: () -> Void
    init(_ call: @escaping () -> Void) { self.call = call }
}

// MARK: Launch at login

/// "Open Amika when I log in" (SMAppService). Off until the user turns it on.
@MainActor
enum MacLoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns a line to show when macOS refused, nil when it worked.
    static func set(_ on: Bool) -> String? {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return nil
        } catch {
            return on ? "macOS did not add Amika to your login items. Add it in System Settings > General > Login Items."
                      : "macOS did not remove Amika from your login items. Remove it in System Settings > General > Login Items."
        }
    }
}
