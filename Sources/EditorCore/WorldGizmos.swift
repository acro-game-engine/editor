import Engine

/// Scene view gizmos for streamed worlds (ACRO_NEEDS 19): the cell borders of the region open
/// in the Scene view (`world.open`) with its outline, the cells of a scene's WorldStreaming world
/// when its `showsCellBounds` is on (or it is selected), and while playing the loaded cells
/// (green: main level, amber: proxy).
@MainActor
enum WorldGizmos {
    static func draw(into draw: DebugDraw, session: EditorSession, labelPosition: (Vec3) -> Vec3, labelSize: Float, labelShadow: Vec4) {
        let yellow = Vec4(1, 0.85, 0.25, 1), grey = Vec4(0.75, 0.75, 0.8, 0.5)
        let thin = DebugDraw.Style(width: 1, depth: .onTop), thick = DebugDraw.Style(width: 2.5, depth: .onTop)
        func square(_ layout: WorldGridLayout, _ low: WorldCell, _ size: Int, _ color: Vec4, _ style: DebugDraw.Style, y: Float = 0.2) {
            let a = layout.minCorner(of: low), s = layout.cellSize * Float(size)
            let p = [Vec3(a.x, y, a.y), Vec3(a.x + s, y, a.y), Vec3(a.x + s, y, a.y + s), Vec3(a.x, y, a.y + s)]
            for i in 0..<4 { draw.line(p[i], p[(i + 1) % 4], color: color, style: style) }
        }

        if let region = session.document.region, let world = session.assets?.worldAsset(of: region.world) {
            let layout = world.layout
            for cell in layout.cells(inRegion: region.region) {
                square(layout, cell, 1, grey, thin)
                let center = layout.center(of: cell, y: 1)
                draw.text("\(cell.fileName)", at: labelPosition(center), color: grey, size: labelSize, shadow: labelShadow)
            }
            let first = WorldCell(region.region.x * layout.regionSize, region.region.z * layout.regionSize)
            square(layout, first, layout.regionSize, yellow, thick, y: 0.3)
        }

        if session.isPlaying, let streaming = session.gameWorld.worldStreaming {
            let layout = streaming.streamer.layout
            for (cell, level, state) in streaming.streamer.tracked where state == .loaded && level != 1 {
                square(layout, cell, 1, level == 0 ? Vec4(0.3, 1, 0.4, 0.9) : Vec4(1, 0.65, 0.2, 0.9), thin, y: 0.4)
            }
            return
        }
        let world = session.world
        guard world.count(of: WorldStreaming.self) > 0 else { return }
        let selected = Set(session.selection.entities(in: world))
        var shown: [String] = []
        world.query(WorldStreaming.self) { entity, s in if s.showsCellBounds || selected.contains(entity) { shown.append(s.world) } }
        for key in shown {
            guard let world = session.assets?.worldAsset(key)?.world, let bounds = world.effectiveBounds else { continue }
            let listed = Set(world.cells.map(\.cell))
            for cell in bounds.cells where listed.contains(cell) { square(world.layout, cell, 1, grey, thin) }
            let r = world.layout.regionSize
            for region in Set(bounds.cells.map { world.layout.region(of: $0) }) {
                square(world.layout, WorldCell(region.x * r, region.z * r), r, yellow * Vec4(1, 1, 1, 0.6), thin, y: 0.3)
            }
        }
    }
}
