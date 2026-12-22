// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/remind-me.md item 1: her picture on her reminder's notification, from the one source of her look
// (HerLookSource, docs/briefs/one-look.md): the art pack the person imported. Its bust's base image alone is a valid
// still (art/MANIFEST.md); a pack with only her whole body gives her head and shoulders, cut from its base. Never the
// bundled catalog, never anything in the repo. No pack: no picture (a glow would say nothing on a notification); it is
// still hers by name and line.
//
// UNNotificationAttachment moves the file it is given into iOS's own store, so each booking gets a fresh copy in
// the app's temporary folder; the pack itself is never moved.
import Foundation
import UIKit
import AmikaCore

@MainActor
enum PhoneHerPicture {
    private static let prefix = "amika-her-picture-"

    /// Delete All: the copies no notification took (iOS moves the ones it uses into its own store).
    static func deleteCopies() {
        let folder = FileManager.default.temporaryDirectory
        for file in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        where file.lastPathComponent.hasPrefix(prefix) {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// A copy of her picture for one notification, or nil when no imported pack has one.
    static func copyForNotification() -> URL? {
        guard let set = HerLookSource.now(on: .notification).square, case .pack(let folder) = set.source else { return nil }
        // Safe Mode's one still of her, decoded already: her pack's file is not read again.
        if let still = set.resting?.cgImage { return write(still, headIn: set.manifest) }
        let base = folder.appendingPathComponent(set.manifest.base)
        guard FileManager.default.fileExists(atPath: base.path) else { return nil }
        if set.manifest.headSquare != nil {
            return UIImage(contentsOfFile: base.path)?.cgImage.flatMap { write($0, headIn: set.manifest) }
        }
        let copy = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)\(UUID().uuidString)")
            .appendingPathExtension(base.pathExtension.isEmpty ? "png" : base.pathExtension)
        do {
            try FileManager.default.copyItem(at: base, to: copy)
            return copy
        } catch {
            return nil
        }
    }

    /// Her picture as a PNG in the temporary folder: her head and shoulders when `whole` is her whole body.
    private static func write(_ whole: CGImage, headIn manifest: AliveManifest) -> URL? {
        guard manifest.canvas.width > 0 else { return nil }
        var shown: CGImage? = whole
        if let square = manifest.headSquare {
            let k = Double(whole.width) / manifest.canvas.width
            shown = whole.cropping(to: CGRect(x: square.x * k, y: square.y * k, width: square.width * k, height: square.height * k))
        }
        guard let png = shown.flatMap({ UIImage(cgImage: $0).pngData() }) else { return nil }
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("\(prefix)\(UUID().uuidString).png")
        do {
            try png.write(to: copy)
            return copy
        } catch {
            return nil
        }
    }
}
