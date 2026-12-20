import EngineMCP
import Foundation
import Testing
@testable import EditorCore
@testable import EditorBuildersLogic
@testable import Engine
@testable import EngineCore
@testable import EngineScene
@testable import EngineUI

// Layout of the builders' shared chrome (header toolbar, table columns, placement) and of the
// Inspector's label column at large UI scales: the fixes of the 2026-12 UI audit
// (Scripts/ui-audit/ui-audit.py shots 02-noproject-builder-*, 06-game-builder-*, 05-uiscale-*).

@MainActor private func makeApp(_ size: Vec2, uiScale: Float? = nil) -> EditorApp {
    var options = EditorOptions(deterministic: true)
    options.uiScale = uiScale
    let app = EditorApp(options: options)
    app.setupWithoutWindow(size: size, scale: 1)
    return app
}

/// Runs an MCP tool on `app` and lays the UI out again.
@MainActor private func call(_ app: EditorApp, _ mcp: EditorMCP, _ connection: MCPMemoryConnection, _ name: String, _ arguments: JSON,
                             sourceLocation: SourceLocation = #_sourceLocation) {
    let id = JSON.string(UUID().uuidString)
    connection.send(["jsonrpc": "2.0", "id": id, "method": "tools/call", "params": ["name": .string(name), "arguments": arguments]])
    mcp.pump()
    let reply = connection.output.take().first { $0["id"] == id } ?? nil
    let result = reply["result"] ?? nil
    #expect(result["isError"] == false, "\(name): \(result["content"]?.arrayValue?.first?["text"] ?? reply)", sourceLocation: sourceLocation)
    app.syncPanels()
}

@MainActor private func connect(_ app: EditorApp) -> (EditorMCP, MCPMemoryConnection) {
    let mcp = EditorMCP(session: app.session)
    mcp.server.log = { _ in }
    let connection = MCPMemoryConnection(inbox: mcp.server.inbox)
    connection.send(["jsonrpc": "2.0", "id": "init", "method": "initialize",
                     "params": ["protocolVersion": "2025-06-18", "capabilities": [:], "clientInfo": ["name": "builder-layout-test"]]])
    mcp.pump()
    _ = connection.output.take()
    return (mcp, connection)
}

@MainActor private func firstWidget(in root: Widget, where matches: (Widget) -> Bool) -> Widget? {
    if matches(root) { return root }
    for child in root.children { if let found = firstWidget(in: child, where: matches) { return found } }
    return nil
}

@MainActor private func builderToolbar(in root: Widget) -> BuilderToolbar? {
    firstWidget(in: root) { $0 is BuilderToolbar } as? BuilderToolbar
}

extension EditorApp {
    /// The builder tabs' workspaces, in `EditorBuilderRegistry.panelOrder`.
    fileprivate var builderWorkspaces: [AnyObject] { builderTabs.map(\.workspace) }
}

@MainActor @Suite struct BuilderLayoutTests {
    /// Every builder's header is a `BuilderToolbar`: in a narrow column its icon (the builder's
    /// own), a readable title and Close stay in view, and controls that don't fit wrap under them
    /// instead of being cut off or drawn over the title.
    @Test func builderHeadersKeepTitleAndCloseInNarrowColumns() throws {
        let app = makeApp(Vec2(1280, 720))
        let (mcp, connection) = connect(app)
        #expect(app.builderTabs.count == EditorBuilderRegistry.panelOrder.count)
        for (module, tab) in zip(EditorBuilderRegistry.modules, app.builderTabs) {
            let id = module.panelID
            call(app, mcp, connection, "panel.open", ["panel": .string(id), "placement": ["edge": "right", "fraction": 0.2]])
            let header = try #require(builderToolbar(in: tab.view), "\(id) has no BuilderToolbar")
            let close = try #require(header.closeButton, "\(id) has no Close")
            let bar = header.frame
            #expect(bar.width > 0 && bar.width <= max(module.minSize.x, 300), "\(id): the column is \(bar.width) wide")
            #expect(close.isEffectivelyVisible && close.frame.x >= bar.x && close.frame.maxX <= bar.maxX + 0.5, "\(id): Close \(close.frame) in \(bar)")
            let title = header.title
            let readable = min(title.measure().x, BuilderToolbar.minimumTitleWidth)
            #expect(title.frame.width >= readable - 0.5, "\(id): title \(title.frame.width) wide, needs \(readable)")
            #expect(!title.frame.intersects(close.frame), "\(id): title under Close")
            let icon = try #require(EditorIcons.panelIconNames[id])
            #expect(title.icon == EditorIcons.named(icon), "\(id): header icon isn't the tab's \(icon)")
            for control in header.controls.children where !control.isHidden && control.frame.width > 0 {
                #expect(control.frame.x >= bar.x - 0.5 && control.frame.maxX <= bar.maxX + 0.5, "\(id): \(control.name) \(control.frame) outside \(bar)")
                #expect(!control.frame.intersects(title.frame) && !control.frame.intersects(close.frame), "\(id): \(control.name) overlaps the title or Close")
            }
            call(app, mcp, connection, "panel.close", ["panel": .string(id)])
        }
    }

