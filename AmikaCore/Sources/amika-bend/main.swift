// amika-bend: her bent body's field as files, and its bars measured (docs/briefs/live-bend.md). Not shipped in the apps.
//
//   swift run -c release amika-bend field --manifest <manifest.json> --out <folder>
//       [--measures name=value,...] [--poses <poses.json>] [--director idle:30 --fps 30 --seed 7] [--step 4]
//     Writes one <name>.f32 a pose and index.json (BendBars.index says the layout). Without --poses or --director:
//     the picture itself, each part at its limit, and everything at once. --director idle:<seconds> or
//     conversation:<seconds> writes the director's own frames (f00000.f32 ...), as the app would bend her. poses.json: [{"name": "...", "turn": 12, ...}]
//     with BodyBend.Pose's names (hip_shift, sink, lean, lean_in, breath, shrug, pelvis, shoulders, turn, nod, roll,
//     head_x, head_y, hair, skirt); lengths are canvas px of that manifest.
//   swift run -c release amika-bend measures --manifest <manifest.json> [--measures name=value,...]
//     Prints where the field takes her parts to be, by the names --measures corrects.
//   swift run -c release amika-bend bars [--manifest <manifest.json>] [--minutes 10] [--seeds 3]
//     Measures the brief's bars and prints them. Without --manifest: the made-up figure.
import AmikaBendKit
import AmikaCore
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("amika-bend: " + message + "\n").utf8))
    exit(2)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard !arguments.isEmpty else { fail("say field, measures or bars (the top of Sources/amika-bend/main.swift has the options)") }
let command = arguments.removeFirst()
var options: [String: String] = [:]
while !arguments.isEmpty {
    let name = arguments.removeFirst()
    guard name.hasPrefix("--"), !arguments.isEmpty else { fail("an option needs a value: \(name)") }
    options[String(name.dropFirst(2))] = arguments.removeFirst()
}

@MainActor func loadManifest() -> AliveManifest {
    guard let path = options["manifest"] else {
        guard let made = BendFigure.manifest() else { fail("the made-up figure does not decode") }
        return made
    }
    guard let data = FileManager.default.contents(atPath: path) else { fail("cannot read \(path)") }
    do { return try AliveManifest.decode(data) } catch { fail("\(path) is not a manifest the apps draw: \(error)") }
}

@MainActor func loadMeasures(_ manifest: AliveManifest) -> BodyBend.Measures {
    guard var measures = BodyBend.Measures(manifest: manifest) else { fail("the manifest needs full_body and head.pivot") }
    for pair in (options["measures"] ?? "").split(separator: ",") {
        let parts = pair.split(separator: "=")
        guard parts.count == 2, let value = Double(parts[1]), measures.set(String(parts[0]), to: value) else {
            fail("--measures: \(pair) is not name=value with one of: \(BodyBend.Measures.names.map(\.name).joined(separator: " "))")
        }
    }
    if let problem = measures.problem { fail("these measures cannot be bent: \(problem)") }
    return measures
}

@MainActor func number(_ name: String, _ fallback: Double) -> Double {
    guard let text = options[name] else { return fallback }
    guard let value = Double(text), value.isFinite, value > 0 else { fail("--\(name) needs a number above 0") }
    return value
}

func format(_ v: Double, _ digits: Int = 2) -> String { String(format: "%.\(digits)f", v) }

let manifest = loadManifest()
let measures = loadMeasures(manifest)

