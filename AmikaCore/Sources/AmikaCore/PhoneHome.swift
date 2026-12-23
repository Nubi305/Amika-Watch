import Foundation

// phone-amika (docs/briefs/phone-amika.md, spec 13 "the Phone app shows full Amika, full chat and camera view", D-017):
// iPhone Home with Amika as the screen, not a card. The rules the view follows, kept here so they are tested.

/// How big she is on Home and where words may lie over her.
public enum PhoneHomeLayout {
    /// Her square's height as a share of the window's at the default text sizes. The judge asks for at least 0.6 on
    /// the iPhone 17 Pro Max simulator (956 pt: 593 pt of her).
    public static let faceShare = 0.62
    /// At the accessibility text sizes she shrinks so the text has room: this share of the window height.
    public static let faceShareLargeText = 0.36
    /// She may be wider than the screen (a portrait, cropped at the sides), at most this multiple of its width: at
    /// 1.45 the picture's sides past 0.155 and 0.845 of her square are cut; a face within 0.19 to 0.81 never is.
    public static let maxWidthMultiple = 1.45
    /// Where words may start over her, as a share of her square from its top: below her chin. A portrait's
    /// chin is taken to be at 0.88 of the square at the lowest.
    public static let wordsStart = 0.90
    /// Never smaller than this, whatever the window.
    public static let minFace = 160.0

    public struct Stage: Equatable, Sendable {
        /// Her square's side, in points.
        public let face: Double
        /// How far the words are pulled up over her square's bottom (0 when they sit below her).
        public let wordsOverlap: Double
        /// True: bubbles, composer and buttons lie over her lower part. False (accessibility text sizes): they stack
        /// below her, so they can grow without ever reaching her face.
        public let overlays: Bool
    }

    /// Her stage for a window (the whole screen on an iPhone) and the text size.
    public static func stage(windowWidth: Double, windowHeight: Double, accessibilityText: Bool,
                             padding: Double = AmikaSpacing.phonePadding) -> Stage {
        let width = max(windowWidth, 1), height = max(windowHeight, 1)
        if accessibilityText {
            let face = max(minFace, min(width - 2 * padding, height * faceShareLargeText))
            return Stage(face: face, wordsOverlap: 0, overlays: false)
        }
        let face = max(minFace, min(height * faceShare, width * maxWidthMultiple))
        return Stage(face: face, wordsOverlap: face * (1 - wordsStart), overlays: true)
    }

    /// Where her whole body (a tall full-body picture, art/MANIFEST.md "Full body") is drawn in her square, points
    /// from the square's top-left: as tall as the square and centred, or narrower than the window when the square is
    /// wider than it (never cut at the screen's sides). Her head is at the top; the art's own margin above her hair
    /// keeps it inside.
    public static func fullBodyFrame(canvasWidth: Double, canvasHeight: Double, face: Double, windowWidth: Double,
                                     padding: Double = AmikaSpacing.phonePadding)
        -> (x: Double, y: Double, width: Double, height: Double) {
        let aspect = max(canvasWidth, 1) / max(canvasHeight, 1)
        let width = min(face * aspect, max(1, min(face, windowWidth - 2 * padding)))
        let height = width / aspect
        return ((face - width) / 2, 0, width, height)
    }

    /// Her 3D body in her square (docs/briefs/live-3d.md): from `body3DTop` to `body3DBottom` of it, so Home's words,
    /// which start at `wordsStart`, never cover her feet. Returns how tall a slice of the scene the camera must see
    /// (metres, at her depth) and how far below her middle it must aim, for a body `bodyHeight` metres tall.
    public static let body3DTop = 0.03
    public static let body3DBottom = wordsStart - 0.03
    public static func body3DCamera(bodyHeight: Double) -> (visibleHeight: Double, aimBelowCenter: Double) {
        let share = body3DBottom - body3DTop
        let visible = max(bodyHeight, 0.1) / share
        // Her middle sits at the middle of her band, above the square's middle.
        let middle = (body3DTop + body3DBottom) / 2
        return (visible, (0.5 - middle) * visible)
    }

    /// Her whole figure on Home (the full body; the lead's round of 2026-12-19): head to shoes in the space between the
    /// greeting and the message bar, with a margin, and her words never over her. They go beside her when the screen
    /// has room for a readable column, else above her (over her shoulder line, never on her), at most `aboveShare` of
    /// the space: longer words scroll in that band, and she is drawn smaller in what is left.
    public struct FullBodyPlan: Equatable, Sendable {
        /// Her figure's box, points.
        public let figureWidth: Double
        public let figureHeight: Double
        /// True: her words are a column beside her, `besideWidth` wide. False: above her, at most `aboveHeight` tall.
        public let beside: Bool
        public let besideWidth: Double
        public let aboveHeight: Double
    }

    /// The margin between her and what is around her, points.
    public static let fullBodyMargin = 8.0
    /// The narrowest column of words beside her.
    public static let besideMinWidth = 150.0
    /// The most of the space her words may take above her.
    public static let aboveShare = 0.3

