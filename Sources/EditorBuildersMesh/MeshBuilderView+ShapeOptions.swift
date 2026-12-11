import EditorCore
import Engine
import Foundation

// The Mesh Builder's rows for the shape options (MeshBuildCurveOptions.swift,
// MeshBuildProfileOptions.swift): a sweep's up hint and twist; a loft's spine (on/off and its
// points), twist and each section's turn; an extrude's bevel, chamfer and holes; a lathe's angle
// and wall. Number rows; each edit is one undo step.

extension MeshBuilderView {
    func addShapeOptionsSection(for part: MeshBuildPart) {
        switch part.shape {
        case .sweep, .loft, .extrude, .lathe: break
        default: return
        }
        view.addChild(Separator())
        view.addChild(Label("Shape options", role: .secondary))
        let name = part.name
        switch part.shape {
        case .sweep:
            addUpRow(part)
            if case .perPoint(let values) = part.twist {
                view.addChild(note("Twist per path point: " + values.map { String(format: "%g°", $0) }.joined(separator: ", ")
                                   + " (edit in the file, or set one number here)"))
            }
            addOptionNumber("Twist (°)", Double(part.loftTwist ?? 0), step: 5, field: "meshBuildTwist",
                            tooltip: "Turns the section about the path, evenly from start to end (degrees)") { [unowned self] v in
                updatePart(name, label: "Twist") { $0.twist = v == 0 ? nil : .total(Float(v)) }
            }
        case .loft:
            addLoftSpineRows(part)
            addOptionNumber("Twist (°)", Double(part.loftTwist ?? 0), step: 5, field: "meshBuildTwist",
                            tooltip: "A turn about the axis growing from the first section to the last (degrees)") { [unowned self] v in
                updatePart(name, label: "Twist") { $0.twist = v == 0 ? nil : .total(Float(v)) }
            }
            for (i, section) in (part.sections ?? []).enumerated() {
                addOptionNumber("Section \(i + 1) turn", Double(section.rotate ?? 0), step: 5, field: "meshBuildSectionRotate.\(i)",
                                tooltip: "Turns this section about the axis or path (degrees); the skin turns smoothly between sections") {
                    [unowned self] v in
                    updatePart(name, label: "Turn Section") { p in
                        guard var list = p.sections, list.indices.contains(i) else { return }
                        list[i].rotate = v == 0 ? nil : Float(v)
                        p.sections = list
                    }
                }
            }
        case .extrude:
            addExtrudeRows(part)
        case .lathe:
            addOptionNumber("Angle (°)", Double(part.angle ?? 360), step: 5, field: "meshBuildLatheAngle", range: 1...360,
                            tooltip: "How far the profile turns (360: all round; less: a cutaway with capped cut faces)") { [unowned self] v in
                updatePart(name, label: "Lathe Angle") { $0.angle = v >= 360 ? nil : Float(v) }
            }
            addOptionNumber("Wall (m)", Double(part.wall ?? 0), step: 0.002, field: "meshBuildLatheWall", range: 0...100,
                            tooltip: "0: solid; more: a shell that thick inside the profile (cups, pots, bowls, lampshades)") { [unowned self] v in
                updatePart(name, label: "Lathe Wall") { $0.wall = v <= 0 ? nil : Float(v) }
            }
        default: break
        }
    }

    private func addOptionNumber(_ title: String, _ value: Double, step: Double, field: String, range: ClosedRange<Double>? = nil,
                                 tooltip: String, _ commit: @escaping (Double) -> Void) {
        let box = NumberField(value: value, range: range, step: step, name: field)
        box.precision = 3
        box.style.grow = 1
        box.tooltip = tooltip
        box.onEditEnded = { start, end in if start != end { commit(end) } }
        view.addChild(HStack(spacing: 6, [rowLabel(title), box]))
    }

    private func vectorFields(_ value: Vec3, field: String, step: Double, _ commit: @escaping (Int, Float) -> Void) -> [Widget] {
        (0..<3).map { axis in
            let box = NumberField(value: Double(value[axis]), step: step, name: "\(field).\(axis)")
            box.prefix = ["x", "y", "z"][axis]
            box.precision = 3
            box.style.grow = 1
            box.onEditEnded = { start, end in if start != end { commit(axis, Float(end)) } }
            return box
        }
    }

