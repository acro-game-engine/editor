import Engine
import Foundation

// `Editor --cook` and `Editor --build-game`: cooking and exporting without a window.
//
//   Editor --cook <project> [--scenes a.scene,b.scene] [--platform macos|linux|windows|web] [--gpu bc|astc]
//                 [--textures compress|asImported] [--quality fast|normal|high] [--include <path or id>]… [--uncompressed]
//                 [--out <dir>]
//   Editor --build-game <project> [--scenes …] [--config release|debug] [--arch x86_64|arm64] [--docker] [--platform web]
//                       [--gpu bc|astc|all] [--textures …]
//                       [--game <target>] [--out <dir>]
//   Editor --build-server <project> [--arch x86_64|arm64|all] [--platform linux|macos] [--config release|debug]
//                         [--scenes …] [--game <target>] [--out <dir>] [--image]

public enum EditorPackagingCLI {
    public static let usage = """
        Editor --cook <project> [--scenes a.scene,b.scene] [--platform macos|linux|windows|web] [--gpu bc|astc]
                      [--textures compress|asImported] [--quality fast|normal|high] [--include <asset path or id>]...
                      [--uncompressed] [--out <dir>]
        Editor --build-game <project> [--scenes ...] [--config release|debug] [--arch x86_64|arm64] [--docker]
                            [--platform linux|web] [--renderer auto|webgpu|webgl2] [--gpu bc|astc|all] [--textures ...]
                            [--game <target>] [--out <dir>]
        Editor --build-server <project> [--arch x86_64|arm64|all] [--platform linux|macos] [--config release|debug]
                              [--scenes ...] [--game <target>] [--out <dir>] [--image]

        --cook writes <out>/<name>.pack and <name>.manifest.json (default out: <project>/Build/<platform>-pack): every
        asset reachable from the scenes (default: Project.json "build.scenes"), textures compressed for the GPU family
        (default: astc for macos, bc otherwise), meshes quantized and compressed (--uncompressed: every blob as it is,
        a version 1 pack that older engines read too). --build-game also builds the game module and Engine (release by default;
        this machine's architecture unless --arch, which macOS accepts either of) into one executable and writes a
        runnable app to <out> (default <project>/Build/<platform>-<arch>, plus -debug for --config debug). --docker builds a
        Linux game in a Docker container (implies --platform linux; either --arch, from any machine). --platform web
        builds a static web folder (<out>/<name>/, default out <project>/Build/web) with the Swift SDK for WebAssembly
        (see docs/wasm-spike.md); serve it with any web server and open it in a browser. --renderer picks the renderer the
        page starts with: auto (default: WebGPU, else WebGL 2), webgpu or webgl2. A web build ships a pack per texture
        family by default (--gpu all: game.bc.pack and game.astc.pack; the page downloads the one the browser's GPU
        samples); --gpu bc or astc ships that family's alone (game.pack). Other platforms ship one family.
        --build-server exports the dedicated server (docs/Server.md): Engine built headless (no window, GPU or audio)
        with the game module and the cooked scenes, for Linux (default; in Docker unless this is a Linux machine of that
        architecture) or macos, one folder per architecture: <out>/linux-<arch>[-debug]-server/<Name>Server/ (default out
        <project>/Build) with the executable, the pack, run.sh, README.txt and a Dockerfile. --arch all builds x86_64 and
        arm64 (the one that isn't this machine's runs emulated: slow the first time). --image also builds each Linux
        folder's Docker image, tagged <name>-server:<amd64|arm64>.
        """

    /// Whether `arguments` (without the program name) ask for cooking or exporting.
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
            var architecture = BuildArchitecture.current
            var useDocker = false
            var uncompressed = false
            var renderer: WebRenderer?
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
                case "--game": game = try value(flag)
                case "--renderer": renderer = try parse(flag, WebRenderer.self)
                default: throw CLIError("Unknown option '\(flag)'\n\n\(usage)")
                }
            }
            let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
            let projectURL = URL(fileURLWithPath: projectPath, relativeTo: cwd).standardizedFileURL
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
                                                       configuration: configuration, architecture: architecture)
                if let textures { options.cook.textures = textures }
                options.useDocker = useDocker
                options.webRenderer = renderer
                if platform == .web, let family { options.webTextureFamilies = [family] }
                options.cook.textureQuality = quality
                options.cook.include += include
                let report = try GameExporter.prepare(database: database, options: options).run(progress: progress)
                print(report.outputPath)
            }
            return 0
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            return 1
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
