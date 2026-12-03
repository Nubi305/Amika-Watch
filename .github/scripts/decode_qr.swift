// The camera stand-in for her first evening (art-proof.yml, job first-evening): reads the QR code in an image with
// Core Image, as a phone's camera would read the Mac's pairing page, and writes what it holds to a file. Never prints
// it: it is a one-time pairing token. macOS only:  swift decode_qr.swift IMAGE.png OUT_FILE
import CoreImage
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 3, let image = CIImage(contentsOf: URL(fileURLWithPath: arguments[1])) else {
    FileHandle.standardError.write(Data("usage: decode_qr.swift IMAGE OUT_FILE (the image must load)\n".utf8))
    exit(2)
}
let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
let found = (detector?.features(in: image) ?? []).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
guard let message = found.first else {
    print("EVENING no QR code read from the image")
    exit(1)
}
try Data(message.utf8).write(to: URL(fileURLWithPath: arguments[2]))
print("EVENING QR code read (\(message.count) characters, starts with \(message.prefix(14)))")
