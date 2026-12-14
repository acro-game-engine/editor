@testable import EngineMCP
import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersMesh
@testable import Engine

// meshBuild.docs (the reference by topic, MeshBuildDocs.swift), the slim core in meshBuild.new's
// description that names the topics, and meshBuild.examples' technique tags. An agent reading only
// meshBuild.new's description and one topic must find every key it needs.

@MainActor private func makeSession() -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    return session
}

@MainActor @discardableResult
private func call(_ session: EditorSession, _ command: CommandID, _ arguments: [String: Any] = [:]) throws -> [String: Any] {
    let data = try session.commands.run(command, json: JSONSerialization.data(withJSONObject: arguments))
    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
}

@MainActor
@Suite struct MeshBuildDocsToolsTests {
    /// The descriptions stay small (the full reference is in meshBuild.docs); prints each meshBuild tool's
    /// description and whole definition size (chars, ~tokens at 4 chars each).
    @Test func toolDescriptionsStaySmall() throws {
        let mcp = EditorMCP(session: makeSession())
        var sizes: [String: Int] = [:]
        for tool in mcp.tools where tool.name.hasPrefix("meshBuild.") {
            let json = tool.json(protocolVersion: "2025-06-18").text
            sizes[tool.name] = tool.description.count
            print("MeshBuildToolSize \(tool.name) description \(tool.description.count) chars ~\(tool.description.count / 4) tokens; tool \(json.count) chars ~\(json.count / 4) tokens")
        }
        #expect((sizes["meshBuild.new"] ?? .max) < 3500, "meshBuild.new carries only the core: \(sizes["meshBuild.new"] ?? 0)")
        for name in ["meshBuild.set", "meshBuild.edit", "meshBuild.cage", "meshBuild.examples", "meshBuild.docs"] {
            #expect((sizes[name] ?? .max) < 2000, "\(name): \(sizes[name] ?? 0)")
        }
    }

    @Test func docsToolListsAndReturnsTopics() throws {
        let session = makeSession()
        let listed = try #require(try call(session, "meshBuild.docs")["topics"] as? [[String: Any]])
        #expect(listed.map { $0["name"] as? String } == MeshBuildDocs.topics.map(\.name))
        #expect(listed.allSatisfy { $0["text"] == nil && !($0["about"] as? String ?? "").isEmpty }, "the listing is cheap")

        let one = try #require(try call(session, "meshBuild.docs", ["topic": "Sculpt"])["topics"] as? [[String: Any]])
        #expect(one.count == 1 && one[0]["name"] as? String == "sculpt")
        #expect((one[0]["text"] as? String)?.contains(MeshBuildPart.sculptDoc) == true)
        let two = try #require(try call(session, "meshBuild.docs", ["topic": ["looks", "cage"]])["topics"] as? [[String: Any]])
        #expect(two.map { $0["name"] as? String } == ["looks", "cage"])
        let commas = try #require(try call(session, "meshBuild.docs", ["topic": "looks, cage"])["topics"] as? [[String: Any]])
        #expect(commas.map { $0["name"] as? String } == ["looks", "cage"])
        let all = try #require(try call(session, "meshBuild.docs", ["topic": "all"])["topics"] as? [[String: Any]])
        #expect(all.count == MeshBuildDocs.topics.count && all.allSatisfy { $0["text"] != nil })
        #expect(throws: (any Error).self) { try call(session, "meshBuild.docs", ["topic": "spaceships"]) }
    }

