import QtQuick
import "../../config"

Rectangle {
    id: root

    property string text: ""
    property string icon: ""
    property bool active: false
    property bool danger: false
    property bool compact: false
    property int fontSize: Theme.fontSm
    property int iconSize: compact ? 13 : 14
    property color accentColor: danger ? Theme.error : Theme.primary
    property alias hovered: mouse.containsMouse

    signal clicked()
    signal rightClicked()

    implicitWidth: contentRow.implicitWidth + (compact ? 14 : 20)
    implicitHeight: compact ? 24 : 30
    radius: compact ? Theme.radiusSm : Theme.radiusMd

    color: {
        if (mouse.pressed) return Theme.pressed;
        if (root.active) return Theme.withAlpha(root.accentColor, Theme.isDark ? 0.18 : 0.13);
        if (mouse.containsMouse) return Theme.hover;
        return "transparent";
    }
    border.width: (root.active || (root.danger && mouse.containsMouse)) ? 1 : 0
    border.color: Theme.withAlpha(root.accentColor, root.active ? 0.42 : 0.35)

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: (root.icon.length > 0 && root.text.length > 0) ? 6 : 0

        Icon {
            visible: root.icon.length > 0
            glyph: root.icon
            size: root.iconSize
            iconColor: root.active || root.danger ? root.accentColor : (mouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            visible: root.text.length > 0
            text: root.text
            color: root.active ? Theme.textPrimary : (root.danger ? Theme.error : Theme.textPrimary)
            font.family: Theme.fontBody
            font.pixelSize: root.fontSize
            font.weight: root.active ? Font.DemiBold : Font.Medium
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.RightButton) {
                root.rightClicked();
            } else {
                root.clicked();
            }
        }
    }
}
