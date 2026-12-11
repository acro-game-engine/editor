import EditorCore
import Engine
import Foundation

// The Mesh Builder's Look rows: a look picker (a dropdown plus a palette of swatches in each
// look's own average color), a wear slider, the look's tile size and grain direction; the skin,
// lips and eye looks' own rows (MeshBuildSkinLooks.swift); and the model's baked ambient occlusion switch.

extension MeshBuilderView {
    /// The look picker's options: "None", every texture look's title, then the skin, lips and eye looks.
    static var lookOptions: [String] { ["None"] + MeshBuildLook.allCases.map(\.title) + MeshBuildSurfaceLook.allCases.map(\.title) }

    func addLookSection(for part: MeshBuildPart) {
        guard part.shape != .group, part.shape != .foliage, part.leafLook == nil else { return }  // leaf looks: MeshBuilderView+Foliage.swift
        let name = part.name
        view.addChild(Separator())
        view.addChild(Label("Look", role: .secondary))
        let current = part.resolvedLook
        let surface = part.surfaceLook
        let looks = MeshBuildLook.allCases
        let selected = current.flatMap { looks.firstIndex(of: $0) }.map { $0 + 1 }
            ?? surface.flatMap { MeshBuildSurfaceLook.allCases.firstIndex(of: $0) }.map { $0 + 1 + looks.count } ?? 0
        let picker = Dropdown(options: Self.lookOptions, selectedIndex: selected, name: "meshBuildLook") { [unowned self] index in
            editPart(name, label: "Part Look") { p in
                if index == 0 {
                    p.look = nil
                    p.skin = nil
                    p.eye = nil
                } else if index <= looks.count {
                    p.look = looks[index - 1].rawValue
                } else {
                    p.look = MeshBuildSurfaceLook.allCases[index - 1 - looks.count].rawValue
                }
            }
        }
        picker.command = MeshBuildEditCommand.id.rawValue
        picker.tooltip = "A realistic surface from generated textures; the part's color tints it (keep the default color for the look's own)"
        picker.style.grow = 1
        view.addChild(HStack(spacing: 6, [rowLabel("Look"), picker]))

        let palette = HStack(spacing: 3, name: "meshBuildLookSwatches")
        palette.wraps = true
        for look in MeshBuildLook.allCases {
            let chip = MeshBuildLookSwatch(look: look, isSelected: look == current, name: "meshBuildLookSwatch.\(look.rawValue)") {
                [unowned self] in editPart(name, label: "Part Look") { p in p.look = look.rawValue }
            }
            palette.addChild(chip)
        }
        view.addChild(palette)
        if let look = part.look, current == nil, surface == nil, !look.trimmingCharacters(in: .whitespaces).isEmpty {
            view.addChild(note("Unknown look '\(look)'. Pick one above."))
        }
        if let surface {
            addSurfaceLookRows(surface, for: part)
            return
        }
        guard let look = current else { return }

        // Wear.
        let wear = min(max(part.wear ?? 0, 0), 1)
        let caption = Label(String(format: "%.2f", wear), role: .caption, name: "meshBuildWearValue")
        let slider = Slider(value: wear, in: 0...1, step: 0, name: "meshBuildWear")
        slider.style.grow = 1
        slider.tooltip = "Grime in low spots, scratches, chipped paint and darker creases"
        slider.accessibilityLabel = "Wear"
        var dragging = false
        let commit: (Float) -> Void = { [unowned self] v in
            editPart(name, label: "Part Wear") { $0.wear = v > 0.001 ? (v * 100).rounded() / 100 : nil }
        }
        slider.onEditBegan = { dragging = true }
        slider.onChange = { v in
            caption.text = String(format: "%.2f", v)
            if !dragging { commit(v) }
        }
        slider.onEditEnded = { [unowned slider] in
            dragging = false
            commit(slider.value)
        }
        view.addChild(HStack(spacing: 6, [rowLabel("Wear"), slider, caption]))

        // Tile size.
        let scale = NumberField(value: Double(part.lookScale ?? look.defaultScale), range: 0.01...100, step: 0.05,
                                name: "meshBuildLookScale")
        scale.tooltip = "Meters one texture tile covers (default \(look.defaultScale) m for \(look.title.lowercased()))"
        scale.onEditEnded = { [unowned self] _, end in
            editPart(name, label: "Look Scale") { p in
                let v = Float(end)
                p.lookScale = abs(v - look.defaultScale) < 1e-4 ? nil : v
            }
        }
        scale.style.grow = 1
        view.addChild(HStack(spacing: 6, [rowLabel("Look scale (m)"), scale]))

        // Grain.
        let grainOptions = ["Auto", "Along X", "Along Y", "Along Z"]
        let grain = Dropdown(options: grainOptions, selectedIndex: part.grain.map { $0.index + 1 } ?? 0, name: "meshBuildGrain") {
            [unowned self] index in editPart(name, label: "Look Grain") { p in p.grain = index == 0 ? nil : MeshBuildAxis.allCases[index - 1] }
        }
        grain.tooltip = "The part axis the grain, brushing or planks run along (Auto: Y for round shapes, else the longest side)"
        grain.style.grow = 1
        view.addChild(HStack(spacing: 6, [rowLabel("Grain"), grain]))
    }

