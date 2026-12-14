import EditorCore
import Engine
import EngineMCP
import Foundation

// `meshBuild.preview`'s diagnostic pictures, drawn on the CPU from the posed model's triangles
// with the preview's own cameras, grid and labels (MeshBuildPreview.swift), so they need no GPU:
// a headless editor gets them too, and so does the plain shaded picture there (flat shading).
//
// - Each tile is a z-buffered rasterization of every triangle (flat: one color per triangle),
//   with the view's grid lines depth-tested behind the model and its labels and caption on top.
// - `wireframe`: the faces lightly shaded with every triangle edge drawn over them (hidden edges
//   left out). `normals`: faces colored by their world normal (x red, y green, z blue, as
//   0.5 + 0.5 n); back faces (a face seen from behind: inside out, or the inside of an open
//   part) magenta. `xray`: every part see-through in its own color, so parts hidden inside
//   others show. `density`: faces colored by triangles per square meter (log scale, blue sparse
//   to red dense) with the range in the caption.
// - `section`: triangles are clipped by the plane and the side toward the camera removed;
//   inside surfaces seen through the cut are drawn as the cut (the part's color, hatched), so a
//   closed part looks solid and a hollow one shows its wall.

/// What `meshBuild.preview` draws.
public enum MeshBuildPreviewMode: String, Codable, CaseIterable, Sendable {
    /// The lit model (the GPU renderer; flat-shaded on the CPU without a window).
    case shaded
    /// Faces with every triangle edge.
    case wireframe
    /// Faces colored by their normal; back faces magenta.
    case normals
    /// Every part see-through, so hidden parts show.
    case xray
    /// Faces colored by triangle density.
    case density
}

/// A cutting plane for `meshBuild.preview`.
public struct MeshBuildPreviewSection: Codable, Equatable, Sendable {
    /// The axis the plane is across.
    public var axis: MeshBuildQueryAxis
    /// Its coordinate on that axis, meters.
    public var at: Float
    /// Which side stays: "below" (coordinates less than `at`) or "above". Default: the side away
    /// from the view that looks at the cut (x: below, seen from +X; y: below, from above; z: above, from -Z).
    public var keep: String?

    public init(axis: MeshBuildQueryAxis, at: Float, keep: String? = nil) {
        self.axis = axis
        self.at = at
        self.keep = keep
    }

    /// Whether points with a coordinate above `at` are kept.
    func keepsAbove() throws -> Bool {
        switch keep {
        case nil: return axis == .z
        case "above"?: return true
        case "below"?: return false
        case let other?: throw CommandError.failed("section.keep is \"below\" or \"above\", not \"\(other)\"")
        }
    }

    /// The view that looks straight at the cut.
    var facingView: MeshBuildPreviewView {
        switch axis {
        case .x: .right
        case .y: .top
        case .z: .front
        }
    }
}

/// Draws a preview scene's views on the CPU (see the notes at the top of this file).
@MainActor
struct MeshBuildPreviewRaster {
    let scene: MeshBuildPreviewScene
    let mode: MeshBuildPreviewMode
    /// (plane axis, coordinate, keep above) or nil.
    let section: (axis: Int, at: Float, above: Bool)?
    /// Each labeled part's pieces and color (sRGB 0-1).
    let labeled: [(name: String, pieces: [(MeshGeometry, Mat4)], color: SIMD3<Float>)]
    /// Labels to outline.
    let highlight: Set<String>
    /// The density range (log10 triangles per m²) the colors span.
    private(set) var densityRange: (lo: Float, hi: Float) = (0, 1)

    static let backFace = SIMD3<Float>(255, 0, 255)
    static let light = normalize(Vec3(0.55, 0.75, -0.6))

