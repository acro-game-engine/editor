import EditorCore
import Engine
import Foundation

// Silhouettes for `meshBuild.compare` (MeshBuildCompare.swift): the model's outline in an
// orthographic view, rasterized on the CPU from its triangles (so scores need no GPU), the
// subject of a reference image (its alpha, or everything that isn't the background color), the
// two aligned on the view's plane, and the differences in words an agent can act on.
//
// Everything is measured on one square grid of the view's image plane (`SilhouetteFrame`):
// u to the image's right, v up, in meters (u = dot(p, right), v = dot(p, up) for a world point p).
// The comparison tiles are drawn on the same grid, one cell per pixel, so the render, the
// reference and the difference map line up pixel for pixel.

/// A square of a view's image plane, sampled as `size` x `size` cells (u right, v up, meters).
struct SilhouetteFrame: Equatable {
    var center: Vec2
    var half: Float
    var size: Int

    var cell: Float { 2 * half / Float(size) }
    var left: Float { center.x - half }
    var top: Float { center.y + half }
    /// The plane coordinates of cell (i, j)'s center (i: column from the left, j: row from the top).
    func u(_ i: Int) -> Float { left + (Float(i) + 0.5) * cell }
    func v(_ j: Int) -> Float { top - (Float(j) + 0.5) * cell }
    /// Continuous grid coordinates of a plane point: cells, x right, y down.
    func grid(_ p: Vec2) -> Vec2 { Vec2((p.x - left) / cell, (top - p.y) / cell) }

    /// The smallest frame holding `lo...hi` (plane coordinates) with `margin` around it.
    static func around(lo: Vec2, hi: Vec2, size: Int, margin: Float = 1.12) -> SilhouetteFrame {
        let half = max(max(hi.x - lo.x, hi.y - lo.y) / 2 * margin, 0.005)
        return SilhouetteFrame(center: (lo + hi) / 2, half: half, size: size)
    }
}

/// Cells on or off, rows top to bottom.
struct SilhouetteMask: Equatable {
    let width: Int
    let height: Int
    var cells: [Bool]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        cells = [Bool](repeating: false, count: width * height)
    }

    subscript(i: Int, j: Int) -> Bool {
        get { cells[j * width + i] }
        set { cells[j * width + i] = newValue }
    }

    var count: Int { cells.reduce(0) { $0 + ($1 ? 1 : 0) } }

    /// The cells' box, inclusive (nil when empty).
    var box: (x0: Int, y0: Int, x1: Int, y1: Int)? {
        var x0 = width, y0 = height, x1 = -1, y1 = -1
        for j in 0..<height {
            for i in 0..<width where cells[j * width + i] {
                x0 = min(x0, i); x1 = max(x1, i); y0 = min(y0, j); y1 = max(y1, j)
            }
        }
        return x1 < 0 ? nil : (x0, y0, x1, y1)
    }

    /// The cells of this mask that aren't in `other`.
    func subtracting(_ other: SilhouetteMask) -> SilhouetteMask {
        var result = self
        for k in cells.indices { result.cells[k] = cells[k] && !other.cells[k] }
        return result
    }

    func intersectionCount(_ other: SilhouetteMask) -> Int {
        var n = 0
        for k in cells.indices where cells[k] && other.cells[k] { n += 1 }
        return n
    }

    func unionCount(_ other: SilhouetteMask) -> Int {
        var n = 0
        for k in cells.indices where cells[k] || other.cells[k] { n += 1 }
        return n
    }

    /// Erodes then dilates by one cell (3 x 3): strips two cells wide or less go, blobs stay.
    func opened() -> SilhouetteMask {
        func pass(_ source: SilhouetteMask, keep: Bool) -> SilhouetteMask {
            var result = source
            for j in 0..<height {
                for i in 0..<width {
                    var any = false, all = true
                    for dj in -1...1 {
                        for di in -1...1 {
                            let x = i + di, y = j + dj
                            let on = x >= 0 && y >= 0 && x < width && y < height && source[x, y]
                            any = any || on
                            all = all && on
                        }
                    }
                    result[i, j] = keep ? all : any
                }
            }
            return result
        }
        return pass(pass(self, keep: true), keep: false)
    }

    /// The 8-connected groups of cells, each as cell indices.
    func components() -> [[Int]] {
        var seen = [Bool](repeating: false, count: cells.count)
        var groups: [[Int]] = []
        for start in cells.indices where cells[start] && !seen[start] {
            var group: [Int] = [], stack = [start]
            seen[start] = true
            while let k = stack.popLast() {
                group.append(k)
                let i = k % width, j = k / width
                for dj in -1...1 {
                    for di in -1...1 {
                        let x = i + di, y = j + dj
                        guard x >= 0, y >= 0, x < width, y < height else { continue }
                        let n = y * width + x
                        if cells[n] && !seen[n] {
                            seen[n] = true
                            stack.append(n)
                        }
                    }
                }
            }
            groups.append(group)
        }
        return groups
    }

    /// Fills every cell whose center is inside triangle a, b, c (grid coordinates, either winding).
    mutating func fillTriangle(_ a: Vec2, _ b: Vec2, _ c: Vec2) {
        func edge(_ p: Vec2, _ q: Vec2, _ r: Vec2) -> Float { (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) }
        let area = edge(a, b, c)
        guard abs(area) > 1e-9 else { return }
        let x0 = max(Int((min(a.x, b.x, c.x) - 0.5).rounded(.up)), 0), x1 = min(Int((max(a.x, b.x, c.x) - 0.5).rounded(.down)), width - 1)
        let y0 = max(Int((min(a.y, b.y, c.y) - 0.5).rounded(.up)), 0), y1 = min(Int((max(a.y, b.y, c.y) - 0.5).rounded(.down)), height - 1)
        guard x0 <= x1, y0 <= y1 else { return }
        let sign: Float = area > 0 ? 1 : -1
        for j in y0...y1 {
            for i in x0...x1 {
                let p = Vec2(Float(i) + 0.5, Float(j) + 0.5)
                if edge(a, b, p) * sign >= 0, edge(b, c, p) * sign >= 0, edge(c, a, p) * sign >= 0 { cells[j * width + i] = true }
            }
        }
    }
}

