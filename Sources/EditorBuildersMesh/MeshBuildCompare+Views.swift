import EditorCore
import Engine
import Foundation

// Two parts of `meshBuild.compare` beyond the orthographic silhouettes (MeshBuildCompare.swift):
//
// - The 3/4 view (`persp`): the model's silhouette is rasterized from its triangles through the
//   preview's 3/4 camera (one cell per tile pixel), the reference's subject is fitted to it on
//   the image (centered, standing on the same bottom, scaled to the model's height there, or its
//   width with `fit: "width"`) and scored like the other views: IoU, the proportions of both
//   boxes, and extra or missing areas with their place on the image and the part that draws them
//   or is nearest. A perspective picture has no single scale, so the words are about the image
//   (thirds of the reference's box), not meters.
// - Colors, when the rendered tiles are there: each part's visible pixels (the nearest part per
//   pixel, from the same camera as the render, an edge pixel in from its outline) that also lie
//   on the reference's subject give two mean colors in OKLab, the render's and the reference's.
//   A part whose colors are further apart than `colorThreshold` gets an issue saying how (lighter
//   or darker, more or less saturated, which way the hue leans) and a color to try: its color
//   scaled per channel (linear) by the reference's mean over the render's, which carries over the
//   studio's lighting.

/// One part's color against the reference (meshBuild.compare with a render).
public struct MeshBuildCompareColor: Codable, Equatable, Sendable {
    public var part: String
    /// The distance between the two mean colors in OKLab (about 0.02 is just visible; 0.1 is clearly different).
    public var deltaE: Float
    /// The mean colors as "#rrggbb": the rendered part and the reference under it.
    public var model: String
    public var reference: String
    /// A `color` [r, g, b] (0-1 sRGB) to try for the part: its color scaled toward the reference.
    public var suggestion: Vec3?
    /// Pixels compared.
    public var pixels: Int
}

/// The 3/4 view of a comparison (see the notes at the top of this file).
@MainActor
struct PerspectiveComparison {
    var path: String
    var subject: MeshBuildReferenceSubject
    var model: SilhouetteMask
    var reference: SilhouetteMask
    var parts: [SilhouettePart]
    /// The nearest part per pixel (index into `parts`).
    var labels: [Int32]
    /// Grid cell → reference pixel: `pixel = refAnchor + (cell - gridAnchor) * scale`.
    var scale: Float
    var gridAnchor: Vec2
    var refAnchor: Vec2
    var iou: Float
    var issues: [String]
    var headline: String
    var how: String

    func referencePixel(_ i: Int, _ j: Int) -> (Int, Int) {
        let p = refAnchor + (Vec2(Float(i) + 0.5, Float(j) + 0.5) - gridAnchor) * scale
        return (Int(p.x.rounded(.down)), Int(p.y.rounded(.down)))
    }

    init?(path: String, subject: MeshBuildReferenceSubject, view: WorldCaptureView,
          labeled: [(name: String, pieces: [(MeshGeometry, Mat4)])], fit: String) {
        let n = view.width
        labels = PreviewProjector.labels(labeled, view: view.view, size: n, perspective: true)
        var model = SilhouetteMask(width: n, height: n)
        var parts = labeled.map { SilhouettePart(name: $0.name, mask: SilhouetteMask(width: n, height: n)) }
        for k in labels.indices where labels[k] >= 0 {
            model.cells[k] = true
            parts[Int(labels[k])].mask.cells[k] = true
        }
        guard let mb = model.box else { return nil }
        self.path = path
        self.subject = subject
        self.model = model
        self.parts = parts.filter { $0.mask.box != nil }
        // Fit the subject's box to the model's on the image: centers across, bottoms together.
        let mw = Float(mb.x1 - mb.x0 + 1), mh = Float(mb.y1 - mb.y0 + 1)
        scale = fit == "width" ? subject.pixelWidth / mw : subject.pixelHeight / mh
        how = fit == "width" ? "fitted to the model's width on the 3/4 image" : "fitted to the model's height on the 3/4 image"
        gridAnchor = Vec2(Float(mb.x0) + mw / 2, Float(mb.y1 + 1))
        refAnchor = Vec2(Float(subject.box.x0) + subject.pixelWidth / 2, Float(subject.box.y1 + 1))
        var reference = SilhouetteMask(width: n, height: n)
        for j in 0..<n {
            for i in 0..<n {
                let p = refAnchor + (Vec2(Float(i) + 0.5, Float(j) + 0.5) - gridAnchor) * scale
                reference[i, j] = subject.contains(x: Int(p.x.rounded(.down)), y: Int(p.y.rounded(.down)))
            }
        }
        self.reference = reference
        let both = model.intersectionCount(reference), union = model.unionCount(reference)
        iou = union > 0 ? Float(both) / Float(union) : 0
        var found: [(weight: Float, text: String)] = []
        // Proportions: the boxes' width for their height.
        if let rb = reference.box {
            let ma = mw / mh, ra = Float(rb.x1 - rb.x0 + 1) / Float(rb.y1 - rb.y0 + 1)
            let off = (ma - ra) / ra
            if abs(off) >= 0.08 {
                let p = Int((abs(off) * 100).rounded())
                found.append((Float(n * n), "persp: the model is \(p)% \(off > 0 ? "wider" : "narrower") for its height than the reference in the 3/4 view "
                              + "(width / height \(String(format: "%.2f", ma)) vs \(String(format: "%.2f", ra)))"))
            }
        }
        found += Self.regions(model: model, reference: reference, parts: self.parts)
        issues = found.sorted { $0.weight > $1.weight }.prefix(SilhouetteComparison.maxIssues).map(\.text)
        headline = "persp: IoU \(String(format: "%.2f", iou)) (3/4 view, \(how))"
    }

