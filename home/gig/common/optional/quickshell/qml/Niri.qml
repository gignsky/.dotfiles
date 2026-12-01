pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Live state from niri, read once and shared by every bar: the workspaces
// (with which output each is on, and which is active and focused) and the
// windows (for the focused title). Fed by `niri msg --json event-stream`,
// which sends the full state first and then one event per change. If the
// stream ends (niri restarted, socket gone) it is reopened after two seconds.
Singleton {
    id: niri

    // As niri reports them: { id, idx, name, output, is_active, is_focused,
    // is_urgent, active_window_id }.
    property var workspaces: []
    // id -> { id, title, app_id, workspace_id, is_focused, ... }
    property var windows: ({})
    property int focusedWindowId: -1

    readonly property string focusedTitle: {
        const w = windows[focusedWindowId];
        return w ? (w.title || w.app_id || "") : "";
    }

    // Workspaces on one output, in niri's order.
    function workspacesOn(output) {
        return workspaces.filter(ws => ws.output === output).sort((a, b) => a.idx - b.idx);
    }

    // `focus-workspace` takes an index relative to the focused monitor, so
    // focus that workspace's monitor first.
    function focusWorkspace(ws) {
        const ref = ws.name ? ws.name : String(ws.idx);
        Quickshell.execDetached([Config.sh, "-c", `${Config.niri} msg action focus-monitor '${ws.output}' && ${Config.niri} msg action focus-workspace '${ref}'`]);
    }

    Process {
        id: stream
        command: [Config.niri, "msg", "--json", "event-stream"]
        running: true
        stdout: SplitParser {
            onRead: line => niri.handle(JSON.parse(line))
        }
        onExited: retry.start()
    }

    Timer {
        id: retry
        interval: 2000
        onTriggered: stream.running = true
    }

    // Each event carries one key naming it. Arrays and objects are replaced,
    // not mutated, so bindings on them re-evaluate.
    function handle(ev) {
        if (ev.WorkspacesChanged) {
            workspaces = ev.WorkspacesChanged.workspaces;
        } else if (ev.WorkspaceActivated) {
            // Became the active workspace on its output; also the focused
            // one (of all outputs) when `focused` is set.
            const id = ev.WorkspaceActivated.id;
            const focused = ev.WorkspaceActivated.focused;
            const target = workspaces.find(ws => ws.id === id);
            if (!target)
                return;
            workspaces = workspaces.map(ws => Object.assign({}, ws, {
                is_active: ws.output === target.output ? ws.id === id : ws.is_active,
                is_focused: focused ? ws.id === id : ws.is_focused
            }));
        } else if (ev.WorkspaceUrgencyChanged) {
            const id = ev.WorkspaceUrgencyChanged.id;
            const urgent = ev.WorkspaceUrgencyChanged.urgent;
            workspaces = workspaces.map(ws => ws.id === id ? Object.assign({}, ws, {
                is_urgent: urgent
            }) : ws);
        } else if (ev.WorkspaceActiveWindowChanged) {
            const wsId = ev.WorkspaceActiveWindowChanged.workspace_id;
            const winId = ev.WorkspaceActiveWindowChanged.active_window_id;
            workspaces = workspaces.map(ws => ws.id === wsId ? Object.assign({}, ws, {
                active_window_id: winId
            }) : ws);
        } else if (ev.WindowsChanged) {
            const map = {};
            let focused = -1;
            for (const w of ev.WindowsChanged.windows) {
                map[w.id] = w;
                if (w.is_focused)
                    focused = w.id;
            }
            windows = map;
            focusedWindowId = focused;
        } else if (ev.WindowOpenedOrChanged) {
            const w = ev.WindowOpenedOrChanged.window;
            const map = Object.assign({}, windows);
            map[w.id] = w;
            windows = map;
            if (w.is_focused)
                focusedWindowId = w.id;
        } else if (ev.WindowClosed) {
            const id = ev.WindowClosed.id;
            const map = Object.assign({}, windows);
            delete map[id];
            windows = map;
            if (focusedWindowId === id)
                focusedWindowId = -1;
        } else if (ev.WindowFocusChanged) {
            const id = ev.WindowFocusChanged.id;
            focusedWindowId = (id === null || id === undefined) ? -1 : id;
        }
    }
}
