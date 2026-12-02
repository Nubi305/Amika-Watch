import Foundation
import Testing
@testable import AmikaCore

@Suite("Design tokens: palette contrast, type, spacing, motion, haptics")
struct DesignTokensTests {
    @Test func contrastRatioMatchesWCAGReferenceValues() {
        #expect(abs(Contrast.ratio(RGB("#000000"), RGB("#FFFFFF")) - 21) < 0.001)
        #expect(abs(Contrast.ratio(RGB("#777777"), RGB("#FFFFFF")) - 4.48) < 0.01)  // the classic just-fails gray
        #expect(Contrast.ratio(RGB("#FFFFFF"), RGB("#FFFFFF")) == 1)
        #expect(Contrast.ratio(Brand.pink, RGB("#FFFFFF")) == Contrast.ratio(RGB("#FFFFFF"), Brand.pink))  // symmetric
        // The CI audit's own finding: Amika pink as text on white fails; deep rose passes.
        #expect(!Contrast.passesAA(Brand.pink, on: RGB("#FFFFFF")))
        #expect(Contrast.passesAA(Brand.rose, on: RGB("#FFFFFF")))
        #expect(!Contrast.passesAA(RGB("#949494"), on: RGB("#FFFFFF"), large: false))
        #expect(Contrast.passesAA(RGB("#949494"), on: RGB("#FFFFFF"), large: true))
    }

    /// Review r2 B3: the iPhone Home rows CI's dark audit flagged ("Bridge offline - Check PC is on", "No digest yet",
    /// "Nothing to approve", "No jobs running") draw palette colours on the opaque palette surface: Banner title =
    /// text, Banner message = textSecondary (Shared/AmikaComponents.swift Banner), helpers buttons = text
    /// (AmikaCardButtonStyle). Each passes 4.5:1 in every theme, dark included, with no system colour involved.
    @Test func homeBannerAndHelperButtonsPassAAInEveryPhoneTheme() {
        for theme in AmikaTheme.allCases {
            for scheme in [Scheme.light, .dark] {
                let p = AmikaPalette.phone(theme, scheme)
                for (what, text) in [("Banner title / helper button", p.text), ("Banner message", p.textSecondary)] {
                    let ratio = Contrast.ratio(text, p.surface)
                    #expect(ratio >= 4.5, "\(theme) \(scheme) \(what): \(ratio)")
                }
            }
        }
        // The blush dark theme the audit ran in: white on #24141C and #AEAEB2 on #24141C.
        let dark = AmikaPalette.phone(.pink, .dark)
        #expect(Contrast.ratio(dark.text, dark.surface) > 15)
        #expect(Contrast.ratio(dark.textSecondary, dark.surface) > 7)
    }

    @Test func hexRoundTripsAndBlends() {
        #expect(RGB("#FF6FAE").hex == "#FF6FAE" && RGB("b3125a").hex == "#B3125A")
        #expect(RGB("#FFFFFF").over(RGB("#000000"), alpha: 0.5).hex == "#808080")
        #expect(Brand.pink.over(RGB("#123456"), alpha: 1) == Brand.pink && Brand.pink.over(RGB("#123456"), alpha: 0) == RGB("#123456"))
    }

    /// Spec 16.9 + 19.1: every text colour, on every background it can sit on, in every palette, passes WCAG AA
    /// for body text (4.5:1) — so it passes for large text too.
    @Test(arguments: AmikaPalette.all.map(\.name))
    func everyTextColourPassesAAOnEveryBackground(_ name: String) {
        let palette = AmikaPalette.all.first { $0.name == name }!.palette
        // 29 per palette, 203 in all (docs/DESIGN.md quotes this number).
        #expect(palette.contrastPairs.count == 29)
        for pair in palette.contrastPairs {
            let ratio = Contrast.ratio(pair.text, pair.background)
            #expect(ratio >= 4.5, "\(name): \(pair.name) \(pair.text) on \(pair.background) = \(ratio)")
        }
    }

    /// The proof covers what it claims: every text colour on both grounds, and the Talk button's label.
    @Test func contrastPairsCoverEveryTextColour() {
        for (name, palette) in AmikaPalette.all {
            let names = Set(palette.contrastPairs.map(\.name))
            for text in palette.textColors {
                #expect(names.contains("\(text.name) on background") && names.contains("\(text.name) on surface"), "\(name) \(text.name)")
            }
            #expect(names.contains("onAccent on accentFill"))
            // Review #3: the bubble timestamp, the neutral/accent chips and the stage caption.
            for drawn in ["textSecondary on accent wash over background", "textSecondary on its chip over surface",
                          "accentText on its chip over surface", "textSecondary on stage glow over background",
                          "textSecondary on stage glow over surface"] {
                #expect(names.contains(drawn), "\(name) \(drawn)")
            }
        }
        #expect(AmikaPalette.all.reduce(0) { $0 + $1.palette.contrastPairs.count } == 203)
    }

    @Test func watchPaletteFollowsSpec19_1() {
        let w = AmikaPalette.watch
        #expect(w.background == RGB("#000000") && w.accentFill == RGB("#FF6FAE") && w.text == RGB("#FFFFFF"))
        #expect(w.danger == RGB("#FF453A") && w.warning == RGB("#FFD60A") && w.success == RGB("#30D158"))
        // Deviation (docs/DESIGN.md): spec 19.1's gray #8E8E93 fails AA on the pink wash, so the Watch uses #AEAEB2.
        let wash = w.accentFill.over(w.surface, alpha: w.chipTintAlpha)
        #expect(!Contrast.passesAA(Brand.gray, on: wash))
        #expect(w.textSecondary == RGB("#AEAEB2") && Contrast.passesAA(w.textSecondary, on: wash))
        // The digest pills keep spec 19.1's colours, and those pass on the Watch's black.
        for urgency in Urgency.allCases {
            #expect(Contrast.passesAA(RGB(DigestText.pill(urgency).colorHex), on: w.background))
        }
    }

