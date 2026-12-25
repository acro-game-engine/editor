import Engine

/// Moves its entity with the keyboard in play mode: W / S (or up / down) along -Z / +Z, A / D
/// (or left / right) along -X / +X, at `speed` units per second, reading the session's
/// `gameInput`, so injected input (`input.inject`) drives it. A dynamic `RigidBody` gets the
/// horizontal velocity instead, so physics stays in charge. The simplest playable character.
public struct KeyboardMover: Component, Equatable, Sendable {
    public static let componentName = "KeyboardMover"
    public static var fieldHints: [String: FieldHints] {
        ["speed": FieldHints(range: 0...100, step: 0.1, tooltip: "Units per second")]
    }

    public var speed: Float

    public init(speed: Float = 3) {
        self.speed = speed
    }
}

/// The components the editor knows how to create from nothing ("Add Component"): every entry
/// pairs a registered component type with a factory for its default value. Components without
/// a factory can still be loaded, inspected, edited and removed, just not added from the menu.
///
/// Built in: Transform, Camera, the lights, SceneEnvironment, PostProcess, PlanarReflection, ReflectionProbe and
/// IrradianceVolume (bake them with lighting.bake), MeshRenderer (a cube),
/// the physics components (a unit box Collider, a dynamic RigidBody, a ball Joint to the world,
/// a CharacterController, a Ragdoll with a humanoid character's bodies, a wood PhysicsSurface), AudioListener and AudioEmitter (no sound until one is picked), the 2D physics components (a dynamic RigidBody2D, a unit
/// box Collider2D, a revolute Joint2D to the world), ParticleEmitter, TextMesh ("Neon", emissive 4), Sprite (atlas "sprites", frame 0), SpriteAnimator (one looping "idle" clip), GroomRenderer (no groom until one is picked), CameraRig (third person, no target yet), Saveable, Tag (no tags), Spin, TilemapMotion (parallax 0.5), BlendShapes and Face (neutral),
/// the gameplay components (Health 100, a body-sized capsule Hurtbox, a sphere Hitbox, Interactable, Interactor, Door,
/// Lever, Container, Pickup) and KeyboardMover. `Name` is left out on purpose: the inspector header edits it. Games register their own
/// with `register(_:make:)`, or `register(_:)` for types with a no-argument initializer.
@MainActor
public enum EditorComponentCatalog {
    private static var factories: [String: () -> any Component] = [:]
    private static var registeredBuiltins = false

    /// Makes `type` addable, created by `make`. Also registers it with `ComponentRegistry`.
    public static func register<C: Component>(_ type: C.Type, make: @escaping () -> C) {
        ComponentRegistry.register(type)
        factories[C.componentName] = make
        // Scene files saved before a field existed load with the field's default (World.load).
        ComponentRegistry.setDefault(named: C.componentName, make)
    }

    /// Makes `type` addable, created with `init()`.
    public static func register<C: DefaultConstructibleComponent>(_ type: C.Type) {
        register(type) { C() }
    }

