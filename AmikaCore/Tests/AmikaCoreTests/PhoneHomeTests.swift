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

// app-pro step 1 (docs/briefs/app-pro.md): Home is her. The rules behind "her face stays on screen while they talk".
@Suite("app-pro: her page keeps her face on screen whatever her words need")
struct PhoneHomePageTests {
    /// Every iPhone in portrait (points), and the room her page has: at rest, with the keyboard up, and with the
    /// keyboard up at the largest text (a taller bar).
    static let windows: [(Double, Double)] = [(375, 667), (375, 812), (393, 852), (402, 874), (420, 912), (440, 956)]
    static func rooms(_ h: Double) -> [Double] { [h - 210, h - 420, h - 520].filter { $0 > 0 } }

    @Test("She keeps her floor whatever her words need: the crisis card, the largest text, the keyboard up")
    func sheKeepsHerFloor() {
        for (_, h) in Self.windows {
            for room in Self.rooms(h) {
                for words in [0.0, 60, 130, 400, 900, 4000] {
                    let page = PhoneHomeLayout.page(height: room, words: words)
                    let floor = min(room, max(PhoneHomeLayout.figureFloor, room * PhoneHomeLayout.figureFloorShare))
                    #expect(page.figure >= floor - 0.001, "room \(room) words \(words)")
                    #expect(page.words <= words + 0.001)
                    #expect(page.words >= 0)
                    #expect(abs(page.figure + page.words - room) < 0.001)  // nothing of the first screen is lost
                }
            }
        }
    }

    @Test("Short words get all the height they need; long ones get what her floor leaves, and scroll there")
    func wordsGetWhatTheyNeedUpToHerFloor() {
        let short = PhoneHomeLayout.page(height: 690, words: 130)
        #expect(short.words == 130 && short.figure == 560 && !short.close)
        let long = PhoneHomeLayout.page(height: 690, words: 2000)
        #expect(long.figure == max(PhoneHomeLayout.figureFloor, 690 * PhoneHomeLayout.figureFloorShare))
        #expect(long.words == 690 - long.figure)
        #expect(!long.close)  // at rest her whole figure still shows in her floor
        #expect(PhoneHomeLayout.page(height: 690, words: 2000, tight: true).close)  // with the card up: her head and shoulders
        #expect(PhoneHomeLayout.page(height: 420, words: 130, tight: true).close)   // with the keyboard up too
        #expect(!PhoneHomeLayout.page(height: 420, words: 130).close)
        #expect(PhoneHomeLayout.page(height: 300, words: 130).close)  // a slot too short for her whole figure
        // The greeting above her takes its height from the room first.
        let withHeader = PhoneHomeLayout.page(height: 690, header: 60, words: 130)
        #expect(withHeader.figure == 500 && withHeader.words == 130)
        // A page with no room at all gives her what there is and never a negative band.
        let none = PhoneHomeLayout.page(height: 100, header: 0, words: 300)
        #expect(none.figure == 100 && none.words == 0)
        #expect(PhoneHomeLayout.page(height: 0, words: 300) == PhoneHomeLayout.Page(figure: 0, words: 0, close: true))
    }

    @Test("Her head is never smaller than a finger's width in her slot, close or whole, on every iPhone")
    func herHeadIsNeverASpeck() {
        for (w, h) in Self.windows {
            for room in Self.rooms(h) {
                for words in [0.0, 130, 900] {
                    for aspect in [0.3, 0.4, 0.5, 0.75] {
                        for tight in [false, true] {
                        let page = PhoneHomeLayout.page(height: room, words: words, tight: tight)
                        let head = PhoneHomeLayout.head(slot: page.figure, width: w, aspect: aspect, close: page.close)
                        if page.close {
                            // A close slot shows her from her hair to her chest: her head is about half of it.
                            #expect(abs(head.drawn * PhoneHomeLayout.closeShare - page.figure) < 0.001)
                            #expect(head.headHeight <= page.figure)  // her head is inside what is shown
                        } else {
                            #expect(head.drawn <= page.figure)  // her whole figure fits her slot
                        }
                        if page.figure >= PhoneHomeLayout.figureFloor {
                            #expect(head.headHeight >= 44, "window \(w)x\(h) room \(room) words \(words) aspect \(aspect): \(head.headHeight)")
                        }
                        #expect(head.headWidth <= w)
                        }
                    }
                }
            }
        }
    }

