import QtQuick
import "../../config"

// Liquid-glass translucent surface inspired by monolith's Clear Glass aesthetic.
// Uses layered alpha fill + subtle specular sheen gradient + top/bottom glass rims
// so it reads like polished glass both with and without compositor blur.
Rectangle {
    id: root

    property bool elevated: false
    property bool highlightRim: true
    property bool activeOutline: false
    property bool glassSheen: true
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

    // Subtle vertical glass reflection gradient (bright top lip -> clear body)
    Rectangle {
        visible: root.glassSheen && root.height >= 18 && root.width >= 24
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.glassSheenTop }
            GradientStop { position: 0.28; color: Theme.glassSheenMid }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Crisp 1px inner top specular highlight for liquid-glass rim perception
    Rectangle {
        visible: root.highlightRim && root.height >= 18 && root.width >= 24
        anchors.top: parent.top
        anchors.topMargin: 1
        anchors.left: parent.left
        anchors.leftMargin: Math.max(8, root.radius)
        anchors.right: parent.right
        anchors.rightMargin: Math.max(8, root.radius)
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.18; color: Theme.rimHighlight }
            GradientStop { position: 0.82; color: Theme.rimHighlight }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Faint bottom bevel highlight for perceived pane thickness
    Rectangle {
        visible: root.highlightRim && root.height >= 26 && root.width >= 32
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 1
        anchors.left: parent.left
        anchors.leftMargin: Math.max(10, root.radius + 2)
        anchors.right: parent.right
        anchors.rightMargin: Math.max(10, root.radius + 2)
        height: 1
        color: Theme.glassBottomRim
    }
}
