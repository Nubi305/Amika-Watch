import Foundation
import Testing
@testable import AmikaCore

/// Video clips (alive-body step 7b). The video is a made-up 8-frame 64x64 HEVC (hvc1) file of ffmpeg's test pattern
/// (`ffmpeg -f lavfi -i testsrc=size=64x64:rate=24 -frames:v 8 -c:v libx265 -tag:v hvc1`), never art; it carries no
/// alpha (the Linux ffmpeg has no HEVC-alpha encoder): the iPhone tests make and decode an HEVC-alpha one.
@Suite("Clip video")
struct ClipVideoTests {
    static func fixture() throws -> Data {
        let url = try #require(Bundle.module.url(forResource: "eight-frames", withExtension: "mov",
                                                 subdirectory: "Fixtures/clip-video"))
        return try Data(contentsOf: url)
    }

    /// A wave played from a video of `frames` frames, each with its neck point.
    /// Its canvas is the fixture's 64x64 size: a clip video is exactly its clip's canvas.
    static func clip(frames: Int = 8, video: String = "clip_wave.mov", width: Int = 64, height: Int = 64) throws -> AliveManifest.BodyClip {
        let track = (0..<frames).map { #"{"x": 300, "y": \#(200 + $0), "angle": 0}"# }.joined(separator: ", ")
        return try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data("""
        {"name": "wave", "canvas": {"width": \(width), "height": \(height)}, "video": "\(video)", "neck_track": [\(track)]}
        """.utf8))
    }

    @Test func theBoxesGiveCodecSizeFramesAndLength() throws {
        let info = try #require(ClipVideo.info(try Self.fixture()))
        #expect(info.codec == "hvc1" && info.width == 64 && info.height == 64 && info.frames == 8)
        #expect(abs(info.seconds - 8 / 24.0) < 0.002)
        #expect(ClipVideo.info(Data("not a movie".utf8)) == nil)
        #expect(ClipVideo.info(Data()) == nil)
        // Cut short: its moov box runs past the end, so nothing is read from it.
        let data = try Self.fixture()
        #expect(ClipVideo.info(data.prefix(data.count / 2)) == nil || ClipVideo.info(data.prefix(data.count / 2))?.frames == 8)
    }

    /// Review-49 M1's made-up 140-byte file: moov { trak { mdia { hdlr 'vide', minf { stbl { stsd (44 zero bytes),
    /// stsz (12 zero bytes) } }, mdhd (size 8, no payload) } } }. The empty mdhd is the file's last box, so reading its
    /// version byte went past the end and trapped. Built here byte by byte; no art.
    static func emptyMdhd() -> Data {
        func box(_ type: String, _ payload: [UInt8]) -> [UInt8] {
            let size = UInt32(8 + payload.count)
            return [UInt8(size >> 24), UInt8(size >> 16 & 0xff), UInt8(size >> 8 & 0xff), UInt8(size & 0xff)]
                + Array(type.utf8) + payload
        }
        let hdlr = box("hdlr", [0, 0, 0, 0, 0, 0, 0, 0] + Array("vide".utf8))
        let stbl = box("stbl", box("stsd", [UInt8](repeating: 0, count: 44)) + box("stsz", [UInt8](repeating: 0, count: 12)))
        let mdia = box("mdia", hdlr + box("minf", stbl) + box("mdhd", []))
        return Data(box("moov", box("trak", mdia)))
    }

    @Test func aMadeUpFileWithAnEmptyMdhdAtItsEndIsRefusedNotATrap() throws {
        let data = Self.emptyMdhd()
        #expect(data.count == 140)
        #expect(ClipVideo.info(data) == nil)
        #expect(ClipVideo.problem(data, clip: try Self.clip()) == "clip wave: not a video file")
    }

    /// Fuzz-style: every fixture cut short at every byte offset, and with each byte changed in turn, reads without a
    /// trap (whatever it answers).
    @Test func everyCutAndEveryChangedByteReadsWithoutATrap() throws {
        let clip = try Self.clip()
        for fixture in [try Self.fixture(), Self.emptyMdhd()] {
            for n in 0...fixture.count {
                let cut = fixture.prefix(n)
                _ = ClipVideo.info(cut)
                _ = ClipVideo.problem(cut, clip: clip)
            }
            var bytes = [UInt8](fixture)
            for i in bytes.indices {
                let old = bytes[i]
                for value: UInt8 in [0, 1, 0xff] {
                    bytes[i] = value
                    _ = ClipVideo.info(Data(bytes))
                }
                bytes[i] = old
            }
        }
        #expect(ClipVideo.info(try Self.fixture())?.frames == 8)
    }

    @Test func aVideoClipDecodesWithOneFramePerNeckPointAndRoundTrips() throws {
        let clip = try Self.clip()
        #expect(clip.frames.count == 8 && clip.problem() == nil)
        #expect(clip.frames.enumerated().allSatisfy { $1.file == "clip_wave.mov" && $1.videoFrame == $0 && $1.hold == 1 })
        #expect(abs(clip.length - 8 / 24.0) < 1e-9)
        // It is written back as a video, not as frames.
        let json = String(decoding: try JSONEncoder().encode(clip), as: UTF8.self)
        #expect(json.contains(#""video":"clip_wave.mov""#) && !json.contains("frames"))
        #expect(try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data(json.utf8)) == clip)
        // Neither frames nor a video: refused.
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data("""
            {"name": "wave", "canvas": {"width": 600, "height": 1000}, "neck_track": []}
            """.utf8))
        }
    }

    @Test func itCrossfadesTwoToFourFramesAtHerRestPose() throws {
        var clip = try Self.clip()
        // Default 3: the first frame a third in, the last a third out, the middle all in.
        #expect(abs(clip.play(elapsed: 0.5 / 24)!.opacity - 1 / 3.0) < 1e-9)
        #expect(clip.play(elapsed: 3.5 / 24)!.opacity == 1)
        #expect(abs(clip.play(elapsed: 7.5 / 24)!.opacity - 1 / 3.0) < 1e-9)
        clip.fadeIn = 2
        #expect(clip.problem() == nil)
        for bad in [1, 5] {
            clip.fadeIn = bad
            #expect(clip.problem() == "clip wave: fade_in")
        }
    }

    @Test func aBadVideoClipIsRefused() throws {
        #expect(try Self.clip(video: "clip_wave.mp4").problem() == "clip wave: video clip_wave.mp4")
        #expect(try Self.clip(video: "../clip_wave.mov").problem() == "clip wave: video ../clip_wave.mov")
        #expect(try Self.clip(frames: 145).problem() == "clip wave: a video plays at most 6 s")
        #expect(try Self.clip(frames: 144).problem() == nil)
        var mixed = try Self.clip()
        mixed.frames[2].front = "hand.png"
        #expect(mixed.problem() == "clip wave: frames or video, not both")
    }

    @Test func theFileIsCheckedAgainstItsClip() throws {
        let data = try Self.fixture()
        #expect(ClipVideo.problem(data, clip: try Self.clip()) == nil)
        #expect(ClipVideo.problem(data, clip: try Self.clip(frames: 9)) == "clip wave: 8 video frames, 9 neck_track points")
        #expect(ClipVideo.problem(Data("nope".utf8), clip: try Self.clip()) == "clip wave: not a video file")
        #expect(ClipVideo.problem(Data(count: ClipVideo.maxBytes + 1), clip: try Self.clip()) == "clip wave: video over 8 MB")
        // Review-49 M2: the video's size is its clip's canvas, and never past 4096 pixels on a side.
        #expect(ClipVideo.problem(data, clip: try Self.clip(width: 600, height: 1000))
                == "clip wave: video is 64x64, its canvas 600x1000")
        var huge = [UInt8](data)
        let stsd = try #require((0..<(huge.count - 4)).first { huge[$0..<($0 + 4)] == ArraySlice("stsd".utf8) })
        let entry = stsd + 4 + 8    // the payload, then version and flags and the entry count
        for (at, side) in [(entry + 32, 20000), (entry + 34, 20000)] {
            huge[at] = UInt8(side >> 8); huge[at + 1] = UInt8(side & 0xff)
        }
        #expect(ClipVideo.info(Data(huge))?.width == 20000)
        #expect(ClipVideo.problem(Data(huge), clip: try Self.clip(width: 20000, height: 20000))
                == "clip wave: video over 4096 pixels on a side")
        // Another codec: the sample entry's code changed from hvc1 to avc1.
        var bytes = [UInt8](data)
        let at = try #require((0..<(bytes.count - 4)).first { bytes[$0..<($0 + 4)] == ArraySlice("hvc1".utf8) })
        bytes.replaceSubrange(at..<(at + 4), with: Array("avc1".utf8))
        #expect(ClipVideo.problem(Data(bytes), clip: try Self.clip()) == "clip wave: video is avc1, not HEVC")
    }

    @Test func theWatchKeepsOnlyPNGClips() throws {
        var m = try BodyRigFramesTests.manifest()
        let pngClips = m.clips ?? []
        m.clips = pngClips.filter { $0.name != "wave" } + [try Self.clip()]
        #expect(m.withoutVideoClips.clips == pngClips.filter { $0.name != "wave" })
        #expect(m.clip(.wave)?.video == "clip_wave.mov")
    }

    @Test func theImporterTakesAVideoClipAndRefusesABadOrStrayOne() throws {
        let tests = ArtPackImportTests()
        let video = try Self.fixture()
        func pack(_ data: Data, frames: Int = 8, name: String = "clip_wave.mov") throws -> Data {
            let clip = try Self.clip(frames: frames)
            return try ArtPackImportTests.pack(leaving: ["clip_wave.mov"],
                                               extra: [.init(name: "layers/phone-full/\(name)", data: data)]) { m in
                m.clips = (m.clips ?? []).filter { $0.name != "wave" } + [clip]
            }.data()
        }
        let store = tests.store()
        let kept = try ArtPackImport.run(zip: try pack(video), into: store)
        #expect(kept.targets["phone-full"]?.files.contains { $0.name == "clip_wave.mov" } == true)
        let full = try #require(store.manifest(target: "phone-full"))
        #expect(full.clip(.wave)?.frames.count == 8 && full.clip(.wave)?.video == "clip_wave.mov")
        #expect(try Data(contentsOf: try #require(store.fileURL(target: "phone-full", name: "clip_wave.mov"))) == video)

        let before = try #require(store.installed())
        // Frames that do not match its neck track; not a video; one no clip plays.
        for zip in [try pack(video, frames: 9), try pack(Data("not a movie".utf8)),
                    try ArtPackImportTests.pack(extra: [.init(name: "layers/phone-full/stray.mov", data: video)]).data()] {
            #expect(tests.refused(zip, store, before) == .target("phone-full", .video))
        }
        #expect(ArtPackImport.sentence(.target("phone-full", .video))
                == "The phone-full art in that zip has a clip video Amika can't play (HEVC, up to 6 seconds and 8 MB). She keeps the art she had.")
    }
}
