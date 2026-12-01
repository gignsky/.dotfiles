import QtQuick

// Text in the bar's typeface. Colour defaults to "on the backdrop"; blocks
// override it to Theme.textOnBlock.
Text {
    font.family: Theme.font
    font.styleName: Theme.fontStyle
    font.pixelSize: Theme.fontSize
    font.capitalization: Theme.allCaps ? Font.AllUppercase : Font.MixedCase
    color: Theme.textOnBg
    verticalAlignment: Text.AlignVCenter
}
