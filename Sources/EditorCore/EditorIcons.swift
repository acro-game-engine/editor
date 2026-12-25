import Engine

/// The editor's icons: which `VectorIcon` (built-in Lucide names) stands for each component
/// type, entity, asset kind, toolbar action, panel and log level, plus the icons game modules
/// register for their components (`GameModule.icon(_:for:)`).
///
/// Every component type the engine and the editor register has its own icon; unknown ones
/// (a game's without an icon, unresolved data) get `fallbackComponent`. An entity is shown by
/// its main component (`entityIcon`): camera, light, particles, audio, mesh, sprite, physics…,
/// a game component with an icon, else a group (with children) or an empty.
@MainActor
public enum EditorIcons {
    /// Built-in icon names by component name.
    public static let componentIconNames: [String: String] = [
        Transform.componentName: "move-3d",
        GlobalTransform.componentName: "move-3d",
        Name.componentName: "tag",
        Tags.componentName: "tags",
        Camera.componentName: "video",
        DirectionalLight.componentName: "sun",
        PointLight.componentName: "lightbulb",
        SpotLight.componentName: "flashlight",
        SceneEnvironment.componentName: "globe",
        PostProcessSettings.componentName: "aperture",
        PostFXVolume.componentName: "aperture",
        SkyVolume.componentName: "cloud-sun",
        WeatherVolume.componentName: "cloud-rain",
        WaterBody.componentName: "waves",
        Buoyancy.componentName: "waves",
        WorldStreaming.componentName: "layout-grid",
        WorldStreamingSource.componentName: "compass",
        StreamedCell.componentName: "layout-grid",
        TimeOfDay.componentName: "sun-moon",
        PlanarReflection.componentName: "reflection",
        ReflectionProbe.componentName: "reflection-probe",
        IrradianceVolume.componentName: "irradiance-volume",
        MeshRenderer.componentName: "box",
        LineRenderer.componentName: "cable",
        MeshArray.componentName: "layout-grid",
        MeshLOD.componentName: "layers",
        HLODCluster.componentName: "boxes",
        DrawDistance.componentName: "view",
        DrawDistanceSettings.componentName: "sliders-horizontal",
        GroomRenderer.componentName: "brush",
        Cloth.componentName: "cloth",
        BlendShapes.componentName: "sliders-horizontal",
        Face.componentName: "smile",
        Collider.componentName: "square-dashed",
        RigidBody.componentName: "weight",
        Joint.componentName: "link",
        CharacterController.componentName: "person-standing",
        Ragdoll.componentName: "ragdoll",
        PhysicsSurface.componentName: "physics-surface",
        RigidBody2D.componentName: "weight",
        Collider2D.componentName: "square-dashed",
        Joint2D.componentName: "link",
        AudioListener.componentName: "ear",
        AudioEmitter.componentName: "volume-2",
        ParticleEmitter.componentName: "sparkles",
        TextMesh.componentName: "type",
        Decal.componentName: "palette",
        Sprite.componentName: "image",
        SpriteAnimator.componentName: "images",
        Animator.componentName: "film",
        Skin.componentName: "bone",
        Saveable.componentName: "archive",
        Replicated.componentName: "network",
        Unpickable.componentName: "mouse-pointer-ban",
        PrefabInstance.componentName: EditorIcons.prefabIconName,
        UnresolvedComponents.componentName: "puzzle",
        Spin.componentName: "rotate-cw",
        KeyboardMover.componentName: "keyboard",
        FieldAnimator.componentName: "sliders-horizontal",
        LightFlicker.componentName: "gauge",
        TilemapMotion.componentName: "layers",
        TilemapLayerSprites.componentName: "layers",
        CameraPath.componentName: "orbit",
        CameraRig.componentName: "camera-rig",
        BehaviorTreeRunner.componentName: "bot",
        BrainRunner.componentName: "lightbulb",
        Perception.componentName: "flashlight",
        PerceptionTarget.componentName: "person-standing",
        NavigationArea.componentName: "route",
        NavigationLink.componentName: "redo-2",
        DialoguePlayer.componentName: "file-text",
        VisualScript.componentName: "network",
        TimelinePlayer.componentName: "clapperboard",
        PathFollower.componentName: "route",
        UILayoutPlayer.componentName: "layout-dashboard",
        Health.componentName: "health",
        Hurtbox.componentName: "hurtbox",
        Hitbox.componentName: "hitbox",
        Interactable.componentName: "interactable",
        Interactor.componentName: "interactor",
        Door.componentName: "door",
        Lever.componentName: "lever",
        Container.componentName: "chest",
        Pickup.componentName: "pickup",
        Attributes.componentName: "sliders-horizontal",
        Caster.componentName: "sparkles",
        Pet.componentName: "bot",
        Weapon.componentName: "crosshair",
        Target.componentName: "circle-dot",
        Threat.componentName: "triangle-alert",
        Inventory.componentName: "package",
        CraftingStation.componentName: "hammer",
        EquipmentVisuals.componentName: "box",
        CharacterAppearance.componentName: "person-standing",
        InstancePortal.componentName: "compass",
        CapturePoint.componentName: "map-pin",
        Loot.componentName: "package-open",
        LootDropper.componentName: "dices",
        Vendor.componentName: "coins",
        MobBehavior.componentName: "bot",
        Spawner.componentName: "rotate-cw",
        EncounterArea.componentName: "circle-dot",
        Phase.componentName: "eye-off",
        MapIcon.componentName: "map-pin",
        MapDiscovery.componentName: "map",
        VisibleStats.componentName: "list",
        "Pulse": "gauge",
    ]

