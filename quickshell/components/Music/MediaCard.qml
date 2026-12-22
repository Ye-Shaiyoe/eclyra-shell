import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// MPRIS Music popup (lazy-loaded; progress timer runs ONLY while open & playing).
PanelWindow {
    id: win

    property bool open: true
    property bool _entered: false
    readonly property bool _shown: open && _entered
    signal closeRequested()

    property real currentPos: MediaService.activePlayer?.position ?? 0

    anchors {
        top: true
        right: true
    }
    margins.top: Settings.panelHeight + Settings.panelMarginTop + 8
    margins.right: Settings.panelMarginH + 12

    implicitWidth: 332
    implicitHeight: bodyCol.implicitHeight + 26
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:music"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    BackgroundEffect.blurRegion: Region { item: mediaCard }

    // Sync position strictly while this popup is mounted & playing
    Timer {
        interval: 1000
        repeat: true
        running: MediaService.playing && MediaService.positionSupported
        onTriggered: {
            if (MediaService.activePlayer) {
                win.currentPos = MediaService.activePlayer.position;
            }
        }
    }

    Connections {
        target: MediaService
        function onTitleChanged() {
            win.currentPos = MediaService.activePlayer?.position ?? 0;
        }
        function onActivePlayerChanged() {
            win.currentPos = MediaService.activePlayer?.position ?? 0;
        }
    }

    Component.onCompleted: Qt.callLater(() => { win._entered = true; })

    Surface {
        id: mediaCard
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
            anchors.margins: 13
            spacing: 11

            // Multi-player switcher (shown only when >1 MPRIS player exists)
            Row {
                visible: MediaService.playerCount > 1
                width: parent.width
                spacing: 5

                Repeater {
                    model: MediaService.players
                    delegate: CosmicButton {
                        required property var modelData
                        required property int index
                        compact: true
                        text: modelData.identity || ("Player " + (index + 1))
                        active: index === MediaService.selectedIndex
                        onClicked: MediaService.selectPlayer(index)
                    }
                }
            }

            // Empty state when no player active
            Rectangle {
                visible: !MediaService.hasPlayer
                width: parent.width
                height: 92
                radius: Theme.radiusMd
                color: Theme.surfaceSoft

                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        glyph: "󰝚"
                        size: 24
                        iconColor: Theme.textSecondary
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    Text {
                        text: "No active media player"
                        color: Theme.textSecondary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontSm
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }

            // Active track header: artwork + metadata
            Row {
                visible: MediaService.hasPlayer
                width: parent.width
                spacing: 12

                Rectangle {
                    width: 68
                    height: 68
                    radius: Theme.radiusMd
                    color: Theme.surfaceSoft
                    border.width: 1
                    border.color: Theme.border
                    clip: true

                    Image {
                        id: artImg
                        anchors.fill: parent
                        source: MediaService.artUrl
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 136
                        sourceSize.height: 136
                        asynchronous: true
                        visible: MediaService.artUrl.length > 0 && status === Image.Ready
                    }

                    Icon {
                        anchors.centerIn: parent
                        visible: !artImg.visible
                        glyph: "󰎆"
                        size: 26
                        iconColor: Theme.primary
                    }
                }

                Column {
                    width: parent.width - 80
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    Text {
                        width: parent.width
                        text: MediaService.title.length > 0 ? MediaService.title : "Untitled Track"
                        color: Theme.textPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fontLg
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: MediaService.artist.length > 0 ? MediaService.artist : MediaService.playerIdentity
                        color: Theme.textSecondary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontSm
                        elide: Text.ElideRight
                    }

                    PillBadge {
                        visible: MediaService.playerIdentity.length > 0
                        text: MediaService.playerIdentity
                        accent: Theme.secondary
                    }
                }
            }

            // Progress bar (only when duration/position supported)
            Column {
                visible: MediaService.hasPlayer && MediaService.positionSupported && MediaService.length > 0
                width: parent.width
                spacing: 4

                CosmicSlider {
                    width: parent.width
                    from: 0
                    to: Math.max(1, MediaService.length)
                    value: win.currentPos
                    accentColor: Theme.primary
                    onMoved: val => {
                        win.currentPos = val;
                        MediaService.seekTo(val);
                    }
                }

                Row {
                    width: parent.width
                    Text {
                        text: MediaService.formatTime(win.currentPos)
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        width: parent.width / 2
                    }
                    Text {
                        text: MediaService.formatTime(MediaService.length)
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 9
                        horizontalAlignment: Text.AlignRight
                        width: parent.width / 2
                    }
                }
            }

            // Transport controls
            Row {
                visible: MediaService.hasPlayer
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                CosmicButton {
                    icon: "󰒮"
                    iconSize: 16
                    onClicked: MediaService.previous()
                }

                Rectangle {
                    width: 40
                    height: 40
                    radius: Theme.radiusPill
                    color: Theme.primary

                    Icon {
                        anchors.centerIn: parent
                        glyph: MediaService.playing ? "󰏤" : "󰐊"
                        size: 18
                        iconColor: Theme.textOnPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.togglePlay()
                    }
                }

                CosmicButton {
                    icon: "󰒭"
                    iconSize: 16
                    onClicked: MediaService.next()
                }
            }

            // Compact volume row
            Row {
                visible: MediaService.hasPlayer && AudioService.available
                width: parent.width
                spacing: 8

                Icon {
                    glyph: AudioService.iconName
                    size: 13
                    iconColor: Theme.textSecondary
                    anchors.verticalCenter: parent.verticalCenter
                }

                CosmicSlider {
                    width: parent.width - 54
                    from: 0
                    to: 1
                    value: Math.min(1, AudioService.volume)
                    accentColor: Theme.secondary
                    anchors.verticalCenter: parent.verticalCenter
                    onMoved: val => AudioService.setVolume(val)
                }

                Text {
                    width: 28
                    horizontalAlignment: Text.AlignRight
                    text: AudioService.volumePercent + "%"
                    color: Theme.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: 9
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
