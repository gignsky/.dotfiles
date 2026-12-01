import Quickshell

// Entry point. One Bar per connected output; which kind of bar each output
// gets is decided in Bar.qml from Config.mainOutput.
ShellRoot {
    Variants {
        model: Quickshell.screens
        Bar {}
    }
}