    init(scene: MeshBuildPreviewScene, build: MeshBuild, mode: MeshBuildPreviewMode, section: MeshBuildPreviewSection?,
         highlight: [String], meshes: (MeshHandle) -> MeshGeometry?) throws {
        self.scene = scene
        self.mode = mode
        self.section = try section.map { ($0.axis.index, $0.at, try $0.keepsAbove()) }
        var colors: [String: Vec3] = [:]
        for part in build.expanded().parts where colors[part.name] == nil { colors[part.name] = part.color }
        let sculptOf = build.expanded().gatheringSculpts().sculptOf
        labeled = scene.labeledMeshes(meshes: meshes).map { name, pieces in
            let c = colors[name] ?? Vec3(0.7, 0.7, 0.7)
            return (name, pieces, SIMD3(c.x, c.y, c.z))
        }
        self.highlight = Set(highlight.map { sculptOf[$0] ?? scene.pieceLabels[$0] ?? $0 })
        if mode == .density {
            var values: [Float] = []
            for (_, pieces, _) in labeled {
                for (g, m) in pieces { values += Self.densities(g, m) }
            }
            values.sort()
            if !values.isEmpty {
                let lo = values[values.count / 20], hi = values[min(values.count - 1, values.count * 19 / 20)]
                densityRange = (lo, max(hi, lo + 0.5))
            }
        }
    }

    /// log10 of triangles per m² for each triangle of `g` placed by `m`.
    static func densities(_ g: MeshGeometry, _ m: Mat4) -> [Float] {
        var result: [Float] = []
        let points = g.vertices.map { MeshBuildSpatial.point(m, $0.position) }
        var t = 0
        while t + 2 < g.indices.count {
            let a = points[Int(g.indices[t])], b = points[Int(g.indices[t + 1])], c = points[Int(g.indices[t + 2])]
            t += 3
            let area = length(cross(b - a, c - a)) / 2
            if area > 1e-14 { result.append(log10(1 / area)) }
        }
        return result
    }

    /// The tiles, in the scene's view order.
    func render() -> [Image] {
        zip(scene.views, scene.kinds).map { render($0, perspective: $1 == .threeQuarter) }
    }

    // MARK: One view

    private struct Buffers {
        let width: Int
        let height: Int
        var depth: [Float]
        var color: [SIMD3<Float>]
        var label: [Int32]
        /// xray: summed colors and layer counts.
        var sum: [SIMD3<Float>]
        var layers: [Int32]
    }

