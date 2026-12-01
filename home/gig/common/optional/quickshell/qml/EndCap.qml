import QtQuick

// The rounded cap that closes an LCARS row of blocks, at the far left and
// far right of the bar. Decorative.
Rectangle {
    property bool isLeft: true

    width: Theme.endCapWidth
    height: Theme.blockHeight
    color: Theme.endCap
    topLeftRadius: isLeft ? height / 2 : 0
    bottomLeftRadius: isLeft ? height / 2 : 0
    topRightRadius: isLeft ? 0 : height / 2
    bottomRightRadius: isLeft ? 0 : height / 2
}
