import Foundation
import Testing
@testable import EditorCore
import Engine

// The game templates of the New Project flow (Roadmap 9B): `project.new {template: action}` and
// `{template: platformer}` copy the samples repository's Projects/ActionTemplate and
// Projects/PlatformerTemplate, with their game code moved into the new project's own package.
// These tests use the real samples checkout beside the editor's (they are skipped without one);
// the samples repository's TemplateTests play the templates' playtests.

private func temporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("Template9BTests-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Whether the samples repository with the templates is beside or above the editor's package.
private let templatesFound = ProjectTemplate.allCases.filter { [.action, .platformer].contains($0) }
    .allSatisfy { ProjectTemplate.projectURL(named: $0.samplesProject ?? "", environment: [:]) != nil }

@MainActor
@Suite(.serialized) struct Template9BTests {
    private func app() -> EditorApp {
        var options = EditorOptions(deterministic: true)
        options.recovery = false
        options.launcher = .always
        let app = EditorApp(options: options)
        app.session.log.echoesToStandardOutput = false
        // Don't build and load the template's game module into the test process.
        app.session.gameModule.commandLineSettings = GameModuleSettings()
        app.setupWithoutWindow(size: Vec2(1280, 720))
        app.session.log.echoesToStandardOutput = false
        return app
    }

    @Test func templates9BAreListedWithTheirSamplesProjects() {
        #expect(ProjectTemplate.allCases.contains(.action) && ProjectTemplate.allCases.contains(.platformer))
        #expect(ProjectTemplate.action.samplesProject == "ActionTemplate")
        #expect(ProjectTemplate.platformer.samplesProject == "PlatformerTemplate")
        #expect(ProjectTemplate.starter.samplesProject == nil)
        // Without the samples repository they say why, and name the variable that points at it.
        let missing = temporaryDirectory().path
        #expect(ProjectTemplate.projectURL(named: "ActionTemplate", environment: ["EDITOR_SAMPLES": missing]) == nil)
        for template in ProjectTemplate.allCases {
            #expect(!template.title.isEmpty && !template.summary.isEmpty)
            #expect(VectorIcon.named(template.iconName) != nil, "\(template.iconName)")
        }
        // The launcher has a button for each.
        let app = app()
        #expect(app.launcher.templateButtons.map(\.0) == ProjectTemplate.allCases)
    }

    @Test(.enabled(if: templatesFound), arguments: [ProjectTemplate.action, .platformer])
    func newProjectFromTemplate9BCopiesItsGameCodeAndOpensItsScene(_ template: ProjectTemplate) throws {
        let folder = temporaryDirectory()
        let app = app()
        let session = app.session
        let source = try #require(template.samplesProjectURL())
        let name = template == .action ? "Arena Brawl" : "Jumper"
        try session.commands.run(ProjectNewCommand.self, .init(name: name, location: folder.path, template: template))
        let project = try #require(session.project)
        #expect(project.name == name && !app.isLauncherShown)

        // The template's code is the new project's own package, under its own target.
        let game = try #require(project.settings.game)
        let target = try #require(game.target)
        #expect(game.package == "." && target != template.samplesProject)
        let sources = project.root.appendingPathComponent("Sources/\(target)", isDirectory: true)
        let originals = try FileManager.default.contentsOfDirectory(atPath: source.appendingPathComponent("Sources/\(template.samplesProject!)").path)
            .filter { $0.hasSuffix(".swift") }
        #expect(!originals.isEmpty)
        for file in originals {
            #expect(FileManager.default.fileExists(atPath: sources.appendingPathComponent(file).path), "\(file)")
        }
        let registry = try String(contentsOf: sources.appendingPathComponent("ScriptRegistry.generated.swift"), encoding: .utf8)
        #expect(registry.contains("game.name = \"\(target)\""), "the registry is regenerated for the new target")
        let manifest = try String(contentsOf: project.root.appendingPathComponent("Package.swift"), encoding: .utf8)
        #expect(manifest.contains("\"\(target)\"") && !manifest.contains(template.samplesProject!))

        // Its assets, scenes and playtests come along; the template's Library and builds don't.
        let playtests = try FileManager.default.contentsOfDirectory(atPath: project.root.appendingPathComponent("Playtests").path)
        #expect(playtests.contains { $0.hasSuffix(".playtest.json") })
        for skipped in [".build", ".swiftpm", "Build"] {
            #expect(!FileManager.default.fileExists(atPath: project.root.appendingPathComponent(skipped).path), "\(skipped)")
        }
        let first = try #require(project.settings.build?.scenes?.first)
        #expect(session.document.url?.standardizedFileURL.path == project.url(forAssetPath: first).standardizedFileURL.path)
        #expect(session.world.entityCount > 5)

        // Every file imports without errors.
        let assets = try #require(session.assets)
        let report = assets.refresh()
        _ = assets.waitForAll()
        #expect(report.errors.isEmpty, "\(report.errors)")
        #expect(session.recentProjects.entries.first?.hasGame == true)
        try? FileManager.default.removeItem(at: folder)
    }
}
