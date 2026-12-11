import Engine

// A game module made of nothing but a script, for ScriptRegistryTests: no hand-written entry
// point, so the generated ScriptRegistry.generated.swift (kept up to date by the tests) is the
// module's only one, and the module is named after the target.

/// Moves its entity along +X.
public struct ScriptRegistryTestsDrifter: Script, Equatable, Sendable {
    public static let componentName = "ScriptRegistryTestsDrifter"
    public var speed: Float = 1

    public init() {}

    public mutating func update(_ context: ScriptContext) {
        context.transform.position.x += speed * context.dt
    }
}