    @Test("Her square is the stage's at rest and never past her slot; words over her start below her chin")
    func herSquareFitsHerSlot() {
        let stage = PhoneHomeLayout.stage(windowWidth: 440, windowHeight: 956, accessibilityText: false)
        // At rest on the judge's phone with two short lines she is still at least 0.6 of the window.
        let rest = PhoneHomeLayout.page(height: 690, words: 130)
        #expect(PhoneHomeLayout.square(stage: stage, slot: rest.figure) / 956 >= 0.6)
        // With the keyboard up she shrinks to her slot; her chin (0.88 of her square) stays above her words.
        let typing = PhoneHomeLayout.page(height: 420, words: 130)
        let side = PhoneHomeLayout.square(stage: stage, slot: typing.figure)
        #expect(side * 0.88 <= typing.figure)
        #expect(side * PhoneHomeLayout.wordsStart <= typing.figure + 0.001)
        // At the accessibility sizes nothing lies over her: her square is inside her slot.
        let large = PhoneHomeLayout.stage(windowWidth: 440, windowHeight: 956, accessibilityText: true)
        let slot = PhoneHomeLayout.page(height: 348, words: 3000)
        #expect(PhoneHomeLayout.square(stage: large, slot: slot.figure) <= slot.figure)
        #expect(PhoneHomeLayout.square(stage: large, slot: slot.figure) >= 100)
    }
}

@Suite("app-pro: nothing dead on the tab bar")
struct PhoneTabsTests {
    @Test("a phone with no Mac has Amika, Chat and Settings; Digest comes with mail or Demo Mode; Camera is never a tab")
    func tabs() {
        #expect(!PhoneTabs.showsDigest(macSetUp: false, demoMode: false, hasRealDigest: false))
        #expect(PhoneTabs.showsDigest(macSetUp: true, demoMode: false, hasRealDigest: false))
        #expect(PhoneTabs.showsDigest(macSetUp: false, demoMode: true, hasRealDigest: false))
        #expect(PhoneTabs.showsDigest(macSetUp: false, demoMode: false, hasRealDigest: true))
        #expect(PhoneTabs.shown(digest: false) == [.amika, .chat, .settings])
        #expect(PhoneTabs.shown(digest: true) == [.amika, .chat, .digest, .settings])
        for digest in [true, false] { #expect(!PhoneTabs.shown(digest: digest).contains(.camera)) }
    }

    @Test("a link lands on a tab that is on the bar: Camera on Settings' Eyes, a hidden Digest on Home")
    func landing() {
        for digest in [true, false] {
            for wanted in PhoneTab.allCases {
                let to = PhoneTabs.landing(wanted, digest: digest)
                #expect(PhoneTabs.shown(digest: digest).contains(to.tab))
                #expect(to.eyes == (wanted == .camera))
            }
        }
        #expect(PhoneTabs.landing(.digest, digest: true).tab == .digest)
        #expect(PhoneTabs.landing(.digest, digest: false).tab == .amika)
        #expect(PhoneTabs.landing(.camera, digest: true).tab == .settings)
    }
}

@Suite("app-pro: the conversation is grouped (her name once a run, the time once a group, the day once a day)")
struct ChatGroupingTests {
    private static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    /// 2026-03-10 12:00 UTC, a fixed made-up day (R-024).
    private static let noon = Date(timeIntervalSince1970: 1_773_144_000)
    private static func at(_ minutes: Double) -> Date { noon.addingTimeInterval(minutes * 60) }

    @Test("lines from one side within five minutes are one group; the other side, a long gap or a new day starts another")
    func groups() {
        let lines: [(fromAmika: Bool, at: Date)] = [
            (false, Self.at(0)), (true, Self.at(0.2)), (true, Self.at(0.4)), (true, Self.at(4)),  // hers: one group of three
            (true, Self.at(12)),                                                                  // hers, 8 min later: a new group
            (false, Self.at(13)), (false, Self.at(13.5)),                                         // theirs: a group of two
            (false, Self.at(24 * 60 + 13.6)),                                                     // the next day
        ]
        let marks = ChatGrouping.marks(lines, calendar: Self.calendar)
        #expect(marks.map(\.first) == [true, true, false, false, true, true, false, true])
        #expect(marks.map(\.last) == [true, false, false, true, true, false, true, true])
        #expect(marks.map(\.day) == [true, false, false, false, false, false, false, true])
        #expect(marks[2].gapAbove == AmikaChat.gapInGroup && marks[4].gapAbove == AmikaChat.gapBetweenGroups)
        #expect(marks.filter(\.last).count == marks.filter(\.first).count, "every group has one first and one last")
    }

    @Test("one line is its own group; none gives none; midnight splits a group though a minute apart")
    func edges() {
        #expect(ChatGrouping.marks([], calendar: Self.calendar).isEmpty)
        let one = ChatGrouping.marks([(true, Self.noon)], calendar: Self.calendar)
        #expect(one == [ChatGrouping.Mark(day: true, first: true, last: true)])
        let midnight = Self.noon.addingTimeInterval(12 * 3600)
        let across = ChatGrouping.marks([(true, midnight.addingTimeInterval(-30)), (true, midnight.addingTimeInterval(30))],
                                        calendar: Self.calendar)
        #expect(across[0].last && across[1].first && across[1].day)
    }

