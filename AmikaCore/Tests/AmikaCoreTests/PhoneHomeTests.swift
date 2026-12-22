import Foundation
import Testing
@testable import AmikaCore

// phone-amika (docs/briefs/phone-amika.md): Home with Amika as the screen.

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

@Suite struct PhoneHomeLayoutTests {
    /// The judge's phone: iPhone 17 Pro Max, 440 x 956 pt.
    @Test func sheFillsAtLeastSixTenthsOfTheProMaxWindow() {
        let stage = PhoneHomeLayout.stage(windowWidth: 440, windowHeight: 956, accessibilityText: false)
        #expect(stage.face / 956 >= 0.6)
        #expect(stage.overlays)
        // Wider than the screen, cropped at the sides only: a face (0.19 to 0.81 of the square) stays whole.
        let visible = PhoneHomeLayout.visibleWidthShare(face: stage.face, windowWidth: 440)
        #expect((1 - visible) / 2 < 0.19)
    }

    @Test func everyIPhoneInPortraitGetsSixTenths() {
        // SE, mini, 17, 17 Pro, Air, 17 Pro Max (points).
        for (w, h) in [(375.0, 667.0), (375, 812), (393, 852), (402, 874), (420, 912), (440, 956)] {
            let stage = PhoneHomeLayout.stage(windowWidth: w, windowHeight: h, accessibilityText: false)
            #expect(stage.face / h >= 0.6, "\(w)x\(h)")
            #expect(stage.face <= w * PhoneHomeLayout.maxWidthMultiple)
        }
    }

    /// Her light has faded to nothing where its own square ends, for every size Home draws her at, so no edge of it can
    /// show; and it is wider than her whole figure, whose frame used to cut it (Stability 50974316515).
    @Test func herLightFadesToNothingInsideItsOwnFrame() {
        for (w, h) in [(375.0, 667.0), (375, 812), (393, 852), (402, 874), (420, 912), (440, 956), (956, 440)] {
            var sizes = [false, true].map { PhoneHomeLayout.stage(windowWidth: w, windowHeight: h, accessibilityText: $0).face }
            for aspect in [0.36, 0.5, 0.75] {
                for space in [0.3, 0.5, 0.75] {  // between the greeting and the message bar
                    let plan = PhoneHomeLayout.fullBodyPlan(width: w, height: h * space, aspect: aspect)
                    #expect(Palette.glowRadius(size: plan.figureHeight) > plan.figureWidth / 2)
                    if aspect <= 0.5 {
                        // At her own frame's side it still shines: cut there, it is a box.
                        #expect(Palette.glowAlpha(at: plan.figureWidth / 2, radius: Palette.glowRadius(size: plan.figureHeight)) > 0.1)
                    }
                    sizes.append(plan.figureHeight)
                }
            }
            for size in sizes {
                let radius = Palette.glowRadius(size: size)
                #expect(Palette.glowAlpha(at: radius, radius: radius) == 0, "\(size) at \(w)x\(h)")
                #expect(Palette.glowAlpha(at: radius * 0.98, radius: radius) < 0.01)
                #expect(Palette.glowAlpha(at: 0, radius: radius) == Palette.stageGlowAlpha)
            }
        }
    }

    @Test func wordsStartBelowHerChin() {
        let stage = PhoneHomeLayout.stage(windowWidth: 440, windowHeight: 956, accessibilityText: false)
        // The words' top edge, from her square's top: at or below the chin (0.88) and the hair's end (0.90).
        let wordsTop = (stage.face - stage.wordsOverlap) / stage.face
        #expect(wordsTop >= 0.88)
        #expect(stage.wordsOverlap > 0)
    }

    @Test func landscapeIsBoundByHeight() {
        let stage = PhoneHomeLayout.stage(windowWidth: 956, windowHeight: 440, accessibilityText: false)
        #expect(abs(stage.face - 440 * PhoneHomeLayout.faceShare) < 0.001)
    }

