import Foundation

// Her look, picked in one place for every surface (docs/briefs/one-look.md; the user, 2026-12-22). Only her approved
// art shows: her imported 3D model, else her imported art pack, else a neutral placeholder that is not a character.
// The apps' one caller is HerLookSource (Shared/HerLook.swift); no view decides for itself.

/// Every place that shows her.
public enum HerSurface: String, CaseIterable, Codable, Sendable {
    /// iPhone Home.
    case home
    /// First-run's welcome.
    case welcome
    /// Her floating window (Picture in Picture).
    case floatWindow = "float_window"
    /// The picture on her notifications.
    case notification
    /// iPhone widgets, Home Screen and Lock Screen.
    case widget
    /// Live Activity: Lock Screen, StandBy, Dynamic Island.
    case liveActivity = "live_activity"
    case watch
    case complication
    case mac

    /// RealityKit can draw her live here. The float window and notifications are made of still pictures, widget
    /// extensions cannot run RealityKit, and the 3D model stays on the iPhone.
    public var drawsLive3D: Bool { self == .home || self == .welcome }

    /// It draws one still at a time, in a process with little memory: her pictures are decoded at the size drawn.
    public var isStill: Bool { self == .widget || self == .liveActivity || self == .complication }

    public var title: String {
        switch self {
        case .home: "Home"
        case .welcome: "Welcome"
        case .floatWindow: "Floating window"
        case .notification: "Notifications"
        case .widget: "Widgets"
        case .liveActivity: "Live Activity"
        case .watch: "Watch"
        case .complication: "Watch complication"
        case .mac: "Mac"
        }
    }
}

public enum HerLook: String, Codable, Sendable, Equatable {
    case model3D = "model_3d"
    case artPack = "art_pack"
    /// A soft glow in her colour: no face, no body.
    case placeholder

    /// What this device has of hers.
    public struct Kept: Sendable, Equatable {
        /// Her 3D model was imported, and it may load (not set aside by Safe Mode or its crash guard).
        public var model3D: Bool
        /// Her art pack is here and it can be drawn.
        public var artPack: Bool

        public init(model3D: Bool, artPack: Bool) {
            self.model3D = model3D
            self.artPack = artPack
        }
    }

    /// The one choice.
    public static func pick(_ kept: Kept, on surface: HerSurface) -> HerLook {
        if kept.model3D, surface.drawsLive3D { return .model3D }
        return kept.artPack ? .artPack : .placeholder
    }

    /// Whether the widgets, Live Activity and complication can read what the app keeps. They need the App Group
    /// themselves: the app having it says nothing about them. `stamp`: the app's Info.plist AmikaExtensionAppGroup,
    /// "NO" when testflight.yml stripped the group from the extensions of this build.
    public static func extensionsShare(appHasGroup: Bool, stamp: String?) -> Bool {
        appHasGroup && stamp?.uppercased() != "NO"
    }

    /// "3D model", "Art pack 1a2b3c4d", "Not imported": Settings and the checkup. A pack's version is a long hash:
    /// its first eight characters tell two packs apart.
    public func line(packVersion: String? = nil) -> String {
        switch self {
        case .model3D: "3D model"
        case .artPack: packVersion.map { "Art pack \($0.prefix(8))" } ?? "Art pack"
        case .placeholder: "Not imported"
        }
    }
}

public enum HerLookText {
    public static let bringIn = "Bring her look in"
    public static let importArt = "Import Her Art"
    public static let import3D = "Import Her 3D Model"
    /// The placeholder's VoiceOver value.
    public static let notImported = "Her look is not imported yet"

    /// VoiceOver's words when it is imported and set aside after a crash, over the one still picture of her that Safe
    /// Mode shows, or over the glow when even that may not load. Safe Mode's banner says the same.
    public static let resting = "Her art is resting while Amika recovers"

    /// An art pack is kept, but it cannot be read any more: never "not imported".
    public static let damaged = "Her art on this device is damaged. Import it again."

    /// The glow's VoiceOver value in a widget, a Live Activity or a complication, only as much as its process knows.
    /// Without the App Group it cannot see whether anything was imported. With it, no art pack is there to read (her
    /// 3D model, if that is what Home shows, cannot be drawn there).
    /// `damaged`: a pack is there and cannot be read.
    public static func still(sharesAppGroup: Bool, damaged: Bool = false) -> String {
        guard sharesAppGroup else { return "This build can't show her look here" }
        return damaged ? Self.damaged : "Her art pack is not imported yet"
    }

    /// Settings, under "Her look", when Home shows her and the extensions can't.
    public static let extensionsCannotShow = "Widgets, the Lock Screen, the Dynamic Island and the Watch face can't show her in this build. It was made without their App Group, so they can't read her art. To fix it, turn on App Groups for the widgets' and the watch face's identifiers in the Apple developer portal, then install a new build."
}

extension AliveManifest {
    /// What a small square place shows of a whole-body canvas: her head and shoulders (hair top to waist, no wider
    /// than the canvas), so she is not a speck in a widget. nil for a bust: its whole canvas is shown.
    public var headSquare: VRect? {
        guard let fullBody else { return nil }
        let top = fullBody.headTopY
        let side = min(canvas.width, (fullBody.waistY - top) * 1.1)
        let centre = head?.pivot.x ?? canvas.width / 2
        let x = min(max(0, centre - side / 2), canvas.width - side)
        // A little room above her hair, for her breath and nods.
        return VRect(x: x, y: max(0, top - side * 0.06), width: side, height: side)
    }

    /// Only the base picture, which alone is a valid still of her (art/MANIFEST.md): no parts, patches or clips to read.
    /// What Safe Mode shows.
    public var baseOnly: AliveManifest {
        var still = self
        (still.groups, still.body, still.clips, still.sequences, still.emotions) = (nil, nil, nil, nil, nil)
        still.layers = [:]
        still.feelings = nil
        return still
    }

    /// The share of its size the base is decoded at for that still: `pixels` across her head and shoulders, and never
    /// more than `longest` on the picture's longer side, however large the pack.
    public func stillShare(pixels: Double = 512, longest: Double = 1024) -> Double {
        let shown = max(headSquare?.width ?? canvas.width, 1)
        return min(1, max(0.01, min(pixels / shown, longest / max(canvas.width, canvas.height, 1))))
    }
}
