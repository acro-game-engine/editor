import EditorCore
import Engine
import Foundation

// `meshBuild.compare`: a mesh build against reference images, one per view, with scores and the
// differences in words (MeshBuildSilhouette.swift does the measuring).
//
// Why a tool of its own rather than a `reference` key on meshBuild.preview: the comparison needs
// arguments the preview doesn't (images, real sizes, background keys), returns a different
// result (per-view scores, issues and part boxes) and a different picture (aligned
// render / reference / difference tiles per view, not the fixed 2 x 2), and its scores are
// measured on the CPU from the model's triangles, so it also runs without a GPU (headless
// editors and tests get the difference tiles and every score; the window adds the rendered
// model). The preview stays the quick "what did I build" look.

/// Reference images by view (paths under the project).
public struct MeshBuildReferenceViews: Codable, Equatable, Sendable {
    public var front: String?
    public var right: String?
    public var top: String?
    public var back: String?
    public var left: String?
    /// A 3/4 picture: scored against the preview's 3/4 view (fitted on the image).
    public var persp: String?

    public init(front: String? = nil, right: String? = nil, top: String? = nil, back: String? = nil, left: String? = nil,
                persp: String? = nil) {
        self.front = front
        self.right = right
        self.top = top
        self.back = back
        self.left = left
        self.persp = persp
    }

    var entries: [(MeshBuildPreviewView, String)] {
        [(.front, front), (.right, right), (.top, top), (.back, back), (.left, left), (.threeQuarter, persp)]
            .compactMap { view, path in path.map { (view, $0) } }
    }
}

/// The real object's size, meters (any of them).
public struct MeshBuildReferenceSize: Codable, Equatable, Sendable {
    /// Along x (left to right).
    public var width: Float?
    /// Along y (up).
    public var height: Float?
    /// Along z (front to back).
    public var depth: Float?

    public init(width: Float? = nil, height: Float? = nil, depth: Float? = nil) {
        self.width = width
        self.height = height
        self.depth = depth
    }

    /// The sizes along an orthographic view's image x and y.
    func known(in view: SilhouetteView) -> (x: Float?, y: Float?) {
        func along(_ d: Vec3) -> Float? {
            switch SilhouetteView.axis(d).name {
            case "x": width
            case "y": height
            default: depth
            }
        }
        return (along(view.right), along(view.up))
    }
}

public enum MeshBuildCompareLayout: String, Codable, CaseIterable, Sendable {
    /// Per view: the render with the reference's outline, and the difference map.
    case overlay
    /// Per view: the reference (aligned), the render, and the difference map.
    case sideBySide
}

/// One part's box in a comparison.
public struct MeshBuildComparePart: Codable, Equatable, Sendable {
    public var name: String
    /// [x, y, width, height] in pixels of the returned image, on the difference tile (the
    /// render tile has the same box at its own offset).
    public var box: [Int]
    /// Where it is in the world, on the view's two axes ("x -0.05–0.05 m, y 0–0.1 m").
    public var extent: String
}

/// Where a view's tiles are in the image: [x, y, width, height] pixels.
public struct MeshBuildCompareTiles: Codable, Equatable, Sendable {
    public var render: [Int]?
    public var reference: [Int]?
    public var difference: [Int]?
}

/// One view's comparison.
public struct MeshBuildCompareView: Codable, Equatable, Sendable {
    /// front, right, top, back, left or persp.
    public var view: String
    public var image: String
    /// Intersection over union of the model's and the reference's silhouettes (1 = the same);
    /// nil for a persp reference the 3/4 view can't score.
    public var iou: Float?
    /// How the reference was scaled ("fitted to the model's height", "real size: …").
    public var scale: String?
    /// How the subject was told from its background ("alpha", "background #ffffff").
    public var keyedBy: String?
    /// Sizes on the image [width, height] in meters.
    public var modelSize: [Float]?
    public var referenceSize: [Float]?
    /// What differs, biggest first (shape, then colors).
    public var issues: [String]
    /// With the rendered tiles: each part's color against the reference's under it, worst first.
    public var colors: [MeshBuildCompareColor]?
    /// Both silhouettes' widths at six heights (bottom to top; the top view back to front):
    /// numbers for a lathe profile or loft sections.
    public var profile: String?
    public var parts: [MeshBuildComparePart]
    public var tiles: MeshBuildCompareTiles
}

