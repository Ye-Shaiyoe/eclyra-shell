import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// Lightweight auto-hiding floating glass OSD pill (Volume, Brightness, Mic, Caps Lock).
// Click-through and fully hidden when idle.
PanelWindow {
    id: win

    property bool active: false
    property bool showing: false
    property string osdIcon: ""
    property string osdLabel: ""
    property real osdValue: 0.0
    property bool hasBar: false
    property color osdAccent: Theme.primary

    property bool _audioReady: false
    property bool _brightReady: false
    property bool _capsReady: false
    property int _lastVolume: -1
    property bool _lastMuted: false
    property bool _lastMicMuted: false
    property int _lastBright: -1
    property bool _lastCaps: false

    function show(icon: string, label: string, val: real, bar: bool, accent: color): void {
        if (!Settings.enableOsd) return;
        win.osdIcon = icon;
        win.osdLabel = label;
        win.osdValue = Math.max(0.0, Math.min(1.0, val));
        win.hasBar = bar;
        win.osdAccent = accent;
        unmountTimer.stop();
        win.active = true;
        win.showing = true;
        hideTimer.restart();
    }

    visible: active
    anchors {
        bottom: true
    }
    margins.bottom: 42
    implicitWidth: 248
    implicitHeight: 46
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Region { item: pill }

    Timer {
        id: hideTimer
        interval: 1450
        repeat: false
        onTriggered: {
            win.showing = false;
            if (Theme.animClose <= 0) {
                win.active = false;
            } else {
                unmountTimer.restart();
            }
        }
    }

    Timer {
        id: unmountTimer
        interval: Theme.animClose + 20
        repeat: false
        onTriggered: {
            if (!win.showing) win.active = false;
        }
    }

    // Arm listeners shortly after startup so initial property hydration never triggers popups
    Timer {
        id: armTimer
        interval: 1200
        running: true
        repeat: false
        onTriggered: {
            win._lastVolume = AudioService.volumePercent;
            win._lastMuted = AudioService.muted;
            win._lastMicMuted = AudioService.sourceMuted;
            win._lastBright = BrightnessService.percent;
            win._lastCaps = DriftService.capsLock;
            win._audioReady = true;
            win._brightReady = true;
            win._capsReady = true;
        }
    }

    Connections {
        target: AudioService
        function onVolumePercentChanged() {
            if (!win._audioReady) return;
            if (AudioService.volumePercent === win._lastVolume) return;
            win._lastVolume = AudioService.volumePercent;
            const muted = AudioService.muted;
            win.show(
                AudioService.iconName,
                muted ? "Muted" : (AudioService.volumePercent + "%"),
                Math.min(1.0, AudioService.volumePercent / 100.0),
                true,
                muted ? Theme.error : Theme.primary
            );
        }
        function onMutedChanged() {
            if (!win._audioReady) return;
            if (AudioService.muted === win._lastMuted) return;
            win._lastMuted = AudioService.muted;
            const muted = AudioService.muted;
            win.show(
                AudioService.iconName,
                muted ? "Muted" : (AudioService.volumePercent + "%"),
                Math.min(1.0, AudioService.volumePercent / 100.0),
                true,
                muted ? Theme.error : Theme.primary
            );
        }
        function onSourceMutedChanged() {
            if (!win._audioReady) return;
            if (AudioService.sourceMuted === win._lastMicMuted) return;
            win._lastMicMuted = AudioService.sourceMuted;
            const m = AudioService.sourceMuted;
            win.show(
                AudioService.micIconName,
                m ? "Mic Muted" : "Mic Live",
                m ? 0.0 : 1.0,
                false,
                m ? Theme.error : Theme.success
            );
        }
    }

    Connections {
        target: BrightnessService
        function onPercentChanged() {
            if (!win._brightReady || !BrightnessService.available) return;
            if (BrightnessService.percent === win._lastBright) return;
            win._lastBright = BrightnessService.percent;
            win.show(
                BrightnessService.iconName,
                BrightnessService.percent + "%",
                BrightnessService.percent / 100.0,
                true,
                Theme.secondary
            );
        }
    }

    Connections {
        target: DriftService
        function onCapsLockChanged() {
            if (!win._capsReady || !DriftService.connected) return;
            if (DriftService.capsLock === win._lastCaps) return;
            win._lastCaps = DriftService.capsLock;
            const on = DriftService.capsLock;
            win.show(
                "󰪛",
                on ? "Caps Lock ON" : "Caps Lock OFF",
                on ? 1.0 : 0.0,
                false,
                on ? Theme.warning : Theme.textSecondary
            );
        }
    }

    Surface {
        id: pill
        anchors.fill: parent
        radius: Theme.radiusPill
        elevated: true
        activeOutline: true
        rimColor: Theme.withAlpha(win.osdAccent, Theme.isDark ? 0.45 : 0.55)
        opacity: win.showing ? 1.0 : 0.0
        scale: win.showing ? 1.0 : 0.93
        transform: Translate {
            y: win.showing ? 0 : 12
            Behavior on y { NumberAnimation { duration: win.showing ? Theme.animPopup : Theme.animClose; easing.type: win.showing ? Easing.OutCubic : Easing.InCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: win.showing ? Theme.animNormal : Theme.animClose; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: win.showing ? Theme.animPopup : Theme.animClose; easing.type: win.showing ? Easing.OutCubic : Easing.InCubic } }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 11

            Icon {
                glyph: win.osdIcon
                size: 16
                iconColor: win.osdAccent
                anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
                visible: win.hasBar
                width: parent.width - 78
                height: 6
                radius: Theme.radiusPill
                color: Theme.withAlpha(Theme.textSecondary, Theme.isDark ? 0.22 : 0.18)
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(height, parent.width * win.osdValue)
                    radius: Theme.radiusPill
                    color: win.osdAccent

                    Behavior on width {
                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                    }
                }
            }

            Text {
                width: win.hasBar ? 38 : (parent.width - 28)
                horizontalAlignment: win.hasBar ? Text.AlignRight : Text.AlignLeft
                text: win.osdLabel
                color: Theme.textPrimary
                font.family: win.hasBar ? Theme.fontMono : Theme.fontBody
                font.pixelSize: win.hasBar ? Theme.fontXs : Theme.fontSm
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
            }
        }
    }
}