    @Test func atAccessibilitySizesSheShrinksAndWordsStackBelowHer() {
        let normal = PhoneHomeLayout.stage(windowWidth: 440, windowHeight: 956, accessibilityText: false)
        let large = PhoneHomeLayout.stage(windowWidth: 440, windowHeight: 956, accessibilityText: true)
        #expect(large.face < normal.face)
        #expect(large.face <= 440 - 2 * AmikaSpacing.phonePadding)  // never cropped
        #expect(!large.overlays)
        #expect(large.wordsOverlap == 0)
    }

    @Test func neverBelowTheMinimum() {
        let tiny = PhoneHomeLayout.stage(windowWidth: 100, windowHeight: 100, accessibilityText: true)
        #expect(tiny.face == PhoneHomeLayout.minFace)
    }
}

@Suite struct PhoneHomeLinesTests {
    @Test func hisAndHerLastLinesOldestFirst() {
        let chat = [
            HomeLine(fromAmika: false, text: "first", at: t0),
            HomeLine(fromAmika: true, text: "hello", at: t0.addingTimeInterval(1)),
            HomeLine(fromAmika: false, text: "Are you there?", at: t0.addingTimeInterval(2)),
            HomeLine(fromAmika: true, text: "I'm here.", at: t0.addingTimeInterval(3)),
        ]
        let lines = PhoneHomeLines.last(chat: chat)
        #expect(lines.map(\.text) == ["Are you there?", "I'm here."])
    }

    @Test func aNewerLookIsHerLine() {
        let chat = [HomeLine(fromAmika: true, text: "old", at: t0)]
        let look = HomeLine(fromAmika: true, text: "A cup of tea on a desk", at: t0.addingTimeInterval(5))
        #expect(PhoneHomeLines.last(chat: chat, look: look).map(\.text) == ["A cup of tea on a desk"])
        let older = HomeLine(fromAmika: true, text: "older look", at: t0.addingTimeInterval(-5))
        #expect(PhoneHomeLines.last(chat: chat, look: older).map(\.text) == ["old"])
    }

    @Test func emptyChatHasNoLinesAndBlankLinesAreSkipped() {
        #expect(PhoneHomeLines.last(chat: []).isEmpty)
        let chat = [HomeLine(fromAmika: true, text: "  ", at: t0), HomeLine(fromAmika: false, text: "\n", at: t0)]
        #expect(PhoneHomeLines.last(chat: chat).isEmpty)
    }
}

@Suite struct PhoneHomeOrderTests {
    @Test func voiceOverReadsHerStateLineTalkLookThenChat() {
        let order = PhoneHomeOrder.allCases.sorted { $0.priority > $1.priority }
        #expect(Array(order.prefix(6)) == [.face, .herLine, .hisLine, .talk, .look, .chatHistory])
        #expect(Set(PhoneHomeOrder.allCases.map(\.priority)).count == PhoneHomeOrder.allCases.count)
    }
}

@Suite struct LookWithMeTests {
    @Test func openLookAnswerClose() {
        var look = LookWithMe()
        #expect(!look.isOpen && !look.canLook)
        let early = look.startLook()
        #expect(!early)
        look.open()
        #expect(look.previewRuns && look.canLook)
        let started = look.startLook()
        #expect(started)
        #expect(look.phase == .looking && !look.previewRuns)
        let second = look.startLook()
        #expect(!second)  // one shot at a time
        look.finish(answer: "A plant")
        #expect(look.answer == "A plant" && look.previewRuns)
        let again = look.startLook()
        #expect(again)  // look again from the answer
        look.close()
        #expect(!look.isOpen)
    }

    @Test func closedWhileLookingStaysClosed() {
        var look = LookWithMe()
        look.open()
        _ = look.startLook()
        look.close()
        look.finish(answer: "late")
        #expect(look.phase == .closed)
    }

    @Test func flipsCameraButNotMidShot() {
        var look = LookWithMe()
        #expect(look.side == .back)
        look.flip()
        #expect(look.side == .front)
        look.open()
        _ = look.startLook()
        look.flip()
        #expect(look.side == .front)
        #expect(LookWithMe.flipTitle(.back) == "Use front camera")
        #expect(LookWithMe.previewLabel(.front) == "Front camera preview")
    }

