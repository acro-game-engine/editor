import Engine
import Foundation

/// `sfx.exportWav`: a `.sfx` sound written as a WAV file (the Sound Builder's Export WAV…).
public enum SoundBuildExportWAVCommand: EditorCommand {
    public struct Arguments: Codable, Equatable, Sendable, SoundBuildTarget {
        public var asset: AssetReference?
        public var path: String?
        /// Where to write: an absolute path, or relative to Assets/ (default next to the sound, "<name>.wav").
        public var file: String?
        /// pcm16 (default) or float32.
        public var format: MusicWAVExportOptions.Format?
        public init(asset: AssetReference? = nil, path: String? = nil, file: String? = nil, format: MusicWAVExportOptions.Format? = nil) {
            self.asset = asset
            self.path = path
            self.file = file
            self.format = format
        }
    }

    public struct Result: Codable, Equatable, Sendable {
        /// The absolute path written, and its path under Assets/ when it is inside the project.
        public var file: String
        public var path: String?
        public var seconds: Double
        public var sampleRate: Int
        public var bytes: Int
    }

    public static let id: CommandID = "sfx.exportWav"
    public static let title = "Export Sound as WAV"
    public static let doc = "Renders a .sfx sound to a mono WAV file, 16-bit (pcm16, default) or 32-bit float (float32), at the sound's sample rate. `file` is an absolute path or relative to Assets/ (default next to the sound with .wav; inside Assets/ it imports as an audio clip)."
    public static let isIdempotent = true
    public static func isAvailable(in session: EditorSession) -> Bool { hasProject(session) }
    public static func unavailableReason(in session: EditorSession) -> String? { noProjectReason }
    public static func run(_ arguments: Arguments, in session: EditorSession) throws -> Result {
        let (id, build) = try session.resolveSoundBuild(arguments, title)
        guard let assets = session.assets else { throw CommandError.failed("\(title): no project is open") }
        let url: URL
        if let file = arguments.file, !file.isEmpty {
            let expanded = (file as NSString).expandingTildeInPath
            url = expanded.hasPrefix("/") ? URL(fileURLWithPath: expanded) : assets.project.url(forAssetPath: file)
        } else {
            let path = assets.path(of: id) ?? "Sound.sfx"
            url = assets.project.url(forAssetPath: (path as NSString).deletingPathExtension + ".wav")
        }
        let samples = build.render()
        let rate = min(max(build.sampleRate, 8000), 192_000)
        let data = WAVWriter.encode(samples, channelCount: 1, sampleRate: rate, encoding: arguments.format == .float32 ? .float32 : .pcm16)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch { throw CommandError.failed("\(title): can't write \(url.path): \(error)") }
        let root = assets.project.url(forAssetPath: "").standardizedFileURL.path
        let prefix = root.hasSuffix("/") ? root : root + "/"
        let full = url.standardizedFileURL.path
        let inside = full.hasPrefix(prefix) ? String(full.dropFirst(prefix.count)) : nil
        if inside != nil { _ = assets.refresh() }
        return Result(file: url.path, path: inside, seconds: (Double(samples.count) / Double(rate) * 1000).rounded() / 1000, sampleRate: rate, bytes: data.count)
    }
}
