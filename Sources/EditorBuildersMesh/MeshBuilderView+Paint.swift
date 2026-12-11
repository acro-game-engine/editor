import EditorCore
import Engine
import Foundation

// The Mesh Builder's Paint rows (MeshBuildPaint.swift): each stroke of the part's `paint` as a
// colour swatch, mode, strength, and its spot (center, radius) or cage points; Add spot and
// Remove. Strokes made by tools (meshBuild.edit) show and edit here the same way.

extension MeshBuilderView {
    func addPaintSection(for part: MeshBuildPart) {
        guard part.paintable else { return }
        let name = part.name
        let strokes = part.paint ?? []
        view.addChild(Separator())
        view.addChild(Label("Paint", role: .secondary))
        if strokes.isEmpty {
            view.addChild(note("Colour variation without textures: soft spots that redden, darken or tint the surface "
                               + "(cheeks, nostrils, knuckles, blush). Works with every look, skin too."))
        }
        func edit(_ i: Int, _ label: String, _ change: @escaping (inout MeshBuildPaint) -> Void) {
            editPart(name, label: label) { p in
                guard var list = p.paint, list.indices.contains(i) else { return }
                change(&list[i])
                p.paint = list
            }
        }
        let modes = ["Mix", "Multiply"]
        for (i, stroke) in strokes.enumerated() {
            let color = stroke.color ?? Vec3(1, 1, 1)
            let swatch = ColorSwatch(color: UIColor(color.x, color.y, color.z), name: "meshBuildPaint.\(i).color")
            swatch.tooltip = "The colour painted (mix) or multiplied in (multiply), sRGB"
            swatch.onEditEnded = { [unowned self] start, end in
                guard start != end else { return }
                edit(i, "Paint Color") { $0.color = Vec3((end.r * 1000).rounded() / 1000, (end.g * 1000).rounded() / 1000,
                                                         (end.b * 1000).rounded() / 1000) }
            }
            let multiply = MeshBuildPaintMode(stroke.mode ?? "mix") == .multiply
            let mode = Dropdown(options: modes, selectedIndex: multiply ? 1 : 0, name: "meshBuildPaint.\(i).mode") { [unowned self] index in
                edit(i, "Paint Mode") { $0.mode = index == 0 ? nil : "multiply" }
            }
            mode.command = MeshBuildEditCommand.id.rawValue
            mode.tooltip = "Mix: the surface turns toward the colour; multiply: the surface times the colour (the same tint on any tone)"
            let strength = NumberField(value: Double(stroke.strength ?? 1), range: 0...1, step: 0.05, name: "meshBuildPaint.\(i).strength")
            strength.prefix = "strength"
            strength.tooltip = "How much of the colour reaches the surface (0...1)"
            strength.style.grow = 1
            strength.onEditEnded = { [unowned self] start, end in
                guard start != end else { return }
                edit(i, "Paint Strength") { $0.strength = abs(end - 1) < 1e-4 ? nil : Float((end * 100).rounded() / 100) }
            }
            let remove = Button("Remove", name: "meshBuildPaint.\(i).remove") { [unowned self] in
                editPart(name, label: "Remove Paint") { p in
                    guard var list = p.paint, list.indices.contains(i) else { return }
                    list.remove(at: i)
                    p.paint = list.isEmpty ? nil : list
                }
            }
            view.addChild(HStack(spacing: 4, [swatch, mode, strength, remove]))
            if let points = stroke.points, !points.isEmpty {
                view.addChild(Label("  cage points " + points.map(String.init).joined(separator: ", "), role: .caption))
                continue
            }
            let center = stroke.center ?? .zero
            var row: [Widget] = []
            for axis in 0..<3 {
                let field = NumberField(value: Double(center[axis]), step: 0.005, name: "meshBuildPaint.\(i).center.\(axis)")
                field.prefix = ["x", "y", "z"][axis]
                field.tooltip = "The spot's middle, meters in the part's space"
                field.style.grow = 1
                field.onEditEnded = { [unowned self] start, end in
                    guard start != end else { return }
                    edit(i, "Paint Spot") { s in
                        var c = s.center ?? .zero
                        c[axis] = Float((end * 10_000).rounded() / 10_000)
                        s.center = c
                    }
                }
                row.append(field)
            }
            let radius = stroke.radius?.value ?? Vec3(repeating: 0.05)
            let r = NumberField(value: Double(max(radius.x, radius.y, radius.z)), range: 0.001...10, step: 0.005, name: "meshBuildPaint.\(i).radius")
            r.prefix = "r"
            r.tooltip = stroke.radius?.uniform == false
                ? "The spot's reach, meters (an ellipsoid [\(radius.x), \(radius.y), \(radius.z)]: editing scales it)"
                : "The spot's reach, meters"
            r.style.grow = 1
            r.onEditEnded = { [unowned self] start, end in
                guard start != end, start > 0 else { return }
                edit(i, "Paint Radius") { s in
                    let old = s.radius ?? MeshBuildPaintRadius(0.05)
                    let k = Float(end / start)
                    s.radius = old.uniform ? MeshBuildPaintRadius(Float((end * 10_000).rounded() / 10_000)) : MeshBuildPaintRadius(old.value * k)
                }
            }
            row.append(r)
            view.addChild(HStack(spacing: 4, row))
        }
        let add = Button("Add spot", name: "meshBuildPaintAdd") { [unowned self] in
            editPart(name, label: "Add Paint") { p in
                // A soft, slightly red spot on the middle of the part's front (-Z), a fifth of its size.
                let b = p.localBounds
                let size = max(b.halfExtent.x, b.halfExtent.y, b.halfExtent.z) * 0.4
                let front = Vec3(b.center.x, b.center.y, b.center.z - b.halfExtent.z)
                p.paint = (p.paint ?? []) + [MeshBuildPaint(color: Vec3(1, 0.85, 0.85), strength: 0.5, mode: "multiply",
                                                            center: (front * 10_000).rounded(.toNearestOrEven) / 10_000, radius: MeshBuildPaintRadius(max(size, 0.005)))]
            }
        }
        add.tooltip = "A soft spot on the part's front; set its middle and radius (meters, the part's space) and colour"
        view.addChild(HStack(spacing: 6, [add, Spacer()]))
    }
}