    /// Registers the engine's and editor's components. Idempotent; the editor calls it at startup.
    public static func registerBuiltins() {
        guard !registeredBuiltins else { return }
        registeredBuiltins = true
        let before = Set(factories.keys)
        defer { builtinNames = Set(factories.keys).subtracting(before) }
        ComponentRegistry.register(Transform.self, Name.self, Camera.self, DirectionalLight.self, SceneEnvironment.self,
                                   MeshRenderer.self, LineRenderer.self, Spin.self, FieldAnimator.self, LightFlicker.self, CameraPath.self)
        register(Transform.self) { Transform() }
        register(Camera.self) { Camera() }
        register(DirectionalLight.self) { DirectionalLight() }
        register(PointLight.self) { PointLight() }
        register(SpotLight.self) { SpotLight() }
        register(SceneEnvironment.self) { SceneEnvironment() }
        register(PostProcessSettings.self) { PostProcessSettings() }
        register(PostFXVolume.self) { PostFXVolume() }
        ComponentRegistry.register(SkyVolume.self, TimeOfDay.self)
        register(SkyVolume.self) { SkyVolume(profile: "preset:pale") }
        ComponentRegistry.register(WeatherVolume.self)
        register(WeatherVolume.self) { WeatherVolume(profile: "preset:temperate", isGlobal: true) }
        register(TimeOfDay.self) { TimeOfDay() }
        // Water (Roadmap 5A): surfaces and floating bodies.
        ComponentRegistry.register(WaterBody.self, Buoyancy.self)
        register(WaterBody.self) { WaterBody(profile: "preset:lake", shape: .box) }
        register(Buoyancy.self) { Buoyancy() }
        // Cloth (Roadmap 6A): a simulated MeshRenderer.
        ComponentRegistry.register(Cloth.self)
        register(Cloth.self) { Cloth(cloth: "preset:flag") }
        // Faces (Roadmap 8C): blend shape weights on a mesh, expressions and lip sync on a character.
        ComponentRegistry.register(BlendShapes.self, Face.self)
        register(BlendShapes.self) { BlendShapes() }
        register(Face.self) { Face() }
        // Streamed worlds (ACRO_NEEDS 19); StreamedCell marks what streaming spawned (never saved).
        ComponentRegistry.register(WorldStreaming.self, WorldStreamingSource.self, StreamedCell.self)
        register(WorldStreaming.self) { WorldStreaming() }
        register(WorldStreamingSource.self) { WorldStreamingSource() }
        register(PlanarReflection.self) { PlanarReflection() }
        register(ReflectionProbe.self) { ReflectionProbe() }
        register(IrradianceVolume.self) { IrradianceVolume() }
        register(MeshRenderer.self) { MeshRenderer(mesh: .cube) }
        register(LineRenderer.self) { LineRenderer() }
        register(MeshArray.self) { MeshArray(countX: 4, countY: 4, spacing: Vec3(1.5, 1.5, 1.5)) }
        register(MeshLOD.self) { MeshLOD() }
        // Big worlds: merged far meshes for a group, draw distance categories and their distances.
        register(HLODCluster.self) { HLODCluster() }
        register(DrawDistance.self) { DrawDistance() }
        register(DrawDistanceSettings.self) { DrawDistanceSettings() }
        register(GroomRenderer.self) { GroomRenderer() }
        PhysicsWorld.registerComponents()
        register(Collider.self) { Collider(.box(halfExtents: Vec3(0.5, 0.5, 0.5))) }
        register(RigidBody.self) { RigidBody(.dynamic) }
        register(Joint.self) { Joint(.ball) }
        register(CharacterController.self) { CharacterController() }
        // Bodies for a Character Builder humanoid's bones (edit them, or set the character's ragdoll in its .character file).
        register(Ragdoll.self) { Ragdoll(bones: CharacterRig(template: .humanoid).ragdollBones()) }
        // What the entity is made of: a built-in material (edit the name, or a .physmat path).
        register(PhysicsSurface.self) { PhysicsSurface(material: "wood") }
        AudioSystem.registerComponents()
        register(AudioListener.self) { AudioListener() }
        register(AudioEmitter.self) { AudioEmitter() }
        PhysicsWorld2D.registerComponents()
        register(RigidBody2D.self) { RigidBody2D(.dynamic) }
        register(Collider2D.self) { Collider2D(.box(halfExtents: Vec2(0.5, 0.5))) }
        register(Joint2D.self) { Joint2D(.revolute) }
        ParticleSystem.registerComponents()
        register(ParticleEmitter.self) { ParticleEmitter() }
        TextMeshComponents.registerComponents()
        SkeletalAnimation.registerComponents()
        register(TextMesh.self) { TextMesh("Neon", emissiveStrength: 4) }
        register(Decal.self) { Decal() }
        register(Sprite.self) { Sprite(atlas: SpriteAtlasHandle("sprites")) }
        register(SpriteAnimator.self) { SpriteAnimator(clips: [SpriteClip("idle", frames: [0], fps: 12)]) }
        register(Saveable.self) { Saveable() }
        register(Tags.self) { Tags() }
        register(Spin.self) { Spin() }
        register(KeyboardMover.self) { KeyboardMover() }
        register(FieldAnimator.self) { FieldAnimator(tracks: [.wave("Transform.position.y", amplitude: 0.25, frequency: 0.5)]) }
        register(LightFlicker.self) { LightFlicker() }
        ComponentRegistry.register(TilemapLayerSprites.self)  // placed tilemaps' ySort layers
        register(TilemapMotion.self) { TilemapMotion(parallax: Vec2(0.5, 0.5)) }
        register(CameraPath.self) { CameraPath() }
        // A third-person rig; pick its target (it follows its own entity until then).
        register(CameraRig.self) { CameraRig() }
        register(BehaviorTreeRunner.self) { BehaviorTreeRunner() }
        register(BrainRunner.self) { BrainRunner() }
        register(Perception.self) { Perception() }
        register(PerceptionTarget.self) { PerceptionTarget() }
        register(NavigationArea.self) { NavigationArea() }
        register(NavigationLink.self) { NavigationLink() }
        register(DialoguePlayer.self) { DialoguePlayer() }
        register(UILayoutPlayer.self) { UILayoutPlayer() }
        register(TimelinePlayer.self) { TimelinePlayer() }
        register(PathFollower.self) { PathFollower() }
        register(Animator.self) { Animator(targets: [], restPose: [], stateMachine: AnimationStateMachine(states: [])) }
        // Gameplay (EngineScene/Gameplay): damage and interaction.
        GameplayComponents.register()
        register(Health.self) { Health() }
        register(Hurtbox.self) { Hurtbox() }
        register(Hitbox.self) { Hitbox() }
        register(Interactable.self) { Interactable() }
        register(Interactor.self) { Interactor() }
        register(Door.self) { Door() }
        register(Lever.self) { Lever() }
        register(Container.self) { Container() }
        register(Pickup.self) { Pickup() }
        register(CraftingStation.self) { CraftingStation() }
        // Stats, modifiers and resource pools (Attributes.swift); VisibleStats is kept up to date by the system.
        register(Attributes.self) { Attributes(pools: [ResourcePool(name: "mana", regen: [ResourceRegen(amount: 5, when: .outOfCombat)])]) }
        register(VisibleStats.self) { VisibleStats() }
        // Abilities (Gameplay/Abilities): a caster's spellbook, a summoned pet.
        register(Caster.self) { Caster() }
        register(Pet.self) { Pet() }
        // Weapons (Gameplay/Weapons, Roadmap 6B): a wielder's weapon, spare rounds and aim.
        register(Weapon.self) { Weapon() }
        // Targeting (Gameplay/Targeting): a unit's selected targets; an NPC's threat table.
        register(Target.self) { Target() }
        register(Threat.self) { Threat() }
        // Items (Gameplay/Items): a character's bags and equipment, what others see of it, items to loot.
        register(Inventory.self) { Inventory() }
        register(EquipmentVisuals.self) { EquipmentVisuals() }
        // Characters built at run time from a race and sliders (ACRO_NEEDS 31; the "appearance" system).
        register(CharacterAppearance.self) { CharacterAppearance() }
        register(Loot.self) { Loot() }
        register(LootDropper.self) { LootDropper(table: "Loot/Wolf.loot") }
        register(Vendor.self) { Vendor(file: "Vendors/General Goods.vendor") }
        // MMO NPCs (Gameplay/NPC): a mob's aggro, leash and flee settings; a spawner; a boss encounter area.
        register(MobBehavior.self) { MobBehavior() }
        register(Spawner.self) { Spawner(SpawnerDefinition(count: 3)) }
        register(EncounterArea.self) { EncounterArea() }
        // Instances (Gameplay/Instances): a portal into (or out of) an instanced map; a battleground capture point.
        register(InstancePortal.self) { InstancePortal(map: "dungeon") }
        register(CapturePoint.self) { CapturePoint() }
        // Quests (Gameplay/Quests): an entity only some players see (per-player phasing).
        register(Phase.self) { Phase(quest: "wolfCull", state: .turnedIn) }
        // Maps (Gameplay/Map): how an entity shows on the minimap and world map; a player's discovered areas.
        register(MapIcon.self) { MapIcon(kind: "auto") }
        register(MapDiscovery.self) { MapDiscovery() }
        ComponentRegistry.register(VisualScript.self)
        register(VisualScript.self) { VisualScript() }
        // Visual scripts list component fields from the same defaults Add Component uses.
        VisualScriptNodes.componentDefaults = { EditorComponentCatalog.makeDefault(named: $0) }
    }

