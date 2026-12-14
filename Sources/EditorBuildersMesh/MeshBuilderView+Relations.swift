import EditorCore
import Engine
import Foundation

// The Mesh Builder's rows for relative placement and sub-builds (EngineMeshBuild/
// MeshBuildAttach.swift, MeshBuildInclude.swift; the edits are in MeshBuildRelationEdits.swift):
//
// - Attach: a toggle (on: on the parent's top), the target (a part, or "Part.Anchor"), From (a
//   side, the closest point, or a direction), At (u, v sliders across the target as seen, an
//   anchor of the target, or a `near` point), Align (none / normal) with its axis, Offset and
//   Flush, then where the build put it (point, normal) and its warnings. Detach (and turning the
//   toggle off) writes the worked-out position and rotation and removes `attach`.
// - Anchors: each anchor's name (renaming updates the attachments that name it), position and
//   optional normal, with Add (on top of the part), Add on Surface (the next click on the part in
//   the view) and Remove. The view draws them as handles that drag like path points.
// - Include: the Include button opens a picker of the project's other `.meshbuild` files (not
//   the ones that would include this one back); an include part's rows pick the file, open it in
//   the Mesh Builder, and show its overrides (edited by the tools). Included parts are listed
//   under their include part; picking one picks the include part.
// - Repeat Along / On rows in the Mirror and Repeat section.
//
// Each change is one undo step written to the file.

extension MeshBuilderView {
    /// Runs `body` with the project's include loader (so included parts are there).
    func withIncludes<T>(_ body: () -> T) -> T {
        guard MeshBuild.includeLoader == nil, let loader = session.meshBuildIncludeLoader else { return body() }
        return MeshBuild.$includeLoader.withValue(loader, operation: body)
    }

    /// The build written out (includes, relations, copies).
    var relationsExpansion: MeshBuildExpansion { withIncludes { build.expansion() } }

    func addRelationsSection(for part: MeshBuildPart) {
        let expansion = part.attach != nil || build.hasIncludes ? relationsExpansion : nil
        if part.shape == .include { addIncludeRows(part, expansion: expansion) }
        addAttachRows(part, expansion: expansion)
        addAnchorRows(part)
    }

    // MARK: Attach

    private func vectorText(_ v: Vec3) -> String {
        "[" + [v.x, v.y, v.z].map { String(format: "%g", MeshBuildRelationEdits.round($0, 1000)) }.joined(separator: ", ") + "]"
    }

    /// Names a part may attach to: every part drawn (copies and included parts too) but itself,
    /// its children and their copies (they move with it: a loop).
    private func attachTargets(for part: MeshBuildPart, expansion: MeshBuildExpansion?) -> [String] {
        var excluded: Set<String> = [part.name]
        var queue = [part.name]
        while let name = queue.popLast() {
            for child in build.parts where child.parent == name && excluded.insert(child.name).inserted { queue.append(child.name) }
        }
        guard let expansion else { return build.parts.map(\.name).filter { !excluded.contains($0) } }
        return zip(expansion.build.parts, expansion.sources).compactMap { p, source in
            excluded.contains(p.name) || excluded.contains(source) ? nil : p.name
        }
    }