    private func addUpRow(_ part: MeshBuildPart) {
        let name = part.name
        var fields: [Widget] = [rowLabel("Up")]
        fields += vectorFields(part.up ?? .zero, field: "meshBuildUp", step: 0.1) { [unowned self] axis, value in
            updatePart(name, label: "Up") { p in
                var up = p.up ?? .zero
                up[axis] = value
                p.up = up == .zero ? nil : up
            }
        }
        for case let box as NumberField in fields {
            box.tooltip = "Keep the section's up near this direction (0, 0, 0: carried along the path without turning)"
        }
        view.addChild(HStack(spacing: 4, fields))
    }

    private func addLoftSpineRows(_ part: MeshBuildPart) {
        let name = part.name
        let axis = part.axis ?? .y
        let spine = Checkbox("Along a path", isOn: part.path != nil, name: "meshBuildLoftSpine") { [unowned self] on in
            updatePart(name, label: on ? "Loft Path" : "Straight Loft") { p in Self.toggleSpine(on, of: &p) }
        }
        spine.command = MeshBuildEditCommand.id.rawValue
        spine.tooltip = "Bend the loft along a curved path (sections at 0-1 of its length), or keep it straight along \(axis.rawValue.uppercased())"
        view.addChild(HStack(spacing: 6, [rowLabel("Spine"), spine, Spacer()]))
        guard let path = part.path else { return }
        for (i, point) in path.enumerated() {
            let index = Label("\(i + 1)", role: .caption)
            index.style.width = 24
            var fields: [Widget] = [index]
            fields += vectorFields(point, field: "meshBuildLoftPath.\(i)", step: 0.01) { [unowned self] axis, value in
                updatePart(name, label: "Edit Path") { p in
                    guard var path = p.path, path.indices.contains(i) else { return }
                    path[i][axis] = value
                    p.path = path
                }
            }
            let remove = Button("Remove", name: "meshBuildLoftPathRemove.\(i)") { [unowned self] in
                updatePart(name, label: "Remove Path Point") { p in
                    if var path = p.path, path.indices.contains(i), path.count > 2 { path.remove(at: i); p.path = path }
                }
            }
            remove.command = MeshBuildEditCommand.id.rawValue
            remove.isEnabled = path.count > 2
            fields.append(remove)
            view.addChild(HStack(spacing: 4, fields))
        }
        let add = Button("Add Point", name: "meshBuildLoftPathAdd") { [unowned self] in
            updatePart(name, label: "Add Path Point") { p in
                var path = p.path ?? []
                let last = path.last ?? .zero
                path.append(last + (path.count >= 2 ? last - path[path.count - 2] : Vec3(0, 0.2, 0)))
                p.path = path
            }
        }
        add.command = MeshBuildEditCommand.id.rawValue
        view.addChild(HStack(spacing: 6, [add, Spacer()]))
        addUpRow(part)
    }

    /// Turns a loft's spine on (a straight path along its axis through its first and last
    /// section, so the shape doesn't change, with `at` as fractions) or off (back to positions on the axis).
    static func toggleSpine(_ on: Bool, of part: inout MeshBuildPart) {
        let axis = part.axis ?? .y
        guard var sections = part.sections, !sections.isEmpty else { return }
        let alongs = sections.map { $0.at.split(axis).along }
        if on {
            guard part.path == nil else { return }
            let lo = alongs.min() ?? 0, hi = max(alongs.max() ?? 1, lo + 0.01)
            var a = Vec3.zero, b = Vec3.zero
            a[axis.index] = lo
            b[axis.index] = hi
            part.path = [a, (a + b) / 2, b]
            for i in sections.indices { sections[i].at = .along((alongs[i] - lo) / (hi - lo)) }
        } else {
            guard let path = part.path else { return }
            var spineLength: Float = 0
            for i in 1..<max(path.count, 1) { spineLength += length(path[i] - path[i - 1]) }
            let start = path.first.map { $0[axis.index] } ?? 0
            for i in sections.indices { sections[i].at = .along(start + alongs[i] * spineLength) }
            part.path = nil
            part.up = nil
        }
        part.sections = sections
    }