    /// Makes the component type registered as `name` addable, created by `make` (game modules,
    /// whose types are only known as `any Component.Type`). Register the type first.
    public static func register(named name: String, make: @escaping () -> any Component) {
        factories[name] = make
        ComponentRegistry.setDefault(named: name, make)
    }

    /// Makes the named components unaddable again (a game module was unloaded). Doesn't
    /// unregister them from `ComponentRegistry`.
    public static func unregister(_ names: some Sequence<String>) {
        for name in names { factories[name] = nil }
    }

    /// A new default value of the component registered as `name`, or nil if it has no factory.
    public static func makeDefault(named name: String) -> (any Component)? {
        factories[name]?()
    }

    /// The names `registerBuiltins` made addable (the engine's and editor's), as opposed to game modules'.
    public private(set) static var builtinNames: Set<String> = []

    /// Every addable component name, sorted.
    public static var addableNames: [String] { factories.keys.sorted() }

    /// The addable components `entity` doesn't have yet, sorted.
    public static func addableNames(for entity: Entity, in world: World) -> [String] {
        let present = Set(world.componentTypes(of: entity).map { $0.componentName })
        return addableNames.filter { !present.contains($0) }
    }
}

/// A component with a sensible default value (`init()`), addable with
/// `EditorComponentCatalog.register(_:)`.
public protocol DefaultConstructibleComponent: Component {
    init()
}

