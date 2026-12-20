// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// docs/briefs/remind-me.md item 1: her picture on her reminder's notification. It comes only from the art pack the
// person imported at run time (ArtPackFiles: downloaded from their PC): the bust's base image, which alone is a valid
// still (art/MANIFEST.md). Never the bundled catalog, never anything in the repo. No pack: no picture, the
// notification is still hers by name and line.
//
// UNNotificationAttachment moves the file it is given into iOS's own store, so each booking gets a fresh copy in
// the app's temporary folder; the pack itself is never moved.
import Foundation
import AmikaCore

@MainActor
enum PhoneHerPicture {
    /// A copy of her picture for one notification, or nil when no imported pack has one.
    static func copyForNotification() -> URL? {
        guard let set = AliveArtSet.load(targets: AliveArt.targets), case .pack(let folder) = set.source else { return nil }
        let base = folder.appendingPathComponent(set.manifest.base)
        guard FileManager.default.fileExists(atPath: base.path) else { return nil }
        let copy = FileManager.default.temporaryDirectory
            .appendingPathComponent("amika-her-picture-\(UUID().uuidString)")
            .appendingPathExtension(base.pathExtension.isEmpty ? "png" : base.pathExtension)
        do {
            try FileManager.default.copyItem(at: base, to: copy)
            return copy
        } catch {
            return nil
        }
    }
}
