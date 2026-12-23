import Foundation

// Her behaviour on Home as one state machine (steal sweep #19, idea only, R-017). Each instant she is in exactly one
// state, read from what the parts say (HomeWander, TouchReply, her PetState, care), and only the listed next states
// may follow. The parts keep their own rules; this is the one place that says which changes are allowed, and the
// tests drive the real parts through long made-up days and check every change against it.
//
// Crisis first (R-2200, R-022): from any state, care goes straight to `calm`, and `calm` leads only home or to her
// talking (their clear turn ends the episode): she never walks, peeks, waves or calls straight out of care.
public enum HerBehaviour: String, Sendable, CaseIterable, Codable {
    case home, walking, stopped, peeking, touched, calling, talking, calm

    /// The states that may follow this one (staying is always allowed).
    public var next: Set<HerBehaviour> {
        switch self {
        case .home: [.walking, .touched, .calling, .talking, .calm]
        case .walking: [.stopped, .peeking, .home, .touched, .calling, .talking, .calm]
        case .stopped, .peeking: [.walking, .touched, .calling, .talking, .calm]
        case .touched: [.home, .walking, .stopped, .peeking, .touched, .calling, .talking, .calm]
        case .calling: [.home, .touched, .talking, .calm]
        case .talking: [.home, .walking, .stopped, .peeking, .touched, .calling, .calm]
        case .calm: [.home, .talking]   // care ends on their clear turn, so her answer may follow
        }
    }

    public func allows(_ next: HerBehaviour) -> Bool { next == self || self.next.contains(next) }

    /// Her state this instant, from the parts. Care wins; then a call for attention, a touch, her talking, the walk.
    public static func of(walk: WanderFrame, touch: TouchAnswer?, state: PetState, care: Bool) -> HerBehaviour {
        if care { return .calm }
        if touch == .callOut { return .calling }
        if let touch, touch != .calm { return .touched }
        switch state {
        case .listening, .listeningForWakeWord, .thinking, .talking: return .talking
        default: break
        }
        switch walk.phase {
        case .idle: return .home
        case .out, .back: return .walking
        case .pause: return walk.peeking ? .peeking : .stopped
        }
    }
}

/// Follows her behaviour and counts any change the machine does not allow (the tests ask for none).
public struct HerBehaviourWatch: Sendable, Equatable {
    public private(set) var current: HerBehaviour = .home
    public private(set) var refused: [String] = []

    public init() {}

    public mutating func saw(_ next: HerBehaviour) {
        if !current.allows(next) { refused.append("\(current.rawValue) -> \(next.rawValue)") }
        current = next
    }
}
