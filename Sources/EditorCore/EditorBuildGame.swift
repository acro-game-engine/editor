import Engine
import Foundation

// Build Game (`game.build`, the toolbar's Build Game button with a project open): cooks the
// project's scenes into a pack and exports a standalone game (GameExporter: the game module
// and Engine linked into one release executable, a .app on macOS, a folder with a launcher on
// Linux, a static web folder for Web, an iOS app for the Simulator or devices, an Android APK or App Bundle). The cook plan is taken from the open project's database on the main actor; cooking
// and the release build run on a background thread, their progress lines go to the console
// as they come (drained each frame by `poll`), and the command finishes with the output path.

public enum EditorBuildCommands {
    public static let all: [any EditorCommand.Type] = [GameBuildCommand.self, GameBuildServerCommand.self, GamePlayInBrowserCommand.self,
                                                       GameStopWebServerCommand.self]
}

/// `game.build`'s result.
public struct GameBuildResult: Codable, Equatable, Sendable {
    /// The app (macOS), game folder (Linux) or, for `cookOnly`, the pack.
    public var outputPath: String
    public var packPath: String
    public var cook: CookReport
    /// The executable (nil for `cookOnly`).
    public var executablePath: String?
    public var buildSeconds: Double?
    public var totalSeconds: Double
    public var summary: String
    /// `game.buildServer`: each architecture's server folder (the fields above are the first's).
    public var servers: [GameServerBuildOutput]?
    /// `game.buildServer`: problems worth knowing before the server runs (what replicates,
    /// what characters stand on, whether game code is linked).
    public var warnings: [String]?
    /// `game.build {steam: true}`: the Steam depot layout made after the export (Roadmap 7C).
    public var steam: SteamDepotReport?
    /// iOS and Android: the app's bundle identifier / package name.
    public var bundleIdentifier: String?
    /// iOS: how the app was signed ("ad hoc (Simulator)", the identity and profile, "unsigned");
    /// Android: the key ("debug keystore", "release.jks (upload)").
    public var signing: String?
    /// iOS device builds: the .ipa.
    public var ipaPath: String?
    /// Android: the APK, when one was written.
    public var apkPath: String?
    /// Android: the App Bundle, when one was written.
    public var aabPath: String?
    /// `run: true`: where the app was launched ("iPhone 17 (iOS 27.0)", a device's name,
    /// "acro_phone (emulator-5554)"); its output goes to the console. Web: "this computer's
    /// browser", the Android device's title or "the local network".
    public var runningOn: String?
    /// Web `run: true`: the served game's addresses, http://localhost:<port>/ first, then the
    /// local network's when it listens there.
    public var urls: [String]?
    /// The shared engine build cache: "cached" (only the game was compiled), "building" (the engine's first build
    /// for this platform), "updating" (the engine changed since it was cached), "off"; nil for Docker and cookOnly.
    public var engineCache: String?
}

/// One architecture of a `game.buildServer` export.
public struct GameServerBuildOutput: Codable, Equatable, Sendable {
    public var architecture: BuildArchitecture
    /// The server folder (`<Name>Server/`: executable, pack, run.sh, README.txt, Dockerfile on Linux).
    public var outputPath: String
    public var executablePath: String
    public var executableBytes: Int
    /// The Docker image built from it (`image: true`), e.g. "samplegame-server:arm64".
    public var image: String?
}

public enum GameBuildServerCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// `x86_64`, `arm64`, or both (in that order). Default: this machine's architecture.
        public var architectures: [BuildArchitecture]?
        /// `linux` (the default) or `macos` (a server to test on this Mac).
        public var platform: CookPlatform?
        /// `release` (the default) or `debug`.
        public var configuration: BuildConfiguration?
        /// Scenes to cook, the start scene first. Default: Project.json's `build.scenes`, else the open scene's file.
        public var scenes: [String]?
        /// The folder the per-architecture folders go in, relative to the project folder. Default: `build.output` or `Build`.
        public var output: String?
        /// Also build each Linux folder's Docker image (`<name>-server:<amd64|arm64>`).
        public var image: Bool?

        public init(architectures: [BuildArchitecture]? = nil, platform: CookPlatform? = nil, configuration: BuildConfiguration? = nil,
                    scenes: [String]? = nil, output: String? = nil, image: Bool? = nil) {
            self.architectures = architectures
            self.platform = platform
            self.configuration = configuration
            self.scenes = scenes
            self.output = output
            self.image = image
        }
    }

    public typealias Result = GameBuildResult

    public static let id: CommandID = "game.buildServer"
    public static let title = "Build Server"
    public static let doc = """
        Exports the project's dedicated server (docs/Server.md): the game module and Engine built headless (no window, GPU, \
        audio, Vulkan or X11: runs on a GPU-less Linux machine), linked into one executable that loads the cooked start \
        scene with the module's systems and serves it over UDP at a fixed tick (20 Hz by default), with GET /healthz, JSON \
        logs and a graceful shutdown on SIGTERM. One folder per architecture, <output>/<platform>-<arch>[-debug]-server/<Name>Server/, \
        with the executable, the pack (textures as imported: the server never samples them), run.sh, README.txt and, for \
        Linux, a Dockerfile; `image: true` also runs docker build (tag <name>-server:<amd64|arm64>). Linux is built in a \
        Docker container unless this is a Linux machine of that architecture (Docker must be running; the first build \
        compiles Engine: many minutes, more for the emulated architecture). `architectures` defaults to this machine's; \
        pass ["x86_64", "arm64"] for both. Runs in the background; progress goes to the console. Returns each folder, the \
        pack's contents and `warnings` (scenes with nothing marked Replicated send every entity; scenes without colliders \
        leave --avatars characters floating; a project without game code runs only the engine's play systems).
        """
    public static func isAvailable(in session: EditorSession) -> Bool {
        unavailableReason(in: session) == nil
    }
    public static func unavailableReason(in session: EditorSession) -> String? {
        GameBuildCommand.unavailableReason(in: session)
    }
    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<GameBuildResult> {
        try session.gameExport.startServer(arguments)
    }
}