    private func addAttachRows(_ part: MeshBuildPart, expansion: MeshBuildExpansion?) {
        let name = part.name
        view.addChild(Separator())
        view.addChild(Label("Attach", role: .secondary))
        let toggle = Checkbox("Attached to another part's surface", isOn: part.attach != nil, name: "meshBuildAttach") { [unowned self] on in
            if on {
                updatePart(name, label: "Attach Part") { p in
                    var a = MeshBuildAttach()
                    if p.parent.isEmpty { a.to = attachTargets(for: p, expansion: nil).first }
                    p.attach = a
                }
            } else {
                detach(name)
            }
        }
        toggle.command = MeshBuildEditCommand.id.rawValue
        toggle.tooltip = "Place this part on a part's surface (its parent's by default), worked out each build so it follows what it sits on"
        view.addChild(toggle)
        guard let attach = part.attach else { return }
        let names = Set(expansion?.build.parts.map(\.name) ?? build.parts.map(\.name))
        let (targetName, anchor) = MeshBuildRelationEdits.target(of: part, in: names)
        let targetPart = expansion?.build.parts.first { $0.name == targetName } ?? build.parts.first { $0.name == targetName }

        // Target: the parent, a part, or one of a part's anchors.
        let candidates = attachTargets(for: part, expansion: expansion)
        let all = expansion?.build.parts ?? build.parts
        var options = [part.parent.isEmpty ? "Parent (none)" : "Parent (\(part.parent))"] + candidates
        for p in all where candidates.contains(p.name) {
            options += MeshBuildRelationEdits.anchorNames(of: p).map { "\(p.name).\($0)" }
        }
        let usesParent = attach.to.flatMap { $0.isEmpty ? nil : $0 } == nil
        let current = anchor.map { "\(targetName).\($0)" } ?? targetName
        var selected = usesParent && anchor == nil ? 0 : options.firstIndex(of: current)
        if selected == nil {
            options.append(current)
            selected = options.count - 1
        }
        let targetMenu = Dropdown(options: options, selectedIndex: selected ?? 0, name: "meshBuildAttachTo") { [unowned self] index in
            guard options.indices.contains(index) else { return }
            let choice = options[index]
            updatePart(name, label: "Attach Target") { p in
                var a = p.attach ?? MeshBuildAttach()
                if case .anchor = a.at { a.at = nil }
                if index == 0 {
                    a.to = nil
                } else if !candidates.contains(choice), let dot = choice.lastIndex(of: ".") {
                    a.to = String(choice[..<dot])
                    a.at = .anchor(String(choice[choice.index(after: dot)...]))
                } else {
                    a.to = choice
                }
                p.attach = a
            }
        }
        targetMenu.tooltip = "The part whose surface this one sits on, or one of its anchors (Part.Anchor)"
        targetMenu.style.grow = 1
        view.addChild(HStack(spacing: 6, [rowLabel("On"), targetMenu]))

        // At: the surface, or an anchor of the target.
        let targetAnchors = targetPart.map(MeshBuildRelationEdits.anchorNames) ?? []
        if !targetAnchors.isEmpty || anchor != nil {
            var atOptions = ["Surface"] + targetAnchors
            if let anchor, !targetAnchors.contains(anchor) { atOptions.append(anchor) }
            let atMenu = Dropdown(options: atOptions, selectedIndex: anchor.flatMap { atOptions.firstIndex(of: $0) } ?? 0,
                                  name: "meshBuildAttachAnchor") { [unowned self] index in
                updatePart(name, label: "Attach At") { p in
                    guard var a = p.attach else { return }
                    if index == 0 {
                        a.at = nil
                        if let to = a.to, to == "\(targetName).\(anchor ?? "")" { a.to = targetName }
                    } else {
                        a.to = a.to.flatMap { $0.isEmpty ? nil : $0 } == nil && targetName == p.parent ? nil : targetName
                        a.at = .anchor(atOptions[index])
                    }
                    p.attach = a
                }
            }
            atMenu.tooltip = "Sit on a point of the surface, or on one of \(targetName)'s anchors"
            atMenu.style.grow = 1
            view.addChild(HStack(spacing: 6, [rowLabel("At"), atMenu]))
        }
        if anchor == nil { addAttachSurfaceRows(part, attach: attach, expansion: expansion) }

        // Align and its axis.
        let aligned = MeshBuildRelationEdits.isAligned(attach)
        let align = Dropdown(options: ["None", "Normal"], selectedIndex: aligned ? 1 : 0, name: "meshBuildAttachAlign") { [unowned self] index in
            updatePart(name, label: "Attach Align") { $0.attach?.align = index == 1 ? "normal" : nil }
        }
        align.tooltip = "Normal: turn the part so its axis points out of the surface (Rotation then turns it about its own axes)"
        align.style.grow = 1
        var alignRow: [Widget] = [rowLabel("Align"), align]
        if aligned {
            let axes = ["y", "x", "z", "-y", "-x", "-z"]
            let current = (attach.axis ?? "y").lowercased().replacingOccurrences(of: "+", with: "")
            let axis = Dropdown(options: axes.map { $0.uppercased() + " axis" }, selectedIndex: axes.firstIndex(of: current) ?? 0,
                                name: "meshBuildAttachAxis") { [unowned self] index in
                updatePart(name, label: "Attach Axis") { $0.attach?.axis = index == 0 ? nil : axes[index] }
            }
            axis.tooltip = "The part's axis that points along the surface normal"
            alignRow.append(axis)
        }
        view.addChild(HStack(spacing: 6, alignRow))

        let offset = NumberField(value: Double(attach.offset ?? 0), range: -1000...1000, step: 0.005, name: "meshBuildAttachOffset")
        offset.precision = 4
        offset.style.grow = 1
        offset.tooltip = "Meters out along the surface normal (negative sinks the part in)"
        offset.onEditEnded = { [unowned self] start, end in
            guard start != end else { return }
            updatePart(name, label: "Attach Offset") { $0.attach?.offset = end == 0 ? nil : Float(end) }
        }
        let flush = Checkbox("Flush", isOn: attach.flush ?? false, name: "meshBuildAttachFlush") { [unowned self] on in
            updatePart(name, label: "Attach Flush") { $0.attach?.flush = on ? true : nil }
        }
        flush.command = MeshBuildEditCommand.id.rawValue
        flush.tooltip = "Rest the part's own nearest point on the surface instead of its center"
        view.addChild(HStack(spacing: 6, [rowLabel("Offset (m)"), offset, flush]))

        // Where the build put it.
        if let report = expansion?.attached.first(where: { $0.part == name }) {
            view.addChild(note("On \(report.to) at \(vectorText(report.point)), normal \(vectorText(report.normal)) (the model's space); "
                               + "position \(vectorText(report.position)) in the parent's space. Drag it with the Move gizmo to slide it over \(targetName)."))
        }
        let warnings = (expansion?.warnings ?? []).filter { $0.hasPrefix("part '\(name)'") && ($0.contains("attach") || $0.contains("anchor")) }
        if !warnings.isEmpty { view.addChild(note("⚠ " + warnings.joined(separator: " "))) }
        let detachButton = Button("Detach", name: "meshBuildDetach") { [unowned self] in detach(name) }
        detachButton.command = MeshBuildEditCommand.id.rawValue
        detachButton.tooltip = "Keep the part where it is now and stop attaching it (writes its position and rotation)"
        view.addChild(HStack(spacing: 6, [detachButton, Spacer()]))
    }

