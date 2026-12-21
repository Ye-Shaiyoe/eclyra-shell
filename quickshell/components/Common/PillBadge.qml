import QtQuick
import "../../config"

Rectangle {
    id: root

    property string text: ""
    property string icon: ""
    property color accent: Theme.primary
    property bool subtle: true

    implicitWidth: row.implicitWidth + 14
    implicitHeight: 20
    radius: Theme.radiusPill
    color: subtle ? Theme.withAlpha(accent, Theme.isDark ? 0.14 : 0.11) : accent
    border.width: subtle ? 1 : 0
    border.color: Theme.withAlpha(accent, 0.28)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5

        Icon {
            visible: root.icon.length > 0
            glyph: root.icon
            size: 11
            iconColor: root.subtle ? root.accent : Theme.textOnPrimary
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            visible: root.text.length > 0
            text: root.text
            color: root.subtle ? root.accent : Theme.textOnPrimary
            font.family: Theme.fontBody
            font.pixelSize: Theme.fontXs
            font.weight: Font.Medium
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