/// An orthographic view's image plane: the world directions of the image's right and up, and
/// toward the camera.
struct SilhouetteView {
    let kind: MeshBuildPreviewView
    let right: Vec3
    let up: Vec3
    let toCamera: Vec3

    init?(_ kind: MeshBuildPreviewView) {
        guard let o = kind.orthographic else { return nil }
        self.kind = kind
        toCamera = o.toCamera
        up = o.up
        right = normalize(cross(-o.toCamera, o.up))
    }

    func plane(_ p: Vec3) -> Vec2 { Vec2(dot(p, right), dot(p, up)) }

    /// The world axis along `direction` (one of ±x, ±y, ±z) and its sign.
    static func axis(_ direction: Vec3) -> (name: String, sign: Float) {
        let a = Vec3(abs(direction.x), abs(direction.y), abs(direction.z))
        if a.x >= a.y && a.x >= a.z { return ("x", direction.x < 0 ? -1 : 1) }
        if a.y >= a.z { return ("y", direction.y < 0 ? -1 : 1) }
        return ("z", direction.z < 0 ? -1 : 1)
    }

    /// "x 0.02–0.05 m": a range of plane coordinates along `direction` as a world axis range.
    static func range(_ a: Float, _ b: Float, along direction: Vec3) -> String {
        let (name, sign) = axis(direction)
        let lo = min(a * sign, b * sign), hi = max(a * sign, b * sign)
        return "\(name) \(MeshBuildSpatial.meters(lo))–\(MeshBuildSpatial.meters(hi)) m"
    }

    /// "+x": the world side a direction points to.
    static func side(_ direction: Vec3) -> String {
        let (name, sign) = axis(direction)
        return (sign < 0 ? "-" : "+") + name
    }

    /// The image's left and right edges as world sides ("left (+x)").
    var leftName: String { "left (\(Self.side(-right)))" }
    var rightName: String { "right (\(Self.side(right)))" }
    /// The image's top and bottom edges ("top" in side views; the top view's front and back).
    var topName: String { kind == .top ? "front (\(Self.side(up)))" : "top" }
    var bottomName: String { kind == .top ? "back (\(Self.side(-up)))" : "bottom" }
    /// Words for "wider" / "narrower" along the image's x, and "taller" / "shorter" along its y.
    var horizontalWords: (more: String, less: String) { ("wider", "narrower") }
    var verticalWords: (more: String, less: String) {
        kind == .top ? ("deeper (front to back)", "shallower (front to back)") : ("taller", "shorter")
    }
}

// MARK: Reference images

/// The subject of a reference image: which pixels are it, and their box.
struct MeshBuildReferenceSubject {
    var image: Image
    /// Per pixel, rows top to bottom.
    var mask: [Bool]
    /// The subject's box in pixels, inclusive.
    var box: (x0: Int, y0: Int, x1: Int, y1: Int)
    /// How the subject was told apart: "alpha" or "background #rrggbb".
    var keyedBy: String

    var pixelWidth: Float { Float(box.x1 - box.x0 + 1) }
    var pixelHeight: Float { Float(box.y1 - box.y0 + 1) }

    func contains(x: Int, y: Int) -> Bool {
        x >= 0 && y >= 0 && x < image.width && y < image.height && mask[y * image.width + x]
    }

