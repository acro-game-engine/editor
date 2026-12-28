import Foundation
import Testing
@testable import EditorCore
@testable import Engine

/// Progress and time left of slow jobs (JobProgress.swift).
@MainActor
struct JobProgressTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }
    private func tracker(_ durations: JobDurations = JobDurations()) -> JobTracker {
        JobTracker(title: "Building game code", key: "game", project: "/g", durations: durations, start: start)
    }

    @Test func aFirstBuildGoesByItsCount() {
        let job = tracker()
        #expect(job.progress(at: at(1)).fraction == nil)
        #expect(job.progress(at: at(1)).numbers == "0:01")
        // SwiftPM finds the real total late: "4 of 4" at the start isn't nearly done.
        job.receive(.line("[4 / 4] EngineBackends"), at: at(2))
        #expect(job.progress(at: at(2.5)).fraction == nil)
        job.receive(.line("[10 / 100] EngineCore"), at: at(3))
        job.receive(.line("[40 / 100] EngineAssets"), at: at(18))
        let progress = job.progress(at: at(18))
        #expect(progress.step == "Compiling EngineAssets")
        // 30 of 100 took 15 s: 60 more take 30 s.
        #expect(abs((progress.remaining ?? 0) - 30) < 0.5)
        #expect(progress.numbers == "40% · 0:18 · about 30 s left" && progress.note == nil)
        // At the end of the count the longest steps may still run: no promises.
        job.receive(.line("[99 / 100] Game"), at: at(40))
        #expect(job.progress(at: at(41)).remaining == nil)
        // It never goes back.
        job.receive(.line("[41 / 105] EngineAssets"), at: at(60))
        #expect((job.progress(at: at(60)).fraction ?? 0) >= progress.fraction!)
    }

    /// SwiftPM's count of a build of the engine nears its end long before the build does.
    @Test func anEngineBuildGoesByItsModules() {
        let job = tracker(), modules = GameModuleBuilder.engineModules
        job.receive(.kind("engine"), at: at(0))
        job.receive(.line("[1300/1390] Compiling CAudio device.c"), at: at(90))
        #expect(job.progress(at: at(95)).fraction == nil && job.progress(at: at(95)).remaining == nil)
        for (i, module) in modules.prefix(6).enumerated() {
            job.receive(.line("[\(1340 + i)/1390] Compiling \(module) File.swift"), at: at(100 + Double(i) * 20))
        }
        let progress = job.progress(at: at(200))
        #expect(progress.step == "Compiling \(modules[5]) (6 of \(modules.count) modules)")
        // Five of the small ones say how far, not yet how long.
        #expect(abs((progress.fraction ?? 0) - 0.232) < 0.001 && progress.remaining == nil)
        // A big module is quiet for minutes.
        #expect(job.progress(at: at(340)).note == nil)
        #expect(job.progress(at: at(400)).note == "no output for 3 min")
        for module in modules.prefix(10) { job.receive(.line("[1350/1390] Compiling \(module) File.swift"), at: at(500)) }
        // 537 thousandths of the source took 400 s.
        #expect(abs((job.progress(at: at(500)).remaining ?? 0) - 400 * 0.462 / 0.537) < 5)
        // Every module of the engine has its size.
        #expect(Set(JobTracker.engineModules.keys) == Set(modules))
        // The next one goes by the time this one took, in any project.
        let durations = JobDurations()
        job.finish(durations, at: at(1000))
        let next = JobTracker(title: "", key: "game", project: "/other", durations: durations, start: start)
        next.receive(.kind("engine"), at: at(0))
        #expect(next.progress(at: at(250)).fraction == 0.25 && next.progress(at: at(250)).remaining == 750)
    }

    @Test func aKnownBuildGoesByItsUsualTime() {
        let durations = JobDurations()
        for seconds in [10.0, 300, 12] { durations.add(seconds, for: "game /g") }
        for seconds in [900.0, 200] { durations.add(seconds, for: "game [swiftBuild] /g") }
        let job = tracker(durations)
        let progress = job.progress(at: at(3))
        #expect(progress.fraction == 0.25 && progress.remaining == 9)
        // Late: it says so, stays short of full and doesn't promise a time.
        let late = job.progress(at: at(40))
        #expect(late.fraction == 0.99 && late.remaining == nil && late.note == "longer than usual")
        #expect(job.progress(at: at(200)).note == "no output for 3 min")
        // A SwiftPM build has its own usual time.
        let full = tracker(durations)
        full.receive(.kind("swiftBuild"), at: at(1))
        #expect(full.progress(at: at(50)).remaining == 150)
        full.finish(durations, at: at(100))
        #expect(durations.usual("game [swiftBuild] /g") == 200 && durations.usual("game /g") == 12)
    }

    /// A project's first build does more than the next: its time isn't taken for them.
    @Test func firstBuildsAreEstimatedFromFirstBuilds() {
        let durations = JobDurations()
        func build(_ project: String, seconds: Double) -> Double? {
            let job = JobTracker(title: "", key: "export", project: project, durations: durations, start: start)
            defer { job.finish(durations, at: at(seconds)) }
            return job.progress(at: at(0)).remaining
        }
        #expect(build("/a", seconds: 240) == nil)
        #expect(build("/a", seconds: 40) == 240)  // nothing better is known
        #expect(build("/a", seconds: 44) == 40)
        #expect(build("/b", seconds: 200) == 240)
        #expect(build("/b", seconds: 42) == 44)
        #expect(build("/b", seconds: 42) == 42)
    }

    @Test func aQuietFirstBuildSaysSo() {
        let job = tracker()
        job.receive(.line("Building for debugging..."), at: at(1))
        #expect(job.progress(at: at(50)).note == nil)
        #expect(job.progress(at: at(130)).note == "no output for 2 min")
        job.receive(.line("[1 / 9] A"), at: at(131))
        #expect(job.progress(at: at(132)).note == nil)
    }

    @Test func waitingForAnotherBuildSaysSo() {
        let job = tracker()
        job.receive(.line("Another instance of SwiftPM is already running using '/g/.build', waiting until that process has finished execution..."), at: at(1))
        let waiting = job.progress(at: at(200))
        #expect(waiting.text == "Building game code: Waiting for another build to finish" && waiting.numbers == "3:20")
        job.receive(.line("Building for debugging..."), at: at(201))
        job.receive(.line("[1 / 9] A"), at: at(202))
        #expect(job.progress(at: at(202)).step == "Compiling A")
    }

    @Test func stepsAndTimesReadWell() {
        #expect(JobTracker.shortened("Building Game with Engine (release, arm64) in /a/b") == "Building Game with Engine")
        #expect(JobTracker.shortened("Writing /Users/me/Build/My.app") == "Writing My.app")
        let job = tracker()
        job.setStep("Writing /b/My.app")
        job.setStep("Warning: no icon")
        #expect(job.progress().text == "Building game code: Writing My.app")
        #expect([0, 65, 3725].map(JobProgress.clock) == ["0:00", "1:05", "1:02:05"])
        #expect([2, 12, 54, 58, 100, 610].map(JobProgress.left) == ["a few seconds left", "about 10 s left", "about 55 s left", "about 1 min left",
                                                                    "about 2 min left", "about 10 min left"])
    }

    @Test func durationsAreKeptInAFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("JobProgressTests-\(UUID().uuidString)/job-durations.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let durations = JobDurations(url: url)
        for i in 1...8 { durations.add(Double(i), for: "a") }
        #expect(durations.usual("a") == 6 && JobDurations(url: url).usual("a") == 6 && durations.usual("b") == nil)
        try Data("not json".utf8).write(to: url)
        #expect(JobDurations(url: url).usual("a") == nil)
    }

    /// A build that runs a command: its lines reach the session while it runs, and its time is remembered.
    #if !os(Windows)
    @Test func aRunningBuildReportsItsProgress() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("JobProgressTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let session = EditorSession()
        session.log.echoesToStandardOutput = false
        session.engineModules = EngineModulesPreparation(resolve: { .none })
        let script = "echo '[1 / 4] Alpha'; while [ ! -f go ]; do sleep 0.05; done; exit 1"
        session.gameModule.configure(GameModuleSettings(library: "game.dylib", buildCommand: ["sh", "-c", script]), base: folder)
        #expect(session.jobs.isEmpty)
        let future = try session.gameModule.reload()
        // (Limited by turns, not by the clock: in a full run the main actor is other tests' for minutes.)
        var turns = 0
        while session.jobs.first?.step == nil, turns < 15_000 { turns += 1; try await Task.sleep(nanoseconds: 20_000_000) }
        #expect(session.jobs.first?.text == "Building game code: Compiling Alpha")
        #expect(session.gameModule.info.progress?.step == "Compiling Alpha")
        try Data().write(to: folder.appendingPathComponent("go"))
        while !future.isFinished, turns < 30_000 { turns += 1; session.tick(dt: 0); try await Task.sleep(nanoseconds: 20_000_000) }
        #expect(future.isFinished && session.jobs.isEmpty)
        // It failed: its time says nothing about the next build.
        #expect(session.jobDurations.usual("game") == nil)
    }
    #endif
}
