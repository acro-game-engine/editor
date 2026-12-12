import EditorCore
import Engine
import Foundation

/// The face tools (Roadmap 8C): `face.shapes` lists a model's or an entity's blend shapes and what
/// the face system matches them to, `face.set` sets a scene entity's expression (one undo step),
/// and `face.visemes` draws a line's lip-sync track as a picture.
@MainActor
public enum EditorFaceCommands {
    public static let all: [any EditorCommand.Type] = [FaceShapesCommand.self, FaceSetCommand.self, FaceVisemesCommand.self]

    /// The mesh `renderer` draws (an asset, a built-in or a runtime mesh).
    static func geometry(of renderer: MeshRenderer, in session: EditorSession) -> MeshGeometry? {
        if let reference = renderer.mesh.assetReference, let mesh = session.assets?.mesh(reference) { return mesh }
        return session.world.runtimeMeshes.mesh(renderer.mesh.key) ?? MeshGeometry.builtin(renderer.mesh)
    }
}

public enum FaceShapesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// A model or `.character` asset ("asset:<id>").
        public var asset: AssetReference?
        /// Or its path relative to `Assets/`.
        public var path: String?
        /// Or a scene entity (it and its descendants).
        public var entity: EntityID?
        public init(asset: AssetReference? = nil, path: String? = nil, entity: EntityID? = nil) {
            self.asset = asset
            self.path = path
            self.entity = entity
        }
    }

    public struct Target: Codable, Equatable, Sendable {
        public var name: String
        public var defaultWeight: Float
        /// How many vertices it moves.
        public var vertices: Int
    }

    public struct Mesh: Codable, Equatable, Sendable {
        /// The mesh sub-asset ("mesh/Head") or the entity's name.
        public var mesh: String
        public var vertices: Int
        public var targets: [Target]
        /// Standard shape (`FaceShape`) to this mesh's target, for those it has.
        public var standard: [String: String]
        /// Visemes with a shape of their own on this mesh (viseme to target).
        public var visemes: [String: String]
    }

    public struct Result: Codable, Equatable, Sendable {
        public var meshes: [Mesh]
        /// Standard shapes no mesh has (expressions using them show less).
        public var missing: [String]
        /// The expression presets and the visemes `face.set` takes.
        public var expressions: [String]
        public var visemeNames: [String]
    }

    public static let id: CommandID = "face.shapes"
    public static let title = "List Blend Shapes"
    public static let doc = "Lists the blend shapes (morph targets) of a model or .character asset's meshes, or of a scene entity and its children: each target's name, default weight and vertex count, the standard face shapes (ARKit names: eyeBlinkLeft, jawOpen, mouthSmileLeft...) and visemes the face system matches to them, and the standard shapes no mesh has. A Face's shapeMap maps names that don't match."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }

    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        var meshes: [(String, MeshGeometry, [String: String])] = []
        if let entityID = arguments.entity {
            let world = session.world
            let root = try world.require(entityID)
            var stack = [root]
            let shapeMap = world.get(Face.self, for: root)?.shapeMap ?? [:]
            while let e = stack.popLast() {
                stack += world.children(of: e).reversed()
                guard let renderer = world.get(MeshRenderer.self, for: e),
                      let geometry = EditorFaceCommands.geometry(of: renderer, in: session) else { continue }
                meshes.append((world.get(Name.self, for: e)?.value ?? renderer.mesh.key, geometry, shapeMap))
            }
        } else {
            guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
            let id = try session.resolveAsset(arguments.asset, path: arguments.path, title)
            guard let record = assets.record(id) else { throw CommandError.failed("\(title): no asset \(id)") }
            if let error = record.importError { throw CommandError.failed("\(title): \(record.path) didn't import: \(error)") }
            for object in record.objects where object.kind == .mesh {
                if let geometry = assets.mesh(AssetReference(id, subAsset: object.id)) { meshes.append((object.id, geometry, [:])) }
            }
        }
        var found = Set<String>()
        let result = meshes.compactMap { name, geometry, shapeMap -> Mesh? in
            guard let targets = geometry.morphTargets, !targets.isEmpty else { return nil }
            let matcher = FaceShapeMatcher(names: targets.map(\.name), shapeMap: shapeMap)
            var standard: [String: String] = [:], visemes: [String: String] = [:]
            for shape in FaceShape.all { if let target = matcher.target(for: shape) { standard[shape] = target; found.insert(shape) } }
            for viseme in Viseme.allCases { if let target = matcher.target(for: viseme) { visemes[viseme.rawValue] = target } }
            return Mesh(mesh: name, vertices: geometry.vertices.count,
                        targets: targets.map { Target(name: $0.name, defaultWeight: $0.defaultWeight, vertices: $0.indices.count) },
                        standard: standard, visemes: visemes)
        }
        return Result(meshes: result, missing: result.isEmpty ? [] : FaceShape.all.filter { !found.contains($0) },
                      expressions: FaceExpressions.presetNames, visemeNames: Viseme.allCases.map(\.rawValue))
    }
}