public enum MeshBuildCompareCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable, MeshBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// One reference image (path under the project) for the front view.
        public var reference: String?
        /// Reference images by view.
        public var references: MeshBuildReferenceViews?
        /// The real object's size in meters: fixes the reference's scale (else it is fitted to the model).
        public var referenceSize: MeshBuildReferenceSize?
        /// Without a size: "height" (default) or "width" of the model the reference is fitted to.
        public var fit: String?
        /// The reference's backdrop color [r, g, b] 0-1 (default: transparent pixels if any, else the border's color).
        public var background: Vec3?
        /// How far (0-1, largest channel difference) a pixel's color may be from the backdrop and still be backdrop (default 0.15).
        public var tolerance: Float?
        /// overlay (default) or sideBySide.
        public var layout: MeshBuildCompareLayout?
        /// Tile size in pixels (default 320).
        public var size: Int?
        /// Draw each part's box and name on the tiles (default true).
        public var partBoxes: Bool?

        public init(asset: AssetReference? = nil, path: String? = nil, reference: String? = nil, references: MeshBuildReferenceViews? = nil,
                    referenceSize: MeshBuildReferenceSize? = nil, fit: String? = nil, background: Vec3? = nil, tolerance: Float? = nil,
                    layout: MeshBuildCompareLayout? = nil, size: Int? = nil, partBoxes: Bool? = nil) {
            self.asset = asset
            self.path = path
            self.reference = reference
            self.references = references
            self.referenceSize = referenceSize
            self.fit = fit
            self.background = background
            self.tolerance = tolerance
            self.layout = layout
            self.size = size
            self.partBoxes = partBoxes
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The PNG (sent as image content over MCP): a row of tiles per view.
        public var image: CommandImage
        /// Mean IoU and the first thing to fix.
        public var summary: String
        /// Mean IoU over the scored views.
        public var score: Float?
        /// Every view's headline and issues, as lines.
        public var feedback: [String]
        public var views: [MeshBuildCompareView]
        /// Whether the image has the rendered model (needs the editor window); without it the
        /// difference tiles and all scores are still there.
        public var rendered: Bool
        public var bounds: MeshBuildBounds?
        public var warnings: [String]
    }

    public static let id: CommandID = "meshBuild.compare"
    public static let title = "Compare Mesh Build"
    public static let doc = "Compares a .meshbuild model with reference images and says where they differ, so you can fix the shape and compare again. `reference`: one image (a path under the project, e.g. \"Assets/Refs/mug.png\") for the front view; `references`: {front, right, top, back, left, persp} paths. Images: PNG, JPEG or TGA of the subject seen straight on (orthographic-like: a side photo or drawing; a 3/4 shot only as persp), on a transparent background (alpha) or a plain backdrop (`background` [r,g,b] 0-1; default: the color of the image's border; `tolerance` 0-1, default 0.15); a filled silhouette works best (outline drawings and subjects the color of the backdrop don't). Alignment: the reference's subject box is centered on the model's box horizontally and stands on the model's bottom (top view: centered); its scale comes from `referenceSize` {width (x), height (y), depth (z)} meters when given (so absolute size errors show), else it is fitted to the model's height (`fit`: \"width\" for its width). Scoring is on the model's exact silhouette (its triangles, rest pose, mirror/repeat copies included). persp: scored against the preview's 3/4 view (yaw about 39°, pitch about 25°: from the front right, above): the reference is fitted on the image (centered, same bottom, the model's height there or `fit` width), with IoU, proportions (width for height) and extra / missing areas by place on the image and part; it counts in the mean. Returns per view `iou` (1 = same silhouette), sizes, `issues` in words (bands where the model is wider / narrower / taller with which edge sticks out, extra and missing areas with their location and the part that draws or is nearest them; first, when the reference fits much better flipped, that the model is built mirrored and which parts to move), `profile` (both silhouettes' widths at six heights: numbers for a lathe profile or loft sections), `parts` (each part's box on the image and its world extent), the summary and `feedback` lines, plus bounds and warnings. Colors (only with the rendered tiles): `colors` per view, each part's mean rendered color against the reference's under it (OKLab ΔE, #rrggbb both, a `suggestion` color to try: the part's color scaled toward the reference, lighting included), and an issue for each part off by ΔE 0.06 or more (darker / lighter, more / less saturated, redder / greener / yellower / bluer; the reference should be a photo or painting in true colors, lit evenly). Image: a row per view; `layout` \"overlay\" (default: the render with the reference's outline in cyan, and a difference map: gray both, orange model only, blue reference only) or \"sideBySide\" (the aligned reference first); part boxes and names on both (`partBoxes`: false hides them); a persp row is the 3/4 render with the reference's outline, its difference map and the reference picture. `size`: tile pixels (default 320). The rendered tiles need the editor window; without it (headless) the image has the reference and difference tiles and every shape score, but no colors. Read-only."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }

    static let defaultTileSize = 320

    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<Result> {
        let (id, build) = try session.resolveMeshBuild(arguments, title)
        guard let assets = session.assets, let project = session.project else { throw CommandError.failed(noProjectReason) }
        if let error = assets.record(id)?.importError { throw CommandError.failed("\(title): the model didn't import: \(error)") }
        guard let prefab = assets.prefab(AssetReference(id)) else { throw CommandError.failed("\(title): the model didn't import") }
        var entries = arguments.references?.entries ?? []
        if let single = arguments.reference {
            guard !entries.contains(where: { $0.0 == .front }) else {
                throw CommandError.failed("\(title): `reference` is the front image; don't also pass references.front")
            }
            entries.insert((.front, single), at: 0)
        }
        guard !entries.isEmpty else {
            throw CommandError.failed("\(title) needs `reference` (a front image) or `references` {front, right, top, back, left, persp}: image paths under the project")
        }
        if let fit = arguments.fit, fit != "height", fit != "width" { throw CommandError.failed("\(title): `fit` is \"height\" or \"width\"") }
        let subjects = try entries.map { view, path in
            (view, path, try MeshBuildReferenceSubject.extract(try loadReference(path, project: project), background: arguments.background,
                                                               tolerance: arguments.tolerance))
        }
        let size = min(max(arguments.size ?? defaultTileSize, MeshBuildPreviewScene.tileSizes.lowerBound), MeshBuildPreviewScene.tileSizes.upperBound)
        let wantsPersp = subjects.contains { $0.0 == .threeQuarter }
        let meshes: (MeshHandle) -> MeshGeometry? = { handle in handle.assetReference.flatMap { assets.mesh($0) } ?? MeshGeometry.builtin(handle) }
        let scene = try MeshBuildPreviewScene(build: build, prefab: prefab, views: wantsPersp ? [.threeQuarter] : [], tileSize: size,
                                              labels: false, highlight: [], animation: nil, time: nil, meshes: meshes)
        var colors: [String: Vec3] = [:]
        for part in build.expanded().parts where colors[part.name] == nil { colors[part.name] = part.color }
        let comparison = MeshBuildComparison(scene: scene, subjects: subjects, size: size, referenceSize: arguments.referenceSize,
                                             fit: arguments.fit ?? "height", layout: arguments.layout ?? .overlay,
                                             partBoxes: arguments.partBoxes ?? true, colors: colors, meshes: meshes)
        let check = MeshBuildResult(id, build, in: session)
        let finish: ([Image]) throws -> Result = { renders in
            let (image, views) = comparison.compose(renders: renders.isEmpty ? nil : renders)
            return comparison.result(image: image, views: views, rendered: !renders.isEmpty, path: check.path, bounds: check.bounds,
                                     warnings: check.warnings)
        }
        guard let host = session.host, host.canRender, let future = host.capture(world: scene.world, views: comparison.captureViews) else {
            return CommandFuture(try finish([]))
        }
        return future.map { tiles in
            guard tiles.count == comparison.captureViews.count else { throw CommandError.failed("\(title): a view didn't render") }
            return try finish(tiles)
        }
    }

    /// Reads a reference image at `path` (relative to the project folder, or to its Assets folder; absolute paths must be inside the project).
    static func loadReference(_ path: String, project: Project) throws -> Image {
        let root = project.root.standardizedFileURL
        let candidates: [URL] = path.hasPrefix("/")
            ? [URL(fileURLWithPath: path)]
            : [root.appendingPathComponent(path), project.assetsURL.appendingPathComponent(path)]
        for url in candidates.map(\.standardizedFileURL) {
            guard url.path.hasPrefix(root.path + "/") else {
                throw CommandError.failed("The reference image \(path) isn't inside the project folder (\(root.path))")
            }
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            do { return try ImageDecoder.decode(contentsOf: url) } catch {
                throw CommandError.failed("The reference image \(path) couldn't be read (PNG, JPEG or TGA): \(error)")
            }
        }
        throw CommandError.failed("No reference image at \(path) (paths are relative to the project folder or its Assets folder)")
    }
}

