import Engine
import Foundation
import Testing
@testable import EditorCore

// Running a Web export from the editor (engine docs/Web.md "Running from the editor"): the Export
// dialog's Web rows become `game.build`'s arguments and Project.json's build.web, `game.build`'s
// web run options, and the editor's one web server (game.stopWebServer). Nothing here builds for
// WebAssembly or opens a browser: the servers below open on the network target, which opens nothing.

@MainActor private func webRunSession() throws -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("WebRunEditorTests-\(UUID().uuidString)/Game")
    try session.commands.run(ProjectNewCommand.self, .init(path: folder.path))
    return session
}

private func fakeWebExport() throws -> URL {
    let site = FileManager.default.temporaryDirectory.appendingPathComponent("WebRunEditorTests-\(UUID().uuidString)/Game", isDirectory: true)
    try FileManager.default.createDirectory(at: site, withIntermediateDirectories: true)
    try Data("<!doctype html>".utf8).write(to: site.appendingPathComponent("index.html"))
    return site
}

@MainActor @Suite(.serialized) struct WebRunEditorTests {
    @Test func webRowsDriveTheArgumentsAndBuildWeb() throws {
        let session = try webRunSession()
        let dialog = ExportDialog(session: session)
        let textures = try #require(dialog.descendant(named: "exportWebTextures") as? Dropdown)
        let run = try #require(dialog.descendant(named: "exportWebRun") as? Checkbox)
        let open = try #require(dialog.descendant(named: "exportWebOpen") as? Dropdown)
        let renderer = try #require(dialog.descendant(named: "exportRenderer") as? Dropdown)
        // Hidden until Web is picked.
        #expect(textures.isHiddenInDialog && run.isHiddenInDialog && open.isHiddenInDialog)
        dialog.setPlatform(.web)
        #expect(!textures.isHiddenInDialog && !run.isHiddenInDialog && !open.isHiddenInDialog)
        #expect(open.options.first == WebOpenTarget.browser.title && open.options[1] == ExportDialog.webAndroidAutomatic)
        #expect(open.options.last == WebOpenTarget.network.title && !open.isEnabled)
        // The toolchain-missing note stays the reason Export is off.
        #expect(dialog.unavailableReason == GameExporter.unbuildableReason(platform: .web, architecture: .current, useDocker: false))
        #expect(dialog.choice.arguments.run == nil)

        run.onChange?(true)  // as when ticked
        #expect(dialog.choice.arguments.run == true && dialog.choice.arguments.platform == .web && open.isEnabled)
        textures.onChange?(ExportDialog.webTextureChoices.firstIndex { $0.families == [.astc] }!)
        renderer.onChange?(WebRenderer.allCases.firstIndex(of: .webgl2)!)
        open.onChange?(open.options.count - 1)
        #expect(dialog.webSettings.open == .network && dialog.webSettings.textureFamilies == [.astc])
        dialog.saveWebSettings()
        var build = try #require(session.project?.settings.build)
        #expect(build.web == WebBuildSettings(renderer: .webgl2, textureFamilies: [.astc], open: .network))
        #expect(build.android == nil && build.mobile == nil)

        // Android, automatic: the device is the only connected one.
        open.onChange?(1)
        dialog.saveWebSettings()
        build = try #require(session.project?.settings.build)
        #expect(build.web?.open == .android && build.web?.device == nil)

        // Reopened, it shows them (the renderer from build.web when nothing was exported this session).
        let again = ExportDialog(session: session)
        again.setPlatform(.web)
        #expect(again.choice.webRenderer == .webgl2 && again.webSettings.textureFamilies == [.astc])
        #expect((again.descendant(named: "exportWebOpen") as? Dropdown)?.selectedIndex == 1)

        // Back to this computer's browser and both packs: build.web keeps only the renderer.
        open.onChange?(0)
        textures.onChange?(0)
        dialog.saveWebSettings()
        #expect(session.project?.settings.build?.web == WebBuildSettings(renderer: .webgl2))

        dialog.setPlatform(.current)
        #expect(textures.isHiddenInDialog && dialog.choice.arguments.run == nil)
    }

    @Test func gameBuildWebRunOptions() throws {
        let settings = WebBuildSettings(open: .android, device: "ZD222WGPHX", port: 9000)
        var arguments = GameBuildCommand.Arguments(platform: .web, run: true)
        #expect(EditorGameExport.webRunOptions(settings, arguments) == WebRunOptions(open: .android, device: "ZD222WGPHX", port: 9000))
        arguments.open = .network
        arguments.port = 0
        arguments.device = "other"
        #expect(EditorGameExport.webRunOptions(settings, arguments) == WebRunOptions(open: .network, device: "other", port: 0))
        #expect(EditorGameExport.webRunOptions(nil, GameBuildCommand.Arguments()) == WebRunOptions())

        // `open`, `port` and `lan` are for web builds.
        let session = try webRunSession()
        #expect(throws: (any Error).self) {
            _ = try session.commands.start(GameBuildCommand.self, .init(scenes: ["Scenes/Main.scene"], platform: .current, open: .browser))
        }
        #expect(GameBuildCommand.doc.contains("game.stopWebServer"))
        #expect(session.commands.unavailableReason(GamePlayInBrowserCommand.id)
                == GameExporter.unbuildableReason(platform: .web, architecture: .current, useDocker: false))
    }

    @Test func oneWebServerAtATime() throws {
        let session = try webRunSession()
        #expect(try session.commands.run(GameStopWebServerCommand.self, .init()) == .init(stopped: false, url: nil))
        #expect(session.gameExport.webRun == nil)
        let site = try fakeWebExport()
        var lines: [String] = []
        let first = try session.gameExport.webServer.start(site: site, options: WebRunOptions(open: .network, port: 0), progress: { lines.append($0) })
        #expect(session.gameExport.webRun === first && first.server.listensOnNetwork && first.place == "the local network")
        #expect(lines.contains { $0.hasPrefix("Serving \(site.path) at http://localhost:") })
        // The next run replaces it.
        let second = try session.gameExport.webServer.start(site: site, options: WebRunOptions(open: .network, port: 0), progress: { lines.append($0) })
        #expect(!first.isRunning && second.isRunning && session.gameExport.webRun === second)
        #expect(lines.contains { $0.hasPrefix("Stopping the previous web server") })

        let stopped = try session.commands.run(GameStopWebServerCommand.self, .init())
        #expect(stopped == .init(stopped: true, url: second.server.localURL))
        #expect(!second.isRunning && session.gameExport.webRun == nil)
        #expect(session.log.entries.contains { $0.message.contains("stopped serving") })
    }
}

private extension Widget {
    /// Whether this widget or a container of it is hidden.
    var isHiddenInDialog: Bool { !isEffectivelyVisible }
}
