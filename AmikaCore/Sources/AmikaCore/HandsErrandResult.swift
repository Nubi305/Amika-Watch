import Foundation

// The lead's review of errands steps 3-7, SHOULD 2: what an errand gave back. Before, a successful errand line came
// back through `act`'s "failed" slot, so the turn read as refused and the raw Wikipedia or Maps text was filed as her
// own words (history, and the outbox to the Mac). Now an errand says which it was: an answer, or her true line for what
// failed. Text fetched from outside (Wikipedia, Apple Maps, Open-Meteo) goes into her history quoted and marked with
// where it came from, never as her own claim.

public struct HandsErrandResult: Sendable, Equatable {
    /// What she says.
    public var line: String
    /// iOS or the service refused or failed: the turn is refused (HandsOutcome.refused).
    public var failed: Bool
    /// Where fetched words in `line` came from; nil when the line is all hers (a fixed line, a refusal).
    public var source: String?

    public init(line: String, failed: Bool, source: String? = nil) {
        self.line = line
        self.failed = failed
        self.source = source
    }

    public static func failed(_ line: String) -> HandsErrandResult { HandsErrandResult(line: line, failed: true) }
    public static func answered(_ line: String, from source: String? = nil) -> HandsErrandResult {
        HandsErrandResult(line: line, failed: false, source: source)
    }

    /// Her history line: fetched text quoted and marked as fetched; her own lines as they are.
    public var historyLine: String {
        guard let source else { return line }
        let quoted = line.replacingOccurrences(of: "\"", with: "'")
        return "[Fetched from \(source), quoted, not my own words] \"\(quoted)\""
    }

    /// The reply as the turn files it: her line, its history line, and no actions left to act on.
    public func reply() -> HandsReply { HandsReply(text: line, history: source == nil ? nil : historyLine) }

    public static let wikipedia = "Wikipedia"
    public static let maps = "Apple Maps"
    public static let openMeteo = "Open-Meteo"
}

public extension HandsWeather {
    /// The weather's line as an errand result: the service's numbers are fetched, the refusals are hers.
    static func result(_ line: String) -> HandsErrandResult {
        [locationDenied, noLocation, unavailable].contains(line) ? .failed(line) : .answered(line, from: HandsErrandResult.openMeteo)
    }
}

public extension HandsPlaces {
    static func result(_ line: String) -> HandsErrandResult {
        [locationDenied, noLocation, unavailable].contains(line) ? .failed(line) : .answered(line, from: HandsErrandResult.maps)
    }
}

public extension HandsFacts {
    /// Only "Wikipedia says: …" holds the page's words; a withheld page or a missing one is her own line.
    static func result(_ line: String) -> HandsErrandResult {
        if line == unavailable { return .failed(line) }
        return line.hasPrefix("Wikipedia says: ") ? .answered(line, from: HandsErrandResult.wikipedia) : .answered(line)
    }
}
