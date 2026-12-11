import Engine

/// Scene view gizmos for MMO NPCs (EngineScene/Gameplay/NPC): a spawner's radius and spawn
/// points (rare candidates in gold), an encounter area's circle and its doors, and for selected
/// mobs their aggro radius, and while playing their leash circle around home and a line home
/// while they evade.
@MainActor
enum MobGizmos {
    static func draw(into draw: DebugDraw, session: EditorSession, labelPosition: (Vec3) -> Vec3, labelSize: Float, labelShadow: Vec4) {
        let world = session.world
        let selected = Set(session.selection.entities(in: world))
        let up = Vec3(0, 1, 0)
        let green = Vec4(0.45, 0.9, 0.45, 1), gold = Vec4(1, 0.8, 0.25, 1), red = Vec4(1, 0.4, 0.35, 1)
        let dim = Vec4(0.6, 0.75, 0.6, 0.7), violet = Vec4(0.75, 0.5, 1, 1)
        func position(_ e: Entity) -> Vec3 {
            let c = world.worldMatrix(of: e).c3
            return Vec3(c.x, c.y, c.z)
        }

        var spawners: [Entity] = []
        world.query(Spawner.self) { entity, _ in spawners.append(entity) }
        for spawner in spawners {
            guard let def = world.spawnerDefinition(spawner) else { continue }
            let isSelected = selected.contains(spawner)
            let color = isSelected ? green : dim
            let style = DebugDraw.Style(width: isSelected ? 2 : 1, depth: .onTop)
            let center = position(spawner)
            if def.points.isEmpty, def.radius > 0 { draw.circle(center: center, normal: up, radius: def.radius, color: color, style: style) }
            let matrix = world.worldMatrix(of: spawner)
            for point in def.points {
                let p = matrix * Vec4(point.x, point.y, point.z, 1)
                draw.sphere(center: Vec3(p.x, p.y, p.z), radius: 0.3, color: color, segments: 12, style: style)
            }
            for point in def.rare?.points ?? [] {
                let p = matrix * Vec4(point.x, point.y, point.z, 1)
                draw.sphere(center: Vec3(p.x, p.y, p.z), radius: 0.45, color: gold, segments: 12, style: style)
            }
            if isSelected {
                var label = "\(session.displayName(of: spawner)) · \(def.count)× \(def.prefab.isEmpty ? "(no prefab)" : def.prefab)"
                if let status = world.spawnerStatus(spawner) { label += " · \(status.alive) alive" }
                draw.text(label, at: labelPosition(center), color: color, size: labelSize, shadow: labelShadow)
            }
        }

        var areas: [(Entity, EncounterArea)] = []
        world.query(EncounterArea.self) { entity, area in areas.append((entity, area)) }
        for (entity, area) in areas {
            let isSelected = selected.contains(entity)
            let active = world.encounterStatus(entity)?.phase == .active
            let color = active ? red : (isSelected ? violet : violet * Vec4(1, 1, 1, 0.6))
            let style = DebugDraw.Style(width: isSelected || active ? 2 : 1, depth: .onTop)
            let center = position(entity)
            draw.circle(center: center, normal: up, radius: area.radius, color: color, style: style)
            if area.height > 0 {
                draw.circle(center: center + up * area.height, normal: up, radius: area.radius, color: color, style: style)
                draw.circle(center: center - up * area.height, normal: up, radius: area.radius, color: color, style: style)
            }
            guard isSelected else { continue }
            var doors: [(Entity, String)] = []
            world.query(Name.self) { e, name in if area.doors.contains(name.value) { doors.append((e, name.value)) } }
            for (door, _) in doors { draw.line(center, position(door), color: color, style: style) }
            if let boss = world.resolve(area.boss) { draw.line(center, position(boss), color: red, style: style) }
            draw.text("\(session.displayName(of: entity)) · \(world.encounterStatus(entity)?.phase.rawValue ?? "encounter")",
                      at: labelPosition(center), color: color, size: labelSize, shadow: labelShadow)
        }

        var mobs: [(Entity, MobBehavior)] = []
        world.query(MobBehavior.self) { entity, behavior in mobs.append((entity, behavior)) }
        for (mob, behavior) in mobs {
            let state = world.mobState(of: mob)
            let isSelected = selected.contains(mob)
            guard isSelected || state?.mode == .evading else { continue }
            let style = DebugDraw.Style(width: 1.5, depth: .onTop)
            let here = position(mob)
            if isSelected, behavior.aggressive { draw.circle(center: here, normal: up, radius: behavior.aggroRadius, color: red, style: style) }
            guard let home = state?.home else { continue }
            if isSelected, behavior.leashDistance > 0 {
                draw.circle(center: home, normal: up, radius: behavior.leashDistance, color: gold, segments: 64, style: style)
            }
            if state?.mode == .evading { draw.line(here, home, color: gold, style: style) }
            if isSelected, let state {
                draw.text("\(session.displayName(of: mob)) · \(state.mode.rawValue)", at: labelPosition(here), color: red, size: labelSize,
                          shadow: labelShadow)
            }
        }
    }
}