    /// Finds the subject: pixels with alpha >= 128 when at least 1% of the image is transparent,
    /// else pixels whose color differs from `background` (0-1 sRGB; default: the median color of
    /// the image's border) by more than `tolerance` (0-1, largest channel difference; default
    /// 0.15). Specks under 0.2% of the largest blob are dropped.
    static func extract(_ image: Image, background: Vec3? = nil, tolerance: Float? = nil) throws -> MeshBuildReferenceSubject {
        let w = image.width, h = image.height, px = image.pixels
        guard w >= 8, h >= 8 else { throw CommandError.failed("The reference image is too small (\(w) x \(h) pixels)") }
        var transparent = 0
        for k in 0..<(w * h) where px[k * 4 + 3] < 128 { transparent += 1 }
        var mask = [Bool](repeating: false, count: w * h)
        let keyedBy: String
        if background == nil, transparent * 100 >= w * h {
            for k in mask.indices { mask[k] = px[k * 4 + 3] >= 128 }
            keyedBy = "alpha"
        } else {
            var key: SIMD3<Float>
            if let background {
                key = SIMD3(background.x, background.y, background.z) * 255
            } else {
                var border: [[Float]] = [[], [], []]
                for x in 0..<w { for y in [0, h - 1] { for c in 0..<3 { border[c].append(Float(px[(y * w + x) * 4 + c])) } } }
                for y in 0..<h { for x in [0, w - 1] { for c in 0..<3 { border[c].append(Float(px[(y * w + x) * 4 + c])) } } }
                let median = border.map { $0.sorted()[$0.count / 2] }
                key = SIMD3(median[0], median[1], median[2])
            }
            let limit = (tolerance ?? 0.15) * 255
            for k in mask.indices {
                let d = max(abs(Float(px[k * 4]) - key.x), abs(Float(px[k * 4 + 1]) - key.y), abs(Float(px[k * 4 + 2]) - key.z))
                mask[k] = d > limit && px[k * 4 + 3] >= 128
            }
            let hex = [key.x, key.y, key.z].map { value -> String in
                let digits = String(Int(min(max(value.rounded(), 0), 255)), radix: 16)
                return digits.count < 2 ? "0" + digits : digits
            }.joined()
            keyedBy = "background #" + hex
        }
        // Drop specks (noise, stray marks) far smaller than the subject.
        var blobs = SilhouetteMask(width: w, height: h)
        blobs.cells = mask
        let groups = blobs.components()
        let largest = groups.map(\.count).max() ?? 0
        guard largest > 0 else {
            throw CommandError.failed("No subject found in the reference image (keyed by \(keyedBy)): use a PNG with a transparent background, or pass `background` (the backdrop's color) and `tolerance`")
        }
        for group in groups where group.count * 500 < largest { for k in group { mask[k] = false } }
        blobs.cells = mask
        guard let box = blobs.box else { throw CommandError.failed("No subject found in the reference image") }
        if box.x0 == 0, box.y0 == 0, box.x1 == w - 1, box.y1 == h - 1, mask.filter({ $0 }).count * 10 > w * h * 9 {
            throw CommandError.failed("The reference's subject fills the whole image (keyed by \(keyedBy)): the background wasn't found; pass `background` [r, g, b] (0-1) or use a PNG with a transparent background")
        }
        return MeshBuildReferenceSubject(image: image, mask: mask, box: box, keyedBy: keyedBy)
    }
}

/// How a reference image's pixels sit on a view's plane: `pixelAnchor` (pixels, y down) is at
/// `planeAnchor` (meters), `scale` meters per pixel.
struct SilhouetteAlignment {
    var scale: Float
    var pixelAnchor: Vec2
    var planeAnchor: Vec2
    /// How the scale was chosen, in words.
    var how: String

    func pixel(_ p: Vec2) -> Vec2 {
        Vec2(pixelAnchor.x + (p.x - planeAnchor.x) / scale, pixelAnchor.y - (p.y - planeAnchor.y) / scale)
    }

    func plane(_ pixel: Vec2) -> Vec2 {
        Vec2(planeAnchor.x + (pixel.x - pixelAnchor.x) * scale, planeAnchor.y - (pixel.y - pixelAnchor.y) * scale)
    }

    /// Aligns `subject` with the model's box on the plane (`lo...hi`): horizontal centers meet;
    /// in side views the bottoms meet (things stand on the ground), in the top view the centers.
    /// The scale comes from the real size along the image's vertical (`known.y`, else its
    /// horizontal `known.x`), else from fitting the model's height (`fit` "height", default) or width.
    static func align(_ subject: MeshBuildReferenceSubject, modelLo lo: Vec2, modelHi hi: Vec2, view: SilhouetteView,
                      known: (x: Float?, y: Float?), fit: String) -> SilhouetteAlignment {
        let pw = subject.pixelWidth, ph = subject.pixelHeight
        var scale: Float, how: String
        if let y = known.y, y > 0 {
            scale = y / ph
            how = "real size: \(MeshBuildSpatial.meters(y)) m tall in the image"
        } else if let x = known.x, x > 0 {
            scale = x / pw
            how = "real size: \(MeshBuildSpatial.meters(x)) m wide in the image"
        } else if fit == "width" {
            scale = max(hi.x - lo.x, 1e-4) / pw
            how = "fitted to the model's \(SilhouetteView.axis(view.right).name) extent, the image's width (pass referenceSize to check absolute size)"
        } else {
            scale = max(hi.y - lo.y, 1e-4) / ph
            how = "fitted to the model's \(SilhouetteView.axis(view.up).name) extent, the image's height (pass referenceSize to check absolute size)"
        }
        let x = Float(subject.box.x0) + pw / 2
        let sideView = view.kind != .top
        let pixelAnchor = Vec2(x, sideView ? Float(subject.box.y1 + 1) : Float(subject.box.y0) + ph / 2)
        let planeAnchor = Vec2((lo.x + hi.x) / 2, sideView ? lo.y : (lo.y + hi.y) / 2)
        return SilhouetteAlignment(scale: scale, pixelAnchor: pixelAnchor, planeAnchor: planeAnchor, how: how)
    }

