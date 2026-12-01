import QtQuick

// Memory in use (total minus available) over the total, in GiB.
Block {
    blockColor: Theme.memory
    icon: Icons.memory
    label: Stats.memUsedGiB.toFixed(1) + "/" + Stats.memTotalGiB.toFixed(0) + "G"
}
