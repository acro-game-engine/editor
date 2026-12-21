import Engine
import Foundation

// The editor updates itself from the editor repository's GitHub Releases (docs/Updating.md in the engine).
//
// - Where an update comes from: the latest *published* release of the editor's repository
//   (`GET https://api.github.com/repos/<repo>/releases/latest`; drafts and prereleases are never
//   offered). `ACRO_UPDATE_REPO=<owner>/<name>` points it at a fork, `ACRO_UPDATE_API=<url>` at
//   another API root (a test server).
// - What can update: an editor installed from a release archive. The packaging scripts write
//   `acro-install.json` into it (`EngineInstall`): next to `Editor` / `Editor.exe` on Linux and
//   Windows, in `Acro Editor.app/Contents/Resources` on macOS. It names the archive this install came
//   from ("macos-arm64", "zip"), so the updater downloads the same kind. An editor built from a
//   checkout has no marker: it can check, but it's told to `git pull` instead of overwriting itself.
// - Trust: the archive's SHA-256 must match the release's `SHA256SUMS.txt`; a release without
//   one, or a mismatch, is refused. Downloads are HTTPS only (redirects included).
// - Installing: the archive is unpacked next to the install (`.acro-update-<version>/`, the same
//   volume, so the swap is a rename), checked (the marker and the executable are there), then a
//   small helper script starts and waits for this editor to exit. When it does, the helper moves
//   the old install aside, moves the new one in, deletes the old one (or moves it back if the
//   swap failed) and, when asked to (`update.restart`), starts the new editor. A Windows install
//   made by the MSI (in Program Files) runs the new MSI instead (it asks for administrator rights),
//   which upgrades it in place. The helper logs to `<staging>/../acro-update.log`.

/// What `acro-install.json` says about this install: which release archive it came from.
public struct EngineInstallInfo: Codable, Equatable, Sendable {
    public static let fileName = "acro-install.json"

    /// The archive's platform and architecture as release assets name them: "macos-arm64",
    /// "linux-x86_64", "windows-x64".
    public var package: String
    /// "zip", "tar.gz" or "msi".
    public var format: String
    /// The engine version it was packaged as.
    public var version: String?

    public init(package: String, format: String, version: String? = nil) {
        self.package = package
        self.format = format
        self.version = version
    }

    /// The release asset with this install's kind of archive: "Acro-0.80.0-macos-arm64.zip".
    public func assetName(version: String) -> String { "Acro-\(version)-\(package).\(format)" }
}

/// An editor installed from a release archive (see the notes at the top of EngineUpdater.swift).
public struct EngineInstall: Equatable, Sendable {
    public var info: EngineInstallInfo
    /// What an update replaces: the app bundle on macOS, else the folder that holds the executable.
    public var root: URL
    /// The editor executable inside `root`, relative to it ("Contents/MacOS/Editor", "Editor", "Editor.exe").
    public var executablePath: String

    public init(info: EngineInstallInfo, root: URL, executablePath: String) {
        self.info = info
        self.root = root
        self.executablePath = executablePath
    }