    /// `width` x `height`: the space between the greeting and the message bar. `aspect`: her figure's width over its
    /// height (the pack's canvas).
    /// `care` (ship-fix 3): the crisis card is on Home. Her fixed care line and the card's numbers are never cut: her
    /// words go above her with all the height there is (the page shows them at their own height and she takes what
    /// they leave), never in the narrow column beside her and never in the 0.3 band, where screens run 51317083583
    /// showed the line ending at "call", the number and the card below the band's edge.
    public static func fullBodyPlan(width: Double, height: Double, aspect: Double,
                                    padding: Double = AmikaSpacing.phonePadding,
                                    spacing: Double = AmikaSpacing.s, care: Bool = false) -> FullBodyPlan {
        let room = max(1, width - 2 * padding)
        func fit(_ h: Double) -> (w: Double, h: Double) { fullBodyFit(width: width, height: h, aspect: aspect, padding: padding) }
        if care {
            let least = fit(0)
            return FullBodyPlan(figureWidth: least.w, figureHeight: least.h, beside: false, besideWidth: 0, aboveHeight: max(0, height))
        }
        let whole = fit(height)
        let besideWidth = room - whole.w - spacing
        if besideWidth >= besideMinWidth {
            return FullBodyPlan(figureWidth: whole.w, figureHeight: whole.h, beside: true, besideWidth: besideWidth,
                                aboveHeight: 0)
        }
        let above = (height * aboveShare).rounded(.down)
        let rest = fit(height - above)
        return FullBodyPlan(figureWidth: rest.w, figureHeight: rest.h, beside: false, besideWidth: 0, aboveHeight: above)
    }

    /// Her figure's box in `width` x `height` (her words placed elsewhere): as tall as the space less the margin above
    /// and below, narrower than the screen less its padding.
    public static func fullBodyFit(width: Double, height: Double, aspect: Double,
                                   padding: Double = AmikaSpacing.phonePadding) -> (w: Double, h: Double) {
        let aspect = max(aspect, 0.05), room = max(1, width - 2 * padding)
        let h = max(1, height - 2 * fullBodyMargin)
        return h * aspect > room ? (room, room / aspect) : (h * aspect, h)
    }

    // MARK: app-pro step 1 (docs/briefs/app-pro.md): Home is her

    /// Home's first screen, top to bottom: the greeting, her, her newest lines. The message bar is pinned under it,
    /// above the keyboard, so `height` is what is left between the top of Home and the bar. She keeps a floor of that
    /// height whatever her words need (the crisis card, the largest text): her face is on screen at every moment of a
    /// conversation, and longer words scroll in their band under her.
    public struct Page: Equatable, Sendable {
        /// Her slot's height: she is drawn in it, head at its top.
        public let figure: Double
        /// The band her words scroll in, under her.
        public let words: Double
        /// Her slot is too short for her whole figure to be more than a speck: her head and shoulders are shown in it
        /// (her figure drawn `1 / closeShare` times the slot's height, cut at the slot's bottom).
        public let close: Bool
    }

    /// Her slot's least height, in points and as a share of the room: the greater of the two.
    public static let figureFloor = 150.0
    public static let figureFloorShare = 0.34
    /// A slot shorter than this shows her head and shoulders, not her whole figure: at rest (the smallest iPhone
    /// still shows her whole), and while the page is tight (the keyboard is up or the crisis card shows), when a
    /// whole figure in what is left would make her face small.
    public static let closeBelow = 220.0
    public static let closeBelowTight = 320.0
    /// The share of her whole figure, from its top, that a close slot shows (head to chest).
    public static let closeShare = 0.45
    /// Her head as a share of her whole figure, from its top (the art's own margin above her hair included).
    public static let headShare = 0.22

    /// `height`: Home's first screen, less the greeting above her when it shows (`header`). `words`: her words' own
    /// height. `tight`: the keyboard is up or the crisis card shows. She gets what the words leave, never less than her
    /// floor; the words get the rest, never more than they need.
    public static func page(height: Double, header: Double = 0, words: Double, tight: Bool = false) -> Page {
        let room = max(0, height - max(0, header))
        let floor = min(room, max(figureFloor, room * figureFloorShare))
        let band = min(max(0, words), room - floor)
        let figure = room - band
        return Page(figure: figure, words: band, close: figure < (tight ? closeBelowTight : closeBelow))
    }

    /// Her head's box in a whole-figure slot `slot` points tall, her figure `aspect` wide over tall: the height of
    /// what is drawn (her figure, taller than the slot when `close`), and her head's width and height from its top.
    public static func head(slot: Double, width: Double, aspect: Double, close: Bool,
                            padding: Double = AmikaSpacing.phonePadding) -> (drawn: Double, headWidth: Double, headHeight: Double) {
        let aspect = max(aspect, 0.05)
        let drawn = close ? max(1, slot) / closeShare : fullBodyFit(width: width, height: slot, aspect: aspect, padding: padding).h
        return (drawn, min(max(1, width), drawn * aspect), drawn * headShare)
    }

