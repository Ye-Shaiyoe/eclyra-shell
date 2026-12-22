import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// Slim Full-Width Floating Hairline Top Panel (32px, optimized for 1366x768).
PanelWindow {
    id: panel

    required property string activeOverlay
    signal toggleOverlay(string name, string tab)

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Settings.panelHeight + Settings.panelMarginTop
    color: "transparent"
    exclusionMode: ExclusionMode.Auto
    exclusiveZone: Settings.panelHeight + Settings.panelMarginTop

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "eclyra:panel"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Native Wayland backdrop blur where compositor supports ext-background-effect-v1
    BackgroundEffect.blurRegion: Region { item: bar }

    // Native Wayland Caffeine / Idle Inhibitor (zero external daemon!)
    IdleInhibitor {
        window: panel
        enabled: PowerService.caffeineOn
    }

    Surface {
        id: bar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: Settings.panelMarginH
        anchors.rightMargin: Settings.panelMarginH
        anchors.topMargin: Settings.panelMarginTop
        height: Settings.panelHeight
        radius: Theme.radiusLg

        // ── LEFT: ECLYRA identity + DriftWM Bookmarks & Zoom ────────────────
        Row {
            id: leftCluster
            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Rectangle {
                width: 24
                height: 24
                radius: Theme.radiusSm
                anchors.verticalCenter: parent.verticalCenter
                color: panel.activeOverlay === "launcher"
                    ? Theme.primarySoft
                    : (brandMouse.containsMouse ? Theme.hover : "transparent")
                border.width: panel.activeOverlay === "launcher" ? 1 : 0
                border.color: Theme.borderStrong
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Text {
                    anchors.centerIn: parent
                    text: "✦"
                    color: Theme.primary
                    font.family: Theme.fontDisplay
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }

                MouseArea {
                    id: brandMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panel.toggleOverlay("launcher", "")
                }
            }

            Rectangle {
                width: 1
                height: 12
                color: Theme.border
                anchors.verticalCenter: parent.verticalCenter
            }

            BookmarkStrip {
                anchors.verticalCenter: parent.verticalCenter
                overviewOpen: panel.activeOverlay === "overview"
                onToggleOverview: panel.toggleOverlay("overview", "")
            }
        }

        // ── CENTER: Active Window Title ─────────────────────────────────────
        Rectangle {
            id: centerPill
            visible: Settings.showActiveWindowTitle && DriftService.focusedTitle.length > 0
            anchors.centerIn: parent
            height: 22
            width: Math.min(280, Math.max(80, winRow.implicitWidth + 18))
            radius: Theme.radiusPill
            color: winMouse.containsMouse ? Theme.hover : "transparent"

            // Hide gracefully on very narrow screens if clusters approach center
            opacity: (x > leftCluster.x + leftCluster.width + 12 &&
                      x + width < rightCluster.x - 12) ? 1.0 : 0.0

            Row {
                id: winRow
                anchors.centerIn: parent
                spacing: 5
                width: Math.min(parent.width - 14, implicitWidth)

                Icon {
                    visible: DriftService.focusedPinned
                    glyph: "󰐃"
                    size: 10
                    iconColor: Theme.secondary
                    anchors.verticalCenter: parent.verticalCenter
                }

                Icon {
                    visible: DriftService.focusedSuspended
                    glyph: "󰏤"
                    size: 10
                    iconColor: Theme.warning
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: DriftService.focusedTitle
                    color: Theme.textSecondary
                    font.family: Theme.fontBody
                    font.pixelSize: Theme.fontXs
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    width: Math.min(240, implicitWidth)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                id: winMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.toggleOverlay("overview", "")
            }
        }

        // ── RIGHT: Media Pill, Tray, Connectivity, Audio, Battery, Notif, Clock
        Row {
            id: rightCluster
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            // Compact Media chip (visible only when a player exists)
            Rectangle {
                visible: Settings.showMediaInBar && MediaService.hasPlayer
                height: 22
                width: Math.min(138, mediaRow.implicitWidth + 14)
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: panel.activeOverlay === "music"
                    ? Theme.primarySoft
                    : (mediaMouse.containsMouse ? Theme.hover : Theme.surfaceSoft)
                border.width: panel.activeOverlay === "music" ? 1 : 0
                border.color: Theme.borderStrong

                Row {
                    id: mediaRow
                    anchors.centerIn: parent
                    spacing: 5

                    Icon {
                        glyph: MediaService.playing ? "󰎆" : "󰏤"
                        size: 11
                        iconColor: MediaService.playing ? Theme.primary : Theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: MediaService.title.length > 0 ? MediaService.title : MediaService.playerIdentity
                        color: Theme.textPrimary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontXs
                        elide: Text.ElideRight
                        width: Math.min(98, implicitWidth)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: mediaMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => {
                        if (event.button === Qt.MiddleButton) {
                            MediaService.togglePlay();
                        } else {
                            panel.toggleOverlay("music", "");
                        }
                    }
                }
            }

            // System Tray
            SystemTrayStrip {
                anchorWindow: panel
                anchors.verticalCenter: parent.verticalCenter
            }

            // Capture shortcut icon
            CosmicButton {
                compact: true
                icon: "󰆞"
                iconSize: 12
                active: panel.activeOverlay === "capture"
                anchors.verticalCenter: parent.verticalCenter
                onClicked: panel.toggleOverlay("capture", "")
            }

            // Wallpaper shortcut icon
            CosmicButton {
                compact: true
                icon: "󰸉"
                iconSize: 12
                active: panel.activeOverlay === "wallpaper"
                anchors.verticalCenter: parent.verticalCenter
                onClicked: panel.toggleOverlay("wallpaper", "")
            }

            // Caffeine active indicator (hidden when off for minimal clutter)
            CosmicButton {
                visible: PowerService.caffeineOn
                compact: true
                icon: "󰅶"
                iconSize: 12
                active: true
                accentColor: Theme.warning
                anchors.verticalCenter: parent.verticalCenter
                onClicked: PowerService.toggleCaffeine()
            }

            // Network
            CosmicButton {
                compact: true
                icon: NetworkService.iconName
                iconSize: 13
                active: panel.activeOverlay === "control" && NetworkService.connected
                accentColor: NetworkService.connected ? Theme.secondary : Theme.textSecondary
                anchors.verticalCenter: parent.verticalCenter
                onClicked: panel.toggleOverlay("control", "network")
            }

            // Bluetooth
            CosmicButton {
                compact: true
                icon: BluetoothService.iconName
                iconSize: 13
                visible: BluetoothService.available
                accentColor: BluetoothService.connectedCount > 0 ? Theme.secondary : Theme.textSecondary
                anchors.verticalCenter: parent.verticalCenter
                onClicked: panel.toggleOverlay("control", "bluetooth")
            }

            // Audio (scroll to adjust volume, right-click to mute, left-click opens Control Center)
            Rectangle {
                height: 22
                width: audioRow.implicitWidth + 10
                radius: Theme.radiusSm
                anchors.verticalCenter: parent.verticalCenter
                color: audioMouse.containsMouse ? Theme.hover : "transparent"

                Row {
                    id: audioRow
                    anchors.centerIn: parent
                    spacing: 3

                    Icon {
                        glyph: AudioService.iconName
                        size: 13
                        iconColor: AudioService.muted ? Theme.error : Theme.textSecondary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: AudioService.muted ? "M" : (AudioService.volumePercent + "%")
                        color: AudioService.muted ? Theme.error : Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontXs
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: audioMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => {
                        if (event.button === Qt.RightButton) {
                            AudioService.toggleMute();
                        } else {
                            panel.toggleOverlay("control", "main");
                        }
                    }
                    onWheel: event => {
                        AudioService.stepVolume(event.angleDelta.y > 0 ? 0.05 : -0.05);
                    }
                }
            }

            // Dual-Battery Aggregated Indicator
            Rectangle {
                visible: BatteryService.present
                height: 22
                width: batRow.implicitWidth + 10
                radius: Theme.radiusSm
                anchors.verticalCenter: parent.verticalCenter
                color: batMouse.containsMouse ? Theme.hover : "transparent"

                readonly property color batColor: {
                    if (BatteryService.critical) return Theme.error;
                    if (BatteryService.low) return Theme.warning;
                    if (BatteryService.charging || (BatteryService.acOnline && BatteryService.percent >= 95)) return Theme.success;
                    return Theme.textSecondary;
                }

                Row {
                    id: batRow
                    anchors.centerIn: parent
                    spacing: 3

                    Icon {
                        glyph: BatteryService.iconName
                        size: 13
                        iconColor: parent.parent.batColor
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: BatteryService.percent + "%"
                        color: BatteryService.critical || BatteryService.low ? parent.parent.batColor : Theme.textPrimary
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontXs
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: batMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panel.toggleOverlay("control", "main")
                }
            }

            // Notification Bell + Badge
            Rectangle {
                height: 22
                width: 24
                radius: Theme.radiusSm
                anchors.verticalCenter: parent.verticalCenter
                color: panel.activeOverlay === "notifications"
                    ? Theme.primarySoft
                    : (bellMouse.containsMouse ? Theme.hover : "transparent")

                Icon {
                    anchors.centerIn: parent
                    glyph: NotificationService.dnd ? "󰂛" : (NotificationService.unreadCount > 0 ? "󰂚" : "󰂜")
                    size: 13
                    iconColor: NotificationService.dnd
                        ? Theme.warning
                        : (NotificationService.unreadCount > 0 ? Theme.primary : Theme.textSecondary)
                }

                Rectangle {
                    visible: !NotificationService.dnd && NotificationService.unreadCount > 0
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.secondary
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 3
                    anchors.rightMargin: 3
                }

                MouseArea {
                    id: bellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => {
                        if (event.button === Qt.RightButton) {
                            NotificationService.toggleDnd();
                        } else {
                            panel.toggleOverlay("notifications", "");
                        }
                    }
                }
            }

            Rectangle {
                width: 1
                height: 12
                color: Theme.border
                anchors.verticalCenter: parent.verticalCenter
            }

            // Clock & short date (left-click: Calendar & Battery Wh; right-click: Control Center)
            Rectangle {
                height: 22
                width: clockRow.implicitWidth + 14
                radius: Theme.radiusPill
                anchors.verticalCenter: parent.verticalCenter
                color: (panel.activeOverlay === "calendar" || panel.activeOverlay === "control")
                    ? Theme.primarySoft
                    : (clockMouse.containsMouse ? Theme.hover : "transparent")
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Row {
                    id: clockRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: TimeService.dateShort
                        color: Theme.textSecondary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontXs
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: Settings.showSeconds ? TimeService.timeWithSeconds : TimeService.timeText
                        color: Theme.textPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fontSm
                        font.weight: Font.DemiBold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: clockMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => {
                        if (event.button === Qt.RightButton) {
                            panel.toggleOverlay("control", "main");
                        } else {
                            panel.toggleOverlay("calendar", "");
                        }
                    }
                }
            }
        }
    }
}