    /// The subject's box on the plane (lo, hi).
    func planeBox(_ subject: MeshBuildReferenceSubject) -> (Vec2, Vec2) {
        let a = plane(Vec2(Float(subject.box.x0), Float(subject.box.y1 + 1)))
        let b = plane(Vec2(Float(subject.box.x1 + 1), Float(subject.box.y0)))
        return (a, b)
    }

    /// The subject sampled on `frame`'s cells (nearest pixel).
    func mask(_ subject: MeshBuildReferenceSubject, on frame: SilhouetteFrame) -> SilhouetteMask {
        var mask = SilhouetteMask(width: frame.size, height: frame.size)
        for j in 0..<frame.size {
            for i in 0..<frame.size {
                let p = pixel(Vec2(frame.u(i), frame.v(j)))
                mask[i, j] = subject.contains(x: Int(p.x.rounded(.down)), y: Int(p.y.rounded(.down)))
            }
        }
        return mask
    }
}

// MARK: Comparing

/// One part's silhouette in a view.
struct SilhouettePart {
    var name: String
    var mask: SilhouetteMask
}

/// What `SilhouetteComparison.compare` found in one view.
struct SilhouetteComparison {
    var iou: Float
    /// The model's and the reference's size on the image plane [width, height], meters.
    var modelSize: Vec2
    var referenceSize: Vec2
    /// Issues, most important (largest area) first.
    var issues: [String]
    /// The first line: the view, IoU and sizes.
    var headline: String
    /// Both silhouettes' widths at a few heights (`profileLine`).
    var profile: String

    /// How many issues to report per view.
    static let maxIssues = 6

    /// Compares `model` (with its `parts`) and `reference` on `frame` in `view`.
    static func compare(view: SilhouetteView, frame: SilhouetteFrame, model: SilhouetteMask, reference: SilhouetteMask,
                        parts: [SilhouettePart], scaleNote: String) -> SilhouetteComparison {
        let c = frame.cell
        let both = model.intersectionCount(reference), union = model.unionCount(reference)
        let iou = union > 0 ? Float(both) / Float(union) : 0
        func size(_ m: SilhouetteMask) -> Vec2 {
            guard let b = m.box else { return .zero }
            return Vec2(Float(b.x1 - b.x0 + 1) * c, Float(b.y1 - b.y0 + 1) * c)
        }
        let ms = size(model), rs = size(reference)
        let name = view.kind.rawValue
        func percent(_ a: Float, _ b: Float) -> String {
            guard b > 0 else { return "n/a" }
            let p = Int(((a - b) / b * 100).rounded())
            return p == 0 ? "±0%" : (p > 0 ? "+\(p)%" : "\(p)%")
        }
        let headline = "\(name): IoU \(String(format: "%.2f", iou)); model \(MeshBuildSpatial.meters(ms.x)) x \(MeshBuildSpatial.meters(ms.y)) m, "
            + "reference \(MeshBuildSpatial.meters(rs.x)) x \(MeshBuildSpatial.meters(rs.y)) m (width \(percent(ms.x, rs.x)), height \(percent(ms.y, rs.y)); "
            + "scale \(scaleNote))"
        var found: [(weight: Float, text: String)] = []
        if model.count == 0 {
            found.append((1, "\(name): the model draws nothing in this view"))
        } else {
            if let flip = flipIssue(view: view, frame: frame, model: model, reference: reference, parts: parts, iou: iou) {
                found.append((.infinity, flip))
            }
            found += extentIssues(view: view, frame: frame, model: model, reference: reference)
            found += bandIssues(view: view, frame: frame, model: model, reference: reference, rows: true)
            found += bandIssues(view: view, frame: frame, model: model, reference: reference, rows: false)
            found += regionIssues(view: view, frame: frame, model: model, reference: reference, parts: parts)
        }
        let issues = found.sorted { $0.weight > $1.weight }.prefix(maxIssues).map(\.text)
        return SilhouetteComparison(iou: iou, modelSize: ms, referenceSize: rs, issues: Array(issues), headline: headline,
                                    profile: profileLine(view: view, frame: frame, model: model, reference: reference))
    }