public enum GameBuildCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// Scenes to cook, the start scene first (paths relative to the project folder or
        /// `Assets/`). Default: Project.json's `build.scenes`, else the open scene's file.
        public var scenes: [String]?
        /// The output folder, relative to the project folder. Default: `build.output` or
        /// `Build`, plus the platform, architecture and configuration ("Build/macos-arm64",
        /// "Build/linux-x86_64-debug").
        public var output: String?
        /// `macos`, `linux`, `windows`, `web`, `ios` or `android`. Default: this machine's. A game can only be built for
        /// this machine's platform (no cross-compiling), for the web (WebAssembly, from any
        /// machine with the Swift SDK for WebAssembly), for iOS (on a Mac with Xcode) or for Android (macOS
        /// or Linux with the Android SDK, NDK and the Swift SDK for Android); `cookOnly` cooks for any.
        public var platform: CookPlatform?
        /// `release` (optimized, the default) or `debug` (unoptimized, with assertions and debug info).
        public var configuration: BuildConfiguration?
        /// `x86_64` or `arm64`. Default: this machine's. macOS builds either; elsewhere only this
        /// machine's, unless `docker`. Ignored for `web`.
        public var architecture: BuildArchitecture?
        /// Build in a Docker container (Linux only): a Linux game from any machine, for either architecture.
        public var docker: Bool?
        /// `bc` or `astc`. Default: `build.textureFamily`, else ASTC on macOS and BC elsewhere. Web
        /// ships a pack of each family by default (the page downloads the one the browser's GPU
        /// samples); naming one here ships that one alone.
        public var textureFamily: TextureFamily?
        /// `compress` (every 8-bit texture block-compressed, the default) or `asImported`.
        public var textures: TextureCookMode?
        /// Only cook the pack (`<output>/<name>.pack` and its manifest), without building the game.
        public var cookOnly: Bool?
        /// Web: the renderer the page starts with, `auto` (the default: WebGPU, else WebGL 2), `webgpu`
        /// or `webgl2` (player.json's `renderer`; players can still switch). Ignored for other platforms.
        public var renderer: WebRenderer?
        /// Then lay out Steam depots (as steam.depots) from this build and the other platforms' exported ones.
        public var steam: Bool?
        /// iOS: `simulator` (the default) or `device`.
        public var iosTarget: IOSExportTarget?
        /// iOS and Android: after exporting, install and launch the app (iOS Simulator: boots
        /// `simulator`; iOS device: the connected `device`; Android: `device`, else the running
        /// emulator of `avd`, else the only connected device, else boots `avd`) with its output in the console.
        /// Web: serve the folder from the editor and open it (`open`, `port`, `lan`).
        public var run: Bool?
        /// iOS: the Simulator device to run in (name or UDID). Default: build.ios.simulator, else
        /// an iPhone of the newest runtime.
        public var simulator: String?
        /// iOS: the connected device to run on (name, UDID or devicectl identifier). Default:
        /// build.ios.device, else the only connected one. Android: an `adb devices` serial; default
        /// build.android.device. Web with `open: android`: the device's adb serial; default build.web.device.
        public var device: String?
        /// iOS devices: false leaves the app unsigned (to sign elsewhere). Default true.
        public var sign: Bool?
        /// Android: `apk` (the default: build.android.format, else apk), `aab` (an App Bundle, for
        /// Google Play) or `both`.
        public var format: AndroidPackageFormat?
        /// Android: the emulator (AVD) `run` starts when no device is connected. Default:
        /// build.android.avd, else the first installed.
        public var avd: String?
        /// Web `run`: where to open the served game: `browser` (this computer's), `android` (a USB-connected
        /// device, `device` or the only one) or `network` (print the local network's addresses). Default:
        /// build.web.open, else browser.
        public var open: WebOpenTarget?
        /// Web `run`: the local server's port (taken: the next free one). Default: build.web.port, else 8080.
        public var port: Int?
        /// Web `run`: also listen on the local network. Default: build.web.lan; `open: network` implies it.
        public var lan: Bool?
        /// false: compile the engine for this export in the project's own `.build` instead of using the shared
        /// engine build cache (the engine's EngineBuildCache.swift). Default true (`ACRO_ENGINE_CACHE=off` also turns it off).
        public var engineCache: Bool?

        public init(scenes: [String]? = nil, output: String? = nil, platform: CookPlatform? = nil,
                    configuration: BuildConfiguration? = nil, architecture: BuildArchitecture? = nil, docker: Bool? = nil,
                    textureFamily: TextureFamily? = nil, textures: TextureCookMode? = nil, cookOnly: Bool? = nil,
                    renderer: WebRenderer? = nil, steam: Bool? = nil, iosTarget: IOSExportTarget? = nil, run: Bool? = nil,
                    simulator: String? = nil, device: String? = nil, sign: Bool? = nil, format: AndroidPackageFormat? = nil,
                    avd: String? = nil, open: WebOpenTarget? = nil, port: Int? = nil, lan: Bool? = nil, engineCache: Bool? = nil) {
            self.engineCache = engineCache
            self.open = open
            self.port = port
            self.lan = lan
            self.format = format
            self.avd = avd
            self.iosTarget = iosTarget
            self.run = run
            self.simulator = simulator
            self.device = device
            self.sign = sign
            self.renderer = renderer
            self.steam = steam
            self.scenes = scenes
            self.output = output
            self.platform = platform
            self.configuration = configuration
            self.architecture = architecture
            self.docker = docker
            self.textureFamily = textureFamily
            self.textures = textures
            self.cookOnly = cookOnly
        }
    }

    public typealias Result = GameBuildResult

    public static let id: CommandID = "game.build"
    public static let title = "Build Game"
    public static let doc = """
        Exports the project as a standalone game: cooks every asset reachable from the scenes into one pack (textures \
        block-compressed for the target GPU family, no source files; a Web build has a pack per family, BC and ASTC, \
        and the page downloads the one the browser's GPU samples, unless `textureFamily` names one), builds the game module (a generated one that only plays the scenes when the project has no game code) and Engine in release and \
        links them into one executable, and lays out a runnable app (macOS: <output>/<Name>.app; Linux: <output>/<Name>/ \
        with run.sh; Web: <output>/<Name>/, a static folder with index.html, the .wasm and the pack, to host on any web \
        server and play in a browser: WebGPU, or WebGL 2 where WebGPU is missing; `renderer` (auto, webgpu or webgl2) picks the one it starts with). Runs in the background (the engine is compiled once per engine version, toolchain, \
        platform, architecture and configuration into a cache shared by every project, minutes; later exports of any project compile only the game, \
        seconds; `engineCache: false` builds in the project's own .build instead); progress and errors go to the console, \
        and the result's `engineCache` says which it was ("cached", "building", "updating" or "off"). Returns the output path, the pack's contents and sizes, and timings. \
        `platform`, `architecture` (x86_64 or arm64) and `configuration` (release or debug) pick what is built; \
        only this machine's platform can be built (macOS builds either architecture, other platforms only their own), \
        except with `docker: true`, which builds a Linux game in a container from any machine for either architecture \
        (Docker must be installed and running; the first build takes many minutes). `platform: web` builds from any machine \
        with the open-source Swift toolchain and its WebAssembly SDK (the error says how to install them); the result \
        reports the .wasm's gzip and brotli sizes. `output` may be any folder. \
        `cookOnly` writes just the pack (for any platform). The output folder is replaced. Projects with runtime.steam on \
        get steam_appid.txt beside the executable (development runs); `steam: true` then lays out Steam depots from \
        this build and the other platforms' exported ones (as steam.depots, which says what it writes). \
        `platform: ios` (a Mac with Xcode) builds <output>/<Name>.app for iPhone and iPad (default output Build/ios-simulator or \
        Build/ios-device): `iosTarget` simulator (the default, signed ad hoc) or device (signed with build.ios's identity and \
        a provisioning profile for build.mobile.identifier, found among Xcode's when not set, plus <Name>.ipa; `sign: false` \
        leaves it unsigned). Project.json's build.mobile sets the identifier, display name, version, build number, \
        orientation, icon and status bar; build.ios the team ID, signing identity, profile, Simulator and device. `run: true` \
        then installs and launches it: in the Simulator (`simulator`, booted and shown if needed) or on the connected \
        `device`; its output goes to the console. \
        `platform: android` (macOS or Linux with the Android SDK, NDK, a JDK and the Swift SDK for Android; the error says \
        how to install what is missing) builds <output>/<Name>.apk (default output Build/android, Build/android-debug), \
        arm64-v8a, ASTC textures, libraries stored and 16 KB-aligned, signed: debug builds with the SDK's debug keystore, \
        release builds with build.android.keystore (passwords from ACRO_ANDROID_KEYSTORE_PASSWORD / ACRO_ANDROID_KEY_PASSWORD \
        or the macOS keychain, never Project.json; without a keystore, the debug one). `format` aab or both also writes \
        <Name>.aab for Google Play (needs bundletool). build.android sets minSdk, targetSdk, versionCode, format, device \
        and avd. `run: true` then installs it with adb and launches it on `device` (an adb serial), else the only connected \
        device, else an emulator (`avd`, started with a window if none runs); its log lines (logcat for its process) go to \
        the console. \
        `platform: web` takes its defaults from Project.json's build.web (renderer, textureFamilies, open, device, port, lan; \
        arguments win) and writes build.mobile.orientation into player.json. `run: true` then serves the folder from this \
        editor (http://localhost:8080, else the next free port; `port`) and opens it: `open` browser (this computer's default \
        browser, the default), android (Chrome on the USB-connected `device`, through adb reverse, so localhost is a secure \
        context and WebGPU works) or network (opens nothing; listens on the local network, as `lan: true` does, and returns \
        its addresses: pages opened from other devices over plain HTTP use WebGL 2). The result's `urls` lists the addresses. \
        One server at a time: the next run replaces it; game.stopWebServer stops it.
        """
    public static func isAvailable(in session: EditorSession) -> Bool {
        unavailableReason(in: session) == nil
    }
    public static func unavailableReason(in session: EditorSession) -> String? {
        if session.project == nil { return "no project is open" }
        if session.gameExport.isBusy { return "a build is already running" }
        if session.batch != nil { return "a batch is open (edit.endBatch first)" }
        return nil
    }
    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<GameBuildResult> {
        try session.gameExport.start(arguments)
    }
}

