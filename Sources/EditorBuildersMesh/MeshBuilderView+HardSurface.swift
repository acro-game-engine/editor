import EditorCore
import Engine
import Foundation

// The Mesh Builder's rows for hard-surface detail (EngineMeshBuild/MeshBuildText.swift,
// MeshBuildDecals.swift): a text part's letters, height, depth and alignment; a decal's letters,
// targets, size, side and mark. A cutter (a `blend` subtract / intersect child of a mesh part)
// uses the Blend row the sculpt children have. Each edit is one undo step.

extension MeshBuilderView {
    /// The text a new text part starts with.
    static let starterText = "TEXT"

    func addHardSurfaceSection(for part: MeshBuildPart) {
        addCutRow(for: part)
        guard part.shape == .text || part.shape == .decal else { return }
        let name = part.name
        view.addChild(Separator())
        view.addChild(Label(part.shape == .text ? "Text" : "Decal", role: .secondary))
        let text = TextField(text: (part.text ?? "").replacingOccurrences(of: "\n", with: "\\n"),
                             placeholder: part.shape == .text ? "Letters (\\n: new line)" : "Letters, or empty for a mark", name: "meshBuildText")
        text.style.grow = 1
        text.tooltip = "The letters (\\n starts a new line)"
        text.onEndEditing = { [unowned self] value in
            let letters = value.replacingOccurrences(of: "\\n", with: "\n")
            updatePart(name, label: "Text") { $0.text = letters.isEmpty ? nil : letters }
        }
        view.addChild(HStack(spacing: 6, [rowLabel("Text"), text]))
        let aligns = MeshBuildTextAlign.allCases
        let align = Dropdown(options: aligns.map { $0.rawValue.capitalized }, selectedIndex: aligns.firstIndex(of: part.align ?? .center) ?? 1,
                             name: "meshBuildTextAlign") { [unowned self] index in
            updatePart(name, label: "Text Align") { $0.align = aligns[index] == .center ? nil : aligns[index] }
        }
        align.tooltip = "How the lines line up"
        view.addChild(HStack(spacing: 6, [rowLabel("Align"), align]))
        if part.shape == .text {
            hardSurfaceNumber("Height (m)", Double(part.height ?? MeshBuildPart.defaultTextHeight), step: 0.01, field: "meshBuildTextHeight",
                              range: 0.001...100, tooltip: "The capital letters' height") { [unowned self] v in
                updatePart(name, label: "Text Height") { $0.height = Float(v) }
            }
            hardSurfaceNumber("Depth (m)", Double(part.depth ?? MeshBuildPart.defaultTextDepth), step: 0.005, field: "meshBuildTextDepth",
                              range: 0...100, tooltip: "How deep the letters are (0: flat)") { [unowned self] v in
                updatePart(name, label: "Text Depth") { $0.depth = Float(v) }
            }
        } else {
            addDecalRows(part)
        }
        let warnings = part.shapeWarnings
        if !warnings.isEmpty { view.addChild(note("⚠ " + warnings.joined(separator: " "))) }
    }

    /// A child of a part with a mesh (outside sculpts) can cut it: None, Subtract or Intersect.
    private func addCutRow(for part: MeshBuildPart) {
        let gathered = build.gatheringSculpts()
        guard gathered.cutOf[part.name] != nil || gathered.sculptOf[part.name] == nil,
              let parent = build.parts.first(where: { $0.name == part.parent }), gathered.sculptOf[parent.name] == nil || gathered.cutOf[parent.name] != nil,
              ![.group, .sculpt, .foliage, .decal].contains(parent.shape), ![.group, .decal, .foliage, .plane].contains(part.shape) else { return }
        let name = part.name
        view.addChild(Separator())
        let options: [MeshBuildBlend?] = [nil, .subtract, .intersect]
        let cut = Dropdown(options: ["None", "Subtract", "Intersect"], selectedIndex: options.firstIndex(of: part.blend == .add ? nil : part.blend) ?? 0,
                           name: "meshBuildCut") { [unowned self] index in
            updatePart(name, label: "Cut") { $0.blend = options[index] }
        }
        cut.tooltip = "Subtract: cut this shape out of \(parent.name) exactly (it isn't drawn); Intersect: keep only where they overlap"
        cut.style.grow = 1
        view.addChild(HStack(spacing: 6, [rowLabel("Cuts \(parent.name)"), cut]))
        if gathered.cutOf[name] != nil {
            view.addChild(note("Cut out of \(parent.name) (outlined in the view when selected); its color and look, if set, paint the cut's walls."))
        }
    }