    /// The icon of component types without one of their own (games' components, unknown data).
    public static let fallbackComponent = "puzzle"

    /// Icons games registered, by component name.
    private static var registered: [String: VectorIcon] = [:]

    /// A built-in icon by Lucide name, or one of the editor's own (`editorIconSVG`); a missing
    /// one is a programming error, so it falls back to `fallbackComponent` (tests check every
    /// name the editor uses exists).
    public static func named(_ name: String) -> VectorIcon {
        if let icon = VectorIcon.named(name) { return icon }
        if let icon = editorIcon(name) { return icon }
        assertionFailure("No built-in icon named \(name)")
        return VectorIcon.named(fallbackComponent)!
    }

    // MARK: The editor's own icons

    /// Prefab files and instances: four diamonds (the "component / instance" mark of design
    /// tools), so a prefab never looks like a mesh's cube.
    public static let prefabIconName = "prefab"

    /// Icons drawn for the editor where Lucide has none: mesh shapes and the prefab mark. Same
    /// conventions as Lucide (24x24 view box, 2-unit round strokes).
    public static let editorIconSVG: [String: String] = [
        // Two dice (Lucide's dices): the LootDropper component, a mob's loot roll.
        "dices": #"<rect width="12" height="12" x="2" y="10" rx="2" ry="2"/><path d="m17.92 14 3.5-3.5a2.24 2.24 0 0 0 0-3l-5-4.92a2.24 2.24 0 0 0-3 0L10 6"/><path d="M6 18h.01"/><path d="M10 14h.01"/><path d="M15 6h.01"/><path d="M18 9h.01"/>"#,
        // A speech bubble (Lucide's message-square): the UI Builder's chat box.
        "message-square": #"<path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z"/>"#,
        // A stack of coins (Lucide's coins): the Vendor component.
        "coins": #"<circle cx="8" cy="8" r="6"/><path d="M18.09 10.37A6 6 0 1 1 10.34 18"/><path d="M7 6h1v4"/><path d="m16.71 13.88.7.71-2.82 2.82"/>"#,
        // Three wavy lines (Lucide's waves): water surfaces and the Water Builder.
        "cloth": #"<path d="M4 22V4a1 1 0 0 1 .4-.8A6 6 0 0 1 8 2c3 0 5 2 7.333 2q2 0 3.067-.8A1 1 0 0 1 20 4v10a1 1 0 0 1-.4.8A6 6 0 0 1 16 16c-3 0-5-2-8-2a6 6 0 0 0-4 1.528"/>"#,
        "waves": #"<path d="M2 6c.6.5 1.2 1 2.5 1C7 7 7 5 9.5 5c2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1"/><path d="M2 12c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1"/><path d="M2 18c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1"/>"#,
        // A cable hanging between two posts.
        "cable": #"<path d="M3 4c3 16 15 16 18 0"/><path d="M3 2v4"/><path d="M21 2v4"/>"#,
        // Two labels, one behind the other (Lucide's tags): the Tag component.
        "tags": #"<path d="m15 5 6.3 6.3a2.4 2.4 0 0 1 0 3.4L17 19"/><path d="M9.586 5.586A2 2 0 0 0 8.172 5H3a1 1 0 0 0-1 1v5.172a2 2 0 0 0 .586 1.414L8.29 18.29a2.426 2.426 0 0 0 3.42 0l3.58-3.58a2.426 2.426 0 0 0 0-3.42z"/><circle cx="6.5" cy="9.5" r=".5" fill="currentColor"/>"#,
        // A figure falling backward, limbs loose: the Ragdoll component.
        "ragdoll": #"<circle cx="7" cy="5" r="2.5"/><path d="m9 8 5 6"/><path d="m14 14 6-1"/><path d="m14 14 1 7"/><path d="m11 10-6 3"/><path d="m11 10 6-5"/>"#,
        // A video camera on a boom arm reaching from a pivot: the CameraRig component.
        "camera-rig": #"<rect x="11" y="3" width="10" height="7" rx="1.5"/><path d="m21 5.5 2-1v4l-2-1"/><path d="M14 10 5 18"/><circle cx="4" cy="19" r="2"/><path d="M2 22h4"/>"#,
        // A ball resting on a hatched surface: the PhysicsSurface component (what a surface is made of).
        "physics-surface": #"<circle cx="12" cy="9" r="5"/><path d="M2 15h20"/><path d="m4 21 3-5"/><path d="m10 21 3-5"/><path d="m16 21 3-5"/>"#,
        // A heart: the Health component.
        "health": #"<path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z"/><path d="M3.5 12h4l2-3 3 6 2-3h6"/>"#,
        // A smiling face (Lucide's smile): the Face component (expressions and lip sync).
        "smile": #"<circle cx="12" cy="12" r="10"/><path d="M8 14s1.5 2 4 2 4-2 4-2"/><line x1="9" x2="9.01" y1="9" y2="9"/><line x1="15" x2="15.01" y1="9" y2="9"/>"#,
        // An eye (Lucide's eye): View > Simulate Colorblindness.
        "eye": #"<path d="M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0"/><circle cx="12" cy="12" r="3"/>"#,
        // A crosshair (Lucide's crosshair): the Weapon component and the Weapon Builder.
        "crosshair": #"<circle cx="12" cy="12" r="10"/><path d="M22 12h-4"/><path d="M6 12H2"/><path d="M12 6V2"/><path d="M12 22v-4"/>"#,
        // A shield with a target ring: the Hurtbox component (where it can be hit).
        "hurtbox": #"<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10Z"/><circle cx="12" cy="11" r="3"/>"#,
        // A blade with a burst at its tip: the Hitbox component (what hurts).
        "hitbox": #"<path d="M4 20 15 9"/><path d="m3 17 4 4"/><path d="M15 9l2-2"/><path d="M19 3l2 2"/><path d="M19 9h3"/><path d="M15 2v3"/><path d="m21 13-2-1"/>"#,
        // A hand pointing at a dot: the Interactable component.
        "interactable": #"<circle cx="17" cy="5" r="2"/><path d="M9 11V5a1.5 1.5 0 0 1 3 0v5"/><path d="M12 10a1.5 1.5 0 0 1 3 0v1"/><path d="M15 11a1.5 1.5 0 0 1 3 0v3a7 7 0 0 1-7 7h-1a6 6 0 0 1-5-3l-2-4a1.5 1.5 0 0 1 2.6-1.5L9 15"/>"#,
        // An eye looking at a hand: the Interactor component (the player side).
        "interactor": #"<path d="M2 9s3.5-5 10-5 10 5 10 5-3.5 5-10 5S2 9 2 9Z"/><circle cx="12" cy="9" r="2"/><path d="M7 22v-3a2 2 0 0 1 2-2h6a2 2 0 0 1 2 2v3"/>"#,
        // An open door in its frame: the Door component.
        "door": #"<path d="M4 21V3h11"/><path d="M15 3v1"/><path d="M8 21h13"/><path d="M15 4l5 2v15l-5-2Z"/><circle cx="17" cy="13" r=".5" fill="currentColor"/>"#,
        // A lever tilted on its base: the Lever component.
        "lever": #"<path d="M4 20h16"/><path d="M8 20a4 4 0 0 1 8 0"/><path d="m12 16 5-11"/><circle cx="17.5" cy="4" r="2"/>"#,
        // A chest with an open lid: the Container component.
        "chest": #"<path d="M3 11h18v9H3Z"/><path d="M3 11 5 4h14l2 7"/><path d="M10 11v3h4v-3"/>"#,
        // A coin with a lift arrow: the Pickup component.
        "pickup": #"<circle cx="12" cy="15" r="6"/><path d="M12 13v4"/><path d="M12 2v5"/><path d="m9 4 3-3 3 3"/>"#,
        prefabIconName: #"<path d="M12 2.5 15.5 6 12 9.5 8.5 6Z"/><path d="M6 8.5 9.5 12 6 15.5 2.5 12Z"/><path d="M18 8.5 21.5 12 18 15.5 14.5 12Z"/><path d="M12 14.5 15.5 18 12 21.5 8.5 18Z"/>"#,
        // A ball with its front equator and a meridian.
        "mesh-sphere": #"<circle cx="12" cy="12" r="10"/><path d="M2 12a10 3.5 0 0 0 20 0"/><path d="M12 2a3.5 10 0 0 0 0 20"/>"#,
        // A flat quad seen at an angle, with a 2x2 grid.
        "mesh-plane": #"<path d="M2 16 7 8h15l-5 8Z"/><path d="M4.5 12h15"/><path d="M14.5 8l-5 8"/>"#,
        "mesh-cylinder": #"<ellipse cx="12" cy="5" rx="9" ry="3"/><path d="M3 5v14a9 3 0 0 0 18 0V5"/>"#,
        // A circle half hatched (light and dark): the View menu (layout, theme and zoom).
        "appearance": #"<circle cx="12" cy="12" r="10"/><path d="M12 2a10 10 0 0 1 0 20Z"/><path d="M12 7h5"/><path d="M12 12h7"/><path d="M12 17h5"/>"#,
        // Two chevrons: the toolbar's More menu (Lucide's chevrons-right).
        "overflow": #"<path d="m6 17 5-5-5-5"/><path d="m13 17 5-5-5-5"/>"#,
        // A triangle above a dashed line and its mirror image below: PlanarReflection.
        "reflection": #"<path d="M12 3 18 10H6Z"/><path d="M12 21 18 14H6Z"/><path d="M2 12h2"/><path d="M8 12h2"/><path d="M14 12h2"/><path d="M20 12h2"/>"#,
        // A mirror ball in a box (its influence): ReflectionProbe.
        "reflection-probe": #"<rect x="2" y="2" width="20" height="20" rx="2" stroke-dasharray="3 2"/><circle cx="12" cy="12" r="5.5"/><path d="M9.5 10a3 3 0 0 1 3-2.5"/>"#,
        // A box with a grid of probe points: IrradianceVolume.
        "irradiance-volume": #"<rect x="2" y="2" width="20" height="20" rx="2"/><circle cx="7" cy="7" r="1.5"/><circle cx="17" cy="7" r="1.5"/><circle cx="7" cy="17" r="1.5"/><circle cx="17" cy="17" r="1.5"/><circle cx="12" cy="12" r="1.5"/>"#,
        // MMO HUD widgets of the UI Builder (UIBuildHUD.swift).
        // Three square slots in a row, the middle one half swept: an action bar.
        "hud-action-bar": #"<rect x="1.5" y="8" width="6" height="8" rx="1"/><rect x="9" y="8" width="6" height="8" rx="1"/><rect x="16.5" y="8" width="6" height="8" rx="1"/><path d="M12 8v4l3 0"/>"#,
        // A long bar two-thirds full with a tick: a cast bar.
        "hud-cast-bar": #"<rect x="2" y="8" width="20" height="8" rx="2"/><path d="M4 12h11"/><path d="M15 6v12"/>"#,
        // A portrait circle beside two bars: a unit frame.
        "hud-unit-frame": #"<circle cx="6" cy="12" r="4"/><rect x="12" y="8" width="10" height="4" rx="1"/><path d="M12 16h7"/>"#,
        // A 2x3 grid of small frames each with a bar: party and raid frames.
        "hud-unit-grid": #"<rect x="2" y="3" width="9" height="5" rx="1"/><rect x="13" y="3" width="9" height="5" rx="1"/><rect x="2" y="10" width="9" height="5" rx="1"/><rect x="13" y="10" width="9" height="5" rx="1"/><rect x="2" y="17" width="9" height="5" rx="1"/><rect x="13" y="17" width="9" height="5" rx="1"/>"#,
        // Three small squares, one with a stack number dot, with timers under them: buffs and debuffs.
        "hud-auras": #"<rect x="2" y="5" width="5.5" height="5.5" rx="1"/><rect x="9.25" y="5" width="5.5" height="5.5" rx="1"/><rect x="16.5" y="5" width="5.5" height="5.5" rx="1"/><path d="M3 15h3.5"/><path d="M10.25 15h3.5"/><path d="M17.5 15h3.5"/>"#,
        // A table: a header row and three rows with two columns.
        "hud-table": #"<rect x="2" y="3" width="20" height="18" rx="2"/><path d="M2 8h20"/><path d="M2 13h20"/><path d="M2 17h20"/><path d="M15 8v13"/>"#,
        // A number rising with motion lines: floating combat text.
        "hud-combat-text": #"<path d="M7 10V4"/><path d="m4.5 6.5 2.5-2.5 2.5 2.5"/><path d="M12 6h5l-3 4a3 3 0 1 1-2.5 4.5"/><path d="M4 20h16"/>"#,
        // A name line over a bar over a head: a nameplate.
        "hud-nameplate": #"<path d="M7 3h10"/><rect x="4" y="6" width="16" height="4" rx="1"/><circle cx="12" cy="16" r="3"/><path d="M7 22a5 5 0 0 1 10 0"/>"#,
        // A window with a title bar and two buttons: a dialog.
        "hud-minimap": #"<circle cx="12" cy="12" r="9"/><path d="m12 7 3 8-3-2-3 2z"/><path d="M12 3v1.5"/>"#,
        "hud-dialog": #"<rect x="2" y="4" width="20" height="16" rx="2"/><path d="M2 9h20"/><rect x="11" y="14" width="4" height="3" rx="0.5"/><rect x="16" y="14" width="4" height="3" rx="0.5"/>"#,
        // A subdivided triangle: any other mesh (imported models, meshes games register).
        "mesh-custom": #"<path d="M12 3.5 21 19.5H3Z"/><path d="M7.5 11.5h9"/><path d="m7.5 11.5 4.5 8"/><path d="m16.5 11.5-4.5 8"/>"#,
    ]

