import Engine
import Foundation
import Testing
@testable import EditorCore

// The self-updater (EngineUpdater.swift, EditorUpdater.swift): release parsing, checksums,
// finding the install, redirects, and a real stage + swap of a fake release in a temp folder.

/// Answers from a table of URLs (anything else: 404).
private struct FakeTransport: AcroHTTPTransport {
    var responses: [String: AcroHTTPResponse]
    func send(_ request: AcroHTTPRequest, completion: @escaping @Sendable (Result<AcroHTTPResponse, AcroLoginError>) -> Void) {
        completion(.success(responses[request.url] ?? AcroHTTPResponse(status: 404)))
    }
}

private let api = "https://api.example.test/repos/acro/Acro"

/// A `FakeTransport` that also downloads: a URL in `gated` reports half its body, waits for
/// `gate`, then reports the rest and answers.
private struct FakeDownloadTransport: AcroHTTPDownloadTransport {
    var responses: [String: AcroHTTPResponse]
    var gated: String
    let gate = DispatchSemaphore(value: 0)
    func send(_ request: AcroHTTPRequest, completion: @escaping @Sendable (Result<AcroHTTPResponse, AcroLoginError>) -> Void) {
        completion(.success(responses[request.url] ?? AcroHTTPResponse(status: 404)))
    }
    func download(_ request: AcroHTTPRequest, maxBytes: Int, progress: @escaping AcroHTTPProgress,
                  completion: @escaping @Sendable (Result<AcroHTTPResponse, AcroLoginError>) -> Void) {
        guard request.url == gated else { return send(request, completion: completion) }
        progress(50, 100)
        _ = gate.wait(timeout: .now() + 20)
        progress(100, 100)
        send(request, completion: completion)
    }
}

