import Foundation

// A small vector drawing model for her full body (docs/briefs/alive-body.md): paths of moves, lines and cubic curves,
// filled or stroked with a colour, in one design space. AmikaCore builds the scene (BodyFigure.swift, tested on Linux);
// the apps draw it with SwiftUI (Shared/AliveBodyView.swift) and the snapshot tests write it out as SVG. One scene,
// so the preview image is the drawing the apps show, not a copy of it.

/// A point in the scene's design space (x right, y down).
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

/// One step of a path. Quadratic curves are stored as cubic ones (exact), and ellipses as four cubics, so any
/// transform keeps them right.
public enum VCommand: Sendable, Equatable {
    case move(VPoint)
    case line(VPoint)
    case curve(VPoint, VPoint, VPoint)   // control 1, control 2, end
    case close
}

public struct VPath: Sendable, Equatable {
    public private(set) var commands: [VCommand] = []
    private var current = VPoint(0, 0)
    private var start = VPoint(0, 0)

    public init() {}

    public init(_ build: (inout VPath) -> Void) {
        build(&self)
    }

    public var isEmpty: Bool { commands.isEmpty }

    public mutating func move(_ p: VPoint) {
        commands.append(.move(p))
        current = p
        start = p
    }

    public mutating func line(_ p: VPoint) {
        commands.append(.line(p))
        current = p
    }

    public mutating func quad(_ p: VPoint, control q: VPoint) {
        // The cubic with the same curve: controls two thirds of the way to the quadratic's control.
        let c1 = current.mix(q, 2.0 / 3)
        let c2 = p.mix(q, 2.0 / 3)
        commands.append(.curve(c1, c2, p))
        current = p
    }

    public mutating func curve(_ p: VPoint, _ c1: VPoint, _ c2: VPoint) {
        commands.append(.curve(c1, c2, p))
        current = p
    }

    public mutating func close() {
        commands.append(.close)
        current = start
    }

    /// An ellipse filling the rect (x, y, width, height), as four cubic curves.
    public mutating func ellipse(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        let k = 0.5522847498   // 4/3 (sqrt 2 - 1): the cubic closest to a quarter circle
        let (cx, cy, rx, ry) = (x + w / 2, y + h / 2, w / 2, h / 2)
        move(VPoint(cx + rx, cy))
        curve(VPoint(cx, cy + ry), VPoint(cx + rx, cy + k * ry), VPoint(cx + k * rx, cy + ry))
        curve(VPoint(cx - rx, cy), VPoint(cx - k * rx, cy + ry), VPoint(cx - rx, cy + k * ry))
        curve(VPoint(cx, cy - ry), VPoint(cx - rx, cy - k * ry), VPoint(cx - k * rx, cy - ry))
        curve(VPoint(cx + rx, cy), VPoint(cx + k * rx, cy - ry), VPoint(cx + rx, cy - k * ry))
        close()
    }

    /// A closed polygon through the points.
    public mutating func polygon(_ points: [VPoint]) {
        guard let first = points.first else { return }
        move(first)
        for p in points.dropFirst() { line(p) }
        close()
    }

    public func applying(_ t: VTransform) -> VPath {
        var out = VPath()
        out.commands = commands.map {
            switch $0 {
            case .move(let p): .move(t.apply(p))
            case .line(let p): .line(t.apply(p))
            case .curve(let c1, let c2, let p): .curve(t.apply(c1), t.apply(c2), t.apply(p))
            case .close: .close
            }
        }
        return out
    }

    /// Every point the path names, control points included (a box around them holds the curve).
    public var points: [VPoint] {
        commands.flatMap { (c: VCommand) -> [VPoint] in
            switch c {
            case .move(let p), .line(let p): [p]
            case .curve(let c1, let c2, let p): [c1, c2, p]
            case .close: []
            }
        }
    }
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

/// One drawn shape: a path, filled and/or stroked. `part` names what it is ("head", "hand.right"...), for the tests'
/// frame checks; it is never shown.
public struct VShape: Sendable, Equatable {
    public var path: VPath
    /// "#RRGGBB", or nil for no fill.
    public var fill: String?
    public var stroke: String?
    public var lineWidth: Double
    public var opacity: Double
    public var part: String

    public init(_ path: VPath, fill: String? = nil, stroke: String? = nil, lineWidth: Double = 0, opacity: Double = 1,
                part: String) {
        self.path = path
        self.fill = fill
        self.stroke = stroke
        self.lineWidth = lineWidth
        self.opacity = opacity
        self.part = part
    }

    public func applying(_ t: VTransform) -> VShape {
        var s = self
        s.path = path.applying(t)
        s.lineWidth = lineWidth * t.lengthScale
        return s
    }

    /// The box the shape covers, its stroke included.
    public var bounds: VRect? {
        guard let box = VRect.around(path.points) else { return nil }
        let pad = stroke == nil ? 0 : lineWidth / 2
        return VRect(x: box.x - pad, y: box.y - pad, width: box.width + 2 * pad, height: box.height + 2 * pad)
    }
}

/// A whole drawing, back to front.
public struct VScene: Sendable, Equatable {
    public var shapes: [VShape] = []

    public init(_ shapes: [VShape] = []) {
        self.shapes = shapes
    }

    public mutating func add(_ shape: VShape) { shapes.append(shape) }

    public mutating func add(_ other: VScene, _ t: VTransform = .identity) {
        shapes += other.shapes.map { $0.applying(t) }
    }

    /// The box around every shape whose part starts with `prefix` (nil when there are none).
    public func bounds(of prefix: String) -> VRect? {
        shapes.filter { $0.part.hasPrefix(prefix) }.compactMap(\.bounds).reduce(nil) { $0?.union($1) ?? $1 }
    }

    /// The scene as an SVG document showing `view` (in design units) at `width` x `height` pixels, on `background`
    /// (nil: transparent). Numbers have two decimals, so the same scene always gives the same text.
    public func svg(view: VRect, width: Int, height: Int, background: String? = nil) -> String {
        func n(_ v: Double) -> String {
            let s = String(format: "%.2f", v)
            return s == "-0.00" ? "0.00" : s
        }
        func pt(_ p: VPoint) -> String { "\(n(p.x)) \(n(p.y))" }
        var out = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(width)\" height=\"\(height)\" "
        out += "viewBox=\"\(n(view.x)) \(n(view.y)) \(n(view.width)) \(n(view.height))\">\n"
        if let background {
            out += "<rect x=\"\(n(view.x))\" y=\"\(n(view.y))\" width=\"\(n(view.width))\" height=\"\(n(view.height))\" fill=\"\(background)\"/>\n"
        }
        for shape in shapes where !shape.path.isEmpty {
            let d = shape.path.commands.map { (c: VCommand) -> String in
                switch c {
                case .move(let p): "M\(pt(p))"
                case .line(let p): "L\(pt(p))"
                case .curve(let c1, let c2, let p): "C\(pt(c1)) \(pt(c2)) \(pt(p))"
                case .close: "Z"
                }
            }.joined(separator: " ")
            var attrs = "fill=\"\(shape.fill ?? "none")\""
            if let stroke = shape.stroke {
                attrs += " stroke=\"\(stroke)\" stroke-width=\"\(n(shape.lineWidth))\" stroke-linecap=\"round\" stroke-linejoin=\"round\""
            }
            if shape.opacity < 1 { attrs += " opacity=\"\(n(shape.opacity))\"" }
            out += "<path data-part=\"\(shape.part)\" \(attrs) d=\"\(d)\"/>\n"
        }
        return out + "</svg>\n"
    }
}
