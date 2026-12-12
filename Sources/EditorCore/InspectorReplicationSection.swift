import Engine
import Foundation

// The Replication section under an object's components in the Inspector (Roadmap 4B): what the
// entity sends in network play, marked component by component and field by field instead of
// editing the Replicated component's lists by hand.
//
//   ☑ Replicated                                   ← the entity has a Replicated component
//     ☑ Transform        whole
//     ☑ Health           2 of 7 fields   [Fields]  ← the fields sent, picked below
//         ☐ All Fields
//         ☑ current  ☐ max  ☑ team ...
//     ☐ MeshRenderer
//     ☑ Attributes       owner only
//
// Every change is `net.replicate` (one undo step), which writes the entity's Replicated
// component: `components` and `fields`, as scene files store it.

@MainActor
public final class InspectorReplicationSection {
    public let session: EditorSession
    public let view = VStack(spacing: 3, name: "replicationSection")
    /// The entity has a Replicated component.
    public let toggle = Checkbox("Replicated", name: "replicatedToggle")
    /// Components whose field list is open.
    public private(set) var expanded: Set<String> = []
    private let title = Label("Replication", role: .heading, name: "replicationTitle")
    private let rows = VStack(spacing: 2, padding: EdgeInsets(top: 0, left: 14, bottom: 0, right: 4), name: "replicationRows")
    private var shownID: EntityID?
    private var shown: NetReplicationResult?
    private var shownExpanded: Set<String> = []

    init(session: EditorSession) {
        self.session = session
        title.icon = EditorIcons.named("network")
        toggle.tooltip = "Send this entity to clients in network play (adds or removes its Replicated component)"
        toggle.command = NetReplicateCommand.id.rawValue
        toggle.onChange = { [unowned self] on in
            guard let id = shownID else { return }
            session.run(NetReplicateCommand.self, .init(entity: id, replicated: on))
        }
        let header = HStack(spacing: 8, alignment: .center, [title, Spacer(), toggle])
        view.addChildren([Separator(), header, rows])
    }

    /// Shows `id`'s replication (nil hides the section). Rebuilds only when something changed.
    func refresh(entity: Entity?, id: EntityID?) {
        guard entity != nil, let id, let state = try? session.replicationState(of: id) else {
            if !view.isHidden { view.isHidden = true }
            shownID = nil
            shown = nil
            return
        }
        if view.isHidden { view.isHidden = false }
        if id != shownID { expanded = [] }
        guard id != shownID || state != shown || expanded != shownExpanded else { return }
        shownID = id
        shown = state
        shownExpanded = expanded
        if toggle.isOn != state.replicated { toggle.isOn = state.replicated }
        rows.removeAllChildren()
        rows.isHidden = !state.replicated
        guard state.replicated else { return }
        for component in state.components { addRows(component, entity: id) }
    }

    /// Opens or closes `component`'s field list.
    public func toggleFields(_ component: String) {
        if expanded.contains(component) { expanded.remove(component) } else { expanded.insert(component) }
    }

    private func addRows(_ c: NetReplicatedComponent, entity id: EntityID) {
        let box = Checkbox(c.component, isOn: c.replicated, name: "replicate.\(c.component)")
        box.command = NetReplicateCommand.id.rawValue
        box.tooltip = c.replicated ? "Stop sending \(c.component) to clients" : "Send \(c.component) to clients"
        box.onChange = { [unowned self] on in
            session.run(NetReplicateCommand.self, .init(entity: id, component: c.component, replicated: on))
        }
        box.style.grow = 1
        var notes: [String] = []
        if !c.onEntity { notes.append("not on this entity") }
        if c.ownerOnly { notes.append("owner only") }
        if c.replicated {
            if let fields = c.fields { notes.append("\(fields.count) of \(c.availableFields.count) fields") } else { notes.append("whole") }
        }
        let caption = Label(notes.joined(separator: ", "), role: .caption, name: "replicateNote.\(c.component)")
        var line: [Widget] = [box, caption]
        if c.replicated, !c.availableFields.isEmpty {
            let open = expanded.contains(c.component)
            let fieldsButton = Button(open ? "Hide Fields" : "Fields", name: "replicateFields.\(c.component)")
            fieldsButton.tooltip = "Pick which of \(c.component)'s fields are sent (the rest keep the client's own value)"
            fieldsButton.action = { [unowned self] in toggleFields(c.component) }
            line.append(fieldsButton)
        }
        rows.addChild(HStack(spacing: 6, alignment: .center, name: "replicateRow.\(c.component)", line))
        guard c.replicated, expanded.contains(c.component), !c.availableFields.isEmpty else { return }
        let fieldRows = VStack(spacing: 1, padding: EdgeInsets(top: 0, left: 22, bottom: 2, right: 0), name: "replicateFieldRows.\(c.component)")
        let all = Checkbox("All Fields", isOn: c.fields == nil, name: "replicateAll.\(c.component)")
        all.command = NetReplicateCommand.id.rawValue
        all.onChange = { [unowned self] on in
            // Off: start from every field, so the next click drops one.
            session.run(NetReplicateCommand.self, .init(entity: id, component: c.component, replicated: true,
                                                          fields: on ? [] : c.availableFields))
        }
        fieldRows.addChild(all)
        for field in c.availableFields {
            let sent = c.fields?.contains(field) ?? true
            let fieldBox = Checkbox(field, isOn: sent, name: "replicateField.\(c.component).\(field)")
            fieldBox.command = NetReplicateCommand.id.rawValue
            fieldBox.onChange = { [unowned self] on in
                var fields = c.fields ?? c.availableFields
                if on { if !fields.contains(field) { fields.append(field) } } else { fields.removeAll { $0 == field } }
                let ordered = c.availableFields.filter { fields.contains($0) }
                if ordered.isEmpty {
                    // No field left: the component isn't sent.
                    session.run(NetReplicateCommand.self, .init(entity: id, component: c.component, replicated: false))
                } else {
                    session.run(NetReplicateCommand.self, .init(entity: id, component: c.component, replicated: true,
                                                                  fields: ordered.count == c.availableFields.count ? [] : ordered))
                }
            }
            fieldRows.addChild(fieldBox)
        }
        rows.addChild(fieldRows)
    }
}
