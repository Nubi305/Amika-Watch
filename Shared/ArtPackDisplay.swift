// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// Amika's art from your PC, the app side (docs/ALIVE.md "Art from your PC"). The logic (index, hashes, staging,
// committing) is AmikaCore's ArtPack.swift, tested on Linux; this file says where the pack lives and how the faces
// find it:
// - ArtPackFiles: the folder. In the App Group container (so the widgets and the complication can draw her stills)
//   when the group is provisioned, else the app's own Application Support. Root, every folder and every file
//   (staged ones too) are excluded from backup and protected "complete until first user authentication" as the
//   store creates them.
// - AliveArtLibrary: the art the alive players draw. The downloaded pack first, then the bundled catalog (local Xcode
//   builds), then nil: the drawn face. Observable, so a pack that arrives (or Delete All) changes the face at once.
// - AmikaStill: her still for widgets and complications: the pack's base with the state's patches, else AmikaFace.
import Foundation
import Observation
import SwiftUI
#if canImport(UIKit)
import UIKit
/// A decoded pack image: UIImage on the iPhone and the Watch, NSImage on the Mac (the one platform shim).
typealias AmikaPlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
typealias AmikaPlatformImage = NSImage
#endif
import AmikaCore

extension Image {
    init(platformImage: AmikaPlatformImage) {
        #if canImport(UIKit)
        self.init(uiImage: platformImage)
        #else
        self.init(nsImage: platformImage)
        #endif
    }
}

enum ArtPackFiles {
    /// The pack's folder: the App Group's Application Support when the group is provisioned, else the app's own.
    static var root: URL? { groupRoot ?? appRoot }

    static var groupRoot: URL? {
        guard let id = PetStore.groupID,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) else { return nil }
        return container.appendingPathComponent("Library/Application Support/ArtPack", isDirectory: true)
    }

    static var appRoot: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("ArtPack", isDirectory: true)
    }

    /// The store, protecting every folder and file as it is created (staged files included). On a fresh install it
    /// also makes the folders above root ("Library/Application Support"); those get file protection but stay in
    /// backups, because other things live there (ArtPackStore.holdsArt).
    static var store: ArtPackStore? {
        root.map { root -> ArtPackStore in
            let own = ArtPackStore(root: root)
            return ArtPackStore(root: root, protect: { protect($0, holdsArt: own.holdsArt($0)) })
        }
    }

    /// One item of the pack: excluded from backup (it downloads again from the PC) and readable only after the first
    /// unlock. The store calls it for root before anything is written, then for each folder and file it makes.
    static func protect(_ url: URL, holdsArt: Bool = true) {
        if holdsArt {
            var item = url
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? item.setResourceValues(values)
        }
        #if os(iOS) || os(watchOS)
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                               ofItemAtPath: url.path)
        #endif
    }

    /// Delete All: the pack, wherever it is kept.
    static func deleteAll() {
        for root in [groupRoot, appRoot].compactMap({ $0 }) { ArtPackStore(root: root).deleteAll() }
    }
}

/// Where a manifest's images come from.
enum AliveArtSource: Equatable {
    /// A downloaded pack's target folder: files by name.
    case pack(URL)
    /// The bundled asset catalog: `amika_alive_<target>_<stem>`.
    case catalog
}

/// A manifest and where its images are.
@MainActor
struct AliveArtSet {
    let manifest: AliveManifest
    let source: AliveArtSource

    func image(_ file: String) -> Image? {
        switch source {
        case .catalog:
            return Image(AliveManifest.imageAsset(target: manifest.target ?? "", file: file))
        case .pack(let folder):
            guard let image = AliveImageCache.image(at: folder.appendingPathComponent(file)) else { return nil }
            return Image(platformImage: image)
        }
    }

    var hasBase: Bool {
        switch source {
        case .catalog: AmikaArt.has(manifest.baseAsset)
        case .pack(let folder): FileManager.default.fileExists(atPath: folder.appendingPathComponent(manifest.base).path)
        }
    }