/// Play in Browser: a debug Web export of the open project, served and opened as Project.json's
/// build.web says (`game.build {platform: web, configuration: debug, run: true}`).
public enum GamePlayInBrowserCommand: EditorDeferredCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        /// `debug` (the default: builds faster) or `release`.
        public var configuration: BuildConfiguration?
        /// Where to open it: `browser`, `android` or `network`. Default: build.web.open, else browser.
        public var open: WebOpenTarget?
        /// `open: android`: the device's adb serial. Default: build.web.device, else the only connected one.
        public var device: String?

        public init(configuration: BuildConfiguration? = nil, open: WebOpenTarget? = nil, device: String? = nil) {
            self.configuration = configuration
            self.open = open
            self.device = device
        }
    }

    public typealias Result = GameBuildResult

    public static let id: CommandID = "game.playInBrowser"
    public static let title = "Play in Browser"
    public static let doc = """
        Builds a debug Web export of the open project (as game.build with platform web, configuration debug and run: true; \
        the first debug web build on this machine compiles the engine for WebAssembly, many minutes, into the engine build \
        cache every project shares; later ones compile only the game) and plays it: the editor serves the \
        folder (http://localhost:8080, else the next free port) and opens it where Project.json's build.web.open says, or \
        `open`: browser (this computer's), android (the USB-connected `device`, through adb reverse; WebGPU works) or network \
        (listens on the local network and returns its addresses; those pages use WebGL 2). build.web's renderer, texture \
        families, port and lan apply. Returns game.build's result with `urls`. The previous server is replaced; \
        game.stopWebServer stops it.
        """
    public static func isAvailable(in session: EditorSession) -> Bool {
        unavailableReason(in: session) == nil
    }
    public static func unavailableReason(in session: EditorSession) -> String? {
        GameBuildCommand.unavailableReason(in: session)
            ?? EditorGameExport.unbuildableReason(platform: .web, architecture: .current)
    }
    public static func start(_ arguments: Arguments, in session: EditorSession) throws -> CommandFuture<GameBuildResult> {
        try session.gameExport.start(GameBuildCommand.Arguments(platform: .web, configuration: arguments.configuration ?? .debug,
                                                                run: true, device: arguments.device, open: arguments.open))
    }
}