    /// Extra and missing areas on the image, with their place and part.
    static func regions(model: SilhouetteMask, reference: SilhouetteMask, parts: [SilhouettePart]) -> [(weight: Float, text: String)] {
        guard let rb = reference.box else { return [] }
        let n = model.width
        let referenceArea = max(reference.count, 1)
        let minimum = max(9, referenceArea / 250)
        var found: [(weight: Float, text: String)] = []
        for (extra, mask) in [(true, model.subtracting(reference).opened()), (false, reference.subtracting(model).opened())] {
            for group in mask.components() where group.count >= minimum {
                var sx: Float = 0, sy: Float = 0
                for k in group {
                    sx += Float(k % n)
                    sy += Float(k / n)
                }
                let cx = sx / Float(group.count), cy = sy / Float(group.count)
                let fx = (cx - Float(rb.x0)) / Float(max(rb.x1 - rb.x0 + 1, 1)), fy = (cy - Float(rb.y0)) / Float(max(rb.y1 - rb.y0 + 1, 1))
                let vertical = fy < 1.0 / 3 ? "upper" : fy > 2.0 / 3 ? "lower" : ""
                let horizontal = fx < 1.0 / 3 ? "left" : fx > 2.0 / 3 ? "right" : ""
                let place = [vertical, horizontal].filter { !$0.isEmpty }.joined(separator: "-")
                let share = Int((Float(group.count) / Float(referenceArea) * 100).rounded())
                var text = "persp: \(extra ? "extra" : "missing") area at the \(place.isEmpty ? "middle" : place) of the 3/4 view "
                    + "(\(max(share, 1))% of the reference's area)"
                if extra {
                    var best: (String, Int)?
                    for part in parts {
                        var hits = 0
                        for k in group where part.mask.cells[k] { hits += 1 }
                        if hits > 0, hits > best?.1 ?? 0 { best = (part.name, hits) }
                    }
                    if let best { text += "; drawn by \(best.0)" }
                } else {
                    var best: (String, Float)?
                    for part in parts {
                        guard let b = part.mask.box else { continue }
                        let dx = max(Float(b.x0) - cx, 0, cx - Float(b.x1)), dy = max(Float(b.y0) - cy, 0, cy - Float(b.y1))
                        if dx * dx + dy * dy < best?.1 ?? .infinity { best = (part.name, dx * dx + dy * dy) }
                    }
                    if let best { text += "; nearest part \(best.0)" }
                }
                found.append((Float(group.count), text))
            }
        }
        return found
    }
}

// MARK: Colors

@MainActor
enum MeshBuildColorComparison {
    /// Parts whose mean colors are further apart than this (OKLab) get an issue.
    static let colorThreshold: Float = 0.06
    /// Parts with fewer comparable pixels than this are left out.
    static let minimumPixels = 24
    /// Color issues per view.
    static let maxIssues = 4