    /// How many heights the width profile samples.
    static let profileSamples = 6

    /// The widths of both silhouettes at a few heights across the reference (filled width, mean
    /// over each slice): the numbers to put in a lathe profile or loft sections.
    static func profileLine(view: SilhouetteView, frame: SilhouetteFrame, model: SilhouetteMask, reference: SilhouetteMask) -> String {
        guard let rb = reference.box else { return "" }
        let c = frame.cell, n = frame.size
        let rowsTall = rb.y1 - rb.y0 + 1
        var samples: [String] = []
        for s in 0..<Self.profileSamples {
            // Bottom to top.
            let to = rb.y1 - s * rowsTall / Self.profileSamples, from = max(rb.y1 - (s + 1) * rowsTall / Self.profileSamples + 1, rb.y0)
            guard from <= to else { continue }
            var m = 0, r = 0
            for j in from...to {
                for i in 0..<n {
                    if model[i, j] { m += 1 }
                    if reference[i, j] { r += 1 }
                }
            }
            let lines = Float(to - from + 1)
            let (axis, sign) = SilhouetteView.axis(view.up)
            let a = frame.v(to) - c / 2, b = frame.v(from) + c / 2
            let lo = min(a * sign, b * sign), hi = max(a * sign, b * sign)
            samples.append("\(axis) \(MeshBuildSpatial.meters(lo))–\(MeshBuildSpatial.meters(hi)): "
                + "\(MeshBuildSpatial.meters(Float(m) / lines * c)) / \(MeshBuildSpatial.meters(Float(r) / lines * c))")
        }
        let across = SilhouetteView.axis(view.right).name
        return "\(view.kind.rawValue): width along \(across) (model / reference, m) from \(view.kind == .top ? "back to front" : "bottom to top"): "
            + samples.joined(separator: "; ")
    }

    /// The model's overall edges against the reference's: "the model's top is at y 0.09 m, the
    /// reference's at 0.1 m (0.01 m too low)".
    private static func extentIssues(view: SilhouetteView, frame: SilhouetteFrame, model: SilhouetteMask,
                                     reference: SilhouetteMask) -> [(weight: Float, text: String)] {
        guard let mb = model.box, let rb = reference.box else { return [] }
        let c = frame.cell
        let width = Float(rb.x1 - rb.x0 + 1) * c, height = Float(rb.y1 - rb.y0 + 1) * c
        // Each edge: its name, the plane coordinate of the model's and the reference's, the
        // direction pointing out of the box there, and the span along it.
        let edges: [(String, Float, Float, Vec3, Float)] = [
            (view.topName, frame.v(mb.y0) + c / 2, frame.v(rb.y0) + c / 2, view.up, width),
            (view.bottomName, frame.v(mb.y1) - c / 2, frame.v(rb.y1) - c / 2, -view.up, width),
            (view.leftName, frame.u(mb.x0) - c / 2, frame.u(rb.x0) - c / 2, -view.right, height),
            (view.rightName, frame.u(mb.x1) + c / 2, frame.u(rb.x1) + c / 2, view.right, height),
        ]
        var issues: [(weight: Float, text: String)] = []
        for (index, (name, m, r, out, span)) in edges.enumerated() {
            // Outward distance of the model's edge past the reference's.
            let past = (index == 1 || index == 2) ? r - m : m - r
            let across = index < 2 ? height : width
            guard abs(past) >= 2 * c, abs(past) >= 0.03 * across else { continue }
            let axis = SilhouetteView.axis(out).name
            // World coordinates along the axis (the plane coordinate is along up or right).
            let worldSign: Float = index < 2 ? SilhouetteView.axis(view.up).sign : SilhouetteView.axis(view.right).sign
            let mw = m * worldSign, rw = r * worldSign
            let edge = index < 2 ? (view.kind == .top ? name + " edge" : name) : name + " edge"
            let fix = past > 0 ? "\(MeshBuildSpatial.meters(abs(past))) m too far out" : "\(MeshBuildSpatial.meters(abs(past))) m short"
            issues.append((abs(past) * span * 0.5,
                           "\(view.kind.rawValue): the model's \(edge) is at \(axis) \(MeshBuildSpatial.meters(mw)) m, the reference's at "
                           + "\(axis) \(MeshBuildSpatial.meters(rw)) m (\(fix))"))
        }
        return issues
    }

