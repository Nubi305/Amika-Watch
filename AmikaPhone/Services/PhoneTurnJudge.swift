// voice-turns (docs/briefs/voice-turns.md item 1): Smart Turn v3.2 (BSD-2-Clause) on the iPhone, through Core ML.
// AmikaCore TurnEnd decides; this only answers its asks: P(the turn is complete) for the turn's last 8 s, from
// AmikaCore SmartTurnFeatures (the Linux judge's features, matched in tests). The file comes through phone-ship's
// manifest (PhoneModels/phone_models.json, entry "smart_turn"); it is pending until a Core ML build is on Hugging Face,
// and until then `isReady` is false and the iPhone ends a turn after 1.5 s of quiet, as before.
// Written on Linux; compiled by the macOS CI. Not measured: the model's time on the phone, and its answers there.
import CoreML
import Foundation
import AmikaCore
import os

final class PhoneTurnJudge: @unchecked Sendable {
    static let shared = PhoneTurnJudge()

    /// The compiled model, as the manifest's file unpacks (Application Support/PhoneModels/turn/).
    static let compiledName = "smart-turn-v3.2.mlmodelc"
    private static let log = Logger(subsystem: "amika.phone", category: "turn")

    private let lock = NSLock()
    private var model: MLModel?
    private var tried = false

    /// The manifest's entry is filled in and its model loads: turns are judged by meaning.
    var isReady: Bool { loaded() != nil }

    private func loaded() -> MLModel? {
        lock.withLock {
            if tried { return model }
            tried = true
            guard PhoneModels.manifest?.model("smart_turn")?.isReady == true else { return nil }
            let url = PhoneModels.directory.appendingPathComponent("turn/\(Self.compiledName)", isDirectory: true)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            let configuration = MLModelConfiguration()
            configuration.computeUnits = .cpuAndNeuralEngine
            model = try? MLModel(contentsOf: url, configuration: configuration)
            if model == nil { Self.log.error("smart turn: the model did not load") }
            return model
        }
    }

    /// P(complete) for 16-bit PCM at `sampleRate` (16 kHz from the Watch), or nil (no model, another rate, an error):
    /// TurnEnd then waits for its cap. Off the main actor.
    func probability(pcm16: Data, sampleRate: Int) async -> Double? {
        guard sampleRate == SmartTurnFeatures.sampleRate, let model = loaded() else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> Double? in
            let features = SmartTurnFeatures.logMel(pcm16: pcm16)
            guard let input = try? MLMultiArray(shape: [1, NSNumber(value: SmartTurnFeatures.mels),
                                                        NSNumber(value: SmartTurnFeatures.frames)], dataType: .float32)
            else { return nil }
            let pointer = input.dataPointer.bindMemory(to: Float.self, capacity: features.count)
            for i in 0..<features.count { pointer[i] = features[i] }
            guard let provider = try? MLDictionaryFeatureProvider(dictionary: ["input_features": input]),
                  let out = try? await model.prediction(from: provider),
                  let name = out.featureNames.first, let value = out.featureValue(for: name)?.multiArrayValue,
                  value.count > 0 else { return nil }
            return value[0].doubleValue
        }.value
    }
}
