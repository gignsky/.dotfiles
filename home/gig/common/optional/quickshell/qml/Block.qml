import QtQuick

// One LCARS block: a flat coloured rectangle with an optional icon and a
// short value in black on it. Every module on the bar is a Block or a row
// of them. Clicks and wheel events are re-emitted for the module to handle.
Rectangle {
    id: block

    property string icon: ""
    property string label: ""
    property color blockColor: Theme.orange
    property bool pill: false // rounded at both ends (the clock)
    property int minWidth: 0
    readonly property bool hovered: mouse.containsMouse

    signal clicked(var event)
    signal wheel(var event)

    color: blockColor
    radius: pill ? height / 2 : 0
    implicitHeight: Theme.blockHeight
    implicitWidth: Math.max(minWidth, content.implicitWidth + 2 * Theme.blockPadding)

    // A block that changes state (mute, urgent, do-not-disturb) cross-fades
    // rather than snapping.
    Behavior on color {
        ColorAnimation {
            duration: Theme.fadeMs
        }
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 5

        BarIcon {
            visible: block.icon !== ""
            text: block.icon
            color: Theme.textOnBlock
            anchors.verticalCenter: parent.verticalCenter
        }
        BarText {
            visible: block.label !== ""
            text: block.label
            color: Theme.textOnBlock
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onClicked: event => block.clicked(event)
        onWheel: event => block.wheel(event)
    }
}
