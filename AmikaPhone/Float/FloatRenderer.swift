// docs/briefs/float.md step 1: her window's frames. Each frame is her body as Home draws it (the same life layer,
// AliveDirectorBox with AliveDirector and BodyLife; the same look, HerLookSource.figure: her pack's body and clips, else
// the placeholder's glow), moved by her walk in the window (FloatStroll), drawn into a pixel buffer and wrapped
// in a sample buffer for the Picture in Picture layer (FloatWindow.swift). What she does and how often a frame is
// drawn are AmikaCore's (FloatLife.swift), tested on Linux.
import AVFoundation
import CoreMedia
import CoreVideo
import SwiftUI
import AmikaCore

/// One frame of her window: the background, her figure offset by her walk, and her bubble when she has something to
/// say (step 3).
struct FloatFrameView: View {
    let figure: HerFigure
    /// Her offset from the middle and her lift, in points of the window.
    let x: CGFloat
    let lift: CGFloat
    let size: CGSize
    /// Her line while she wants their attention (step 3), else nil.
    var bubble: String? = nil
    var ownsClipCache = true

    static let framing = BodyFraming.full

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Color(amikaHex: "#2A2140"), Color(amikaHex: "#4A2F55")], startPoint: .top,
                           endPoint: .bottom)
            HerFigureView(figure: figure, box: CGSize(width: size.width, height: size.height * 0.9), ownsClipCache: ownsClipCache)
                .offset(x: x, y: -lift - size.height * 0.03)
        }
        .overlay(alignment: .top) {
            if let bubble {
                Text(bubble)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color(amikaHex: "#2A2140"))
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

/// Draws her window's frames. Main actor: SwiftUI's ImageRenderer and her art caches are. Her pack's images are
/// decoded by the caches before the draw (AliveClipCache), never inside it.
@MainActor
final class FloatRenderer {
    static let pixels = CGSize(width: FloatWindowSize.width, height: FloatWindowSize.height)

    private let box = AliveDirectorBox()
    private var stroll: FloatStroll
    private var pool: CVPixelBufferPool?
    private var format: CMVideoFormatDescription?
    /// Frames drawn (tests and the window's probe).
    private(set) var frames = 0
    /// Her place in the window on the last frame (tests).
    private(set) var lastStroll = FloatStrollFrame()
    private(set) var lastState: PetState = .idle
    /// She was waving on the last frame (tests).
    private(set) var lastWaving = false
    /// The bubble's words in the last frame drawn (nil: no bubble).
    private(set) var lastBubble: String?
    /// What the last frame showed: a frame that would show the same is not drawn again (redraw only on change).
    private var lastShown: Shown?

    private struct Shown: Equatable {
        let alive: AliveFrame
        let walk: FloatStrollFrame
        let bubble: FloatBubble?
        let clip: Bool
        /// Another pack, or Safe Mode's one still: another picture.
        let look: String?
    }

    init(seed: UInt64 = UInt64.random(in: 0...UInt64.max), start: Date = Date()) {
        stroll = FloatStroll(seed: seed, start: start.timeIntervalSinceReferenceDate)
    }

    /// Her frame at `date` as an image, `pixels` big.
    /// Nil when it would show the same as the last frame (still, nothing changed), or when drawing fails.
    /// `floating`: her window is up. Inline on Home (only so the system can float her) nobody sees this picture: it
    /// plays no gestures and leaves the clip cache to the Amika on Home.
    func image(at date: Date, state: PetState, conditions: FloatConditions, bubble: FloatBubble? = nil,
               floating: Bool = true) -> CGImage? {
        let t = date.timeIntervalSinceReferenceDate
        let look = HerLookSource.now(on: .floatWindow)
        let art = look.square
        // The figure drawn is her whole body when the pack has one: its gestures and how far its head turns.
        let drawn = (look.wholeBody ?? art)?.manifest
        // Safe Mode's one still picture of her does not move.
        let resting = art?.resting != nil
        let still = conditions.still || resting
        let walk = stroll.frame(at: t, still: still)
        // Late at night she sleeps in her window (asleep is idle's look at night; any other state shows as it is).
        let shown: PetState = FloatSleep.asleep(hour: conditions.hour) && state == .idle ? .sleeping : state
        var alive = box.frame(at: date, state: shown, conditions: conditions.alive,
                              turnLimit: drawn?.headTurnLimit,
                              clips: still || !floating ? nil : drawn?.playerClips(square: false),
                              speech: still || !floating ? nil : drawn?.speechArt)
        // A hot phone gets one still picture: an equal frame is not drawn again (`lastShown`).
        if resting || conditions.heat >= .serious { alive = AliveDirector.still(shown, care: conditions.care) }
        if walk.walking {
            alive.body.weight = walk.weight
            alive.body.hipDrop = abs(walk.weight) * 1.5
        }
        // Waving for their attention (never in care: FloatAttention gives no bubble then): her right hand up, side to
        // side. A pack's wave clip plays through the greeting cue (AmikaFloat).
        let waving = bubble?.waving == true && !conditions.care
        if waving, let bubble {
            let up = ArmPose.raise.targets.right
            alive.body.handRight = VPoint(up.x + 10 * sin(bubble.wave * 2 * Double.pi), up.y)
            alive.body.handShapeRight = .wave
        }
        let clipPlaying = alive.body.clip != nil
        let now = Shown(alive: alive, walk: walk, bubble: bubble, clip: clipPlaying,
                        look: art.map { "\($0.version ?? "")\(resting ? " still" : "")" })
        if let lastShown, lastShown == now { return nil }
        let figure = HerLookSource.figure(on: .floatWindow, frame: alive, framing: FloatFrameView.framing, ownsClipCache: floating)
        let size = Self.pixels
        // The bubble's words: withheld in care (R-2200), whatever the caller passed.
        let words = conditions.care ? nil : bubble?.text
        let view = FloatFrameView(figure: figure, x: CGFloat(walk.x) * size.width,
                                  lift: CGFloat(walk.lift), size: size, bubble: words, ownsClipCache: floating)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(size)
        renderer.isOpaque = true
        guard let image = renderer.cgImage else { return nil }
        frames += 1
        lastStroll = walk
        lastState = shown
        lastWaving = waving
        lastBubble = words
        lastShown = now
        return image
    }

    /// Her frame at `date` as a sample buffer the display layer shows at once.
    func sampleBuffer(at date: Date, state: PetState, conditions: FloatConditions,
                      bubble: FloatBubble? = nil, floating: Bool = true) -> CMSampleBuffer? {
        guard let image = image(at: date, state: state, conditions: conditions, bubble: bubble, floating: floating),
              let pixels = pixelBuffer(image) else { return nil }
        return Self.sample(pixels, format: &format)
    }

    /// The layer was cleared: the next frame is drawn even if it would look the same as the last.
    func redraw() {
        lastShown = nil
        lastBubble = nil
    }

    /// Let go of the pixel buffers (memory is low, or she stopped floating).
    func release() {
        pool = nil
        format = nil
        lastShown = nil
    }

    private func pixelBuffer(_ image: CGImage) -> CVPixelBuffer? {
        let width = Int(Self.pixels.width), height = Int(Self.pixels.height)
        if pool == nil {
            let attributes: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
                kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
            ]
            var made: CVPixelBufferPool?
            CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &made)
            pool = made
        }
        guard let pool else { return nil }
        var out: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &out) == kCVReturnSuccess, let buffer = out else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                                          | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return buffer
    }

    private static func sample(_ buffer: CVPixelBuffer, format: inout CMVideoFormatDescription?) -> CMSampleBuffer? {
        if format.map({ !CMVideoFormatDescriptionMatchesImageBuffer($0, imageBuffer: buffer) }) ?? true {
            var made: CMVideoFormatDescription?
            CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: buffer, formatDescriptionOut: &made)
            format = made
        }
        guard let format else { return nil }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(FloatCadence.lively)),
                                        presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
                                        decodeTimeStamp: .invalid)
        var out: CMSampleBuffer?
        guard CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: buffer, formatDescription: format,
                                                       sampleTiming: &timing, sampleBufferOut: &out) == noErr,
              let sample = out else { return nil }
        // Shown as soon as it arrives: the layer runs no timebase of its own.
        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true),
           CFArrayGetCount(attachments) > 0,
           let first = CFArrayGetValueAtIndex(attachments, 0) {
            let dictionary = unsafeBitCast(first, to: CFMutableDictionary.self)
            CFDictionarySetValue(dictionary, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
        }
        return sample
    }
}
