import EditorCore
import Engine
import Foundation

extension MeshBuildResult {
    /// Reports what `attach`, `repeat.along` / `repeat.on` and `include` worked out.
    mutating func setRelations(_ expansion: MeshBuildExpansion) {
        attached = expansion.attached.isEmpty ? nil : expansion.attached
        patterns = expansion.patterns.isEmpty ? nil : expansion.patterns
        includes = expansion.includeFiles.isEmpty ? nil : expansion.includeFiles
    }
}

extension EditorMeshBuildCommands {
    /// The relative placement keys (the `relations` topic of meshBuild.docs; the notes are in EngineMeshBuild/MeshBuildAttach.swift and MeshBuildInclude.swift).
    static let relationsDoc = """
        Relative placement (worked out on the built meshes each build, so parts follow edits to what they sit on): \
        attach {to (a part; default the parent; "Part.Anchor" for an anchor), from (the side the part comes from: \
        front|back|left|right|top|bottom or [x,y,z], model space; default top), at ([u,v] 0-1 across the target seen \
        from there: [x,y] from front/back, [z,y] from a side, [x,z] from top/bottom; default the middle; \
        or an anchor's name) or near ([x,y,z]: the line passes through it; without from, the closest surface point), \
        align ("normal": turn the part's axis (default "y"; "x","-z"…) to the surface normal; default "none"), offset (m \
        along the normal, negative sinks in), flush (true: the part's own nearest point touches the surface instead of \
        its center)}: position is worked out (rotation too when aligned: rotation then turns the part in the aligned \
        frame, about its own axes). anchors {name: [x,y,z] or {position, normal}} names points in a part's space; mirror \
        and repeat copies keep theirs. Attach is resolved before mirror and repeat, so copies attach mirrored. \
        repeat.along {part (a sweep) or path [[x,y,z],...] (parent space), count or spacing (m), from/to (0-1 of the \
        length), align (true: +X along the path, +Y toward up), up}: copies along a path (rivets on a seam, posts \
        along a curve). repeat.on {part, count or spacing, seed, align ("normal" default), axis, offset, flush, region \
        {min,max} (model space), facing (a side)}: copies spread evenly over a surface (bolts on a plate, stones on a \
        wall). Shape "include" with build "Props/Wheel.meshbuild" (path under Assets or "asset:<id>") draws that file's \
        parts as children named "<part>/<name>", placed by the part's position and rotation and scaled by its size; \
        overrides {name: fields} changes included parts. Results list attached (part, to, position, point, normal), \
        patterns and includes. Example: {"name": "Handle", "shape": "sweep", "parent": "Mug", "path": [[0,0.04,0],\
        [0.035,0,0],[0,-0.04,0]], "radius": 0.007, "attach": {"from": "right", "at": [0.5, 0.55], "offset": -0.003}}, \
        {"name": "Rivet", "shape": "sphere", "size": [0.01,0.01,0.01], "repeat": {"on": {"part": "Panel", "spacing": 0.05, \
        "facing": "front", "flush": true}}}.
        """
}
