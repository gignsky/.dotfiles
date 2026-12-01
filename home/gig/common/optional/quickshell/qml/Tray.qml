import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

// The system tray. Left click activates, middle click is the secondary
// action, right click opens the item's menu, the wheel scrolls it.
Row {
    spacing: 2

    Repeater {
        model: SystemTray.items

        delegate: Item {
            id: tray

            required property SystemTrayItem modelData

            width: Theme.blockHeight
            height: Theme.blockHeight

            IconImage {
                anchors.centerIn: parent
                source: tray.modelData.icon
                implicitSize: 16
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: event => {
                    if (event.button === Qt.LeftButton)
                        tray.modelData.activate();
                    else if (event.button === Qt.MiddleButton)
                        tray.modelData.secondaryActivate();
                    else if (tray.modelData.hasMenu)
                        trayMenu.open();
                }
                onWheel: event => tray.modelData.scroll(event.angleDelta.y, false)
            }

            QsMenuAnchor {
                id: trayMenu
                menu: tray.modelData.menu
                anchor.item: tray
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
            }
        }
    }
}