    /// This process's install, or nil when the editor was built from source (no marker).
    public static func current() -> EngineInstall? {
        if let override = ProcessInfo.processInfo.environment["ACRO_UPDATE_EXECUTABLE"] {
            return locate(executable: URL(fileURLWithPath: override))
        }
        return locate(executable: Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0]))
    }

    /// The install `executable` belongs to: its folder holds the marker (Linux, Windows), or
    /// `../Resources` does (a macOS app bundle).
    public static func locate(executable: URL) -> EngineInstall? {
        let exe = executable.resolvingSymlinksInPath().standardizedFileURL
        let folder = exe.deletingLastPathComponent()
        let candidates: [(marker: URL, root: URL)] = [
            (folder.appendingPathComponent(EngineInstallInfo.fileName), folder),
            (folder.deletingLastPathComponent().appendingPathComponent("Resources/\(EngineInstallInfo.fileName)"),
             folder.deletingLastPathComponent().deletingLastPathComponent()),
        ]
        for (marker, root) in candidates {
            guard let data = try? Data(contentsOf: marker), let info = try? JSONDecoder().decode(EngineInstallInfo.self, from: data) else { continue }
            let rootPath = root.standardizedFileURL.path
            let relative = String(exe.path.dropFirst(rootPath.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/\\"))
            return EngineInstall(info: info, root: root.standardizedFileURL, executablePath: relative)
        }
        return nil
    }

    /// Whether this Windows install was made by the MSI (it lives in Program Files and updates by
    /// running the new MSI, not by swapping folders).
    public var isWindowsInstaller: Bool { info.format == "msi" }
}

/// One published release.
public struct EngineRelease: Codable, Equatable, Sendable {
    public struct Asset: Codable, Equatable, Sendable {
        public var name: String
        /// Where it downloads from (it redirects to GitHub's file host).
        public var url: String
        public var size: Int
    }

    /// "0.80.0" (the tag without its "v").
    public var version: String
    public var tag: String
    public var title: String
    /// The release notes (Markdown: the changelog's section).
    public var notes: String
    /// The release's page.
    public var pageURL: String
    /// ISO 8601.
    public var publishedAt: String?
    public var assets: [Asset]

    /// The release in a GitHub `releases/latest` answer. Throws for a draft or prerelease (the
    /// endpoint never returns those, but a test server might) and for JSON that isn't a release.
    public static func parse(github json: [UInt8]) throws -> EngineRelease {
        struct GitHubRelease: Decodable {
            struct GitHubAsset: Decodable {
                var name: String
                var browser_download_url: String
                var size: Int?
            }
            var tag_name: String
            var name: String?
            var body: String?
            var html_url: String?
            var published_at: String?
            var draft: Bool?
            var prerelease: Bool?
            var assets: [GitHubAsset]?
        }
        let release: GitHubRelease
        do {
            release = try JSONDecoder().decode(GitHubRelease.self, from: Data(json))
        } catch {
            throw EngineUpdateError.badRelease("the release list's answer isn't a release (\(error))")
        }
        guard release.draft != true, release.prerelease != true else {
            throw EngineUpdateError.badRelease("\(release.tag_name) is a draft or prerelease")
        }
        let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
        guard EngineUpdate.parts(version) != nil else { throw EngineUpdateError.badRelease("tag \(release.tag_name) isn't a version") }
        return EngineRelease(version: version, tag: release.tag_name, title: release.name ?? "Acro \(version)", notes: release.body ?? "",
                             pageURL: release.html_url ?? "", publishedAt: release.published_at,
                             assets: (release.assets ?? []).map { Asset(name: $0.name, url: $0.browser_download_url, size: $0.size ?? 0) })
    }

    public func asset(named name: String) -> Asset? { assets.first { $0.name == name } }

    /// The archive for `install`'s kind of install.
    public func asset(for info: EngineInstallInfo) -> Asset? { asset(named: info.assetName(version: version)) }
}

public enum EngineUpdateError: Error, Equatable, CustomStringConvertible {
    case network(String)
    case badRelease(String)
    /// The release has no archive for this kind of install.
    case noAsset(String)
    case checksum(String)
    case install(String)

    public var description: String {
        switch self {
        case .network(let m): "couldn't reach the release server: \(m)"
        case .badRelease(let m): "bad release: \(m)"
        case .noAsset(let m): m
        case .checksum(let m): "checksum: \(m)"
        case .install(let m): m
        }
    }
}

/// Version comparison and `SHA256SUMS.txt`.
public enum EngineUpdate {
    /// The GitHub repository releases come from (`ACRO_UPDATE_REPO` overrides it).
    public static let defaultRepository = "acro-game-engine/editor"

    /// MAJOR.MINOR.PATCH as numbers, or nil when it isn't one ("0.80.0", "v" already stripped).
    static func parts(_ version: String) -> [Int]? {
        let pieces = version.split(separator: ".", omittingEmptySubsequences: false)
        guard pieces.count == 3 else { return nil }
        let numbers = pieces.compactMap { Int($0) }
        return numbers.count == 3 && numbers.allSatisfy { $0 >= 0 } ? numbers : nil
    }

    /// Whether `candidate` is a later version than `current` (false when either isn't a version).
    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        guard let a = parts(candidate), let b = parts(current) else { return false }
        return a.lexicographicallyPrecedes(b) == false && a != b
    }

    /// File name → lowercase SHA-256 hex, from `sha256sum` output ("<hex>  <name>" or "<hex> *<name>").
    public static func parseChecksums(_ text: String) -> [String: String] {
        var sums: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let fields = line.split(separator: " ", maxSplits: 1)
            guard fields.count == 2, fields[0].count == 64, fields[0].allSatisfy(\.isHexDigit) else { continue }
            var name = fields[1].trimmingCharacters(in: .whitespaces)
            if name.hasPrefix("*") { name.removeFirst() }
            sums[name] = fields[0].lowercased()
        }
        return sums
    }

    /// Throws unless `bytes` has the SHA-256 `sums` lists for `name`.
    public static func verify(_ bytes: [UInt8], name: String, sums: [String: String]) throws {
        guard let expected = sums[name] else { throw EngineUpdateError.checksum("SHA256SUMS.txt doesn't list \(name)") }
        guard let actual = NetDigest.sha256Hex(bytes) else { throw EngineUpdateError.checksum("this build can't compute SHA-256") }
        guard actual == expected else { throw EngineUpdateError.checksum("\(name) is \(actual), SHA256SUMS.txt says \(expected)") }
    }
}