switch command {
case "measures":
    for entry in BodyBend.Measures.names { print("\(entry.name)=\(format(measures[keyPath: entry.path], 3))") }

case "field":
    guard let out = options["out"] else { fail("field needs --out <folder>") }
    let folder = URL(fileURLWithPath: out, isDirectory: true)
    let step = number("step", 4)
    var poses: [(name: String, pose: BodyBend.Pose)] = []
    if let path = options["poses"] {
        guard let data = FileManager.default.contents(atPath: path),
              let list = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { fail("\(path) is not a list of poses") }
        for (i, item) in list.enumerated() {
            var values: [String: Double] = [:]
            for (key, value) in item where key != "name" {
                guard let v = value as? Double else { fail("pose \(i): \(key) is not a number") }
                values[key] = v
            }
            guard let pose = BodyBend.Pose(named: values) else {
                fail("pose \(i) has a name that is none of: \(BodyBend.Pose.names.map(\.name).joined(separator: " "))")
            }
            poses.append((item["name"] as? String ?? String(format: "pose%04d", i), pose))
        }
    } else if let script = options["director"] {
        // A made-up stretch of her life, frame by frame (BendScript).
        let parts = script.split(separator: ":")
        guard parts.count == 2, let which = BendScript(rawValue: String(parts[0])), let seconds = Double(parts[1]), seconds > 0 else {
            fail("--director needs idle:<seconds> or conversation:<seconds>")
        }
        let fps = number("fps", 30)
        guard var run = BendRun(manifest: manifest, measures: measures, seed: UInt64(number("seed", 7)), script: which, fps: fps) else {
            fail("the manifest needs full_body and head.pivot")
        }
        for n in 0..<Int((seconds * fps).rounded()) { poses.append((String(format: "f%05d", n), run.next().pose)) }
    } else {
        poses = BendBars.presets(scale: measures.scale)
    }
    do {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var entries: [[String: Any]] = []
        for (name, pose) in poses {
            entries.append(try BendBars.write(BodyBend.Field(measures: measures, pose: pose), name: name, step: step, into: folder))
        }
        try BendBars.index(measures: measures, step: step, entries: entries).write(to: folder.appendingPathComponent("index.json"))
    } catch { fail("cannot write into \(out): \(error)") }
    print("amika-bend: \(poses.count) fields, a node every \(format(step, 2)) px, in \(out) (index.json says the layout)")

case "bars":
    let minutes = number("minutes", 10)
    let seeds = Int(number("seeds", 3))
    let tall = measures.feetY - measures.headTopY
    // No fold: every combination of the limits, over her and finer over her face and neck.
    let grid = BendBars.points(measures, cols: 20, rows: 40) + BendBars.facePoints(measures, side: 24)
    let corners = BendBars.foldAtCorners(measures, 0..<BendBars.cornerCount, points: grid)
    print("MEASURE bend fold corners=\(BendBars.cornerCount) points=\(grid.count) least_determinant=\(format(corners.least, 4)) "
        + "at=(\(format(corners.at.x, 0)),\(format(corners.at.y, 0))) bar=0.35")
    if options["verbose"] != nil { print(corners.pose.named.sorted { $0.key < $1.key }.map { "\($0.key)=\(format($0.value))" }.joined(separator: " ")) }
    for seed in 1...max(1, seeds) {
        for script in BendScript.allCases {
            guard let m = BendBars.motion(manifest: manifest, measures: measures, seed: UInt64(seed), script: script,
                                          seconds: minutes * 60, foldEvery: 1) else { fail("no run") }
            print("MEASURE bend motion script=\(script.rawValue) seed=\(seed) minutes=\(format(minutes, 1)) "
                + "least_determinant=\(format(m.fold.least, 4)) max_step_px=\(format(m.maxStep, 3)) at=\(m.maxStepPoint) "
                + "t=\(format(m.maxStepAt, 2)) state=\(m.maxStepState.rawValue) feet_step_px=\(format(m.feetStep, 4)) "
                + "feet_offset_px=\(format(m.feetOffset, 4))")
        }
        guard let idle = BendBars.motion(manifest: manifest, measures: measures, seed: UInt64(seed), script: .idle, seconds: 30,
                                         foldEvery: 1) else { fail("no run") }
        func line(_ name: String, _ bent: BendBars.Track, _ today: BendBars.Track) -> String {
            "\(name)_travel=\(format(100 * bent.travel / tall, 2))% \(name)_hold_ms=\(format(1000 * bent.longestHold, 0)) "
                + "today_\(name)_travel=\(format(100 * today.travel / tall, 2))% today_\(name)_hold_ms=\(format(1000 * today.longestHold, 0))"
        }
        print("MEASURE bend alive idle_30s seed=\(seed) " + line("shoulder", idle.shoulder, idle.todayShoulder) + " "
            + line("head", idle.head, idle.todayHead) + " bars: travel>=1.2% hold<=200ms")
    }

default:
    fail("say field, measures or bars")
}
