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
//   builds), then nil. Observable, so a pack that arrives (or Delete All) changes her at once. Only HerLookSource
//   (Shared/HerLook.swift) picks her look from it.
import Foundation
import ImageIO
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

#if os(iOS)
/// Whether the widgets, Live Activity and complication can read her art in this build. The app can have the App Group
/// while the extensions do not: testflight.yml strips it from them alone and stamps the app's Info.plist.
enum HerLookSharing {
    static var extensionsShare: Bool {
        HerLook.extensionsShare(appHasGroup: ArtPackFiles.groupRoot != nil,
                                stamp: Bundle.main.object(forInfoDictionaryKey: "AmikaExtensionAppGroup") as? String)
    }
}
#endif

/// What the widgets last drew her with: this build and the kept pack's version. When either changed since the app last
/// ran, the app asks for their timelines again (the iPhone's ArtPackSync, the Watch's ArtPackReceiver).
enum HerLookStamp {
    private static let key = "amika.herLook.stamp"

    /// From memory once the pack is known (ArtPackFiles.kept).
    static var now: String {
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "-"
        return "\(build)|\(ArtPackFiles.installed?.version ?? "-")"
    }

    static func changedSinceLastLaunch(_ defaults: UserDefaults = .standard) -> Bool { defaults.string(forKey: key) != now }
    static func keep(_ defaults: UserDefaults = .standard) { defaults.set(now, forKey: key) }
}

enum ArtPackFiles {
    #if DEBUG || targetEnvironment(simulator)
    /// Tests only: another folder for their made-up packs, so no test ever writes over or deletes a person's own art.
    /// Set before anything reads the pack (HerLookTestPack), and by unit tests around each test.
    nonisolated(unsafe) static var testRoot: URL? { didSet { kept.forget() } }
    #else
    static let testRoot: URL? = nil
    #endif

    /// What is kept, in memory (AmikaCore KeptPack): `store` sets it with every change it makes. An app's process only: a
    /// widget's never writes the pack, so it would never hear of a change; it reads the folder each time.
    static let kept = KeptPack { store?.record() ?? .pack(nil) }

    /// What an app knows is kept, for code that must not take "not read yet" for "no pack": memory, and the disk only
    /// before the first read has ended. Whatever runs often asks `kept`, which never reads.
    static var installed: ArtPackInstalled? {
        if let known = kept.known { return known }
        return store?.installed()
    }

    /// Reads what is kept, off the main thread, if it is not known. Whether this call is what made it known.
    static func learnKept() async -> Bool {
        guard !kept.isKnown else { return false }
        return await Task.detached(priority: .utility) { kept.learn() }.value
    }

    /// The pack's folder: the App Group's Application Support when the group is provisioned, else the app's own. A pack
    /// an earlier build without the group kept in the app's own folder is read there until `moveToGroup` has moved it.
    static var root: URL? {
        if let testRoot { return testRoot }
        guard let group = groupRoot else { return appRoot }
        guard let app = appRoot, ArtPackMove.appFolderWins(app: ArtPackStore(root: app), group: ArtPackStore(root: group))
        else { return group }
        return app
    }

    /// Whether the app's own folder holds something although the group has a folder (one look at the disk).
    static var hasLeftInApp: Bool {
        testRoot == nil && groupRoot != nil && (appRoot.map { ArtPackStore(root: $0).hasFiles } ?? false)
    }