    private static var editorIconCache: [String: VectorIcon] = [:]

    /// One of `editorIconSVG`, parsed once.
    public static func editorIcon(_ name: String) -> VectorIcon? {
        if let cached = editorIconCache[name] { return cached }
        guard let svg = editorIconSVG[name], let icon = try? VectorIcon(name: name, svg: svg) else { return nil }
        editorIconCache[name] = icon
        return icon
    }

    /// The icon of a mesh by its key: the built-in cube, sphere and plane (and code-registered
    /// meshes named like them: "sphere-hi", "floor", "capsule"), else the generic mesh mark.
    public static func meshIconName(_ mesh: MeshHandle) -> String {
        let key = mesh.key.lowercased()
        if AssetReference(mesh.key) != nil { return "mesh-custom" }
        if key.contains("sphere") || key.contains("ball") { return "mesh-sphere" }
        if key.contains("plane") || key.contains("floor") || key.contains("ground") || key.contains("quad") { return "mesh-plane" }
        if key.contains("cylinder") || key.contains("capsule") || key.contains("pillar") { return "mesh-cylinder" }
        if key.contains("cube") || key.contains("box") { return "box" }
        return "mesh-custom"
    }

    /// `color`, mixed toward `toward` (the theme's text color) in steps until it has `minimum`
    /// contrast with `background`: icon tints that read in every theme (WCAG 1.4.11 asks 3:1).
    public static func readable(_ color: UIColor, on background: UIColor, toward: UIColor, minimum: Float = 3) -> UIColor {
        var mixed = color
        var amount: Float = 0
        while mixed.contrastRatio(with: background) < minimum && amount < 1 {
            amount = min(1, amount + 0.1)
            mixed = color.mixed(with: toward, amount)
        }
        return mixed
    }

