import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../Common"

// Celestial Canvas Overview — lightweight spatial minimap tailored to DriftWM's
// infinite canvas (no expensive live window screencopy streams!).
PanelWindow {
    id: win

    signal closeRequested()

    property string newBookmarkName: ""

    // Compute dynamic canvas bounds spanning all windows, bookmarks, and current camera
    readonly property var bounds: {
        let minX = (DriftService.camera[0] || 0) - 900;
        let maxX = (DriftService.camera[0] || 0) + 900;
        let minY = (DriftService.camera[1] || 0) - 600;
        let maxY = (DriftService.camera[1] || 0) + 600;

        const bms = DriftService.bookmarks || [];
        for (let i = 0; i < bms.length; i++) {
            minX = Math.min(minX, bms[i].x - 500);
            maxX = Math.max(maxX, bms[i].x + 500);
            minY = Math.min(minY, bms[i].y - 400);
            maxY = Math.max(maxY, bms[i].y + 400);
        }

        const wins = DriftService.windows || [];
        for (let i = 0; i < wins.length; i++) {
            const p = wins[i].pos || [0, 0];
            const s = wins[i].size || [800, 500];
            minX = Math.min(minX, p[0] - s[0] * 0.5 - 300);
            maxX = Math.max(maxX, p[0] + s[0] * 0.5 + 300);
            minY = Math.min(minY, p[1] - s[1] * 0.5 - 300);
            maxY = Math.max(maxY, p[1] + s[1] * 0.5 + 300);
        }

        return {
            minX: minX,
            maxX: maxX,
            minY: minY,
            maxY: maxY,
            spanX: Math.max(1200, maxX - minX),
            spanY: Math.max(800, maxY - minY)
        };
    }

    function mapX(cx: real, mapW: real): real {
        return ((cx - bounds.minX) / bounds.spanX) * mapW;
    }

    // DriftWM coordinates are Y-up; QML coordinates are Y-down
    function mapY(cy: real, mapH: real): real {
        return (1.0 - (cy - bounds.minY) / bounds.spanY) * mapH;
    }

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    color: Theme.withAlpha(Theme.background, Theme.isDark ? 0.54 : 0.34)
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eclyra:overview"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Component.onCompleted: DriftService.refresh()

    MouseArea {
        anchors.fill: parent
        onClicked: win.closeRequested()
    }

    Surface {
        id: panel
        width: Math.min(820, parent.width - 40)
        height: Math.min(500, parent.height - 84)
        anchors.centerIn: parent
        elevated: true
        activeOutline: true
        focus: true
        Keys.onEscapePressed: win.closeRequested()

        MouseArea { anchors.fill: parent }

        Column {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Header
            Row {
                width: parent.width
                height: 28

                Row {
                    width: parent.width - rightHdr.width
                    spacing: 8
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        text: "✦ Celestial Canvas"
                        color: Theme.textPrimary
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.fontLg
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    PillBadge {
                        text: DriftService.windowCount + " windows"
                        accent: Theme.primary
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    PillBadge {
                        text: Math.round(DriftService.camera[0] || 0) + ", " + Math.round(DriftService.camera[1] || 0)
                        accent: Theme.secondary
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Row {
                    id: rightHdr
                    spacing: 4
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: [0.5, 0.75, 1.0]
                        delegate: CosmicButton {
                            required property real modelData
                            compact: true
                            text: Math.round(modelData * 100) + "%"
                            active: Math.abs(DriftService.zoom - modelData) < 0.05
                            onClicked: DriftService.setZoom(modelData)
                        }
                    }

                    CosmicButton {
                        compact: true
                        text: "Fit"
                        onClicked: DriftService.zoomFit()
                    }

                    CosmicButton {
                        compact: true
                        icon: "󰅖"
                        onClicked: win.closeRequested()
                    }
                }
            }

            // Spatial Minimap
            Rectangle {
                id: mapArea
                width: parent.width
                height: parent.height - 86
                radius: Theme.radiusMd
                color: Theme.background
                border.width: 1
                border.color: Theme.border
                clip: true

                // Subtle celestial dot grid (drawn statically via Canvas — zero animation loop)
                Canvas {
                    id: gridCanvas
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.fillStyle = Theme.isDark ? "rgba(167,139,250,0.16)" : "rgba(20,24,39,0.12)";
                        const step = 32;
                        for (let x = step; x < width; x += step) {
                            for (let y = step; y < height; y += step) {
                                ctx.fillRect(x, y, 1.5, 1.5);
                            }
                        }
                    }
                }

                // Click empty space on minimap to pan camera directly there!
                MouseArea {
                    anchors.fill: parent
                    onClicked: event => {
                        const cx = win.bounds.minX + (event.x / mapArea.width) * win.bounds.spanX;
                        const cy = win.bounds.minY + (1.0 - event.y / mapArea.height) * win.bounds.spanY;
                        DriftService.panTo(cx, cy);
                    }
                }

                // Current camera viewport frame (uses real output viewport when reported by DriftWM)
                Rectangle {
                    readonly property var firstViewport: (DriftService.outputs && DriftService.outputs.length > 0 && Array.isArray(DriftService.outputs[0].viewport) && DriftService.outputs[0].viewport.length >= 2)
                        ? DriftService.outputs[0].viewport
                        : [(win.screen ? win.screen.width : 1366), (win.screen ? win.screen.height : 768)]
                    readonly property real vw: ((firstViewport[0] / Math.max(0.2, DriftService.zoom)) / win.bounds.spanX) * mapArea.width
                    readonly property real vh: ((firstViewport[1] / Math.max(0.2, DriftService.zoom)) / win.bounds.spanY) * mapArea.height
                    x: win.mapX(DriftService.camera[0] || 0, mapArea.width) - vw / 2
                    y: win.mapY(DriftService.camera[1] || 0, mapArea.height) - vh / 2
                    width: Math.max(24, vw)
                    height: Math.max(16, vh)
                    radius: 6
                    color: Theme.withAlpha(Theme.secondary, 0.06)
                    border.width: 1
                    border.color: Theme.withAlpha(Theme.secondary, 0.65)
                }

                // Real DriftWM Windows
                Repeater {
                    model: DriftService.windows

                    delegate: Rectangle {
                        required property var modelData
                        readonly property real rawW: (modelData.size && modelData.size[0]) ? modelData.size[0] : 800
                        readonly property real rawH: (modelData.size && modelData.size[1]) ? modelData.size[1] : 500
                        readonly property real rawX: (modelData.pos && modelData.pos[0]) ? modelData.pos[0] : 0
                        readonly property real rawY: (modelData.pos && modelData.pos[1]) ? modelData.pos[1] : 0

                        width: Math.max(44, (rawW / win.bounds.spanX) * mapArea.width)
                        height: Math.max(26, (rawH / win.bounds.spanY) * mapArea.height)
                        x: win.mapX(rawX, mapArea.width) - width / 2
                        y: win.mapY(rawY, mapArea.height) - height / 2
                        radius: 6

                        color: modelData.focused ? Theme.primarySoft : Theme.surfaceElevated
                        border.width: modelData.focused ? 1.5 : 1
                        border.color: modelData.focused ? Theme.primary : (winCardMouse.containsMouse ? Theme.secondary : Theme.border)

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 8
                            spacing: 1

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.app_id || "window"
                                color: modelData.focused ? Theme.textPrimary : Theme.secondary
                                font.family: Theme.fontDisplay
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: parent.parent.height >= 36 && modelData.title.length > 0
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.title
                                color: Theme.textSecondary
                                font.family: Theme.fontBody
                                font.pixelSize: 8
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: winCardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: event => {
                                if (event.button === Qt.MiddleButton) {
                                    DriftService.closeWindow(modelData.id);
                                } else {
                                    DriftService.focusWindow(modelData.id);
                                    win.closeRequested();
                                }
                            }
                        }
                    }
                }

                // Bookmark Anchor Pins
                Repeater {
                    model: DriftService.bookmarks

                    delegate: Rectangle {
                        required property var modelData
                        x: win.mapX(modelData.x, mapArea.width) - width / 2
                        y: win.mapY(modelData.y, mapArea.height) - height / 2
                        height: 20
                        width: bmLabel.implicitWidth + 18
                        radius: Theme.radiusPill
                        color: DriftService.activeBookmark === modelData.name ? Theme.primary : Theme.surfaceStrong
                        border.width: 1
                        border.color: Theme.primary

                        Row {
                            id: bmLabel
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: "◆ " + modelData.name
                                color: DriftService.activeBookmark === modelData.name ? Theme.textOnPrimary : Theme.textPrimary
                                font.family: Theme.fontBody
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                DriftService.goToBookmark(modelData.name);
                                win.closeRequested();
                            }
                        }
                    }
                }

                Text {
                    visible: !DriftService.connected
                    anchors.centerIn: parent
                    text: "DriftWM IPC not connected — start inside DriftWM to view live canvas"
                    color: Theme.textSecondary
                    font.family: Theme.fontBody
                    font.pixelSize: Theme.fontSm
                }
            }

            // Footer: Quick Bookmark Creator
            Row {
                width: parent.width
                spacing: 8

                Text {
                    text: "Save camera as bookmark:"
                    color: Theme.textSecondary
                    font.family: Theme.fontBody
                    font.pixelSize: Theme.fontXs
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    width: 170
                    height: 26
                    radius: Theme.radiusSm
                    color: Theme.surfaceSoft
                    border.width: 1
                    border.color: bmInput.activeFocus ? Theme.borderStrong : Theme.border

                    TextInput {
                        id: bmInput
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.textPrimary
                        font.family: Theme.fontBody
                        font.pixelSize: Theme.fontXs
                        clip: true
                        onAccepted: {
                            DriftService.addBookmarkAtCamera(text);
                            text = "";
                        }

                        Text {
                            visible: bmInput.text.length === 0
                            text: "e.g. notes, lab…"
                            color: Theme.textSecondary
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontXs
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                CosmicButton {
                    compact: true
                    icon: "󰐕"
                    text: "Add"
                    active: true
                    onClicked: {
                        DriftService.addBookmarkAtCamera(bmInput.text);
                        bmInput.text = "";
                    }
                }
            }
        }
    }
}
