import QtQuick
import "../../config"
import "../../services"
import "../Common"

Column {
    id: root

    signal backRequested()

    property string pendingSsid: ""
    property bool needsPassword: false

    spacing: 10
    width: parent.width

    Component.onCompleted: NetworkService.scanWifi()

    // Header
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
                text: "Network"
                color: Theme.textPrimary
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.fontLg
                font.weight: Font.DemiBold
            }
            Text {
                text: NetworkService.ipAddress.length > 0
                    ? (NetworkService.summary + " · " + NetworkService.ipAddress)
                    : NetworkService.summary
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: 9
                elide: Text.ElideRight
                width: parent.width
            }
        }

        CosmicButton {
            compact: true
            icon: NetworkService.wifiEnabled ? "󰤨" : "󰤮"
            active: NetworkService.wifiEnabled
            onClicked: NetworkService.toggleWifi()
        }

        CosmicButton {
            compact: true
            icon: "󰑐"
            onClicked: NetworkService.scanWifi()
        }
    }

    // Status message
    Text {
        visible: NetworkService.statusMessage.length > 0
        text: NetworkService.statusMessage
        color: Theme.secondary
        font.family: Theme.fontBody
        font.pixelSize: Theme.fontXs
    }

    // Optional inline password entry (never logged or saved by ECLYRA)
    Rectangle {
        visible: root.needsPassword && root.pendingSsid.length > 0
        width: parent.width
        height: pwCol.implicitHeight + 16
        radius: Theme.radiusMd
        color: Theme.surfaceSoft
        border.width: 1
        border.color: Theme.borderStrong

        Column {
            id: pwCol
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            Text {
                text: "Password for " + root.pendingSsid
                color: Theme.textPrimary
                font.family: Theme.fontBody
                font.pixelSize: Theme.fontXs
                font.weight: Font.Medium
            }

            Row {
                width: parent.width
                spacing: 6

                Rectangle {
                    width: parent.width - 78
                    height: 28
                    radius: Theme.radiusSm
                    color: Theme.surfaceStrong
                    border.width: 1
                    border.color: Theme.border

                    TextInput {
                        id: pwInput
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Theme.textPrimary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontSm
                        clip: true
                        onAccepted: {
                            NetworkService.connectWifi(root.pendingSsid, text);
                            text = "";
                            root.needsPassword = false;
                            root.pendingSsid = "";
                        }

                        Text {
                            visible: pwInput.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Leave blank if saved"
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                        }
                    }
                }

                CosmicButton {
                    compact: true
                    text: "Join"
                    active: true
                    onClicked: {
                        NetworkService.connectWifi(root.pendingSsid, pwInput.text);
                        pwInput.text = "";
                        root.needsPassword = false;
                        root.pendingSsid = "";
                    }
                }
            }
        }
    }

    // Empty / disabled states
    Rectangle {
        visible: !NetworkService.available || !NetworkService.wifiEnabled
        width: parent.width
        height: 84
        radius: Theme.radiusMd
        color: Theme.surfaceSoft

        Text {
            anchors.centerIn: parent
            text: !NetworkService.available ? "NetworkManager unavailable" : "Wi-Fi is turned off"
            color: Theme.textSecondary
            font.family: Theme.fontBody
            font.pixelSize: Theme.fontSm
        }
    }

    // Scanned Wi-Fi list
    ListView {
        visible: NetworkService.available && NetworkService.wifiEnabled
        width: parent.width
        height: Math.min(250, Math.max(90, contentHeight))
        clip: true
        spacing: 4
        model: NetworkService.networks

        delegate: Rectangle {
            required property var modelData
            width: ListView.view.width
            height: 36
            radius: Theme.radiusSm
            color: modelData.active ? Theme.active : (netMouse.containsMouse ? Theme.hover : Theme.surfaceSoft)
            border.width: modelData.active ? 1 : 0
            border.color: Theme.borderStrong

            Row {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Icon {
                    glyph: modelData.signal >= 70 ? "󰤨" : (modelData.signal >= 40 ? "󰤥" : "󰤟")
                    size: 13
                    iconColor: modelData.active ? Theme.primary : Theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: modelData.ssid
                    color: Theme.textPrimary
                    font.family: Theme.fontBody
                    font.pixelSize: Theme.fontSm
                    font.weight: modelData.active ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                    width: parent.width - 72
                    anchors.verticalCenter: parent.verticalCenter
                }

                Icon {
                    visible: modelData.secured && !modelData.active
                    glyph: "󰌾"
                    size: 11
                    iconColor: Theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: modelData.active ? "●" : (modelData.signal + "%")
                    color: modelData.active ? Theme.success : Theme.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: 10
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: netMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (modelData.active) {
                        NetworkService.disconnectDevice();
                    } else if (modelData.secured) {
                        root.pendingSsid = modelData.ssid;
                        root.needsPassword = true;
                        pwInput.forceActiveFocus();
                    } else {
                        NetworkService.connectWifi(modelData.ssid, "");
                    }
                }
            }
        }
    }
}