/// Stops the editor's web server (Run after export, Play in Browser).
public enum GameStopWebServerCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable {
        public init() {}
    }

    public struct Result: Codable, Equatable, Sendable {
        /// Whether a server was running (and is now stopped).
        public var stopped: Bool
        /// What it served at.
        public var url: String?
    }

    public static let id: CommandID = "game.stopWebServer"
    public static let title = "Stop Web Server"
    public static let doc = """
        Stops the web server the editor started for a Web export (game.build with platform web and run: true, \
        game.playInBrowser), freeing its port; an Android device's adb reverse forwarding is removed. Pages already \
        open keep running until reloaded. Returns whether one was running and its URL.
        """
    public static func unavailableReason(in session: EditorSession) -> String? { nil }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let stopped = session.gameExport.stopWebServer()
        return Result(stopped: stopped != nil, url: stopped?.server.localURL)
    }
}

/// The session's Build Game state: at most one export at a time.
@MainActor
public final class EditorGameExport {
    unowned let session: EditorSession
    /// The last finished build's result.
    public private(set) var lastResult: GameBuildResult?
    /// The last build's error, if it failed.
    public private(set) var lastError: String?
    /// What the Export Game dialog last exported (its starting choice next time).
    public var lastChoice: ExportDialog.Choice?
    /// Called when a build starts or finishes (toolbar refresh).
    public var onChange: (() -> Void)?
    private var job: ExportJob?

    init(session: EditorSession) {
        self.session = session
    }

    public var isBusy: Bool { job != nil }
    /// How far the running export is (nil: none).
    public var progress: JobProgress? { job?.tracker.progress() }

