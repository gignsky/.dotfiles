import QtQuick

// One glyph from the icon font. Pass a code point from Icons.qml as `text`.
Text {
    font.family: Theme.iconFont
    font.styleName: Theme.iconStyle
    font.pixelSize: Theme.iconSize
    color: Theme.textOnBg
    verticalAlignment: Text.AlignVCenter
}
