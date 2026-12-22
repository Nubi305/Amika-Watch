import Foundation

// The geometry of her body's skeleton and her art's rig (AliveBody.swift, BodyRig.swift): points, affine transforms and
// rects in one design space. Plain numbers, tested on Linux.

/// A point in the design space (x right, y down).
public struct VPoint: Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    public static func + (a: VPoint, b: VPoint) -> VPoint { VPoint(a.x + b.x, a.y + b.y) }
    public static func - (a: VPoint, b: VPoint) -> VPoint { VPoint(a.x - b.x, a.y - b.y) }
    public static func * (a: VPoint, k: Double) -> VPoint { VPoint(a.x * k, a.y * k) }

    public var length: Double { (x * x + y * y).squareRoot() }

    /// The point `k` of the way from `self` to `b`.
    public func mix(_ b: VPoint, _ k: Double) -> VPoint { VPoint(x + (b.x - x) * k, y + (b.y - y) * k) }
}

/// An affine transform: x' = a x + c y + tx, y' = b x + d y + ty (the same layout as CGAffineTransform).
public struct VTransform: Sendable, Equatable {
    public var a = 1.0, b = 0.0, c = 0.0, d = 1.0, tx = 0.0, ty = 0.0

    public init() {}

    public init(a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double) {
        (self.a, self.b, self.c, self.d, self.tx, self.ty) = (a, b, c, d, tx, ty)
    }

    public static let identity = VTransform()

    public static func translation(_ x: Double, _ y: Double) -> VTransform {
        VTransform(a: 1, b: 0, c: 0, d: 1, tx: x, ty: y)
    }

    public static func scale(_ k: Double) -> VTransform { VTransform(a: k, b: 0, c: 0, d: k, tx: 0, ty: 0) }

    /// A turn of `degrees`, clockwise on screen (y is down), about `pivot`.
    public static func rotation(_ degrees: Double, about pivot: VPoint = VPoint(0, 0)) -> VTransform {
        let r = degrees * .pi / 180
        let (cs, sn) = (cos(r), sin(r))
        return translation(pivot.x, pivot.y)
            .then(VTransform(a: cs, b: sn, c: -sn, d: cs, tx: 0, ty: 0), first: true)
            .then(translation(-pivot.x, -pivot.y), first: true)
    }

    /// A scale of `k` about `pivot`.
    public static func scale(_ k: Double, about pivot: VPoint) -> VTransform {
        VTransform(a: k, b: 0, c: 0, d: k, tx: pivot.x * (1 - k), ty: pivot.y * (1 - k))
    }

    /// The transform that applies `other` and then `self` (`first: true`), or `self` and then `other`.
    public func then(_ other: VTransform, first: Bool = false) -> VTransform {
        let (p, q) = first ? (self, other) : (other, self)   // p after q
        return VTransform(a: p.a * q.a + p.c * q.b, b: p.b * q.a + p.d * q.b,
                          c: p.a * q.c + p.c * q.d, d: p.b * q.c + p.d * q.d,
                          tx: p.a * q.tx + p.c * q.ty + p.tx, ty: p.b * q.tx + p.d * q.ty + p.ty)
    }

    public func apply(_ p: VPoint) -> VPoint { VPoint(a * p.x + c * p.y + tx, b * p.x + d * p.y + ty) }

    /// How much lengths grow (the square root of the determinant): a stroke's width is scaled by it.
    public var lengthScale: Double { abs(a * d - b * c).squareRoot() }
}

/// A rect in the design space.
public struct VRect: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        (self.x, self.y, self.width, self.height) = (x, y, width, height)
    }

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    public func contains(_ r: VRect) -> Bool { r.x >= x && r.y >= y && r.maxX <= maxX && r.maxY <= maxY }

    public func union(_ r: VRect) -> VRect {
        let nx = min(x, r.x), ny = min(y, r.y)
        return VRect(x: nx, y: ny, width: max(maxX, r.maxX) - nx, height: max(maxY, r.maxY) - ny)
    }

    /// The box around the points (nil for none).
    public static func around(_ points: [VPoint]) -> VRect? {
        guard let first = points.first else { return nil }
        var (x0, y0, x1, y1) = (first.x, first.y, first.x, first.y)
        for p in points {
            x0 = min(x0, p.x); y0 = min(y0, p.y); x1 = max(x1, p.x); y1 = max(y1, p.y)
        }
        return VRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }
}
