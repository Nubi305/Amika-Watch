// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Pair by QR (docs/V15_DESIGN.md section 4): AVFoundation metadata output reading `.qr` codes. The text it reads is
// handed to AmikaCore's PairingLink; nothing here decides whether a code is good.
import AVFoundation
import SwiftUI
import UIKit

enum ScannerProblem: Equatable {
    case denied
    case noCamera
}

struct PairingScanner: UIViewControllerRepresentable {
    var onCode: (String) -> Void
    var onProblem: (ScannerProblem) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let controller = ScannerViewController()
        controller.onCode = onCode
        controller.onProblem = onProblem
        return controller
    }

    func updateUIViewController(_ controller: ScannerViewController, context: Context) {
        controller.onCode = onCode
        controller.onProblem = onProblem
    }

    static func dismantleUIViewController(_ controller: ScannerViewController, coordinator: ()) {
        controller.stop()
    }
}

/// The capture session, touched off the main thread only to start and stop it (startRunning blocks).
private struct ScanSession: @unchecked Sendable {
    let session = AVCaptureSession()
}

final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    var onProblem: ((ScannerProblem) -> Void)?
    private let box = ScanSession()
    private let queue = DispatchQueue(label: "amika.pairing.scanner")
    private var preview: AVCaptureVideoPreviewLayer?
    private var lastCode: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        Task { await configure() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stop()
    }

    func stop() {
        let box = box
        queue.async { if box.session.isRunning { box.session.stopRunning() } }
    }

    private func configure() async {
        // No camera (the simulator): say so without asking for a permission that could not be used.
        guard let device = AVCaptureDevice.default(for: .video) else {
            onProblem?(.noCamera)
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                onProblem?(.denied)
                return
            }
        default:
            onProblem?(.denied)
            return
        }
        let session = box.session
        guard let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
            onProblem?(.noCamera)
            return
        }
        session.beginConfiguration()
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else {
            session.commitConfiguration()
            onProblem?(.noCamera)
            return
        }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = output.availableMetadataObjectTypes.contains(.qr) ? [.qr] : []
        session.commitConfiguration()

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        preview = layer
        let box = box
        queue.async { box.session.startRunning() }
    }

    nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
                                    from connection: AVCaptureConnection) {
        let codes = metadataObjects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
        guard let code = codes.first else { return }
        // The delegate queue is .main (set above).
        MainActor.assumeIsolated { self.deliver(code) }
    }

    private func deliver(_ code: String) {
        guard code != lastCode else { return }  // the same code is seen many times a second
        lastCode = code
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onCode?(code)
    }

    /// After a bad code, the user may point at the same QR again once it has been refreshed.
    func forgetLastCode() {
        lastCode = nil
    }
}
