import QtQuick

// Title of the focused window, in the bar's accent colour straight on the
// backdrop (no block, so a long title stays readable). Elided past
// Theme.titleMaxWidth; hidden when nothing is focused.
Item {
    implicitWidth: title.width
    implicitHeight: Theme.blockHeight
    visible: title.text !== ""

    BarText {
        id: title
        anchors.verticalCenter: parent.verticalCenter
        text: Niri.focusedTitle
        font.capitalization: Font.MixedCase
        elide: Text.ElideRight
        width: Math.min(implicitWidth, Theme.titleMaxWidth)
    }
}