/// Talks to the release server. Blocking: call it off the main thread.
public struct EngineUpdateClient: Sendable {
    public var transport: any AcroHTTPTransport
    /// "https://api.github.com/repos/acro-game-engine/editor".
    public var apiRoot: String

    public init(transport: any AcroHTTPTransport = AcroHTTP.standard(), apiRoot: String? = nil) {
        self.transport = transport
        let env = ProcessInfo.processInfo.environment
        self.apiRoot = apiRoot ?? env["ACRO_UPDATE_API"]
            ?? "https://api.github.com/repos/\(env["ACRO_UPDATE_REPO"] ?? EngineUpdate.defaultRepository)"
    }

    private var headers: [String: String] {
        ["User-Agent": "Acro-Editor/\(EngineVersion.current)", "Accept": "application/vnd.github+json"]
    }

    /// The latest published release.
    public func latestRelease() throws -> EngineRelease {
        let response = try get("\(apiRoot)/releases/latest", accept: "application/vnd.github+json", timeout: 20)
        if response.status == 404 { throw EngineUpdateError.badRelease("the repository has no published release") }
        guard response.status == 200 else { throw EngineUpdateError.network("HTTP \(response.status) from the release list") }
        return try EngineRelease.parse(github: response.body)
    }

    /// A release file's bytes (following redirects; HTTPS only unless the API root is plain HTTP, a test server).
    /// `progress` hears how far the download is when the transport can tell (`AcroHTTPDownloadTransport`).
    public func download(_ url: String, timeout: Double = 1800, progress: AcroHTTPProgress? = nil) throws -> [UInt8] {
        let response = try get(url, accept: "application/octet-stream", timeout: timeout, progress: progress)
        guard response.status == 200 else { throw EngineUpdateError.network("HTTP \(response.status) downloading \(url)") }
        return response.body
    }

    private func get(_ url: String, accept: String, timeout: Double, progress: AcroHTTPProgress? = nil) throws -> AcroHTTPResponse {
        var url = url
        let allowHTTP = apiRoot.hasPrefix("http://")
        for _ in 0..<6 {
            guard url.hasPrefix("https://") || (allowHTTP && url.hasPrefix("http://")) else {
                throw EngineUpdateError.network("refusing a non-HTTPS URL: \(url)")
            }
            var headers = self.headers
            headers["Accept"] = accept
            let response = try send(AcroHTTPRequest(method: "GET", url: url, headers: headers, timeout: timeout), progress: progress)
            guard (301...308).contains(response.status), response.status != 304, let location = response.headers["location"] else { return response }
            url = Self.resolve(location, against: url)
        }
        throw EngineUpdateError.network("too many redirects")
    }

    static func resolve(_ location: String, against base: String) -> String {
        if location.contains("://") { return location }
        return URL(string: location, relativeTo: URL(string: base))?.absoluteString ?? location
    }

