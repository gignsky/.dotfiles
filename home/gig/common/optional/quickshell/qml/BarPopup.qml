import Quickshell
import QtQuick

// A popup hanging under a block (the calendar, the audio device list).
// Opens and closes with a short fade, and closes on its own half a second
// after the pointer has left both the block and the popup. Put the content
// inside as children; they stack vertically.
PopupWindow {
    id: popup

    required property Item anchorItem // the Block this hangs under
    property bool open: false
    default property alias content: inner.data

    anchor.item: anchorItem
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: Theme.gap
    color: "transparent"
    implicitWidth: body.implicitWidth
    implicitHeight: body.implicitHeight
    // Stays mapped until the fade-out has finished.
    visible: open || body.opacity > 0

    Rectangle {
        id: body
        anchors.fill: parent
        implicitWidth: inner.implicitWidth + 2 * Theme.popupPadding
        implicitHeight: inner.implicitHeight + 2 * Theme.popupPadding
        color: Theme.bg
        border.color: Theme.popupBorder
        border.width: Theme.popupBorderWidth
        radius: Theme.popupRadius
        opacity: popup.open ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fadeMs
            }
        }

        Column {
            id: inner
            anchors.centerIn: parent
            spacing: 6
        }

        HoverHandler {
            id: hover
        }
    }

    Timer {
        interval: 500
        running: popup.open && !hover.hovered && !popup.anchorItem.hovered
        onTriggered: popup.open = false
    }
}