/// The measured side of a comparison: frames, silhouettes, scores; then the tiles.
@MainActor
struct MeshBuildComparison {
    struct ScoredView {
        var view: SilhouetteView
        var path: String
        var subject: MeshBuildReferenceSubject
        var alignment: SilhouetteAlignment
        var frame: SilhouetteFrame
        var model: SilhouetteMask
        var reference: SilhouetteMask
        var parts: [SilhouettePart]
        var score: SilhouetteComparison
    }

    let scene: MeshBuildPreviewScene
    let size: Int
    let layout: MeshBuildCompareLayout
    let partBoxes: Bool
    /// Each part's color (sRGB 0-1), for color suggestions.
    let colors: [String: Vec3]
    let labeled: [(name: String, pieces: [(MeshGeometry, Mat4)])]
    private(set) var scored: [ScoredView] = []
    /// persp references, scored on the 3/4 view (MeshBuildCompare+Views.swift).
    private(set) var perspectives: [PerspectiveComparison] = []
    /// persp references the 3/4 view couldn't score (the model draws nothing there): only shown.
    private(set) var pictures: [(path: String, subject: MeshBuildReferenceSubject)] = []
    /// The views the host renders, in order: each scored view's, then the 3/4 one if a persp reference was given.
    private(set) var captureViews: [WorldCaptureView] = []

