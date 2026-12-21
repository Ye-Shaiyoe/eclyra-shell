import QtQuick
import "../../config"
import "../../services"
import "../Common"

Column {
    id: root

    signal backRequested()

    spacing: 10
    width: parent.width

    Component.onCompleted: BluetoothService.refresh()
    // Always stop discovery when leaving pane to save battery/radio
    Component.onDestruction: BluetoothService.setDiscovery(false)

    Row {
        width: parent.width
        spacing: 8

        CosmicButton {
            compact: true
            icon: "󰅁"
            onClicked: root.backRequested()
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 102

            Text {
                text: "Bluetooth"
                color: Theme.textPrimary
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fontLg
                font.weight: Font.DemiBold
            }
            Text {
                text: BluetoothService.discovering ? "Discovering nearby…" : BluetoothService.summary
                color: BluetoothService.discovering ? Theme.secondary : Theme.textSecondary
                font.family: Theme.fontBody
                font.pixelSize: 9
            }
        }

        CosmicButton {
            compact: true
            icon: BluetoothService.powered ? "󰂯" : "󰂲"
            active: BluetoothService.powered
            onClicked: BluetoothService.togglePower()
        }

        CosmicButton {
            compact: true
            icon: "󰑐"
            active: BluetoothService.discovering
            onClicked: BluetoothService.setDiscovery(!BluetoothService.discovering)
        }
    }

    Rectangle {
        visible: !BluetoothService.available || !BluetoothService.powered
        width: parent.width
        height: 84
        radius: Theme.radiusMd
        color: Theme.surfaceSoft

        Text {
            anchors.centerIn: parent
            text: !BluetoothService.available ? "No Bluetooth adapter detected" : "Bluetooth is turned off"
            color: Theme.textSecondary
            font.family: Theme.fontBody
            font.pixelSize: Theme.fontSm
        }
    }

    ListView {
        visible: BluetoothService.available && BluetoothService.powered
        width: parent.width
        height: Math.min(250, Math.max(84, contentHeight))
        clip: true
        spacing: 4
        model: BluetoothService.devices

        delegate: Rectangle {
            required property var modelData
            width: ListView.view.width
            height: 38
            radius: Theme.radiusSm
            color: modelData.connected ? Theme.active : (btMouse.containsMouse ? Theme.hover : Theme.surfaceSoft)
            border.width: modelData.connected ? 1 : 0
            border.color: Theme.borderStrong

            Row {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Icon {
                    glyph: modelData.connected ? "󰂱" : (modelData.paired ? "󰂯" : "󰂰")
                    size: 13
                    iconColor: modelData.connected ? Theme.secondary : Theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                    width: parent.width - 80
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        width: parent.width
                        text: modelData.name
                        color: Theme.textPrimary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontSm
                        elide: Text.ElideRight
                    }

                    Text {
                        text: modelData.connected ? "Connected" : (modelData.paired ? "Paired" : "Available")
                        color: modelData.connected ? Theme.success : Theme.textSecondary
                        font.family: Theme.fontBody
                        font.pixelSize: 9
                    }
                }

                Text {
                    text: modelData.connected ? "Disc." : "Conn."
                    color: Theme.primary
                    font.family: Theme.fontBody
                    font.pixelSize: Theme.fontXs
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: btMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: BluetoothService.connectDevice(modelData.mac, modelData.connected)
            }
        }
    }
}