public enum FaceSetCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The character (its root; a Face is added when it has none).
        public var entity: EntityID
        /// A preset (neutral, smile, happy, frown, sad, angry, surprised, blink, wink, browsUp, browsDown, jawOpen, pout) or one of the face's `expressions`.
        public var expression: String?
        /// 0...1.
        public var intensity: Float?
        /// Crossfade seconds.
        public var blendTime: Float?
        /// A held viseme (sil, PP, FF, TH, DD, kk, CH, SS, nn, RR, aa, E, I, O, U); "" lets go.
        public var viseme: String?
        /// The dialogue speaker id this face answers to.
        public var speaker: String?
        public var autoBlink: Bool?
        public var lipSync: Bool?
        /// Custom expressions to add or replace (weights by standard shape name or the model's own).
        public var expressions: [String: [String: Float]]?
        /// Standard shape name to the model's own, for names that don't match.
        public var shapeMap: [String: String]?

        public init(entity: EntityID, expression: String? = nil, intensity: Float? = nil, blendTime: Float? = nil, viseme: String? = nil,
                    speaker: String? = nil, autoBlink: Bool? = nil, lipSync: Bool? = nil, expressions: [String: [String: Float]]? = nil,
                    shapeMap: [String: String]? = nil) {
            self.entity = entity
            self.expression = expression
            self.intensity = intensity
            self.blendTime = blendTime
            self.viseme = viseme
            self.speaker = speaker
            self.autoBlink = autoBlink
            self.lipSync = lipSync
            self.expressions = expressions
            self.shapeMap = shapeMap
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        public var face: Face
        /// Entities under the character with blend shapes the face drives.
        public var meshes: Int
        /// Shapes of the expression (and held viseme) no mesh under the character has.
        public var unmatched: [String]
    }

    public static let id: CommandID = "face.set"
    public static let title = "Set Face"
    public static let doc = "Sets a scene character's Face in one undo step (adding one if it has none): `expression` (a preset: \(FaceExpressions.presetNames.joined(separator: ", ")), or one of its `expressions`), `intensity`, `blendTime`, a held `viseme`, its dialogue `speaker` id, `autoBlink`, `lipSync`, custom `expressions` and a `shapeMap` for blend shapes with other names. Reports the shapes no mesh under it has. Faces show in play mode (and in the Character Builder preview)."
    public static let isUndoable = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }

    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let world = session.world
        let entity = try world.require(arguments.entity)
        var face = world.get(Face.self, for: entity) ?? Face()
        if let expressions = arguments.expressions { face.expressions.merge(expressions) { $1 } }
        if let shapeMap = arguments.shapeMap { face.shapeMap.merge(shapeMap) { $1 } }
        if let expression = arguments.expression {
            guard FaceExpressions.presets[expression] != nil || face.expressions[expression] != nil else {
                throw CommandError.failed("\(title): unknown expression '\(expression)' (presets: \(FaceExpressions.presetNames.joined(separator: ", ")))")
            }
            face.expression = expression
        }
        if let viseme = arguments.viseme {
            guard viseme.isEmpty || Viseme(name: viseme) != nil else {
                throw CommandError.failed("\(title): unknown viseme '\(viseme)' (\(Viseme.allCases.map(\.rawValue).joined(separator: ", ")))")
            }
            face.viseme = viseme
        }
        if let intensity = arguments.intensity { face.intensity = min(max(intensity, 0), 1) }
        if let blendTime = arguments.blendTime { face.blendTime = max(blendTime, 0) }
        if let speaker = arguments.speaker { face.speaker = speaker }
        if let autoBlink = arguments.autoBlink { face.autoBlink = autoBlink }
        if let lipSync = arguments.lipSync { face.lipSync = lipSync }
        if world.get(Face.self, for: entity) != face {
            try session.commands.check(session.perform(try AddComponentCommand(entity, face, in: world, label: "Set Face")), title)
        }
        // Which of the shapes it asks for no mesh has.
        let shaped = world.blendShapeEntities(under: entity)
        var names: [[String]] = []
        for e in shaped {
            if let shapes = world.get(BlendShapes.self, for: e), !shapes.names.isEmpty { names.append(shapes.names); continue }
            if let renderer = world.get(MeshRenderer.self, for: e), let targets = EditorFaceCommands.geometry(of: renderer, in: session)?.morphTargets {
                names.append(targets.map(\.name))
            }
        }
        let matchers = names.map { FaceShapeMatcher(names: $0, shapeMap: face.shapeMap) }
        var wanted = Set(FaceExpressions.weights(face.expression, custom: face.expressions)?.keys.map { $0 } ?? [])
        if let viseme = Viseme(name: face.viseme), viseme != .sil, !matchers.contains(where: { $0.target(for: viseme) != nil }) {
            wanted.formUnion(FaceExpressions.visemes[viseme]?.keys.map { $0 } ?? [])
        }
        let unmatched = wanted.filter { shape in !matchers.contains { $0.target(for: shape) != nil } }.sorted()
        return Result(face: face, meshes: shaped.count, unmatched: unmatched)
    }
}