    /// From and At (u, v or a near point) for an attachment to a surface point.
    private func addAttachSurfaceRows(_ part: MeshBuildPart, attach: MeshBuildAttach, expansion: MeshBuildExpansion?) {
        let name = part.name
        let sides = ["top", "bottom", "front", "back", "left", "right"]
        var fromOptions = sides.map(\.capitalized) + ["Closest point", "Direction"]
        let closest = attach.from == nil && attach.near != nil
        var fromIndex = 0
        var direction = Vec3(0, 1, 0)
        switch attach.from {
        case .named(let side)?:
            if let i = sides.firstIndex(of: side.lowercased()) {
                fromIndex = i
            } else {
                fromOptions.append(side)
                fromIndex = fromOptions.count - 1
            }
            direction = MeshBuildSide.named(side).direction ?? direction
        case .vector(let v)?:
            fromIndex = sides.count + 1
            direction = MeshBuildSide.vector(v).direction ?? direction
        case nil:
            fromIndex = closest ? sides.count : 0
        }
        let report = expansion?.attached.first { $0.part == name }
        let fromMenu = Dropdown(options: fromOptions, selectedIndex: fromIndex, name: "meshBuildAttachFrom") { [unowned self] index in
            updatePart(name, label: "Attach From") { p in
                guard var a = p.attach else { return }
                if index < sides.count {
                    a.from = index == 0 && a.near == nil ? nil : .named(sides[index])
                } else if index == sides.count {
                    a.from = nil
                    a.near = a.near ?? report?.point ?? Vec3(0, 0, 0)
                } else if index == sides.count + 1 {
                    a.from = .vector(direction)
                }
                p.attach = a
            }
        }
        fromMenu.tooltip = "The side the part comes from (the model's space): it sits on the first point of the target seen from there; "
            + "Closest point: the surface point nearest Near"
        fromMenu.style.grow = 1
        view.addChild(HStack(spacing: 6, [rowLabel("From"), fromMenu]))
        if case .vector(let v)? = attach.from {
            view.addChild(HStack(spacing: 4, [rowLabel("Direction")] + vectorRow(v, field: "meshBuildAttachFromVector", step: 0.1) { [unowned self] axis, value in
                updatePart(name, label: "Attach From") { p in
                    guard case .vector(var d)? = p.attach?.from else { return }
                    d[axis] = value
                    p.attach?.from = .vector(d)
                }
            }))
        }
        if let near = attach.near {
            view.addChild(HStack(spacing: 4, [rowLabel("Near")] + vectorRow(near, field: "meshBuildAttachNear", step: 0.01) { [unowned self] axis, value in
                updatePart(name, label: "Attach Near") { p in
                    guard var n = p.attach?.near else { return }
                    n[axis] = value
                    p.attach?.near = n
                }
            }))
            if !closest {
                let use = Button("Use u, v", name: "meshBuildAttachUseFractions") { [unowned self] in
                    updatePart(name, label: "Attach At") { $0.attach?.near = nil }
                }
                use.command = MeshBuildEditCommand.id.rawValue
                use.tooltip = "Place it by fractions across the target instead of through the Near point"
                view.addChild(HStack(spacing: 6, [rowLabel(""), use, Spacer()]))
            }
            return
        }
        var uv = Vec2(0.5, 0.5)
        if case .fractions(let f)? = attach.at { uv = f }
        let axisNames = MeshBuildRelationEdits.acrossAxisNames(direction)
        for k in 0..<2 {
            let caption = Label(String(format: "%.2f", uv[k]), role: .caption, name: "meshBuildAttachAtValue.\(k)")
            let slider = Slider(value: min(max(uv[k], 0), 1), in: 0...1, step: 0, name: "meshBuildAttachAt.\(k)")
            slider.style.grow = 1
            slider.accessibilityLabel = k == 0 ? "At u" : "At v"
            slider.tooltip = "Where across the target as seen from \(fromOptions[fromIndex].lowercased()): 0 to 1 along \(axisNames[k]) (0.5: the middle)"
            var dragging = false
            let commit: (Float) -> Void = { [unowned self] value in
                updatePart(name, label: "Attach At") { p in
                    guard var a = p.attach else { return }
                    var f = Vec2(0.5, 0.5)
                    if case .fractions(let old)? = a.at { f = old }
                    f[k] = MeshBuildRelationEdits.round(value, 1e4)
                    a.at = .fractions(f)
                    p.attach = a
                }
            }
            slider.onEditBegan = { dragging = true }
            slider.onChange = { value in
                caption.text = String(format: "%.2f", value)
                if !dragging { commit(value) }
            }
            slider.onEditEnded = { [unowned slider] in
                dragging = false
                commit(slider.value)
            }
            view.addChild(HStack(spacing: 6, [rowLabel(k == 0 ? "At u (\(axisNames[0]))" : "At v (\(axisNames[1]))"), slider, caption]))
        }
    }