    private func addExtrudeRows(_ part: MeshBuildPart) {
        let name = part.name
        addOptionNumber("Bevel (m)", Double(part.bevel ?? 0), step: 0.002, field: "meshBuildExtrudeBevel", range: 0...100,
                        tooltip: "Round the front and back edges (holes too) by this radius") { [unowned self] v in
            updatePart(name, label: "Bevel") { $0.bevel = v <= 0 ? nil : Float(v) }
        }
        let chamfer = Checkbox("Chamfer", isOn: part.chamfer ?? false, name: "meshBuildExtrudeChamfer") { [unowned self] on in
            updatePart(name, label: "Chamfer") { $0.chamfer = on ? true : nil }
        }
        chamfer.command = MeshBuildEditCommand.id.rawValue
        chamfer.tooltip = "Cut the bevel flat at 45° instead of rounding it"
        view.addChild(HStack(spacing: 6, [rowLabel(""), chamfer, Spacer()]))
        let holes = part.holes ?? []
        for (h, hole) in holes.enumerated() {
            let removeHole = Button("Remove Hole", name: "meshBuildHoleRemove.\(h)") { [unowned self] in
                updatePart(name, label: "Remove Hole") { p in
                    guard var list = p.holes, list.indices.contains(h) else { return }
                    list.remove(at: h)
                    p.holes = list.isEmpty ? nil : list
                }
            }
            removeHole.command = MeshBuildEditCommand.id.rawValue
            view.addChild(HStack(spacing: 6, [Label("Hole \(h + 1): x, y (m)", role: .secondary), Spacer(), removeHole]))
            for (i, point) in hole.enumerated() {
                let index = Label("\(i + 1)", role: .caption)
                index.style.width = 24
                var fields: [Widget] = [index]
                for k in 0..<2 {
                    let box = NumberField(value: Double(point[k]), step: 0.01, name: "meshBuildHole.\(h).\(i).\(k)")
                    box.prefix = k == 0 ? "x" : "y"
                    box.precision = 3
                    box.style.grow = 1
                    box.onEditEnded = { [unowned self] start, end in
                        guard start != end else { return }
                        updatePart(name, label: "Edit Hole") { p in
                            guard var list = p.holes, list.indices.contains(h), list[h].indices.contains(i) else { return }
                            list[h][i][k] = Float(end)
                            p.holes = list
                        }
                    }
                    fields.append(box)
                }
                let remove = Button("Remove", name: "meshBuildHolePointRemove.\(h).\(i)") { [unowned self] in
                    updatePart(name, label: "Remove Hole Point") { p in
                        guard var list = p.holes, list.indices.contains(h), list[h].count > 3, list[h].indices.contains(i) else { return }
                        list[h].remove(at: i)
                        p.holes = list
                    }
                }
                remove.command = MeshBuildEditCommand.id.rawValue
                remove.isEnabled = hole.count > 3
                fields.append(remove)
                view.addChild(HStack(spacing: 4, fields))
            }
            let addPoint = Button("Add Point", name: "meshBuildHolePointAdd.\(h)") { [unowned self] in
                updatePart(name, label: "Add Hole Point") { p in
                    guard var list = p.holes, list.indices.contains(h), let last = list[h].last, let first = list[h].first else { return }
                    list[h].append((last + first) / 2)
                    p.holes = list
                }
            }
            addPoint.command = MeshBuildEditCommand.id.rawValue
            view.addChild(HStack(spacing: 6, [addPoint, Spacer()]))
        }
        let addHole = Button("Add Hole", name: "meshBuildHoleAdd") { [unowned self] in
            updatePart(name, label: "Add Hole") { p in p.holes = (p.holes ?? []) + [Self.starterHole(for: p.profile ?? [])] }
        }
        addHole.command = MeshBuildEditCommand.id.rawValue
        addHole.tooltip = "Cut a square hole through the middle of the outline (edit its corners above)"
        view.addChild(HStack(spacing: 6, [addHole, Spacer()]))
    }

    /// A square a fifth of the outline's size around its middle.
    static func starterHole(for profile: [Vec2]) -> [Vec2] {
        guard !profile.isEmpty else { return [Vec2(-0.05, -0.05), Vec2(0.05, -0.05), Vec2(0.05, 0.05), Vec2(-0.05, 0.05)] }
        let lo = profile.reduce(Vec2(repeating: .infinity)) { pointwiseMin($0, $1) }
        let hi = profile.reduce(Vec2(repeating: -.infinity)) { pointwiseMax($0, $1) }
        let c = (lo + hi) / 2, h = (hi - lo) / 10
        return [c - h, Vec2(c.x + h.x, c.y - h.y), c + h, Vec2(c.x - h.x, c.y + h.y)]
    }
}
