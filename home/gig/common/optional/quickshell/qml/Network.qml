import Quickshell
import Quickshell.Io
import QtQuick

// The connection (wired or Wi-Fi, same format: icon, name, and the signal
// strength when there is one), then download and upload rates, and on
// workstations the throughput graph. Rates come from Stats; the connection
// is asked of NetworkManager every ten seconds through Config.netStatus.
Row {
    id: network

    property string kind: "none" // wifi | ethernet | none
    property string name: ""
    property int signal: 0

    spacing: Theme.gap

    Process {
        id: status
        command: [Config.netStatus]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split("|");
                network.kind = parts[0] || "none";
                network.name = parts[1] || "";
                network.signal = parseInt(parts[2]) || 0;
            }
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: status.running = true
    }

    Block {
        blockColor: network.kind === "none" ? Theme.networkOffline : Theme.network
        icon: network.kind === "wifi" ? Icons.wifi : network.kind === "ethernet" ? Icons.ethernet : Icons.offline
        label: network.kind === "none" ? "offline" : network.kind === "wifi" ? `${network.name} ${network.signal}%` : network.name
    }
    Block {
        blockColor: Theme.network
        icon: Icons.download
        label: Stats.formatRate(Stats.netDownBps)
        minWidth: 64
    }
    Block {
        blockColor: Theme.network
        icon: Icons.upload
        label: Stats.formatRate(Stats.netUpBps)
        minWidth: 64
    }
    Loader {
        active: Config.workstation
        visible: active
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: NetGraph {}
    }
}
