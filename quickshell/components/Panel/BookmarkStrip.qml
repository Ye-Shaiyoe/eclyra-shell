import QtQuick
import "../../config"
import "../../services"
import "../Common"

// Displays DriftWM infinite-canvas bookmarks as compact region chips + zoom pill.
Row {
    id: root

    property bool overviewOpen: false
    signal toggleOverview()

    spacing: 3
    height: 24

    // Bookmarks strip (max 5 visible directly in bar to keep 1366x768 spacious)
    Repeater {
        model: (DriftService.bookmarks || []).slice(0, 5)

        delegate: Rectangle {
            required property var modelData
            readonly property bool isActive: DriftService.activeBookmark === modelData.name

            height: 22
            width: chipRow.implicitWidth + (isActive ? 14 : 11)
            radius: Theme.radiusPill
            anchors.verticalCenter: parent.verticalCenter

            color: {
                if (bmMouse.pressed) return Theme.pressed;
                if (isActive) return Theme.primarySoft;
                if (bmMouse.containsMouse) return Theme.hover;
                return "transparent";
            }
            border.width: isActive ? 1 : 0
            border.color: Theme.withAlpha(Theme.primary, 0.36)

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Row {
                id: chipRow
                anchors.centerIn: parent
                spacing: 4

                Rectangle {
                    width: isActive ? 6 : 4
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: isActive ? Theme.primary : Theme.withAlpha(Theme.textSecondary, 0.65)
                }

                Text {
                    text: modelData.name
                    color: isActive ? Theme.textPrimary : Theme.textSecondary
                    font.family: Theme.fontBody
                    font.pixelSize: Theme.fontXs
                    font.weight: isActive ? Font.DemiBold : Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: bmMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: DriftService.goToBookmark(modelData.name)
            }
        }
    }

    // Fallback when no bookmarks are defined yet
    Text {
        visible: (DriftService.bookmarks || []).length === 0
        text: DriftService.connected ? "canvas" : "driftwm"
        color: Theme.textSecondary
        font.family: Theme.fontBody
        font.pixelSize: Theme.fontXs
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: 4
        rightPadding: 4
    }

    // Hairline divider
    Rectangle {
        width: 1
        height: 12
        color: Theme.border
        anchors.verticalCenter: parent.verticalCenter
    }

    // Zoom pill -> click opens Celestial Canvas Overview, scroll zooms smoothly
    Rectangle {
        height: 22
        width: zoomRow.implicitWidth + 12
        radius: Theme.radiusPill
        anchors.verticalCenter: parent.verticalCenter
        color: root.overviewOpen ? Theme.secondarySoft : (zoomMouse.containsMouse ? Theme.hover : "transparent")
        border.width: root.overviewOpen ? 1 : 0
        border.color: Theme.withAlpha(Theme.secondary, 0.42)

        Row {
            id: zoomRow
            anchors.centerIn: parent
            spacing: 4

            Icon {
                glyph: "󰩭"
                size: 11
                iconColor: root.overviewOpen ? Theme.secondary : Theme.textSecondary
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: DriftService.zoomPercent + "%"
                color: root.overviewOpen ? Theme.textPrimary : Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontXs
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: zoomMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleOverview()
            onWheel: event => {
                const step = event.angleDelta.y > 0 ? 0.1 : -0.1;
                DriftService.setZoom(DriftService.zoom + step);
            }
        }
    }
}
