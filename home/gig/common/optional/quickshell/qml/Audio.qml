import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

// Volume of the default output. Left click mutes, wheel changes the volume
// in 5% steps, right click opens the list of outputs to pick a default.
Block {
    id: audio

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool ready: sink !== null && sink.audio !== null
    readonly property bool muted: ready && sink.audio.muted
    readonly property real volume: ready ? sink.audio.volume : 0

    // Pipewire nodes carry no volume until bound.
    PwObjectTracker {
        objects: [audio.sink]
    }

    blockColor: muted ? Theme.audioMuted : Theme.audio
    icon: muted ? Icons.volumeMuted : volume < 0.34 ? Icons.volumeLow : Icons.volumeHigh
    label: !ready ? "--" : muted ? "MUTE" : Math.round(volume * 100) + "%"

    onClicked: event => {
        if (event.button === Qt.LeftButton) {
            if (ready)
                sink.audio.muted = !muted;
        } else {
            devices.open = !devices.open;
        }
    }
    onWheel: event => {
        if (!ready)
            return;
        const step = event.angleDelta.y > 0 ? 0.05 : -0.05;
        sink.audio.volume = Math.max(0, Math.min(1, volume + step));
    }

    BarPopup {
        id: devices
        anchorItem: audio

        BarText {
            text: "Output device"
            color: Theme.textOnBgDim
        }

        Repeater {
            model: Pipewire.nodes

            delegate: Rectangle {
                required property PwNode modelData

                readonly property bool isOutput: modelData.isSink && !modelData.isStream && modelData.audio !== null
                readonly property bool current: modelData === Pipewire.defaultAudioSink

                visible: isOutput
                width: 280
                height: 26
                radius: 13
                color: current ? Theme.popupHighlight : rowHover.hovered ? Theme.dim : "transparent"

                BarText {
                    anchors {
                        left: parent.left
                        right: parent.right
                        leftMargin: 10
                        rightMargin: 10
                        verticalCenter: parent.verticalCenter
                    }
                    text: modelData.description || modelData.nickname || modelData.name
                    font.capitalization: Font.MixedCase
                    color: current ? Theme.textOnBlock : Theme.textOnBg
                    elide: Text.ElideRight
                }

                HoverHandler {
                    id: rowHover
                }
                TapHandler {
                    onTapped: Pipewire.preferredDefaultAudioSink = modelData
                }
            }
        }
    }
}