    /// Moves a pack an earlier build kept in the app's own folder to the group's (AmikaCore ArtPackMove). Slow: off the
    /// main thread, with no other writer of the pack beside it.
    static func moveToGroup() -> ArtPackMove.Outcome {
        guard testRoot == nil, let app = appRoot, let group = groupRoot else { return .nothing }
        defer { kept.renew() }  // which folder is read may have changed too
        return ArtPackMove.run(from: ArtPackStore(root: app), into: protected(group))
    }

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
        root.map(protected)
    }

    private static func protected(_ root: URL) -> ArtPackStore {
        let own = ArtPackStore(root: root)
        return ArtPackStore(root: root, protect: { protect($0, holdsArt: own.holdsArt($0)) }, changed: { kept.set($0) })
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

    /// Every folder a pack can be kept in.
    private static var stores: [ArtPackStore] {
        (testRoot.map { [$0] } ?? [groupRoot, appRoot].compactMap { $0 }).map(protected)
    }

    /// Delete All: the pack, wherever it is kept. `stillWriting`: something writes it at this moment and calls this again
    /// when it ends; killed before that, the next launch deletes (AmikaCore ArtPackErase).
    static func deleteAll(stillWriting: Bool = false) {
        ArtPackErase().run(stores, stillWriting: stillWriting)
    }

    /// The app's launch, before anything reads the pack: finishes a delete or a switch that was stopped half way. Never in
    /// a widget: the app may be writing.
    static func finishStopped() {
        ArtPackErase().finishStopped(stores)
        kept.forget()  // each folder spoke for itself: which of them is read is asked at the first read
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
    /// The kept pack's version (a hash of what is in it). Every pack is kept at the same paths, so a decoded picture is
    /// known by its version too: a process that lives across an import never draws the old pack's.
    var version: String?
    /// The share of their size the pack's pictures are decoded at (stills in a small process); nil: whole.
    var share: Double?
    /// Safe Mode's one picture of her, already decoded; the pack's files are not read again. The players hold still.
    var resting: AmikaPlatformImage?

    /// The same art with its pictures decoded no larger than a square `pixels` wide needs: a widget extension has
    /// little memory, and a Live Activity's picture must not be much larger than it is shown.
    func decoded(for pixels: CGFloat) -> AliveArtSet {
        let shown = manifest.headSquare?.width ?? manifest.canvas.width
        let wanted = Double(pixels) / max(shown, 1)
        var set = self
        set.share = wanted < 0.9 ? max(wanted, 0.01) : nil
        return set
    }

    func image(_ file: String) -> Image? {
        switch source {
        case .catalog:
            return Image(AliveManifest.imageAsset(target: manifest.target ?? "", file: file))
        case .pack(let folder):
            if let resting { return file == manifest.base ? Image(platformImage: resting) : nil }
            guard let image = AliveImageCache.image(at: folder.appendingPathComponent(file), version: version, share: share) else {
                return nil
            }
            return Image(platformImage: image)
        }
    }

    /// Her base picture is there and is a picture: a file that is gone, cut short or no picture is a damaged pack, not a
    /// blank place where she should be. (Read from its header; the whole is decoded when it is drawn.)
    var hasBase: Bool {
        switch source {
        case .catalog: return AmikaArt.has(manifest.baseAsset)
        case .pack(let folder):
            guard let target = manifest.target, ArtPackFiles.store?.isWhole(target: target, name: manifest.base) == true,
                  let source = CGImageSourceCreateWithURL(folder.appendingPathComponent(manifest.base) as CFURL, nil),
                  let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = facts[kCGImagePropertyPixelWidth] as? Double else { return false }
            return width > 0
        }
    }

    /// The one still picture of this art for Safe Mode, decoded here and now, small (AliveManifest.stillShare). nil: it
    /// does not decode.
    func restingStill() -> AliveArtSet? {
        guard case .pack(let folder) = source else { return nil }
        var still = AliveArtSet(manifest: manifest.baseOnly, source: source, version: version)
        still.resting = AliveImageCache.smaller(folder.appendingPathComponent(manifest.base), share: manifest.stillShare())
        return still.resting == nil ? nil : still
    }

    /// The pack first (these targets best first, then any other target it keeps: the Watch keeps one), then the
    /// catalog. nil: none is here. A full-body target (tall, art/MANIFEST.md "Full body") is never the fallback
    /// for a bust; `strict` tries only `targets`.
    static func load(targets: [String], strict: Bool = false) -> AliveArtSet? {
        if let store = ArtPackFiles.store {
            let installed = store.installed()
            let kept = (installed?.targets.keys).map { Array($0).sorted() } ?? []
            let others = strict ? [] : kept.filter { !targets.contains($0) && !AliveArt.fullBodyTargets.contains($0) }
            for target in targets + others {
                guard let kept = store.manifest(target: target), let folder = store.folder(target: target) else { continue }
                #if os(watchOS)
                let manifest = kept.withoutVideoClips   // the Watch keeps PNG clips (step 7b)
                #else
                let manifest = kept
                #endif
                if !kept.skippedClips.isEmpty {
                    let names = kept.skippedClips.map(\.name).joined(separator: ", ")
                    AmikaLog.art.notice("art pack: \(kept.skippedClips.count, privacy: .public) clips this app has no name for, left out: \(names)")
                }
                let set = AliveArtSet(manifest: manifest, source: .pack(folder), version: installed?.version)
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

    /// Her whole painted body (a "phone-full" set), when the pack has one.
    static func loadWholeBody() -> AliveArtSet? {
        guard let set = load(targets: AliveArt.fullBodyTargets, strict: true), set.manifest.isFullBody else { return nil }
        return set
    }
}

/// Decoded pack images, by pack version and path: a face redraws 20 to 30 times a second and must not read files each time. At most
/// `capBytes` decoded, the least recently drawn going first (crash-audit item 12: watchOS has no memory warning, so a
/// large pack stayed decoded whole); clip frames go through AliveClipCache instead. Emptied on reload, on a memory
/// warning and when another pack's picture is asked for (the next draw decodes what it needs again).
@MainActor
enum AliveImageCache {
    #if os(watchOS)
    static let capBytes = 24 * 1024 * 1024
    #else
    static let capBytes = 96 * 1024 * 1024
    #endif
    private static var images = ByteLRU<String, AmikaPlatformImage>(capBytes: capBytes)

    private static var lastVersion: String?

    /// `version`: the pack's (AliveArtSet.version). `share`: decoded at that share of its size (AliveArtSet.decoded),
    /// nil whole.
    static func image(at url: URL, version: String?, share: Double? = nil) -> AmikaPlatformImage? {
        // A widget's process outlives a pack: the old one's pictures are never drawn again, so they give up their room.
        if version != lastVersion {
            clear()
            lastVersion = version
        }
        let key = "\(version ?? "")#\(url.path)#\(share ?? 1)"
        if let image = images.value(key) { return image }
        AliveMemoryWarning.watch()
        let decoded: AmikaPlatformImage? = if let share { smaller(url, share: share) } else {
            AmikaPlatformImage(contentsOfFile: url.path)
        }
        guard let image = decoded else { return nil }
        images.insert(key, image, bytes: decodedBytes(image))
        return image
    }

    /// The picture at `share` of its size, never decoded whole into this process's images.
    static func smaller(_ url: URL, share: Double) -> AmikaPlatformImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = facts[kCGImagePropertyPixelWidth] as? Double,
              let height = facts[kCGImagePropertyPixelHeight] as? Double else { return nil }
        let longest = max(1, (max(width, height) * share).rounded(.up))
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceShouldCacheImmediately: true,
                                        kCGImageSourceThumbnailMaxPixelSize: longest]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        #if canImport(UIKit)
        return UIImage(cgImage: image)
        #else
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        #endif
    }

    /// Its pixels at 4 bytes each.
    static func decodedBytes(_ image: AmikaPlatformImage) -> Int {
        #if canImport(UIKit)
        let scale = image.scale
        #else
        let scale: CGFloat = 1
        #endif
        let pixels = Double(image.size.width * scale) * Double(image.size.height * scale)
        return pixels.isFinite ? Int(min(max(pixels * 4, 0), 1e12)) : 0
    }

    /// How many images it holds (tests).
    static var count: Int { images.count }

    static func clear() { images.removeAll() }
}

/// On a memory warning (iPhone), her decoded art goes: the pack images and the playing clip's frames. Watched from
/// the first decode; watchOS and the Mac have no such notification here.
@MainActor
enum AliveMemoryWarning {
    private static var watching = false

    static func watch() {
        guard !watching else { return }
        watching = true
        #if canImport(UIKit) && !os(watchOS)
        _ = NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil,
                                                   queue: .main) { @Sendable _ in
            MainActor.assumeIsolated { clearAll() }
        }
        #endif
    }

    static func clearAll() {
        AliveImageCache.clear()
        AliveClipCache.clear()
    }
}

/// AliveArtLibrary's crash-shield hook: closures, so this file needs nothing of the apps (the Mac compiles it too).
struct ArtPackShield {
    let allows: @MainActor () -> Bool
    let begin: @MainActor () -> Void
    let end: @MainActor () -> Void
    /// In Safe Mode, with her pack's own guard still trusting it: one still picture may load (review-68).
    let still: @MainActor () -> Bool

    /// Both apps' hook: AppCrashShield's `allows`, and the still's own rule (AmikaCore CrashShield.allowsStill).
    init(allows: @escaping @MainActor () -> Bool, begin: @escaping @MainActor () -> Void,
         end: @escaping @MainActor () -> Void, still: @escaping @MainActor () -> Bool) {
        (self.allows, self.begin, self.end, self.still) = (allows, begin, end, still)
    }
}

/// The art the alive players draw on this device. Reloaded when a pack is committed or deleted.
@MainActor
@Observable
final class AliveArtLibrary {
    static let shared = AliveArtLibrary()

    private(set) var art: AliveArtSet?
    /// Her whole body (a "phone-full" set: iPhone and Mac), when the pack has one. The Watch keeps the bust.
    private(set) var fullBody: AliveArtSet?
    /// A pack is kept and nothing of it can be drawn: its files are gone, cut short or no pictures. (Also before the
    /// first unlock, when no file can be read: `recheck` in front.)
    private(set) var damaged = false

    /// crash-shield (AppCrashShield, set by the iPhone and Watch apps at launch; the Mac and the widgets leave it nil):
    /// whether her art pack may load (Safe Mode and its guard), and the guard's marker around each load, so a pack
    /// that crashes the app is set aside for the placeholder on this build (docs/briefs/crash-shield.md step 4).
    static var shield: ArtPackShield?

    private init() {
        let loaded = Self.loadGuarded()  // two plain assignments: @Observable's init accessors (re-review)
        art = loaded.0
        fullBody = loaded.1
        damaged = Self.isDamaged(loaded)
    }

    /// The app came to the front: a pack that could not be read is tried once more.
    func recheck() {
        if damaged { reload() }
    }

    private static func isDamaged(_ loaded: (AliveArtSet?, AliveArtSet?)) -> Bool {
        loaded.0 == nil && loaded.1 == nil && (shield?.allows() ?? true) && ArtPackFiles.store?.keepsPack == true
    }

    func reload() {
        AliveImageCache.clear()
        AliveClipCache.clear()
        let loaded = Self.loadGuarded()
        art = loaded.0
        fullBody = loaded.1
        damaged = Self.isDamaged(loaded)
    }

    private static func loadGuarded() -> (AliveArtSet?, AliveArtSet?) {
        guard let shield else { return (AliveArtSet.load(targets: AliveArt.targets), loadFullBody()) }
        let allowed = shield.allows()
        guard allowed || shield.still() else { return (nil, nil) }  // the placeholder
        shield.begin()
        defer { shield.end() }
        guard allowed else {
            // Safe Mode: one still of her, decoded inside the guard's marker. If this crashes, the guard sets the pack
            // aside and the next launch shows the glow.
            let bust = AliveArtSet.load(targets: AliveArt.targets)?.restingStill()
            return (bust, bust == nil ? AliveArtSet.loadWholeBody()?.restingStill() : nil)
        }
        return (AliveArtSet.load(targets: AliveArt.targets), loadFullBody())
    }

    private static func loadFullBody() -> AliveArtSet? {
        #if os(watchOS)
        return nil
        #else
        guard let set = AliveArtSet.loadWholeBody() else { return nil }
        FullBodySwitch.turnOnOnceForArt()
        return set
        #endif
    }
}

/// One alive frame of the art, scaled from canvas pixels to the view.
/// - Flat (a manifest without `groups`): base, then the patches (eyes, brows, the mouth with its cross-fade, blush);
///   breath and sway as transforms of the whole picture around the manifest's pivot, as before.
/// - Grouped (art/MANIFEST.md "Groups"): the body breathes and stays; back hair, head and front hair take their share
///   of the head's turn about the neck and its shift (AliveManifest.placement); the patches are drawn inside the head's
///   piece, so they move with it; the chin drops with the jaw (the head drawn lower under an elliptical mask); the
///   whole is clipped to the canvas.
struct AliveComposite: View {
    let art: AliveArtSet
    let frame: AliveFrame
    let size: CGFloat

    var body: some View {
        let manifest = art.manifest
        let k = size / CGFloat(manifest.canvas.width)
        let height = CGFloat(manifest.canvas.height) * k
        if let groups = manifest.drawnGroups {
            grouped(manifest, groups, k: k, height: height)
        } else {
            flat(manifest, k: k, height: height)
        }
    }

    @ViewBuilder
    private func piece(_ file: String, x: Double, y: Double, width: Double, height: Double, k: CGFloat) -> some View {
        if let image = art.image(file) {
            image.resizable().interpolation(.high)
                .frame(width: CGFloat(width) * k, height: CGFloat(height) * k)
                .offset(x: CGFloat(x) * k, y: CGFloat(y) * k)
        }
    }

    @ViewBuilder
    private func patches(_ manifest: AliveManifest, k: CGFloat) -> some View {
        ForEach(Array(manifest.drawnPatches(for: frame).enumerated()), id: \.offset) { _, drawn in
            if let file = drawn.patch.file {
                piece(file, x: drawn.patch.x, y: drawn.patch.y, width: drawn.patch.width, height: drawn.patch.height, k: k)
                    .opacity(drawn.opacity)
            }
        }
    }

    private func flat(_ manifest: AliveManifest, k: CGFloat, height: CGFloat) -> some View {
        let anchor = UnitPoint(x: manifest.anchor.x, y: manifest.anchor.y)
        return ZStack(alignment: .topLeading) {
            piece(manifest.base, x: 0, y: 0, width: manifest.canvas.width, height: manifest.canvas.height, k: k)
            patches(manifest, k: k)
        }
        .frame(width: size, height: height, alignment: .topLeading)
        .scaleEffect(frame.scale, anchor: anchor)
        .rotationEffect(.degrees(frame.swayDegrees), anchor: anchor)
        .offset(y: CGFloat(frame.bobY) * size / 100)
    }

    private func grouped(_ manifest: AliveManifest, _ groups: [AliveManifest.Group], k: CGFloat, height: CGFloat) -> some View {
        let canvas = CGSize(width: size, height: height)
        return ZStack(alignment: .topLeading) {
            ForEach(groups, id: \.name) { group in
                let place = manifest.placement(for: group, frame: frame)
                ZStack(alignment: .topLeading) {
                    if group.name == "body", let fullBody = manifest.fullBody {
                        torso(group, waist: fullBody.waistY, stretch: manifest.torsoStretch(frame), k: k, canvas: canvas)
                    } else {
                        piece(group.file, x: group.x, y: group.y, width: group.width, height: group.height, k: k)
                    }
                    if group.name == "head" {
                        jaw(manifest, group, k: k, canvas: canvas)
                        patches(manifest, k: k)
                    }
                }
                .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
                .scaleEffect(group.name == "body" && !manifest.isFullBody ? frame.scale : 1,
                             anchor: UnitPoint(x: manifest.anchor.x, y: manifest.anchor.y))
                .rotationEffect(.degrees(place.roll), anchor: UnitPoint(x: place.about.x / manifest.canvas.width,
                                                                         y: place.about.y / manifest.canvas.height))
                .offset(x: CGFloat(place.dx) * k, y: CGFloat(place.dy) * k)
            }
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
        .clipped()
        .offset(y: CGFloat(frame.bobY) * size / 100)
    }

    /// Her whole body's breath: below the waist as drawn, above it stretched upward about the waist line (the two
    /// halves meet at the waist, where the stretch is nothing).
    @ViewBuilder
    private func torso(_ body: AliveManifest.Group, waist: Double, stretch: Double, k: CGFloat, canvas: CGSize) -> some View {
        let waistY = CGFloat(waist) * k
        ZStack(alignment: .topLeading) {
            piece(body.file, x: body.x, y: body.y, width: body.width, height: body.height, k: k)
                .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
                .mask(alignment: .topLeading) {
                    Rectangle().frame(width: canvas.width, height: max(0, canvas.height - waistY)).offset(y: waistY)
                }
            piece(body.file, x: body.x, y: body.y, width: body.width, height: body.height, k: k)
                .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
                .scaleEffect(x: 1, y: CGFloat(stretch), anchor: UnitPoint(x: 0.5, y: waistY / max(canvas.height, 1)))
                .mask(alignment: .topLeading) {
                    // One point past the waist, so no hairline gap shows between the halves.
                    Rectangle().frame(width: canvas.width, height: waistY + 1)
                }
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
    }

    /// The chin dropped with the jaw: the head drawn `jawDrop` lower, seen through an ellipse that is solid at the
    /// chin's centre and clear at its edge (AliveManifest.jawShift is this, in numbers).
    @ViewBuilder
    private func jaw(_ manifest: AliveManifest, _ head: AliveManifest.Group, k: CGFloat, canvas: CGSize) -> some View {
        let drop = manifest.jawDrop(frame)
        if let jaw = manifest.head?.jaw, drop > 0.05 {
            ZStack(alignment: .topLeading) {
                piece(head.file, x: head.x, y: head.y + drop, width: head.width, height: head.height, k: k)
            }
            .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
            .mask(alignment: .topLeading) {
                EllipticalGradient(colors: [.black, .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                    .frame(width: CGFloat(2 * jaw.rx) * k, height: CGFloat(2 * jaw.ry) * k)
                    .offset(x: CGFloat(jaw.cx - jaw.rx) * k, y: CGFloat(jaw.cy - jaw.ry) * k)
            }
        }
    }
}