    /// When the reference matches much better flipped (left-right; in the top view also front-back),
    /// the model is probably built mirrored: says so, with the off-center parts to move.
    private static func flipIssue(view: SilhouetteView, frame: SilhouetteFrame, model: SilhouetteMask, reference: SilhouetteMask,
                                  parts: [SilhouettePart], iou: Float) -> String? {
        guard let rb = reference.box, let mb = model.box else { return nil }
        let n = frame.size, c = frame.cell
        var best: (iou: Float, horizontal: Bool)?
        for horizontal in view.kind == .top ? [true, false] : [true] {
            var flipped = SilhouetteMask(width: n, height: n)
            for j in rb.y0...rb.y1 {
                for i in rb.x0...rb.x1 where reference[i, j] {
                    let x = horizontal ? rb.x0 + rb.x1 - i : i, y = horizontal ? j : rb.y0 + rb.y1 - j
                    flipped[x, y] = true
                }
            }
            let union = model.unionCount(flipped)
            let score = union > 0 ? Float(model.intersectionCount(flipped)) / Float(union) : 0
            if score > best?.iou ?? 0 { best = (score, horizontal) }
        }
        guard let best, best.iou >= iou + 0.08, best.iou >= 0.5 else { return nil }
        let direction = best.horizontal ? view.right : view.up
        let lowName = best.horizontal ? view.leftName : view.topName, highName = best.horizontal ? view.rightName : view.bottomName
        // Moves are mirrored across the model's origin plane (x = 0 or z = 0: models are built
        // around their base center), which is what fixing a mirrored build means.
        let center: Float = 0
        let modelMid = best.horizontal ? Float(mb.x0 + mb.x1) / 2 : Float(mb.y0 + mb.y1) / 2
        let modelSpan = best.horizontal ? Float(mb.x1 - mb.x0 + 1) : Float(mb.y1 - mb.y0 + 1)
        var moves: [String] = []
        for part in parts {
            guard let b = part.mask.box else { continue }
            let mid = best.horizontal ? Float(b.x0 + b.x1) / 2 : Float(b.y0 + b.y1) / 2
            guard abs(mid - modelMid) > modelSpan * 0.15 else { continue }
            let (a0, a1) = best.horizontal ? (frame.u(b.x0) - c / 2, frame.u(b.x1) + c / 2) : (frame.v(b.y1) - c / 2, frame.v(b.y0) + c / 2)
            let now = SilhouetteView.range(a0, a1, along: direction)
            let then = SilhouetteView.range(2 * center - a1, 2 * center - a0, along: direction)
            moves.append("\(part.name) at \(now) belongs at \(then)")
        }
        var text = "\(view.kind.rawValue): the model looks mirrored \(best.horizontal ? "left-right" : "front-back") against the reference "
            + "(IoU \(String(format: "%.2f", iou)); \(String(format: "%.2f", best.iou)) with the reference flipped): what the model has at the "
            + "\(lowName) the reference has at the \(highName) and the other way round"
        if !moves.isEmpty {
            text += "; mirror across \(SilhouetteView.axis(direction).name) = 0: " + moves.prefix(4).joined(separator: "; ")
        }
        return text
    }

