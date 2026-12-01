import QtQuick

// Reserved: a tally of what waits on the Ready Room pad / viewscreen. Not
// wired to anything yet -- the slot exists so the Computer can be given a
// place on the bar without reshaping it. Hidden until then.
Block {
    visible: false
    blockColor: Theme.orange
    icon: Icons.readyRoom
    label: ""
}
