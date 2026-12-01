import QtQuick

// This output's niri workspaces, one block each. Click to focus.
//   focused   keyboard focus (one across all outputs)
//   active    the one shown on this output
//   occupied  has windows but is not shown
//   empty
//   urgent    a window there wants attention
// Named workspaces ("minimized") show their name, the rest their index.
Row {
    id: workspaces

    required property string output

    spacing: Theme.gap

    Repeater {
        model: Niri.workspaces.filter(ws => ws.output === workspaces.output).sort((a, b) => a.idx - b.idx)

        delegate: Block {
            required property var modelData

            minWidth: Theme.blockHeight + 6
            label: modelData.name ? modelData.name : String(modelData.idx)
            blockColor: modelData.is_urgent ? Theme.workspaceUrgent : modelData.is_focused ? Theme.workspaceFocused : modelData.is_active ? Theme.workspaceActive : modelData.active_window_id !== null ? Theme.workspaceOccupied : Theme.workspaceEmpty
            onClicked: Niri.focusWorkspace(modelData)
        }
    }
}