    /// A theme surface as drawn: translucent ones (the Game theme's) over black.
    static func opaque(_ color: UIColor) -> UIColor { color.a < 1 ? color.composited(over: .black) : color }

    // MARK: Components

    /// Uses `icon` for the component named `component`: a built-in icon's name or SVG markup
    /// (`VectorIcon`). Throws when the SVG can't be read; an unknown name is an error too.
    public static func register(_ icon: String, forComponent component: String) throws {
        let trimmed = icon.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("<") {
            registered[component] = try VectorIcon(name: component, svg: trimmed)
        } else if let builtin = VectorIcon.named(trimmed) {
            registered[component] = builtin
        } else {
            throw VectorIconError.badPath("unknown icon name '\(trimmed)'")
        }
    }

    /// Forgets the icons registered for `components` (their game module was unloaded).
    public static func unregister(_ components: some Sequence<String>) {
        for name in components { registered[name] = nil }
    }

    /// Whether the component named `name` has its own icon (built in or registered).
    public static func hasIcon(forComponent name: String) -> Bool {
        registered[name] != nil || componentIconNames[name] != nil
    }

    /// The icon of the component named `name` (the fallback when it has none).
    public static func component(_ name: String) -> VectorIcon {
        if let icon = registered[name] { return icon }
        return named(componentIconNames[name] ?? fallbackComponent)
    }