    private func render(_ view: WorldCaptureView, perspective: Bool) -> Image {
        let w = view.width, h = view.height
        let projector = PreviewProjector(view.view, width: w, height: h, perspective: perspective)
        let bg = SIMD3<Float>(MeshBuildPreviewScene.background.x, MeshBuildPreviewScene.background.y, MeshBuildPreviewScene.background.z)
        var buffers = Buffers(width: w, height: h, depth: [Float](repeating: .infinity, count: w * h),
                              color: [SIMD3<Float>](repeating: Self.srgb(bg) , count: w * h),
                              label: [Int32](repeating: -1, count: w * h), sum: mode == .xray ? [SIMD3<Float>](repeating: .zero, count: w * h) : [],
                              layers: mode == .xray ? [Int32](repeating: 0, count: w * h) : [])
        // Grid lines first (they are drawn where the model doesn't cover them; see below).
        var edges: [(Vec3, Vec3)] = []
        for (index, item) in labeled.enumerated() {
            for (g, m) in item.pieces {
                let points = g.vertices.map { MeshBuildSpatial.point(m, $0.position) }
                var t = 0
                while t + 2 < g.indices.count {
                    let a = points[Int(g.indices[t])], b = points[Int(g.indices[t + 1])], c = points[Int(g.indices[t + 2])]
                    t += 3
                    let normal = cross(b - a, c - a)
                    let area = length(normal) / 2
                    guard area > 1e-14 else { continue }
                    let n = normal / (2 * area)
                    for tri in clipped(a, b, c) {
                        let front = projector.facesCamera(n, at: (tri.0 + tri.1 + tri.2) / 3)
                        let shade = color(item.color, normal: n, front: front, area: area, label: index)
                        raster(tri, shade: shade, front: front, label: Int32(index), projector: projector, into: &buffers)
                        if mode == .wireframe { edges += [(tri.0, tri.1), (tri.1, tri.2), (tri.2, tri.0)] }
                    }
                }
            }
        }
        if mode == .xray {
            for k in 0..<(w * h) where buffers.layers[k] > 0 {
                let mean = buffers.sum[k] / Float(buffers.layers[k])
                let cover = 1 - powf(0.62, Float(buffers.layers[k]))
                buffers.color[k] = buffers.color[k] + (mean - buffers.color[k]) * cover
            }
        }
        // Grid lines behind the model.
        for depth in [DebugDepth.tested, .onTop] {
            for s in view.draw.segments[depth] ?? [] {
                let c = Self.srgb(SIMD3(s.color.x, s.color.y, s.color.z))
                line(Vec3(s.start.x, s.start.y, s.start.z), Vec3(s.end.x, s.end.y, s.end.z), color: c, alpha: s.color.w,
                     tested: depth == .tested, bias: 0, projector: projector, into: &buffers)
            }
        }
        if mode == .wireframe {
            let reach = length(scene.hi - scene.lo)
            for (a, b) in edges.prefix(600_000) {
                line(a, b, color: SIMD3(20, 22, 28), alpha: 0.85, tested: true, bias: reach * 0.004, projector: projector, into: &buffers)
            }
        }
        // Highlighted parts: their outline.
        if !highlight.isEmpty {
            let outlined = Set(labeled.enumerated().filter { highlight.contains($0.element.name) }.map { Int32($0.offset) })
            var marks: [Int] = []
            for y in 0..<h {
                for x in 0..<w {
                    let l = buffers.label[y * w + x]
                    guard outlined.contains(l) else { continue }
                    let edge = x == 0 || y == 0 || x == w - 1 || y == h - 1 || buffers.label[y * w + x - 1] != l
                        || buffers.label[y * w + x + 1] != l || buffers.label[(y - 1) * w + x] != l || buffers.label[(y + 1) * w + x] != l
                    if edge { marks.append(y * w + x) }
                }
            }
            for k in marks { buffers.color[k] = SIMD3(255, 170, 40) }
        }
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        for k in 0..<(w * h) {
            let c = buffers.color[k]
            pixels[k * 4] = UInt8(min(max(c.x, 0), 255))
            pixels[k * 4 + 1] = UInt8(min(max(c.y, 0), 255))
            pixels[k * 4 + 2] = UInt8(min(max(c.z, 0), 255))
        }
        var canvas = MeshBuildCanvas(Image(width: w, height: h, pixels: pixels))
        for label in view.draw.labels {
            guard let p = projector.project(label.position) else { continue }
            canvas.text(label.text, x: Int(p.x) - label.text.count * Int(label.size) / 4, y: Int(p.y - label.size / 2), size: label.size,
                        color: Self.srgb(SIMD3(label.color.x, label.color.y, label.color.z)))
        }
        canvas.text(view.title + " · " + caption, x: 6, y: 4, size: 13, color: SIMD3(235, 235, 240))
        return canvas.image
    }

    /// What the colors mean, for the caption.
    var caption: String {
        var parts: [String] = []
        switch mode {
        case .shaded: parts.append("CPU flat shading")
        case .wireframe: parts.append("wireframe")
        case .normals: parts.append("normals (x red, y green, z blue; magenta: back faces)")
        case .xray: parts.append("x-ray")
        case .density:
            parts.append("triangles/m²: blue \(Self.count(powf(10, densityRange.lo))) – red \(Self.count(powf(10, densityRange.hi)))")
        }
        if let section { parts.append("cut at \(["x", "y", "z"][section.axis]) = \(MeshBuildSpatial.meters(section.at)) (hatched)") }
        return parts.joined(separator: " · ")
    }