    private func addDecalRows(_ part: MeshBuildPart) {
        let name = part.name
        let decal = part.decal ?? MeshBuildDecal()
        let on = TextField(text: (part.on ?? []).joined(separator: ", "), placeholder: "Part names, or empty for its parent", name: "meshBuildDecalOn")
        on.style.grow = 1
        on.tooltip = "The parts it lands on (and their copies); empty: its parent"
        on.onEndEditing = { [unowned self] value in
            let names = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            updatePart(name, label: "Decal Targets") { $0.on = names.isEmpty ? nil : names }
        }
        view.addChild(HStack(spacing: 6, [rowLabel("Lands on"), on]))
        let sides = MeshBuildDirection.sides.map(\.0)
        let current = decal.from?.side.flatMap { sides.firstIndex(of: $0.lowercased()) } ?? (decal.from?.vector == nil ? 0 : nil)
        let from = Dropdown(options: sides.map(\.capitalized) + (current == nil ? ["Direction"] : []), selectedIndex: current ?? sides.count,
                            name: "meshBuildDecalFrom") { [unowned self] index in
            guard sides.indices.contains(index) else { return }
            updatePart(name, label: "Decal Side") { p in
                var d = p.decal ?? MeshBuildDecal()
                d.from = index == 0 ? nil : MeshBuildDirection(side: sides[index])
                p.decal = d
            }
        }
        from.tooltip = "The side it is seen from: it lands on the first surface behind its position from there"
        view.addChild(HStack(spacing: 6, [rowLabel("From"), from]))
        let size = decal.size ?? Vec2(0.2, 0.2)
        for (k, title) in ["Width (m)", "Height (m)"].enumerated() {
            hardSurfaceNumber(title, Double(size[k]), step: 0.01, field: "meshBuildDecalSize.\(k)", range: 0.001...100,
                              tooltip: "The decal's size across its projection") { [unowned self] v in
                updatePart(name, label: "Decal Size") { p in
                    var d = p.decal ?? MeshBuildDecal()
                    var s = d.size ?? Vec2(0.2, 0.2)
                    s[k] = Float(v)
                    d.size = s
                    p.decal = d
                }
            }
        }
        let shapes = MeshBuildDecalShape.allCases
        let mark = Dropdown(options: shapes.map { $0.rawValue.capitalized }, selectedIndex: shapes.firstIndex(of: decal.shape ?? .rect) ?? 0,
                            name: "meshBuildDecalShape") { [unowned self] index in
            updatePart(name, label: "Decal Shape") { p in
                var d = p.decal ?? MeshBuildDecal()
                d.shape = shapes[index] == .rect ? nil : shapes[index]
                p.decal = d
            }
        }
        mark.tooltip = "What it draws without text or a texture: a rectangle, a disc or hazard stripes"
        view.addChild(HStack(spacing: 6, [rowLabel("Mark"), mark]))
        hardSurfaceNumber("Angle (°)", Double(decal.angle ?? 0), step: 5, field: "meshBuildDecalAngle", range: -360...360,
                          tooltip: "Turns it about the direction it is seen from") { [unowned self] v in
            updatePart(name, label: "Decal Angle") { p in
                var d = p.decal ?? MeshBuildDecal()
                d.angle = v == 0 ? nil : Float(v)
                p.decal = d
            }
        }
    }

    private func hardSurfaceNumber(_ title: String, _ value: Double, step: Double, field: String, range: ClosedRange<Double>,
                                   tooltip: String, _ commit: @escaping (Double) -> Void) {
        let box = NumberField(value: value, range: range, step: step, name: field)
        box.precision = 3
        box.style.grow = 1
        box.tooltip = tooltip
        box.onEditEnded = { start, end in if start != end { commit(end) } }
        view.addChild(HStack(spacing: 6, [rowLabel(title), box]))
    }
}
