import Foundation
import Testing
@testable import AmikaBendKit
@testable import AmikaCore

/// Her head turns on one drawing, and when (docs/ALIVE.md "Her head turns"; HeadLook, BodyBend). Made-up figure
/// and times counted from 0 (D-009, R-024). Every guard is run beside a case where it must fail, so it is seen to bite.
@Suite struct HeadTurnTests {
    static func parts() throws -> (AliveManifest, BodyBend.Measures) {
        let manifest = try #require(BendFigure.manifest())
        return (manifest, try #require(BodyBend.Measures(manifest: manifest)))
    }

    static func corners() -> [BodyBend.Pose] {
        [-1.0, 0, 1].flatMap { a in [-1.0, 0, 1].flatMap { b in [-1.0, 0, 1].map { c in
            var p = BodyBend.Pose()
            (p.turn, p.nod, p.roll) = (12 * a, 9 * b, 5 * c)
            return p
        } } }
    }

    // MARK: the field

    @Test func aTurnIsNothingAtTheOutlineAndAtHerShoulders() throws {
        let (_, m) = try Self.parts()
        for pose in Self.corners() {
            let f = BodyBend.Field(measures: m, pose: pose)
            for x in stride(from: 0.0, through: m.canvasWidth, by: 15) {
                for y in stride(from: m.shoulderY, through: m.canvasHeight, by: 30) { #expect(f.source(VPoint(x, y)) == VPoint(x, y)) }
            }
            // Far to her side, beside her head, nothing of a turn arrives.
            for y in stride(from: 0.0, through: m.shoulderY, by: 15) {
                for side in [-1.0, 1] {
                    let p = VPoint(m.faceX + side * (BodyBend.headFar * m.faceRx + 60), y)
                    #expect((f.source(p) - p).length < 1e-9)
                }
            }
        }
        // It bites: at her nose it is far from nothing.
        var turned = BodyBend.Pose()
        turned.turn = 12
        let nose = VPoint(m.faceX, m.faceY)
        #expect((BodyBend.Field(measures: m, pose: turned).source(nose) - nose).length > 20)
    }

    @Test func neighboursStayNeighboursAndNoRowFoldsAtTheLimits() throws {
        let (_, m) = try Self.parts()
        var widest = 0.0, least = Double.infinity
        for pose in Self.corners() {
            let f = BodyBend.Field(measures: m, pose: pose)
            for y in stride(from: m.headTopY - 40, through: m.shoulderY + 10, by: 7) {
                var before: VPoint?
                for x in stride(from: 0.0, through: m.canvasWidth, by: 1) {
                    let q = VPoint(x, y), s = f.source(q), d = s - q
                    if let b = before {
                        widest = max(widest, max(abs(d.x - b.x), abs(d.y - b.y)))
                        least = min(least, 1 + d.x - b.x)
                    }
                    before = d
                }
            }
        }
        print("MEASURE head-turn field jump_between_neighbours=\(widest) least_row_step=\(least) bars: 0.5, >0")
        #expect(widest <= 0.5)
        #expect(least > 0)
    }

    /// AmikaPhone/Pet/BodyBend.metal itself, compiled as C++ here: the same answer as the Swift field.
    @Test func theMetalFileIsTheFieldsArithmetic() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let clang = (["/opt/swift/usr/bin/clang", "/usr/bin/clang"] + (ProcessInfo.processInfo.environment["PATH"] ?? "")
            .split(separator: ":").map { "\($0)/clang" }).first { FileManager.default.isExecutableFile(atPath: $0) }
        let compiler = try #require(clang, "no clang here to compile the shader's text with")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("bend-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("SwiftUI"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try """
        #pragma once
        #include <math.h>
        #include <stdio.h>
        #define constant static const
        #define device
        #define abs fabsf
        #define sqrt sqrtf
        namespace metal {}
        struct float2 { float x, y; float2(float a, float b) : x(a), y(b) {} };
        static inline float clamp(float v, float a, float b) { return v < a ? a : (v > b ? b : v); }
        """.write(to: folder.appendingPathComponent("metal_stdlib"), atomically: true, encoding: .utf8)
        try "".write(to: folder.appendingPathComponent("SwiftUI/SwiftUI_Metal.h"), atomically: true, encoding: .utf8)
        let shader = root.appendingPathComponent("AmikaPhone/Pet/BodyBend.metal")
        try """
        #include "\(shader.path)"
        int main() {
            float u[49]; int n;
            while (scanf("%d", &n) == 1) {
                for (int i = 0; i < 49; i++) if (scanf("%f", &u[i]) != 1) return 1;
                for (int i = 0; i < n; i++) {
                    float x, y;
                    if (scanf("%f %f", &x, &y) != 2) return 1;
                    float2 s = amikaBodyBend(float2(x, y), u, 49);
                    printf("%.9g %.9g\\n", s.x, s.y);
                }
            }
            return 0;
        }
        """.write(to: folder.appendingPathComponent("main.cpp"), atomically: true, encoding: .utf8)
        func run(_ tool: String, _ arguments: [String], input: String? = nil) throws -> (Int32, String) {
            let process = Process(), out = Pipe()
            process.executableURL = URL(fileURLWithPath: tool)
            process.arguments = arguments
            process.standardOutput = out
            process.standardError = out
            if let input {
                let file = folder.appendingPathComponent("in.txt")
                try input.write(to: file, atomically: true, encoding: .utf8)
                process.standardInput = try FileHandle(forReadingFrom: file)
            }
            try process.run()
            let data = out.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (process.terminationStatus, String(decoding: data, as: UTF8.self))
        }
        let program = folder.appendingPathComponent("bend").path
        let built = try run(compiler, ["-x", "c++", "-w", "-O1", "-I", folder.path, folder.appendingPathComponent("main.cpp").path,
                                       "-lm", "-o", program])
        try #require(built.0 == 0, "\(built.1)")

        let (_, m) = try Self.parts()
        let k = 0.37
        let points = BendBars.points(m, cols: 14, rows: 40) + BendBars.facePoints(m, side: 24)
        var input = "", wanted: [VPoint] = []
        for pose in BendBars.presets(scale: m.scale).map(\.pose) + [BendBars.corner(0x2A5B, scale: m.scale)] {
            let field = BodyBend.Field(measures: m, pose: pose)
            let u = try #require(field.uniforms(view: .scale(k)))
            input += "\(points.count) " + u.map { "\($0)" }.joined(separator: " ") + "\n"
            for p in points {
                input += "\(Float(p.x * k)) \(Float(p.y * k))\n"
                wanted.append(field.source(p) * k)
            }
        }
        let ran = try run(program, [], input: input)
        let got = ran.1.split(separator: "\n").map { $0.split(separator: " ").compactMap { Double($0) } }
        #expect(ran.0 == 0)
        try #require(got.count == wanted.count)
        var worst = 0.0
        for (g, w) in zip(got, wanted) { worst = max(worst, max(abs(g[0] - w.x), abs(g[1] - w.y))) }
        print("MEASURE head-turn metal_text_against_field points=\(wanted.count) worst_pt=\(worst) bar=0.01")
        #expect(worst < 0.01)
    }

    // MARK: when

    private struct Seen {
        var t: Double
        var frame: AliveFrame
        var pose: BodyBend.Pose
    }

    private static func idle(seed: UInt64, seconds: Double, conditions: AliveConditions = AliveConditions())
        throws -> (frames: [Seen], moves: [ReasonedMove]) {
        let (manifest, _) = try parts()
        var run = try #require(BendRun(manifest: manifest, seed: seed, script: .idle))
        run.conditions = conditions
        var out: [Seen] = []
        for _ in 0..<Int(seconds * 60) {
            let (t, frame, pose) = run.next()
            out.append(Seen(t: t, frame: frame, pose: pose))
        }
        return (out, run.director.moves)
    }

    @Test(arguments: 1...8) func aloneSheLooksAroundAndAlwaysComesBackToThem(seed: Int) throws {
        let (frames, moves) = try Self.idle(seed: UInt64(seed), seconds: 60)
        #expect(moves.allSatisfy { $0.reason == .idle })
        #expect(moves.count >= 6 && moves.count <= 11)
        for move in moves {
            #expect((7...11).contains(abs(move.aim.turn)))
            // Her head gets most of the way there, and she faces them again within 3 s.
            let after = frames.filter { $0.t >= move.at && $0.t <= move.at + 3 }
            guard let end = after.last, end.t >= move.at + 2.99 else { continue }
            #expect((after.map { abs($0.frame.look.turn) }.max() ?? 0) > 0.75 * abs(move.aim.turn))
            #expect(abs(end.frame.look.turn) < 1.5)
            // Her eyes go first: they are there when her head has hardly begun.
            let early = try #require(after.first { $0.t >= move.at + 0.09 })
            #expect(abs(early.frame.gazeX) > 0.3 && (early.frame.gazeX > 0) == (move.aim.turn > 0))
            #expect(abs(early.frame.look.turn) < 0.2 * abs(move.aim.turn))
        }
        // A blink starts with a turn.
        let blinked = moves.filter { move in
            frames.contains { $0.t >= move.at - 0.3 && $0.t <= move.at + 0.5 && $0.frame.eyeOpenness < 0.6 }
        }
        #expect(blinked.count >= moves.count - 1)
    }

    @Test func leftAndRightAboutEquallyAndNeverOneWayThreeTimes() throws {
        for seed in [UInt64(11), 12, 13] {
            let (_, moves) = try Self.idle(seed: seed, seconds: 600)
            let ways = moves.map { $0.aim.turn > 0 }
            let right = Double(ways.filter { $0 }.count) / Double(ways.count)
            #expect(right >= 0.4 && right <= 0.6)
            for i in 2..<ways.count { #expect(!(ways[i] == ways[i - 1] && ways[i] == ways[i - 2])) }
        }
    }

    @Test func inCareAndAsACalmStillHerHeadStaysWithThem() throws {
        for conditions in [AliveConditions(care: true), AliveConditions(reduceMotion: true), AliveConditions(lowPower: true),
                           AliveConditions(luminanceReduced: true)] {
            let (frames, moves) = try Self.idle(seed: 4, seconds: 120, conditions: conditions)
            #expect(moves.isEmpty)
            #expect(frames.allSatisfy { $0.frame.look == .front && $0.pose.turn == 0 && $0.pose.nod == 0 && $0.pose.roll == 0 })
        }
        // It bites: with none of them she does turn.
        #expect(try Self.idle(seed: 4, seconds: 120).frames.contains { abs($0.pose.turn) > 6 })
    }

    /// Care lands while she looks away or leans: she comes back in a moment, nothing jumps, and then only breathes.
    @Test func careTakesHerBackWithoutAJump() throws {
        let (manifest, m) = try Self.parts()
        var run = try #require(BendRun(manifest: manifest, seed: 6, script: .idle))
        var before: VPoint?, most = 0.0, since: Double?
        let marks = BendBars.landmarks(m).map(\.point)
        var last: [VPoint] = []
        for _ in 0..<(60 * 60) {
            if since == nil, abs(before?.x ?? 0) > 6 { run.conditions = AliveConditions(care: true) }
            let (t, frame, pose) = run.next()
            before = VPoint(frame.look.turn, 0)
            if run.conditions.care, since == nil { since = t }
            let now = marks.map { BodyBend.Field(measures: m, pose: pose).drawn($0) }
            if let s = since {
                most = max(most, zip(now, last).map { ($0 - $1).length }.max() ?? 0)
                if t > s + 0.7 { #expect(pose.turn == 0 && pose.lean == 0 && pose.hipShift == 0 && pose.hair == 0) }
                if t > s + 3 { break }
            }
            last = now
        }
        #expect(since != nil)
        print("MEASURE head-turn care_begins_mid_look max_step_px=\(most) bar=4")
        #expect(most <= 4)
    }

    /// Off (the Watch, a square, no shader): every frame is what it was before any of this.
    @Test func whereSheCannotTurnNothingChanges() {
        var plain = AliveDirector(seed: 9, start: 0)
        for n in 0..<(60 * 60) {
            let f = plain.frame(at: Double(n) / 60, state: .idle)
            #expect(f.look == .front && f.lookReason == nil && f.bend == nil)
        }
        #expect(plain.moves.isEmpty)
    }

    @Test func underABendThePictureIsDrawnAtRestAndHerBounceIsKept() {
        var director = AliveDirector(seed: 2, start: 0)
        var bounced = 0.0
        for n in 0..<240 {
            let f = director.frame(at: Double(n) / 60, state: .happy)
            #expect(f.flat.headRoll == 0 && f.flat.scale == 1 && f.flat.bobY == 0 && f.flat.swayDegrees == 0)
            #expect(f.flat.eyes == f.eyes && f.flat.mouth == f.mouth && f.flat.body.clip == f.body.clip)
            #expect(f.bounce <= 1e-12 && f.bounce >= -4.0001)
            bounced = min(bounced, f.bounce)
        }
        #expect(bounced < -3.9)
        var quiet = AliveDirector(seed: 2, start: 0)
        for n in 0..<240 { #expect(abs(quiet.frame(at: Double(n) / 60, state: .idle).bounce) < 1e-12) }
    }

    /// Her head on a gesture's frame: the face the field turns is where that frame has it, and her parts stay in order.
    @Test func theFieldFollowsHerHeadOnAGesture() throws {
        let (_, m) = try Self.parts()
        #expect(m.headMoved(by: VPoint(0, 0)) == m)
        let near = m.headMoved(by: VPoint(9, -7))
        #expect(near.faceX == m.faceX + 9 && near.neckY == m.neckY - 7 && near.shoulderY == m.shoulderY)
        for far in [VPoint(400, 300), VPoint(-400, -300)] {
            let held = m.headMoved(by: far)
            #expect(held.problem == nil && held != m && abs(held.faceX - m.faceX) < m.shoulderHalf)
        }
    }
}