    func start(_ arguments: GameBuildCommand.Arguments) throws -> CommandFuture<GameBuildResult> {
        guard let assets = session.assets, let project = session.project else { throw CommandError.failed("No project is open") }
        let build = project.settings.build ?? GameBuildSettings()
        var scenes = arguments.scenes ?? build.scenes ?? []
        if scenes.isEmpty, let url = session.document.url {
            scenes = [project.assetPath(for: url) ?? url.path]
        }
        guard !scenes.isEmpty else {
            throw CommandError.failed("Nothing to build: save the scene, pass scenes, or set \"build\": {\"scenes\": […]} in Project.json")
        }
        let platform = arguments.platform ?? .current
        let configuration = arguments.configuration ?? .release
        let architecture = arguments.architecture ?? .current
        // The web ships every family unless one is asked for (the project's textureFamily is for native builds).
        let target = CookTarget(platform: platform, textureFamily: arguments.textureFamily ?? (platform == .web ? nil : build.textureFamily))
        let output = arguments.output.map { project.resolve($0) }
        let start = Date()
        let future = CommandFuture<GameBuildResult>()
        let job = ExportJob(tracker: JobTracker(
            title: arguments.cookOnly == true ? "Cooking the game" : "Exporting the game",
            key: "\(arguments.cookOnly == true ? "cook" : "export") \(platform.rawValue) \(architecture.rawValue) \(configuration.rawValue)"
                + "\(arguments.docker == true ? " docker" : "")", project: project.root.path,
            durations: session.jobDurations, start: start))
        assets.waitForAll()  // what the editor is importing now goes in as imported
        if arguments.cookOnly == true {
            var options = CookOptions(scenes: scenes, include: build.include ?? [], target: target,
                                      textures: arguments.textures ?? build.textures ?? .compress, packName: build.name ?? project.name)
            let folder = output ?? project.root.appendingPathComponent(build.output ?? "Build", isDirectory: true)
                .appendingPathComponent("\(target.platform.rawValue)-pack", isDirectory: true)
            guard session.checkFileAccess(folder, GameBuildCommand.title) else { throw CommandError.failed("The output is outside the project folder") }
            options.target = target
            let plan = try AssetCooker.plan(database: assets, options: options)
            session.log.info("Build: cooking \(scenes.joined(separator: ", ")) (\(target.platform.rawValue), \(target.textureFamily.rawValue) textures)")
            run(job, future: future) { progress in
                let report = try plan.run(to: folder, progress: progress)
                return GameBuildResult(outputPath: report.packPath, packPath: report.packPath, cook: report, executablePath: nil,
                                       buildSeconds: nil, totalSeconds: Date().timeIntervalSince(start), summary: report.summary)
            }
        } else {
            let game = session.gameModule.settings
            let docker = arguments.docker ?? false
            if let reason = Self.unbuildableReason(platform: platform, architecture: architecture, docker: docker) {
                throw CommandError.failed(reason)
            }
            let iosTarget = arguments.iosTarget ?? .simulator
            var options = try GameExporter.options(for: project, game: game, gameBase: game != nil ? session.gameModule.baseURL : nil,
                                                   scenes: scenes, output: output, target: target,
                                                   configuration: configuration, architecture: architecture, iosTarget: iosTarget)
            if let textures = arguments.textures { options.cook.textures = textures }
            if platform == .ios {
                options.ios?.signs = arguments.sign ?? true
                if let simulator = arguments.simulator { options.ios?.signing.simulator = simulator }
                if let device = arguments.device { options.ios?.signing.device = device }
            } else if platform == .android {
                if let format = arguments.format { options.android?.format = format }
                if let device = arguments.device { options.android?.settings.device = device }
                if let avd = arguments.avd { options.android?.settings.avd = avd }
                // Running needs an APK.
                if arguments.run == true, options.android?.format == .aab { options.android?.format = .both }
            } else if arguments.run == true, platform != .web {
                throw CommandError.failed("\(GameBuildCommand.title): `run` is for web, iOS and Android builds (platform: web, ios or android)")
            }
            if platform != .web, arguments.open != nil || arguments.port != nil || arguments.lan != nil {
                throw CommandError.failed("\(GameBuildCommand.title): `open`, `port` and `lan` are for web builds (platform: web)")
            }
            if let port = arguments.port, !(0...65535).contains(port) {
                throw CommandError.failed("\(GameBuildCommand.title): `port` must be 0 to 65535")
            }
            let runAndroid = platform == .android && arguments.run == true ? options.android : nil
            let runWeb = platform == .web && arguments.run == true ? Self.webRunOptions(build.web, arguments) : nil
            let runIOS = platform == .ios && arguments.run == true ? options.ios : nil
            if runIOS?.target == .device, arguments.sign == false {
                throw CommandError.failed("\(GameBuildCommand.title): an unsigned app can't run on a device (drop sign: false)")
            }
            options.useDocker = docker
            if arguments.engineCache == false { options.engineCache = false }
            if platform == .web {
                // build.web's are the defaults (GameExporter.options); these win.
                if let renderer = arguments.renderer { options.webRenderer = renderer }
                if let family = arguments.textureFamily { options.webTextureFamilies = [family] }
            }
            guard session.checkFileAccess(options.output, GameBuildCommand.title) else {
                throw CommandError.failed("The output is outside the project folder")
            }
            let exporter = try GameExporter.prepare(database: assets, options: options)
            // Steam depots after the export (Roadmap 7C): planned here, written once the build exists.
            var steamPlan: SteamDepotPlan?
            if arguments.steam == true {
                guard platform != .web, arguments.output == nil else {
                    throw CommandError.failed("\(GameBuildCommand.title): `steam` needs a native build in the default output folder")
                }
                steamPlan = try GameExporter.steamDepotPlan(for: project, configuration: configuration)
                guard steamPlan!.platforms.contains(platform.rawValue) else {
                    throw CommandError.failed("\(GameBuildCommand.title): build.steam.depots has no \(platform.rawValue) depot")
                }
            }
            session.log.info("Build: exporting \(options.name) (\(options.gameTarget), \(platform.rawValue) \(architecture.rawValue) "
                             + "\(configuration.rawValue)\(docker ? ", in Docker" : "")) to \(options.output.path)")
            let appOutput = self.appOutput
            let webServer = self.webServer
            run(job, future: future) { [steamPlan] progress in
                let report = try exporter.run(progress: progress)
                var result = GameBuildResult(outputPath: report.outputPath, packPath: report.packPath, cook: report.cook,
                                             executablePath: report.executablePath, buildSeconds: report.buildSeconds,
                                             totalSeconds: report.totalSeconds, summary: report.summary)
                result.bundleIdentifier = report.bundleIdentifier
                result.engineCache = report.engineCache
                result.signing = report.signing
                result.ipaPath = report.ipaPath
                result.apkPath = report.apkPath
                result.aabPath = report.aabPath
                if let runAndroid, let apk = report.apkPath, let package = report.bundleIdentifier {
                    result.runningOn = try Self.launchAndroid(apk: URL(fileURLWithPath: apk), package: package, options: runAndroid,
                                                              output: appOutput, progress: progress)
                }
                if let runWeb {
                    let running = try webServer.start(site: URL(fileURLWithPath: report.outputPath), options: runWeb, progress: progress)
                    result.runningOn = running.place
                    result.urls = running.urls
                }
                if let runIOS, let bundleID = report.bundleIdentifier {
                    result.runningOn = try Self.launchIOS(app: URL(fileURLWithPath: report.outputPath), bundleID: bundleID, options: runIOS,
                                                          output: appOutput, progress: progress)
                }
                if let steamPlan {
                    let depots = try steamPlan.run()
                    progress("Steam depots: \(depots.appBuildScript) (\(depots.depotScripts.keys.sorted().joined(separator: ", ")))")
                    for warning in depots.warnings { progress("Warning: \(warning)") }
                    result.steam = depots
                }
                return result
            }
        }
        return future
    }

