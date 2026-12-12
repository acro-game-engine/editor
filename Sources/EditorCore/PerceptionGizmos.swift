import Engine
import Foundation

/// Scene view gizmos for NPC perception (Roadmap 7B, EngineGameplay's Perception.swift): a
/// selected NPC's sight cone (its range, field of view and the all-around near circle) and its
/// hearing radius for a sound at `perception.audioLoudness`. While playing, every NPC that
/// perceives something shows its cone tinted by how aware it is (green unaware, gold
/// suspicious, red sure), a line to the last known position of what it is most aware of, and
/// recent sounds show how far they carry.
@MainActor
enum PerceptionGizmos {
    static func draw(into draw: DebugDraw, session: EditorSession, labelPosition: (Vec3) -> Vec3, labelSize: Float, labelShadow: Vec4) {
        let world = session.world
        guard world.count(of: Perception.self) > 0 else { return }
        let selected = Set(session.selection.entities(in: world))
        let up = Vec3(0, 1, 0)
        let green = Vec4(0.45, 0.9, 0.45, 1), gold = Vec4(1, 0.8, 0.25, 1), red = Vec4(1, 0.35, 0.3, 1), blue = Vec4(0.45, 0.7, 1, 0.8)
        let playing = session.isPlaying

        var npcs: [(Entity, Perception)] = []
        world.query(Perception.self) { entity, perception in npcs.append((entity, perception)) }
        for (npc, settings) in npcs {
            let state = world.perceptionState(of: npc)
            let isSelected = selected.contains(npc)
            guard isSelected || (playing && (state?.awareness ?? 0) > 0) else { continue }
            let matrix = world.worldMatrix(of: npc)
            let origin = Vec3(matrix.c3.x, matrix.c3.y, matrix.c3.z)
            let eye = origin + up * settings.eyeHeight
            var forward = -Vec3(matrix.c2.x, 0, matrix.c2.z)
            forward = length(forward) > 1e-5 ? normalize(forward) : Vec3(0, 0, -1)
            let awareness = state?.awareness ?? 0
            let color: Vec4 = switch settings.level(awareness) {
            case 2: red
            case 1: gold
            default: green
            }
            let style = DebugDraw.Style(width: isSelected ? 2 : 1, depth: .onTop)
            cone(draw, eye: eye, forward: forward, range: settings.sightRange, fov: settings.fov, color: color, style: style)
            if settings.nearRange > 0 { draw.circle(center: origin, normal: up, radius: settings.nearRange, color: color * Vec4(1, 1, 1, 0.6), style: style) }
            if isSelected, settings.hearing > 0 {
                let reach = world.perception.audioLoudness * settings.hearing
                draw.circle(center: origin, normal: up, radius: reach, color: blue, segments: 64, style: DebugDraw.Style(width: 1, depth: .onTop))
            }
            if let top = state?.top {
                draw.line(eye, top.position + up * 0.1, color: color, style: style)
                draw.sphere(center: top.position + up * 0.1, radius: 0.2, color: color, segments: 10, style: style)
            }
            if isSelected {
                var label = "\(session.displayName(of: npc)) · sight \(Int(settings.sightRange)) m \(Int(settings.fov))°"
                if let state { label += String(format: " · aware %.2f", awareness) + (state.top.map { " (\($0.sense.rawValue))" } ?? "") }
                draw.text(label, at: labelPosition(eye), color: color, size: labelSize, shadow: labelShadow)
            }
        }
        // Recent sounds and how far they carry.
        guard playing else { return }
        let now = world.perception.clock
        for sound in world.perception.sounds where now - sound.time < 1 {
            let fade = Float(1 - (now - sound.time))
            draw.circle(center: sound.position, normal: up, radius: sound.loudness, color: blue * Vec4(1, 1, 1, fade), segments: 48,
                        style: DebugDraw.Style(width: 1, depth: .onTop))
        }
    }

    /// A sight cone on the ground plane at eye height: the two edges and the arc (a full circle at 360°).
    static func cone(_ draw: DebugDraw, eye: Vec3, forward: Vec3, range: Float, fov: Float, color: Vec4, style: DebugDraw.Style) {
        guard range > 0 else { return }
        let half = min(max(fov, 0), 360) * .pi / 360
        if half >= .pi - 1e-3 {
            draw.circle(center: eye, normal: Vec3(0, 1, 0), radius: range, color: color, segments: 48, style: style)
            return
        }
        func direction(_ angle: Float) -> Vec3 {
            let c = cos(angle), s = sin(angle)
            return Vec3(forward.x * c - forward.z * s, 0, forward.x * s + forward.z * c)
        }
        let segments = max(4, Int(half * 16))
        var previous = eye + direction(-half) * range
        draw.line(eye, previous, color: color, style: style)
        for i in 1...segments {
            let point = eye + direction(-half + 2 * half * Float(i) / Float(segments)) * range
            draw.line(previous, point, color: color, style: style)
            previous = point
        }
        draw.line(eye, previous, color: color, style: style)
    }
}