    @Test("the interface has four named timings, and Reduce Motion stops the loop")
    func motion() {
        #expect(AmikaMotion.press.duration == 0.15 && AmikaMotion.arrive.duration == 0.35 && AmikaMotion.settle.duration == 0.5)
        #expect(AmikaMotion.ambient.repeats && AmikaMotion.ambient.resolved(reduceMotion: true) == nil)
        for token in [AmikaMotion.press, AmikaMotion.arrive, AmikaMotion.settle] {
            #expect((token.resolved(reduceMotion: true)?.duration ?? 1) <= 0.2)
        }
        #expect(AmikaChat.gapInGroup < AmikaChat.gapBetweenGroups && AmikaChat.bubbleShare < AmikaChat.bubbleShareLargeText)
    }
}

@Suite("app-pro: Home's wiring that no Linux test can run, pinned in the source")
struct PhoneHomeWiringPinTests {
    private static func source(_ path: String) throws -> String { try AppReviewRound5FixTests.source(path) }

    /// The row in the header leaves when the keyboard comes up (HomeStage's `if !compact { header }`); a sheet on a
    /// view that leaves is closed, so Keep her memory's passphrase field could not be typed in.
    @Test func setupsSheetsAreHeldByTheStageNotByTheRowThatLeaves() throws {
        let setup = try Self.source("AmikaPhone/Views/SetupViews.swift")
        let from = try #require(setup.range(of: "struct SetupHomeRow: View"))
        let to = try #require(setup.range(of: "struct SetupScreen: View"))
        #expect(!setup[from.upperBound..<to.lowerBound].contains(".modifier(SetupSheets("))
        let stage = try Self.source("AmikaPhone/Views/HomeStageViews.swift")
        #expect(stage.components(separatedBy: ".modifier(SetupSheets(model: model, onHome: true, on: stage.overlays))").count == 2)
        // Off means no sheet at all (the accessibility sizes' short card has its own).
        #expect(setup.contains("get: { on && AppNavigator.shared.tab == mine ? setup.sheet : nil }"))
    }

    /// Chat's marks by id: a second line with the same id must not stop the app.
    @Test func chatsMarksDoNotTrapOnARepeatedID() throws {
        let views = try Self.source("AmikaPhone/Views/PhoneViews.swift")
        #expect(!views.contains("Dictionary(uniqueKeysWithValues: zip(lines.map(\\.id)"))
        #expect(views.contains("uniquingKeysWith: { first, _ in first }"))
    }

    /// Home's half-minute clock is one task of the view, not a timer made again each time the view is.
    @Test func homesClockIsOneTask() throws {
        let views = try Self.source("AmikaPhone/Views/PhoneViews.swift")
        #expect(!views.contains("Timer.publish(every: 30"))
        #expect(views.contains("try? await Task.sleep(for: .seconds(30))\n                clock = Date()"))
    }

    /// What she has set is on Home at every size (the row places itself: header, or under her page at the
    /// accessibility sizes), the list is a sheet of Home's own (a view that stays), it reads her hands' ledger, and
    /// its Cancel is her hands' own cancel.
    @Test func whatSheSetIsOnHomeAndCancelsThroughHerHands() throws {
        let stage = try Self.source("AmikaPhone/Views/HomeStageViews.swift")
        let views = try Self.source("AmikaPhone/Views/PhoneViews.swift")
        let booked = try Self.source("AmikaPhone/Views/HomeBookedViews.swift")
        let hands = try Self.source("AmikaPhone/Services/PhoneHands.swift")
        #expect(stage.components(separatedBy: "HomeBookedRow(place: .header)").count == 2)
        #expect(views.components(separatedBy: "HomeBookedRow(place: .below)").count == 2)
        #expect(booked.contains("if (place == .below) == typeSize.isAccessibilitySize {"))
        #expect(views.contains(".sheet(isPresented: $navigator.bookedShown) { HomeBookedSheet() }"))
        #expect(booked.contains("let booked = madeUp ?? PhoneHands.shared.ledger.items"))
        #expect(booked.contains("gone = await PhoneHands.shared.cancelListed(id: id)"))
        let from = try #require(hands.range(of: "func cancelListed(id: String) async -> Bool {"))
        #expect(hands[from.upperBound...].prefix(400).contains("return await cancel([booking]).isEmpty"))
        // Chat's confirmation links to it.
        #expect(views.contains("PhoneHands.shared.undoableLine == line.text { HomeBookedLink() }"))
    }
}