    func startServer(_ arguments: GameBuildServerCommand.Arguments) throws -> CommandFuture<GameBuildResult> {
        guard let assets = session.assets, let project = session.project else { throw CommandError.failed("No project is open") }
        var request = GameServerExportRequest()
        request.platform = arguments.platform ?? .linux
        request.architectures = arguments.architectures.map { Array(Set($0)).sorted { $0.rawValue > $1.rawValue } } ?? [.current]
        if request.architectures.isEmpty { request.architectures = [.current] }
        request.configuration = arguments.configuration ?? .release
        request.image = arguments.image ?? false
        var scenes = arguments.scenes ?? project.settings.build?.scenes ?? []
        if scenes.isEmpty, let url = session.document.url { scenes = [project.assetPath(for: url) ?? url.path] }
        request.scenes = scenes.isEmpty ? nil : scenes
        request.output = arguments.output.map { project.resolve($0) }
        let game = session.gameModule.settings
        var prepared: [(BuildArchitecture, GameExporter)] = []
        for architecture in request.architectures {
            if let reason = GameServerExport.unbuildableReason(platform: request.platform, architecture: architecture) {
                throw CommandError.failed(reason)
            }
            let options = try GameServerExport.options(for: project, request: request, architecture: architecture, game: game,
                                                       gameBase: game != nil ? session.gameModule.baseURL : nil)
            guard session.checkFileAccess(options.output, GameBuildServerCommand.title) else {
                throw CommandError.failed("The output is outside the project folder")
            }
            assets.waitForAll()
            prepared.append((architecture, try GameExporter.prepare(database: assets, options: options)))
        }
        let sceneOnly = prepared.first?.1.options.sceneOnly ?? false
        let warnings = GameServerExport.warnings(scenes: GameServerExport.sceneFiles(for: project, scenes: request.scenes), sceneOnly: sceneOnly)
        for warning in warnings { session.log.warning("Build Server: \(warning)") }
        session.log.info("Build Server: exporting \(prepared.first?.1.options.name ?? "the server") for \(request.platform.rawValue) "
                         + prepared.map(\.0.rawValue).joined(separator: ", "))
        let start = Date()
        let future = CommandFuture<GameBuildResult>()
        let job = ExportJob(tracker: JobTracker(
            title: "Exporting the game server",
            key: "server \(prepared.map(\.0.rawValue).joined(separator: "+"))\(request.image ? " image" : "")", project: project.root.path,
            durations: session.jobDurations, start: start))
        let image = request.image && request.platform == .linux
        let exporters = prepared
        run(job, future: future) { progress in
            var outputs: [GameServerBuildOutput] = []
            var first: GameExportReport?
            for (architecture, exporter) in exporters {
                let report = try exporter.run(progress: progress)
                first = first ?? report
                var output = GameServerBuildOutput(architecture: architecture, outputPath: report.outputPath, executablePath: report.executablePath,
                                                   executableBytes: report.executableBytes)
                if image {
                    let tag = GameServerExport.imageTag(name: exporter.options.name, architecture: architecture)
                    progress("Building the Docker image \(tag)")
                    let built = GameServerExport.buildImage(folder: URL(fileURLWithPath: report.outputPath), tag: tag, architecture: architecture)
                    guard built.succeeded else { throw CommandError.failed("docker build failed: \(built.output.suffix(2000))") }
                    output.image = tag
                }
                outputs.append(output)
            }
            guard let first else { throw CommandError.failed("Nothing was built") }
            let summary = outputs.map { "\($0.architecture.rawValue): \($0.outputPath)\($0.image.map { " (image \($0))" } ?? "")" }.joined(separator: "; ")
            var result = GameBuildResult(outputPath: first.outputPath, packPath: first.packPath, cook: first.cook, executablePath: first.executablePath,
                                         buildSeconds: first.buildSeconds, totalSeconds: Date().timeIntervalSince(start), summary: summary)
            result.servers = outputs
            result.warnings = warnings
            return result
        }
        return future
    }