    /// Each part's mean color in `render` against the reference's under it. `labels`: the nearest
    /// part per pixel (index into `names`); `referencePixel(i, j)`: where cell (i, j) falls in the
    /// reference image; `colors`: each part's color (sRGB 0-1) for the suggestion.
    static func compare(render: Image, labels: [Int32], names: [String], subject: MeshBuildReferenceSubject,
                        referencePixel: (Int, Int) -> (Int, Int), colors: [String: Vec3]) -> [MeshBuildCompareColor] {
        let n = render.width
        guard render.height == n, labels.count == n * n else { return [] }
        var sums = [(model: Vec3, reference: Vec3, linearModel: Vec3, linearReference: Vec3, count: Int)](
            repeating: (.zero, .zero, .zero, .zero, 0), count: names.count)
        func pixel(_ image: Image, _ x: Int, _ y: Int) -> Vec3 {
            let k = (y * image.width + x) * 4
            return Vec3(Float(image.pixels[k]), Float(image.pixels[k + 1]), Float(image.pixels[k + 2])) / 255
        }
        for j in 1..<(n - 1) {
            for i in 1..<(n - 1) {
                let l = labels[j * n + i]
                // Inside the part's own area (no edge pixels, which blend with what is behind).
                guard l >= 0, labels[j * n + i - 1] == l, labels[j * n + i + 1] == l, labels[(j - 1) * n + i] == l,
                      labels[(j + 1) * n + i] == l else { continue }
                let (x, y) = referencePixel(i, j)
                guard subject.contains(x: x, y: y) else { continue }
                let m = pixel(render, i, j), r = pixel(subject.image, x, y)
                let index = Int(l)
                sums[index].model += StyleColorMath.oklab(m)
                sums[index].reference += StyleColorMath.oklab(r)
                sums[index].linearModel += StyleColorMath.linear(m)
                sums[index].linearReference += StyleColorMath.linear(r)
                sums[index].count += 1
            }
        }
        var result: [MeshBuildCompareColor] = []
        for (index, s) in sums.enumerated() where s.count >= minimumPixels {
            let count = Float(s.count)
            let m = s.model / count, r = s.reference / count
            let lm = s.linearModel / count, lr = s.linearReference / count
            var suggestion: Vec3?
            if let current = colors[names[index]] {
                let ratio = Vec3(lr.x / max(lm.x, 1e-4), lr.y / max(lm.y, 1e-4), lr.z / max(lm.z, 1e-4))
                let linear = StyleColorMath.linear(current) * ratio
                let srgb = StyleColorMath.srgb(fromLinear: pointwiseMin(pointwiseMax(linear, .zero), Vec3(repeating: 1)))
                suggestion = Vec3((srgb.x * 100).rounded() / 100, (srgb.y * 100).rounded() / 100, (srgb.z * 100).rounded() / 100)
            }
            result.append(MeshBuildCompareColor(part: names[index], deltaE: (length(m - r) * 1000).rounded() / 1000,
                                                model: hex(StyleColorMath.srgb(fromOKLab: m)), reference: hex(StyleColorMath.srgb(fromOKLab: r)),
                                                suggestion: suggestion, pixels: s.count))
        }
        return result.sorted { $0.deltaE > $1.deltaE }
    }

    /// The issue lines for colors off by more than the threshold, worst first.
    static func issues(_ colors: [MeshBuildCompareColor], view: String) -> [String] {
        colors.filter { $0.deltaE >= colorThreshold }.prefix(maxIssues).map { c in
            let m = StyleColorMath.oklab(color(c.model)), r = StyleColorMath.oklab(color(c.reference))
            var how: [String] = []
            let dl = m.x - r.x
            if abs(dl) >= 0.04 { how.append("\(dl < 0 ? "darker" : "lighter") (lightness \(String(format: "%.2f", m.x)) vs \(String(format: "%.2f", r.x)))") }
            let cm = hypotf(m.y, m.z), cr = hypotf(r.y, r.z)
            if abs(cm - cr) >= 0.03 { how.append(cm < cr ? "less saturated" : "more saturated") }
            if cm >= 0.03 || cr >= 0.03 {
                let da = m.y - r.y, db = m.z - r.z
                var lean: [String] = []
                if abs(da) >= 0.03 { lean.append(da > 0 ? "redder" : "greener") }
                if abs(db) >= 0.03 { lean.append(db > 0 ? "yellower" : "bluer") }
                if !lean.isEmpty { how.append(lean.joined(separator: " and ")) }
            }
            var text = "\(view): '\(c.part)' color is off (OKLab ΔE \(String(format: "%.2f", c.deltaE)))"
            if !how.isEmpty { text += ": " + how.joined(separator: ", ") }
            text += "; rendered \(c.model), reference \(c.reference)"
            if let s = c.suggestion { text += "; try color [\(trim(s.x)), \(trim(s.y)), \(trim(s.z))]" }
            return text
        }
    }

    static func trim(_ x: Float) -> String { MeshBuildSpatial.meters(x) }

    static func hex(_ c: Vec3) -> String {
        "#" + [c.x, c.y, c.z].map { value -> String in
            let digits = String(Int(min(max(value * 255, 0), 255).rounded()), radix: 16)
            return digits.count < 2 ? "0" + digits : digits
        }.joined()
    }

    static func color(_ hex: String) -> Vec3 {
        let digits = Array(hex.dropFirst())
        func channel(_ k: Int) -> Float { Float(Int(String(digits[k * 2..<k * 2 + 2]), radix: 16) ?? 0) / 255 }
        return digits.count == 6 ? Vec3(channel(0), channel(1), channel(2)) : .zero
    }
}

extension StyleColorMath {
    /// Display sRGB (0-1) of an OKLab color.
    static func srgb(fromOKLab lab: Vec3) -> Vec3 {
        let l = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z
        let m = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z
        let s = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z
        let l3 = l * l * l, m3 = m * m * m, s3 = s * s * s
        let linear = Vec3(4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3,
                          -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3,
                          -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3)
        return StyleColorMath.srgb(fromLinear: pointwiseMin(pointwiseMax(linear, .zero), Vec3(repeating: 1)))
    }
}
