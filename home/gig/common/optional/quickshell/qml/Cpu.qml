import QtQuick

// CPU load, all cores, over the last sample interval.
Block {
    blockColor: Theme.cpu
    icon: Icons.cpu
    label: Math.round(Stats.cpuUsage * 100) + "%"
    minWidth: 58
}