    static func count(_ x: Float) -> String {
        if x >= 1e6 { return String(format: "%.1fM", x / 1e6) }
        if x >= 1e3 { return String(format: "%.1fk", x / 1e3) }
        return String(Int(x.rounded()))
    }

    /// A face's color (0-255 sRGB) in the current mode.
    private func color(_ base: SIMD3<Float>, normal n: Vec3, front: Bool, area: Float, label: Int) -> SIMD3<Float> {
        let lambert = 0.4 + 0.6 * max(dot(n, Self.light), 0)
        switch mode {
        case .normals:
            return front ? SIMD3(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5) * 255 : Self.backFace
        case .density:
            let t = min(max((log10(1 / area) - densityRange.lo) / (densityRange.hi - densityRange.lo), 0), 1)
            return Self.heat(t) * (0.65 + 0.35 * lambert)
        case .xray:
            return Self.palette[label % Self.palette.count]
        case .wireframe:
            let gray = (base * 0.35 + SIMD3(repeating: 0.75 * 0.65))
            return gray * 255 * (front ? lambert : 0.45)
        case .shaded:
            return base * 255 * (front ? lambert : 0.55)
        }
    }

    static let palette: [SIMD3<Float>] = [
        SIMD3(255, 214, 102), SIMD3(120, 230, 140), SIMD3(255, 128, 200), SIMD3(140, 200, 255), SIMD3(255, 160, 90),
        SIMD3(200, 160, 255), SIMD3(120, 240, 230), SIMD3(240, 240, 120),
    ]

    /// Blue → cyan → green → yellow → red (0-255).
    static func heat(_ t: Float) -> SIMD3<Float> {
        let stops: [SIMD3<Float>] = [SIMD3(40, 70, 220), SIMD3(40, 200, 230), SIMD3(70, 210, 90), SIMD3(245, 220, 60), SIMD3(230, 50, 40)]
        let x = t * Float(stops.count - 1)
        let i = min(Int(x), stops.count - 2)
        return stops[i] + (stops[i + 1] - stops[i]) * (x - Float(i))
    }

    /// Linear 0-1 to sRGB 0-255.
    static func srgb(_ c: SIMD3<Float>) -> SIMD3<Float> {
        func f(_ x: Float) -> Float {
            let v = min(max(x, 0), 1)
            return (v <= 0.0031308 ? v * 12.92 : 1.055 * powf(v, 1 / 2.4) - 0.055) * 255
        }
        return SIMD3(f(c.x), f(c.y), f(c.z))
    }

    /// The triangle clipped by the section plane to its kept side (as triangles; all of it without a section).
    private func clipped(_ a: Vec3, _ b: Vec3, _ c: Vec3) -> [(Vec3, Vec3, Vec3)] {
        guard let section else { return [(a, b, c)] }
        func keep(_ p: Vec3) -> Float { section.above ? p[section.axis] - section.at : section.at - p[section.axis] }
        let input = [a, b, c]
        var polygon: [Vec3] = []
        for k in 0..<3 {
            let p = input[k], q = input[(k + 1) % 3]
            let dp = keep(p), dq = keep(q)
            if dp >= 0 { polygon.append(p) }
            if (dp >= 0) != (dq >= 0) { polygon.append(p + (q - p) * (dp / (dp - dq))) }
        }
        guard polygon.count >= 3 else { return [] }
        return (1..<(polygon.count - 1)).map { (polygon[0], polygon[$0], polygon[$0 + 1]) }
    }

