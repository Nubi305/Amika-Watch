import Foundation

/// A Double from outside the app (a weather server's JSON, Health, a sensor) as a whole number, without the trap
/// `Int(x)` has: Swift traps on NaN, on infinity and on any value past Int's range, and a weather answer of `1e300`
/// degrees is a finite Double that decodes. Not a number reads as 0; anything past ±1e15 (far beyond any real
/// reading, and well inside Int's ±9.2e18) is held there (crash-proof).
public enum WholeNumber {
    public static let limit = 1e15

    public static func of(_ x: Double, _ rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero) -> Int {
        guard !x.isNaN else { return 0 }
        return Int(Swift.min(limit, Swift.max(-limit, x.rounded(rule))))
    }
}
