// Her in a square, alive, for every app; her colours; and what the asset catalog holds. Nothing here or anywhere draws
// a character of our own (docs/briefs/one-look.md, .github/scripts/lint_one_look.py).
import SwiftUI
import os
#if canImport(UIKit)
import UIKit
#endif
import AmikaCore

/// Amika's accents, from AmikaCore PetPalette.
enum AmikaColor {
    static let pink = Color(amikaHex: PetPalette.pink)
    static let gear = Color(amikaHex: PetPalette.gear)
}

extension Color {
    /// "#RRGGBB". Named apart from the Watch's own `Color(hex:)` so both can live in one target.
    init(amikaHex hex: String) {
        let value = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}

/// Her in a square, alive: her art pack, else the placeholder (HerLookSource, Shared/HerLook.swift).
struct AmikaAvatar: View {
    let state: PetState
    var size: CGFloat = 120
    var surface: HerSurface = .here
    /// The Lab's own director, whose frames it counts.
    var box: AliveDirectorBox?

    var body: some View {
        if let art = HerLookSource.now(on: surface).square {
            AliveSpritePlayer(state: state, size: size, art: art, square: true, box: box)
        } else {
            HerPlaceholder(state: state, width: size, height: size, box: box)
        }
    }
}

enum AmikaArt {
    /// What the catalog was found to hold, by name: the catalog never changes while the app runs.
    private static let known = OSAllocatedUnfairLock(initialState: [String: Bool]())

    /// True when the app's asset catalog has this image (none ship yet: generated art comes from another session).
    static func has(_ name: String) -> Bool {
        #if canImport(UIKit)
        if let found = known.withLock({ $0[name] }) { return found }
        let found = UIImage(named: name) != nil
        known.withLock { $0[name] = found }
        return found
        #else
        return false
        #endif
    }
}
