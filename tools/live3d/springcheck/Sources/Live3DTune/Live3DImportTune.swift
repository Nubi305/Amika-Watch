import Foundation

/// What "Import Her 3D Model" keeps after VRMModelCheck passes a file (review-52 on round 3): the tuned model; the file
/// as it is only when it has no long springs to tune; or nothing, with a reason, for any other failure: a file VRMKit
/// cannot load is never kept, since the kept model loads at every launch of the 3D look. The tuner gets a time budget
/// and stops when the import is cancelled (Remove, Delete All).
public enum Live3DImportTune {
    /// Seconds the spring grid may take on the phone.
    public static let budget: TimeInterval = 20

    public enum Outcome: Sendable {
        case tuned(SpringTuner.Result)
        /// Nothing to tune: kept as it is.
        case untuned
        case refused(Refusal)
        case cancelled
    }

    public enum Refusal: Sendable, Equatable {
        /// VRMKit could not load it, or it is not VRM 1.0 by its own reading.
        case unloadable
    }

    public static func run(_ data: Data, budget: TimeInterval = budget) async -> Outcome {
        do {
            return .tuned(try await SpringTuner.tune(data, budget: budget))
        } catch SpringTuner.Problem.noSprings {
            return .untuned
        } catch is CancellationError {
            return .cancelled
        } catch {
            return .refused(.unloadable)
        }
    }
}
