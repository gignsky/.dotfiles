import Quickshell
import QtQuick

// One bar, on one output.
//
//   Full bar (Config.mainOutput):  [cap][workspaces][window title] ... [clock] ... [modules][tray][cap]
//   Slim bar (every other output): [cap][workspaces]               ... [clock]
//
// Modules that only make sense on one kind of host are wrapped in Loaders
// keyed on Config.laptop / Config.workstation, so a host that doesn't have
// them never starts their timers or processes.
PanelWindow {
    id: bar

    required property var modelData // the ShellScreen this bar sits on
    readonly property bool full: modelData.name === Config.mainOutput

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: full ? Theme.barHeight : Theme.slimBarHeight
    color: Theme.bg

    // Left: this output's workspaces, then the focused window's title.
    Row {
        anchors {
            left: parent.left
            leftMargin: Theme.gap
            verticalCenter: parent.verticalCenter
        }
        spacing: Theme.gap

        EndCap {
            isLeft: true
        }
        Workspaces {
            output: bar.modelData.name
        }
        WindowTitle {
            visible: bar.full
        }
    }

    Clock {
        anchors.centerIn: parent
    }

    // Right: the status modules, full bar only.
    Loader {
        active: bar.full
        anchors {
            right: parent.right
            rightMargin: Theme.gap
            verticalCenter: parent.verticalCenter
        }
        sourceComponent: Row {
            spacing: Theme.gap

            ReadyRoomTally {}
            Notifications {}
            Audio {}
            Network {}
            Cpu {}
            Memory {}
            Loader {
                active: Config.workstation
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Gpu {}
            }
            Loader {
                active: Config.workstation
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Disk {}
            }
            Loader {
                active: Config.laptop
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Battery {}
            }
            Loader {
                active: Config.laptop
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Backlight {}
            }
            Loader {
                active: Config.laptop
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: PowerProfile {}
            }
            Tray {}
            Power {}
            EndCap {
                isLeft: false
            }
        }
    }
}