    private func send(_ request: AcroHTTPRequest, progress: AcroHTTPProgress? = nil) throws -> AcroHTTPResponse {
        let semaphore = DispatchSemaphore(value: 0)
        let box = ResultBox()
        let done: @Sendable (Result<AcroHTTPResponse, AcroLoginError>) -> Void = { result in
            box.set(result)
            semaphore.signal()
        }
        if let progress, let downloader = transport as? any AcroHTTPDownloadTransport {
            downloader.download(request, maxBytes: AcroHTTP.maxDownloadBytes, progress: progress, completion: done)
        } else {
            transport.send(request, completion: done)
        }
        semaphore.wait()
        switch box.get() {
        case .success(let response)?: return response
        case .failure(let error)?: throw EngineUpdateError.network("\(error)")
        case nil: throw EngineUpdateError.network("no answer")
        }
    }

    private final class ResultBox: @unchecked Sendable {
        private let lock = NSLock()
        private var result: Result<AcroHTTPResponse, AcroLoginError>?
        func set(_ value: Result<AcroHTTPResponse, AcroLoginError>) { lock.lock(); result = value; lock.unlock() }
        func get() -> Result<AcroHTTPResponse, AcroLoginError>? { lock.lock(); defer { lock.unlock() }; return result }
    }
}

/// A downloaded, checked and unpacked update waiting for the editor to exit.
public struct StagedEngineUpdate: Codable, Equatable, Sendable {
    public var version: String
    /// `.acro-update-<version>/` (or a temporary folder for an MSI).
    public var staging: String
    /// What replaces the install: the new `Acro Editor.app` or release folder (nil for an MSI).
    public var newRoot: String?
    /// Where the new version goes when it isn't `root`: the new app bundle's own name beside it
    /// (an `Editor.app` from before 1.34 becomes `Acro Editor.app`).
    public var destination: String? = nil
    /// The MSI to run (Windows installs made by the MSI).
    public var installer: String?
    /// The install it replaces.
    public var root: String
    public var executablePath: String
    /// The file whose presence tells the helper to start the new editor after swapping.
    public var relaunchFlag: String
    public var log: String
}

/// The macOS app's name: `Acro Editor.app` since 1.34, `Editor.app` before.
public enum EditorBundleName {
    public static let appName = "Acro Editor.app"
    public static let legacyName = "Editor.app"

    /// Renames a release install's `Editor.app` to `Acro Editor.app` (macOS; the editor calls it
    /// as it quits). Nothing happens for a build from source, a bundle with another name, or when
    /// `Acro Editor.app` already exists beside it. Returns the new bundle, or nil.
    @discardableResult
    public static func renameLegacyBundle(executable: URL? = Bundle.main.executableURL) -> URL? {
        #if os(macOS)
        guard let executable, let install = EngineInstall.locate(executable: executable),
              install.root.lastPathComponent == legacyName else { return nil }
        let renamed = install.root.deletingLastPathComponent().appendingPathComponent(appName, isDirectory: true)
        guard !FileManager.default.fileExists(atPath: renamed.path) else { return nil }
        do {
            try FileManager.default.moveItem(at: install.root, to: renamed)
            return renamed
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }
}

/// Unpacks an update and starts the helper that swaps it in once the editor exits.
public enum EngineUpdateInstaller {
    /// Why `install` can't update itself in place (nil: it can). Checked before downloading.
    public static func cannotInstallReason(_ install: EngineInstall) -> String? {
        if install.isWindowsInstaller { return nil }
        let parent = install.root.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parent.path), FileManager.default.isWritableFile(atPath: install.root.path) else {
            return "\(install.root.path) isn't writable: move Acro to a folder you can write to, or download the release by hand"
        }
        return nil
    }