    /// Fills a triangle: the nearest surface wins (xray: every layer counts).
    private func raster(_ tri: (Vec3, Vec3, Vec3), shade: SIMD3<Float>, front: Bool, label: Int32, projector: PreviewProjector,
                        into b: inout Buffers) {
        guard let p0 = projector.project(tri.0), let p1 = projector.project(tri.1), let p2 = projector.project(tri.2) else { return }
        let area = (p1.x - p0.x) * (p2.y - p0.y) - (p1.y - p0.y) * (p2.x - p0.x)
        guard abs(area) > 1e-9 else { return }
        let x0 = max(Int((min(p0.x, p1.x, p2.x) - 0.5).rounded(.up)), 0), x1 = min(Int((max(p0.x, p1.x, p2.x) - 0.5).rounded(.down)), b.width - 1)
        let y0 = max(Int((min(p0.y, p1.y, p2.y) - 0.5).rounded(.up)), 0), y1 = min(Int((max(p0.y, p1.y, p2.y) - 0.5).rounded(.down)), b.height - 1)
        guard x0 <= x1, y0 <= y1 else { return }
        let inv = 1 / area
        let cut = section != nil && !front && mode != .normals
        // The cut: inside faces seen through the plane, hatched.
        let light: SIMD3<Float> = pointwiseMin(shade * Float(1.25) + SIMD3<Float>(repeating: 30), SIMD3<Float>(repeating: 255))
        let dark: SIMD3<Float> = shade * Float(0.55)
        for y in y0...y1 {
            let py = Float(y) + 0.5
            for x in x0...x1 {
                let px = Float(x) + 0.5
                let w0 = ((p1.x - px) * (p2.y - py) - (p1.y - py) * (p2.x - px)) * inv
                let w1 = ((p2.x - px) * (p0.y - py) - (p2.y - py) * (p0.x - px)) * inv
                let w2 = 1 - w0 - w1
                guard w0 >= 0, w1 >= 0, w2 >= 0 else { continue }
                let k = y * b.width + x
                if mode == .xray {
                    b.sum[k] += shade
                    b.layers[k] += 1
                    if b.label[k] < 0 { b.label[k] = label }
                    continue
                }
                let z = w0 * p0.z + w1 * p1.z + w2 * p2.z
                guard z < b.depth[k] else { continue }
                b.depth[k] = z
                b.label[k] = label
                b.color[k] = !cut ? shade : (x + y) % 6 < 2 ? dark : light
            }
        }
    }

    /// A line between world points, depth-tested (with `bias` meters toward the camera) unless `tested` is false.
    private func line(_ a: Vec3, _ b: Vec3, color: SIMD3<Float>, alpha: Float, tested: Bool, bias: Float, projector: PreviewProjector,
                      into buffers: inout Buffers) {
        let shift = bias > 0 ? (projector.perspective ? normalize(projector.eye - (a + b) / 2) : projector.toCamera) * bias : .zero
        guard let p = projector.project(a + shift), let q = projector.project(b + shift) else { return }
        let steps = Int(max(abs(q.x - p.x), abs(q.y - p.y)).rounded(.up))
        guard steps < 8192 else { return }
        for s in 0...max(steps, 1) {
            let t = steps == 0 ? 0 : Float(s) / Float(steps)
            let x = Int(p.x + (q.x - p.x) * t), y = Int(p.y + (q.y - p.y) * t)
            guard x >= 0, y >= 0, x < buffers.width, y < buffers.height else { continue }
            let k = y * buffers.width + x
            if tested && mode != .xray {
                let z = p.z + (q.z - p.z) * t
                guard z <= buffers.depth[k] else { continue }
            }
            buffers.color[k] = buffers.color[k] + (color - buffers.color[k]) * min(max(alpha, 0), 1)
        }
    }
}

/// Projects world points onto a view's image: pixels (y down) and a depth.
struct PreviewProjector {
    let viewProjection: Mat4
    let width: Float
    let height: Float
    let flipX: Bool
    let flipY: Bool
    /// Depths grow toward the camera when true.
    let nearIsLarger: Bool
    let perspective: Bool
    let eye: Vec3
    let toCamera: Vec3