    private func vectorRow(_ value: Vec3, field: String, step: Double, _ commit: @escaping (Int, Float) -> Void) -> [Widget] {
        (0..<3).map { axis in
            let box = NumberField(value: Double(value[axis]), step: step, name: "\(field).\(axis)")
            box.prefix = ["x", "y", "z"][axis]
            box.precision = 3
            box.style.grow = 1
            box.onEditEnded = { start, end in if start != end { commit(axis, Float(end)) } }
            return box
        }
    }

    /// Bakes the part's worked-out place in and removes `attach` (one undo step).
    func detach(_ name: String) {
        guard let part = build.parts.first(where: { $0.name == name }), part.attach != nil else { return }
        let report = relationsExpansion.attached.first { $0.part == name }
        updatePart(name, label: "Detach Part") { $0 = MeshBuildRelationEdits.detached($0, attachment: report) }
    }

    // MARK: Anchors

    private func addAnchorRows(_ part: MeshBuildPart) {
        let name = part.name
        view.addChild(Separator())
        view.addChild(Label("Anchors", role: .secondary))
        let anchors = part.anchors ?? [:]
        for (i, anchorName) in MeshBuildRelationEdits.anchorNames(of: part).enumerated() {
            guard let anchor = anchors[anchorName] else { continue }
            let field = TextField(text: anchorName, placeholder: "Name", name: "meshBuildAnchorName.\(i)")
            field.style.grow = 1
            field.tooltip = "The anchor's name (attachments naming it follow a rename)"
            field.onEndEditing = { [unowned self] value in
                var edited = build
                let new = value.trimmingCharacters(in: .whitespaces)
                guard new != anchorName else { return }
                guard MeshBuildRelationEdits.renameAnchor(anchorName, to: new, of: name, in: &edited) else {
                    session.log.warning("Mesh build: \(name) can't have an anchor named '\(new)' (taken, empty or with a dot)")
                    return
                }
                apply(edited, label: "Rename Anchor", select: name)
            }
            let remove = Button("Remove", name: "meshBuildAnchorRemove.\(i)") { [unowned self] in
                updatePart(name, label: "Remove Anchor") { MeshBuildRelationEdits.removeAnchor(anchorName, from: &$0) }
            }
            remove.command = MeshBuildEditCommand.id.rawValue
            remove.tooltip = "Remove this anchor (attachments naming it then warn)"
            view.addChild(HStack(spacing: 6, [rowLabel("Anchor"), field, remove]))
            view.addChild(HStack(spacing: 4, [rowLabel("Position")] + vectorRow(anchor.position, field: "meshBuildAnchorPosition.\(i)", step: 0.01) {
                [unowned self] axis, value in
                updatePart(name, label: "Move Anchor") { p in
                    guard var a = p.anchors?[anchorName] else { return }
                    a.position[axis] = value
                    p.anchors?[anchorName] = a
                }
            }))
            let hasNormal = Checkbox("Normal", isOn: anchor.normal != nil, name: "meshBuildAnchorHasNormal.\(i)") { [unowned self] on in
                updatePart(name, label: "Anchor Normal") { p in p.anchors?[anchorName]?.normal = on ? Vec3(0, 1, 0) : nil }
            }
            hasNormal.command = MeshBuildEditCommand.id.rawValue
            hasNormal.tooltip = "The direction out of the part here (off: the nearest surface's normal)"
            hasNormal.style.width = 104
            var normalRow: [Widget] = [hasNormal]
            if let normal = anchor.normal {
                normalRow += vectorRow(normal, field: "meshBuildAnchorNormal.\(i)", step: 0.1) { [unowned self] axis, value in
                    updatePart(name, label: "Anchor Normal") { p in
                        guard var n = p.anchors?[anchorName]?.normal else { return }
                        n[axis] = value
                        p.anchors?[anchorName]?.normal = n
                    }
                }
            } else {
                normalRow.append(Spacer())
            }
            view.addChild(HStack(spacing: 4, normalRow))
        }
        let add = Button("Add Anchor", name: "meshBuildAnchorAdd") { [unowned self] in
            updatePart(name, label: "Add Anchor") { p in
                let bounds = p.localBounds
                let top = Vec3(bounds.center.x, bounds.center.y + bounds.halfExtent.y, bounds.center.z)
                MeshBuildRelationEdits.addAnchor(MeshBuildAnchor(position: MeshBuildRelationEdits.tidy(top), normal: Vec3(0, 1, 0)), to: &p)
            }
        }
        add.command = MeshBuildEditCommand.id.rawValue
        add.tooltip = "Add an anchor on top of the part (drag its dot in the view, or edit the numbers)"
        let onSurface = Button("Add on Surface", name: "meshBuildAnchorAddOnSurface") { [unowned self] in
            guard let tool = MeshBuilderWorkspace.of(session)?.handleTool else {
                session.log.warning("Add on Surface needs the Mesh Builder tab's view")
                return
            }
            tool.addsAnchorOnClick.toggle()
        }
        onSurface.command = MeshBuildEditCommand.id.rawValue
        onSurface.tooltip = "Then click the part in the view: an anchor goes where the click lands, facing out of the surface"
        view.addChild(HStack(spacing: 6, [add, onSurface, Spacer()]))
        if anchors.isEmpty {
            view.addChild(note("Anchors name points of this part (its own space) that other parts attach to: \"\(name).Anchor\"."))
        }
    }

