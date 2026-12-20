import Engine

/// The one button a builder has for putting its asset to use in the open scene, worded by what
/// it does so every builder says the same thing for the same kind of action:
///
/// - `place`: the asset becomes an entity of its own ("Place in Scene": a mesh, an effect, a
///   terrain, a cutscene's player…);
/// - `applyToSelection`: it goes onto the selected entity ("Apply to Selection": an animation
///   graph, a script, a brain, fur…);
/// - `useInScene`: it becomes a scene-wide setting ("Use in Scene": the sky, the weather, the
///   camera's post-processing).
///
/// In a builder the scene action is the primary (accent) button; in an asset's Inspector, where
/// opening the builder is the primary action, it is a normal one. The MCP commands behind these
/// keep their own names (`vfx.place`, `animGraph.assign`…).
package enum BuilderSceneAction: CaseIterable, Sendable {
    case place
    case applyToSelection
    case useInScene

    package var title: String {
        switch self {
        case .place: "Place in Scene"
        case .applyToSelection: "Apply to Selection"
        case .useInScene: "Use in Scene"
        }
    }

    /// The button, primary (blue) unless `primary` is false.
    @MainActor
    package func button(name: String, primary: Bool = true, action: (() -> Void)? = nil) -> Button {
        Button(title, role: primary ? .primary : .normal, name: name, action: action)
    }
}
