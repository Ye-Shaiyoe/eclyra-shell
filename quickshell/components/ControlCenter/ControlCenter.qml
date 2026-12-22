import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"
import "../Connectivity"

// Centralized Quick Settings panel (lazy-loaded).
PanelWindow {
    id: win

    property bool open: true
    property bool _entered: false
    readonly property bool _shown: open && _entered
    property string activeTab: "main" // main | network | bluetooth
    property bool powerConfirmOpen: false

    signal closeRequested()
    signal openWallpaperRequested()

    anchors {
        top: true
        right: true
    }
    margins.top: Settings.panelHeight + Settings.panelMarginTop + 8
    margins.right: Settings.panelMarginH

    implicitWidth: 356
    implicitHeight: Math.min(660, bodyCol.implicitHeight + 28)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:control-center"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    BackgroundEffect.blurRegion: Region { item: ccCard }

    Component.onCompleted: {
        BatteryService.refresh();
        BrightnessService.refresh();
        PowerService.refresh();
        Qt.callLater(() => { win._entered = true; });
    }

    Surface {
        id: ccCard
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
            anchors.margins: 14
            spacing: 12

            // Sub-view: Network (truly lazy — only scans when Network tab is active)
            Loader {
                id: netLoader
                width: parent.width
                visible: active
                active: win.activeTab === "network"
                sourceComponent: NetworkPane {
                    onBackRequested: win.activeTab = "main"
                }
            }

            // Sub-view: Bluetooth (truly lazy — stops discovery immediately on tab exit)
            Loader {
                id: btLoader
                width: parent.width
                visible: active
                active: win.activeTab === "bluetooth"
                sourceComponent: BluetoothPane {
                    onBackRequested: win.activeTab = "main"
                }
            }

            // Main Control Center View
            Column {
                visible: win.activeTab === "main"
                width: parent.width
                spacing: 12

                // Top header: greeting + clock + quick theme/lock/power
                Row {
                    width: parent.width
                    height: 36

                    Column {
                        width: parent.width - hdrBtns.width
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            text: TimeService.timeText
                            color: Theme.textPrimary
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.fontXl
                            font.weight: Font.Bold
                        }
                        Text {
                            text: TimeService.greeting + " · " + TimeService.dateShort
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                        }
                    }

                    Row {
                        id: hdrBtns
                        spacing: 4
                        anchors.verticalCenter: parent.verticalCenter

                        CosmicButton {
                            compact: true
                            icon: Theme.isDark ? "󰖨" : "󰖔"
                            onClicked: Theme.toggleMode()
                        }

                        CosmicButton {
                            compact: true
                            icon: "󰌾"
                            onClicked: {
                                win.closeRequested();
                                PowerService.lockScreen();
                            }
                        }

                        CosmicButton {
                            compact: true
                            icon: "󰐥"
                            danger: true
                            active: win.powerConfirmOpen
                            onClicked: {
                                win.powerConfirmOpen = !win.powerConfirmOpen;
                            }
                        }
                    }
                }

                // Inline power confirmation strip
                Rectangle {
                    visible: win.powerConfirmOpen
                    width: parent.width
                    height: 38
                    radius: Theme.radiusMd
                    color: Theme.surfaceSoft
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.error, 0.35)

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        CosmicButton {
                            compact: true
                            icon: "󰤄"
                            text: "Suspend"
                            onClicked: { win.closeRequested(); PowerService.suspend(); }
                        }
                        CosmicButton {
                            compact: true
                            icon: "󰜉"
                            text: "Reboot"
                            danger: true
                            onClicked: { win.closeRequested(); PowerService.reboot(); }
                        }
                        CosmicButton {
                            compact: true
                            icon: "󰐥"
                            text: "Shutdown"
                            danger: true
                            onClicked: { win.closeRequested(); PowerService.poweroff(); }
                        }
                    }
                }

                // 2x2 Quick Toggles
                Grid {
                    width: parent.width
                    columns: 2
                    rowSpacing: 8
                    columnSpacing: 8

                    CosmicToggle {
                        width: (parent.width - 8) / 2
                        title: "Wi-Fi"
                        subtitle: NetworkService.summary
                        icon: NetworkService.iconName
                        active: NetworkService.wifiEnabled
                        available: NetworkService.available
                        showArrow: true
                        onClicked: NetworkService.toggleWifi()
                        onArrowClicked: win.activeTab = "network"
                    }

                    CosmicToggle {
                        width: (parent.width - 8) / 2
                        title: "Bluetooth"
                        subtitle: BluetoothService.summary
                        icon: BluetoothService.iconName
                        active: BluetoothService.powered
                        available: BluetoothService.available
                        showArrow: true
                        onClicked: BluetoothService.togglePower()
                        onArrowClicked: win.activeTab = "bluetooth"
                    }

                    CosmicToggle {
                        width: (parent.width - 8) / 2
                        title: "Night Light"
                        subtitle: PowerService.nightLightOn ? (PowerService.nightLightTemp + "K") : "Off"
                        icon: "󰃜"
                        active: PowerService.nightLightOn
                        available: PowerService.nightLightAvailable
                        onClicked: PowerService.toggleNightLight()
                    }

                    CosmicToggle {
                        width: (parent.width - 8) / 2
                        title: "Focus DND"
                        subtitle: NotificationService.dnd ? "Muted" : "Alerts On"
                        icon: NotificationService.dnd ? "󰂛" : "󰂚"
                        active: NotificationService.dnd
                        onClicked: NotificationService.toggleDnd()
                    }

                    CosmicToggle {
                        width: (parent.width - 8) / 2
                        title: "Caffeine"
                        subtitle: PowerService.caffeineOn ? "Awake" : "Normal"
                        icon: "󰅶"
                        active: PowerService.caffeineOn
                        onClicked: PowerService.toggleCaffeine()
                    }

                    CosmicToggle {
                        width: (parent.width - 8) / 2
                        title: "Glass"
                        subtitle: Settings.glassMode === "clear" ? "Clear" : "Frosted"
                        icon: "󰂵"
                        active: Settings.glassMode === "clear"
                        onClicked: Theme.toggleGlassMode()
                    }
                }

                // Sliders card (Audio + Brightness)
                Rectangle {
                    width: parent.width
                    height: slidersCol.implicitHeight + 18
                    radius: Theme.radiusMd
                    color: Theme.surfaceSoft
                    border.width: 1
                    border.color: Theme.border

                    Column {
                        id: slidersCol
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 10

                        // Audio Volume
                        Row {
                            width: parent.width
                            spacing: 8

                            CosmicButton {
                                compact: true
                                icon: AudioService.iconName
                                active: AudioService.muted
                                accentColor: AudioService.muted ? Theme.error : Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                                onClicked: AudioService.toggleMute()
                            }

                            CosmicSlider {
                                width: parent.width - 78
                                from: 0.0
                                to: 1.0
                                value: Math.min(1.0, AudioService.volume)
                                accentColor: AudioService.muted ? Theme.textSecondary : Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                                onMoved: val => AudioService.setVolume(val)
                            }

                            Text {
                                width: 34
                                horizontalAlignment: Text.AlignRight
                                text: AudioService.muted ? "Mute" : (AudioService.volumePercent + "%")
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Brightness (only shown when backlight exists)
                        Row {
                            visible: BrightnessService.available
                            width: parent.width
                            spacing: 8

                            Icon {
                                width: 28
                                glyph: BrightnessService.iconName
                                size: 14
                                iconColor: Theme.secondary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            CosmicSlider {
                                width: parent.width - 78
                                from: 5
                                to: 100
                                step: 5
                                value: BrightnessService.percent
                                accentColor: Theme.secondary
                                anchors.verticalCenter: parent.verticalCenter
                                onMoved: val => BrightnessService.setPercent(val)
                            }

                            Text {
                                width: 34
                                horizontalAlignment: Text.AlignRight
                                text: BrightnessService.percent + "%"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Night Light Temperature slider (live when Night Light is enabled)
                        Row {
                            visible: PowerService.nightLightAvailable && PowerService.nightLightOn
                            width: parent.width
                            spacing: 8

                            Icon {
                                width: 28
                                glyph: "󰃜"
                                size: 14
                                iconColor: Theme.warning
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            CosmicSlider {
                                width: parent.width - 82
                                from: 2500
                                to: 6000
                                step: 100
                                value: PowerService.nightLightTemp
                                accentColor: Theme.warning
                                anchors.verticalCenter: parent.verticalCenter
                                onMoved: val => PowerService.setNightLightTemp(val)
                            }

                            Text {
                                width: 38
                                horizontalAlignment: Text.AlignRight
                                text: PowerService.nightLightTemp + "K"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Live Glass Transparency slider (monolith-style liquid glass control)
                        Row {
                            width: parent.width
                            spacing: 8

                            Icon {
                                width: 28
                                glyph: "󰂵"
                                size: 13
                                iconColor: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            CosmicSlider {
                                width: parent.width - 78
                                from: 0.30
                                to: 0.90
                                step: 0.04
                                value: Settings.panelOpacity
                                accentColor: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                                onMoved: val => Theme.setPanelOpacity(val)
                            }

                            Text {
                                width: 34
                                horizontalAlignment: Text.AlignRight
                                text: Math.round(Settings.panelOpacity * 100) + "%"
                                color: Theme.textSecondary
                                font.family: Theme.fontMono
                                font.pixelSize: 10
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }

                // Power Profiles
                Row {
                    visible: PowerService.powerProfilesAvailable
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "power-saver", label: "Saver", icon: "󰌪" },
                            { id: "balanced", label: "Balanced", icon: "󰗑" },
                            { id: "performance", label: "Perf", icon: "󰓅" }
                        ]
                        delegate: CosmicButton {
                            required property var modelData
                            width: (parent.width - 12) / 3
                            compact: true
                            icon: modelData.icon
                            text: modelData.label
                            active: PowerService.powerProfile === modelData.id
                            onClicked: PowerService.setPowerProfile(modelData.id)
                        }
                    }
                }

                // Dual-battery breakdown card (BAT0 + BAT1)
                Rectangle {
                    visible: BatteryService.present
                    width: parent.width
                    height: batDetailCol.implicitHeight + 16
                    radius: Theme.radiusMd
                    color: Theme.surfaceSoft
                    border.width: 1
                    border.color: Theme.border

                    Column {
                        id: batDetailCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 5

                        Row {
                            width: parent.width
                            Icon {
                                glyph: BatteryService.iconName
                                size: 13
                                iconColor: BatteryService.low ? Theme.warning : Theme.success
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                leftPadding: 6
                                text: "Battery · " + BatteryService.percent + "% (" + BatteryService.status + ")"
                                color: Theme.textPrimary
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.fontXs
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 8

                            Repeater {
                                model: BatteryService.batteries
                                delegate: Text {
                                    required property var modelData
                                    text: modelData.name + ": " + modelData.percent + "% (" + modelData.status + ")"
                                    color: Theme.textSecondary
                                    font.family: Theme.fontMono
                                    font.pixelSize: 9
                                }
                            }
                        }
                    }
                }

                // Theme presets + Reduce Motion + Wallpaper shortcut
                Row {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "nebula-void", dot: "#A78BFA" },
                            { id: "eclipse-silver", dot: "#C4CBE3" },
                            { id: "aurora-dusk", dot: "#5EEAD4" },
                            { id: "starlight-paper", dot: "#F4F5FA" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            width: 24
                            height: 24
                            radius: Theme.radiusPill
                            color: modelData.dot
                            border.width: Theme.presetId === modelData.id ? 2 : 1
                            border.color: Theme.presetId === modelData.id ? Theme.secondary : Theme.border
                            anchors.verticalCenter: parent.verticalCenter

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Theme.setPreset(modelData.id)
                            }
                        }
                    }

                    Item { width: Math.max(4, parent.width - 270); height: 1 }

                    CosmicButton {
                        compact: true
                        icon: "󰂵"
                        text: "Motion"
                        active: !Settings.reduceMotion
                        onClicked: {
                            Settings.reduceMotion = !Settings.reduceMotion;
                            Settings.save();
                        }
                    }

                    CosmicButton {
                        compact: true
                        icon: "󰸉"
                        text: "Wall"
                        onClicked: win.openWallpaperRequested()
                    }
                }
            }
        }
    }
}