    // MARK: Includes

    /// Each `.meshbuild` file of the project (its path under Assets/) and the files its include parts name.
    private func projectIncludes() -> [String: [String]] {
        guard let assets = session.assets else { return [:] }
        var paths: [AssetID: String] = [:]
        for record in assets.allRecords where record.path.lowercased().hasSuffix(".meshbuild") { paths[record.id] = record.path }
        var result: [String: [String]] = [:]
        for (id, path) in paths {
            let named = (assets.meshBuild(of: id)?.parts ?? []).compactMap { $0.shape == .include ? $0.build : nil }
            result[path] = named.compactMap { reference -> String? in
                if reference.hasPrefix(AssetReference.scheme) { return AssetReference(reference).flatMap { paths[$0.asset] } }
                return reference
            }
        }
        // This build as being edited (the file may lag a pending edit).
        if let mine = session.assets?.path(of: asset) {
            result[mine] = build.parts.compactMap { $0.shape == .include ? $0.build : nil }.compactMap { reference in
                reference.hasPrefix(AssetReference.scheme) ? AssetReference(reference).flatMap { paths[$0.asset] } : reference
            }
        }
        return result
    }

    /// The files an include part here may draw (not this one, nor one that includes it).
    var includeChoices: [String] {
        guard let current = session.assets?.path(of: asset) else { return [] }
        return MeshBuildRelationEdits.includeChoices(current: current, includes: projectIncludes())
    }

    /// The Include button, beside the shape buttons: opens the file picker under them.
    func addIncludeButton(to shapes: HStack) {
        let button = Button("Include", name: "meshBuildAdd.include") { [unowned self] in
            includePickerOpen.toggle()
            reload()
        }
        button.command = MeshBuildEditCommand.id.rawValue
        button.tooltip = "Draw another .meshbuild file inside this one (a wheel, a lamp, a bolt modelled once)"
        if includePickerOpen { button.role = .primary }
        shapes.addChild(button)
    }

    /// The include file picker (when open): a file, Add and Cancel.
    func addIncludePicker() {
        guard includePickerOpen else { return }
        let choices = includeChoices
        guard !choices.isEmpty else {
            view.addChild(note("No other .meshbuild file to include (files that include this one are left out: that would loop)."))
            return
        }
        var picked = 0
        let menu = Dropdown(options: choices, selectedIndex: 0, name: "meshBuildIncludePicker") { index in picked = index }
        menu.tooltip = "A .meshbuild file of the project (files that include this one are left out: that would loop)"
        menu.style.grow = 1
        let add = Button("Add", role: .primary, name: "meshBuildIncludeAdd") { [unowned self] in
            guard choices.indices.contains(picked) else { return }
            includePickerOpen = false
            addInclude(choices[picked])
        }
        add.command = MeshBuildEditCommand.id.rawValue
        let cancel = Button("Cancel", name: "meshBuildIncludeCancel") { [unowned self] in
            includePickerOpen = false
            reload()
        }
        view.addChild(HStack(spacing: 6, [menu, add, cancel]))
    }

    /// Adds an include part drawing `path` (under the selected part's parent, at its origin).
    func addInclude(_ path: String) {
        var edited = build
        let base = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        var part = MeshBuildPart(name: edited.uniquePartName(base.isEmpty ? "Include" : base), shape: .include)
        part.build = path
        if let selected = build.parts.first(where: { $0.name == selectedPart }) { part.parent = selected.parent }
        edited.parts.append(part)
        apply(edited, label: "Add Include", select: part.name)
    }

