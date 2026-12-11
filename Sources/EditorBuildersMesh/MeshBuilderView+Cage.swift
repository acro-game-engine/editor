import EditorCore
import Engine
import Foundation

// The Mesh Builder's rows for a subdivision cage (MeshBuildCage.swift): levels, weld (when
// mirrored), creases (points a, b and sharpness) and corner points. The points themselves are
// moved with the viewport's handles (MeshBuilderHandles.swift). Each edit is one undo step.

extension MeshBuilderView {
    /// A new cage: a rounded box cage (2 x 2 x 2 grid), its points written out so they can be dragged.
    static func applyCageStarter(to part: inout MeshBuildPart) {
        guard part.shape == .cage else { return }
        part.size = Vec3(0.6, 0.45, 0.6)
        part.from = MeshBuildCageStart(.box, segments: [2, 2, 2])
        part.levels = 2
        part = part.materializingCage()
    }

    func addCageSection(for part: MeshBuildPart) {
        guard part.shape == .cage else { return }
        let name = part.name
        view.addChild(Separator())
        view.addChild(Label("Cage", role: .secondary))
        let points = MeshBuildHandleEdits.cagePoints(of: part) ?? []
        view.addChild(note("\(points.count) points, \((part.faces ?? MeshBuildCage.start(part.from ?? MeshBuildCageStart()).faces).count) faces. "
                           + "Drag the dots in the view (or click one and use the Move gizmo); the lines are the cage, the surface "
                           + "is its smoothed limit."))
        if part.points == nil {
            let write = Button("Write points", name: "meshBuildCageWrite") { [unowned self] in
                updatePart(name, label: "Write Cage Points") { $0 = $0.materializingCage() }
            }
            write.tooltip = "Write the ready-made cage's points and faces into the file (size becomes 1, 1, 1)"
            view.addChild(HStack(spacing: 6, [rowLabel("From \(part.from?.shape.rawValue ?? "box")"), write, Spacer()]))
        }
        let levels = NumberField(value: Double(part.cageLevels), isInteger: true, range: 0...4, step: 1, name: "meshBuildCageLevels")
        levels.tooltip = "Subdivision levels (each makes 4x the faces; 2 is smooth, 0 shows the cage itself)"
        levels.style.grow = 1
        levels.onEditEnded = { [unowned self] start, end in
            guard start != end else { return }
            updatePart(name, label: "Cage Levels") { $0.levels = Int(end.rounded()) == MeshBuildPart.defaultCageLevels ? nil : Int(end.rounded()) }
        }
        view.addChild(HStack(spacing: 6, [rowLabel("Levels"), levels]))
        if part.mirror != nil {
            let weld = Checkbox("Weld to mirror image", isOn: part.weld ?? true, name: "meshBuildCageWeld") { [unowned self] on in
                updatePart(name, label: "Cage Weld") { $0.weld = on ? nil : false }
            }
            weld.tooltip = "Join the cage and its mirror image into one smooth surface at the mirror plane (model one half, seam points on the plane)"
            view.addChild(HStack(spacing: 6, [rowLabel("Weld"), weld, Spacer()]))
        }

        view.addChild(Label("Creases: points a, b and sharpness (0 smooth … 10 sharp for good)", role: .caption))
        for (i, crease) in (part.creases ?? []).enumerated() {
            func field(_ value: Double, integer: Bool, range: ClosedRange<Double>, prefix: String, _ set: @escaping (inout MeshBuildCrease, Double) -> Void) -> NumberField {
                let box = NumberField(value: value, isInteger: integer, range: range, step: integer ? 1 : 0.5, name: "meshBuildCrease.\(i).\(prefix)")
                box.prefix = prefix
                box.style.grow = 1
                box.onEditEnded = { [unowned self] start, end in
                    guard start != end else { return }
                    updatePart(name, label: "Edit Crease") { p in
                        guard var list = p.creases, list.indices.contains(i) else { return }
                        set(&list[i], end)
                        p.creases = list
                    }
                }
                return box
            }
            let last = Double(max(points.count - 1, 0))
            let a = field(Double(crease.a), integer: true, range: 0...last, prefix: "a") { $0.a = Int($1.rounded()) }
            let b = field(Double(crease.b), integer: true, range: 0...last, prefix: "b") { $0.b = Int($1.rounded()) }
            let s = field(Double(crease.sharpness), integer: false, range: 0...10, prefix: "s") { $0.sharpness = Float($1) }
            s.tooltip = "How many levels the edge stays sharp (fractions soften it; 10: always)"
            let remove = Button("Remove", name: "meshBuildCreaseRemove.\(i)") { [unowned self] in
                updatePart(name, label: "Remove Crease") { p in
                    guard var list = p.creases, list.indices.contains(i) else { return }
                    list.remove(at: i)
                    p.creases = list.isEmpty ? nil : list
                }
            }
            view.addChild(HStack(spacing: 4, [a, b, s, remove]))
        }
        let addCrease = Button("Add crease", name: "meshBuildCreaseAdd") { [unowned self] in
            updatePart(name, label: "Add Crease") { p in
                let cage = p.fileCage ?? MeshBuildCage(points: [], faces: [])
                let used = Set((p.creases ?? []).map { min($0.a, $0.b) * 1_000_003 + max($0.a, $0.b) })
                let edge = cage.edges.first { !used.contains($0.0 * 1_000_003 + $0.1) } ?? (0, 1)
                p.creases = (p.creases ?? []) + [MeshBuildCrease(edge.0, edge.1, 2)]
            }
        }
        addCrease.tooltip = "Crease a cage edge (then set its points and sharpness)"

        let corners = part.cornerPoints ?? []
        let cornerField = NumberField(value: 0, isInteger: true, range: 0...Double(max(points.count - 1, 0)), step: 1, name: "meshBuildCornerAdd")
        cornerField.prefix = "point"
        cornerField.tooltip = "A point to keep pointed (a sharp corner)"
        cornerField.onEditEnded = { [unowned self] _, end in
            updatePart(name, label: "Corner Point") { MeshBuildHandleEdits.setCornerPoint(Int(end.rounded()), true, in: &$0) }
        }
        view.addChild(HStack(spacing: 6, [addCrease, Spacer()]))
        view.addChild(HStack(spacing: 6, [rowLabel("Add corner"), cornerField]))
        if !corners.isEmpty {
            var row: [Widget] = [rowLabel("Corners")]
            for c in corners {
                row.append(Button("\(c) ×", name: "meshBuildCornerRemove.\(c)") { [unowned self] in
                    updatePart(name, label: "Corner Point") { MeshBuildHandleEdits.setCornerPoint(c, false, in: &$0) }
                })
            }
            row.append(Spacer())
            let line = HStack(spacing: 4, row)
            line.wraps = true
            view.addChild(line)
        }
    }
}
