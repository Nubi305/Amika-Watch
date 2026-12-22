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
        let base = folder.appendingPathComponent(set.manifest.base)
        guard FileManager.default.fileExists(atPath: base.path) else { return nil }
        if let square = set.manifest.headSquare { return cut(base, to: square, canvas: set.manifest.canvas) }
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

    /// Her head and shoulders out of a whole-body picture, as a PNG in the temporary folder.
    private static func cut(_ base: URL, to square: VRect, canvas: AliveManifest.Canvas) -> URL? {
        guard let whole = UIImage(contentsOfFile: base.path)?.cgImage, canvas.width > 0 else { return nil }
        let k = Double(whole.width) / canvas.width
        let rect = CGRect(x: square.x * k, y: square.y * k, width: square.width * k, height: square.height * k)
        guard let png = whole.cropping(to: rect).flatMap({ UIImage(cgImage: $0).pngData() }) else { return nil }
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("\(prefix)\(UUID().uuidString).png")
        do {
            try png.write(to: copy)
            return copy
        } catch {
            return nil
        }
    }
}