public enum FaceVisemesCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The line's text (used when there is no `audio`).
        public var text: String?
        /// A sound file asset (path relative to Assets/ or "asset:<id>"): its loudness and spectrum drive the track.
        public var audio: String?
        /// Seconds the text is spread over (default: its speaking time).
        public var duration: Float?
        /// The picture's width in pixels (default 900).
        public var width: Int?
        public init(text: String? = nil, audio: String? = nil, duration: Float? = nil, width: Int? = nil) {
            self.text = text
            self.audio = audio
            self.duration = duration
            self.width = width
        }
    }

    public struct Key: Codable, Equatable, Sendable {
        public var time: Float
        public var viseme: String
    }

    public struct Result: Codable, Equatable, Sendable {
        public var image: CommandImage
        /// "audio" or "text".
        public var source: String
        public var duration: Float
        public var keys: [Key]
    }

    public static let id: CommandID = "face.visemes"
    public static let title = "Preview Visemes"
    public static let doc = "Draws the lip-sync track of a dialogue line as one PNG: a row per viseme (sil, PP, FF, TH, DD, kk, CH, SS, nn, RR, aa, E, I, O, U) over time, shaded by weight, with the text's letters along the top. From a sound file asset (`audio`: loudness and band energies, 30 windows a second) or from `text` (letters and digraphs at about 13 a second, or spread over `duration`). Deterministic; returns the keys too."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { true }

    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let track: VisemeTrack, source: String
        if let audio = arguments.audio, !audio.isEmpty {
            guard let assets = session.assets else { throw CommandError.failed(noProjectReason) }
            guard let voice = FaceSystem.loadVoice(audio, assets: assets) else {
                throw CommandError.failed("\(title): '\(audio)' isn't a readable sound file asset")
            }
            track = voice.track
            source = "audio"
        } else if let text = arguments.text, !text.isEmpty {
            track = LipSync.track(text: text, duration: arguments.duration.map { max($0, 0.05) })
            source = "text"
        } else {
            throw CommandError.failed("\(title): give `text` or `audio`")
        }
        let width = min(max(arguments.width ?? 900, 200), 2400)
        let image: Image
        do { image = try render(track, text: source == "text" ? arguments.text : nil, width: width) } catch {
            throw CommandError.failed("\(title): \(error)")
        }
        return Result(image: CommandImage(png: image), source: source, duration: track.duration,
                      keys: track.keys.map { Key(time: ($0.time * 1000).rounded() / 1000, viseme: $0.viseme.rawValue) })
    }

    static let labelWidth = 44, rowHeight = 18, headerHeight = 26, footerHeight = 20

    /// The picture (pure apart from the font it loads; for tests).
    static func render(_ track: VisemeTrack, text: String?, width: Int) throws -> Image {
        let visemes = Viseme.allCases
        let height = headerHeight + rowHeight * visemes.count + footerHeight
        var image = Image(width: width, height: height, pixels: [UInt8](repeating: 0, count: width * height * 4))
        TextImage.fill(&image, x: 0, y: 0, width: width, height: height, color: Vec4(0.11, 0.12, 0.14, 1))
        let atlas = GlyphAtlas(pageSize: 1024)
        let font = try Font.bundledUI()
        let plot = width - labelWidth - 8
        let duration = max(track.duration, 0.05)
        func x(_ t: Float) -> Int { labelWidth + Int(Float(plot) * t / duration) }
        for (row, viseme) in visemes.enumerated() {
            let y = headerHeight + row * rowHeight
            if row % 2 == 0 { TextImage.fill(&image, x: labelWidth, y: y, width: plot, height: rowHeight, color: Vec4(0.14, 0.15, 0.18, 1)) }
            TextImage.draw(viseme.rawValue, into: &image, x: 8, y: Float(y + 2), size: 12, color: Vec4(0.7, 0.75, 0.8, 1), font: font, atlas: atlas)
        }
        // Each column shaded by the weight there.
        for column in 0..<plot {
            let weights = track.sample(at: (Float(column) + 0.5) / Float(plot) * duration)
            for (row, viseme) in visemes.enumerated() {
                guard let w = weights[viseme], w > 0.02 else { continue }
                let color = viseme == .sil ? Vec4(0.45, 0.48, 0.55, 1) : Vec4(0.25 + 0.2 * w, 0.55 + 0.25 * w, 0.95, 1)
                let h = max(Int(Float(rowHeight - 4) * w), 1)
                TextImage.fill(&image, x: labelWidth + column, y: headerHeight + row * rowHeight + (rowHeight - 2 - h), width: 1, height: h, color: color)
            }
        }
        // The keys along the top, and seconds along the bottom.
        if let text, !text.isEmpty {
            TextImage.draw(String(text.prefix(140)), into: &image, x: Float(labelWidth), y: 5, size: 13, color: Vec4(0.9, 0.9, 0.92, 1),
                           font: font, atlas: atlas, maxWidth: Float(plot))
        } else {
            for key in track.keys where key.viseme != .sil {
                TextImage.fill(&image, x: x(key.time), y: headerHeight - 6, width: 1, height: 5, color: Vec4(0.9, 0.8, 0.4, 1))
            }
        }
        let step: Float = duration > 6 ? 1 : duration > 2 ? 0.5 : 0.25
        var t: Float = 0
        while t <= duration + 1e-4 {
            let px = min(x(t), width - 2)
            TextImage.fill(&image, x: px, y: headerHeight, width: 1, height: rowHeight * visemes.count, color: Vec4(0.25, 0.27, 0.31, 1))
            TextImage.draw(String(format: "%gs", t), into: &image, x: Float(px + 2), y: Float(height - footerHeight + 3), size: 11,
                           color: Vec4(0.6, 0.63, 0.68, 1), font: font, atlas: atlas)
            t += step
        }
        return image
    }
}
