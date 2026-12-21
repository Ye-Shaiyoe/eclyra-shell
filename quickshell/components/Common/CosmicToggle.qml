import QtQuick
import "../../config"

Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property bool active: false
    property bool available: true
    property bool showArrow: false

    signal clicked()
    signal arrowClicked()

    implicitHeight: 54
    radius: Theme.radiusMd
    opacity: available ? 1.0 : 0.55

    color: {
        if (!available) return Theme.surfaceSoft;
        if (mainMouse.pressed) return Theme.pressed;
        if (active) return Theme.active;
        if (mainMouse.containsMouse) return Theme.hover;
        return Theme.surfaceSoft;
    }

    border.width: 1
    border.color: active ? Theme.borderStrong : Theme.border

    Behavior on color { ColorAnimation { duration: Theme.animFast } }
    Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

    Row {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: root.showArrow ? 6 : 10
        spacing: 9

        Rectangle {
            width: 30
            height: 30
            radius: Theme.radiusSm
            anchors.verticalCenter: parent.verticalCenter
            color: root.active ? Theme.primary : Theme.withAlpha(Theme.textSecondary, 0.14)

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Icon {
                anchors.centerIn: parent
                glyph: root.icon
                size: 14
                iconColor: root.active ? Theme.textOnPrimary : Theme.textPrimary
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 39 - (root.showArrow ? 30 : 0)
            spacing: 1

            Text {
                width: parent.width
                text: root.title
                color: Theme.textPrimary
                font.family: Theme.fontBody
                font.pixelSize: Theme.fontSm
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                visible: root.subtitle.length > 0
                text: root.subtitle
                color: root.active ? Theme.secondary : Theme.textSecondary
                font.family: Theme.fontBody
                font.pixelSize: Theme.fontXs
                elide: Text.ElideRight
            }
        }

        Rectangle {
            visible: root.showArrow
            width: 24
            height: 32
            radius: Theme.radiusSm
            anchors.verticalCenter: parent.verticalCenter
            color: arrowMouse.containsMouse ? Theme.hover : "transparent"

            Icon {
                anchors.centerIn: parent
                glyph: "󰅂"
                size: 13
                iconColor: Theme.textSecondary
            }

            MouseArea {
                id: arrowMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: root.available
                cursorShape: Qt.PointingHandCursor
                onClicked: root.arrowClicked()
            }
        }
    }

    MouseArea {
        id: mainMouse
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.rightMargin: root.showArrow ? 32 : 0
        hoverEnabled: true
        enabled: root.available
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