    /// Her square's side in a head-and-shoulders slot: as big as the stage says, never past the slot. Where words lie
    /// over her lower part (`overlays`) her square runs under them from below her chin (`wordsStart`).
    public static func square(stage: Stage, slot: Double) -> Double {
        max(1, min(stage.face, stage.overlays ? slot / wordsStart : slot))
    }

    /// The part of her square's width that is on screen (1 when she fits).
    public static func visibleWidthShare(face: Double, windowWidth: Double) -> Double {
        guard face > 0 else { return 1 }
        return min(1, windowWidth / face)
    }
}

/// One chat line as Home sees it.
public struct HomeLine: Equatable, Sendable {
    public let fromAmika: Bool
    public let text: String
    public let at: Date
    public init(fromAmika: Bool, text: String, at: Date) {
        self.fromAmika = fromAmika
        self.text = text
        self.at = at
    }
}

/// His and her last lines, shown as bubbles over her lower part.
public enum PhoneHomeLines {
    /// His last line and her last line, oldest first. Her last Look counts as her line when it is newer than her last
    /// chat line (what she said she sees). Empty lines are skipped.
    public static func last(chat: [HomeLine], look: HomeLine? = nil) -> [HomeLine] {
        let his = chat.last { !$0.fromAmika && !blank($0.text) }
        var hers = chat.last { $0.fromAmika && !blank($0.text) }
        if let look, !blank(look.text), hers.map({ look.at > $0.at }) ?? true {
            hers = HomeLine(fromAmika: true, text: look.text, at: look.at)
        }
        return [his, hers].compactMap { $0 }.sorted { $0.at < $1.at }
    }

    private static func blank(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

/// VoiceOver order on Home (the brief): her state, her last line, Talk, Look, chat. Higher reads first.
public enum PhoneHomeOrder: Int, CaseIterable, Sendable {
    case face, herLine, hisLine, talk, look, chatHistory, composer, header, more

    public var priority: Double { Double(Self.allCases.count - rawValue) }
}

/// "Look with me": a small live camera window over her; Look from it (the photo is deleted after, spec 17).
public struct LookWithMe: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// No window.
        case closed
        /// The window shows the live preview.
        case preview
        /// The shot is being taken and sent: the preview is stopped (one capture session at a time).
        case looking
        /// Her answer is in; the preview runs again.
        case answered(String)
    }

    public private(set) var phase: Phase = .closed
    public private(set) var side: CameraSide = .back

    public init() {}

    public static let openTitle = "Look with me"
    public static let lookTitle = "Look"
    public static let lookingTitle = "Looking..."
    public static let closeTitle = "Close camera"
    public static func flipTitle(_ side: CameraSide) -> String { side == .back ? "Use front camera" : "Use back camera" }
    public static func previewLabel(_ side: CameraSide) -> String { side == .back ? "Back camera preview" : "Front camera preview" }
    /// The simulator, or an iPhone whose camera cannot be opened: said in the window, no permission asked.
    public static let noCamera = "No camera here"
    /// Demo Mode (no Bridge): no photo is taken, and she says why.
    /// Her mind chosen, no Mac: looking needs the Mac; no photo is taken.
    public static let needsMac = "I can't see yet: looking needs your Mac. Add it in Settings, Setup, then Look and I'll tell you what I see."
    public static let demoAnswer = "Demo Mode: I can't see yet. Connect the Bridge in Settings, then Look and I'll tell you what I see."

    public var isOpen: Bool { phase != .closed }
    /// The live preview runs while the window is open and no shot is being taken.
    public var previewRuns: Bool {
        switch phase {
        case .preview, .answered: true
        case .closed, .looking: false
        }
    }
    public var canLook: Bool { previewRuns }
    public var answer: String? {
        if case .answered(let text) = phase { return text }
        return nil
    }

    public mutating func open() { if phase == .closed { phase = .preview } }
    public mutating func close() { phase = .closed }

    /// Front or back. Not while a shot is being taken.
    public mutating func flip() {
        guard phase != .looking else { return }
        side = side == .back ? .front : .back
    }

    /// Look from the window: true when a Look starts now.
    public mutating func startLook() -> Bool {
        guard canLook else { return false }
        phase = .looking
        return true
    }

    /// The Look finished. Closed meanwhile: the answer still lands in Chat and Home's bubble, the window stays shut.
    public mutating func finish(answer: String) {
        guard phase == .looking else { return }
        phase = .answered(answer)
    }
}

extension PhoneTalk {
    /// Holding on her starts Talk when the Talk button could start it (idle, or after a failure).
    public var startsOnHold: Bool {
        switch state {
        case .idle, .failed: true
        case .listening, .thinking, .speaking: false
        }
    }
}
