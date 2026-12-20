import Foundation
import Testing
@testable import EditorCore
@testable import Engine
@testable import EngineAssets
@testable import EngineCore

// The profiler.* and memory.* tools as an agent uses them: captures from the host's recorder
// (fed by hand here, as the engine feeds it every frame), "which pass got slower" in one
// profiler.compare call, saved captures, memory budgets in Project.json, memory.check and
// `Editor --memory-check`'s exit code on an over-budget project, and the two panels.

/// A host with a GPU profiler the test feeds.
@MainActor private final class ProfilerToolsTestsHost: EditorHost {
    let recorder = GPUProfileRecorder()
    func resetLayout() {}
    func frameSelection() {}
    var gpuProfiler: GPUProfileRecorder? { recorder }

    func feed(_ count: Int, _ passes: [(String, Double)], draws: Int = 20) {
        let start = recorder.frames.last.map { $0.index + 1 } ?? 0
        for i in 0..<count {
            recorder.record(GPUProfileFrame(index: start + i, passes: passes.map { GPUProfilePass(name: $0.0, ms: $0.1) },
                                            draws: draws, triangles: 5000, gpuMemoryBytes: 8 << 20))
        }
    }
}

/// Every label's text under `root`.
@MainActor private func labels(in root: Widget) -> [String] {
    ((root as? Label).map { [$0.text] } ?? []) + root.children.flatMap { labels(in: $0) }
}