    // MARK: Entities

    /// What an entity mainly is, for its hierarchy icon and its viewport billboard.
    public enum EntityKind: String, Sendable, CaseIterable {
        case camera, directionalLight, pointLight, spotLight, particles, audioEmitter, audioListener, mesh, sprite
        case character, trigger, physics, environment, postProcess, prefab, game, group, empty
        case decal

        /// Kinds without anything to see or click on in the scene view: they get a billboard
        /// there when the entity has no mesh.
        public var hasBillboard: Bool {
            switch self {
            case .camera, .directionalLight, .pointLight, .spotLight, .particles, .audioEmitter, .audioListener, .trigger, .sprite, .decal: true
            default: false
            }
        }

        /// The billboard's icon color (on a dark disc).
        public var billboardColor: UIColor {
            switch self {
            case .camera: UIColor(hex: 0xe8ecf4)
            case .directionalLight, .pointLight, .spotLight: UIColor(hex: 0xffd34d)
            case .particles: UIColor(hex: 0xff9ad5)
            case .audioEmitter, .audioListener: UIColor(hex: 0x5fd4c4)
            case .trigger: UIColor(hex: 0x86e08a)
            case .sprite: UIColor(hex: 0xb0bcff)
            case .decal: UIColor(hex: 0xffb86b)
            default: UIColor(hex: 0xe8ecf4)
            }
        }
    }

