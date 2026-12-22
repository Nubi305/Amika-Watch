import Foundation
import Live3DTune
import AmikaCore

// springcheck --tune IN.vrm OUT.vrm: tunes IN's long springs (Live3DTune) and writes OUT. IN is never changed.
// springcheck --tune IN.vrm OUT.json: writes the tune's choices and the SHA-256 of the file they make (SpringTuner.Tuning),
// which SpringTuner.apply rebuilds from IN.
// springcheck IN.vrm: prints the checks without tuning.
// springcheck --dump-motion OUT.json: her motion as the code makes it (MotionDump.swift), for tools/live3d/motion_judge.py.
// springcheck --dump-motion OUT.json MODEL.vrm: the same, standing on MODEL's legs, for a picture of MODEL.
// springcheck --dump-talk LINE.json OUT.json MODEL.vrm: her saying one recorded line (MotionDump.talk).
// springcheck --time-motion: what one frame of it costs this machine's CPU, microseconds (a release build).

func line(_ c: SpringTuner.Check) -> String {
    let lag = c.lag.map { String(format: "%4.0f ms", $0 * 1000) } ?? "   - ms"
    return String(format: "%@ %-28@ %-9@ %-5@ lag %@  overshoots %d  settled %.2f s  peak %.0f%%", c.passes ? "pass" : "FAIL",
                  c.name, c.driver, c.axis.rawValue, lag, c.overshoots, c.settle, c.peak * 100)
}

let args = Array(CommandLine.arguments.dropFirst())
do {
    if args.count == 3, args[0] == "--tune" {
        let input = URL(fileURLWithPath: args[1]), output = URL(fileURLWithPath: args[2])
        guard input.standardizedFileURL != output.standardizedFileURL else {
            FileHandle.standardError.write(Data("springcheck: OUT must not be IN; the input is never changed.\n".utf8))
            exit(2)
        }
        let result = try await SpringTuner.tune(try Data(contentsOf: input, options: .mappedIfSafe))
        print("Before:")
        result.before.forEach { print("  " + line($0)) }
        print("After:")
        result.after.forEach { print("  " + line($0)) }
        for c in result.choices {
            print("  \(c.name): " + (c.stiffnessScale.map { String(format: "stiffness x%.1f, drag %.2f", $0, c.dragForce ?? 0) } ?? "as it was"))
        }
        print("Passing: \(result.passingBefore)/\(result.before.count) before, \(result.passingAfter)/\(result.after.count) after")
        if output.pathExtension == "json" {
            let tuning = SpringTuner.Tuning(choices: result.choices, sha256: CrisisScreenSHA256.hex(result.tuned))
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(tuning).write(to: output)
        } else {
            try result.tuned.write(to: output)
        }
    } else if args.count == 2, args[0] == "--dump-motion" {
        try MotionDump.write(to: URL(fileURLWithPath: args[1]))
    } else if args.count == 3, args[0] == "--dump-motion" {
        let body = try await Live3DPoseDriver.body(of: try Data(contentsOf: URL(fileURLWithPath: args[2])))
        try MotionDump.write(to: URL(fileURLWithPath: args[1]), body: body)
    } else if args.count == 4, args[0] == "--dump-talk" {
        let body = try await Live3DPoseDriver.body(of: try Data(contentsOf: URL(fileURLWithPath: args[3])))
        try MotionDump.talk(URL(fileURLWithPath: args[1]), to: URL(fileURLWithPath: args[2]), body: body)
    } else if args == ["--time-motion"] {
        print(MotionDump.timed())
    } else if args.count == 1 {
        let checks = try await SpringTuner.measure(try Data(contentsOf: URL(fileURLWithPath: args[0])))
        checks.forEach { print(line($0)) }
        print("Passing: \(checks.filter(\.passes).count)/\(checks.count)")
    } else {
        print("usage: springcheck IN.vrm | springcheck --tune IN.vrm OUT.vrm|OUT.json | springcheck --dump-motion OUT.json [MODEL.vrm] | springcheck --dump-talk LINE.json OUT.json MODEL.vrm | springcheck --time-motion")
        exit(2)
    }
} catch {
    FileHandle.standardError.write(Data("springcheck: \(error)\n".utf8))
    exit(1)
}
