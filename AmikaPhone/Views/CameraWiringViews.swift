// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// phone-wiring: the Camera tab's permission row and the Desk Mode placeholder (spec 4.2 screen 4, 16.5, 16.10).
import SwiftUI
import UIKit
import AmikaCore

/// Whether iOS lets Amika use the camera, with Open Settings when it was denied (ErrorMatrix's text and button).
struct CameraPermissionRow: View {
    /// Changes when a Look starts or ends: iOS may just have asked.
    let looking: Bool
    @State private var permission = PhoneWiring.cameraPermission
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let row = permission.row
        Text(row.text).font(.footnote).foregroundStyle(.amikaText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("cameraPermissionText")
            .onChange(of: looking) { permission = PhoneWiring.cameraPermission }
            .onChange(of: scenePhase) { permission = PhoneWiring.cameraPermission }
        if let button = row.button {
            Button(button) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .accessibilityIdentifier("cameraOpenSettingsButton")
        }
    }
}

/// Spec 4.2: Desk Mode is v2. A labelled line, not a control: nothing to tap that does nothing.
struct DeskModePlaceholder: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(DeskMode.title)
            Text(DeskMode.note).font(.footnote).foregroundStyle(.amikaText)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("deskModePlaceholder")
    }
}