    /// Writes `archive` (already checked) next to the install, unpacks it and checks the result.
    public static func stage(_ archive: [UInt8], release: EngineRelease, install: EngineInstall) throws -> StagedEngineUpdate {
        let fm = FileManager.default
        let name = install.info.assetName(version: release.version)
        let staging: URL
        if install.isWindowsInstaller {
            staging = fm.temporaryDirectory.appendingPathComponent("acro-update-\(release.version)", isDirectory: true)
        } else {
            staging = install.root.deletingLastPathComponent().appendingPathComponent(".acro-update-\(release.version)", isDirectory: true)
        }
        try? fm.removeItem(at: staging)
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            try Data(archive).write(to: staging.appendingPathComponent(name))
        } catch {
            throw EngineUpdateError.install("couldn't write the update to \(staging.path): \(error.localizedDescription)")
        }
        let log = nativePath(staging.deletingLastPathComponent().appendingPathComponent("acro-update.log"))
        var staged = StagedEngineUpdate(version: release.version, staging: nativePath(staging), newRoot: nil, installer: nil,
                                        root: nativePath(install.root), executablePath: install.executablePath,
                                        relaunchFlag: nativePath(staging.appendingPathComponent("relaunch")), log: log)
        if install.isWindowsInstaller {
            staged.installer = nativePath(staging.appendingPathComponent(name))
            return staged
        }
        let unpacked = staging.appendingPathComponent("unpacked", isDirectory: true)
        try fm.createDirectory(at: unpacked, withIntermediateDirectories: true)
        try unpack(staging.appendingPathComponent(name), format: install.info.format, into: unpacked)
        try? fm.removeItem(at: staging.appendingPathComponent(name))
        // The archive holds one folder, Acro-<version>-<package>/; on macOS the install is the app in it
        // (Acro Editor.app; Editor.app before 1.34).
        let top = unpacked.appendingPathComponent("Acro-\(release.version)-\(install.info.package)", isDirectory: true)
        let isAppBundle = install.root.pathExtension == "app"
        var newRoot = top
        if isAppBundle {
            let apps = ((try? fm.contentsOfDirectory(atPath: top.path)) ?? []).filter { $0.hasSuffix(".app") }.sorted()
            let name = apps.contains(EditorBundleName.appName) ? EditorBundleName.appName : apps.first ?? install.root.lastPathComponent
            newRoot = top.appendingPathComponent(name, isDirectory: true)
            // A bundle renamed by hand keeps its name; Editor.app takes the new one, unless that is taken.
            let renamed = install.root.deletingLastPathComponent().appendingPathComponent(name, isDirectory: true)
            if name != install.root.lastPathComponent, install.root.lastPathComponent == EditorBundleName.legacyName,
               !fm.fileExists(atPath: renamed.path) {
                staged.destination = nativePath(renamed)
            }
        }
        let newExecutable = newRoot.appendingPathComponent(install.executablePath)
        guard fm.fileExists(atPath: newExecutable.path) else {
            throw EngineUpdateError.install("the update has no \(install.executablePath) where this install has it (\(newExecutable.path))")
        }
        guard let newInstall = EngineInstall.locate(executable: newExecutable), newInstall.info.package == install.info.package else {
            throw EngineUpdateError.install("the update isn't a \(install.info.package) install (no matching \(EngineInstallInfo.fileName))")
        }
        staged.newRoot = nativePath(newRoot)
        return staged
    }

    /// The path as the OS spells it (backslashes on Windows, where the helper is PowerShell).
    static func nativePath(_ url: URL) -> String {
        #if os(Windows)
        return url.withUnsafeFileSystemRepresentation { $0.map { String(cString: $0) } } ?? url.path
        #else
        return url.path
        #endif
    }

    private static func unpack(_ archive: URL, format: String, into folder: URL) throws {
        let command: [String]
        #if os(macOS)
        command = ["/usr/bin/ditto", "-x", "-k", archive.path, folder.path]
        #elseif os(Windows)
        command = [ProcessInfo.processInfo.environment["SystemRoot"].map { "\($0)\\System32\\tar.exe" } ?? "C:\\Windows\\System32\\tar.exe",
                   "-xf", nativePath(archive), "-C", nativePath(folder)]
        #else
        command = ["/usr/bin/env", "tar", format == "zip" ? "-xf" : "-xzf", archive.path, "-C", folder.path]
        #endif
        let process = Process()
        process.executableURL = URL(fileURLWithPath: command[0])
        process.arguments = Array(command.dropFirst())
        let errors = Pipe()
        process.standardError = errors
        process.standardOutput = FileHandle.nullDevice
        do { try process.run() } catch { throw EngineUpdateError.install("couldn't run \(command[0]): \(error.localizedDescription)") }
        let message = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw EngineUpdateError.install("unpacking \(archive.lastPathComponent) failed: \(message.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
    }

    /// The helper script for `staged`, waiting on process `pid` (POSIX sh, or PowerShell on Windows).
    public static func helperScript(_ staged: StagedEngineUpdate, pid: Int32, windows: Bool) -> String {
        if windows { return powerShellScript(staged, pid: pid) }
        let q = shellQuote
        let destination = staged.destination ?? staged.root
        let executable = q(destination + "/" + staged.executablePath)
        let launch = destination.hasSuffix(".app") ? "/usr/bin/open \(q(destination))" : "\(executable) >/dev/null 2>&1 &"
        return """
            #!/bin/sh
            # Acro update to \(staged.version): waits for the editor (pid \(pid)) to exit, then swaps the install.
            exec >>\(q(staged.log)) 2>&1
            echo "$(date): waiting for pid \(pid) to exit (update to \(staged.version))"
            while kill -0 \(pid) 2>/dev/null; do sleep 0.5; done
            root=\(q(staged.root))
            new=\(q(destination))
            old="$root.old-$$"
            if ! mv "$root" "$old"; then echo "couldn't move $root aside; update not installed"; exit 1; fi
            if mv \(q(staged.newRoot ?? "")) "$new"; then
                rm -rf "$old"
                echo "$(date): installed \(staged.version) at $new"
            else
                mv "$old" "$root"
                echo "$(date): couldn't move the new version in; kept the old one"
            fi
            if [ -e \(q(staged.relaunchFlag)) ]; then \(launch); fi
            rm -rf \(q(staged.staging))
            rm -f "$0"

            """
    }

    private static func powerShellScript(_ staged: StagedEngineUpdate, pid: Int32) -> String {
        let q: (String) -> String = { "'" + $0.replacingOccurrences(of: "'", with: "''") + "'" }
        let executable = q(staged.root + "\\" + staged.executablePath.replacingOccurrences(of: "/", with: "\\"))
        let install: String
        if let installer = staged.installer {
            install = """
                $p = Start-Process msiexec.exe -ArgumentList @('/i', '"' + \(q(installer)) + '"', '/passive') -Verb RunAs -Wait -PassThru
                Log "msiexec exited with $($p.ExitCode)"
                """
        } else {
            install = """
                $root = \(q(staged.root))
                $old = "$root.old-$PID"
                try { Move-Item -LiteralPath $root -Destination $old -ErrorAction Stop } catch { Log "couldn't move $root aside: $_"; exit 1 }
                try {
                    Move-Item -LiteralPath \(q(staged.newRoot ?? "")) -Destination $root -ErrorAction Stop
                    Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue
                    Log "installed \(staged.version) at $root"
                } catch {
                    Move-Item -LiteralPath $old -Destination $root
                    Log "couldn't move the new version in ($_); kept the old one"
                }
                """
        }
        return """
            # Acro update to \(staged.version): waits for the editor (pid \(pid)) to exit, then installs it.
            function Log($m) { Add-Content -LiteralPath \(q(staged.log)) -Value "$(Get-Date -Format o): $m" }
            Log "waiting for pid \(pid) to exit (update to \(staged.version))"
            Wait-Process -Id \(pid) -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 500
            \(install)
            if (Test-Path -LiteralPath \(q(staged.relaunchFlag))) { Start-Process -FilePath \(executable) }
            Remove-Item -LiteralPath \(q(staged.staging)) -Recurse -Force -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue

            """
    }

    static func shellQuote(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    /// Writes the helper next to the staged update and starts it in the background: it does
    /// nothing until this process exits.
    public static func startHelper(_ staged: StagedEngineUpdate, pid: Int32 = ProcessInfo.processInfo.processIdentifier) throws {
        #if os(Windows)
        let windows = true
        #else
        let windows = false
        #endif
        // The helper lives beside the staging folder (it deletes the folder when it's done).
        let script = URL(fileURLWithPath: staged.staging + (windows ? "-install.ps1" : "-install.sh"))
        try helperScript(staged, pid: pid, windows: windows).write(to: script, atomically: true, encoding: .utf8)
        let process = Process()
        if windows {
            process.executableURL = URL(fileURLWithPath: (ProcessInfo.processInfo.environment["SystemRoot"] ?? "C:\\Windows")
                + "\\System32\\WindowsPowerShell\\v1.0\\powershell.exe")
            process.arguments = ["-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-File", nativePath(script)]
        } else {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/nohup")
            process.arguments = ["/bin/sh", script.path]
        }
        // Not inside the install: the helper moves it.
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { throw EngineUpdateError.install("couldn't start the update helper: \(error.localizedDescription)") }
    }
}
