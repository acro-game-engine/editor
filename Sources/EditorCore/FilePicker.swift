import Foundation
#if os(macOS)
import AppKit
import UniformTypeIdentifiers
#endif

/// The platform's "choose files" dialog, where there is one (macOS). Elsewhere callers ask for
/// a path in the UI instead.
@MainActor
package enum FilePicker {
    /// Set while an AI client drives the UI, and without a window: no modal dialog may open,
    /// so callers ask for a path in the UI instead.
    package static var isSuppressed = false

    /// Whether `chooseFiles` can show a native dialog on this platform now.
    package static var isAvailable: Bool {
        #if os(macOS)
        !isSuppressed
        #else
        false
        #endif
    }

    /// Shows a modal dialog for picking files and folders (several at once). Returns nil when
    /// cancelled or when there's no native dialog.
    package static func chooseFiles(title: String, prompt: String) -> [URL]? {
        #if os(macOS)
        let panel = NSOpenPanel()
        panel.title = title
        panel.prompt = prompt
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = true
        return panel.runModal() == .OK && !panel.urls.isEmpty ? panel.urls : nil
        #else
        return nil
        #endif
    }

    /// Shows a modal "save as" dialog starting in `directory` with `name` filled in, limited to
    /// `fileExtension`. Returns nil when cancelled, suppressed (`isSuppressed`) or when there's
    /// no native dialog (callers then pick a default path).
    package static func chooseSaveFile(title: String, prompt: String, name: String, directory: URL?, fileExtension: String) -> URL? {
        #if os(macOS)
        guard isAvailable else { return nil }
        let panel = NSSavePanel()
        panel.title = title
        panel.prompt = prompt
        panel.nameFieldStringValue = name
        if let directory { panel.directoryURL = directory }
        if let type = UTType(filenameExtension: fileExtension) { panel.allowedContentTypes = [type] }
        panel.canCreateDirectories = true
        return panel.runModal() == .OK ? panel.url : nil
        #else
        return nil
        #endif
    }

    /// Shows a modal dialog for picking files with one of `fileExtensions` (several at once).
    /// Returns nil when cancelled, suppressed or when there's no native dialog.
    package static func chooseFiles(title: String, prompt: String, fileExtensions: [String]) -> [URL]? {
        #if os(macOS)
        guard isAvailable else { return nil }
        let panel = NSOpenPanel()
        panel.title = title
        panel.prompt = prompt
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = true
        panel.allowedContentTypes = fileExtensions.compactMap { UTType(filenameExtension: $0) }
        return panel.runModal() == .OK && !panel.urls.isEmpty ? panel.urls : nil
        #else
        return nil
        #endif
    }

    /// Shows a modal dialog for picking one folder (a new one can be made in it). Returns nil
    /// when cancelled, suppressed (`isSuppressed`) or when there's no native dialog.
    package static func chooseFolder(title: String, prompt: String) -> URL? {
        #if os(macOS)
        guard isAvailable else { return nil }
        let panel = NSOpenPanel()
        panel.title = title
        panel.prompt = prompt
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = true
        return panel.runModal() == .OK ? panel.url : nil
        #else
        return nil
        #endif
    }
}