    /// The pack first (these targets best first, then any other target it keeps: the Watch keeps one), then the
    /// catalog. nil: draw AmikaFace.
    static func load(targets: [String]) -> AliveArtSet? {
        if let store = ArtPackFiles.store {
            let kept = (store.installed()?.targets.keys).map { Array($0).sorted() } ?? []
            for target in targets + kept.filter({ !targets.contains($0) }) {
                guard let manifest = store.manifest(target: target), let folder = store.folder(target: target) else { continue }
                let set = AliveArtSet(manifest: manifest, source: .pack(folder))
                if set.hasBase { return set }
            }
        }
        #if canImport(UIKit)
        for target in targets {
            guard let data = NSDataAsset(name: AliveManifest.manifestAsset(target: target))?.data,
                  var manifest = try? AliveManifest.decode(data) else { continue }
            if manifest.target == nil { manifest.target = target }
            let set = AliveArtSet(manifest: manifest, source: .catalog)
            if set.hasBase { return set }
        }
        #endif
        return nil
    }
}

/// Decoded pack images, by path: a face redraws 20 to 30 times a second and must not read files each time.
@MainActor
enum AliveImageCache {
    private static var images: [String: AmikaPlatformImage] = [:]

    static func image(at url: URL) -> AmikaPlatformImage? {
        if let image = images[url.path] { return image }
        guard let image = AmikaPlatformImage(contentsOfFile: url.path) else { return nil }
        images[url.path] = image
        return image
    }

    static func clear() { images.removeAll() }
}

/// The art the alive players draw on this device. Reloaded when a pack is committed or deleted.
@MainActor
@Observable
final class AliveArtLibrary {
    static let shared = AliveArtLibrary()

    private(set) var art: AliveArtSet?

    private init() {
        art = AliveArtSet.load(targets: AliveArt.targets)
    }

    func reload() {
        AliveImageCache.clear()
        art = AliveArtSet.load(targets: AliveArt.targets)
    }
}

/// Her still for widgets and complications: the pack's (or catalog's) base with the state's patches, no motion; else
/// the drawn AmikaFace. Same accessibility as AmikaFace.
struct AmikaStill: View {
    let state: PetState
    var size: CGFloat = 44

    var body: some View {
        if let art = AliveArtSet.load(targets: AliveArt.targets) {
            AliveComposite(art: art, frame: AliveDirector.still(state), size: size)
                .frame(width: size, height: size)
                .accessibilityElement()
                .accessibilityLabel(state.spokenLabel)
                .accessibilityAddTraits(.isImage)
                .accessibilityIdentifier("amikaFace")
        } else {
            AmikaFace(state: state, size: size, animated: false)
        }
    }
}

/// One alive frame of the art: base, then the patches (eyes, brows, mouth, blush) scaled from canvas pixels to the
/// view; breath and sway as transforms around the manifest's pivot.
struct AliveComposite: View {
    let art: AliveArtSet
    let frame: AliveFrame
    let size: CGFloat

    var body: some View {
        let manifest = art.manifest
        let k = size / CGFloat(manifest.canvas.width)
        let height = CGFloat(manifest.canvas.height) * k
        let anchor = UnitPoint(x: manifest.anchor.x, y: manifest.anchor.y)
        ZStack(alignment: .topLeading) {
            if let base = art.image(manifest.base) {
                base.resizable().interpolation(.high).frame(width: size, height: height)
            }
            ForEach(Array(manifest.patches(for: frame).enumerated()), id: \.offset) { _, patch in
                if let file = patch.file, let image = art.image(file) {
                    image.resizable().interpolation(.high)
                        .frame(width: CGFloat(patch.width) * k, height: CGFloat(patch.height) * k)
                        .offset(x: CGFloat(patch.x) * k, y: CGFloat(patch.y) * k)
                }
            }
        }
        .frame(width: size, height: height, alignment: .topLeading)
        .scaleEffect(frame.scale, anchor: anchor)
        .rotationEffect(.degrees(frame.swayDegrees), anchor: anchor)
        .offset(y: CGFloat(frame.bobY) * size / 100)
    }
}
