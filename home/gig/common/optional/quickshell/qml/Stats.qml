pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// CPU load, memory use and network throughput, sampled every two seconds
// from /proc and shared by every module that shows them. The network
// history feeds the throughput graph (NetGraph.qml).
Singleton {
    id: stats

    readonly property int intervalMs: 2000
    readonly property int historyLength: Theme.graphBars

    property real cpuUsage: 0 // 0..1
    property real memUsedGiB: 0
    property real memTotalGiB: 0
    property real netDownBps: 0 // bytes per second, all interfaces but lo
    property real netUpBps: 0
    property var netDownHistory: Array(historyLength).fill(0) // oldest first
    property var netUpHistory: Array(historyLength).fill(0)

    property real lastIdle: 0
    property real lastTotal: 0
    property real lastRx: -1
    property real lastTx: -1

    FileView {
        id: stat
        path: "/proc/stat"
        blockLoading: true
    }
    FileView {
        id: meminfo
        path: "/proc/meminfo"
        blockLoading: true
    }
    FileView {
        id: netdev
        path: "/proc/net/dev"
        blockLoading: true
    }

    Timer {
        interval: stats.intervalMs
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: stats.sample()
    }

    function sample() {
        for (const f of [stat, meminfo, netdev]) {
            f.reload();
            f.waitForJob();
        }

        // /proc/stat, first line: cpu user nice system idle iowait irq softirq steal ...
        const cpu = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
        const idle = cpu[3] + cpu[4];
        const total = cpu.reduce((a, b) => a + b, 0);
        if (lastTotal > 0 && total > lastTotal)
            cpuUsage = 1 - (idle - lastIdle) / (total - lastTotal);
        lastIdle = idle;
        lastTotal = total;

        // /proc/meminfo, in kB.
        const mem = meminfo.text();
        const memTotal = Number((mem.match(/MemTotal:\s+(\d+)/) || [0, 0])[1]);
        const memAvail = Number((mem.match(/MemAvailable:\s+(\d+)/) || [0, 0])[1]);
        memTotalGiB = memTotal / 1048576;
        memUsedGiB = (memTotal - memAvail) / 1048576;

        // /proc/net/dev: two header lines, then "iface: rx_bytes ... tx_bytes ..."
        let rx = 0;
        let tx = 0;
        for (const line of netdev.text().split("\n").slice(2)) {
            const parts = line.split(":");
            if (parts.length < 2 || parts[0].trim() === "lo")
                continue;
            const cols = parts[1].trim().split(/\s+/).map(Number);
            rx += cols[0];
            tx += cols[8];
        }
        if (lastRx >= 0) {
            const secs = intervalMs / 1000;
            netDownBps = Math.max(0, (rx - lastRx) / secs);
            netUpBps = Math.max(0, (tx - lastTx) / secs);
            netDownHistory = netDownHistory.slice(1).concat([netDownBps]);
            netUpHistory = netUpHistory.slice(1).concat([netUpBps]);
        }
        lastRx = rx;
        lastTx = tx;
    }

    // "0", "812", "3.4K", "1.2M", "1.0G" -- bytes per second, short enough
    // for a block.
    function formatRate(bps) {
        if (bps < 1024)
            return Math.round(bps).toString();
        if (bps < 1048576)
            return (bps / 1024).toFixed(bps < 10240 ? 1 : 0) + "K";
        if (bps < 1073741824)
            return (bps / 1048576).toFixed(1) + "M";
        return (bps / 1073741824).toFixed(1) + "G";
    }
}
