import Quickshell
import Quickshell.Io
import QtQuick

// mako's notifications: how many are pending, and the do-not-disturb
// toggle (mako's "do-not-disturb" mode, defined in mako.nix, in which
// notifications queue silently and still count here). Left click toggles
// do-not-disturb, right click dismisses everything pending.
Block {
    id: notifications

    property int count: 0
    property bool doNotDisturb: false

    Process {
        id: list
        command: [Config.makoctl, "list"]
        stdout: StdioCollector {
            onStreamFinished: notifications.count = (text.match(/^Notification \d+:/gm) || []).length
        }
    }

    Process {
        id: mode
        command: [Config.makoctl, "mode"]
        stdout: StdioCollector {
            onStreamFinished: notifications.doNotDisturb = text.split("\n").includes("do-not-disturb")
        }
    }

    Process {
        id: toggle
        command: [Config.makoctl, "mode", "-t", "do-not-disturb"]
        onExited: notifications.refresh()
    }

    Process {
        id: dismiss
        command: [Config.makoctl, "dismiss", "-a"]
        onExited: notifications.refresh()
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: notifications.refresh()
    }

    function refresh() {
        list.running = true;
        mode.running = true;
    }

    blockColor: doNotDisturb ? Theme.doNotDisturb : Theme.notifications
    icon: doNotDisturb ? Icons.bellSlash : Icons.bell
    label: count > 0 ? String(count) : ""
    onClicked: event => {
        if (event.button === Qt.LeftButton)
            toggle.running = true;
        else
            dismiss.running = true;
    }
}
