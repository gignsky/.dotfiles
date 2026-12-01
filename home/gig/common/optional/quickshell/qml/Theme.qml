pragma Singleton
import Quickshell
import QtQuick

// The bar's look, in one place. Change colours, fonts or sizes here; nothing
// in the other QML files names a colour or a font directly.
//
// The palette is LCARS-inspired (the Star Trek: TNG computer displays): a
// black backdrop, flat coloured blocks with black type on them, rounded end
// caps on the outer edges of the bar, and clean sans-serif type in capitals.
Singleton {
    // ---- backdrop and type ------------------------------------------------
    readonly property color bg: "#000000"       // the bar and popup backdrop
    readonly property color textOnBlock: "#000000"  // text and icons on a coloured block
    readonly property color textOnBg: "#FF9900"     // text drawn straight on the backdrop
    readonly property color textOnBgDim: "#8888AA"  // secondary text on the backdrop
    readonly property color dim: "#3C3C5A"      // empty / inactive blocks

    // ---- the LCARS colours -------------------------------------------------
    readonly property color orange: "#FF9900"
    readonly property color peach: "#FF9966"
    readonly property color sunflower: "#FFCC66"
    readonly property color violet: "#CC99CC"
    readonly property color lilac: "#9999FF"
    readonly property color ice: "#99CCFF"
    readonly property color red: "#CC6666"

    // ---- which module wears which colour ----------------------------------
    readonly property color endCap: orange
    readonly property color workspaceFocused: orange   // has keyboard focus
    readonly property color workspaceActive: peach     // shown on its output, not focused
    readonly property color workspaceOccupied: lilac   // has windows, not shown
    readonly property color workspaceEmpty: dim
    readonly property color workspaceUrgent: red
    readonly property color clock: sunflower
    readonly property color audio: violet
    readonly property color audioMuted: dim
    readonly property color network: ice
    readonly property color networkDown: ice           // graph: download bars
    readonly property color networkUp: peach           // graph: upload bars
    readonly property color networkOffline: dim
    readonly property color cpu: peach
    readonly property color memory: lilac
    readonly property color gpu: sunflower
    readonly property color disk: violet
    readonly property color diskLow: red
    readonly property color battery: lilac
    readonly property color batteryWarning: sunflower
    readonly property color batteryCritical: red
    readonly property color backlight: sunflower
    readonly property color powerProfile: orange
    readonly property color notifications: lilac
    readonly property color doNotDisturb: red
    readonly property color popupBorder: orange
    readonly property color popupHighlight: orange

    // ---- type --------------------------------------------------------------
    readonly property string font: "DejaVu Sans"
    readonly property string fontStyle: "Condensed Bold"
    readonly property int fontSize: 12
    readonly property bool allCaps: true
    // One icon style everywhere: Font Awesome 7, solid weight. The glyphs
    // themselves are listed in Icons.qml.
    readonly property string iconFont: "Font Awesome 7 Free"
    readonly property string iconStyle: "Solid"
    readonly property int iconSize: 11

    // ---- metrics (logical pixels) -----------------------------------------
    readonly property int barHeight: 30       // the full bar on the main output
    readonly property int slimBarHeight: 26   // the slim bar on the other outputs
    readonly property int blockHeight: 22
    readonly property int blockPadding: 9     // left/right inside a block
    readonly property int gap: 3              // between blocks
    readonly property int endCapWidth: 22
    readonly property int popupPadding: 12
    readonly property int popupRadius: 14
    readonly property int popupBorderWidth: 2
    readonly property int graphBars: 30       // samples in the network graph (one per 2 s)
    readonly property int titleMaxWidth: 420  // focused window title, before eliding

    // ---- motion ------------------------------------------------------------
    // Short and quiet: popups fade, blocks cross-fade when their colour
    // changes. Nothing moves to draw the eye.
    readonly property int fadeMs: 120
}