@MainActor
@Suite struct ProfilerToolsTests {
    private func makeSession(project: Bool = false) throws -> (EditorSession, URL?) {
        let log = EditorLog()
        log.echoesToStandardOutput = false
        let session = EditorSession(document: EditorDocument(), log: log)
        guard project else {
            session.newDocument()
            return (session, nil)
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ProfilerToolsTests-\(UUID().uuidString)")
        try Project.create(at: root, name: "ProfilerToolsTests")
        #expect(session.openProject(path: root.path))
        return (session, root)
    }

    @Test func scheduler7ASystemsToolShowsLevelsAndAccess() throws {
        let (session, _) = try makeSession()
        session.world.addBuiltinAnimationSystems()
        let result = try session.commands.run(ProfilerSystemsCommand.self)
        let update = try #require(result.stages.first { $0.stage == "update" })
        let spin = try #require(update.levels.joined().first { $0.name == "builtin.spin" })
        #expect(spin.writes == ["Transform"] && spin.reads == ["Spin"])
        #expect(update.levels.joined().first { $0.name == "builtin.fieldAnimator" }?.writes == nil)
        // Light flicker and the clock don't conflict: one level.
        #expect(update.levels.contains { level in Set(level.map(\.name)) == ["builtin.lightFlicker", "timeOfDay"] })
        #expect(result.declared >= 3 && result.systems > result.declared && result.parallel)
    }

    @Test func headlessTheProfilerIsUnavailable() throws {
        let (session, _) = try makeSession()
        #expect(!session.commands.isAvailable(ProfilerCaptureCommand.id))
        #expect(throws: (any Error).self) { try session.commands.run(ProfilerTopCommand.self, .init()) }
        #expect(try session.commands.run(ProfilerListCommand.self).captures.isEmpty)
    }

    @Test func captureThenCompareFindsTheSlowerPassInOneCall() throws {
        let (session, root) = try makeSession(project: true)
        defer { root.map { try? FileManager.default.removeItem(at: $0) } }
        let host = ProfilerToolsTestsHost()
        host.recorder.backend = "metal"
        host.recorder.device = "ProfilerToolsTests GPU"
        session.host = host

        let capture = try session.commands.start(ProfilerCaptureCommand.self, .init(frames: 30, name: "ProfilerToolsTests before"))
        #expect(!capture.isFinished)
        host.feed(30, [("shadow", 1.0), ("scene", 3.0), ("ui", 0.4)])
        guard case .success(let before)? = capture.outcome else { Issue.record("capture didn't finish"); return }
        #expect(before.capture.passes.map(\.pass) == ["scene", "shadow", "ui"] && before.capture.frames == 30)
        #expect(before.path == "Library/Profiles/ProfilerToolsTests before.json")
        #expect(FileManager.default.fileExists(atPath: root!.appendingPathComponent(before.path!).path))

        // profiler.top answers at once from the recent frames.
        let top = try session.commands.run(ProfilerTopCommand.self, .init(count: 1, frames: 10))
        #expect(top.name == "recent" && top.passes.map(\.pass) == ["scene"] && top.passes[0].ms == 3)

        // The change: shadows got slower. One call captures the new frames and compares, through JSON as MCP calls it.
        let compare = try session.commands.start("profiler.compare",
                                                 json: Data(#"{"before": "ProfilerToolsTests before", "frames": 20, "name": "ProfilerToolsTests after"}"#.utf8))
        host.feed(20, [("shadow", 2.25), ("scene", 3.01), ("ui", 0.4)], draws: 24)
        guard case .success(let data)? = compare.outcome else { Issue.record("compare didn't finish"); return }
        let comparison = try JSONDecoder().decode(GPUProfileComparison.self, from: data)
        #expect(comparison.slower.map(\.pass) == ["shadow"] && comparison.slower[0].delta == 1.25)
        #expect(comparison.summary.hasPrefix("slower: shadow 1.000 -> 2.250 ms"))
        #expect(comparison.faster.isEmpty && comparison.unchanged == 2 && comparison.draws == [20, 24])
        #expect(comparison.warnings.isEmpty)

        // Both are saved, so a later session (a new editor) compares them by name.
        let list = try session.commands.run(ProfilerListCommand.self)
        #expect(list.captures == ["ProfilerToolsTests before", "ProfilerToolsTests after"] && list.backend == "metal")
        session.host = nil
        let again = try session.commands.run(ProfilerCompareCommand.self, .init(before: "ProfilerToolsTests before", after: "ProfilerToolsTests after"))
        #expect(again.slower.map(\.pass) == ["shadow"])
        #expect(throws: (any Error).self) { try session.commands.run(ProfilerCompareCommand.self, .init(before: "ProfilerToolsTests missing", after: "x")) }
    }

    @Test func budgetsAreSetAndCheckedAgainstTheProject() throws {
        let (session, root) = try makeSession(project: true)
        defer { root.map { try? FileManager.default.removeItem(at: $0) } }
        let assets = try #require(session.assets)
        let size = 256
        try Image(width: size, height: size, pixels: (0..<size * size * 4).map { UInt8($0 % 251) }).pngData()
            .write(to: assets.project.assetsURL.appendingPathComponent("ProfilerToolsTests wall.png"))
        assets.refresh()

        // Within budget without one.
        var check = try session.commands.run(MemoryCheckCommand.self, .init())
        #expect(check.ok && check.platforms.first?.entries.contains { $0.id == "asset.texture" } == true)

        let budgets = try session.commands.run(MemorySetBudgetCommand.self,
                                               .init(platform: "web", set: ["asset.texture": 0.05, "maxAsset.texture": 0.01, "gpu": 512]))
        #expect(budgets.budgets["web"]?["asset.texture"] == 0.05)
        #expect(try Project.open(at: root!).settings.memory?.budgets["web"]?["gpu"] == 512)
        #expect(throws: (any Error).self) { try session.commands.run(MemorySetBudgetCommand.self, .init(platform: "xbox", set: ["gpu": 1])) }
        #expect(throws: (any Error).self) { try session.commands.run(MemorySetBudgetCommand.self, .init(platform: "web", set: ["textures": 1])) }

        check = try session.commands.run(MemoryCheckCommand.self, .init())
        #expect(!check.ok && check.platforms.map(\.platform) == ["web"])
        let over = check.platforms[0].overBudget
        #expect(over.contains { $0.key == "asset.texture" } && over.contains { $0.key == "maxAsset.texture" && $0.asset == "ProfilerToolsTests wall.png" })
        #expect(!over.contains { $0.key == "gpu" })

        // memory.get: the live report checked against a platform.
        let live = try session.commands.run(MemoryGetCommand.self, .init(platform: "web"))
        #expect(live.measured && live.entries.contains { $0.id == "gpu.texture" } && live.budget["gpu"] == 512)
        #expect(throws: (any Error).self) { try session.commands.run(MemoryGetCommand.self, .init(platform: "ps5")) }

        // The command line CI runs: exit code 3 and a line per budget gone over.
        var lines: [String] = []
        let status = MemoryCheckCLI.run(["--memory-check", root!.path], output: { lines.append($0) })
        #expect(status == MemoryCheckCLI.overBudgetStatus)
        #expect(lines.contains { $0.hasPrefix("over budget: ProfilerToolsTests wall.png") } && lines.last == "Memory budgets: 2 over")
        #expect(MemoryCheckCLI.run(["--memory-check", root!.path, "--platform", "macos"], output: { _ in }) == 0)

        // Removing the limits makes it pass.
        _ = try session.commands.run(MemorySetBudgetCommand.self, .init(platform: "web", clear: true))
        #expect(try Project.open(at: root!).settings.memory == nil)
        #expect(MemoryCheckCLI.run(["--memory-check", root!.path], output: { _ in }) == 0)
    }

    @Test func panelsShowTheRecorderAndTheBudget() throws {
        let (session, root) = try makeSession(project: true)
        defer { root.map { try? FileManager.default.removeItem(at: $0) } }
        let host = ProfilerToolsTestsHost()
        session.host = host
        host.feed(5, [("ProfilerToolsTests pass", 2.0)])
        let panel = ProfilerPanel(session: session)
        panel.refresh(time: 1)
        #expect(panel.timeline.frames.count == 5)
        let texts = labels(in: panel.view)
        #expect(texts.contains("ProfilerToolsTests pass") && texts.contains { $0.hasPrefix("GPU 2.00 ms median") })

        _ = try session.commands.run(MemorySetBudgetCommand.self, .init(platform: CookPlatform.current.rawValue, set: ["gpu": 4096]))
        let memory = MemoryPanel(session: session)
        memory.refresh(time: 1)
        let lines = labels(in: memory.view)
        #expect(lines.contains("gpu.texture") && lines.contains { $0.contains("within budget") })
        // Children are indented under their parent and follow it; empty cells say "—".
        let rows = memory.shownRows
        let gpuIndex = try #require(rows.firstIndex { $0.name == "gpu" })
        let texture = try #require(rows.firstIndex { $0.name == "gpu.texture" })
        #expect(rows[gpuIndex].depth == 0 && rows[texture].depth == 1 && texture > gpuIndex)
        #expect(rows[gpuIndex].cpu == "—")
        if let process = rows.firstIndex(where: { $0.name == "cpu.process" }), let cpu = rows.firstIndex(where: { $0.name == "cpu" }) {
            #expect(process > cpu && !rows[cpu..<process].contains { $0.name.hasPrefix("gpu.") })
        }
        #expect(MemoryPanel.platformTitles.contains("macOS") && MemoryPanel.title("macos") == "macOS")
    }

    @Test func memoryRowFormatting() {
        #expect(MemoryRow.megabytes(0) == "—" && MemoryRow.megabytes(12.34) == "12.3 MB")
        let ids: Set = ["gpu", "gpu.buffer", "asset.mesh"]
        #expect(MemoryRow.depth(of: "gpu", among: ids) == 0)
        #expect(MemoryRow.depth(of: "gpu.buffer", among: ids) == 1)
        #expect(MemoryRow.depth(of: "asset.mesh", among: ids) == 0)  // no "asset" row
    }
}