    /// A wide header is one row: the controls sit between the title and Close.
    @Test func wideBuilderHeaderIsOneRow() throws {
        let app = makeApp(Vec2(1600, 900))
        let (mcp, connection) = connect(app)
        call(app, mcp, connection, "panel.open", ["panel": .string(EditorLayout.musicBuilder)])
        let index = try #require(EditorBuilderRegistry.modules.firstIndex { $0.panelID == EditorLayout.musicBuilder })
        let header = try #require(builderToolbar(in: app.builderTabs[index].view))
        let close = try #require(header.closeButton)
        for control in header.controls.children where !control.isHidden {
            #expect(abs(control.frame.center.y - close.frame.center.y) < 1, "\(control.name) is on another row")
            #expect(control.frame.x > header.title.frame.maxX && control.frame.maxX < close.frame.x)
        }
        #expect(header.title.frame.width >= header.title.measure().x - 0.5)
    }

    /// Opening a builder however (panel.open, the Builders menu) puts it where opening a file
    /// does: a tab beside the Scene view, not a narrow column at the right.
    @Test func buildersOpenTabbedWithTheSceneView() {
        let app = makeApp(Vec2(1280, 720))
        let (mcp, connection) = connect(app)
        for id in EditorBuilderRegistry.panelOrder {
            call(app, mcp, connection, "panel.open", ["panel": .string(id)])
            #expect(EditorLayout.shareGroup(in: app.dock.layout, id, EditorLayout.viewport), "\(id) isn't tabbed with the viewport")
            call(app, mcp, connection, "panel.close", ["panel": .string(id)])
        }
    }

    /// Table headers sit over their columns (they were pushed right by a growing spacer), and
    /// the rows' buttons are icons, not "…" (their titles didn't fit).
    @Test func tableHeadersLineUpWithTheirColumns() throws {
        let app = makeApp(Vec2(1600, 900))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("BuilderLayoutTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try #require(app.session.run(ProjectNewCommand.self, .init(path: folder.path)) != nil)
        let (mcp, connection) = connect(app)
        func tab(_ id: String) throws -> Widget {
            let index = try #require(EditorBuilderRegistry.modules.firstIndex { $0.panelID == id })
            return app.builderTabs[index].view
        }

        call(app, mcp, connection, "strings.new", ["name": "Words"])
        call(app, mcp, connection, "strings.open", ["path": "Words.strings"])
        (app.builderWorkspaces.compactMap { $0 as? StringsWorkspace }.first)?.update()
        app.syncPanels()
        let strings = try tab(EditorLayout.stringsBuilder)
        let header = try #require(strings.descendant(named: "stringsHeader"))
        let row = try #require(firstWidget(in: strings) { $0.name.hasPrefix("stringsRow.") })
        #expect(header.children.count == row.children.count)
        for (title, cell) in zip(header.children, row.children) {
            #expect(abs(title.frame.x - cell.frame.x) < 0.5 && abs(title.frame.width - cell.frame.width) < 0.5,
                    "header \(title.name) \(title.frame) over \(cell.name) \(cell.frame)")
        }
        for button in row.children.prefix(2).compactMap({ $0 as? Button }) {
            #expect(button.icon != nil && !button.showsTitle && button.tooltip != nil)
        }

        call(app, mcp, connection, "table.new", ["name": "Items"])
        call(app, mcp, connection, "table.open", ["path": "Items.table"])
        (app.builderWorkspaces.compactMap { $0 as? DataTableWorkspace }.first)?.update()
        app.syncPanels()
        let table = try tab(EditorLayout.dataTable)
        let grid = try #require(table.descendant(named: "dataTableGrid"))
        let tableHeader = try #require(table.descendant(named: "dataTableHeader"))
        let id = try #require(table.descendant(named: "dataTableHeader.id"))
        #expect(tableHeader.children.first?.frame.x ?? .infinity <= grid.contentRect.x + 0.5)
        #expect(id.frame.x < grid.frame.x + 40, "id header at \(id.frame.x), grid at \(grid.frame.x)")
    }

    /// The Inspector's label column follows its width: at UI scale 1.5 and 2 the value fields
    /// keep room for their values (labels ellipsize first) and every editor starts at the same x.
    @Test func inspectorValuesKeepTheirWidthAtLargeUIScales() throws {
        for uiScale: Float in [1, 1.5, 2] {
            let app = makeApp(Vec2(1600, 1000), uiScale: uiScale)
            let cube = try #require(app.session.run(EntityCreateCommand.self, .init(template: .cube, name: "Crate")))
            app.session.run(SelectionSetCommand.self, .init(entities: [cube.entity], primary: cube.entity))
            app.syncPanels()
            var editorX: Float?
            for path in ["Transform.position", "Transform.scale", "MeshRenderer.mesh", "MeshRenderer.material", "MeshRenderer.opacity"] {
                let row = try #require(app.inspector.view.descendant(named: "row.\(path)") as? FieldRow, "\(path) at \(uiScale)")
                let minimum = min(120, row.frame.width - 56 - 6)
                #expect(row.editor.frame.width >= minimum - 0.5, "\(path) at uiScale \(uiScale): value \(row.editor.frame.width) wide in a \(row.frame.width) row")
                #expect(row.label.frame.width <= row.editor.frame.width, "\(path) at uiScale \(uiScale): label wider than its value")
                if let editorX { #expect(abs(row.editor.frame.x - editorX) < 0.5, "\(path) at uiScale \(uiScale): editor out of line") }
                editorX = row.editor.frame.x
            }
        }
    }
}