    /// The running iOS app's output, drained into the console by `poll`.
    let appOutput = IOSAppOutput()
    /// The served web export, replaced by the next web run.
    let webServer = EditorWebServer()

    /// Installs and launches an exported iOS app (in the Simulator, which it boots and shows, or on
    /// a connected device), following its output into `output`. Returns where it runs. Blocks
    /// until the app has launched.
    nonisolated static func launchIOS(app: URL, bundleID: String, options: IOSExportOptions, output: IOSAppOutput,
                                      progress: @escaping @Sendable (String) -> Void) throws -> String {
        let command: [String]
        let place: String
        switch options.target {
        case .simulator:
            guard let device = IOSSimulator.choose(try IOSSimulator.devices(), wanted: options.signing.simulator) else {
                throw CommandError.failed("No iOS Simulator device\(options.signing.simulator.map { " \"\($0)\"" } ?? "") "
                                          + "(Xcode › Settings › Components installs an iOS runtime; xcrun simctl list devices)")
            }
            progress("Booting \(device.title)")
            try IOSSimulator.boot(device, showWindow: true)
            progress("Installing \(app.lastPathComponent) in \(device.title)")
            try IOSSimulator.install(app: app, on: device)
            command = IOSSimulator.launchCommand(bundleID: bundleID, on: device)
            place = device.title
        case .device:
            let device = try IOSDevices.choose(try IOSDevices.devices(), wanted: options.signing.device)
            progress("Installing \(app.lastPathComponent) on \(device.name)")
            try IOSDevices.install(app: app, on: device)
            command = IOSDevices.launchCommand(bundleID: bundleID, on: device)
            place = device.name
        }
        progress("Launching \(bundleID) on \(place); its output follows in the console")
        try output.start(command: command, place: place, label: "iOS")
        return place
    }

    /// Installs and launches an exported Android app on the chosen device, or an emulator (started
    /// with a window when none runs), following its logcat lines into `output`. Returns where it
    /// runs. Blocks until the app has launched.
    nonisolated static func launchAndroid(apk: URL, package: String, options: AndroidExportOptions, output: IOSAppOutput,
                                          progress: @escaping @Sendable (String) -> Void) throws -> String {
        let toolchain = AndroidToolchain.find()
        let device: AndroidDevice
        if let found = try AndroidDevices.choose(try AndroidDevices.devices(toolchain: toolchain), wanted: options.settings.device,
                                                 avd: options.settings.avd) {
            device = found
        } else {
            let avd = try AndroidDevices.chooseAVD(AndroidDevices.avds(toolchain: toolchain), wanted: options.settings.avd)
            device = try AndroidDevices.boot(avd: avd, headless: false, toolchain: toolchain, progress: { progress($0) })
        }
        AndroidDevices.prepare(device, toolchain: toolchain)
        progress("Installing \(apk.lastPathComponent) on \(device.title)")
        try AndroidDevices.install(apk: apk, on: device, package: package, toolchain: toolchain, progress: { progress($0) })
        let pid = try AndroidDevices.launch(package: package, on: device, toolchain: toolchain)
        progress("Launched \(package) on \(device.title) (pid \(pid)); its log follows in the console")
        try output.start(command: AndroidDevices.logcatCommand(pid: pid, on: device, toolchain: toolchain), place: device.title, label: "Android")
        return device.title
    }

    /// How a web `run` serves and opens the export: build.web, with the arguments winning.
    nonisolated static func webRunOptions(_ settings: WebBuildSettings?, _ arguments: GameBuildCommand.Arguments) -> WebRunOptions {
        var options = WebRunOptions(settings: settings)
        if let open = arguments.open { options.open = open }
        if let device = arguments.device { options.device = device }
        if let port = arguments.port { options.port = port }
        if let lan = arguments.lan { options.lan = lan }
        return options
    }

    /// The served web export (Run after export, Play in Browser), if one is running: one at a
    /// time, for as long as the editor runs.
    public var webRun: WebRunSession? { webServer.current }

    /// Stops the web server, if one runs; returns what it served.
    @discardableResult
    public func stopWebServer() -> WebRunSession? {
        guard let stopped = webServer.stop() else { return nil }
        session.log.info("Web: stopped serving \(stopped.server.localURL)")
        onChange?()
        return stopped
    }

    /// Why this machine can't build a game for `platform` / `architecture` (in Docker with `docker`), or nil when it can.
    public static func unbuildableReason(platform: CookPlatform, architecture: BuildArchitecture, docker: Bool = false) -> String? {
        GameExporter.unbuildableReason(platform: platform, architecture: architecture, useDocker: docker)
    }

    private func run(_ job: ExportJob, future: CommandFuture<GameBuildResult>,
                     _ work: @escaping @Sendable (@escaping @Sendable (String) -> Void) throws -> GameBuildResult) {
        job.future = future
        self.job = job
        lastError = nil
        onChange?()
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = job.tracker.observing { Result { try work { job.post($0); job.tracker.setStep($0) } } }
            job.finish(outcome)
        }
    }

    /// Called every frame (`EditorSession.tick`): progress lines to the console, and the result.
    func poll() {
        let label = appOutput.label
        for line in appOutput.take() { session.log.info("\(label): \(line)") }
        guard let job else { return }
        let (lines, outcome) = job.take()
        for line in lines { session.log.info("Build: \(line)") }
        guard let outcome else { return }
        self.job = nil
        switch outcome {
        case .success(let result):
            job.tracker.finish(session.jobDurations)
            lastResult = result
            session.log.info("Build: done: \(result.outputPath)")
            if let urls = result.urls, let first = urls.first {
                session.log.info("Web: playing at \(first)\(urls.count > 1 ? " (network: \(urls.dropFirst().joined(separator: ", ")))" : "") "
                                 + "on \(result.runningOn ?? "this computer"); Stop Web Server (game.stopWebServer) stops it")
            }
            job.future?.resolve(result)
        case .failure(let error):
            let message = "\(error)"
            let lines = message.split(separator: "\n").map(String.init)
            // Compiler output: the error lines, else the end of it.
            let errors = lines.filter { $0.contains("error:") }
            for line in errors.isEmpty ? Array(lines.suffix(30)) : errors { session.log.error("Build: \(line)") }
            lastError = lines.first ?? message
            job.future?.fail(CommandError.failed("Build Game failed: \(lastError ?? message)"))
        }
        onChange?()
    }
}

