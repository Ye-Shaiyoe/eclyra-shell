import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config"
import "../Common"

// Compact floating glass Capture Bar (Region / Full / DriftWM Canvas + Copy / Save).
PanelWindow {
    id: win

    property bool open: true
    property bool _entered: false
    readonly property bool _shown: open && _entered
    property bool saveToFile: true
    signal closeRequested()

    function trigger(mode: string): void {
        const flag = win.saveToFile ? "--save" : "--copy";
        win.closeRequested();
        runTimer.pendingArgs = ["eclyra-capture", mode, flag];
        runTimer.restart();
    }

    anchors {
        top: true
    }
    margins.top: Settings.panelHeight + Settings.panelMarginTop + 12
    implicitWidth: captureRow.implicitWidth + 24
    implicitHeight: 48
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:capture"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    BackgroundEffect.blurRegion: Region { item: barCard }

    Component.onCompleted: Qt.callLater(() => { win._entered = true; })

    // Wait briefly so the CaptureBar overlay finishes dismissing before grim/slurp grabs the screen
    Timer {
        id: runTimer
        property var pendingArgs: []
        interval: Math.max(120, Theme.animClose + 40)
        repeat: false
        onTriggered: {
            if (pendingArgs.length > 0) {
                Quickshell.execDetached(pendingArgs);
            }
        }
    }

    Surface {
        id: barCard
        anchors.fill: parent
        radius: Theme.radiusPill
        elevated: true
        activeOutline: true
        focus: true
        opacity: win._shown ? 1.0 : 0.0
        scale: win._shown ? 1.0 : 0.94
        transform: Translate {
            y: win._shown ? 0 : -10
            Behavior on y { NumberAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose; easing.type: win._shown ? Easing.OutCubic : Easing.InCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: win._shown ? Theme.animNormal : Theme.animClose; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: win._shown ? Theme.animPopup : Theme.animClose; easing.type: win._shown ? Easing.OutCubic : Easing.InCubic } }
        Keys.onEscapePressed: win.closeRequested()

        Row {
            id: captureRow
            anchors.centerIn: parent
            spacing: 6

            CosmicButton {
                compact: true
                icon: "󰆞"
                text: "Region"
                active: true
                onClicked: win.trigger("region")
            }

            CosmicButton {
                compact: true
                icon: "󰹑"
                text: "Screen"
                onClicked: win.trigger("full")
            }

            CosmicButton {
                compact: true
                icon: "󰩭"
                text: "Canvas"
                onClicked: win.trigger("canvas")
            }

            Rectangle {
                width: 1
                height: 18
                color: Theme.border
                anchors.verticalCenter: parent.verticalCenter
            }

            CosmicButton {
                compact: true
                icon: win.saveToFile ? "󰆓" : "󰅌"
                text: win.saveToFile ? "Save" : "Copy"
                active: win.saveToFile
                accentColor: Theme.secondary
                onClicked: win.saveToFile = !win.saveToFile
            }

            CosmicButton {
                compact: true
                icon: "󰅖"
                onClicked: win.closeRequested()
            }
        }
    }
}