    init(scene: MeshBuildPreviewScene, subjects: [(MeshBuildPreviewView, String, MeshBuildReferenceSubject)], size: Int,
         referenceSize: MeshBuildReferenceSize?, fit: String, layout: MeshBuildCompareLayout, partBoxes: Bool,
         colors: [String: Vec3] = [:], meshes: (MeshHandle) -> MeshGeometry?) {
        self.scene = scene
        self.size = size
        self.layout = layout
        self.partBoxes = partBoxes
        self.colors = colors
        let labeled = scene.labeledMeshes(meshes: meshes)
        self.labeled = labeled
        for (kind, path, subject) in subjects {
            guard let view = SilhouetteView(kind) else {
                if let persp = scene.views.first,
                   let p = PerspectiveComparison(path: path, subject: subject, view: persp, labeled: labeled, fit: fit) {
                    perspectives.append(p)
                } else {
                    pictures.append((path, subject))
                }
                continue
            }
            guard let (lo, hi) = MeshBuildPreviewScene.planeBox(labeled, view: view) else { continue }
            let known = referenceSize?.known(in: view) ?? (nil, nil)
            let alignment = SilhouetteAlignment.align(subject, modelLo: lo, modelHi: hi, view: view, known: known, fit: fit)
            let (rlo, rhi) = alignment.planeBox(subject)
            let frame = SilhouetteFrame.around(lo: pointwiseMin(lo, rlo), hi: pointwiseMax(hi, rhi), size: size)
            let parts = MeshBuildPreviewScene.silhouettes(labeled, view: view, frame: frame)
            var model = SilhouetteMask(width: size, height: size)
            for part in parts { for k in model.cells.indices where part.mask.cells[k] { model.cells[k] = true } }
            let reference = alignment.mask(subject, on: frame)
            let score = SilhouetteComparison.compare(view: view, frame: frame, model: model, reference: reference, parts: parts,
                                                     scaleNote: alignment.how)
            scored.append(ScoredView(view: view, path: path, subject: subject, alignment: alignment, frame: frame, model: model,
                                     reference: reference, parts: parts, score: score))
            captureViews.append(renderView(view, frame: frame, iou: score.iou))
        }
        if !perspectives.isEmpty || !pictures.isEmpty, var persp = scene.views.first {
            if let p = perspectives.first { persp.title += " · IoU \(String(format: "%.2f", p.iou)) · cyan: reference" }
            captureViews.append(persp)
        }
    }

    /// An orthographic camera showing exactly `frame` (so the render lines up with the masks).
    private func renderView(_ view: SilhouetteView, frame: SilhouetteFrame, iou: Float) -> WorldCaptureView {
        let lo = scene.lo, hi = scene.hi
        let center = (lo + hi) / 2, half = (hi - lo) / 2
        let planeCenter = view.right * frame.center.x + view.up * frame.center.y + view.toCamera * dot(center, view.toCamera)
        let depth = length(half) + 1
        let r = frame.half
        let sceneView = SceneView(view: Mat4.lookAt(eye: planeCenter + view.toCamera * depth, target: planeCenter, up: view.up),
                                  projection: Mat4.orthographic(left: -r, right: r, bottom: -r, top: r, near: 0.01, far: depth * 2 + 1),
                                  clearColor: MeshBuildPreviewScene.background)
        let draw = DebugDraw()
        let behind = -view.toCamera
        let origin = view.toCamera.y > 0.5 ? Vec3(planeCenter.x, 0, planeCenter.z) : planeCenter + behind * (abs(dot(half, behind)) + 0.001)
        scene.grid(draw, origin: origin, u: view.right, v: view.up, halfSize: r)
        if view.toCamera.y < 0.5 {
            let ground = Vec3(planeCenter.x, 0, planeCenter.z)
            draw.line(ground - view.right * r, ground + view.right * r, color: Vec4(0.85, 0.85, 0.9, 1), style: DebugDraw.Style(width: 2))
        }
        let title = "\(view.kind.title) · IoU \(String(format: "%.2f", iou)) · cyan: reference"
        return WorldCaptureView(view: sceneView, width: size, height: size, draw: draw, title: title)
    }

    // MARK: Picture

    private static let palette: [SIMD3<Float>] = [
        SIMD3(255, 214, 102), SIMD3(120, 230, 140), SIMD3(255, 128, 200), SIMD3(140, 200, 255), SIMD3(255, 160, 90),
        SIMD3(200, 160, 255), SIMD3(120, 240, 230), SIMD3(240, 240, 120),
    ]