private func releaseJSON(_ version: String, assets: [String], draft: Bool = false) -> [UInt8] {
    let list = assets.map { #"{"name": "\#($0)", "browser_download_url": "https://dl.example.test/\#($0)", "size": 3}"# }
    return Array("""
        {"tag_name": "v\(version)", "name": "Acro \(version)", "body": "Notes", "html_url": "https://example.test/r/\(version)",
         "published_at": "2026-12-08T00:00:00Z", "draft": \(draft), "prerelease": false, "assets": [\(list.joined(separator: ","))]}
        """.utf8)
}

private func temporaryFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("acro-update-test-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func run(_ command: [String], in folder: URL? = nil) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: command[0])
    process.arguments = Array(command.dropFirst())
    if let folder { process.currentDirectoryURL = folder }
    process.standardOutput = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    #expect(process.terminationStatus == 0, "\(command.joined(separator: " ")) failed")
}

#if os(macOS)
private let hostPackage = "macos-arm64", hostFormat = "zip"
#else
private let hostPackage = "linux-x86_64", hostFormat = "tar.gz"
#endif

/// A release folder `Acro-<version>-<package>/` as the packaging scripts make it, under `parent`;
/// returns the install root (`appName` on macOS, else the folder) and the executable's path in it.
private func makeInstall(in parent: URL, version: String, folderName: String? = nil,
                         appName: String = EditorBundleName.legacyName) throws -> (root: URL, executable: String) {
    let fm = FileManager.default
    let top = parent.appendingPathComponent(folderName ?? "Acro-\(version)-\(hostPackage)", isDirectory: true)
    let marker = Data(#"{"package": "\#(hostPackage)", "format": "\#(hostFormat)", "version": "\#(version)"}"#.utf8)
    #if os(macOS)
    let app = top.appendingPathComponent(appName, isDirectory: true)
    try fm.createDirectory(at: app.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
    try fm.createDirectory(at: app.appendingPathComponent("Contents/Resources"), withIntermediateDirectories: true)
    try Data("editor \(version)".utf8).write(to: app.appendingPathComponent("Contents/MacOS/Editor"))
    try marker.write(to: app.appendingPathComponent("Contents/Resources/acro-install.json"))
    return (app, "Contents/MacOS/Editor")
    #else
    try fm.createDirectory(at: top, withIntermediateDirectories: true)
    try Data("editor \(version)".utf8).write(to: top.appendingPathComponent("Editor"))
    try marker.write(to: top.appendingPathComponent("acro-install.json"))
    return (top, "Editor")
    #endif
}

@Suite struct EngineUpdateTests {
    @Test func comparesVersions() {
        #expect(EngineUpdate.isNewer("0.80.0", than: "0.79.5"))
        #expect(EngineUpdate.isNewer("0.79.10", than: "0.79.9"))
        #expect(EngineUpdate.isNewer("1.0.0", than: "0.99.99"))
        #expect(!EngineUpdate.isNewer("0.79.5", than: "0.79.5"))
        #expect(!EngineUpdate.isNewer("0.79.4", than: "0.79.5"))
        #expect(!EngineUpdate.isNewer("0.80", than: "0.79.5"))
        #expect(!EngineUpdate.isNewer("nightly", than: "0.79.5"))
    }

    @Test func checksSHA256Sums() throws {
        let sums = EngineUpdate.parseChecksums("""
            ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad  Acro-1.0.0-linux-x86_64.tar.gz
            BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD *Acro-1.0.0-macos-arm64.zip
            not a line
            """)
        #expect(sums.count == 2)
        #expect(sums["Acro-1.0.0-macos-arm64.zip"] == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        try EngineUpdate.verify(Array("abc".utf8), name: "Acro-1.0.0-linux-x86_64.tar.gz", sums: sums)
        #expect(throws: EngineUpdateError.self) { try EngineUpdate.verify(Array("abd".utf8), name: "Acro-1.0.0-linux-x86_64.tar.gz", sums: sums) }
        #expect(throws: EngineUpdateError.self) { try EngineUpdate.verify(Array("abc".utf8), name: "Acro-1.0.0-windows-x64.zip", sums: sums) }
    }

    @Test func parsesReleases() throws {
        let release = try EngineRelease.parse(github: releaseJSON("0.80.0", assets: ["Acro-0.80.0-macos-arm64.zip", "SHA256SUMS.txt"]))
        #expect(release.version == "0.80.0" && release.tag == "v0.80.0" && release.notes == "Notes")
        let mac = EngineInstallInfo(package: "macos-arm64", format: "zip")
        #expect(release.asset(for: mac)?.url == "https://dl.example.test/Acro-0.80.0-macos-arm64.zip")
        #expect(release.asset(for: EngineInstallInfo(package: "windows-x64", format: "msi")) == nil)
        #expect(throws: EngineUpdateError.self) { try EngineRelease.parse(github: releaseJSON("0.80.0", assets: [], draft: true)) }
        #expect(throws: EngineUpdateError.self) { try EngineRelease.parse(github: Array("{}".utf8)) }
    }

    @Test func findsTheInstallFromItsMarker() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let (root, executable) = try makeInstall(in: folder, version: "0.79.5")
        let install = try #require(EngineInstall.locate(executable: root.appendingPathComponent(executable)))
        #expect(install.root.resolvingSymlinksInPath().path == root.resolvingSymlinksInPath().path)
        #expect(install.executablePath == executable)
        #expect(install.info.package == hostPackage)
        // A build from source has no marker.
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("debug"), withIntermediateDirectories: true)
        #expect(EngineInstall.locate(executable: folder.appendingPathComponent("debug/Editor")) == nil)
    }

    @Test func followsRedirectsOverHTTPSOnly() throws {
        let client = EngineUpdateClient(transport: FakeTransport(responses: [
            "https://dl.example.test/a": AcroHTTPResponse(status: 302, headers: ["location": "https://cdn.example.test/a?sig=1"]),
            "https://cdn.example.test/a?sig=1": AcroHTTPResponse(status: 200, body: [1, 2, 3]),
            "https://dl.example.test/b": AcroHTTPResponse(status: 302, headers: ["location": "http://cdn.example.test/b"]),
        ]), apiRoot: api)
        #expect(try client.download("https://dl.example.test/a") == [1, 2, 3])
        #expect(throws: EngineUpdateError.self) { try client.download("https://dl.example.test/b") }
    }

    #if !os(Windows)
    /// The real thing on this machine: pack a newer "release", stage it next to an install, run
    /// the helper script and check the install was swapped. (Not on Windows: the PowerShell helper
    /// is only checked as text below.)
    @Test func stagesAndSwapsAnInstall() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let installs = folder.appendingPathComponent("Apps", isDirectory: true)
        let builds = folder.appendingPathComponent("build", isDirectory: true)
        // Installed under the old version's folder name, as a user unpacked it.
        let (root, executable) = try makeInstall(in: installs, version: "0.79.5")
        _ = try makeInstall(in: builds, version: "0.80.0")
        let name = "Acro-0.80.0-\(hostPackage)"
        let archive = builds.appendingPathComponent("\(name).\(hostFormat)")
        #if os(macOS)
        try run(["/usr/bin/ditto", "-c", "-k", "--keepParent", builds.appendingPathComponent(name).path, archive.path])
        #else
        try run(["/usr/bin/env", "tar", "-czf", archive.path, name], in: builds)
        #endif
        let install = try #require(EngineInstall.locate(executable: root.appendingPathComponent(executable)))
        #expect(EngineUpdateInstaller.cannotInstallReason(install) == nil)
        let release = try EngineRelease.parse(github: releaseJSON("0.80.0", assets: ["\(name).\(hostFormat)"]))

        let staged = try EngineUpdateInstaller.stage(Array(try Data(contentsOf: archive)), release: release, install: install)
        #expect(FileManager.default.fileExists(atPath: (staged.newRoot ?? "") + "/" + executable))

        // The helper waits for a process that has already exited, then swaps.
        let script = folder.appendingPathComponent("helper.sh")
        try EngineUpdateInstaller.helperScript(staged, pid: 999_999, windows: false).write(to: script, atomically: true, encoding: .utf8)
        try run(["/bin/sh", script.path])
        #expect(String(decoding: try Data(contentsOf: root.appendingPathComponent(executable)), as: UTF8.self) == "editor 0.80.0")
        #expect(!FileManager.default.fileExists(atPath: staged.staging))
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: root.deletingLastPathComponent().path)
        #expect(!leftovers.contains { $0.contains(".old-") }, "the old install was removed: \(leftovers)")
    }
    #endif

    #if os(macOS)
    /// An Editor.app from before 1.34 updated to a release of Acro Editor.app: the new bundle goes
    /// in under its own name, the old one is gone and the helper opens the new one.
    @Test func updatingAnEditorAppInstallsAcroEditorApp() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let installs = folder.appendingPathComponent("Apps", isDirectory: true)
        let builds = folder.appendingPathComponent("build", isDirectory: true)
        let (root, executable) = try makeInstall(in: installs, version: "0.79.5")
        _ = try makeInstall(in: builds, version: "0.80.0", appName: EditorBundleName.appName)
        let name = "Acro-0.80.0-\(hostPackage)"
        let archive = builds.appendingPathComponent("\(name).\(hostFormat)")
        try run(["/usr/bin/ditto", "-c", "-k", "--keepParent", builds.appendingPathComponent(name).path, archive.path])
        let install = try #require(EngineInstall.locate(executable: root.appendingPathComponent(executable)))
        let release = try EngineRelease.parse(github: releaseJSON("0.80.0", assets: ["\(name).\(hostFormat)"]))

        let staged = try EngineUpdateInstaller.stage(Array(try Data(contentsOf: archive)), release: release, install: install)
        let renamed = root.deletingLastPathComponent().appendingPathComponent(EditorBundleName.appName)
        #expect(staged.newRoot?.hasSuffix("/" + EditorBundleName.appName) == true)
        #expect(staged.destination == renamed.path)
        let helper = EngineUpdateInstaller.helperScript(staged, pid: 999_999, windows: false)
        #expect(helper.contains("/usr/bin/open '\(renamed.path)'"))
        let script = folder.appendingPathComponent("helper.sh")
        try helper.write(to: script, atomically: true, encoding: .utf8)
        try run(["/bin/sh", script.path])
        #expect(String(decoding: try Data(contentsOf: renamed.appendingPathComponent(executable)), as: UTF8.self) == "editor 0.80.0")
        #expect(!FileManager.default.fileExists(atPath: root.path))
    }

    /// Quitting a release's Editor.app renames it Acro Editor.app, once; other names stay.
    @Test func quittingRenamesALegacyEditorApp() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let (root, executable) = try makeInstall(in: folder, version: "1.34.0")
        let renamed = try #require(EditorBundleName.renameLegacyBundle(executable: root.appendingPathComponent(executable)))
        #expect(renamed.lastPathComponent == EditorBundleName.appName)
        #expect(FileManager.default.fileExists(atPath: renamed.appendingPathComponent(executable).path))
        #expect(!FileManager.default.fileExists(atPath: root.path))
        #expect(EditorBundleName.renameLegacyBundle(executable: renamed.appendingPathComponent(executable)) == nil)
        let (custom, customExecutable) = try makeInstall(in: folder, version: "1.34.0", folderName: "Mine", appName: "Acro 1.34.app")
        #expect(EditorBundleName.renameLegacyBundle(executable: custom.appendingPathComponent(customExecutable)) == nil)
        // Not over another copy.
        let (legacy, legacyExecutable) = try makeInstall(in: folder, version: "1.33.3", folderName: "Both")
        try FileManager.default.createDirectory(at: legacy.deletingLastPathComponent().appendingPathComponent(EditorBundleName.appName),
                                                withIntermediateDirectories: true)
        #expect(EditorBundleName.renameLegacyBundle(executable: legacy.appendingPathComponent(legacyExecutable)) == nil)
        #expect(FileManager.default.fileExists(atPath: legacy.path))
    }
    #endif

    @Test func helperScriptsQuotePaths() {
        let staged = StagedEngineUpdate(version: "1.0.0", staging: "/tmp/it's here/.acro-update-1.0.0", newRoot: "/tmp/it's here/new",
                                        installer: nil, root: "/tmp/it's here/Acro", executablePath: "Editor",
                                        relaunchFlag: "/tmp/it's here/.acro-update-1.0.0/relaunch", log: "/tmp/it's here/acro-update.log")
        let sh = EngineUpdateInstaller.helperScript(staged, pid: 42, windows: false)
        #expect(sh.contains(#"root='/tmp/it'\''s here/Acro'"#))
        let ps = EngineUpdateInstaller.helperScript(staged, pid: 42, windows: true)
        #expect(ps.contains("Wait-Process -Id 42") && ps.contains("'/tmp/it''s here/Acro'"))
        var msi = staged
        msi.installer = "C:\\Temp\\Acro-1.0.0-windows-x64.msi"
        #expect(EngineUpdateInstaller.helperScript(msi, pid: 42, windows: true).contains("msiexec.exe"))
    }
}