    /// The main kind of `entity`: the first of camera, the lights, particles, audio, a prefab
    /// instance's root, a mesh, a sprite, a character, a trigger, physics, environment,
    /// post-processing, a component with a registered (game) icon; else a group (has children) or empty.
    public static func entityKind(_ entity: Entity, in world: World) -> (kind: EntityKind, component: String?) {
        if world.has(Camera.self, for: entity) { return (.camera, Camera.componentName) }
        if world.has(CameraRig.self, for: entity) { return (.camera, CameraRig.componentName) }
        if world.has(DirectionalLight.self, for: entity) { return (.directionalLight, DirectionalLight.componentName) }
        if world.has(SpotLight.self, for: entity) { return (.spotLight, SpotLight.componentName) }
        if world.has(PointLight.self, for: entity) { return (.pointLight, PointLight.componentName) }
        if world.has(ParticleEmitter.self, for: entity) { return (.particles, ParticleEmitter.componentName) }
        if world.has(AudioEmitter.self, for: entity) { return (.audioEmitter, AudioEmitter.componentName) }
        if world.has(AudioListener.self, for: entity) { return (.audioListener, AudioListener.componentName) }
        // A prefab instance's root shows that it is one, before what it renders.
        if world.has(PrefabInstance.self, for: entity) { return (.prefab, PrefabInstance.componentName) }
        if world.has(MeshRenderer.self, for: entity) { return (.mesh, MeshRenderer.componentName) }
        if world.has(Sprite.self, for: entity) { return (.sprite, Sprite.componentName) }
        if world.has(Decal.self, for: entity) { return (.decal, Decal.componentName) }
        if world.has(CharacterController.self, for: entity) { return (.character, CharacterController.componentName) }
        if let collider = world.get(Collider.self, for: entity), collider.isTrigger { return (.trigger, Collider.componentName) }
        if let collider = world.get(Collider2D.self, for: entity), collider.isTrigger { return (.trigger, Collider2D.componentName) }
        for type in [RigidBody.self, Collider.self, Joint.self, RigidBody2D.self, Collider2D.self, Joint2D.self] as [any Component.Type]
            where world.has(type, for: entity) {
            return (.physics, type.componentName)
        }
        if world.has(SceneEnvironment.self, for: entity) { return (.environment, SceneEnvironment.componentName) }
        if world.has(PostProcessSettings.self, for: entity) { return (.postProcess, PostProcessSettings.componentName) }
        if world.has(PostFXVolume.self, for: entity) { return (.postProcess, PostFXVolume.componentName) }
        if world.has(SkyVolume.self, for: entity) { return (.environment, SkyVolume.componentName) }
        if world.has(WeatherVolume.self, for: entity) { return (.environment, WeatherVolume.componentName) }
        if world.has(WaterBody.self, for: entity) { return (.environment, WaterBody.componentName) }
        if world.has(WorldStreaming.self, for: entity) { return (.environment, WorldStreaming.componentName) }
        if world.has(TimeOfDay.self, for: entity) { return (.environment, TimeOfDay.componentName) }
        if world.has(PlanarReflection.self, for: entity) { return (.postProcess, PlanarReflection.componentName) }
        if world.has(ReflectionProbe.self, for: entity) { return (.postProcess, ReflectionProbe.componentName) }
        if world.has(IrradianceVolume.self, for: entity) { return (.postProcess, IrradianceVolume.componentName) }
        if !registered.isEmpty {
            for type in world.componentTypes(of: entity) where registered[type.componentName] != nil {
                return (.game, type.componentName)
            }
        }
        return world.children(of: entity).isEmpty ? (.empty, nil) : (.group, nil)
    }