    /// The image (a row of tiles per view) and the per-view results. `renders`: the captured
    /// views in `captureViews` order, or nil without a GPU.
    func compose(renders: [Image]?) -> (Image, [MeshBuildCompareView]) {
        var rows: [[MeshBuildCanvas]] = []
        /// Per scored view then per 3/4 view: the colors (nil without a render).
        var colorResults: [[MeshBuildCompareColor]?] = []
        var kinds: [[String]] = []
        for (index, s) in scored.enumerated() {
            var row: [MeshBuildCanvas] = [], names: [String] = []
            if layout == .sideBySide {
                row.append(referenceTile(s))
                names.append("reference")
            }
            if let renders, renders.indices.contains(index) {
                var tile = MeshBuildCanvas(renders[index])
                outline(s.reference, on: &tile, color: SIMD3(80, 225, 255))
                if partBoxes { drawParts(s.parts, on: &tile) }
                row.append(tile)
                names.append("render")
                // Colors: the nearest part per pixel, seen by the render's camera.
                let labels = PreviewProjector.labels(labeled, view: captureViews[index].view, size: size, perspective: false)
                colorResults.append(MeshBuildColorComparison.compare(
                    render: renders[index], labels: labels, names: labeled.map(\.name), subject: s.subject,
                    referencePixel: { i, j in
                        let p = s.alignment.pixel(Vec2(s.frame.u(i), s.frame.v(j)))
                        return (Int(p.x.rounded(.down)), Int(p.y.rounded(.down)))
                    }, colors: colors))
            } else {
                colorResults.append(nil)
            }
            row.append(differenceTile(s))
            names.append("difference")
            rows.append(row)
            kinds.append(names)
        }
        let perspRender = renders.flatMap { $0.indices.contains(scored.count) ? $0[scored.count] : nil }
        for p in perspectives {
            var row: [MeshBuildCanvas] = [], names: [String] = []
            if layout == .sideBySide {
                row.append(perspReferenceTile(p))
                names.append("reference")
            }
            if let perspRender {
                var tile = MeshBuildCanvas(perspRender)
                outline(p.reference, on: &tile, color: SIMD3(80, 225, 255))
                if partBoxes { drawParts(p.parts, on: &tile) }
                row.append(tile)
                names.append("render")
                let names = p.parts.map(\.name)
                let labels = p.labels.map { l -> Int32 in l < 0 ? -1 : Int32(names.firstIndex(of: labeled[Int(l)].name) ?? -1) }
                colorResults.append(MeshBuildColorComparison.compare(render: perspRender, labels: labels, names: names, subject: p.subject,
                                                                     referencePixel: p.referencePixel, colors: colors))
            } else {
                colorResults.append(nil)
            }
            row.append(perspDifferenceTile(p))
            names.append("difference")
            if layout == .overlay {
                row.append(pictureTile(p.subject, title: "Reference 3/4"))
                names.append("picture")
            }
            rows.append(row)
            kinds.append(names)
        }
        for picture in pictures {
            var row: [MeshBuildCanvas] = []
            var names: [String] = []
            if let perspRender {
                row.append(MeshBuildCanvas(perspRender))
                names.append("render")
            }
            row.append(pictureTile(picture.subject, title: "Reference 3/4 (not scored: the model draws nothing in the 3/4 view)"))
            names.append("reference")
            rows.append(row)
            kinds.append(names)
        }
        let gap = 2
        let columns = rows.map(\.count).max() ?? 1
        let width = columns * size + (columns - 1) * gap, height = max(rows.count, 1) * size + max(rows.count - 1, 0) * gap
        var canvas = MeshBuildCanvas(width: width, height: height, color: SIMD3(20, 21, 24))
        var placed: [[String: [Int]]] = []
        for (r, row) in rows.enumerated() {
            var spots: [String: [Int]] = [:]
            for (c, tile) in row.enumerated() {
                let x = c * (size + gap), y = r * (size + gap)
                canvas.paste(tile.image, x: x, y: y)
                spots[kinds[r][c]] = [x, y, size, size]
            }
            placed.append(spots)
        }
        var views: [MeshBuildCompareView] = []
        for (index, s) in scored.enumerated() {
            let spots = placed[index]
            let origin = spots["difference"] ?? [0, 0]
            let parts = s.parts.compactMap { part -> MeshBuildComparePart? in
                guard let b = part.mask.box else { return nil }
                let c = s.frame.cell
                let extent = SilhouetteView.range(s.frame.u(b.x0) - c / 2, s.frame.u(b.x1) + c / 2, along: s.view.right) + ", "
                    + SilhouetteView.range(s.frame.v(b.y1) - c / 2, s.frame.v(b.y0) + c / 2, along: s.view.up)
                return MeshBuildComparePart(name: part.name, box: [origin[0] + b.x0, origin[1] + b.y0, b.x1 - b.x0 + 1, b.y1 - b.y0 + 1],
                                            extent: extent)
            }
            let colors = colorResults[index]
            views.append(MeshBuildCompareView(
                view: s.view.kind.rawValue, image: s.path, iou: (s.score.iou * 1000).rounded() / 1000, scale: s.alignment.how,
                keyedBy: s.subject.keyedBy, modelSize: [s.score.modelSize.x, s.score.modelSize.y].map { ($0 * 1000).rounded() / 1000 },
                referenceSize: [s.score.referenceSize.x, s.score.referenceSize.y].map { ($0 * 1000).rounded() / 1000 },
                issues: s.score.issues + MeshBuildColorComparison.issues(colors ?? [], view: s.view.kind.rawValue), colors: colors,
                profile: s.score.profile, parts: parts,
                tiles: MeshBuildCompareTiles(render: spots["render"], reference: spots["reference"], difference: spots["difference"])))
        }
        for (index, p) in perspectives.enumerated() {
            let spots = placed[scored.count + index]
            let origin = spots["difference"] ?? [0, 0]
            let parts = p.parts.compactMap { part -> MeshBuildComparePart? in
                guard let b = part.mask.box else { return nil }
                return MeshBuildComparePart(name: part.name, box: [origin[0] + b.x0, origin[1] + b.y0, b.x1 - b.x0 + 1, b.y1 - b.y0 + 1],
                                            extent: "3/4 image x \(b.x0)–\(b.x1) px, y \(b.y0)–\(b.y1) px")
            }
            let colors = colorResults[scored.count + index]
            views.append(MeshBuildCompareView(view: "persp", image: p.path, iou: (p.iou * 1000).rounded() / 1000, scale: p.how,
                                              keyedBy: p.subject.keyedBy, issues: p.issues + MeshBuildColorComparison.issues(colors ?? [], view: "persp"),
                                              colors: colors, parts: parts,
                                              tiles: MeshBuildCompareTiles(render: spots["render"], reference: spots["reference"], difference: spots["difference"])))
        }
        for (index, picture) in pictures.enumerated() {
            let spots = placed[scored.count + perspectives.count + index]
            views.append(MeshBuildCompareView(view: "persp", image: picture.path, keyedBy: picture.subject.keyedBy,
                                              issues: ["persp: not scored: the model draws nothing in the 3/4 view"],
                                              parts: [], tiles: MeshBuildCompareTiles(render: spots["render"], reference: spots["reference"])))
        }
        return (canvas.image, views)
    }