@MainActor @Suite struct EditorUpdaterTests {
    private func waitForUpdater(_ session: EditorSession, _ future: CommandFuture<EngineUpdateStatus>) throws -> EngineUpdateStatus {
        let deadline = Date().addingTimeInterval(20)
        while !future.isFinished && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.01)
            session.updater.poll()
        }
        switch future.outcome {
        case .success(let status)?: return status
        case .failure(let error)?: throw error
        case nil: throw CommandError.failed("timed out")
        }
    }

    @Test func checkReportsANewerRelease() throws {
        let session = EditorSession(document: EditorDocument())
        session.updater.install = nil  // built from source
        session.updater.client = EngineUpdateClient(transport: FakeTransport(responses: [
            "\(api)/releases/latest": AcroHTTPResponse(status: 200, body: releaseJSON("999.0.0", assets: ["SHA256SUMS.txt"])),
        ]), apiRoot: api)
        let status = try waitForUpdater(session, try session.commands.start(UpdateCheckCommand.self, .init()))
        #expect(status.updateAvailable && status.latest == "999.0.0")
        #expect(session.updater.lastChecked != nil && status.checkedAt != nil)
        #expect(!status.installable && status.cannotInstallReason?.contains("git pull") == true)
        #expect(!session.commands.isAvailable(UpdateInstallCommand.id))
        #expect(!session.commands.isAvailable(UpdateRestartCommand.id))
    }

    @Test func settingsCheckNowShowsWhatItFound() throws {
        let app = EditorApp(options: EditorOptions(deterministic: true))
        app.setupWithoutWindow()
        let session = app.session
        session.updater.install = nil  // built from source: it can check, not install
        session.updater.client = EngineUpdateClient(transport: FakeTransport(responses: [
            "\(api)/releases/latest": AcroHTTPResponse(status: 200, body: releaseJSON("999.0.0", assets: ["SHA256SUMS.txt"])),
        ]), apiRoot: api)
        app.showSettings(tab: .editor)
        app.syncPanels()
        let dialog = try #require(app.settingsDialog)
        func find(_ name: String) -> Widget? {
            var found: Widget?
            func visit(_ widget: Widget) {
                if found == nil, widget.name == name { found = widget }
                widget.children.forEach(visit)
            }
            visit(dialog)
            return found
        }
        let status = try #require(find("settingsUpdateStatus") as? Label)
        let check = try #require(find("settingsUpdateCheck") as? Button)
        let install = try #require(find("settingsUpdateInstall") as? Button)
        let restart = try #require(find("settingsUpdateRestart") as? Button)
        #expect(status.text == "Not checked for updates yet.")
        #expect(install.isHidden && restart.isHidden && check.isEnabled)

        check.action?()
        app.syncPanels()
        #expect(!check.isEnabled && status.text == "Checking for updates…")
        let deadline = Date().addingTimeInterval(20)
        while session.updater.isBusy && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.01)
            session.updater.poll()
        }
        app.syncPanels()
        #expect(check.isEnabled && status.text.hasPrefix("Acro 999.0.0 is available"))
        #expect(install.isHidden, "an editor built from source can't install: the status says why")
        #expect(status.text.contains("git pull"))
    }

    @Test func installRefusesAMismatchedChecksum() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let (root, executable) = try makeInstall(in: folder, version: EngineVersion.current)
        let session = EditorSession(document: EditorDocument())
        session.updater.install = EngineInstall.locate(executable: root.appendingPathComponent(executable))
        session.updater.startHelper = { _ in Issue.record("the helper must not start") }
        let asset = "Acro-999.0.0-\(hostPackage).\(hostFormat)"
        session.updater.client = EngineUpdateClient(transport: FakeTransport(responses: [
            "\(api)/releases/latest": AcroHTTPResponse(status: 200, body: releaseJSON("999.0.0", assets: [asset, "SHA256SUMS.txt"])),
            "https://dl.example.test/SHA256SUMS.txt": AcroHTTPResponse(status: 200, body: Array("\(String(repeating: "0", count: 64))  \(asset)\n".utf8)),
            "https://dl.example.test/\(asset)": AcroHTTPResponse(status: 200, body: Array("not it".utf8)),
        ]), apiRoot: api)
        #expect(throws: (any Error).self) {
            _ = try waitForUpdater(session, try session.commands.start(UpdateInstallCommand.self, .init(confirm: true)))
        }
        #expect(session.updater.staged == nil && session.updater.status.state == "failed")
        #expect(session.updater.status.error?.contains("checksum") == true)
    }

    /// update.install reports its steps and the download's bytes while it runs (the Updates page
    /// draws them), then fails on a bad checksum after the download.
    @Test func installReportsItsProgress() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let (root, executable) = try makeInstall(in: folder, version: EngineVersion.current)
        let session = EditorSession(document: EditorDocument())
        session.updater.install = EngineInstall.locate(executable: root.appendingPathComponent(executable))
        session.updater.startHelper = { _ in Issue.record("the helper must not start") }
        let asset = "Acro-999.0.0-\(hostPackage).\(hostFormat)"
        let transport = FakeDownloadTransport(responses: [
            "\(api)/releases/latest": AcroHTTPResponse(status: 200, body: releaseJSON("999.0.0", assets: [asset, "SHA256SUMS.txt"])),
            "https://dl.example.test/SHA256SUMS.txt": AcroHTTPResponse(status: 200, body: Array("\(String(repeating: "0", count: 64))  \(asset)\n".utf8)),
            "https://dl.example.test/\(asset)": AcroHTTPResponse(status: 200, body: Array("not it".utf8)),
        ], gated: "https://dl.example.test/\(asset)")
        session.updater.client = EngineUpdateClient(transport: transport, apiRoot: api)
        #expect(session.updater.progress == nil)
        let future = try session.commands.start(UpdateInstallCommand.self, .init(confirm: true))
        // Halfway through the download.
        let deadline = Date().addingTimeInterval(20)
        while session.updater.progress?.received != 50 && Date() < deadline { Thread.sleep(forTimeInterval: 0.01) }
        let halfway = try #require(session.updater.progress)
        #expect(halfway.step == .downloading && halfway.expected == 100 && halfway.fraction == 0.5)
        #expect(session.updater.status.progress == halfway)
        #expect(session.updater.status.message.hasSuffix("50%"))
        transport.gate.signal()
        #expect(throws: (any Error).self) { _ = try waitForUpdater(session, future) }
        #expect(session.updater.progress == nil && session.updater.status.error?.contains("checksum") == true)
    }

    /// The download's speed is measured over the last 3 seconds; the time left follows from it.
    @Test func progressMeasuresSpeedAndTimeLeft() {
        let job = EditorUpdater.Job(installs: true)
        job.report(.checking, now: 0)
        #expect(job.currentProgress?.step == .checking && job.currentProgress?.bytesPerSecond == nil)
        job.report(.downloading, received: 0, expected: 10_000, now: 10)
        job.report(.downloading, received: 1_000, expected: 10_000, now: 11)
        #expect(job.currentProgress?.bytesPerSecond == 1_000)
        #expect(job.currentProgress?.secondsLeft == 9)
        // Samples older than 3 seconds drop out: the speed follows the recent rate.
        job.report(.downloading, received: 9_000, expected: 10_000, now: 15)
        job.report(.downloading, received: 9_500, expected: 10_000, now: 15.5)
        #expect(job.currentProgress?.bytesPerSecond == 1_000)
        // Verifying keeps the download's numbers.
        job.report(.verifying, now: 16)
        #expect(job.currentProgress?.step == .verifying && job.currentProgress?.received == 9_500 && job.currentProgress?.expected == 10_000)
    }
}