    private func addIncludeRows(_ part: MeshBuildPart, expansion: MeshBuildExpansion?) {
        let name = part.name
        view.addChild(Separator())
        view.addChild(Label("Include", role: .secondary))
        let value = part.build ?? ""
        var choices = includeChoices
        if !value.isEmpty, !choices.contains(value) { choices.append(value) }
        let current = choices.firstIndex(of: value)
        let menu = Dropdown(options: current == nil ? ["(none)"] + choices : choices, selectedIndex: current ?? 0,
                            name: "meshBuildIncludeBuild") { [unowned self] index in
            let list = current == nil ? [""] + choices : choices
            guard list.indices.contains(index), !list[index].isEmpty else { return }
            updatePart(name, label: "Include File") { $0.build = list[index] }
        }
        menu.tooltip = "The .meshbuild file drawn here (files that include this one are left out: that would loop)"
        menu.style.grow = 1
        let open = Button("Open", name: "meshBuildIncludeOpen") { [unowned self] in openIncluded(value) }
        open.command = MeshBuildOpenCommand.id.rawValue
        open.isEnabled = !value.isEmpty
        open.tooltip = "Edit the included file in the Mesh Builder"
        view.addChild(HStack(spacing: 6, [rowLabel("Build"), menu, open]))
        let drawn = expansion?.build.parts.filter { expansion?.source(of: $0.name) == name && $0.name != name }.count ?? 0
        var text = expansion?.includeFiles[name] != nil ? "Draws \(drawn) part\(drawn == 1 ? "" : "s") from \(expansion?.includeFiles[name] ?? value)" : ""
        let overrides = (part.overrides ?? [:]).keys.sorted()
        if !overrides.isEmpty {
            text += (text.isEmpty ? "" : "; ") + "\(overrides.count) override\(overrides.count == 1 ? "" : "s") (\(overrides.joined(separator: ", ")))"
                + ": edit them with meshBuild.edit (updateParts on this part's overrides)"
        }
        text += (text.isEmpty ? "" : ". ") + "Position and rotation place the included model; Size scales it."
        view.addChild(note(text))
        let warnings = (expansion?.warnings ?? []).filter { $0.hasPrefix("include part '\(name)'") }
        if !warnings.isEmpty { view.addChild(note("⚠ " + warnings.joined(separator: " "))) }
    }

    /// Opens an include part's file in the Mesh Builder.
    func openIncluded(_ reference: String) {
        guard let assets = session.assets else { return }
        var id: AssetID?
        if reference.hasPrefix(AssetReference.scheme) {
            id = AssetReference(reference)?.asset
        } else {
            var path = reference.trimmingCharacters(in: .whitespaces)
            if path.hasPrefix("Assets/") { path = String(path.dropFirst("Assets/".count)) }
            id = assets.id(forPath: path) ?? assets.allRecords.first { $0.path.lowercased() == path.lowercased() }?.id
        }
        guard let id else {
            session.log.warning("Mesh build: no .meshbuild file '\(reference)' to open")
            return
        }
        session.run(MeshBuildOpenCommand.self, .init(asset: AssetReference(id)))
    }

    /// The part list with each include part's drawn parts listed under it (each row picks the include part).
    func withIncludedRows(_ names: [String], _ items: [String]) -> ([String], [String]) {
        guard build.hasIncludes else { return (names, items) }
        let expansion = relationsExpansion
        let shapes = Dictionary(expansion.build.parts.map { ($0.name, $0.shape.rawValue) }, uniquingKeysWith: { a, _ in a })
        var byInclude: [String: [String]] = [:]
        for name in expansion.included { if let source = expansion.source(of: name) { byInclude[source, default: []].append(name) } }
        var outNames: [String] = [], outItems: [String] = []
        for (name, item) in zip(names, items) {
            outNames.append(name)
            outItems.append(item)
            guard let drawn = byInclude[name] else { continue }
            let indent = String(item.prefix { $0 == " " })
            for child in drawn {
                let local = child.hasPrefix(name + "/") ? String(child.dropFirst(name.count + 1)) : child
                let depth = local.filter { $0 == "/" }.count + 1
                outNames.append(name)
                outItems.append(indent + String(repeating: "    ", count: depth) + local + "  ·  " + (shapes[child] ?? "") + "  ·  included")
            }
        }
        return (outNames, outItems)
    }

    // MARK: Repeat along / on

    /// Sets the repeat to copies along a path (`along`) or over a surface (`on`).
    static func setPattern(along: Bool, in part: inout MeshBuildPart, build: MeshBuild) {
        var r = part.repetition ?? MeshBuildRepeat(count: 4)
        r.radial = nil
        r.offset = .zero
        let count = max(r.count, 2)
        if along {
            r.on = nil
            let sweep = build.parts.first { ($0.shape == .sweep || ($0.shape == .loft && $0.path != nil)) && $0.name != part.name }
            r.along = r.along ?? (sweep.map { MeshBuildRepeatAlong(part: $0.name, count: count) }
                ?? MeshBuildRepeatAlong(path: [Vec3(-0.5, 0, 0), Vec3(0.5, 0, 0)], straight: true, count: count))
        } else {
            r.along = nil
            let target = part.parent.isEmpty ? build.parts.first { $0.name != part.name && $0.shape != .group }?.name ?? "" : part.parent
            r.on = r.on ?? MeshBuildRepeatOn(part: target, count: count)
        }
        part.repetition = r
    }