    /// The icon for an entity of `kind` whose main component is `component`.
    public static func entityIcon(kind: EntityKind, component: String?) -> VectorIcon {
        switch kind {
        case .group: named("layers")
        case .empty: named("circle-dashed")
        default: component.map(Self.component) ?? named(fallbackComponent)
        }
    }

    /// The color of prefab instance icons: the accent, lifted toward the text until it has 3:1
    /// on the panel (selected rows draw icons in the text color).
    public static func prefabColor(theme: UITheme) -> UIColor {
        readable(theme.accent.mixed(with: theme.textColor, 0.3), on: opaque(theme.panelBackground), toward: theme.textColor)
    }

    /// The icon for `entity`: its main component's; a mesh's by its shape (`meshIconName`).
    public static func entityIcon(_ entity: Entity, in world: World) -> VectorIcon {
        let (kind, component) = entityKind(entity, in: world)
        if kind == .mesh, let renderer = world.get(MeshRenderer.self, for: entity) { return named(meshIconName(renderer.mesh)) }
        return entityIcon(kind: kind, component: component)
    }

    // MARK: Assets

    /// The kinds of asset the browser and asset inspector tell apart by icon.
    public enum AssetIconKind: String, Sendable, CaseIterable {
        case folder, model, mesh, texture, material, prefab, scene, audio, shader, font, text, data, file
        /// An imported animation clip.
        case animation
        /// An animation graph (`.animgraph`).
        case animationGraph
    }

    /// The icon kind of an imported object.
    public static func objectKind(_ kind: AssetKind) -> AssetIconKind { AssetIconKind(kind) }

    /// The icon kind of a browser entry (files without an importer by extension).
    public static func assetKind(_ kind: AssetBrowserEntry.Kind, path: String) -> AssetIconKind {
        switch kind {
        case .folder: return .folder
        case .model: return .model
        case .mesh: return .mesh
        case .texture: return .texture
        case .material: return .material
        case .prefab: return .prefab
        case .file: return assetKind(forFile: path)
        }
    }

    /// The icon kind of a file by its extension.
    public static func assetKind(forFile path: String) -> AssetIconKind {
        let ext = path.split(separator: ".").last.map { $0.lowercased() } ?? ""
        switch ext {
        case "gltf", "glb", "obj", "fbx", "meshbuild": return .model
        case "character": return .model
        case "vfx": return .prefab
        case "timeline": return .scene
        case "animgraph": return .animationGraph
        case "table": return .model
        case "tilemap": return .texture
        case "ui": return .data
        case "mapzone": return .texture
        case "loot", "vendor", "quest", "race", "weapon": return .data
        case "dialogue": return .text
        case "vscript": return .text
        case "gltf", "glb", "obj", "fbx", "meshbuild", "terrain": return .model
        case "gltf", "glb", "obj", "fbx", "meshbuild", "terrain", "gridmap": return .model
        case "gltf", "glb", "obj", "fbx", "meshbuild", "terrain", "path": return .model
        case "behavior": return .model
        case "png", "jpg", "jpeg", "tga", "hdr", "exr", "ktx", "ktx2", "dds", "bmp", "proctex": return .texture
        case "sprite": return .texture
        case "cube": return .texture
        case "material": return .material
        case "groom": return .material
        case "cloth": return .material
        case "postfx": return .material
        case "sky": return .material
        case "weather": return .material
        case "water": return .material
        case "style": return .material
        case "world": return .scene
        case "prefab": return .prefab
        case "scene": return .scene
        case "wav", "ogg", "mp3", "flac", "sfx", "music": return .audio
        case "metal", "vert", "frag", "comp", "glsl", "hlsl", "spv": return .shader
        case "ttf", "otf": return .font
        case "txt", "md": return .text
        case "json":
            // Scenes are JSON files; the editor names them "…scene….json".
            let name = path.split(separator: "/").last.map { $0.lowercased() } ?? ""
            return name.contains("scene") ? .scene : .data
        default: return .file
        }
    }

    public static func asset(_ kind: AssetIconKind) -> VectorIcon {
        switch kind {
        case .folder: named("folder")
        case .model: named("file-box")
        case .mesh: named("box")
        case .texture: named("image")
        case .material: named("palette")
        case .prefab: named(prefabIconName)
        case .scene: named("clapperboard")
        case .audio: named("music")
        case .shader: named("file-code")
        case .font: named("type")
        case .text: named("file-text")
        case .data: named("file-json")
        case .animation: named("film")
        case .animationGraph: named("network")
        case .file: named("file")
        }
    }

