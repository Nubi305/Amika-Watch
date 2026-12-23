import Foundation

// A feeling of hers as a pack draws it (the lead, 2026-12-23: the person says yes to her drawn feelings one at a time,
// and a new drawing must need no new app). The pack's manifest names, for each feeling, one state per layer
// (`feelings`, art/MANIFEST.md "Feelings"); the frame says which feeling shows and how much (AliveFrame.felt). A feeling
// the pack has no set for, or a state it names and does not have, is shown with the nearest states it does have, and
// a layer with none of them stays as it was: never a blank face.

extension AliveManifest {
    /// The nearest a pack without its own drawing of a feeling has, layer by layer (the states of art/MANIFEST.md).
    static let nearest: [Feeling: Emotion] = [
        .smile: ["mouth": "smile"], .happy: ["mouth": "smile"],
        .laughing: ["eyes": "happy_closed", "brows": "raised", "mouth": "smile", "blush": "on"],
        .tender: ["mouth": "smile", "blush": "on"], .shy: ["mouth": "smile", "blush": "on"],
        .sad: ["brows": "sad", "mouth": "frown"], .surprised: ["mouth": "o"], .cross: ["brows": "raised", "mouth": "closed"],
    ]

    /// The feelings a pack may draw as sets of their own, under these names, in the order they are asked for.
    public static let packFeelings: [Feeling] = [.sad, .laughing, .tender, .surprised, .shy, .thinking, .cross]

    /// What this pack draws in `layer` for `feeling`: its own state, else the nearest it has; nil: nothing of its own.
    /// A set of the pack's is the whole of that feeling: a layer it leaves out is not filled in.
    public func state(_ layer: String, for feeling: Feeling) -> (name: String, patch: Patch)? {
        guard let states = layers[layer]?.states else { return nil }
        if let set = feelings?[feeling.packName], !set.isEmpty {
            guard let name = set[layer] else { return nil }
            if let patch = states[name] { return (name, patch) }
        }
        guard let name = Self.nearest[feeling]?[layer], let patch = states[name] else { return nil }
        return (name, patch)
    }

    /// The mouth that rests between the sounds she makes with `feeling`: its own, but a smile for a laugh and a closed
    /// one for surprise (a mouth drawn open between two sounds would read as a sound).
    private func talkingMouth(_ feeling: Feeling) -> Patch? {
        guard feeling.opensMouth else { return state("mouth", for: feeling)?.patch }
        return feeling == .laughing ? layers["mouth"]?.states["smile"] : nil
    }

    /// The patches with her feelings on them, in the order the players draw: eyes, brows, mouth, blush. Each of a
    /// feeling's states fades in over what is there and out again; eyes drawn shut close and open through half lids.
    func feltPatches(for frame: AliveFrame) -> [DrawnPatch] {
        let felt = [frame.feltBefore, frame.felt].compactMap { $0 }
        var out = feltEyes(frame, felt)

        var browShare = min(1, max(0, frame.browMix)), blushShare = 1.0
        let plainBlush = blush(frame.blush)
        var overBrows: [DrawnPatch] = [], overBlush: [DrawnPatch] = []
        for f in felt {
            if let own = state("brows", for: f.feeling) {
                browShare *= 1 - f.strength
                if own.patch.file != nil { overBrows.append(DrawnPatch(patch: own.patch, opacity: f.strength)) }
            } else if frame.brows == .worried, f.feeling.smiles {
                browShare *= 1 - f.strength
            }
            if let own = state("blush", for: f.feeling) {
                if own.patch == plainBlush { continue }   // it is there already
                blushShare *= 1 - f.strength
                if own.patch.file != nil { overBlush.append(DrawnPatch(patch: own.patch, opacity: f.strength)) }
            } else if !f.feeling.smiles {
                blushShare *= 1 - f.strength
            }
        }
        if let plain = brows(frame.brows) { out.append(DrawnPatch(patch: plain, opacity: browShare)) }
        out += overBrows
        out += feltMouth(frame, felt)
        if let plain = plainBlush { out.append(DrawnPatch(patch: plain, opacity: blushShare)) }
        out += overBlush
        return out.filter { $0.opacity > 0.004 }
    }

    private func feltEyes(_ frame: AliveFrame, _ felt: [FeltShow]) -> [DrawnPatch] {
        func only(_ patch: Patch?) -> [DrawnPatch] { patch.map { [DrawnPatch(patch: $0, opacity: 1)] } ?? [] }
        let own = felt.compactMap { f in state("eyes", for: f.feeling).map { (f, $0) } }
        guard let lids = own.first?.0.lids else { return only(eyes(frame.eyes)) }
        // Shut eyes come and go as lids do, and what is under them is seen only once they are up again.
        let shut = own.filter { $0.1.name.hasSuffix("closed") }.max { $0.0.strength < $1.0.strength }
        if let shut, shut.0.strength >= 0.35 { return only(shut.0.strength >= 0.65 ? shut.1.patch : eyes(.half)) }
        guard lids != .closed, lids != .half else { return only(eyes(lids)) }   // she blinks, whatever she feels
        return only(eyes(lids)) + own.compactMap { f, eye in
            eye.patch.file == nil || eye.name.hasSuffix("closed") ? nil : DrawnPatch(patch: eye.patch, opacity: f.strength)
        }
    }

    private func feltMouth(_ frame: AliveFrame, _ felt: [FeltShow]) -> [DrawnPatch] {
        func rests(_ mouth: AliveMouth) -> Bool { mouth == .closed || mouth == .smile || mouth == .frown }
        func resting(_ plain: AliveMouth) -> [DrawnPatch] {
            var share = 1.0
            var over: [DrawnPatch] = []
            for f in felt {
                let own = state("mouth", for: f.feeling)?.patch, talking = talkingMouth(f.feeling)
                if own.map({ $0.file == nil }) ?? (plain == .smile && !f.feeling.smiles) { share *= 1 - f.strength }
                if let talking, talking.file != nil { over.append(DrawnPatch(patch: talking, opacity: f.strength)) }
                if let own, own.file != nil, own != talking {
                    over.append(DrawnPatch(patch: own, opacity: f.strength * (f.feeling.opensMouth ? f.free : 1)))
                }
            }
            // A mouth all there is the only one: a wider one under it would show past its corners.
            let all = (mouth(plain).map { [DrawnPatch(patch: $0, opacity: share)] } ?? []) + over
            return Array(all[(all.lastIndex { $0.opacity > 0.999 } ?? 0)...])
        }
        let mix = frame.mouthFrom == nil ? 1 : min(1, max(0, frame.mouthMix))
        let atRest = frame.state != .talking || rests(frame.mouth)
        if atRest {
            let rest = resting(frame.mouth)
            guard let from = frame.mouthFrom, mix < 1, !rests(from), let old = mouth(from) else { return rest }
            let covered = (rest.map(\.opacity).max() ?? 0) > 0.999
            return [DrawnPatch(patch: old, opacity: covered ? 1 : 1 - mix)]
                + rest.map { DrawnPatch(patch: $0.patch, opacity: $0.opacity * mix) }
        }
        let to = mouth(frame.mouth)
        var out: [DrawnPatch] = []
        if let from = frame.mouthFrom, mix < 1 {
            if rests(from) {
                out = resting(from)
            } else if let old = mouth(from), old != to {
                out = [DrawnPatch(patch: old, opacity: to == nil ? 1 - mix : 1)]
            }
        }
        if let to { out.append(DrawnPatch(patch: to, opacity: mix)) }
        return out
    }
}
