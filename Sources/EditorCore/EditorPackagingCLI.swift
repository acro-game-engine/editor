import Engine
import Foundation

// `Editor --cook` and `Editor --build-game`: cooking and exporting without a window.
//
//   Editor --cook <project> [--scenes a.scene,b.scene] [--platform macos|linux|windows|web|ios] [--gpu bc|astc]
//                 [--textures compress|asImported] [--quality fast|normal|high] [--include <path or id>]… [--uncompressed]
//                 [--out <dir>]
//   Editor --build-game <project> [--scenes …] [--config release|debug] [--arch x86_64|arm64] [--docker] [--platform web]
//                       [--gpu bc|astc|all] [--textures …]
//                       [--game <target>] [--out <dir>]
//                       [--platform ios [--target simulator|device] [--bundle-id <id>] [--team <id>] [--identity <name>]
//                        [--profile <file>] [--no-sign] [--run [--simulator <name>] [--device <name>] [--seconds <n>]
//                        [--screenshot <png>] [--shutdown]]]
//                       [--platform android [--format apk|aab|both] [--bundle-id <id>] [--keystore <file>] [--key-alias <alias>]
//                        [--run [--device <serial> | --avd <name>] [--log <spec>] [--seconds <n>] [--screenshot <png>] [--shutdown]]]
//                       [--platform web [--renderer …] [--run [--open browser|android|network] [--device <serial>] [--port <n>]
//                        [--lan] [--seconds <n>]]]
//   Editor --build-server <project> [--arch x86_64|arm64|all] [--platform linux|macos] [--config release|debug]
//                         [--scenes …] [--game <target>] [--out <dir>] [--image]