    func addRepeatPatternRows(_ part: MeshBuildPart) {
        guard let r = part.repetition else { return }
        let name = part.name
        let others = build.parts.map(\.name).filter { $0 != name }
        if let along = r.along {
            let sweeps = build.parts.filter { ($0.shape == .sweep || ($0.shape == .loft && $0.path != nil)) && $0.name != name }.map(\.name)
            var options = ["Its own points"] + sweeps
            if let p = along.part, !sweeps.contains(p) { options.append(p) }
            let menu = Dropdown(options: options, selectedIndex: along.part.flatMap { options.firstIndex(of: $0) } ?? 0,
                                name: "meshBuildRepeatAlongPart") { [unowned self] index in
                updatePart(name, label: "Repeat Along") { p in
                    guard var a = p.repetition?.along else { return }
                    if index == 0 {
                        a.part = nil
                        a.path = a.path ?? [Vec3(-0.5, 0, 0), Vec3(0.5, 0, 0)]
                    } else {
                        a.part = options[index]
                    }
                    p.repetition?.along = a
                }
            }
            menu.tooltip = "A sweep (or a loft with a path) whose path the copies follow, or points of its own"
            menu.style.grow = 1
            view.addChild(HStack(spacing: 6, [rowLabel("Along"), menu]))
            if along.part == nil {
                view.addChild(note("\((along.path ?? []).count) points of its own, in the parent's space (edit them with meshBuild.edit or in the file)."))
                let closed = Checkbox("Closed", isOn: along.closed ?? false, name: "meshBuildRepeatAlongClosed") { [unowned self] on in
                    updatePart(name, label: "Repeat Along") { $0.repetition?.along?.closed = on ? true : nil }
                }
                let straight = Checkbox("Straight", isOn: along.straight ?? false, name: "meshBuildRepeatAlongStraight") { [unowned self] on in
                    updatePart(name, label: "Repeat Along") { $0.repetition?.along?.straight = on ? true : nil }
                }
                for box in [closed, straight] { box.command = MeshBuildEditCommand.id.rawValue }
                view.addChild(HStack(spacing: 12, [rowLabel(""), closed, straight, Spacer()]))
            }
            addCountOrSpacing(name, count: along.count, spacing: along.spacing) { p, count, spacing in
                p.repetition?.along?.count = count
                p.repetition?.along?.spacing = spacing
            }
            var range: [Widget] = [rowLabel("From / to")]
            for (k, value) in [along.from ?? 0, along.to ?? 1].enumerated() {
                let box = NumberField(value: Double(value), range: 0...1, step: 0.05, name: "meshBuildRepeatAlongRange.\(k)")
                box.prefix = k == 0 ? "from" : "to"
                box.precision = 3
                box.style.grow = 1
                box.tooltip = "Where along the path the copies start and end (fractions of its length)"
                box.onEditEnded = { [unowned self] start, end in
                    guard start != end else { return }
                    updatePart(name, label: "Repeat Along") { p in
                        if k == 0 { p.repetition?.along?.from = end == 0 ? nil : Float(end) } else { p.repetition?.along?.to = end == 1 ? nil : Float(end) }
                    }
                }
                range.append(box)
            }
            view.addChild(HStack(spacing: 4, range))
            let align = Checkbox("Turn with the path", isOn: along.align ?? false, name: "meshBuildRepeatAlongAlign") { [unowned self] on in
                updatePart(name, label: "Repeat Along") { $0.repetition?.along?.align = on ? true : nil }
            }
            align.command = MeshBuildEditCommand.id.rawValue
            align.tooltip = "Each copy's +X runs along the path and its +Y toward up"
            view.addChild(HStack(spacing: 6, [rowLabel("Align"), align, Spacer()]))
        } else if let on = r.on {
            var options = others
            if !options.contains(on.part) { options.append(on.part) }
            let menu = Dropdown(options: options, selectedIndex: options.firstIndex(of: on.part) ?? 0, name: "meshBuildRepeatOnPart") {
                [unowned self] index in updatePart(name, label: "Repeat On") { $0.repetition?.on?.part = options[index] }
            }
            menu.tooltip = "The part whose surface the copies cover"
            menu.style.grow = 1
            view.addChild(HStack(spacing: 6, [rowLabel("On"), menu]))
            addCountOrSpacing(name, count: on.count, spacing: on.spacing) { p, count, spacing in
                p.repetition?.on?.count = count
                p.repetition?.on?.spacing = spacing
            }
            let seed = NumberField(value: Double(on.seed ?? 0), isInteger: true, range: 0...100_000, step: 1, name: "meshBuildRepeatOnSeed")
            seed.tooltip = "Another seed picks other spots"
            seed.style.grow = 1
            seed.onEditEnded = { [unowned self] start, end in
                guard start != end else { return }
                updatePart(name, label: "Repeat On") { $0.repetition?.on?.seed = end == 0 ? nil : Int(end.rounded()) }
            }
            view.addChild(HStack(spacing: 6, [rowLabel("Seed"), seed]))
            let aligned = on.align?.lowercased() != "none"
            let align = Dropdown(options: ["Normal", "None"], selectedIndex: aligned ? 0 : 1, name: "meshBuildRepeatOnAlign") { [unowned self] index in
                updatePart(name, label: "Repeat On") { $0.repetition?.on?.align = index == 1 ? "none" : nil }
            }
            align.tooltip = "Normal: each copy's axis points out of the surface; None: copies keep this part's rotation"
            align.style.grow = 1
            var alignRow: [Widget] = [rowLabel("Align"), align]
            if aligned {
                let axes = ["y", "x", "z", "-y", "-x", "-z"]
                let axis = Dropdown(options: axes.map { $0.uppercased() + " axis" },
                                    selectedIndex: axes.firstIndex(of: (on.axis ?? "y").lowercased()) ?? 0, name: "meshBuildRepeatOnAxis") {
                    [unowned self] index in updatePart(name, label: "Repeat On") { $0.repetition?.on?.axis = index == 0 ? nil : axes[index] }
                }
                alignRow.append(axis)
            }
            view.addChild(HStack(spacing: 6, alignRow))
            let sides = ["Anywhere", "Top", "Bottom", "Front", "Back", "Left", "Right"]
            var facingIndex = 0
            if case .named(let side)? = on.facing { facingIndex = sides.firstIndex(of: side.capitalized) ?? 0 }
            let facing = Dropdown(options: sides, selectedIndex: facingIndex, name: "meshBuildRepeatOnFacing") { [unowned self] index in
                updatePart(name, label: "Repeat On") { $0.repetition?.on?.facing = index == 0 ? nil : .named(sides[index].lowercased()) }
            }
            facing.tooltip = "Only where the surface faces this way (within 60°)"
            facing.style.grow = 1
            view.addChild(HStack(spacing: 6, [rowLabel("Facing"), facing]))
            let offset = NumberField(value: Double(on.offset ?? 0), range: -1000...1000, step: 0.005, name: "meshBuildRepeatOnOffset")
            offset.precision = 4
            offset.style.grow = 1
            offset.tooltip = "Meters out along the surface normal (negative sinks the copies in)"
            offset.onEditEnded = { [unowned self] start, end in
                guard start != end else { return }
                updatePart(name, label: "Repeat On") { $0.repetition?.on?.offset = end == 0 ? nil : Float(end) }
            }
            let flush = Checkbox("Flush", isOn: on.flush ?? false, name: "meshBuildRepeatOnFlush") { [unowned self] value in
                updatePart(name, label: "Repeat On") { $0.repetition?.on?.flush = value ? true : nil }
            }
            flush.command = MeshBuildEditCommand.id.rawValue
            view.addChild(HStack(spacing: 6, [rowLabel("Offset (m)"), offset, flush]))
        }
        let expansion = relationsExpansion
        if let report = expansion.patterns.first(where: { $0.part == name }) {
            view.addChild(note("\(report.count) in all, \(String(format: "%g", MeshBuildRelationEdits.round(report.spacing, 1000))) m apart."))
        }
        let warnings = expansion.warnings.filter { $0.hasPrefix("part '\(name)'") && $0.contains("repeat") }
        if !warnings.isEmpty { view.addChild(note("⚠ " + warnings.joined(separator: " "))) }
    }

