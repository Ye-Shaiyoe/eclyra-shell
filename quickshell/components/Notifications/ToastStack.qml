import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// Ephemeral popup toast stack (max 3 simultaneous, auto-dismisses cleanly).
PanelWindow {
    id: win

    visible: NotificationService.activePopups.length > 0 && !NotificationService.dnd

    anchors {
        top: true
        right: true
    }
    margins.top: Settings.panelHeight + Settings.panelMarginTop + 10
    margins.right: Settings.panelMarginH + 4

    implicitWidth: 320
    implicitHeight: Math.max(10, col.implicitHeight)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:toasts"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Column {
        id: col
        width: parent.width
        spacing: 8

        Repeater {
            model: NotificationService.activePopups

            delegate: Surface {
                id: card
                required property var modelData

                width: col.width
                height: cardCol.implicitHeight + 20
                elevated: true
                activeOutline: modelData.urgency === 2
                opacity: 0.0
                Component.onCompleted: opacity = 1.0
                Behavior on opacity { NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic } }

                Timer {
                    interval: modelData.urgency === 2 ? 9000 : 4800
                    running: true
                    repeat: false
                    onTriggered: NotificationService.dismissPopup(card.modelData.uid)
                }

                Column {
                    id: cardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    spacing: 4

                    Row {
                        width: parent.width
                        spacing: 6

                        Icon {
                            glyph: card.modelData.urgency === 2 ? "󰀦" : "󰂚"
                            size: 12
                            iconColor: card.modelData.urgency === 2 ? Theme.error : Theme.primary
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: card.modelData.appName
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            width: parent.width - 68
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: card.modelData.time
                            color: Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: 9
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Icon {
                            glyph: "󰅖"
                            size: 11
                            iconColor: closeMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                            anchors.verticalCenter: parent.verticalCenter
                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationService.dismissPopup(card.modelData.uid)
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        text: card.modelData.summary
                        color: Theme.textPrimary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontSm
                        font.weight: Font.DemiBold
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: card.modelData.body.length > 0
                        width: parent.width
                        text: card.modelData.body
                        color: Theme.textSecondary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontXs
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