    /// Bands across the image (rows: horizontal bands, comparing widths; else vertical bands,
    /// comparing heights), adjacent bands with the same difference merged.
    private static func bandIssues(view: SilhouetteView, frame: SilhouetteFrame, model: SilhouetteMask, reference: SilhouetteMask,
                                   rows: Bool) -> [(weight: Float, text: String)] {
        guard let mb = model.box, let rb = reference.box else { return [] }
        let c = frame.cell
        let n = frame.size
        // Lines (rows or columns) across the union of both boxes, in bands of about 1/8 of the reference.
        let first = rows ? min(mb.y0, rb.y0) : min(mb.x0, rb.x0)
        let last = rows ? max(mb.y1, rb.y1) : max(mb.x1, rb.x1)
        let referenceSpan = rows ? rb.y1 - rb.y0 + 1 : rb.x1 - rb.x0 + 1
        let bandSize = max(2, referenceSpan / 8)
        struct Line { var m = 0, r = 0, mLo = 0, mHi = 0, rLo = 0, rHi = 0, edges = false }
        func line(_ k: Int) -> Line {
            var l = Line()
            var mLo = n, mHi = -1, rLo = n, rHi = -1
            for t in 0..<n {
                let (i, j) = rows ? (t, k) : (k, t)
                if model[i, j] { l.m += 1; mLo = min(mLo, t); mHi = max(mHi, t) }
                if reference[i, j] { l.r += 1; rLo = min(rLo, t); rHi = max(rHi, t) }
            }
            if mHi >= 0, rHi >= 0 { l.edges = true; l.mLo = mLo; l.mHi = mHi; l.rLo = rLo; l.rHi = rHi }
            return l
        }
        struct Band { var from: Int, to: Int, m: Float, r: Float, lo: Float, hi: Float, edgeLines: Int, lines: Int }
        var bands: [Band] = []
        var k = first
        while k <= last {
            let end = min(k + bandSize - 1, last)
            var b = Band(from: k, to: end, m: 0, r: 0, lo: 0, hi: 0, edgeLines: 0, lines: 0)
            for x in k...end {
                let l = line(x)
                b.m += Float(l.m); b.r += Float(l.r); b.lines += 1
                if l.edges {
                    b.edgeLines += 1
                    b.lo += Float(l.rLo - l.mLo)  // > 0: the model reaches further toward the low side
                    b.hi += Float(l.mHi - l.rHi)  // > 0: the model reaches further toward the high side
                }
            }
            bands.append(b)
            k = end + 1
        }
        // Which bands differ, and how (+1 model bigger, -1 smaller, 0 fine).
        func verdict(_ b: Band) -> Int {
            let m = b.m / Float(b.lines) * c, r = b.r / Float(b.lines) * c
            let d = m - r
            guard abs(d) >= 2 * c, abs(d) >= 0.1 * max(r, m) else { return 0 }
            return d > 0 ? 1 : -1
        }
        var merged: [(Band, Int)] = []
        for b in bands {
            let v = verdict(b)
            if v != 0, let (prev, pv) = merged.last, pv == v, prev.to + 1 == b.from {
                merged[merged.count - 1].0 = Band(from: prev.from, to: b.to, m: prev.m + b.m, r: prev.r + b.r, lo: prev.lo + b.lo,
                                                  hi: prev.hi + b.hi, edgeLines: prev.edgeLines + b.edgeLines, lines: prev.lines + b.lines)
            } else {
                merged.append((b, v))
            }
        }
        var issues: [(weight: Float, text: String)] = []
        let name = view.kind.rawValue
        // A column band at the reference's side edge only restates a width difference (a sliver
        // down the side), which the rows describe better: leave those out.
        let edgeBand = max(1, (rb.x1 - rb.x0 + 1) / 10)
        for (b, v) in merged where v != 0 {
            let m = b.m / Float(b.lines) * c, r = b.r / Float(b.lines) * c
            if !rows, m >= c / 2, r >= c / 2, b.from <= rb.x0 + edgeBand || b.to >= rb.x1 - edgeBand { continue }
            // Where along the image: rows are a range of v (the image's vertical), columns of u.
            let a0 = rows ? frame.v(b.to) - c / 2 : frame.u(b.from) - c / 2
            let a1 = rows ? frame.v(b.from) + c / 2 : frame.u(b.to) + c / 2
            let at = SilhouetteView.range(a0, a1, along: rows ? view.up : view.right)
            let words = rows ? view.horizontalWords : view.verticalWords
            let what: String
            if r < c / 2 {
                what = "\(name): model has \(MeshBuildSpatial.meters(m)) m of \(rows ? "width" : "height") at \(at) where the reference has none"
            } else if m < c / 2 {
                what = "\(name): model has nothing at \(at) where the reference is \(MeshBuildSpatial.meters(r)) m \(rows ? "wide" : "tall")"
            } else {
                let p = Int((abs(m - r) / r * 100).rounded())
                var text = "\(name): model \(p)% \(v > 0 ? words.more : words.less) at \(at) (\(MeshBuildSpatial.meters(m)) vs \(MeshBuildSpatial.meters(r)) m"
                if b.edgeLines > 0 {
                    // Low side: the image's left (rows) or top (columns); high: right or bottom.
                    let lo = b.lo / Float(b.edgeLines) * c, hi = b.hi / Float(b.edgeLines) * c
                    let loName = rows ? view.leftName : view.topName, hiName = rows ? view.rightName : view.bottomName
                    var edges: [String] = []
                    for (d, side) in [(lo, loName), (hi, hiName)] where abs(d) >= c {
                        edges.append(d > 0 ? "\(MeshBuildSpatial.meters(d)) m past the reference at the \(side)"
                                           : "\(MeshBuildSpatial.meters(-d)) m short of it at the \(side)")
                    }
                    if !edges.isEmpty { text += "; " + edges.joined(separator: ", ") }
                }
                what = text + ")"
            }
            issues.append((abs(m - r) * Float(b.lines) * c, what))
        }
        return issues
    }