    /// A Count / Spacing choice and its number.
    private func addCountOrSpacing(_ name: String, count: Int?, spacing: Float?, _ set: @escaping (inout MeshBuildPart, Int?, Float?) -> Void) {
        let bySpacing = spacing != nil && count == nil
        let mode = Dropdown(options: ["Count", "Spacing (m)"], selectedIndex: bySpacing ? 1 : 0, name: "meshBuildRepeatPatternBy") {
            [unowned self] index in
            updatePart(name, label: "Repeat Spacing") { p in
                if index == 1 { set(&p, nil, spacing ?? 0.1) } else { set(&p, count ?? 4, nil) }
            }
        }
        mode.tooltip = "A number of copies (the original included), or the distance between them"
        let box = bySpacing
            ? NumberField(value: Double(spacing ?? 0.1), range: 0.0001...10_000, step: 0.01, name: "meshBuildRepeatPatternValue")
            : NumberField(value: Double(count ?? 4), isInteger: true, range: 1...Double(MeshBuildRepeat.maxCount), step: 1, name: "meshBuildRepeatPatternValue")
        box.precision = bySpacing ? 3 : 0
        box.style.grow = 1
        box.onEditEnded = { [unowned self] start, end in
            guard start != end else { return }
            updatePart(name, label: "Repeat Spacing") { p in
                if bySpacing { set(&p, nil, Float(end)) } else { set(&p, Int(end.rounded()), nil) }
            }
        }
        view.addChild(HStack(spacing: 6, [mode, box]))
    }
}
