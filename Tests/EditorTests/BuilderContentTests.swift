import EngineMCP
import Foundation
import Testing
@testable import EditorBuilders2D
@testable import EditorBuildersAnimation
@testable import EditorBuildersLogic
@testable import EditorBuildersMesh
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore
@testable import EngineScene
@testable import EngineUI

// What the builders show with a file open: field editors, default contents, the scene action,
// previews with nothing to show and graphs framed on open (the 2026-12 UI audit's
// 06-game-builder-* shots, Scripts/ui-audit/ui-audit.py).

/// The descriptor at `path` ("atmosphere.mieColor", "foam.color") in `fields`.
private func field(_ path: String, in fields: [FieldDescriptor]) -> FieldDescriptor? {
    for candidate in fields {
        if candidate.path == path { return candidate }
        if let found = field(path, in: candidate.children) { return found }
    }
    return nil
}

@MainActor private func makeApp() -> EditorApp {
    let app = EditorApp(options: EditorOptions(deterministic: true))
    app.setupWithoutWindow(size: Vec2(1600, 1000), scale: 1)
    return app
}

@MainActor private func connect(_ app: EditorApp) -> (EditorMCP, MCPMemoryConnection) {
    let mcp = EditorMCP(session: app.session)
    mcp.server.log = { _ in }
    let connection = MCPMemoryConnection(inbox: mcp.server.inbox)
    connection.send(["jsonrpc": "2.0", "id": "init", "method": "initialize",
                     "params": ["protocolVersion": "2025-06-18", "capabilities": [:], "clientInfo": ["name": "builder-content-test"]]])
    mcp.pump()
    _ = connection.output.take()
    return (mcp, connection)
}

/// Runs an MCP tool on `app` and lays the UI out again.
@MainActor private func call(_ app: EditorApp, _ mcp: EditorMCP, _ connection: MCPMemoryConnection, _ name: String, _ arguments: JSON,
                             sourceLocation: SourceLocation = #_sourceLocation) {
    let id = JSON.string(UUID().uuidString)
    connection.send(["jsonrpc": "2.0", "id": id, "method": "tools/call", "params": ["name": .string(name), "arguments": arguments]])
    mcp.pump()
    let reply = connection.output.take().first { $0["id"] == id } ?? nil
    let result = reply["result"] ?? nil
    #expect(result["isError"] == false, "\(name): \(result["content"]?.arrayValue?.first?["text"] ?? reply)", sourceLocation: sourceLocation)
    app.syncPanels()
}

@MainActor @Suite struct BuilderContentTests {
    /// Colors in the sky, water and weather forms are color swatches, not X/Y/Z numbers.
    @Test func profileColorsAreColorFields() throws {
        let sky = SkyFormComponent(profile: SkyProfile()).fields()
        for path in ["atmosphere.mieColor", "atmosphere.sunColor", "atmosphere.moonColor", "atmosphere.nightSkyColor",
                     "atmosphere.groundAlbedo", "clouds.color"] {
            let f = try #require(field(path, in: sky), "sky has no \(path)")
            #expect(f.hints.color, "sky \(path) isn't a color")
        }
        #expect(field("atmosphere.rayleighScattering", in: sky)?.hints.color == false)
        let water = WaterFormComponent(profile: WaterProfile()).fields()
        for path in ["color", "shallowColor", "foam.color"] {
            #expect(field(path, in: water)?.hints.color == true, "water \(path) isn't a color")
        }
        #expect(field("absorption", in: water)?.hints.color == false)
        let type = WeatherTypeFormComponent(type: WeatherProfile().types[0]).fields()
        for path in ["fogColor", "dustColor"] {
            #expect(field(path, in: type)?.hints.color == true, "weather type \(path) isn't a color")
        }
        #expect(field("duration", in: type)?.hints.componentLabels == ["Min", "Max"])
    }