    /// Blobs of model without reference (extra) and reference without model (missing), with
    /// the part that makes or is nearest to each.
    private static func regionIssues(view: SilhouetteView, frame: SilhouetteFrame, model: SilhouetteMask, reference: SilhouetteMask,
                                     parts: [SilhouettePart]) -> [(weight: Float, text: String)] {
        guard let rb = reference.box else { return [] }
        let c = frame.cell, n = frame.size
        let referenceArea = max(reference.count, 1)
        let minimum = max(9, referenceArea / 250)
        var issues: [(weight: Float, text: String)] = []
        for (extra, mask) in [(true, model.subtracting(reference).opened()), (false, reference.subtracting(model).opened())] {
            for group in mask.components() where group.count >= minimum {
                var x0 = n, y0 = n, x1 = -1, y1 = -1
                var sx: Float = 0, sy: Float = 0
                for k in group {
                    let i = k % n, j = k / n
                    x0 = min(x0, i); x1 = max(x1, i); y0 = min(y0, j); y1 = max(y1, j)
                    sx += Float(i); sy += Float(j)
                }
                let cx = sx / Float(group.count), cy = sy / Float(group.count)
                // Where on the reference, in thirds of its box.
                let fx = (cx - Float(rb.x0)) / Float(max(rb.x1 - rb.x0 + 1, 1)), fy = (cy - Float(rb.y0)) / Float(max(rb.y1 - rb.y0 + 1, 1))
                let vertical = fy < 1.0 / 3 ? (view.kind == .top ? "front" : "upper") : fy > 2.0 / 3 ? (view.kind == .top ? "back" : "lower") : ""
                let horizontal = fx < 1.0 / 3 ? "left" : fx > 2.0 / 3 ? "right" : ""
                var place = [vertical, horizontal].filter { !$0.isEmpty }.joined(separator: "-")
                if place.isEmpty { place = "middle" }
                if horizontal == "left" { place += " (\(SilhouetteView.side(-view.right)) side)" }
                if horizontal == "right" { place += " (\(SilhouetteView.side(view.right)) side)" }
                let us = SilhouetteView.range(frame.u(x0) - c / 2, frame.u(x1) + c / 2, along: view.right)
                let vs = SilhouetteView.range(frame.v(y1) - c / 2, frame.v(y0) + c / 2, along: view.up)
                let share = Int((Float(group.count) / Float(referenceArea) * 100).rounded())
                var text = "\(view.kind.rawValue): \(extra ? "extra" : "missing") area at the \(place): \(us), \(vs) (\(max(share, 1))% of the reference's area)"
                if let part = attribute(group, extra: extra, center: Vec2(cx, cy), parts: parts, width: n) {
                    text += extra ? "; drawn by \(part)" : "; nearest part \(part)"
                }
                issues.append((Float(group.count) * c * c, text))
            }
        }
        return issues
    }

    /// The part drawing most of an extra region, or the part nearest a missing one.
    private static func attribute(_ group: [Int], extra: Bool, center: Vec2, parts: [SilhouettePart], width n: Int) -> String? {
        if extra {
            var best: (String, Int)?
            for part in parts {
                var hits = 0
                for k in group where part.mask.cells[k] { hits += 1 }
                if hits > 0, hits > best?.1 ?? 0 { best = (part.name, hits) }
            }
            return best?.0
        }
        var best: (String, Float)?
        for part in parts {
            guard let b = part.mask.box else { continue }
            let dx = max(Float(b.x0) - center.x, 0, center.x - Float(b.x1)), dy = max(Float(b.y0) - center.y, 0, center.y - Float(b.y1))
            let d = dx * dx + dy * dy
            if d < best?.1 ?? .infinity { best = (part.name, d) }
        }
        return best?.0
    }
}

// MARK: Model silhouettes

extension MeshBuildPreviewScene {
    /// Each labeled part's meshes as (geometry, world matrix), by label (a sculpt's looks under the sculpt).
    func labeledMeshes(meshes: (MeshHandle) -> MeshGeometry?) -> [(name: String, pieces: [(MeshGeometry, Mat4)])] {
        var byLabel: [String: [(MeshGeometry, Mat4)]] = [:]
        for (name, entity) in parts.sorted(by: { $0.key < $1.key }) {
            guard let renderer = world.get(MeshRenderer.self, for: entity), let geometry = meshes(renderer.mesh),
                  !geometry.vertices.isEmpty else { continue }
            let matrix = world.get(GlobalTransform.self, for: entity)?.matrix ?? world.worldMatrix(of: entity)
            byLabel[pieceLabels[name] ?? name, default: []].append((geometry, matrix))
        }
        return byLabel.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    /// The model's box on `view`'s plane (lo, hi).
    static func planeBox(_ labeled: [(name: String, pieces: [(MeshGeometry, Mat4)])], view: SilhouetteView) -> (Vec2, Vec2)? {
        var lo = Vec2(repeating: .infinity), hi = Vec2(repeating: -.infinity)
        for (_, pieces) in labeled {
            for (geometry, matrix) in pieces {
                for v in geometry.vertices {
                    let p = view.plane(MeshBuildSpatial.point(matrix, v.position))
                    lo = pointwiseMin(lo, p)
                    hi = pointwiseMax(hi, p)
                }
            }
        }
        return lo.x <= hi.x ? (lo, hi) : nil
    }

    /// Each labeled part's silhouette on `frame`.
    static func silhouettes(_ labeled: [(name: String, pieces: [(MeshGeometry, Mat4)])], view: SilhouetteView,
                            frame: SilhouetteFrame) -> [SilhouettePart] {
        labeled.map { name, pieces in
            var mask = SilhouetteMask(width: frame.size, height: frame.size)
            for (geometry, matrix) in pieces {
                let points = geometry.vertices.map { frame.grid(view.plane(MeshBuildSpatial.point(matrix, $0.position))) }
                let indices = geometry.indices
                var t = 0
                while t + 2 < indices.count {
                    mask.fillTriangle(points[Int(indices[t])], points[Int(indices[t + 1])], points[Int(indices[t + 2])])
                    t += 3
                }
            }
            return SilhouettePart(name: name, mask: mask)
        }
    }
}
