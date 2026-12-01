import Quickshell
import Quickshell.Io
import QtQuick

// Screen brightness, from brightnessctl. Wheel changes it in 5% steps.
// Laptops only.
Block {
    id: backlight

    property int percent: 0

    Process {
        id: query
        command: [Config.brightnessctl, "-m"]
        stdout: StdioCollector {
            // device,class,current,percent,max
            onStreamFinished: backlight.percent = parseInt(text.trim().split(",")[3]) || 0
        }
    }

    Process {
        id: set
        onExited: query.running = true
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: query.running = true
    }

    blockColor: Theme.backlight
    icon: Icons.backlight
    label: percent + "%"
    onWheel: event => {
        set.command = [Config.brightnessctl, "set", event.angleDelta.y > 0 ? "5%+" : "5%-"];
        set.running = true;
    }
}
