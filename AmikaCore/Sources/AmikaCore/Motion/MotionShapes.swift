// Made by tools/live3d/beats.py: change the shapes there and run it again.

/// The shapes her arms make, solved to where the hand goes (tools/live3d/beats.py). A shape for one hand is her right
/// one's; the left one's is its mirror image.
extension ArmShape {
    /// Both hands open towards the person.
    static let open = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 6.6, yaw: 8.5, roll: 65.6),
                    lower: BoneAngles(pitch: -93, yaw: 84.2), hand: BoneAngles(pitch: -1.2, yaw: 33.1, roll: 4.1), curl: 12),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 9.2, yaw: -5.6, roll: -62.6),
                    lower: BoneAngles(pitch: -95.6, yaw: -91.3), hand: BoneAngles(pitch: -0.6, yaw: -35.2, roll: -1.8), curl: 15))
    static let openBefore = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 16.1, yaw: 11.8, roll: 68.2),
                    lower: BoneAngles(pitch: -85.6, yaw: 107), hand: BoneAngles(pitch: 3.9, yaw: 39.1, roll: -11.1), curl: 18),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 18.3, yaw: -8.5, roll: -64.7),
                    lower: BoneAngles(pitch: -87.8, yaw: -113.5), hand: BoneAngles(pitch: 4.9, yaw: -41.2, roll: 13.1), curl: 21))
    /// One hand held out, palm up.
    static let offer = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -3.7, yaw: 7.9, roll: 66.1),
                    lower: BoneAngles(pitch: -92.5, yaw: 87), hand: BoneAngles(pitch: 0.2, yaw: 24.6, roll: -1), curl: 13))
    static let offerBefore = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 8.2, yaw: 12, roll: 70.3),
                    lower: BoneAngles(pitch: -82.7, yaw: 115.8), hand: BoneAngles(pitch: 5.5, yaw: 30.1, roll: -20.1), curl: 19))
    /// A small count: the forefinger up before her.
    static let count = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -0.1, yaw: 11.1, roll: 61.6),
                    lower: BoneAngles(pitch: 14.5, yaw: 117.7), hand: BoneAngles(pitch: 8, yaw: 27, roll: -32.7), curl: 62, points: true))
    static let countBefore = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -2.6, yaw: 8.3, roll: 60.4),
                    lower: BoneAngles(pitch: 14.1, yaw: 131.7), hand: BoneAngles(pitch: 3.4, yaw: 13.6, roll: -28), curl: 68, points: true))
    /// Her hand on her chest.
    static let herself = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 24.5, yaw: 38.1, roll: 38.8),
                    lower: BoneAngles(pitch: -54.7, yaw: 135.2), hand: BoneAngles(pitch: -3.4, yaw: 15.2, roll: 25), curl: 10))
    static let herselfBefore = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 20.2, yaw: 35.8, roll: 36.9),
                    lower: BoneAngles(pitch: -59, yaw: 112.1), hand: BoneAngles(pitch: -9.3, yaw: 22.4, roll: 44.7), curl: 16))
    /// An open hand towards the person.
    static let you = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -18.1, yaw: 24.9, roll: 66.7),
                    lower: BoneAngles(pitch: -62.7, yaw: 85.3), hand: BoneAngles(pitch: 1.5, yaw: 11.7, roll: -14.9), curl: 12))
    static let youBefore = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 2.3, yaw: 13.2, roll: 66.5),
                    lower: BoneAngles(pitch: -63.5, yaw: 116.9), hand: BoneAngles(pitch: 1.1, yaw: 5.7, roll: -21.5), curl: 18))
    /// Both palms up and out, shoulders lifted.
    static let shrug = ArmShape(
        right: Arm(shoulder: BoneAngles(roll: -9), upper: BoneAngles(pitch: 4.6, yaw: -23.7, roll: 65.5),
                    lower: BoneAngles(pitch: -98.6, yaw: 103.3), hand: BoneAngles(pitch: 0.7, yaw: 28.3, roll: -2.9), curl: 14),
        left: Arm(shoulder: BoneAngles(roll: 8), upper: BoneAngles(pitch: 5.2, yaw: 16.9, roll: -66.8),
                    lower: BoneAngles(pitch: -99, yaw: -98.4), hand: BoneAngles(pitch: 0.3, yaw: -29.9, roll: 0.9), curl: 18),
        body: [.neck: BoneAngles(roll: 1.6), .head: BoneAngles(pitch: -1, roll: 4)])
    static let shrugBefore = ArmShape(
        right: Arm(shoulder: BoneAngles(roll: -9), upper: BoneAngles(pitch: 15.3, yaw: -13.2, roll: 67.9),
                    lower: BoneAngles(pitch: -95.4, yaw: 107.8), hand: BoneAngles(yaw: 41.2, roll: 0.1), curl: 20),
        left: Arm(shoulder: BoneAngles(roll: 8), upper: BoneAngles(pitch: 14.1, yaw: 5.9, roll: -69.8),
                    lower: BoneAngles(pitch: -96.3, yaw: -101.6), hand: BoneAngles(pitch: -0.7, yaw: -42.6, roll: -1.8), curl: 24))
    /// One hand sweeping away, palm down.
    static let aside = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 10.6, yaw: -4.5, roll: 49.7),
                    lower: BoneAngles(pitch: 20.3, yaw: 74.8), hand: BoneAngles(pitch: -4.7, yaw: -15.5, roll: -33.3), curl: 14))
    static let asideBefore = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 11.1, yaw: 17.3, roll: 60.4),
                    lower: BoneAngles(pitch: 41.6, yaw: 102.7), hand: BoneAngles(pitch: -12.5, yaw: -60.9, roll: -21.1), curl: 20))
    /// The hand turning over beside her.
    static let small = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 14.1, yaw: 3.5, roll: 69),
                    lower: BoneAngles(pitch: -59, yaw: 70), hand: BoneAngles(pitch: -3.4, yaw: 24.6, roll: 15.7), curl: 20))
    static let smallBefore = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 22, yaw: 0.6, roll: 68.2),
                    lower: BoneAngles(pitch: -58.1, yaw: 85.4), hand: BoneAngles(pitch: -1.9, yaw: 21.6, roll: 9.7), curl: 26))
    /// One hand over the back of the other.
    static let clasp = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 4.6, yaw: 58.5, roll: 67.9),
                    lower: BoneAngles(pitch: -18.2, yaw: 64.4), hand: BoneAngles(pitch: -2.4, yaw: 7.1, roll: 37.5), curl: 11, together: 1),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 12, yaw: -58.1, roll: -74.7),
                    lower: BoneAngles(pitch: -10.1, yaw: -71.5), hand: BoneAngles(pitch: -2.7, yaw: -10, roll: -30.5), curl: 14, together: 1))
    static let claspBefore = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -2.6, yaw: 60.5, roll: 59.7),
                    lower: BoneAngles(pitch: -25.4, yaw: 56.3), hand: BoneAngles(pitch: -2.2, yaw: 5.7, roll: 42.7), curl: 17, together: 1),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 5.7, yaw: -57.6, roll: -66.4),
                    lower: BoneAngles(pitch: -18.3, yaw: -67.8), hand: BoneAngles(pitch: -2.1, yaw: -6.5, roll: -35.3), curl: 20, together: 1))
    /// The same, the upper hand drawn up along the lower.
    static let rub = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 4.3, yaw: 58.5, roll: 67.6),
                    lower: BoneAngles(pitch: -19.9, yaw: 69), hand: BoneAngles(pitch: -0.8, yaw: 2.6, roll: 36.3), curl: 9, together: 1),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 12, yaw: -58.1, roll: -74.7),
                    lower: BoneAngles(pitch: -10.1, yaw: -71.5), hand: BoneAngles(pitch: -2.7, yaw: -10, roll: -30.5), curl: 14, together: 1))
    /// A hand at her chin, the other under the elbow.
    static let chin = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -50.9, yaw: 52, roll: 51.1),
                    lower: BoneAngles(pitch: -27.4, yaw: 125), hand: BoneAngles(pitch: -0.2, yaw: 2, roll: 10.9), curl: 48, points: true),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 13.1, yaw: -52.7, roll: -64.2),
                    lower: BoneAngles(pitch: -123.1, yaw: -107.7), hand: BoneAngles(pitch: -0.9, yaw: 22.2, roll: 4.5), curl: 26),
        body: [.neck: BoneAngles(roll: 2), .head: BoneAngles(pitch: 1.5, roll: 5), .chest: BoneAngles(pitch: 0.8, roll: -0.6)])
    /// Her fingers against her cheek.
    static let cheek = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -61.2, yaw: 43.6, roll: 25.8),
                    lower: BoneAngles(pitch: -49.3, yaw: 132.4), hand: BoneAngles(pitch: 1.6, yaw: 12.7, roll: -14), curl: 26),
        body: [.neck: BoneAngles(roll: -2), .head: BoneAngles(roll: -6), .chest: BoneAngles(roll: 0.8)])
    /// One hand holding the other arm.
    static let elbow = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -12.9, yaw: 75.3, roll: 73.7),
                    lower: BoneAngles(pitch: -13.2, yaw: 72), hand: BoneAngles(pitch: -3.3, yaw: 10.7, roll: 34.6), curl: 34),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 8.3, yaw: -28.8, roll: -75.5),
                    lower: BoneAngles(pitch: -13.7, yaw: -17.7), hand: BoneAngles(pitch: 0.6, yaw: 4.7, roll: -15.4), curl: 22),
        body: [.neck: BoneAngles(pitch: -1, roll: 1), .head: BoneAngles(pitch: -3, roll: 3)])
    /// Fingers before her mouth, the other hand at her waist.
    static let giggle = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: -53.6, yaw: 53.8, roll: 21.4),
                    lower: BoneAngles(pitch: -94.6, yaw: 129), hand: BoneAngles(pitch: -1.1, yaw: -18.6, roll: -6.5), curl: 18),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 19.1, yaw: -51.8, roll: -64.2),
                    lower: BoneAngles(pitch: -27, yaw: -101.9), hand: BoneAngles(pitch: -3.4, yaw: -11.6, roll: -32.3), curl: 20))
    /// A hand to her chest, the other across her belly.
    static let laugh = ArmShape(
        right: Arm(shoulder: .zero, upper: BoneAngles(pitch: 9.5, yaw: 36.6, roll: 42),
                    lower: BoneAngles(pitch: -64.1, yaw: 138.7), hand: BoneAngles(pitch: -0.9, yaw: 4.8, roll: 21.1), curl: 16),
        left: Arm(shoulder: .zero, upper: BoneAngles(pitch: 24.2, yaw: -50.5, roll: -64.6),
                    lower: BoneAngles(pitch: -20.4, yaw: -97.9), hand: BoneAngles(pitch: -3.9, yaw: -12.7, roll: -34), curl: 16))
}