    func result(image: Image, views: [MeshBuildCompareView], rendered: Bool, path: String, bounds: MeshBuildBounds?,
                warnings: [String]) -> MeshBuildCompareCommand.Result {
        // Scored views: the orthographic ones, then the 3/4 ones (`views` is in that order).
        let headlines = scored.map(\.score.headline) + perspectives.map(\.headline)
        let profiles = scored.map(\.score.profile) + perspectives.map { _ in "" }
        let scoredViews = Array(views.prefix(headlines.count))
        let ious = scoredViews.compactMap(\.iou)
        let score = ious.isEmpty ? nil : (ious.reduce(0, +) / Float(ious.count) * 1000).rounded() / 1000
        var summary = "\(path): "
        if let score {
            summary += "mean IoU \(String(format: "%.2f", score)) ("
                + scoredViews.map { "\($0.view) \(String(format: "%.2f", $0.iou ?? 0))" }.joined(separator: ", ") + ")"
            // The weakest view's biggest issue first.
            if let worst = scoredViews.min(by: { ($0.iou ?? 0) < ($1.iou ?? 0) }), let first = worst.issues.first {
                summary += ". Fix first: " + first
            } else if let first = scoredViews.lazy.flatMap(\.issues).first {
                summary += ". Fix first: " + first
            } else {
                summary += ". No differences above the reporting thresholds"
            }
        } else {
            summary += "no scored views"
        }
        if !rendered { summary += ". No render tiles (no editor window): the difference tiles show the silhouettes; colors aren't compared" }
        var feedback: [String] = []
        for (k, view) in scoredViews.enumerated() {
            feedback.append(headlines[k])
            feedback += view.issues
            if !profiles[k].isEmpty { feedback.append(profiles[k]) }
        }
        return MeshBuildCompareCommand.Result(image: CommandImage(png: image), summary: summary, score: score, feedback: feedback,
                                              views: views, rendered: rendered, bounds: bounds, warnings: warnings)
    }

    private func color(_ index: Int) -> SIMD3<Float> { Self.palette[index % Self.palette.count] }

    private func drawParts(_ parts: [SilhouettePart], on canvas: inout MeshBuildCanvas) {
        for (index, part) in parts.prefix(32).enumerated() {
            guard let b = part.mask.box else { continue }
            canvas.rectangle(x0: b.x0, y0: b.y0, x1: b.x1, y1: b.y1, color: color(index), alpha: 0.85)
            canvas.text(part.name, x: b.x0 + 2, y: b.y0 + 1, size: 11, color: color(index))
        }
    }

    /// Gray where both are, orange where only the model is, blue where only the reference is.
    private func differenceTile(_ s: ScoredView) -> MeshBuildCanvas {
        var canvas = MeshBuildCanvas(width: size, height: size, color: SIMD3(24, 26, 30))
        // Grid lines and the ground.
        let spacing = scene.gridSpacing
        let f = s.frame
        for (horizontal, axisLo, axisHi) in [(false, f.left, f.left + 2 * f.half), (true, f.top - 2 * f.half, f.top)] {
            var k = (axisLo / spacing).rounded(.up)
            while k * spacing <= axisHi, k < (axisLo / spacing).rounded(.up) + 400 {
                let g = f.grid(Vec2(k * spacing, k * spacing))
                let shade: SIMD3<Float> = abs(k) < 1e-3 && !(horizontal && s.view.kind != .top) ? SIMD3(70, 74, 86) : SIMD3(40, 43, 50)
                if horizontal { canvas.horizontalLine(y: Int(g.y), color: shade) } else { canvas.verticalLine(x: Int(g.x), color: shade) }
                k += 1
            }
        }
        if s.view.kind != .top {
            canvas.horizontalLine(y: Int(f.grid(Vec2(0, 0)).y), color: SIMD3(200, 200, 210))
        }
        for j in 0..<size {
            for i in 0..<size {
                let m = s.model[i, j], r = s.reference[i, j]
                guard m || r else { continue }
                canvas.set(i, j, m && r ? SIMD3(150, 152, 160) : m ? SIMD3(240, 120, 50) : SIMD3(60, 140, 255))
            }
        }
        if partBoxes { drawParts(s.parts, on: &canvas) }
        canvas.text("\(s.view.kind.title) · IoU \(String(format: "%.2f", s.score.iou))", x: 6, y: 4, size: 13, color: SIMD3(235, 235, 240))
        canvas.text("orange: model only · blue: reference only", x: 6, y: size - 18, size: 11, color: SIMD3(200, 200, 205))
        return canvas
    }

