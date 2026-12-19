import Foundation
import Live3DTune

// springcheck --tune IN.vrm OUT.vrm: tunes IN's long springs (Live3DTune) and writes OUT. IN is never changed.
// springcheck IN.vrm: prints the checks without tuning.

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
        try result.tuned.write(to: output)
    } else if args.count == 1 {
        let checks = try await SpringTuner.measure(try Data(contentsOf: URL(fileURLWithPath: args[0])))
        checks.forEach { print(line($0)) }
        print("Passing: \(checks.filter(\.passes).count)/\(checks.count)")
    } else {
        print("usage: springcheck IN.vrm | springcheck --tune IN.vrm OUT.vrm")
        exit(2)
    }
} catch {
    FileHandle.standardError.write(Data("springcheck: \(error)\n".utf8))
    exit(1)
}
