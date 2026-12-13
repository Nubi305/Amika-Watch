// Meaning vectors on the iPhone (phone-meaning; docs/MEANING.md): the app's one place that builds the meaning encoder.
// It is made from the crisis screen's already-read model (its loadedModel, never a load of its own) and the bundled
// meaning factors (PhoneModels/voice/meaning/<file>, 2.7 MB), and it always takes the screen's own gate
// (PhoneCrisisScreen.shared.gate), so a screening never waits on meaning work and meaning gives way to every one. It is
// rebuilt when the screen's model is replaced (MeaningFollowsScreen). No screen model, or no factors file: nil, and
// memory-see's sheet keeps ranking by words. Nothing here is logged. Nothing calls `near` yet.
// Written on Linux; compiled and judged by the macOS CI. On the iPhone itself: time, memory and battery not measured.
import AmikaCore
import Foundation

enum PhoneMeaning {
    /// The bundled factors, when the build put them in the app at the manifest's pinned size; else nil.
    static var factorsURL: URL? {
        guard let file = PhoneModels.manifest?.meaningFactors, let root = PhoneModels.bundledVoice else { return nil }
        let url = root.appendingPathComponent(file.local)
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue
        return size == file.size ? url : nil
    }

    /// Builds the encoder for a model and gate the crisis screen hands over; it never makes a gate of its own.
    static let follows = MeaningFollowsScreen { model, gate in
        guard let screenFile = PhoneCrisisScreen.modelURL, let factors = factorsURL else {
            throw MeaningEncoder.LoadError.missing
        }
        return try MeaningEncoder(model: model, screenFile: screenFile, factors: factors, gate: gate)
    }

    /// The ranker by meaning, for the screen as it is now (nil until its model is read, or without the factors).
    static var near: MeaningNear? { follows.near(for: PhoneCrisisScreen.shared) }
}