    /// The 3/4 view's difference map (no grid: a perspective has no single scale).
    private func perspDifferenceTile(_ p: PerspectiveComparison) -> MeshBuildCanvas {
        var canvas = MeshBuildCanvas(width: size, height: size, color: SIMD3(24, 26, 30))
        for j in 0..<size {
            for i in 0..<size {
                let m = p.model[i, j], r = p.reference[i, j]
                guard m || r else { continue }
                canvas.set(i, j, m && r ? SIMD3(150, 152, 160) : m ? SIMD3(240, 120, 50) : SIMD3(60, 140, 255))
            }
        }
        if partBoxes { drawParts(p.parts, on: &canvas) }
        canvas.text("3/4 front right · IoU \(String(format: "%.2f", p.iou))", x: 6, y: 4, size: 13, color: SIMD3(235, 235, 240))
        canvas.text("orange: model only · blue: reference only", x: 6, y: size - 18, size: 11, color: SIMD3(200, 200, 205))
        return canvas
    }

    /// The 3/4 reference fitted onto the 3/4 view (aligned like its score).
    private func perspReferenceTile(_ p: PerspectiveComparison) -> MeshBuildCanvas {
        var canvas = MeshBuildCanvas(width: size, height: size, color: SIMD3(24, 26, 30))
        let image = p.subject.image
        for j in 0..<size {
            for i in 0..<size {
                let (x, y) = p.referencePixel(i, j)
                guard x >= 0, y >= 0, x < image.width, y < image.height else { continue }
                let k = (y * image.width + x) * 4
                canvas.blend(i, j, SIMD3(Float(image.pixels[k]), Float(image.pixels[k + 1]), Float(image.pixels[k + 2])),
                             alpha: Float(image.pixels[k + 3]) / 255)
            }
        }
        outline(p.model, on: &canvas, color: SIMD3(240, 120, 50))
        canvas.text("Reference 3/4 (fitted) · orange: model", x: 6, y: 4, size: 13, color: SIMD3(235, 235, 240))
        return canvas
    }

    /// The reference image resampled onto the view's frame (aligned like the scores).
    private func referenceTile(_ s: ScoredView) -> MeshBuildCanvas {
        var canvas = MeshBuildCanvas(width: size, height: size, color: SIMD3(24, 26, 30))
        let image = s.subject.image
        for j in 0..<size {
            for i in 0..<size {
                let p = s.alignment.pixel(Vec2(s.frame.u(i), s.frame.v(j)))
                let x = Int(p.x.rounded(.down)), y = Int(p.y.rounded(.down))
                guard x >= 0, y >= 0, x < image.width, y < image.height else { continue }
                let k = (y * image.width + x) * 4
                canvas.blend(i, j, SIMD3(Float(image.pixels[k]), Float(image.pixels[k + 1]), Float(image.pixels[k + 2])),
                             alpha: Float(image.pixels[k + 3]) / 255)
            }
        }
        outline(s.model, on: &canvas, color: SIMD3(240, 120, 50))
        canvas.text("Reference (aligned) · orange: model", x: 6, y: 4, size: 13, color: SIMD3(235, 235, 240))
        return canvas
    }

    /// A reference picture fitted into a tile.
    private func pictureTile(_ subject: MeshBuildReferenceSubject, title: String) -> MeshBuildCanvas {
        var canvas = MeshBuildCanvas(width: size, height: size, color: SIMD3(24, 26, 30))
        let image = subject.image
        let scale = Float(max(image.width, image.height)) / Float(size)
        let ox = (Float(size) - Float(image.width) / scale) / 2, oy = (Float(size) - Float(image.height) / scale) / 2
        for j in 0..<size {
            for i in 0..<size {
                let x = Int((Float(i) - ox) * scale), y = Int((Float(j) - oy) * scale)
                guard x >= 0, y >= 0, x < image.width, y < image.height else { continue }
                let k = (y * image.width + x) * 4
                canvas.blend(i, j, SIMD3(Float(image.pixels[k]), Float(image.pixels[k + 1]), Float(image.pixels[k + 2])),
                             alpha: Float(image.pixels[k + 3]) / 255)
            }
        }
        canvas.text(title, x: 6, y: 4, size: 13, color: SIMD3(235, 235, 240))
        return canvas
    }

    /// The cells of `mask` on its edge, drawn in `color`.
    private func outline(_ mask: SilhouetteMask, on canvas: inout MeshBuildCanvas, color: SIMD3<Float>) {
        for j in 0..<mask.height {
            for i in 0..<mask.width where mask[i, j] {
                let edge = i == 0 || j == 0 || i == mask.width - 1 || j == mask.height - 1
                    || !mask[i - 1, j] || !mask[i + 1, j] || !mask[i, j - 1] || !mask[i, j + 1]
                if edge { canvas.set(i, j, color) }
            }
        }
    }
}

/// An RGBA image to draw on: pixels, lines, boxes and text (the editor's UI font, on the CPU).
@MainActor
struct MeshBuildCanvas {
    private(set) var image: Image

    init(_ image: Image) { self.image = image }

    init(width: Int, height: Int, color: SIMD3<Float>) {
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for k in stride(from: 0, to: pixels.count, by: 4) {
            pixels[k] = UInt8(color.x); pixels[k + 1] = UInt8(color.y); pixels[k + 2] = UInt8(color.z)
        }
        image = Image(width: width, height: height, pixels: pixels)
    }