public enum EditorPackagingCLI {
    public static let usage = """
        Editor --cook <project> [--scenes a.scene,b.scene] [--platform macos|linux|windows|web|ios|android] [--gpu bc|astc]
                      [--textures compress|asImported] [--quality fast|normal|high] [--include <asset path or id>]...
                      [--uncompressed] [--out <dir>]
        Editor --build-game <project> [--scenes ...] [--config release|debug] [--arch x86_64|arm64] [--docker]
                            [--platform linux|web] [--renderer auto|webgpu|webgl2] [--gpu bc|astc|all] [--textures ...]
                            [--game <target>] [--out <dir>] [--no-engine-cache]
        Editor --build-game <project> --platform web [--renderer auto|webgpu|webgl2] [--gpu bc|astc|all] [--config release|debug]
                            [--run [--open browser|android|network] [--device <adb serial>] [--port <n>] [--lan]
                            [--seconds <n>]] [--scenes ...] [--game <target>] [--out <dir>]
        Editor --build-game <project> --platform ios [--target simulator|device] [--config release|debug]
                            [--bundle-id <id>] [--team <id>] [--identity <name or SHA-1>] [--profile <file.mobileprovision>]
                            [--no-sign] [--run [--simulator <name or UDID>] [--device <name>] [--seconds <n>]
                            [--screenshot <file.png>] [--shutdown]] [--scenes ...] [--game <target>] [--out <dir>]
        Editor --build-game <project> --platform android [--format apk|aab|both] [--config release|debug]
                            [--bundle-id <id>] [--keystore <file.jks>] [--key-alias <alias>]
                            [--run [--device <adb serial> | --avd <emulator>] [--log <ENGINE_LOG spec>] [--seconds <n>]
                            [--screenshot <file.png>] [--shutdown]] [--scenes ...] [--game <target>] [--out <dir>]
        Editor --build-server <project> [--arch x86_64|arm64|all] [--platform linux|macos] [--config release|debug]
                              [--scenes ...] [--game <target>] [--out <dir>] [--image]

        --cook writes <out>/<name>.pack and <name>.manifest.json (default out: <project>/Build/<platform>-pack): every
        asset reachable from the scenes (default: Project.json "build.scenes"), textures compressed for the GPU family
        (default: astc for macos, bc otherwise), meshes quantized and compressed (--uncompressed: every blob as it is,
        a version 1 pack that older engines read too). --build-game also builds the game module and Engine (release by default;
        this machine's architecture unless --arch, which macOS accepts either of) into one executable and writes a
        runnable app to <out> (default <project>/Build/<platform>-<arch>, plus -debug for --config debug). On a Mac,
        --platform windows cross-compiles an x86_64 .exe with its DLLs (run the engine's Scripts/windows-cross-setup.sh
        once first; see its docs/WindowsCross.md). The engine is compiled once per engine version, Swift toolchain,
        platform, architecture and configuration into a cache shared by every project (~/Library/Caches/Acro/engine on
        macOS, $XDG_CACHE_HOME/acro/engine on Linux, %LOCALAPPDATA%\\Acro\\engine on Windows; ACRO_ENGINE_CACHE=<dir>
        moves it, =off turns it off); later exports compile only the game. --no-engine-cache builds this export in the
        project's own .build instead. --docker builds a
        Linux game in a Docker container (implies --platform linux; either --arch, from any machine). --platform web
        builds a static web folder (<out>/<name>/, default out <project>/Build/web) with the Swift SDK for WebAssembly
        (see docs/WebInternals.md); serve it with any web server and open it in a browser. --renderer picks the renderer the
        page starts with: auto (default: WebGPU, else WebGL 2), webgpu or webgl2. A web build ships a pack per texture
        family by default (--gpu all: game.bc.pack and game.astc.pack; the page downloads the one the browser's GPU
        samples); --gpu bc or astc ships that family's alone (game.pack). Other platforms ship one family. Project.json's
        build.web sets the defaults (renderer, textureFamilies, open, device, port, lan); the flags win. --run then serves
        the folder (http://localhost:8080, else the next free port; --port) until Ctrl-C (or --seconds) and opens it:
        --open browser (this computer's default browser, the default), android (the USB-connected --device, else the
        only one: adb reverse makes the port its localhost, so WebGPU works) or network (opens nothing: listens on the
        local network and prints its addresses; pages opened that way use WebGL 2, since WebGPU needs localhost or
        HTTPS). --lan also listens on the local network with the other targets.
        --platform ios (a Mac with Xcode) builds <out>/<name>.app for iPhone and iPad (default out
        <project>/Build/ios-simulator or ios-device; ASTC textures): --target simulator (the default, signed ad hoc) or
        device (signed with the keychain's Apple Development identity, or --identity, and the provisioning profile for
        the bundle ID found among Xcode's, or --profile; also <name>.ipa; --no-sign leaves it unsigned). Project.json's
        build.mobile has the bundle ID, display name, version, orientation and icon, build.ios the team and signing;
        --bundle-id, --team, --identity and --profile override them. --run installs and launches the app, printing its
        output: in the Simulator (--simulator, default an iPhone of the newest runtime; booted if needed) or on the
        connected device (--device). It runs until it exits, or --seconds; then --screenshot saves the Simulator's screen,
        the app is stopped and --shutdown shuts down a Simulator this run booted.
        --platform android (macOS or Linux with the Android SDK, NDK, a JDK and the Swift SDK for Android; the error says
        how to install what is missing) builds <out>/<name>.apk (default out <project>/Build/android, android-debug for
        --config debug; arm64-v8a, ASTC textures), signed with the debug keystore, or for release builds with
        build.android.keystore / --keystore (passwords from ACRO_ANDROID_KEYSTORE_PASSWORD and ACRO_ANDROID_KEY_PASSWORD,
        or the macOS keychain). --format aab or both also writes <name>.aab for Google Play (needs bundletool). --run
        installs and launches it with adb and prints its log (logcat for its process): on --device, else the running
        emulator of --avd, else the only connected device, else it starts an emulator (--avd, default the first; no
        window). --log sets the app's ENGINE_LOG (debug.acro.log; input=debug logs each touch). It runs until the app
        exits, or --seconds; then --screenshot saves the screen, the app is stopped and --shutdown shuts down an
        emulator this run started.
        --build-server exports the dedicated server (docs/Server.md): Engine built headless (no window, GPU or audio)
        with the game module and the cooked scenes, for Linux (default; in Docker unless this is a Linux machine of that
        architecture) or macos, one folder per architecture: <out>/linux-<arch>[-debug]-server/<Name>Server/ (default out
        <project>/Build) with the executable, the pack, run.sh, README.txt and a Dockerfile. --arch all builds x86_64 and
        arm64 (the one that isn't this machine's runs emulated: slow the first time). --image also builds each Linux
        folder's Docker image, tagged <name>-server:<amd64|arm64>.
        """