    /// The skin and lips looks' style, subsurface and pores rows; the eye look's iris and pupil rows.
    func addSurfaceLookRows(_ surface: MeshBuildSurfaceLook, for part: MeshBuildPart) {
        let name = part.name
        func slider(_ label: String, value: Float, range: ClosedRange<Float>, id: String, tooltip: String,
                    _ set: @escaping (inout MeshBuildPart, Float) -> Void) {
            let caption = Label(String(format: "%.2f", value), role: .caption, name: id + "Value")
            let slider = Slider(value: value, in: range, step: 0, name: id)
            slider.style.grow = 1
            slider.tooltip = tooltip
            slider.accessibilityLabel = label
            var dragging = false
            let commit: (Float) -> Void = { [unowned self] v in
                editPart(name, label: "Part \(label)") { set(&$0, (v * 100).rounded() / 100) }
            }
            slider.onEditBegan = { dragging = true }
            slider.onChange = { v in
                caption.text = String(format: "%.2f", v)
                if !dragging { commit(v) }
            }
            slider.onEditEnded = { [unowned slider] in
                dragging = false
                commit(slider.value)
            }
            view.addChild(HStack(spacing: 6, [rowLabel(label), slider, caption]))
        }
        switch surface {
        case .skin, .lips:
            let styles = ["Realistic", "Stylized"]
            let style = Dropdown(options: styles, selectedIndex: part.skinIsStylized ? 1 : 0, name: "meshBuildSkinStyle") {
                [unowned self] index in
                editPart(name, label: "Skin Style") { p in
                    var skin = p.skin ?? MeshBuildSkin()
                    skin.style = index == 0 ? nil : "stylized"
                    p.skin = skin == MeshBuildSkin() ? nil : skin
                }
            }
            style.command = MeshBuildEditCommand.id.rawValue
            style.tooltip = "Realistic: light scattering under the skin, pores and an oily sheen; stylized: soft, little scattering, no pores"
            style.style.grow = 1
            view.addChild(HStack(spacing: 6, [rowLabel("Skin style"), style]))
            let preset = MeshBuildSkinPreset.of(lips: surface == .lips, stylized: part.skinIsStylized)
            slider("Subsurface", value: part.skin?.subsurface ?? preset.subsurface, range: 0...2, id: "meshBuildSkinSubsurface",
                   tooltip: "How much light scatters under the surface (1: real skin)") { p, v in
                var skin = p.skin ?? MeshBuildSkin()
                skin.subsurface = v
                p.skin = skin
            }
            slider("Pores", value: part.skin?.pores ?? preset.pores, range: 0...1, id: "meshBuildSkinPores",
                   tooltip: "Pore and fine-crease bumps") { p, v in
                var skin = p.skin ?? MeshBuildSkin()
                skin.pores = v
                p.skin = skin
            }
        case .eye:
            let irises = ["Blue", "Green", "Hazel", "Brown", "Grey"]
            let current = part.eye?.iris?.name.flatMap { n in irises.firstIndex { $0.lowercased() == n.lowercased() } } ?? 0
            let iris = Dropdown(options: irises, selectedIndex: current, name: "meshBuildEyeIris") { [unowned self] index in
                editPart(name, label: "Eye Iris") { p in
                    var eye = p.eye ?? MeshBuildEye()
                    eye.iris = index == 0 ? nil : MeshBuildEyeColor(name: irises[index].lowercased())
                    p.eye = eye == MeshBuildEye() ? nil : eye
                }
            }
            iris.command = MeshBuildEditCommand.id.rawValue
            iris.tooltip = "The iris color (the file also takes [r, g, b])"
            iris.style.grow = 1
            view.addChild(HStack(spacing: 6, [rowLabel("Iris"), iris]))
            slider("Pupil", value: part.eye?.pupilSize ?? MaterialEye().pupilSize, range: 0.1...0.8, id: "meshBuildEyePupil",
                   tooltip: "Pupil radius over the iris radius") { p, v in
                var eye = p.eye ?? MeshBuildEye()
                eye.pupilSize = v
                p.eye = eye
            }
            if part.shape != .sphere { view.addChild(note("The eye look needs a sphere part; its iris faces the part's -Z.")) }
        }
    }