    mutating func set(_ x: Int, _ y: Int, _ color: SIMD3<Float>) { blend(x, y, color, alpha: 1) }

    mutating func blend(_ x: Int, _ y: Int, _ color: SIMD3<Float>, alpha: Float) {
        guard x >= 0, y >= 0, x < image.width, y < image.height, alpha > 0 else { return }
        let k = (y * image.width + x) * 4
        for c in 0..<3 {
            let old = Float(image.pixels[k + c])
            image.pixels[k + c] = UInt8(min(max(old + (color[c] - old) * min(alpha, 1), 0), 255).rounded())
        }
        image.pixels[k + 3] = 255
    }

    mutating func horizontalLine(y: Int, color: SIMD3<Float>) {
        for x in 0..<image.width { set(x, y, color) }
    }

    mutating func verticalLine(x: Int, color: SIMD3<Float>) {
        for y in 0..<image.height { set(x, y, color) }
    }

    mutating func rectangle(x0: Int, y0: Int, x1: Int, y1: Int, color: SIMD3<Float>, alpha: Float = 1) {
        guard x0 <= x1, y0 <= y1 else { return }
        for x in x0...x1 { blend(x, y0, color, alpha: alpha); blend(x, y1, color, alpha: alpha) }
        for y in y0...y1 { blend(x0, y, color, alpha: alpha); blend(x1, y, color, alpha: alpha) }
    }

    mutating func paste(_ tile: Image, x: Int, y: Int) {
        for row in 0..<tile.height where y + row < image.height {
            let count = min(tile.width, image.width - x) * 4
            guard count > 0 else { return }
            let source = row * tile.width * 4, destination = ((y + row) * image.width + x) * 4
            image.pixels.replaceSubrange(destination..<(destination + count), with: tile.pixels[source..<(source + count)])
        }
    }

    // MARK: Text

    private static var font: Font?? = nil
    private static let atlas = GlyphAtlas(pageSize: 512)

    private static var uiFont: Font? {
        if case .some(let loaded) = font { return loaded }
        let loaded = try? Font.bundledUI()
        font = .some(loaded)
        return loaded
    }

    /// Draws `text` with its top-left at (x, y), `size` pixels per em, with a dark shadow. Nothing without the font.
    mutating func text(_ text: String, x: Int, y: Int, size: Float, color: SIMD3<Float>) {
        guard let font = Self.uiFont else { return }
        let atlas = Self.atlas
        let baseline = Float(y) + font.ascent * size
        for (offset, shade) in [(Vec2(1, 1), SIMD3<Float>(0, 0, 0)), (Vec2(0, 0), color)] {
            var pen = Float(x) + offset.x
            var previous: Font.Glyph?
            for scalar in text.unicodeScalars {
                let glyph = font.glyph(for: scalar)
                if let previous { pen += font.kerning(previous, glyph) * size }
                previous = glyph
                defer { pen += font.advance(of: glyph) * size }
                guard let info = atlas.info(for: glyph, in: font) else { continue }
                let page = atlas.pixels(page: info.page), pageSize = Float(atlas.pageSize)
                let qx = pen + info.offset.x * size, qy = baseline + offset.y + info.offset.y * size
                let qw = info.extent.x * size, qh = info.extent.y * size
                let spread = Float(GlyphAtlas.padding) * size / GlyphAtlas.sdfSize
                for py in Int(qy.rounded(.down))...Int((qy + qh).rounded(.up)) {
                    for px in Int(qx.rounded(.down))...Int((qx + qw).rounded(.up)) {
                        let fx = (Float(px) + 0.5 - qx) / qw, fy = (Float(py) + 0.5 - qy) / qh
                        guard fx >= 0, fy >= 0, fx <= 1, fy <= 1 else { continue }
                        let u = (info.uvMin.x + (info.uvMax.x - info.uvMin.x) * fx) * pageSize - 0.5
                        let v = (info.uvMin.y + (info.uvMax.y - info.uvMin.y) * fy) * pageSize - 0.5
                        let d = Self.sample(page, size: atlas.pageSize, u, v)
                        // Distance in destination pixels: 128 on the edge, `spread` pixels per 128.
                        let distance = (d - 128) / 128 * spread
                        blend(px, py, shade, alpha: min(max(distance + 0.5, 0), 1))
                    }
                }
            }
        }
    }

    /// The first channel of an RGBA page at (u, v) pixels, bilinear.
    private static func sample(_ page: [UInt8], size: Int, _ u: Float, _ v: Float) -> Float {
        let x0 = min(max(Int(u.rounded(.down)), 0), size - 1), y0 = min(max(Int(v.rounded(.down)), 0), size - 1)
        let x1 = min(x0 + 1, size - 1), y1 = min(y0 + 1, size - 1)
        let tx = min(max(u - Float(x0), 0), 1), ty = min(max(v - Float(y0), 0), 1)
        func at(_ x: Int, _ y: Int) -> Float { Float(page[(y * size + x) * 4]) }
        let top = at(x0, y0) + (at(x1, y0) - at(x0, y0)) * tx
        let bottom = at(x0, y1) + (at(x1, y1) - at(x0, y1)) * tx
        return top + (bottom - top) * ty
    }
}
