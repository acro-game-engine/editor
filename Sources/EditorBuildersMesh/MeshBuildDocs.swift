import EditorCore
import Engine
import EngineMCP
import Foundation

// `meshBuild.docs`: the mesh build reference split into topics, so an agent loads only the parts it
// uses. meshBuild.new's description carries the core (EditorMeshBuildCommands.coreDoc) and names
// the topics. The texts are the doc strings that live beside the code they describe (the engine's
// MeshBuildPart.*Doc, EditorMeshBuildCommands.*Doc, the cage tool's opsDoc); this file only groups them.
// MeshBuildDocsToolsTests checks every part key is in some topic.

/// One topic of the mesh build reference.
public struct MeshBuildDocTopic: Sendable {
    /// What `topic` takes, e.g. "sculpt".
    public var name: String
    /// One line: what it covers.
    public var about: String
    /// The full reference text.
    public var text: String
}

@MainActor
public enum MeshBuildDocs {
    /// Every topic, in reading order.
    public static let topics: [MeshBuildDocTopic] = [
        MeshBuildDocTopic(name: "conventions", about: "every basic part key, units, axes, real sizes",
                          text: EditorMeshBuildCommands.partsDoc + " " + EditorMeshBuildCommands.conventionsDoc),
        MeshBuildDocTopic(name: "shapes", about: "primitives, bevel, lathe and extrude with their options",
                          text: EditorMeshBuildCommands.primitivesDoc + " " + MeshBuildPart.shapesDoc),
        MeshBuildDocTopic(name: "curves", about: "sweep, loft, twist, deformers",
                          text: MeshBuildPart.curvesDoc),
        MeshBuildDocTopic(name: "symmetry", about: "mirror, repeat rows and rings",
                          text: EditorMeshBuildCommands.symmetryDoc),
        MeshBuildDocTopic(name: "relations", about: "attach, anchors, repeat along/on, include, pattern and relative edits",
                          text: EditorMeshBuildCommands.relationsDoc + " " + MeshBuildEditCommand.relativeEditsDoc),
        MeshBuildDocTopic(name: "sculpt", about: "smooth blends, subtracts, noise, per-child looks, simplify, bake",
                          text: MeshBuildPart.sculptDoc),
        MeshBuildDocTopic(name: "cage", about: "subdivision cages and the meshBuild.cage ops",
                          text: MeshBuildPart.cageDoc + " meshBuild.cage: " + MeshBuildCageCommand.summaryDoc + " " + MeshBuildCageCommand.opsDoc),
        MeshBuildDocTopic(name: "looks", about: "surface looks, wear, ao, skin, lips, eyes, paint",
                          text: EditorMeshBuildCommands.looksDoc + " " + MeshBuildPart.paintDoc),
        MeshBuildDocTopic(name: "plants", about: "foliage, ribbons, wind, detail levels, impostors",
                          text: MeshBuildPart.foliageDoc),
        MeshBuildDocTopic(name: "hardSurface", about: "exact cuts, text, decals",
                          text: MeshBuildPart.hardSurfaceDoc),
        MeshBuildDocTopic(name: "animation", about: "motions and keyframe tracks",
                          text: EditorMeshBuildCommands.animationDoc),
        MeshBuildDocTopic(name: "checks", about: "results and warnings, the loop, preview, query, compare",
                          text: EditorMeshBuildCommands.resultsDoc + " " + EditorMeshBuildCommands.workflowDoc + " " + EditorMeshBuildCommands.checkToolsDoc),
    ]

    /// "conventions, shapes, …" for the tool descriptions.
    public static let topicNames = topics.map(\.name).joined(separator: ", ")

    /// "conventions (…), shapes (…), …": the names with what each covers, for meshBuild.new's description.
    public static let topicList = topics.map { "\($0.name) (\($0.about))" }.joined(separator: "; ")

    /// The topic named `name` (any case), nil when there is none.
    public static func topic(_ name: String) -> MeshBuildDocTopic? {
        topics.first { $0.name.caseInsensitiveCompare(name.trimmingCharacters(in: .whitespaces)) == .orderedSame }
    }
}

/// One topic name, a comma-separated list or an array of names.
public struct MeshBuildDocTopicList: Codable, Equatable, Sendable, JSONSchemaProviding {
    public var names: [String]

    public init(_ names: [String]) { self.names = names }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        let raw: [String]
        if let one = try? c.decode(String.self) { raw = [one] } else { raw = try c.decode([String].self) }
        names = raw.flatMap { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }.filter { !$0.isEmpty }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        if names.count == 1 { try c.encode(names[0]) } else { try c.encode(names) }
    }

    public static var jsonSchema: JSON {
        ["description": "A topic, a list of them, or \"all\".",
         "anyOf": [["type": "string"], ["type": "array", "items": ["type": "string"]]]]
    }
    public static var jsonSchemaSample: MeshBuildDocTopicList? { MeshBuildDocTopicList(["shapes"]) }
}

public enum MeshBuildDocsCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// The topic(s) to read (default: list the topics).
        public var topic: MeshBuildDocTopicList?
        public init(topic: MeshBuildDocTopicList? = nil) { self.topic = topic }
    }

    public struct Topic: Codable, Equatable, Sendable {
        public var name: String
        public var about: String
        /// The full reference (only for the topics asked for).
        public var text: String?
    }

    public struct Result: Codable, Equatable, Sendable {
        public var topics: [Topic]
    }

    public static let id: CommandID = "meshBuild.docs"
    public static let title = "Mesh Build Docs"
    public static let doc = "The mesh build reference by topic (meshBuild.new's description has the core). With no `topic`, lists the topics with a line each; `topic` (a name, a list, or \"all\") returns their full text. Topics: \(MeshBuildDocs.topicNames)."
    public static let isReadOnly = true
    public static let isIdempotent = true
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        guard let names = arguments.topic?.names, !names.isEmpty else {
            return Result(topics: MeshBuildDocs.topics.map { Topic(name: $0.name, about: $0.about) })
        }
        if names.contains(where: { $0.caseInsensitiveCompare("all") == .orderedSame }) {
            return Result(topics: MeshBuildDocs.topics.map { Topic(name: $0.name, about: $0.about, text: $0.text) })
        }
        var topics: [Topic] = []
        for name in names {
            guard let topic = MeshBuildDocs.topic(name) else {
                throw CommandError.failed("\(title): no topic \"\(name)\" (topics: \(MeshBuildDocs.topicNames))")
            }
            if !topics.contains(where: { $0.name == topic.name }) { topics.append(Topic(name: topic.name, about: topic.about, text: topic.text)) }
        }
        return Result(topics: topics)
    }
}
