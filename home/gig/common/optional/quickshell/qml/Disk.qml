import Quickshell.Io
import QtQuick

// Free space on Config.diskMount, checked once a minute. Turns red at 90%
// used: ganoslal's store filled up in October 2026 with no warning.
Block {
    id: disk

    property real freeGiB: 0
    property int usedPercent: 0

    Process {
        id: df
        command: [Config.df, "-P", Config.diskMount]
        stdout: StdioCollector {
            onStreamFinished: {
                // Filesystem 1024-blocks Used Available Capacity Mounted on
                const lines = text.trim().split("\n");
                const cols = lines[lines.length - 1].trim().split(/\s+/);
                if (cols.length < 6)
                    return;
                disk.freeGiB = parseInt(cols[3]) / 1048576;
                disk.usedPercent = parseInt(cols[4]) || 0;
            }
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: df.running = true
    }

    blockColor: usedPercent >= 90 ? Theme.diskLow : Theme.disk
    icon: Icons.disk
    label: `${Math.round(freeGiB)}G free`
}
