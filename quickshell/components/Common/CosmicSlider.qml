import QtQuick
import "../../config"

Item {
    id: root

    property real value: 0.5
    property real from: 0.0
    property real to: 1.0
    property real step: 0.05
    property color accentColor: Theme.primary
    property bool dragging: mouse.pressed

    signal moved(real newValue)

    implicitHeight: 20
    implicitWidth: 180

    readonly property real normalized: {
        const span = Math.max(0.0001, to - from);
        return Math.max(0, Math.min(1, (value - from) / span));
    }

    function updateFromX(posX: real): void {
        const ratio = Math.max(0, Math.min(1, posX / Math.max(1, track.width)));
        const nextVal = from + ratio * (to - from);
        root.moved(nextVal);
    }

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 6
        radius: Theme.radiusPill
        color: Theme.withAlpha(Theme.textSecondary, Theme.isDark ? 0.22 : 0.18)

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(height, parent.width * root.normalized)
            radius: Theme.radiusPill
            color: root.accentColor
        }
    }

    Rectangle {
        id: knob
        width: (mouse.containsMouse || mouse.pressed) ? 14 : 11
        height: width
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(track.width - width, track.width * root.normalized - width / 2))
        color: Theme.textPrimary
        border.width: 2
        border.color: root.accentColor

        Behavior on width { NumberAnimation { duration: Theme.animFast } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: event => root.updateFromX(event.x)
        onPositionChanged: event => {
            if (pressed) root.updateFromX(event.x);
        }
        onWheel: event => {
            const delta = event.angleDelta.y > 0 ? root.step : -root.step;
            const nextVal = Math.max(root.from, Math.min(root.to, root.value + delta));
            root.moved(nextVal);
        }
    }
}