    /// Every topic is named where an agent looks first, and has text.
    @Test func everyTopicIsReachable() throws {
        let new = MeshBuildNewCommand.doc
        for topic in MeshBuildDocs.topics {
            #expect(!topic.text.isEmpty && !topic.about.isEmpty, "\(topic.name)")
            #expect(new.contains("\(topic.name) ("), "meshBuild.new names \(topic.name)")
            #expect(MeshBuildDocsCommand.doc.contains(topic.name), "meshBuild.docs names \(topic.name)")
            #expect(MeshBuildSetCommand.doc.contains(topic.name) && MeshBuildEditCommand.doc.contains(topic.name))
            #expect(MeshBuildDocs.topic(topic.name.uppercased())?.name == topic.name)
        }
        #expect(Set(MeshBuildDocs.topics.map(\.name)).count == MeshBuildDocs.topics.count)
        // The core: conventions, every shape, the loop and the docs tool.
        for text in ["+Y is up", "front faces -Z", "base center", "about X, then Y, then Z", "run along Y", "meshBuild.preview",
                     "meshBuild.query", "meshBuild.compare", "meshBuild.examples", "meshBuild.docs", "warnings"] {
            #expect(new.contains(text), "meshBuild.new says \(text)")
        }
        for shape in MeshBuildShape.allCases { #expect(new.contains(shape.rawValue), "\(shape)") }
        // Example techniques are topics.
        for technique in MeshBuildExample.techniqueNames { #expect(MeshBuildDocs.topic(technique) != nil, "\(technique)") }
    }

    /// Every key of a part (and of the file) is explained in at least one topic.
    @Test func everyPartKeyIsInATopic() throws {
        let mcp = EditorMCP(session: makeSession())
        let partKeys = try #require(mcp.schema(for: MeshBuildPart.self)["properties"]?.objectValue?.keys)
        let fileKeys = try #require(mcp.schema(for: MeshBuild.self)["properties"]?.objectValue?.keys)
        #expect(partKeys.count > 60 && fileKeys.contains("parts"))
        let texts = MeshBuildDocs.topics.map(\.text)
        func mentioned(_ key: String) -> Bool {
            let pattern = try! NSRegularExpression(pattern: "(?<![A-Za-z])\(NSRegularExpression.escapedPattern(for: key))(?![A-Za-z])")
            return texts.contains { pattern.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
        }
        for key in partKeys.sorted() { #expect(mentioned(key), "part key \(key) is in no meshBuild.docs topic") }
        for key in fileKeys.sorted() { #expect(mentioned(key), "file key \(key) is in no meshBuild.docs topic") }
    }

    @Test func examplesFilterByTechnique() throws {
        let session = makeSession()
        let listed = try #require(try call(session, "meshBuild.examples")["examples"] as? [[String: Any]])
        #expect(listed.count == MeshBuildExamples.all.count)
        for example in MeshBuildExamples.all { #expect(MeshBuildExamples.summaries[example.name] != nil, "\(example.name) has a one-line summary") }
        #expect(listed.allSatisfy { $0["build"] == nil && !($0["techniques"] as? [String] ?? []).isEmpty }, "names, abouts and tags only")
        let listing = try JSONSerialization.data(withJSONObject: listed)
        print("MeshBuildToolSize meshBuild.examples listing \(listing.count) chars ~\(listing.count / 4) tokens")

        for technique in MeshBuildExample.techniqueNames {
            let shown = try #require(try call(session, "meshBuild.examples", ["technique": technique])["examples"] as? [[String: Any]])
            #expect(!shown.isEmpty, "an example shows \(technique)")
            #expect(shown.allSatisfy { ($0["techniques"] as? [String])?.contains(technique) == true && $0["build"] != nil }, "\(technique)")
        }
        let tags = Dictionary(uniqueKeysWithValues: MeshBuildExamples.all.map { ($0.name, Set($0.techniques)) })
        #expect(tags["Sports Car"]?.contains("cage") == true && tags["Armchair"]?.contains("sculpt") == true)
        #expect(tags["Sci-Fi Crate"]?.contains("hardSurface") == true && tags["Small Pine"]?.contains("plants") == true)
        #expect(tags["Mug on a Riveted Tray"]?.contains("relations") == true && tags["Turret"]?.contains("animation") == true)
        #expect(tags["Stone Arch"]?.contains("hardSurface") == false, "a sculpt's subtracts aren't cuts")
        let named = try #require(try call(session, "meshBuild.examples", ["name": "turret", "technique": "animation"])["examples"] as? [[String: Any]])
        #expect(named.count == 1 && named[0]["build"] != nil)
        #expect(throws: (any Error).self) { try call(session, "meshBuild.examples", ["technique": "spaceships"]) }
        #expect(throws: (any Error).self) { try call(session, "meshBuild.examples", ["name": "Turret", "technique": "cage"]) }
    }
}
