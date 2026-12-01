import Quickshell
import QtQuick
import QtQuick.Controls

// Date and time, as a pill in the centre of the bar. Click for a calendar;
// the chevrons page through months and the title jumps back to today.
Block {
    id: clock

    pill: true
    blockColor: Theme.clock
    icon: Icons.clock
    label: Qt.formatDateTime(time.date, "MM/dd hh:mm AP")
    onClicked: calendar.open = !calendar.open

    SystemClock {
        id: time
        precision: SystemClock.Minutes
    }

    BarPopup {
        id: calendar
        anchorItem: clock

        property date shown: new Date()
        onOpenChanged: if (open)
            shown = new Date()

        function page(months) {
            shown = new Date(shown.getFullYear(), shown.getMonth() + months, 1);
        }

        Item {
            width: grid.width
            height: Theme.blockHeight

            BarIcon {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: Icons.chevronLeft
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    onClicked: calendar.page(-1)
                }
            }
            BarText {
                anchors.centerIn: parent
                text: Qt.formatDate(calendar.shown, "MMMM yyyy")
                MouseArea {
                    anchors.fill: parent
                    onClicked: calendar.shown = new Date()
                }
            }
            BarIcon {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Icons.chevronRight
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    onClicked: calendar.page(1)
                }
            }
        }

        DayOfWeekRow {
            locale: grid.locale
            width: grid.width
            delegate: BarText {
                required property var model
                text: model.shortName
                color: Theme.textOnBgDim
                horizontalAlignment: Text.AlignHCenter
            }
        }

        MonthGrid {
            id: grid
            month: calendar.shown.getMonth()
            year: calendar.shown.getFullYear()
            spacing: 2
            width: 7 * 32

            delegate: Rectangle {
                required property var model

                width: 30
                height: 24
                radius: 12
                color: model.today ? Theme.popupHighlight : "transparent"

                BarText {
                    anchors.centerIn: parent
                    text: model.day
                    color: model.today ? Theme.textOnBlock : model.month === grid.month ? Theme.textOnBg : Theme.textOnBgDim
                }
            }
        }
    }
}