    /// The tint of an asset kind's big icon in the browser (cells without a thumbnail): folders
    /// amber (darkened where the panel is light), the rest the secondary text color.
    public static func assetColor(_ kind: AssetIconKind, theme: UITheme) -> UIColor {
        switch kind {
        case .folder: readable(UIColor(hex: 0xd9a646), on: opaque(theme.panelBackground), toward: theme.textColor)
        default: theme.secondaryTextColor
        }
    }

    // MARK: Editor UI

    /// Icons of the panels' tabs, by panel id (`EditorLayout`).
    public static let panelIconNames: [String: String] = [
        EditorLayout.viewport: "view",
        EditorLayout.game: "gamepad-2",
        EditorLayout.hierarchy: "list-tree",
        EditorLayout.inspector: "sliders-horizontal",
        EditorLayout.console: "terminal",
        EditorLayout.stats: "gauge",
        EditorLayout.profiler: "chart-column",
        EditorLayout.memory: "memory-stick",
        EditorLayout.network: "globe",
        EditorLayout.assets: "folder",
        EditorLayout.activity: "bot",
        EditorLayout.scripts: "file-code",
        EditorLayout.files: "folder-open",
        EditorLayout.meshBuilder: "cuboid",
        EditorLayout.vfxBuilder: "sparkles",
        EditorLayout.soundBuilder: "volume-2",
        EditorLayout.postFXBuilder: "aperture",
        EditorLayout.skyBuilder: "cloud-sun",
        EditorLayout.weatherBuilder: "cloud-rain",
        EditorLayout.waterBuilder: "waves",
        EditorLayout.dataTable: "layout-grid",
        EditorLayout.terrainBuilder: "layers",
        EditorLayout.spriteBuilder: "palette",
        EditorLayout.tilemapBuilder: "square-dashed",
        EditorLayout.gridMapBuilder: "boxes",
        EditorLayout.pathBuilder: "route",
        EditorLayout.behaviorTree: "network",
        EditorLayout.uiBuilder: "layout-dashboard",
        EditorLayout.dialogueBuilder: "file-text",
        EditorLayout.timeline: "clapperboard",
        EditorLayout.animationGraph: "network",
        EditorLayout.characterBuilder: "person-standing",
        EditorLayout.materialBuilder: "palette",
        EditorLayout.visualScript: "network",
        EditorLayout.groomBuilder: "brush",
        EditorLayout.clothBuilder: "cloth",
        EditorLayout.musicBuilder: "music",
        EditorLayout.abilityBuilder: "sparkles",
        EditorLayout.weaponBuilder: "crosshair",
        EditorLayout.brainBuilder: "lightbulb",
        EditorLayout.stringsBuilder: "globe",
    ]

    /// Console lines by level.
    public static func log(_ level: LogLevel) -> VectorIcon {
        switch level {
        case .info: named("info")
        case .warning: named("triangle-alert")
        case .error: named("circle-x")
        }
    }

    /// The Create menu's entity templates.
    public static func template(_ template: EntityTemplate) -> VectorIcon {
        switch template {
        case .empty: named("circle-dashed")
        case .cube: named(meshIconName(.cube))
        case .sphere: named(meshIconName(.sphere))
        case .plane: named(meshIconName(.plane))
        case .cylinder: named(meshIconName(.cylinder))
        case .capsule: named(meshIconName(.capsule))
        case .cone: named(meshIconName(.cone))
        case .torus: named(meshIconName(.torus))
        case .camera: named("video")
        }
    }

    /// The transform tools.
    public static func tool(_ tool: EditorTool) -> VectorIcon {
        switch tool {
        case .move: named("move")
        case .rotate: named("rotate-3d")
        case .scale: named("scale-3d")
        }
    }

    // MARK: Viewport billboards

    /// A billboard for every entity of `world` without a mesh whose kind has one (see
    /// `EntityKind.hasBillboard`), at its world position.
    public static func billboards(in world: World) -> [ViewportBillboard] {
        var result: [ViewportBillboard] = []
        world.query(GlobalTransform.self) { entity, transform in
            guard !world.has(MeshRenderer.self, for: entity) else { return }
            let (kind, component) = entityKind(entity, in: world)
            guard kind.hasBillboard else { return }
            result.append(ViewportBillboard(entity: entity, position: transform.matrix.translation,
                                            icon: entityIcon(kind: kind, component: component), color: kind.billboardColor))
        }
        return result
    }
}

extension EditorIcons.AssetIconKind {
    /// The icon kind of an imported object (mesh, material, texture, prefab).
    public init(_ kind: AssetKind) {
        switch kind {
        case .mesh: self = .mesh
        case .material: self = .material
        case .texture: self = .texture
        case .prefab: self = .prefab
        case .animation: self = .animation
        case .animationGraph: self = .animationGraph
        }
    }
}
