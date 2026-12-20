import Engine

// What the Scene and Game views say about an empty scene. The Scene view gets a small bar at
// its bottom edge ("This scene is empty", Add Camera, Add Cube, ×) that leaves the 3D view free
// to orbit and frame; × hides it until the scene has had entities again. The Game view without
// a camera says so in the middle, with Add Camera. Both run `entity.create` like the
// Hierarchy's empty state, at the Scene view's pivot.

/// The Scene view's empty-scene bar and the Game view's "no camera" state.
@MainActor
final class EmptySceneHints {
    /// Over the Scene view, bottom center, while the scene has no entities.
    let sceneHint: HStack
    /// Over the Game view while the game's world has no camera.
    let gameState: EmptyStateView
    /// × was pressed: the bar stays away until the scene has entities again.
    private(set) var isDismissed = false
    private unowned let session: EditorSession
    private let create: (EntityTemplate) -> Void

    /// `create` makes an entity from a template (the app runs `entity.create` at the Scene view's pivot).
    init(session: EditorSession, create: @escaping (EntityTemplate) -> Void) {
        self.session = session
        self.create = create
        let text = Label("This scene is empty", role: .secondary, name: "sceneEmptyText")
        // Light on the dark bar in every theme (it sits on the scene, like the caption badge).
        text.color = UIColor(hex: 0xf2f4f8)
        let icon = IconView(EditorIcons.named("list-tree"), size: 14, color: UIColor(hex: 0xf2f4f8), name: "sceneEmptyIcon")
        let addCamera = EmptyStateView.button("Add Camera", icon: "video", role: .primary, command: EntityCreateCommand.id,
                                              name: "sceneAddCamera") { create(.camera) }
        addCamera.tooltip = "Create a camera looking at the view's pivot (the Game view shows what it sees)"
        let addCube = EmptyStateView.button("Add Cube", icon: "box", command: EntityCreateCommand.id, name: "sceneAddCube") { create(.cube) }
        addCube.tooltip = "Create a cube at the view's pivot"
        let dismiss = Button("Hide", name: "sceneEmptyDismiss")
        dismiss.icon = EditorIcons.named("x")
        dismiss.showsTitle = false
        dismiss.tooltip = "Hide this until the scene has entities again"
        sceneHint = HStack(spacing: 8, padding: EdgeInsets(horizontal: 10, vertical: 6), name: "sceneEmptyHint",
                           [icon, text, addCamera, addCube, dismiss])
        sceneHint.background = UIColor(0, 0, 0, 0.6)
        sceneHint.cornerRadius = 8
        sceneHint.style.position = .absolute(Anchors(bottom: 14))
        sceneHint.isHidden = true

        let gameCamera = EmptyStateView.button("Add Camera", icon: "video", role: .primary, command: EntityCreateCommand.id,
                                               name: "gameAddCamera") { create(.camera) }
        gameCamera.tooltip = "Create a camera looking at the Scene view's pivot"
        gameState = EmptyStateView(icon: "video", message: "No Camera entity in the scene: add one to see the game here",
                                   actions: [gameCamera], name: "gameNoCamera")
        gameState.style.position = .absolute(.fill())
        gameState.isHidden = true
        dismiss.action = { [unowned self] in
            isDismissed = true
            sceneHint.isHidden = true
        }
    }

    /// Shows or hides both for the scene as it is; call every frame.
    func sync(gameHasCamera: Bool) {
        let empty = session.world.roots.isEmpty
        if !empty { isDismissed = false }
        let showScene = empty && !session.isPlaying && !isDismissed
        if sceneHint.isHidden == showScene { sceneHint.isHidden = !showScene }
        if gameState.isHidden != gameHasCamera { gameState.isHidden = gameHasCamera }
        // A camera made while playing would go into the play copy and vanish on Stop.
        let canAdd = !session.isPlaying
        for button in gameState.buttons.children where button.isEnabled != canAdd { button.isEnabled = canAdd }
    }
}
