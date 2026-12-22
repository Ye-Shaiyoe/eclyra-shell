import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// Notification history & Do-Not-Disturb drawer (lazy-loaded only when open).
PanelWindow {
    id: win

    property bool open: true
    property bool _entered: false
    readonly property bool _shown: open && _entered
    signal closeRequested()

    anchors {
        top: true
        right: true
    }
    margins.top: Settings.panelHeight + Settings.panelMarginTop + 8
    margins.right: Settings.panelMarginH

    implicitWidth: 344
    implicitHeight: Math.min(480, Math.max(190, bodyCol.implicitHeight + 24))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    BackgroundEffect.blurRegion: Region { item: notifCard }

    Component.onCompleted: Qt.callLater(() => { win._entered = true; })

    Surface {
        id: notifCard
        anchors.fill: parent
        focus: true
        opacity: win._shown ? 1.0 : 0.0
        scale: win._shown ? 1.0 : 0.96
        transformOrigin: Item.TopRight
        transform: Translate {
            y: win._shown ? 0 : -10
            Behavior on y { NumberAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose; easing.type: win._shown ? Easing.OutCubic : Easing.InCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: win._shown ? Theme.animNormal : Theme.animClose; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose; easing.type: win._shown ? Easing.OutCubic : Easing.InCubic } }
        Keys.onEscapePressed: win.closeRequested()

        Column {
            id: bodyCol
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Header
            Row {
                width: parent.width
                height: 28

                Text {
                    text: "Notifications"
                    color: Theme.textPrimary
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fontLg
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - actionsRow.width
                }

                Row {
                    id: actionsRow
                    spacing: 4
                    anchors.verticalCenter: parent.verticalCenter

                    CosmicButton {
                        compact: true
                        icon: NotificationService.dnd ? "󰂛" : "󰂚"
                        text: NotificationService.dnd ? "DND" : "On"
                        active: NotificationService.dnd
                        accentColor: Theme.warning
                        onClicked: NotificationService.toggleDnd()
                    }

                    CosmicButton {
                        compact: true
                        icon: "󰃢"
                        visible: NotificationService.history.length > 0
                        onClicked: NotificationService.clearAll()
                    }
                }
            }

            // Empty state
            Rectangle {
                visible: NotificationService.history.length === 0
                width: parent.width
                height: 112
                radius: Theme.radiusMd
                color: Theme.surfaceSoft

                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        glyph: NotificationService.dnd ? "󰂛" : "󰂜"
                        size: 26
                        iconColor: Theme.textSecondary
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    Text {
                        text: NotificationService.dnd ? "Do Not Disturb enabled" : "All caught up"
                        color: Theme.textSecondary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontSm
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }

            // Scrollable history list
            ListView {
                visible: NotificationService.history.length > 0
                width: parent.width
                height: Math.min(390, contentHeight)
                clip: true
                spacing: 6
                model: NotificationService.history

                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: itemCol.implicitHeight + 16
                    radius: Theme.radiusMd
                    color: Theme.surfaceSoft
                    border.width: 1
                    border.color: Theme.border

                    Column {
                        id: itemCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        spacing: 3

                        Row {
                            width: parent.width
                            spacing: 6

                            Text {
                                text: modelData.appName
                                color: Theme.secondary
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.fontXs
                                font.weight: Font.Medium
                                width: parent.width - 54
                                elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.time
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                            }

                            Icon {
                                glyph: "󰅖"
                                size: 11
                                iconColor: delMouse.containsMouse ? Theme.error : Theme.textSecondary
                                MouseArea {
                                    id: delMouse
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.dismissHistory(modelData.uid)
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            text: modelData.summary
                            color: Theme.textPrimary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontSm
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: modelData.body.length > 0
                            width: parent.width
                            text: modelData.body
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
}
