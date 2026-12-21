import QtQuick
import "../../config"

// Crisp obsidian-translucent surface with 1px luminous border & inner specular top rim.
// Achieves depth without expensive fullscreen Gaussian blur shaders.
Rectangle {
    id: root

    property bool elevated: false
    property bool highlightRim: true
    property bool activeOutline: false
    property color fillColor: elevated ? Theme.surfaceElevated : Theme.surface
    property color rimColor: activeOutline ? Theme.borderStrong : Theme.border

    color: fillColor
    radius: Theme.radiusLg
    border.width: 1
    border.color: rimColor

    Behavior on color {
        ColorAnimation { duration: Theme.animNormal }
    }
    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast }
    }

    // Subtle 1px inner top highlight for clean glass edge perception
    Rectangle {
        visible: root.highlightRim && root.height >= 20 && root.width >= 24
        anchors.top: parent.top
        anchors.topMargin: 1
        anchors.left: parent.left
        anchors.leftMargin: Math.max(8, root.radius)
        anchors.right: parent.right
        anchors.rightMargin: Math.max(8, root.radius)
        height: 1
        color: Theme.rimHighlight
    }
}