    /// The model-wide switch for baked ambient occlusion.
    func addOcclusionToggle() {
        let box = Checkbox("Ambient occlusion", isOn: build.ao ?? false, name: "meshBuildAO") { [unowned self] on in
            var edited = build
            edited.ao = on ? true : nil
            guard edited != build else { return }
            apply(edited, label: on ? "Bake Occlusion" : "No Occlusion", select: selectedPart)
        }
        box.command = MeshBuildEditCommand.id.rawValue
        box.tooltip = "Darken the model where its parts meet (baked into the meshes when it imports)"
        view.addChild(HStack(spacing: 6, [box, Spacer()]))
    }
}

/// A small square in a look's average color; clicking it picks the look.
final class MeshBuildLookSwatch: Widget {
    let look: MeshBuildLook
    let isSelected: Bool
    let onPick: () -> Void
    private let color: UIColor

    init(look: MeshBuildLook, isSelected: Bool, name: String, onPick: @escaping () -> Void) {
        self.look = look
        self.isSelected = isSelected
        self.onPick = onPick
        let average = MeshBuildLookTextures.average(look).color
        color = UIColor(linearRGB: look == .glass ? Vec3(0.55, 0.65, 0.7) : average)
        super.init(name: name)
        tooltip = look.title
        accessibilityLabel = look.title
    }

    override var acceptsFocus: Bool { true }
    override var accessibilityRole: UIAccessibilityRole { .button }

    override func measureContent(width: Float?) -> Vec2 { Vec2(18, 18) }

    override func handleEvent(_ event: UIEvent) -> Bool {
        switch event {
        case .pointerDown(let e) where e.button == .left:
            return true
        case .pointerUp(let e):
            if frame.contains(e.position) { onPick() }
            return true
        case .key(let e) where (e.key == .enter || e.key == .space) && !e.isRepeat && e.modifiers.isEmpty:
            onPick()
            return true
        default:
            return false
        }
    }

    override func draw(_ list: UIDrawList, theme: UITheme) {
        let radii = UICornerRadii(3)
        list.fillRect(frame, color: color, radii: radii)
        // A darker lower half hints at the look's relief and metalness.
        let lower = UIRect(x: frame.x, y: frame.y + frame.height * 0.55, width: frame.width, height: frame.height * 0.45)
        list.fillRect(lower, color: UIColor.black.withAlpha(look.isMetal ? 0.28 : 0.14),
                      radii: UICornerRadii(0))
        list.strokeRect(frame, color: isSelected ? theme.accent : isHovered ? theme.controlBorder.mixed(with: .white, 0.3)
                        : theme.controlBorder, width: isSelected ? theme.borderWidth + 1 : theme.borderWidth, radii: radii)
    }
}
