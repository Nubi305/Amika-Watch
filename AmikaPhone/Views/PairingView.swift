// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Settings > Pair Bridge (docs/V15_DESIGN.md section 4). The states come from AmikaCore's PairingStep; this is the
// pairing step only, not an onboarding flow (onboarding is built elsewhere and can show this view as its step).
import SwiftUI
import UIKit
import AmikaCore


struct PairingView: View {
    @Bindable var model: PhoneModel
    @State private var step: PairingStep = .scanning
    @State private var problem: ScannerProblem?
    @State private var scannerID = UUID()
    @State private var browser = BridgeBrowser()
    @State private var picked: String?
    /// inject-guard: a Bridge is paired already and Pair was tapped on another one's code: asked once more.
    @State private var replacing = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            switch step {
            case .scanning:
                scanning
            case .confirm(let link):
                confirm(link)
            case .connecting(let link):
                Section {
                    Label("Connecting to \(link.bridgeName)...", systemImage: "arrow.triangle.2.circlepath")
                }
            case .paired(let result):
                Section {
                    Label("Paired with \(result.bridgeName)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    LabeledContent("Address", value: result.bridgeURL.absoluteString)
                    if let warning = result.warning { Text(warning).font(.footnote) }
                    Text("The key is saved in this iPhone's Keychain and your Watch has the new settings.").font(.footnote)
                    Button("Done") { dismiss() }.accessibilityIdentifier("pairingDoneButton")
                }
            case .failed(let message, let canRescan):
                Section {
                    Label(message, systemImage: "exclamationmark.triangle.fill").accessibilityIdentifier("pairingError")
                    if canRescan {
                        Button("Scan Again") { rescan() }.accessibilityIdentifier("pairingRescanButton")
                    }
                    manualEntry
                }
            }
        }
        .navigationTitle("Pair Bridge")
        // The app's palette and its contrast-tested accent (set by .amikaTheme() at the root), with a hard edge under
        // the floating tab bar: rows half under the glass bar were measured as failing contrast.
        .amikaScreenBackground()
        .task { uiTestScan() }
        // Bonjour runs while the screen shows, started here, not by the Wi-Fi section: a List section appears again
        // whenever it is laid out again, and each start reset the help text to "Looking..." for 6 s, so the screen
        // changed under Apple's audit (the manual button moved from y 617 to 456 between the test's listing and the
        // audit, CI run 47061838427).
        .onAppear { browser.start() }
        .onDisappear { browser.stop() }
    }

    /// DEBUG, simulator only (a simulator has no camera): `-AmikaUITestPairingCode <link>` is the code the camera would
    /// have read, the link of the Mac's own pairing code, decoded on the CI runner (art-proof.yml, first-evening).
    /// Everything after the camera runs as on a phone: PairingLink, the confirm step, POST /pair/verify, the Keychain.
    private func uiTestScan() {
        #if DEBUG && targetEnvironment(simulator)
        if case .scanning = step,
           let code = ArtProofArguments.value(after: ArtProofArguments.pairingCode, in: ProcessInfo.processInfo.arguments) {
            step = step.next(.scanned(code))
        }
        #endif
    }

    @ViewBuilder private var scanning: some View {
        onThisWiFi
        Section {
            if let problem {
                // An icon and a wrapping text, not a Label: as a Label in this Form row, "No camera on this device"
                // was reported "Text clipped" (frame height 52, CI run 47230154742).
                let text = problem == .denied ? "Camera not allowed - enable it in iPhone Settings > Amika"
                                              : "No camera on this device"
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "camera.fill").accessibilityHidden(true)
                    Text(text)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("pairingCameraProblem")
            } else {
                PairingScanner(onCode: { step = step.next(.scanned($0)) }, onProblem: { problem = $0 })
                    .id(scannerID)
                    .frame(height: 320)
                    .listRowInsets(EdgeInsets())
                    .accessibilityLabel("Camera viewfinder for the pairing code")
            }
        } header: {
            Text("Scan the code").foregroundStyle(.amikaText)
        } footer: {
            // Full-contrast text: the grey default footer style only "nearly passes" the contrast audit at this size.
            // Verbatim: as a string key the address became a link, and a tap opened Safari at the iPhone's own
            // localhost, which has no Bridge (CI run 47208824525: the Pair Bridge audit found Safari in front, -902).
            Text(verbatim: "On your Mac, open http://localhost:8000/pair or run: python main.py --pair. Then point the camera at the code.")
                .foregroundStyle(.amikaText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("pairingInstructions")
        }
        Section { manualEntry }
    }

    /// Spec 17.5: Bonjour first. Picking a Bridge saves its address; the key still comes from the code or by hand.
    @ViewBuilder private var onThisWiFi: some View {
        Section {
            switch browser.discovery {
            case .searching:
                // Wraps at every size: this row shows first and is replaced within seconds, so a clip on it reaches
                // the audit with no element left (a guess for Pair's element-less 'Text clipped' at its top, probe run
                // 47538123209, where the help text below had already replaced it).
                Label {
                    Text("Looking for your Bridge on this Wi-Fi...").fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "antenna.radiowaves.left.and.right").accessibilityHidden(true)
                }
                .accessibilityIdentifier("bonjourSearching")
            case .found(let bridges):
                ForEach(bridges) { bridge in
                    Button {
                        // The advertised name and address are untrusted: a different address gets no saved key.
                        if !BonjourBridge.keepsKey(saved: model.bridgeURL, picked: bridge.urls[0]) { model.apiKey = "" }
                        model.bridgeURL = bridge.urls[0].absoluteString
                        model.saveConnection()
                        picked = bridge.name
                    } label: {
                        LabeledContent(bridge.name, value: bridge.urls[0].host() ?? "")
                    }
                    .accessibilityIdentifier("bonjourBridge")
                }
            case .nothingFound, .denied:
                // A row per paragraph: as one text it was taller than the space between the bars at the largest
                // size, and Apple's audit called it clipped (probe runs 47538123209 and 47550242118).
                ForEach(Array(BridgeDiscovery.blockedHelpParagraphs.enumerated()), id: \.offset) { index, words in
                    Text(words)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(index == 0 ? "bonjourHelp" : "bonjourHelp.\(index)")
                }
                Button("Look Again") { browser.start() }
            }
            if let picked {
                Text("Address saved for \(picked). Now scan the code on the Mac to get the key, or enter the key by hand.")
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            Text("On this Wi-Fi").foregroundStyle(.amikaText)
        }
    }

    @ViewBuilder private func confirm(_ link: PairingLink) -> some View {
        let replaces = PairingReplace(savedURL: model.bridgeURL, hasKey: !model.apiKey.isEmpty, link: link)
        if let replaces {
            Section {
                Label {
                    Text(verbatim: replaces.warning).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").accessibilityHidden(true)
                }
                .foregroundStyle(.amikaText)
                .accessibilityIdentifier("pairingReplaceWarning")
            }
        }
        Section(amika: "Pair with this Bridge?") {
            LabeledContent("Bridge", value: link.bridgeName)
            ForEach(link.urls, id: \.self) { Text($0.absoluteString).font(.footnote.monospaced()) }
            if !link.skipped.isEmpty {
                Text("Skipped \(link.skipped.count) address(es) this iPhone may not use (plain HTTP outside your home network).")
                    .font(.footnote)
            }
            Button("Pair") { if replaces == nil { connect(link) } else { replacing = true } }
                .accessibilityIdentifier("pairingConfirmButton")
                .confirmationDialog(PairingReplace.title, isPresented: $replacing, titleVisibility: .visible) {
                    Button(PairingReplace.button, role: .destructive) { connect(link) }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text(verbatim: replaces?.warning ?? "")
                }
            Button("Cancel", role: .cancel) { rescan() }
        }
    }

    private var manualEntry: some View {
        Button("Enter the address and key by hand") { dismiss() }
            .accessibilityIdentifier("pairingManualButton")
    }

    private func rescan() {
        problem = nil
        scannerID = UUID()  // a fresh scanner forgets the last code it read
        step = step.next(.cancelled)
    }

    private func connect(_ link: PairingLink) {
        step = step.next(.confirmed)
        Task {
            do {
                let result = try await Pairer(transport: URLSessionTransport()).pair(link, deviceName: UIDevice.current.name)
                step = step.next(.finished(result))
                await model.applyPairing(result)
            } catch let error as PairingError {
                step = step.next(.failed(error))
            } catch {
                step = step.next(.failed(.invalidResponse))
            }
        }
    }
}
