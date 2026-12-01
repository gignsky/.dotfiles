import Quickshell.Io
import QtQuick

// One NVIDIA GPU (the one whose name contains Config.gpuMatch): load, VRAM
// in use over total, and temperature. From nvidia-smi every three seconds.
// Workstation hosts only.
Row {
    id: gpu

    property bool found: false
    property int load: 0
    property real memUsedMiB: 0
    property real memTotalMiB: 0
    property int temperature: 0

    spacing: Theme.gap

    Process {
        id: smi
        command: [Config.nvidiaSmi, "--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu", "--format=csv,noheader,nounits"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.split("\n").find(l => l.includes(Config.gpuMatch));
                gpu.found = line !== undefined;
                if (!gpu.found)
                    return;
                const cols = line.split(",").map(c => c.trim());
                gpu.load = parseInt(cols[1]) || 0;
                gpu.memUsedMiB = parseFloat(cols[2]) || 0;
                gpu.memTotalMiB = parseFloat(cols[3]) || 0;
                gpu.temperature = parseInt(cols[4]) || 0;
            }
        }
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: smi.running = true
    }

    Block {
        blockColor: Theme.gpu
        icon: Icons.gpu
        label: gpu.found ? `${gpu.load}% ${(gpu.memUsedMiB / 1024).toFixed(1)}/${Math.round(gpu.memTotalMiB / 1024)}G` : "GPU --"
    }
    Block {
        blockColor: Theme.gpu
        icon: Icons.temperature
        label: gpu.found ? gpu.temperature + "°" : "--"
        visible: gpu.found
    }
}
