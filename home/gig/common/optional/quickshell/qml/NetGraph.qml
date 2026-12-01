import QtQuick

// Throughput over the last minute, one bar per sample: download in one
// colour, upload drawn over it in another. Scaled to the busiest sample in
// view, never below 1 KiB/s so an idle link stays flat.
Rectangle {
    id: graph

    readonly property int bars: Stats.historyLength
    readonly property real peak: Math.max(1024, Math.max(...Stats.netDownHistory), Math.max(...Stats.netUpHistory))

    width: bars * 3 + 3
    height: Theme.blockHeight
    color: Theme.dim

    Row {
        anchors {
            left: parent.left
            bottom: parent.bottom
            margins: 2
        }
        spacing: 1

        Repeater {
            model: graph.bars

            delegate: Item {
                required property int index

                readonly property real down: Stats.netDownHistory[index] || 0
                readonly property real up: Stats.netUpHistory[index] || 0

                width: 2
                height: graph.height - 4

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Math.max(1, parent.height * down / graph.peak)
                    color: Theme.networkDown
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Math.max(1, parent.height * up / graph.peak)
                    color: Theme.networkUp
                }
            }
        }
    }
}
