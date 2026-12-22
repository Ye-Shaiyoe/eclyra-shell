import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// Crisp liquid-glass Calendar & System Snapshot popover (uptime + BAT0/BAT1 Wh breakdown).
PanelWindow {
    id: win

    property bool open: true
    property bool _entered: false
    readonly property bool _shown: open && _entered
    signal closeRequested()
    signal openControlRequested()

    property int viewYear: (new Date()).getFullYear()
    property int viewMonth: (new Date()).getMonth() // 0..11
    property string uptimeText: "—"

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var dayHeaders: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

    readonly property var calendarCells: {
        const now = new Date();
        const first = new Date(viewYear, viewMonth, 1);
        const startOffset = (first.getDay() + 6) % 7; // Monday-first
        const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        const daysInPrev = new Date(viewYear, viewMonth, 0).getDate();
        const cells = [];

        for (let i = startOffset - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, current: false, today: false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            const isToday = (d === now.getDate() && viewMonth === now.getMonth() && viewYear === now.getFullYear());
            cells.push({ day: d, current: true, today: isToday });
        }
        while (cells.length < 42) {
            cells.push({ day: cells.length - (startOffset + daysInMonth) + 1, current: false, today: false });
        }
        return cells;
    }

    function shiftMonth(delta: int): void {
        let m = viewMonth + delta;
        let y = viewYear;
        if (m < 0) { m = 11; y--; }
        if (m > 11) { m = 0; y++; }
        viewMonth = m;
        viewYear = y;
    }

    function jumpToday(): void {
        const n = new Date();
        viewYear = n.getFullYear();
        viewMonth = n.getMonth();
    }

    anchors {
        top: true
        right: true
    }
    margins.top: Settings.panelHeight + Settings.panelMarginTop + 8
    margins.right: Settings.panelMarginH

    implicitWidth: 300
    implicitHeight: calCol.implicitHeight + 28
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:calendar"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    BackgroundEffect.blurRegion: Region { item: calCard }

    Component.onCompleted: {
        BatteryService.refresh();
        uptimeProc.running = true;
        Qt.callLater(() => { win._entered = true; });
    }

    Process {
        id: uptimeProc
        command: [
            "python3", "-c",
            "s=int(float(open('/proc/uptime').read().split()[0])); d,s=divmod(s,86400); h,s=divmod(s,3600); m=s//60; " +
            "print((f'{d}d ' if d else '') + f'{h}h {m}m')"
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => { if (line.trim()) win.uptimeText = line.trim(); }
        }
    }

    Surface {
        id: calCard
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
            id: calCol
            anchors.fill: parent
            anchors.margins: 14
            spacing: 11

            // Clock header
            Row {
                width: parent.width

                Column {
                    width: parent.width - 78
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        text: TimeService.timeText
                        color: Theme.textPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: 28
                        font.weight: Font.Bold
                    }
                    Text {
                        text: TimeService.dateFull
                        color: Theme.textSecondary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontXs
                    }
                }

                CosmicButton {
                    compact: true
                    text: "Today"
                    active: true
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: win.jumpToday()
                }
            }

            // Month navigation
            Row {
                width: parent.width
                height: 26

                CosmicButton {
                    compact: true
                    icon: "󰅁"
                    onClicked: win.shiftMonth(-1)
                }

                Text {
                    width: parent.width - 68
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: win.monthNames[win.viewMonth] + " " + win.viewYear
                    color: Theme.textPrimary
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.fontMd
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }

                CosmicButton {
                    compact: true
                    icon: "󰅂"
                    onClicked: win.shiftMonth(1)
                }
            }

            // Weekday header row
            Grid {
                width: parent.width
                columns: 7
                rowSpacing: 4

                Repeater {
                    model: win.dayHeaders
                    delegate: Text {
                        required property string modelData
                        width: calCol.width / 7
                        height: 18
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: Theme.textSecondary
                        font.family: Theme.fontMono
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }
            }

            // 6x7 day cells
            Grid {
                width: parent.width
                columns: 7
                rowSpacing: 3

                Repeater {
                    model: win.calendarCells
                    delegate: Item {
                        required property var modelData
                        width: calCol.width / 7
                        height: 28

                        Rectangle {
                            anchors.centerIn: parent
                            width: 26
                            height: 26
                            radius: Theme.radiusPill
                            color: modelData.today ? Theme.primary : "transparent"
                            border.width: modelData.today ? 0 : 0

                            Text {
                                anchors.centerIn: parent
                                text: String(modelData.day)
                                color: modelData.today
                                    ? Theme.textOnPrimary
                                    : (modelData.current ? Theme.textPrimary : Theme.withAlpha(Theme.textSecondary, 0.42))
                                font.family: Theme.fontBody
                                font.pixelSize: Theme.fontXs
                                font.weight: modelData.today ? Font.Bold : Font.Normal
                            }
                        }
                    }
                }
            }

            // System Snapshot: Uptime + Dual-battery energy Wh
            Rectangle {
                width: parent.width
                height: sysCol.implicitHeight + 16
                radius: Theme.radiusMd
                color: Theme.surfaceSoft
                border.width: 1
                border.color: Theme.border

                Column {
                    id: sysCol
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 5

                    Row {
                        width: parent.width

                        Text {
                            text: "Uptime"
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                            width: parent.width / 2
                        }

                        Text {
                            text: win.uptimeText
                            color: Theme.secondary
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.fontXs
                            horizontalAlignment: Text.AlignRight
                            width: parent.width / 2
                        }
                    }

                    Repeater {
                        model: BatteryService.batteries
                        delegate: Row {
                            required property var modelData
                            width: sysCol.width

                            Text {
                                text: modelData.name + " · " + modelData.status
                                color: Theme.textSecondary
                                font.family: Theme.fontBody
                                font.pixelSize: 10
                                width: parent.width * 0.56
                                elide: Text.ElideRight
                            }

                            Text {
                                text: modelData.percent + "% (" + modelData.energyWh.toFixed(1) + "/" + modelData.fullWh.toFixed(1) + " Wh)"
                                color: Theme.textPrimary
                                font.family: Theme.fontMono
                                font.pixelSize: 9
                                horizontalAlignment: Text.AlignRight
                                width: parent.width * 0.44
                            }
                        }
                    }
                }
            }

            CosmicButton {
                width: parent.width
                compact: true
                icon: "󰒓"
                text: "Open Control Center"
                onClicked: win.openControlRequested()
            }
        }
    }
}
