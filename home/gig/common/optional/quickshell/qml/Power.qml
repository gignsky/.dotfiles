import Quickshell
import Quickshell.Io
import QtQuick

// Power menu: click the block for sleep, hibernate, restart and power off.
// Restart and power off ask first (the popup turns into "Sure?" with Yes and
// Cancel); sleep and hibernate go straight away, they lose nothing.
//
// Hibernate is only offered where the host has swap and a resume device
// (Config.hibernate, from quickshellBar.hibernate). Where it has not, the row
// stays in the menu, greyed, and says so, rather than vanishing quietly.
Block {
    id: power

    // "" while the menu is showing its choices, else the verb being confirmed.
    property string pending: ""

    blockColor: Theme.red
    icon: Icons.power

    Process {
        id: run
        property string verb: ""
        command: [Config.systemctl, verb]
    }

    function go(verb) {
        run.verb = verb;
        run.running = true;
        menu.open = false;
    }

    onClicked: menu.open = !menu.open

    BarPopup {
        id: menu
        anchorItem: power
        onOpenChanged: if (!open)
            power.pending = ""

        // Choices.
        Column {
            spacing: 6
            visible: power.pending === ""

            Repeater {
                model: [
                    {
                        text: "Sleep",
                        verb: "suspend",
                        confirm: false,
                        enabled: true
                    },
                    {
                        text: Config.hibernate ? "Hibernate" : "Hibernate (not on this host)",
                        verb: "hibernate",
                        confirm: false,
                        enabled: Config.hibernate
                    },
                    {
                        text: "Restart",
                        verb: "reboot",
                        confirm: true,
                        enabled: true
                    },
                    {
                        text: "Power off",
                        verb: "poweroff",
                        confirm: true,
                        enabled: true
                    }
                ]

                delegate: Rectangle {
                    required property var modelData

                    width: 220
                    height: 26
                    radius: 13
                    color: modelData.enabled && rowHover.hovered ? Theme.popupHighlight : "transparent"

                    BarText {
                        anchors {
                            left: parent.left
                            leftMargin: 10
                            verticalCenter: parent.verticalCenter
                        }
                        text: modelData.text
                        color: !modelData.enabled ? Theme.textOnBgDim : rowHover.hovered ? Theme.textOnBlock : Theme.textOnBg
                    }

                    HoverHandler {
                        id: rowHover
                    }
                    TapHandler {
                        enabled: modelData.enabled
                        onTapped: {
                            if (modelData.confirm)
                                power.pending = modelData.verb;
                            else
                                power.go(modelData.verb);
                        }
                    }
                }
            }
        }

        // Confirmation.
        Column {
            spacing: 6
            visible: power.pending !== ""

            BarText {
                text: power.pending === "poweroff" ? "Power off now?" : "Restart now?"
                color: Theme.textOnBg
            }

            Repeater {
                model: [
                    {
                        text: "Yes",
                        yes: true
                    },
                    {
                        text: "Cancel",
                        yes: false
                    }
                ]

                delegate: Rectangle {
                    required property var modelData

                    width: 220
                    height: 26
                    radius: 13
                    color: confirmHover.hovered ? Theme.popupHighlight : "transparent"

                    BarText {
                        anchors {
                            left: parent.left
                            leftMargin: 10
                            verticalCenter: parent.verticalCenter
                        }
                        text: modelData.text
                        color: confirmHover.hovered ? Theme.textOnBlock : Theme.textOnBg
                    }

                    HoverHandler {
                        id: confirmHover
                    }
                    TapHandler {
                        onTapped: {
                            if (modelData.yes)
                                power.go(power.pending);
                            else
                                power.pending = "";
                        }
                    }
                }
            }
        }
    }
}