    @Test func themes() {
        #expect(AmikaTheme.allCases.map(\.title) == ["Amika Pink", "Dark", "Light"])
        #expect(AmikaTheme.pink.forcedScheme == nil && AmikaTheme.dark.forcedScheme == .dark)
        // A forced theme ignores the system scheme.
        #expect(AmikaPalette.phone(.dark, .light) == AmikaPalette.phone(.dark, .dark))
        #expect(AmikaPalette.phone(.light, .dark) == AmikaPalette.phone(.light, .light))
        // Amika Pink is blush-tinted, the others neutral; light mode uses deep rose as text.
        #expect(AmikaPalette.phone(.pink, .light).background != AmikaPalette.phone(.light, .light).background)
        #expect(AmikaPalette.phone(.pink, .light).accentText == Brand.rose && AmikaPalette.phone(.pink, .dark).accentText == Brand.pink)
        #expect(AmikaTheme(rawValue: "pink") == .pink && AmikaTheme(rawValue: "neon") == nil)
    }

    @Test func typeScaleFollowsSpec19_1() {
        #expect(AmikaType.watchTime.size == 48 && AmikaType.watchTime.weight == .bold)
        #expect(AmikaType.watchAmika.size == 14 && AmikaType.watchDigestName.size == 15 && AmikaType.watchDigestName.weight == .semibold)
        #expect(AmikaType.watchSnippet.size == 13 && AmikaType.phoneTime.size == 36 && AmikaType.phoneBody.size == 17)
        #expect(AmikaType.phoneTime.isLarge && !AmikaType.phoneBody.isLarge && !AmikaType.watchSnippet.isLarge)
        #expect(TypeToken(size: 14, weight: .bold, relativeTo: .body).isLarge)
    }

    @Test func spacingAndTargets() {
        #expect(AmikaSpacing.watchPadding == 8 && AmikaSpacing.watchSection == 12 && AmikaSpacing.minTap == 44)
        #expect(AmikaSpacing.watchPrimaryTap >= AmikaSpacing.minTap)
        let grid = [AmikaSpacing.xs, AmikaSpacing.s, AmikaSpacing.m, AmikaSpacing.l, AmikaSpacing.xl, AmikaSpacing.xxl]
        #expect(grid.allSatisfy { $0.truncatingRemainder(dividingBy: 4) == 0 } && grid == grid.sorted())
        #expect(AmikaRadius.chip < AmikaRadius.watchCard && AmikaRadius.card < AmikaRadius.stage)
    }

    @Test func motionHonoursReduceMotion() {
        #expect(AmikaMotion.breathe.duration == 2 && AmikaMotion.breatheScale == 1.03 && AmikaMotion.breathe.curve == .easeInOut)
        #expect(AmikaMotion.blink.duration == 0.1 && AmikaMotion.blinkEvery == 4 && AmikaMotion.talkSwap.duration == 0.3)
        // Loops stop under Reduce Motion; one-shot transitions become a short linear fade.
        for loop in [AmikaMotion.breathe, AmikaMotion.blink, AmikaMotion.talkSwap, AmikaMotion.shimmer] {
            #expect(loop.resolved(reduceMotion: true) == nil && loop.resolved(reduceMotion: false) == loop)
        }
        let appear = AmikaMotion.appear.resolved(reduceMotion: true)
        #expect(appear?.curve == .linear && appear!.duration <= 0.2 && appear?.repeats == false)
    }

    @Test func hapticMapFollowsSpec19_2() {
        #expect(DesignHaptic.hourly.watch == "notification" && DesignHaptic.sent.watch == "success")
        #expect(DesignHaptic.error.watch == "failure" && DesignHaptic.lookSuccess.watch == "success")
        // Spec 19.2's names; the Watch player (WatchSystem.swift) plays "alert" as WKHapticType.retry.
        #expect(DesignHaptic.needsReply.watch == "alert" && DesignHaptic.talkStart.watch == "click")
        // Same answer as M3's HapticEvent wherever both name the event.
        let shared: [(DesignHaptic, HapticEvent)] = [(.hourly, .hourly), (.needsReply, .newNeedsReply), (.sent, .sent),
                                                     (.error, .error), (.talkStart, .talkStart), (.lookSuccess, .lookSuccess)]
        for (design, m3) in shared { #expect(design.watch == m3.kind.rawValue, "\(design)") }
        let known: Set = ["notification", "alert", "success", "failure", "start", "stop", "click", "directionUp", "directionDown"]
        #expect(DesignHaptic.allCases.allSatisfy { known.contains($0.watch) && !$0.phone.isEmpty })
    }

    @Test func symbolsFollowSpec19_1() {
        #expect(AmikaSymbol.talk == "mic.fill" && AmikaSymbol.digest == "envelope.fill" && AmikaSymbol.look == "eye.fill")
        #expect(AmikaSymbol.settings == "gearshape.fill" && AmikaSymbol.done == "checkmark.circle.fill")
        #expect(AmikaSymbol.needsReply == DigestText.pill(.needsReply).symbol)
    }
}
