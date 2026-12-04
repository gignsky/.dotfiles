pragma Singleton
import Quickshell

// Every glyph the bar uses, from one font (see Theme.iconFont). To change
// an icon, change the code point here; the modules only know the names.
// Code points are Font Awesome 7 Free, Solid style.
Singleton {
    readonly property string volumeHigh: ""
    readonly property string volumeLow: ""
    readonly property string volumeMuted: ""
    readonly property string wifi: ""
    readonly property string ethernet: ""
    readonly property string offline: ""
    readonly property string download: ""
    readonly property string upload: ""
    readonly property string cpu: ""
    readonly property string memory: ""
    readonly property string gpu: ""
    readonly property string temperature: ""
    readonly property string disk: ""
    readonly property string batteryFull: ""
    readonly property string batteryThreeQuarters: ""
    readonly property string batteryHalf: ""
    readonly property string batteryQuarter: ""
    readonly property string batteryEmpty: ""
    readonly property string charging: ""
    readonly property string backlight: ""
    readonly property string powerSaver: ""
    readonly property string balanced: ""
    readonly property string performance: ""
    readonly property string bell: ""
    readonly property string bellSlash: ""
    readonly property string calendar: ""
    readonly property string clock: ""
    readonly property string check: ""
    readonly property string chevronLeft: ""
    readonly property string chevronRight: ""
    readonly property string window: ""
    readonly property string power: ""
    readonly property string readyRoom: ""
}