    /// Whether `arguments` (without the program name) ask for cooking or exporting.
    /// `--build-game`'s architecture without `--arch`: this machine's, except Windows from a Mac
    /// (cross-compiled, x86_64 only).
    static func defaultArchitecture(for platform: CookPlatform) -> BuildArchitecture {
        platform == .windows && CookPlatform.current == .macos ? .x86_64 : .current
    }

    public static func handles(_ arguments: [String]) -> Bool {
        arguments.first == "--cook" || arguments.first == "--build-game" || arguments.first == "--build-server"
    }

    /// Runs `--cook` or `--build-game`; returns the exit status.
    @MainActor
    public static func run(_ arguments: [String]) -> Int32 {
        if arguments.first == "--build-server" { return runServer(Array(arguments.dropFirst())) }
        do {
            var rest = arguments[...]
            let mode = rest.popFirst() ?? ""
            guard let projectPath = rest.popFirst(), !projectPath.hasPrefix("-") else { throw CLIError("\(mode) needs a project folder\n\n\(usage)") }
            var scenes: [String]?
            var platform = CookPlatform.current
            var family: TextureFamily?
            var allFamilies = false
            var textures: TextureCookMode?
            var quality: TextureCompressionQuality?
            var include: [String] = []
            var out: String?
            var game: String?
            var configuration = BuildConfiguration.release
            var architecture: BuildArchitecture?
            var useDocker = false
            var uncompressed = false
            var renderer: WebRenderer?
            var iosTarget = IOSExportTarget.simulator
            var bundleID: String?, team: String?, identity: String?, profile: String?
            var sign = true
            var runApp = false
            var simulator: String?, device: String?, screenshot: String?
            var seconds: Double?
            var shutdown = false
            var format: AndroidPackageFormat?
            var avd: String?, keystore: String?, keyAlias: String?, logSpec: String?
            var open: WebOpenTarget?, port: Int?, lan: Bool?
            var engineCache = true
            func value(_ flag: String) throws -> String {
                guard let next = rest.popFirst() else { throw CLIError("\(flag) needs a value") }
                return next
            }
            func parse<T: RawRepresentable>(_ flag: String, _: T.Type) throws -> T where T.RawValue == String, T: CaseIterable {
                let raw = try value(flag)
                guard let parsed = T(rawValue: raw) else {
                    throw CLIError("\(flag): '\(raw)' isn't one of \(T.allCases.map(\.rawValue).joined(separator: ", "))")
                }
                return parsed
            }
            while let flag = rest.popFirst() {
                switch flag {
                case "--scenes": scenes = try value(flag).split(separator: ",").map(String.init)
                case "--platform": platform = try parse(flag, CookPlatform.self)
                case "--config": configuration = try parse(flag, BuildConfiguration.self)
                case "--arch": architecture = try parse(flag, BuildArchitecture.self)
                case "--docker":
                    useDocker = true
                    platform = .linux
                case "--gpu":
                    if rest.first == "all" {
                        rest.removeFirst()
                        allFamilies = true
                    } else {
                        family = try parse(flag, TextureFamily.self)
                    }
                case "--textures": textures = try parse(flag, TextureCookMode.self)
                case "--quality": quality = try parse(flag, TextureCompressionQuality.self)
                case "--include": include.append(try value(flag))
                case "--out": out = try value(flag)
                case "--uncompressed": uncompressed = true
                case "--no-engine-cache": engineCache = false
                case "--game": game = try value(flag)
                case "--renderer": renderer = try parse(flag, WebRenderer.self)
                case "--target": iosTarget = try parse(flag, IOSExportTarget.self)
                case "--bundle-id": bundleID = try value(flag)
                case "--team": team = try value(flag)
                case "--identity": identity = try value(flag)
                case "--profile": profile = try value(flag)
                case "--no-sign": sign = false
                case "--run": runApp = true
                case "--simulator": simulator = try value(flag)
                case "--device": device = try value(flag)
                case "--screenshot": screenshot = try value(flag)
                case "--shutdown": shutdown = true
                case "--format": format = try parse(flag, AndroidPackageFormat.self)
                case "--avd": avd = try value(flag)
                case "--keystore": keystore = try value(flag)
                case "--key-alias": keyAlias = try value(flag)
                case "--log": logSpec = try value(flag)
                case "--open": open = try parse(flag, WebOpenTarget.self)
                case "--lan": lan = true
                case "--port":
                    let raw = try value(flag)
                    guard let number = Int(raw), (0...65535).contains(number) else { throw CLIError("--port: '\(raw)' isn't a port (0 to 65535)") }
                    port = number
                case "--seconds":
                    let raw = try value(flag)
                    guard let number = Double(raw), number > 0 else { throw CLIError("--seconds: '\(raw)' isn't a positive number") }
                    seconds = number
                default: throw CLIError("Unknown option '\(flag)'\n\n\(usage)")
                }
            }
            let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
            let projectURL = URL(fileURLWithPath: projectPath, relativeTo: cwd).standardizedFileURL
            if !platform.isMobile, bundleID != nil { throw CLIError("--bundle-id is for --platform ios or android") }
            if !platform.isMobile, platform != .web, runApp { throw CLIError("--run is for --platform web, ios or android") }
            if platform != .web, open != nil || port != nil || lan != nil { throw CLIError("--open, --port and --lan are for --platform web") }
            if platform == .web, !runApp, open != nil || port != nil || lan != nil || device != nil || seconds != nil {
                throw CLIError("--open, --port, --lan, --device and --seconds need --run")
            }
            if platform == .web, screenshot != nil || shutdown { throw CLIError("--screenshot and --shutdown are for --platform ios or android") }
            if platform != .ios, team != nil || identity != nil || profile != nil || !sign || simulator != nil {
                throw CLIError("--team, --identity, --profile, --no-sign and --simulator are for --platform ios")
            }
            if platform != .android, format != nil || avd != nil || keystore != nil || keyAlias != nil || logSpec != nil {
                throw CLIError("--format, --avd, --keystore, --key-alias and --log are for --platform android")
            }
            if platform == .ios, runApp, iosTarget == .device, !sign { throw CLIError("--run on a device needs a signed app (drop --no-sign)") }
            if platform == .ios, screenshot != nil, iosTarget != .simulator || !runApp { throw CLIError("--screenshot needs --run in the Simulator") }
            if platform == .android, screenshot != nil || seconds != nil || shutdown || logSpec != nil || device != nil, !runApp {
                throw CLIError("--device, --log, --seconds, --screenshot and --shutdown need --run")
            }
            let project = try Project.open(at: projectURL)
            let database = AssetDatabase(project: project)
            database.scan()
            let build = project.settings.build ?? GameBuildSettings()
            if allFamilies && (mode == "--cook" || platform != .web) {
                throw CLIError("--gpu all is for --build-game --platform web (a pack per family); \(mode == "--cook" ? "--cook writes one pack: pass bc or astc" : "other platforms ship one family")")
            }
            // The web ships every family unless one is asked for here (the project's textureFamily is for native builds).
            let target = CookTarget(platform: platform, textureFamily: family ?? (platform == .web ? nil : build.textureFamily))
            let outURL = out.map { URL(fileURLWithPath: $0, relativeTo: cwd).standardizedFileURL }
            let progress: @Sendable (String) -> Void = { print($0) }
            if mode == "--cook" {
                let options = CookOptions(scenes: scenes ?? build.scenes ?? [], include: include + (build.include ?? []), target: target,
                                          textures: textures ?? build.textures ?? .compress, textureQuality: quality,
                                          packName: build.name ?? project.name, compressesBlobs: !uncompressed)
                let folder = outURL ?? project.root.appendingPathComponent(build.output ?? "Build", isDirectory: true)
                    .appendingPathComponent("\(platform.rawValue)-pack", isDirectory: true)
                let report = try AssetCooker.plan(database: database, options: options).run(to: folder)
                for warning in report.warnings { print("warning: \(warning)") }
                print(report.summary)
                print(report.packPath)
            } else {
                var options = try GameExporter.options(for: project, game: game.map { GameModuleSettings(target: $0) }, gameBase: cwd,
                                                       scenes: scenes, output: outURL, target: target,
                                                       configuration: configuration, architecture: platform.isMobile ? .arm64 : architecture ?? Self.defaultArchitecture(for: platform),
                                                       iosTarget: iosTarget)
                if platform == .ios {
                    options.ios?.signs = sign
                    if let bundleID {
                        if let problem = MobileAppMetadata.identifierProblem(bundleID) { throw CLIError("--bundle-id: \(problem)") }
                        options.mobileApp?.identifier = bundleID
                    }
                    if let team { options.ios?.signing.teamID = team }
                    if let identity { options.ios?.signing.signingIdentity = identity }
                    if let profile { options.ios?.signing.provisioningProfile = URL(fileURLWithPath: profile, relativeTo: cwd).standardizedFileURL.path }
                    if let simulator { options.ios?.signing.simulator = simulator }
                    if let device { options.ios?.signing.device = device }
                }
                if platform == .android {
                    if let bundleID {
                        if let problem = AndroidManifest.packageNameProblem(bundleID) { throw CLIError("--bundle-id: \(problem)") }
                        options.mobileApp?.identifier = bundleID
                    }
                    if let format { options.android?.format = format }
                    if runApp, options.android?.format == .aab {
                        print("Note: --run installs an APK, so this export writes both the APK and the AAB")
                        options.android?.format = .both
                    }
                    if let keystore { options.android?.settings.keystore = URL(fileURLWithPath: NSString(string: keystore).expandingTildeInPath, relativeTo: cwd).standardizedFileURL.path }
                    if let keyAlias { options.android?.settings.keyAlias = keyAlias }
                    if let device { options.android?.settings.device = device }
                    if let avd { options.android?.settings.avd = avd }
                }
                if let textures { options.cook.textures = textures }
                options.useDocker = useDocker
                if !engineCache { options.engineCache = false }
                // build.web's are the defaults (GameExporter.options); the flags win.
                if let renderer { options.webRenderer = renderer }
                if platform == .web, let family { options.webTextureFamilies = [family] }
                options.cook.textureQuality = quality
                options.cook.include += include
                let report = try GameExporter.prepare(database: database, options: options).run(progress: progress)
                print(report.outputPath)
                if runApp, let android = options.android, let apk = report.apkPath, let package = report.bundleIdentifier {
                    try runAndroid(apk: URL(fileURLWithPath: apk), package: package, options: android, logSpec: logSpec, seconds: seconds,
                                   screenshot: screenshot.map { URL(fileURLWithPath: $0, relativeTo: cwd).standardizedFileURL }, shutdown: shutdown)
                }
                if runApp, platform == .web {
                    var run = WebRunOptions(settings: build.web)
                    if let open { run.open = open }
                    if let device { run.device = device }
                    if let port { run.port = port }
                    if let lan { run.lan = lan }
                    try runWeb(site: URL(fileURLWithPath: report.outputPath), options: run, seconds: seconds)
                }
                if runApp, let ios = options.ios, let bundleID = report.bundleIdentifier {
                    try runIOS(app: URL(fileURLWithPath: report.outputPath), bundleID: bundleID, options: ios, seconds: seconds,
                               screenshot: screenshot.map { URL(fileURLWithPath: $0, relativeTo: cwd).standardizedFileURL }, shutdown: shutdown)
                }
            }
            return 0
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            return 1
        }
    }

