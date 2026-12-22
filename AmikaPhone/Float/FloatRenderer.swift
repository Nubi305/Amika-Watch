// docs/briefs/float.md step 1: her window's frames. Each frame is her as Home shows her (FloatLook), alive by the same
// life layer (AliveDirectorBox with AliveDirector and BodyLife: she breathes, blinks, looks around, and her mouth
// follows her voice), moved by her walk in the window (FloatStroll), drawn by FloatFrameView into a pixel buffer and
// wrapped in a sample buffer for the Picture in Picture layer (FloatWindow.swift). What she does and how often a frame
// is drawn are AmikaCore's (FloatLife.swift, FloatStatus.swift), tested on Linux.
import AVFoundation
import CoreMedia
import CoreVideo
import SwiftUI
import AmikaCore

/// Draws her window's frames. Main actor: SwiftUI's ImageRenderer and her art caches are. Her pack's images are
/// decoded by the caches before the draw (AliveClipCache), never inside it.
@MainActor
final class FloatRenderer {
    static let pixels = CGSize(width: FloatWindowSize.pixelsWide, height: FloatWindowSize.pixelsHigh)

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
    /// The status line's words in the last frame drawn (nil: none).
    private(set) var lastStatus: String?
    /// The look the last frame used (FloatFigure.name).
    private(set) var lastLook: String?
    /// HerLookSource's look on the last frame (her checkup).
    private(set) var lastSource: HerLook?
    /// What the last frame showed: a frame that would show the same is not drawn again (redraw only on change).
    private var lastShown: Shown?

    private struct Shown: Equatable {
        let alive: AliveFrame
        let walk: FloatStrollFrame
        let bubble: FloatBubble?
        let status: FloatStatusFrame?
        let palette: Palette
        let look: String
    }

    init(seed: UInt64 = UInt64.random(in: 0...UInt64.max), start: Date = Date()) {
        stroll = FloatStroll(seed: seed, start: start.timeIntervalSinceReferenceDate)
    }

    /// Her frame at `date` as an image, `pixels` big. `status`: the line along the bottom; `reacting`: 0..<1 through
    /// her reaction to something new (FloatTicker).
    /// Nil when it would show the same as the last frame (still, nothing changed), or when drawing fails.
    func image(at date: Date, state: PetState, conditions: FloatConditions, bubble: FloatBubble? = nil,
               status: FloatStatusFrame? = nil, reacting: Double? = nil) -> CGImage? {
        let t = date.timeIntervalSinceReferenceDate
        let walk = stroll.frame(at: t, still: conditions.still)
        // Late at night she sleeps in her window (asleep is idle's look at night; any other state shows as it is).
        let shown: PetState = FloatSleep.asleep(hour: conditions.hour) && state == .idle ? .sleeping : state
        let look = HerLookSource.now(on: .floatWindow), fullBody = FloatLook.fullBody
        let art = FloatLook.art(look, fullBody: fullBody)?.set
        var alive = box.frame(at: date, state: shown, conditions: conditions.alive, turnLimit: art?.manifest.headTurnLimit,
                              clips: conditions.still ? nil : art?.manifest.clipLengths)
        if walk.walking {
            alive.body.weight = walk.weight
            alive.body.hipDrop = abs(walk.weight) * 1.5
        }
        var lift = walk.lift
        // In care she only breathes: no words, no wave (R-2200), whatever the caller passed.
        let bubble = conditions.care ? nil : bubble
        let status = conditions.care ? nil : status
        // Something new: she looks up at them, and waves with her right hand, side to side (a pack's own wave clip
        // plays through the greeting cue, AmikaFloat).
        let wave: Double? = conditions.still ? nil
            : bubble.flatMap { $0.waving ? $0.wave : nil } ?? reacting.map { ($0 * 3).truncatingRemainder(dividingBy: 1) }
        if let wave {
            let up = ArmPose.raise.targets.right
            alive.body.handRight = VPoint(up.x + 10 * sin(wave * 2 * Double.pi), up.y)
            alive.body.handShapeRight = .wave
        }
        if let reacting, !conditions.still {
            let rise = sin(reacting * Double.pi)
            alive.gazeX = 0
            alive.gazeY = -0.5 * rise
            alive.headY -= 1.5 * rise
            lift += 6 * rise
        }
        let figure = FloatLook.figure(look, fullBody: fullBody, frame: alive)
        let palette = FloatLook.palette
        let now = Shown(alive: alive, walk: walk, bubble: bubble, status: status, palette: palette, look: figure.name)
        if let lastShown, lastShown == now { return nil }
        let view = FloatFrameView(figure: figure, palette: palette, stroll: walk.x, lift: lift, status: status,
                                  bubble: bubble?.text)
        let renderer = ImageRenderer(content: view)
        renderer.scale = CGFloat(FloatWindowSize.scale)
        renderer.proposedSize = ProposedViewSize(FloatFrameView.size)
        renderer.isOpaque = true
        guard let image = renderer.cgImage else { return nil }
        frames += 1
        lastStroll = walk
        lastState = shown
        lastWaving = wave != nil
        lastBubble = bubble?.text
        lastStatus = status?.text
        lastLook = figure.name
        lastSource = look.look
        lastShown = now
        return image
    }

    /// Her frame at `date` as a sample buffer the display layer shows at once.
    func sampleBuffer(at date: Date, state: PetState, conditions: FloatConditions, bubble: FloatBubble? = nil,
                      status: FloatStatusFrame? = nil, reacting: Double? = nil) -> CMSampleBuffer? {
        guard let image = image(at: date, state: state, conditions: conditions, bubble: bubble, status: status,
                                reacting: reacting),
              let pixels = pixelBuffer(image) else { return nil }
        return Self.sample(pixels, format: &format)
    }

    /// The layer was cleared: the next frame is drawn even if it would look the same as the last.
    func redraw() {
        lastShown = nil
        lastBubble = nil
        lastStatus = nil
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
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(FloatCadence.powered)),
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