    @Test func holdOnHerStartsTalkOnlyWhenTalkCould() {
        var talk = PhoneTalk()
        #expect(talk.startsOnHold)
        _ = talk.tap()
        #expect(!talk.startsOnHold)  // listening: a hold must not cancel it
        talk.micFailed(denied: false)
        #expect(talk.startsOnHold)
    }
}

@Suite("Home: her 3D body sits above her words")
struct PhoneHome3DBodyTests {
    @Test(arguments: [0.9, 1.45, 1.6, 2.0])
    func herFeetEndAboveWhereTheWordsStart(height: Double) {
        let (visible, aim) = PhoneHomeLayout.body3DCamera(bodyHeight: height)
        // The camera sees `visible` metres, centred `aim` below her middle: her top and feet as shares of the square.
        let center = 0.0, cameraCenter = center - aim
        let top = 0.5 - (center + height / 2 - cameraCenter) / visible
        let feet = 0.5 + (cameraCenter - (center - height / 2)) / visible
        #expect(abs(top - PhoneHomeLayout.body3DTop) < 1e-9)
        #expect(abs(feet - PhoneHomeLayout.body3DBottom) < 1e-9)
        #expect(feet < PhoneHomeLayout.wordsStart)
        #expect(top > 0)
    }
}

/// Her whole figure on Home with the full body (the lead's round of 2026-12-19): head to shoes between the greeting and
/// the message bar, her words beside or above her, never over her. Spaces are the greeting-to-bar band, points.
@Suite struct PhoneHomeFullBodyTests {
    /// iPhone 17 Pro Max and iPhone SE: their band between greeting and bar (about), and figures from tall and narrow
    /// to wide.
    static let bands: [(name: String, width: Double, height: Double)] = [("17 Pro Max", 440, 640), ("SE", 375, 420)]

    @Test func herWholeFigureFitsTheBandWithItsMarginAndHerWordsNeverCoverHer() {
        for band in Self.bands {
            for aspect in [0.3, 0.42, 0.6, 1.0] {
                let plan = PhoneHomeLayout.fullBodyPlan(width: band.width, height: band.height, aspect: aspect)
                let room = band.width - 2 * AmikaSpacing.phonePadding
                // Her figure keeps its shape and fits: within the screen's padding, and the band less the words above her.
                #expect(abs(plan.figureWidth / plan.figureHeight - aspect) < 1e-9, "\(band.name) \(aspect)")
                #expect(plan.figureWidth <= room + 1e-9)
                #expect(plan.aboveHeight + plan.figureHeight + 2 * PhoneHomeLayout.fullBodyMargin <= band.height + 1e-9)
                if plan.beside {
                    // Beside: the column and her side by side within the padding, never overlapping.
                    #expect(plan.besideWidth >= PhoneHomeLayout.besideMinWidth)
                    #expect(plan.figureWidth + AmikaSpacing.s + plan.besideWidth <= room + 1e-9)
                    #expect(plan.aboveHeight == 0)
                } else {
                    #expect(plan.aboveHeight > 0 && plan.aboveHeight <= band.height * PhoneHomeLayout.aboveShare)
                }
            }
        }
    }

    @Test func aNarrowFigureGetsHerWordsBesideHerAndAWideOneAbove() {
        let narrow = PhoneHomeLayout.fullBodyPlan(width: 440, height: 640, aspect: 0.3)
        #expect(narrow.beside && narrow.figureHeight == 640 - 2 * PhoneHomeLayout.fullBodyMargin)
        let wide = PhoneHomeLayout.fullBodyPlan(width: 375, height: 420, aspect: 0.6)
        #expect(!wide.beside && wide.aboveHeight == 126)
        // Wider than the screen allows: as wide as the room, shorter.
        let fit = PhoneHomeLayout.fullBodyFit(width: 375, height: 900, aspect: 1)
        #expect(fit.w == 335 && fit.h == 335)
    }
}