extension Spin: DefaultConstructibleComponent {
    public init() { self.init(axis: Vec3(0, 1, 0), speed: 1) }
}

extension KeyboardMover: DefaultConstructibleComponent {
    public init() { self.init(speed: 3) }
}

extension World {
    /// Adds the editor's systems (`KeyboardMover` reading `input`, plus the engine's `addBuiltinAnimationSystems`: `Spin`, `FieldAnimator`, `LightFlicker`, `CameraPath`). They run only
    /// when the world updates, which the editor does in play mode.
    @MainActor public func addEditorSystems(input: Input? = nil) {
        if let input, !systemNames(in: .update).contains("editor.keyboardMover") {
            addSystem("editor.keyboardMover", stage: .update) { world in
                let move = Vec3(input.axis(negative: .a, positive: .d) + input.axis(negative: .left, positive: .right), 0,
                                input.axis(negative: .w, positive: .s) + input.axis(negative: .up, positive: .down))
                let direction = length(move) > 0 ? normalize(move) : .zero
                let dt = world.time.delta
                var bodies: [(Entity, Vec3)] = []
                world.queryMutating(Transform.self, KeyboardMover.self) { entity, transform, mover in
                    if let body = world.get(RigidBody.self, for: entity), body.motion == .dynamic {
                        bodies.append((entity, direction * mover.speed))
                    } else {
                        transform.position += direction * mover.speed * dt
                    }
                }
                // A dynamic body keeps its fall; the mover sets the horizontal velocity.
                for (entity, velocity) in bodies {
                    world.modify(RigidBody.self, for: entity) { body in
                        body.linearVelocity = Vec3(velocity.x, body.linearVelocity.y, velocity.z)
                    }
                }
            }
        }
        addBuiltinAnimationSystems()
    }
}
