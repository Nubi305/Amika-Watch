// docs/briefs/crash-proof.md, crash-audit items 9 and 10: the frames a converted audio buffer needs.
// Each tap sized its buffer as `AVAudioFrameCount(frames * to / from) + pad`. A route change can hand a tap a 0 Hz
// format (a stale input format); the division is then infinite and the conversion to AVAudioFrameCount traps.
// Here a rate that is not a positive number, or a count past AVAudioFrameCount, is no buffer: the tap drops it.

public enum AudioFrames {
    /// Frames for `frames` samples at `from` Hz converted to `to` Hz, plus `pad`; nil when a rate is zero, negative
    /// or not a number, or the count is past UInt32 (AVAudioFrameCount).
    public static func capacity(frames: Int, from: Double, to: Double, pad: Int = 32) -> UInt32? {
        guard frames >= 0, pad >= 0, from > 0, to > 0, from.isFinite, to.isFinite else { return nil }
        let count = (Double(frames) * to / from).rounded(.down) + Double(pad)
        guard count.isFinite, count <= Double(UInt32.max) else { return nil }
        return UInt32(count)
    }

    /// A format a tap can be installed with: a positive, finite rate and at least one channel.
    public static func usable(rate: Double, channels: UInt32) -> Bool {
        rate > 0 && rate.isFinite && channels > 0
    }
}