    /// `--build-game --platform ios --run`: installs and launches the app, prints its output until
    /// it exits or `seconds` have passed, then takes the screenshot and stops it.
    static func runIOS(app: URL, bundleID: String, options: IOSExportOptions, seconds: Double?, screenshot: URL?, shutdown: Bool) throws {
        var simulator: IOSSimulatorDevice?
        var bootedHere = false
        let command: [String]
        switch options.target {
        case .simulator:
            guard let device = IOSSimulator.choose(try IOSSimulator.devices(), wanted: options.signing.simulator) else {
                throw CLIError("No iOS Simulator device\(options.signing.simulator.map { " \"\($0)\"" } ?? "") (xcrun simctl list devices)")
            }
            print("Simulator: \(device.title) \(device.udid)")
            bootedHere = try IOSSimulator.boot(device)
            try IOSSimulator.install(app: app, on: device)
            simulator = device
            command = IOSSimulator.launchCommand(bundleID: bundleID, on: device)
        case .device:
            let device = try IOSDevices.choose(try IOSDevices.devices(), wanted: options.signing.device)
            print("Device: \(device.name) \(device.identifier)")
            try IOSDevices.install(app: app, on: device)
            command = IOSDevices.launchCommand(bundleID: bundleID, on: device)
        }
        defer {
            if shutdown, bootedHere, let simulator {
                print("Shutting down \(simulator.title)")
                IOSSimulator.shutdown(simulator)
            }
        }
        print("Launching \(bundleID)")
        let console = try IOSAppConsole(command: command, onLine: { print($0) })
        guard let seconds else {
            console.waitUntilExit()
            return
        }
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline, console.isRunning { Thread.sleep(forTimeInterval: 0.1) }
        let running = console.isRunning
        if let screenshot, let simulator {
            try IOSSimulator.screenshot(simulator, to: screenshot)
            print("Screenshot: \(screenshot.path)")
        }
        if let simulator { IOSSimulator.terminate(bundleID: bundleID, on: simulator) }
        console.stop()
        console.waitUntilExit()
        guard running else { throw CLIError("The app exited before \(Int(seconds)) s") }
    }

    /// `--build-game --platform web --run`: serves the export and opens it, printing the URLs, until
    /// Ctrl-C (or `seconds`); then stops the server (and an Android device's port forwarding).
    static func runWeb(site: URL, options: WebRunOptions, seconds: Double?) throws {
        let session = try WebRun.start(site: site, options: options, progress: { print($0) })
        print("URLs: \(session.urls.joined(separator: " "))")
        let done = DispatchSemaphore(value: 0)
        #if !os(Windows)
        signal(SIGINT, SIG_IGN)
        let interrupt = DispatchSource.makeSignalSource(signal: SIGINT, queue: .global())
        interrupt.setEventHandler { done.signal() }
        interrupt.resume()
        defer {
            interrupt.cancel()
            signal(SIGINT, SIG_DFL)
        }
        #endif
        print(seconds.map { "Serving for \(Int($0)) s" } ?? "Serving until Ctrl-C")
        fflush(nil)  // every output stream: `stdout` is a mutable global that Swift 6 refuses on Linux
        _ = done.wait(timeout: seconds.map { .now() + $0 } ?? .distantFuture)
        session.stop()
        print("Stopped serving \(session.server.localURL)")
    }

    /// `--build-game --platform android --run`: picks the device (or starts an emulator, without a
    /// window), installs and launches the app, prints its log until it exits or `seconds` have
    /// passed, then takes the screenshot and stops it (and with `shutdown` an emulator it started).
    static func runAndroid(apk: URL, package: String, options: AndroidExportOptions, logSpec: String?, seconds: Double?,
                           screenshot: URL?, shutdown: Bool) throws {
        let toolchain = AndroidToolchain.find()
        var started: AndroidDevice?
        let device: AndroidDevice
        if let found = try AndroidDevices.choose(try AndroidDevices.devices(toolchain: toolchain), wanted: options.settings.device,
                                                 avd: options.settings.avd) {
            device = found
        } else {
            let avd = try AndroidDevices.chooseAVD(AndroidDevices.avds(toolchain: toolchain), wanted: options.settings.avd)
            device = try AndroidDevices.boot(avd: avd, headless: true, toolchain: toolchain, progress: { print($0) })
            started = device
        }
        defer {
            if shutdown, let started {
                print("Shutting down \(started.title)")
                AndroidDevices.shutdown(started, toolchain: toolchain)
            }
        }
        print("Device: \(device.title)")
        AndroidDevices.prepare(device, toolchain: toolchain)
        try AndroidDevices.install(apk: apk, on: device, package: package, toolchain: toolchain, progress: { print($0) })
        if let logSpec { AndroidDevices.setLogSpecification(logSpec, on: device, toolchain: toolchain) }
        defer { if logSpec != nil { AndroidDevices.setLogSpecification("", on: device, toolchain: toolchain) } }
        print("Launching \(package)")
        let pid = try AndroidDevices.launch(package: package, on: device, toolchain: toolchain)
        print("Running as pid \(pid)")
        let console = try IOSAppConsole(command: AndroidDevices.logcatCommand(pid: pid, on: device, toolchain: toolchain), onLine: { print($0) })
        defer {
            console.stop()
            console.waitUntilExit()
        }
        let deadline = seconds.map { Date().addingTimeInterval($0) } ?? .distantFuture
        var running = true
        var nextCheck = Date()
        while Date() < deadline {
            if Date() >= nextCheck {
                running = AndroidDevices.pid(of: package, on: device, toolchain: toolchain) == pid
                if !running { break }
                nextCheck = Date().addingTimeInterval(1)
            }
            Thread.sleep(forTimeInterval: 0.1)
        }
        if let screenshot, running {
            try AndroidDevices.screenshot(device, to: screenshot, toolchain: toolchain)
            print("Screenshot: \(screenshot.path)")
        }
        if running { AndroidDevices.stop(package: package, on: device, toolchain: toolchain) }
        if !running {
            guard seconds == nil else { throw CLIError("The app exited before \(Int(seconds!)) s") }
            print("The app exited")
        }
    }

    /// `--build-server <project> ...`; returns the exit status.
    @MainActor
    static func runServer(_ arguments: [String]) -> Int32 {
        do {
            var rest = arguments[...]
            guard let projectPath = rest.popFirst(), !projectPath.hasPrefix("-") else { throw CLIError("--build-server needs a project folder\n\n\(usage)") }
            var request = GameServerExportRequest()
            var game: String?
            var out: String?
            func value(_ flag: String) throws -> String {
                guard let next = rest.popFirst() else { throw CLIError("\(flag) needs a value") }
                return next
            }
            while let flag = rest.popFirst() {
                switch flag {
                case "--arch":
                    let raw = try value(flag)
                    if raw == "all" {
                        request.architectures = [.x86_64, .arm64]
                    } else {
                        guard let arch = BuildArchitecture(rawValue: raw) else { throw CLIError("--arch: '\(raw)' isn't x86_64, arm64 or all") }
                        request.architectures = [arch]
                    }
                case "--platform":
                    let raw = try value(flag)
                    guard let platform = CookPlatform(rawValue: raw), [.linux, .macos].contains(platform) else {
                        throw CLIError("--platform: a server is built for linux or macos, not '\(raw)'")
                    }
                    request.platform = platform
                case "--config":
                    let raw = try value(flag)
                    guard let configuration = BuildConfiguration(rawValue: raw) else { throw CLIError("--config: '\(raw)' isn't release or debug") }
                    request.configuration = configuration
                case "--scenes": request.scenes = try value(flag).split(separator: ",").map(String.init)
                case "--game": game = try value(flag)
                case "--out": out = try value(flag)
                case "--image": request.image = true
                default: throw CLIError("Unknown option '\(flag)'\n\n\(usage)")
                }
            }
            let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
            request.output = out.map { URL(fileURLWithPath: $0, relativeTo: cwd).standardizedFileURL }
            let project = try Project.open(at: URL(fileURLWithPath: projectPath, relativeTo: cwd).standardizedFileURL)
            let database = AssetDatabase(project: project)
            database.scan()
            let progress: @Sendable (String) -> Void = { print($0) }
            var warned = false
            for architecture in request.architectures {
                if let reason = GameServerExport.unbuildableReason(platform: request.platform, architecture: architecture) { throw CLIError(reason) }
                let options = try GameServerExport.options(for: project, request: request, architecture: architecture,
                                                           game: game.map { GameModuleSettings(target: $0) }, gameBase: cwd)
                if !warned {
                    warned = true
                    let scenes = GameServerExport.sceneFiles(for: project, scenes: options.cook.scenes)
                    for warning in GameServerExport.warnings(scenes: scenes, sceneOnly: options.sceneOnly) { print("warning: \(warning)") }
                }
                let exporter = try GameExporter.prepare(database: database, options: options)
                let report = try exporter.run(progress: progress)
                if request.image && request.platform == .linux {
                    let tag = GameServerExport.imageTag(name: options.name, architecture: architecture)
                    print("Building the Docker image \(tag)")
                    let image = GameServerExport.buildImage(folder: URL(fileURLWithPath: report.outputPath), tag: tag, architecture: architecture)
                    guard image.succeeded else { throw CLIError("docker build failed:\n\(image.output)") }
                    print("Image: \(tag)")
                }
                print(report.outputPath)
            }
            return 0
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            return 1
        }
    }

    struct CLIError: Error, CustomStringConvertible {
        var description: String
        init(_ description: String) { self.description = description }
    }
}
