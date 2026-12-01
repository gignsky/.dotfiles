import Quickshell.Io
import QtQuick

// Battery level and whether it is charging, straight from sysfs
// (Config.battery and Config.adapter), every ten seconds. Laptops only.
Block {
    id: battery

    property bool present: false
    property int percent: 0
    property bool charging: false

    FileView {
        id: capacity
        path: `/sys/class/power_supply/${Config.battery}/capacity`
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: status
        path: `/sys/class/power_supply/${Config.battery}/status`
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: adapter
        path: `/sys/class/power_supply/${Config.adapter}/online`
        blockLoading: true
        printErrors: false
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            for (const f of [capacity, status, adapter]) {
                f.reload();
                f.waitForJob();
            }
            const p = parseInt(capacity.text());
            battery.present = !isNaN(p);
            battery.percent = isNaN(p) ? 0 : p;
            battery.charging = status.text().trim() === "Charging" || adapter.text().trim() === "1";
        }
    }

    blockColor: charging ? Theme.battery : percent <= 10 ? Theme.batteryCritical : percent <= 25 ? Theme.batteryWarning : Theme.battery
    icon: charging ? Icons.charging : percent > 87 ? Icons.batteryFull : percent > 62 ? Icons.batteryThreeQuarters : percent > 37 ? Icons.batteryHalf : percent > 12 ? Icons.batteryQuarter : Icons.batteryEmpty
    label: present ? percent + "%" : "no bat"
}
