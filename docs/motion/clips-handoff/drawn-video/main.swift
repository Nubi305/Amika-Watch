import AmikaCore
import Foundation

// drawn talk MANIFEST LINE.json LINE.wav OUT.json SEED   her drawn figure through one reply, as AliveDirectorBox plays it
// drawn idle MANIFEST                                     540,000 idle frames (2.5 hours at 60 a second)
let args = Array(CommandLine.arguments.dropFirst())
let manifest = try AliveManifest.decode(Data(contentsOf: URL(fileURLWithPath: args[1])))
#if NEW
let measures = BodyBend.Measures(manifest: manifest)!
#endif

func director(_ seed: UInt64) -> AliveDirector {
    var d = AliveDirector(seed: seed, start: 0)
    d.headTurnLimit = manifest.headTurnLimit
    #if NEW
    d.turnsHead = true
    #endif
    return d
}
let conditions = AliveConditions(hour: 15)

if args[0] == "idle" {
    var d = director(7), sum = 0.0
    #if NEW
    var driver = BodyBend.Driver(measures: measures, headTurnLimit: manifest.headTurnLimit, seed: 7)
    #endif
    for i in 0..<540_000 {
        let t = Double(i) / 60
        let f = d.frame(at: t, state: .idle, speech: nil, conditions: conditions)
        sum += f.headRoll
        #if NEW
        if args.count < 3 { sum += driver.pose(for: f, at: t, breathOnly: BodyBend.Driver.breathOnly(conditions)).turn }
        #endif
    }
    print("idle", sum)
    exit(0)
}

struct Line: Decodable { struct T: Decodable { var p: String; var s: Double; var e: Double }; var text: String; var timings: [T] }
let line = try JSONDecoder().decode(Line.self, from: Data(contentsOf: URL(fileURLWithPath: args[2])))
let wav = try Data(contentsOf: URL(fileURLWithPath: args[3])).dropFirst(44)
let samples: [Int16] = wav.withUnsafeBytes { raw in (0..<raw.count / 2).map { Int16(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * 2, as: Int16.self)) } }
let seed = UInt64(args[5])!, before = 0.5, seconds = Double(samples.count) / 24_000, after = 1.5

// Its sentences, each its own audio, as the reply's relay hands them on.
var texts: [String] = [], one = ""
for c in line.text { one.append(c); if ".!?".contains(c), !one.hasSuffix("sleep in."), !one.hasSuffix("back!") { texts.append(one.trimmingCharacters(in: .whitespaces)); one = "" } }
var parts: [[Line.T]] = [[]]
for t in line.timings {
    if t.p == " ", abs(t.e - t.s - 0.15) < 1e-3, parts[parts.count - 1].last?.p == "" { parts.append([]) } else { parts[parts.count - 1].append(t) }
}
if parts.last!.isEmpty { parts.removeLast() }
precondition(parts.count == texts.count, "\(parts.count) \(texts.count)")

var feed = VoiceFeed()
var d = director(seed)
#if NEW
final class Player {}
let player = Player(), owner = ObjectIdentifier(player)
var voice = VoiceLines(), follower = LineFollower(VoiceLines())
var driver = BodyBend.Driver(measures: measures, headTurnLimit: manifest.headTurnLimit, seed: seed)
let lines = zip(texts, parts).enumerated().map { i, x in
    let (from, to) = (x.1[0].s, i + 1 < parts.count ? parts[i + 1][0].s : seconds)
    return (start: before + from, line: SpokenLine(text: x.0, tokens: x.1.map { $0.p }, durations: x.1.map { Int((($0.e - $0.s) / 0.025).rounded()) },
                                                   samples: Array(samples[Int(from * 24_000)..<Int(to * 24_000)]), rate: 24_000))
}
// Each sentence is measured while the ones before it play, two ahead.
@MainActor func measure(_ i: Int) { if i < lines.count { let n = voice.build(lines[i].line.text); voice.built(lines[i].line, number: n) } }
for i in 0..<2 { measure(i) }
var next = 0
#endif
// She idles a while first, so nothing starts from the first frame.
let warm = 20.0
var out: [[String: Any]] = []
var on = false, off = false
for i in 0..<Int((warm + before + seconds + after) * 60) {
    let clock = Double(i) / 60, t = clock - warm
    if !on, t >= before {
        on = true
        feed.beginPCM(at: clock, nod: false); feed.append(samples: samples); feed.finishPCM()
    }
    if on, !off, t >= before + seconds {
        off = true; feed.end(at: clock)
        #if NEW
        voice.ended(owner: owner)
        #endif
    }
    #if NEW
    if next < lines.count, t >= lines[next].start {
        if next == 0 { for l in lines.dropFirst() { voice.waits(l.line.text, owner: owner) } }
        voice.began(lines[next].line.text, owner: owner, timed: true, at: lines[next].start + warm)
        next += 1
        measure(next + 1)
    }
    follower.follow(voice, &d, at: clock)
    #endif
    let talking = on && !off
    var f = d.frame(at: clock, state: talking ? .talking : .idle, speech: talking ? feed.shape(at: clock, played: t - before) : nil, conditions: conditions)
    _ = f.still
    #if NEW
    let pose = driver.pose(for: f, at: clock, breathOnly: false)
    f.bend = pose
    #endif
    guard t >= 0, i % 2 == 0 else { continue }
    var o: [String: Any] = ["t": t, "eyes": f.eyes.rawValue, "open": f.eyeOpenness, "gaze": [f.gazeX, f.gazeY], "mouth": f.mouth.rawValue, "mix": f.mouthMix,
                            "mouthOpen": f.mouthOpen, "brows": f.brows.rawValue, "roll": f.headRoll, "x": f.headX, "y": f.headY,
                            "torso": f.body.torsoRoll, "leanIn": f.body.leanIn, "hip": f.body.hipX]
    if let m = f.mouthFrom { o["from"] = m.rawValue }
    #if NEW
    o["brow"] = f.browMix
    let field = BodyBend.Field(measures: measures, pose: pose), step = 20.0
    var grid: [Double] = []
    for y in stride(from: 0.0, through: 1920, by: step) { for x in stride(from: 0.0, through: 1080, by: step) {
        let s = field.source(VPoint(x, y - f.bounce * 10.8)); grid += [((s.x - x) * 100).rounded() / 100, ((s.y - y) * 100).rounded() / 100]
    } }
    o["grid"] = grid
    o["look"] = [f.look.turn, f.look.nod, f.look.roll]
    o["pose"] = [pose.turn, pose.nod, pose.roll]
    #else
    let head = manifest.headPlacement(f)
    o["place"] = [head.roll, head.about.x, head.about.y, head.dx, head.dy]
    o["stretch"] = manifest.torsoStretch(f); o["bob"] = f.bobY; o["lean"] = manifest.figureLean(f)
    o["anchor"] = [manifest.leanAnchor.x * 1080, manifest.leanAnchor.y * 1920]
    #endif
    out.append(o)
}
#if NEW
print("moves", d.moves.filter { $0.at > warm }.map { String(format: "%.2f %@", $0.at - warm, $0.reason.rawValue) })
print("told", follower.told)
#endif
try JSONSerialization.data(withJSONObject: out).write(to: URL(fileURLWithPath: args[4]))
print(out.count, "frames")
