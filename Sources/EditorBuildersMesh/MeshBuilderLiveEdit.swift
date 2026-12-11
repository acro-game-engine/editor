import EditorCore
import Engine
import Foundation

// Drags in the Mesh Builder (path points, loft sections, profile points): the model follows the
// pointer while the button is down, and the whole drag is one undo step when it ends.
//
// While dragging, the edited build is written to the file without an undo step at most every
// `liveWriteInterval` seconds (so the model reimports and the view and number rows follow);
// `endLiveEdit` then records one step from the contents before the drag to the final ones.

extension MeshBuilderView {
    struct LiveEdit {
        var label: String
        /// The build when the drag began (what undo goes back to).
        var start: MeshBuild
        var current: MeshBuild
        /// The build last written to the file during the drag (nil: none yet).
        var written: MeshBuild?
        var lastWrite: TimeInterval = 0
    }

    /// Seconds between the live writes of a drag (each reimports the model).
    static let liveWriteInterval: TimeInterval = 1.0 / 12

    /// The build as being edited: a drag's current state, else the queued edit's, else the file's.
    var editingBuild: MeshBuild { liveEdit?.current ?? build }

    /// Whether a drag is in progress.
    public var isLiveEditing: Bool { liveEdit != nil }

    /// Starts a drag (ends one still open first).
    func beginLiveEdit(label: String) {
        if liveEdit != nil { endLiveEdit() }
        liveEdit = LiveEdit(label: label, start: build, current: build)
    }

    /// Changes part `name` in the drag's build; the file follows at the next `flushLiveEdit`.
    func liveEditPart(_ name: String, _ change: (inout MeshBuildPart) -> Void) {
        guard var edit = liveEdit, let i = edit.current.parts.firstIndex(where: { $0.name == name }) else { return }
        change(&edit.current.parts[i])
        liveEdit = edit
    }

    /// Writes the drag's build to the file (no undo step) when it changed and the last write was
    /// long enough ago (`force`: now). Call every frame while dragging.
    func flushLiveEdit(force: Bool = false, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard var edit = liveEdit, edit.current != (edit.written ?? edit.start) else { return }
        guard force || now - edit.lastWrite >= Self.liveWriteInterval, let assets = session.assets else { return }
        do {
            _ = try assets.writeMeshBuild(edit.current, to: asset)
        } catch {
            session.log.error("\(edit.label): \(error)")
        }
        edit.written = edit.current
        edit.lastWrite = now
        liveEdit = edit
    }

    /// Ends the drag: its changes become one undo step (applied on the next `refresh`), or the
    /// file goes back to how it was when nothing changed.
    func endLiveEdit() {
        guard let edit = liveEdit else { return }
        liveEdit = nil
        if edit.current != edit.start {
            apply(edit.current, label: edit.label, select: selectedPart, previous: edit.start)
        } else if edit.written != nil {
            _ = try? session.assets?.writeMeshBuild(edit.start, to: asset)
        }
    }

    /// Abandons the drag, putting the file back (Esc).
    func cancelLiveEdit() {
        guard let edit = liveEdit else { return }
        liveEdit = nil
        if edit.written != nil { _ = try? session.assets?.writeMeshBuild(edit.start, to: asset) }
    }
}