/// The output of the iOS or Android app the last `run` launched (one at a time: launching another
/// stops following the previous one), collected on a background thread, taken by `poll`.
final class IOSAppOutput: @unchecked Sendable {
    private let lock = NSLock()
    private var lines: [String] = []
    private var console: IOSAppConsole?
    private var currentLabel = "iOS"

    /// What the console lines start with ("iOS", "Android").
    var label: String { lock.withLock { currentLabel } }

    /// Follows the app `command` launches (stopping the previous one).
    func start(command: [String], place: String, label: String) throws {
        lock.withLock { currentLabel = label }
        lock.withLock { console }?.stop()
        let console = try IOSAppConsole(command: command, onLine: { [weak self] line in
            self?.post(line)
        }, onExit: { [weak self] status in
            self?.post("The app on \(place) exited (\(status))")
        })
        lock.withLock { self.console = console }
    }

    /// Stops following the app (the Simulator's console also quits it).
    func stop() { lock.withLock { console }?.stop() }

    var isRunning: Bool { lock.withLock { console }?.isRunning ?? false }

    func post(_ line: String) { lock.withLock { lines.append(line) } }

    func take() -> [String] {
        lock.withLock {
            defer { lines.removeAll() }
            return lines
        }
    }
}

/// The editor's one web server (`WebRunSession`): started on the export's background thread,
/// read and stopped from the main actor.
final class EditorWebServer: @unchecked Sendable {
    private let lock = NSLock()
    private var running: WebRunSession?

    /// The running session, if its server still runs.
    var current: WebRunSession? { lock.withLock { running?.isRunning == true ? running : nil } }

    /// Stops the previous server (freeing its port), then serves `site` as `options` say.
    func start(site: URL, options: WebRunOptions, progress: (String) -> Void) throws -> WebRunSession {
        if let previous = lock.withLock({ () -> WebRunSession? in defer { running = nil }; return running }), previous.isRunning {
            progress("Stopping the previous web server (\(previous.server.localURL))")
            previous.stop()
        }
        let session = try WebRun.start(site: site, options: options, progress: progress)
        lock.withLock { running = session }
        return session
    }

    /// Stops the server; returns it, or nil when none ran.
    func stop() -> WebRunSession? {
        guard let session = lock.withLock({ () -> WebRunSession? in defer { running = nil }; return running }), session.isRunning else { return nil }
        session.stop()
        return session
    }
}

/// One background export: progress lines and the outcome, handed to the main actor by `take`.
private final class ExportJob: @unchecked Sendable {
    let tracker: JobTracker
    private let lock = NSLock()
    private var lines: [String] = []
    private var outcome: Result<GameBuildResult, any Error>?
    /// Main actor only.
    nonisolated(unsafe) var future: CommandFuture<GameBuildResult>?

    init(tracker: JobTracker) { self.tracker = tracker }

    func post(_ line: String) { lock.withLock { lines.append(line) } }
    func finish(_ outcome: Result<GameBuildResult, any Error>) { lock.withLock { self.outcome = outcome } }

    func take() -> ([String], Result<GameBuildResult, any Error>?) {
        lock.withLock {
            defer { lines.removeAll() }
            return (lines, outcome)
        }
    }
}