    init(_ view: SceneView, width: Int, height: Int, perspective: Bool) {
        viewProjection = view.viewProjection
        self.width = Float(width)
        self.height = Float(height)
        self.perspective = perspective
        eye = view.eye
        toCamera = -view.forward
        let right = Vec3(view.view.c0.x, view.view.c1.x, view.view.c2.x)
        let up = Vec3(view.view.c0.y, view.view.c1.y, view.view.c2.y)
        let target = view.eye + view.forward * 2
        func ndc(_ p: Vec3) -> Vec3 {
            let c = view.viewProjection * Vec4(p.x, p.y, p.z, 1)
            return Vec3(c.x, c.y, c.z) / c.w
        }
        let o = ndc(target)
        flipX = ndc(target + right * 0.01).x < o.x
        flipY = ndc(target + up * 0.01).y < o.y
        nearIsLarger = ndc(target - view.forward * 0.01).z > o.z
    }

    /// Pixel x, y (down) and a depth (smaller is nearer); nil behind the camera.
    func project(_ p: Vec3) -> Vec3? {
        let c = viewProjection * Vec4(p.x, p.y, p.z, 1)
        guard c.w > 1e-6 else { return nil }
        let n = Vec3(c.x, c.y, c.z) / c.w
        let x = (flipX ? -n.x : n.x) * 0.5 + 0.5, y = (flipY ? -n.y : n.y) * 0.5 + 0.5
        return Vec3(x * width, (1 - y) * height, nearIsLarger ? -n.z : n.z)
    }

    /// Whether a face with normal `n` at `p` faces the camera.
    func facesCamera(_ n: Vec3, at p: Vec3) -> Bool {
        dot(n, perspective ? eye - p : toCamera) > 0
    }
}

extension PreviewProjector {
    /// For each pixel of a `size` x `size` image of `view`, the index (into `labeled`) of the
    /// nearest part drawn there, -1 for none.
    static func labels(_ labeled: [(name: String, pieces: [(MeshGeometry, Mat4)])], view: SceneView, size: Int,
                       perspective: Bool) -> [Int32] {
        let projector = PreviewProjector(view, width: size, height: size, perspective: perspective)
        var depth = [Float](repeating: .infinity, count: size * size)
        var label = [Int32](repeating: -1, count: size * size)
        for (index, item) in labeled.enumerated() {
            for (g, m) in item.pieces {
                let points = g.vertices.map { projector.project(MeshBuildSpatial.point(m, $0.position)) }
                var t = 0
                while t + 2 < g.indices.count {
                    defer { t += 3 }
                    guard let p0 = points[Int(g.indices[t])], let p1 = points[Int(g.indices[t + 1])], let p2 = points[Int(g.indices[t + 2])] else { continue }
                    let area = (p1.x - p0.x) * (p2.y - p0.y) - (p1.y - p0.y) * (p2.x - p0.x)
                    guard abs(area) > 1e-9 else { continue }
                    let x0 = max(Int((min(p0.x, p1.x, p2.x) - 0.5).rounded(.up)), 0), x1 = min(Int((max(p0.x, p1.x, p2.x) - 0.5).rounded(.down)), size - 1)
                    let y0 = max(Int((min(p0.y, p1.y, p2.y) - 0.5).rounded(.up)), 0), y1 = min(Int((max(p0.y, p1.y, p2.y) - 0.5).rounded(.down)), size - 1)
                    guard x0 <= x1, y0 <= y1 else { continue }
                    let inv = 1 / area
                    for y in y0...y1 {
                        let py = Float(y) + 0.5
                        for x in x0...x1 {
                            let px = Float(x) + 0.5
                            let w0 = ((p1.x - px) * (p2.y - py) - (p1.y - py) * (p2.x - px)) * inv
                            let w1 = ((p2.x - px) * (p0.y - py) - (p2.y - py) * (p0.x - px)) * inv
                            let w2 = 1 - w0 - w1
                            guard w0 >= 0, w1 >= 0, w2 >= 0 else { continue }
                            let z = w0 * p0.z + w1 * p1.z + w2 * p2.z
                            let k = y * size + x
                            if z < depth[k] {
                                depth[k] = z
                                label[k] = Int32(index)
                            }
                        }
                    }
                }
            }
        }
        return label
    }
}