    /// Random ranges read Min / Max (and a strand's thickness Root / Tip) instead of X / Y.
    @Test func rangesLabelTheirEnds() throws {
        let hints = VFXEmitter.fieldHints
        for key in ["lifetime", "speed", "size"] { #expect(hints[key]?.componentLabels == ["Min", "Max"], "\(key)") }
        #expect(GroomBuild.fieldHints["thickness"]?.componentLabels == ["Root", "Tip"])
        let vector = VectorField(count: 2)
        vector.componentLabels = ["Min", "Max"]
        #expect(vector.fields.map(\.prefix) == ["Min", "Max"])
        #expect(vector.fields.allSatisfy { $0.prefixAxis == nil })
        vector.componentLabels = nil
        #expect(vector.fields.map(\.prefix) == ["X", "Y"])
    }

    /// The weather's preset buttons don't repeat its type names, and the form edits the type on
    /// screen (the profile's grid hides `types`, which it can only show read-only).
    @Test func weatherPresetsDontRepeatTypeNames() {
        let titles = WeatherPreset.allCases.map(\.title)
        #expect(Set(titles).count == titles.count)
        let types = Set(WeatherProfile().types.map { $0.name.lowercased() })
        for title in titles { #expect(!types.contains(title.lowercased()), "preset \(title) reads like a type") }
        #expect(WeatherPreset.paleReaches.title == "Pale Reaches")
        #expect(WeatherPreset.rain.title == "Always rain")
        #expect(WeatherFormComponent.fieldHints["types"]?.hidden == true)
    }

    /// A new animation graph (Idle without a clip) has next steps, not problems.
    @Test func starterAnimationGraphHasNoProblems() {
        let session = EditorSession()
        let (steps, problems) = AnimationGraphView.nextSteps(in: session.animationGraphProblems(.starter()), hasPreview: false)
        #expect(problems.isEmpty, "\(problems)")
        #expect(steps.count == 1 && steps[0].contains("Preview Model"), "\(steps)")
        let real = AnimationGraphView.nextSteps(in: ["state 'Idle' has no clip", "two states are named 'Idle'"], hasPreview: true)
        #expect(real.problems == ["two states are named 'Idle'"])
        #expect(real.steps == ["Select state 'Idle' and pick its clip"])
    }

    /// The VFX preset picker starts at the preset the file is, so it doesn't name another effect.
    @Test func vfxPresetPickerMatchesTheFile() {
        #expect(VFXBuilderView.presetIndex(matching: .starter).map { VFXBuild.presetNames[$0] } == "smoke")
        #expect(VFXBuilderView.presetIndex(matching: VFXBuild.preset("fire")!).map { VFXBuild.presetNames[$0] } == "fire")
        #expect(VFXBuilderView.presetIndex(matching: VFXBuild(emitters: [VFXEmitter()])) == nil)
    }

    /// Every builder's scene action says what it does in the same words and is the primary
    /// (blue) button: Place in Scene (a new entity), Apply to Selection (onto the selected
    /// entity), Use in Scene (a scene-wide setting).
    @Test func sceneActionsShareTheirWording() throws {
        let app = makeApp()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("BuilderContentTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try #require(app.session.run(ProjectNewCommand.self, .init(path: folder.path)) != nil)
        let (mcp, connection) = connect(app)
        let cases: [(tool: String, file: String, button: String, action: BuilderSceneAction)] = [
            ("sky", "S.sky", "skyAssign", .useInScene),
            ("weather", "W.weather", "weatherAssign", .useInScene),
            ("postfx", "P.postfx", "postFXAssign", .useInScene),
            ("water", "L.water", "waterPlace", .place),
            ("vfx", "V.vfx", "vfxPlace", .place),
            ("timeline", "T.timeline", "timelineAddPlayer", .place),
            ("tilemap", "M.tilemap", "tilemapPlace", .place),
            ("groom", "G.groom", "groomPlace", .place),
            ("animGraph", "A.animgraph", "animGraphAssign", .applyToSelection),
            ("vscript", "C.vscript", "vscriptAttach", .applyToSelection),
        ]
        for c in cases {
            let name = String(c.file.split(separator: ".")[0])
            call(app, mcp, connection, "\(c.tool).new", ["name": .string(name)])
            call(app, mcp, connection, "\(c.tool).open", ["path": .string(c.file)])
            for tab in app.builderTabs { tab.update?(ViewportInput(mousePosition: Vec2(-1, -1)), 1.0 / 60) }
            app.syncPanels()
            let roots = app.builderTabs.map(\.view) + [app.inspector.view]
            let found = roots.lazy.compactMap { $0.descendant(named: c.button) as? Button }.first
            let button = try #require(found, "\(c.tool): no \(c.button)")
            #expect(button.title == c.action.title, "\(c.tool): \(button.title)")
            #expect(button.role == .primary, "\(c.tool): \(c.button) isn't the primary button")
        }
        let titles = Set(BuilderSceneAction.allCases.map(\.title))
        #expect(titles == ["Place in Scene", "Apply to Selection", "Use in Scene"])
    }
}
